-- Karma of Warcraft - Sync: share first-hand reports through a hidden chat channel.
--
-- Protocol v3, one addon message per line, fields separated by ";":
--   3;R;<player>;<cat>;<created>;<modified>;<reviewerLevel>;<targetLevel>;<reviewerGuildHash>;<targetGuildHash>;<note>;<token>
--   3;N;<player>;<created>;<modified>;<note>               the whole note of a long report (see below)
--   3;D;<player>;<created>;<modified>                      the reviewer removed a player report
--   3;Q;<player>                                           "who has reported <player>?"
--   3;V;<version>                                          the addon version of the sender ("0.34.0"), see Update.lua
--   3;GR;<guildKey>;<cat>;<created>;<modified>;<reviewerLevel>;<reviewerGuildHash>;<note>;<token>
--   3;GN;<guildKey>;<created>;<modified>;<note>            the whole note of a long guild report
--   3;GD;<guildKey>;<created>;<modified>                   the reviewer removed a guild report
--   3;GQ;<guildKey>                                        "who has reported this guild?"
-- <targetLevel> is the level of the player when the reviewer met them; receivers drop reports whose two levels
-- are more than ns.LevelRange() apart (v3 replaced v2, which had no <targetLevel>).
-- <guildKey> is "Guild Name#ruleset" (e.g. "Nightwatch#pvp").
-- <token> is the LAST field and optional (older clients ignore it): 8 hex characters,
-- SHA-256(accountSecret|target). Receivers keep one report per token and target, so the
-- characters of one account can't vote twice; tokens of different targets can't be linked.
--
-- Trust model: the reviewer is NEVER in the payload; it is the sender, whose
-- name is stamped by the game. So only first-hand reports are accepted and
-- nobody can speak for somebody else. Notes are short and sanitized by both sides.
-- Older clients ignore the guild message kinds they don't know. The rules for changing the protocol are in
-- docs/PROTOCOL.md: additions only (new kinds, new trailing fields, new category ids).
-- A note can be up to ns.NOTE_MAX_CHARS characters, but a report message carries only the first ns.NOTE_SHORT. When the
-- note is longer, a second message (N / GN) follows with the whole text, tied to the report by sender, target, created
-- and modified. Older clients ignore it and keep the short note; if it is lost, the short note stays.

local _, ns = ...
local L = ns.L

local PREFIX = "KoW"
local CHANNEL = "KoWSync"
local PROTO = "3"

-- The id of a category as it is sent: the current one (an old id of a merged category becomes the id that replaced it).
local function CatId(id)
    local c = ns.CAT_BY_ID[id]
    return c and c.id or id
end

local SEND_INTERVAL = 1.0      -- seconds between outgoing messages
local QUERY_COOLDOWN = 600     -- don't ask about the same target more than every 10 min
local REPLY_COOLDOWN = 60      -- don't answer queries about the same target more than every minute
local ANNOUNCE_MAX = 40        -- own reports announced after connecting (newest first)
local CLOCK_SKEW = 900         -- tolerated clock difference between users (seconds)
-- Stored reports per reviewer (players and guilds together): a limit against a sender that floods the data of everybody.
-- At the limit the oldest report of that sender is replaced by the new one, and the player is told once per session
-- (so that we learn if it ever happens and can review the number).
local MAX_PER_SENDER = 1000
local BUCKET_SIZE, BUCKET_RATE = 40, 2   -- incoming messages per sender: burst, refill per second

local Sync = {}
ns.Sync = Sync
Sync.maxPerSender = MAX_PER_SENDER           -- (a field so that the tests can lower it)

local enabled = false
local announced = false
local queue, queued, ticker = {}, {}, nil
local queriedAt, repliedAt, replyPending, buckets = {}, {}, {}, {}
local counts
local stats = { sent = 0, received = 0, accepted = 0, dropped = 0, queriesIn = 0, queriesOut = 0, errors = 0,
                loginQueries = 0 }

-- Problems with the channel (refused, full, throttled, too much traffic): counted for /karma report and shown to the
-- player once in a while, so that it can be reported.
local TRAFFIC_WARN = 600        -- messages received in one minute that count as "too much traffic"
local FAIL_STREAK_WARN = 5      -- sends refused one after the other that count as "throttled"
local WARN_EVERY = 1800         -- seconds between two warnings of the same kind
local warnedAt, inWindowAt, inWindow = {}, 0, 0
stats.notices, stats.problems = {}, {}
local retried = {}
-- The game refuses addon messages while they are locked (for example inside an instance): result 11,
-- Enum.SendAddonMessageResult.AddOnMessageLockdown. Not an error and not a throttle: keep the messages and
-- try again a little later, without bothering the player.
local LOCKDOWN = (Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown) or 11
local LOCK_PAUSE = 15           -- seconds to wait after a refusal because of the lockdown
local LOCK_TRIES = 80           -- refusals one message survives (about 20 minutes) before it is dropped
local lockedUntil, lockTries = 0, {}

local function Problem(kind, detail)
    local now = time()
    stats.problems[kind] = (stats.problems[kind] or 0) + 1
    stats.lastProblem, stats.lastProblemAt = kind .. ": " .. tostring(detail), now
    if not warnedAt[kind] or now - warnedAt[kind] >= WARN_EVERY then
        warnedAt[kind] = now
        ns.Print(string.format(L["Sharing problem (%s)."], tostring(detail)))
        ns.ReportHint(true)
    end
end

-- Notices of the server about our channel that mean we cannot use it as expected
local function IsProblemNotice(code)
    return code:find("BANNED") or code:find("WRONG_PASSWORD") or code:find("INVALID") or code:find("THROTTLE")
        or code:find("FULL") or code:find("LIMIT") or code:find("MAX") or code:find("NOT_IN") or code:find("MUTED")
        or code:find("NOT_MEMBER")
end

local ScheduleMove          -- defined with the connection code below
local registerPrefix = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
local sendAddonMessage = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage

---------------------------------------------------------------- channel
local function ChannelId()
    local id = GetChannelName(CHANNEL)
    if id and id > 0 then return id end
    return nil
end

local function HideChannel()
    if not ChatFrame_RemoveChannel then return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf then pcall(ChatFrame_RemoveChannel, cf, CHANNEL) end
    end
end

-- Hide the "Joined/Left channel" notices of our channel.
local function NoticeFilter(_, _, ...)
    local channelString, baseName = select(4, ...), select(9, ...)
    if type(channelString) == "string" and not ns.issecret(channelString) and channelString:find(CHANNEL, 1, true) then return true end
    if type(baseName) == "string" and not ns.issecret(baseName) and baseName:find(CHANNEL, 1, true) then return true end
    return false
end
if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE", NoticeFilter)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE_USER", NoticeFilter)
end

-- Timeline for /karma report: what happened to the channel and when (no names, no message contents)
local trace = {}
local function Trace(kind, detail)
    local inst = IsInInstance and (IsInInstance()) or false
    trace[#trace + 1] = string.format("%s %s%s | channel %s | queue %d | instance %s", date("%H:%M:%S"), kind,
        detail and (" " .. tostring(detail)) or "", tostring(ChannelId() or "none"), #queue, tostring(inst))
    while #trace > 40 do table.remove(trace, 1) end
end

---------------------------------------------------------------- sending
local function Pump()
    local id = ChannelId()
    if not id then return end                 -- wait until connected
    if time() < lockedUntil then return end   -- addon messages are locked at the moment
    local msg = table.remove(queue, 1)
    if not msg then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    queued[msg] = nil
    local ok, result = pcall(sendAddonMessage, PREFIX, msg, "CHANNEL", id)
    -- the client may report why a message was refused (0 / true = sent)
    local refused = (not ok) or result == false or (type(result) == "number" and result ~= 0)
    if ok and result == LOCKDOWN then
        stats.locked = (stats.locked or 0) + 1
        if stats.locked % 10 == 1 then Trace("locked by the game (result 11)", "count " .. stats.locked) end
        lockedUntil = time() + LOCK_PAUSE
        lockTries[msg] = (lockTries[msg] or 0) + 1
        if lockTries[msg] < LOCK_TRIES then
            table.insert(queue, 1, msg)       -- keep it, in front: it goes out as soon as the lock is over
            queued[msg] = true
        else
            lockTries[msg] = nil
        end
        return
    end
    lockTries[msg] = nil
    if refused then
        stats.sendRefused = (stats.sendRefused or 0) + 1
        stats.failStreak = (stats.failStreak or 0) + 1
        stats.lastSendResult = ok and tostring(result) or "error"
        Trace("send refused", "result " .. stats.lastSendResult .. ", kind " .. tostring(type(msg) == "string" and msg:match("^[^;]*;([^;]*)") or "?"))
        -- invalid channel (7: it was just renumbered), throttled (3, 8) or a general error (9: seen during a loading screen): try again once, at the front of the queue
        if type(result) == "number" and (result == 7 or result == 3 or result == 8 or result == 9) and not retried[msg] then
            retried[msg] = true
            table.insert(queue, 1, msg)
            queued[msg] = true
        end
        if stats.failStreak == FAIL_STREAK_WARN then Problem("throttled", "messages refused, result " .. stats.lastSendResult) end
    else
        stats.failStreak = 0
        retried[msg] = nil                  -- sent: a later refusal of the same text gets its retry again
    end
    stats.sent = stats.sent + 1
end

local function Enqueue(msg, isQuery)
    if not enabled or queued[msg] then return end
    if isQuery and #queue > 20 then return end
    queue[#queue + 1] = msg
    queued[msg] = true
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, Pump) end
end

local function ReportMsg(target, v)
    local head
    if ns.IsGuildKey(target) then
        head = table.concat({
            PROTO, "GR", target, CatId(v.cat), v.c or v.t, v.t, v.lvl or UnitLevel("player"), v.g or "",
        }, ";")
    else
        if not v.tl then return nil end                       -- older reports without the target's level can't be shared
        head = table.concat({
            PROTO, "R", target, CatId(v.cat), v.c or v.t, v.t, v.lvl or UnitLevel("player"), v.tl, v.g or "", v.tg or "",
        }, ";")
    end
    local tail = ";" .. (v.a or ns.AccountToken(target))
    -- addon messages are limited to 255 bytes: the note gets what is left
    return head .. ";" .. ns.CleanNote(ns.FilterNote(v.note), 250 - #head - 1 - #tail, ns.NOTE_SHORT) .. tail
end

local function Chars(s) return (strlenutf8 or function(x) return #x end)(s) end

-- The second message of a long note, or nil when the report already carries all of it
local function NoteMsg(target, v)
    local guild = ns.IsGuildKey(target)
    if not guild and not v.tl then return nil end
    local prefix = table.concat({ PROTO, guild and "GN" or "N", target, v.c or v.t, v.t }, ";") .. ";"
    local full = ns.CleanNote(ns.FilterNote(v.note), 250 - #prefix)
    if Chars(full) <= ns.NOTE_SHORT then return nil end
    return prefix .. full
end

---------------------------------------------------------------- public (called by the rest of the addon)
function Sync.OnReport(target)
    local byTarget = ns.Store(target)[target]
    local v = byTarget and byTarget[ns.me]
    local msg = v and ReportMsg(target, v)
    if msg then Enqueue(msg) end
    local note = msg and NoteMsg(target, v)
    if note then Enqueue(note) end
end

function Sync.OnRemove(target, created, modified)
    Enqueue(table.concat({ PROTO, ns.IsGuildKey(target) and "GD" or "D", target, created, modified }, ";"))
end

function Sync.Query(target)
    if not enabled or not target then return end
    local now = time()
    if queriedAt[target] and now - queriedAt[target] < QUERY_COOLDOWN then return end
    queriedAt[target] = now
    stats.queriesOut = stats.queriesOut + 1
    Enqueue(table.concat({ PROTO, ns.IsGuildKey(target) and "GQ" or "Q", target }, ";"), true)
end

function Sync.Status()
    return enabled, ChannelId() ~= nil, #queue
end

-- For /karma report: counters since login (no names, no content)
function Sync.Stats()
    local out = {}
    for k, v in pairs(stats) do out[k] = v end
    out.enabled, out.connected, out.queued = enabled, ChannelId() ~= nil, #queue
    out.channelId = ChannelId()
    out.trace = trace
    return out
end

-- Tell the others which version this is (once at the login sync, then every two hours while connected)
local VERSION_EVERY = 7200
local versionTicker
local function SendVersion()
    if enabled and ns.version and ns.ParseVersion(ns.version) then
        Enqueue(table.concat({ PROTO, "V", ns.version }, ";"), true)
    end
end
function Sync.AnnounceVersion()
    SendVersion()
    if not versionTicker then versionTicker = C_Timer.NewTicker(VERSION_EVERY, SendVersion) end
end

-- Ask the other users what they know about the people and guild that matter to you right now:
-- yourself, your guild, your group and the players you played with lately. Spread over time (the
-- send queue handles one message per second). force = ignore the "asked recently" memory.
local LOGIN_QUERIES = 30
function Sync.LoginSync(force)
    if not enabled or not ChannelId() then return 0 end
    local keys, seen = {}, {}
    local function Add(k)
        if k and not seen[k] and #keys < LOGIN_QUERIES then seen[k] = true; keys[#keys + 1] = k end
    end
    Add(ns.me)
    local g = ns.UnitGuild("player")
    if g then Add(ns.GuildKey(g)) end
    if IsInGroup() then
        local n = GetNumGroupMembers() or 0
        for i = 1, n do
            local unit = IsInRaid() and ("raid" .. i) or ("party" .. i)
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then Add(ns.UnitKey(unit)) end
        end
    end
    local recent = {}
    for key, e in pairs(ns.db.played) do recent[#recent + 1] = { key, e.t or 0 } end
    table.sort(recent, function(a, b) return a[2] > b[2] end)
    for _, item in ipairs(recent) do Add(item[1]) end
    for i, key in ipairs(keys) do
        if force then queriedAt[key] = nil end
        C_Timer.After((i - 1) * 1.5, function() Sync.Query(key) end)
    end
    Sync.AnnounceVersion()
    stats.loginSyncAt, stats.loginQueries = time(), #keys
    Trace("login sync started", #keys .. " queries")
    return #keys
end

---------------------------------------------------------------- receiving
local RULESETS = { normal = true, pvp = true, rp = true, rppvp = true, hc = true }

local function ValidName(s)
    return type(s) == "string" and #s >= 2 and #s <= 48 and not s:find("[;%c%s#|]")
end

-- "Guild Name#ruleset". Only guilds of OUR ruleset are accepted: rulesets are
-- separate worlds, so everything else is noise (and cheaper to ignore).
local function ValidGuildKey(s)
    if type(s) ~= "string" or #s < 3 or #s > 70 or s:find("[;%c|]") then return false end
    local name, rs = s:match("^(.+)#(%a+)$")
    if not name or name:find("#", 1, true) or name:find("^%s") or name:find("%s$") then return false end
    if not RULESETS[rs] then return false end
    local mine = ns.Ruleset()
    if mine ~= "unknown" and rs ~= mine then return false end
    return true
end

local function ValidHash(s)
    return s == "" or (type(s) == "string" and s:find("^%x%x%x%x%x%x%x%x$") ~= nil)
end

local function ValidTime(n)
    return n and n > 1600000000 and n < 4000000000
end

local function TakeToken(from)
    local now = GetTime()
    local b = buckets[from]
    if not b then b = { tokens = BUCKET_SIZE, t = now }; buckets[from] = b end
    b.tokens = math.min(BUCKET_SIZE, b.tokens + (now - b.t) * BUCKET_RATE)
    b.t = now
    if b.tokens < 1 then return false end
    b.tokens = b.tokens - 1
    return true
end

local function Counts()
    if not counts then
        counts = {}
        for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
            for _, t in pairs(store) do
                for reviewer in pairs(t) do counts[reviewer] = (counts[reviewer] or 0) + 1 end
            end
        end
    end
    return counts
end

local function Changed(target)
    stats.accepted = stats.accepted + 1
    if ns.NotifyDataChanged then ns.NotifyDataChanged(target) end
    if ns.CheckGroup and IsInGroup() then ns.CheckGroup() end
end

-- Whole notes that arrived before their report (kept for a short while): key "from;target;created;modified" -> { note, at }
local pendingNotes, pendingCount = {}, 0
local function NoteKey(from, target, c, t) return from .. ";" .. target .. ";" .. c .. ";" .. t end

local function KeepPending(key, note)
    local now = time()
    for k, p in pairs(pendingNotes) do
        if now - p.at > 60 then pendingNotes[k] = nil; pendingCount = pendingCount - 1 end
    end
    if pendingCount >= 30 then return end
    if not pendingNotes[key] then pendingCount = pendingCount + 1 end
    pendingNotes[key] = { note = note, at = now }
end

-- The whole note of a report (second message). It is attached to the report of the same sender, target and times.
local function HandleNote(guild, from, target, c, t, note)
    if guild then
        if not ValidGuildKey(target) then return end
    elseif not ValidName(target) then
        return
    end
    if not (c and t) or type(note) ~= "string" or note == "" then return end
    c, t = math.floor(c), math.floor(t)
    local clean = ns.CleanNote(note)
    if clean == "" then return end
    local byTarget = (guild and ns.db.gvotes or ns.db.votes)[target]
    local existing = byTarget and byTarget[from]
    if existing and (existing.c or existing.t) == c and existing.t == t then
        if existing.note ~= clean then
            existing.note = clean
            stats.notesJoined = (stats.notesJoined or 0) + 1
            Changed(target)
        end
    else
        KeepPending(NoteKey(from, target, c, t), clean)
        stats.notesWaiting = (stats.notesWaiting or 0) + 1
    end
end

-- A report about a player (guild = false) or a guild (guild = true).
-- The sender is at the limit: the oldest report of theirs goes. Returns false if there was none to remove.
local evictNotified = false
local function EvictOldest(from)
    local oldest, oldestT, oldestStore, oldestTarget
    for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
        for target, byReviewer in pairs(store) do
            local v = byReviewer[from]
            if v and (not oldest or (v.c or v.t or 0) < oldestT) then
                oldest, oldestT, oldestStore, oldestTarget = v, v.c or v.t or 0, store, target
            end
        end
    end
    if not oldest then return false end
    local byReviewer = oldestStore[oldestTarget]
    byReviewer[from] = nil
    if not next(byReviewer) then
        oldestStore[oldestTarget] = nil
        if oldestStore == ns.db.votes and oldestTarget ~= ns.me then ns.db.profiles[oldestTarget] = nil end
    end
    stats.evicted = (stats.evicted or 0) + 1
    if ns.NotifyDataChanged then ns.NotifyDataChanged(oldestTarget) end
    if not evictNotified then
        evictNotified = true
        ns.Print(string.format(L["A user has more than %d reports stored here, so the oldest of theirs was replaced. This is not expected: please report it on Discord with the debug report, so that the limit can be reviewed."], Sync.maxPerSender))
    end
    return true
end

local function HandleReport(guild, from, target, catId, c, t, lvl, tl, g, tg, note, token)
    -- A category this version does not know (a newer version added it) is stored but not counted or shown, so it is
    -- there when the addon is updated. Only its shape is checked.
    local cat = ns.CAT_BY_ID[catId]
    if not cat and not (type(catId) == "string" and #catId <= 24 and catId:find("^[%a_][%w_]*$")) then return end
    if not (c and t and lvl) then return end
    if cat and cat.scope ~= (guild and "guild" or "player") then return end      -- right kind of category
    if guild then
        if not ValidGuildKey(target) then return end
    else
        if not ValidName(target) or target == from then return end       -- no self-reports
    end
    if not (ValidHash(g) and ValidHash(tg)) then return end
    token = ValidHash(token) and token or ""                              -- optional, lenient
    c, t, lvl = math.floor(c), math.floor(t), math.floor(lvl)
    if lvl < ns.MinReviewerLevel() or lvl > 200 then return end          -- reviewer level rule
    if guild then
        tl = nil
    else                                                                 -- ... and a similar level as the target
        if not tl then return end
        tl = math.floor(tl)
        if tl < 1 or tl > 200 or not ns.LevelsMatch(lvl, tl) then return end
    end
    local now = time()
    if not (ValidTime(c) and ValidTime(t)) or t < c then return end
    if c > now + CLOCK_SKEW or t > now + CLOCK_SKEW then return end
    if t - c > ns.REVIEW_COOLDOWN then return end                        -- edits only inside the 1h window
    if now - t > ns.DECAY_END then return end                            -- expired: it would count for nothing

    local store = guild and ns.db.gvotes or ns.db.votes
    local byTarget = store[target]
    local existing = byTarget and byTarget[from]
    if token ~= "" and byTarget then                                     -- one voice per account and target
        for reviewer, v in pairs(byTarget) do
            if reviewer ~= from and v.a == token then return end
        end
    end
    if existing then
        local ec = existing.c or existing.t
        if c < ec then return end                                        -- stale
        if c == ec then
            if t <= existing.t then return end                           -- same report, not newer
        elseif c - ec < ns.REVIEW_COOLDOWN then
            return                                                       -- new report too soon: one per hour
        end
    else
        local n = Counts()
        if (n[from] or 0) >= Sync.maxPerSender then
            if not EvictOldest(from) then return end                      -- the count stays: one out, one in
        else
            n[from] = (n[from] or 0) + 1
        end
    end

    store[target] = byTarget or {}
    store[target][from] = {
        cat = cat and cat.id or catId, note = ns.CleanNote(note, nil, ns.NOTE_SHORT), t = t, c = c, lvl = lvl, tl = tl,
        g = g, tg = tg, a = (token ~= "") and token or nil, remote = true,
    }
    local waiting = pendingNotes[NoteKey(from, target, c, t)]       -- the whole note came first
    if waiting then
        store[target][from].note = waiting.note
        pendingNotes[NoteKey(from, target, c, t)] = nil
        pendingCount = pendingCount - 1
    end
    Changed(target)
end

local function HandleRemove(guild, from, target, c, t)
    if guild then
        if not ValidGuildKey(target) then return end
    elseif not ValidName(target) then
        return
    end
    if not (c and t) then return end
    local store = guild and ns.db.gvotes or ns.db.votes
    local byTarget = store[target]
    local existing = byTarget and byTarget[from]
    if not existing then return end
    if (existing.c or existing.t) ~= math.floor(c) or math.floor(t) < existing.t then return end
    byTarget[from] = nil
    if Counts()[from] then Counts()[from] = Counts()[from] - 1 end
    if not next(byTarget) then
        store[target] = nil
        if not guild and target ~= ns.me then ns.db.profiles[target] = nil end
    end
    Changed(target)
end

local function HandleQuery(guild, target)
    if guild then
        if not ValidGuildKey(target) then return end
    elseif not ValidName(target) or target == ns.me then
        return
    end
    local byTarget = (guild and ns.db.gvotes or ns.db.votes)[target]
    if not (byTarget and byTarget[ns.me]) then return end                -- only first-hand answers
    local now = time()
    if replyPending[target] or (repliedAt[target] and now - repliedAt[target] < REPLY_COOLDOWN) then return end
    replyPending[target] = true
    C_Timer.After(1 + math.random() * 3, function()       -- jitter: spread replies
        replyPending[target] = nil
        repliedAt[target] = time()
        Sync.OnReport(target)
    end)
end

local function OnMessage(text, sender)
    local ver, kind, a, b, c, d, e, f, g, h, i, j = strsplit(";", text)
    if ver ~= PROTO then return end
    -- on Forever the sender is "Name Surname"; FullName turns it into the key "Name-Surname"
    local from = ns.FullName(sender)
    if not from then return end
    local myName = UnitName and UnitName("player")
    -- my own messages come back through the channel
    local mine = from == ns.me
    if not mine and myName and ns.me and not ns.me:find("-", 1, true) and from:sub(1, #myName + 1) == myName .. "-" then
        mine = true                                  -- my key lacks the surname but this is clearly me
        stats.meWithoutSurname = true
    end
    if mine then stats.selfEcho = (stats.selfEcho or 0) + 1; return end
    stats.senderShape = stats.senderShape or (from:find("-", 1, true) and "name + surname" or "name only")
    stats.received = stats.received + 1
    if not TakeToken(from) then stats.dropped = stats.dropped + 1; return end
    if kind == "R" then
        HandleReport(false, from, a, b, tonumber(c), tonumber(d), tonumber(e), tonumber(f), g, h, i, j)
    elseif kind == "GR" then
        HandleReport(true, from, a, b, tonumber(c), tonumber(d), tonumber(e), nil, f, "", g, h)
    elseif kind == "N" then
        HandleNote(false, from, a, tonumber(b), tonumber(c), d)
    elseif kind == "GN" then
        HandleNote(true, from, a, tonumber(b), tonumber(c), d)
    elseif kind == "D" then
        HandleRemove(false, from, a, tonumber(b), tonumber(c))
    elseif kind == "GD" then
        HandleRemove(true, from, a, tonumber(b), tonumber(c))
    elseif kind == "V" then
        if ns.OnPeerVersion then ns.OnPeerVersion(from, a) end
    elseif kind == "Q" then
        stats.queriesIn = stats.queriesIn + 1
        HandleQuery(false, a)
    elseif kind == "GQ" then
        stats.queriesIn = stats.queriesIn + 1
        HandleQuery(true, a)
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("PLAYER_LOGOUT")
pcall(frame.RegisterEvent, frame, "LOADING_SCREEN_ENABLED")
pcall(frame.RegisterEvent, frame, "LOADING_SCREEN_DISABLED")
frame:SetScript("OnEvent", function(_, event, prefix, text, dist, sender, _, _, _, _, baseName)
    if event == "PLAYER_LOGOUT" then
        -- leave on the way out so the server has nothing to restore (ahead of General and Trade) at the next login
        if enabled and ChannelId() and LeaveChannelByName then pcall(LeaveChannelByName, CHANNEL) end
        return
    end
    if event == "LOADING_SCREEN_ENABLED" then lockedUntil = math.max(lockedUntil, time() + 30); return end   -- the game refuses messages while it loads
    if event == "LOADING_SCREEN_DISABLED" then lockedUntil = time() + 3; if enabled then Trace("loading screen over") end; return end
    if not enabled then return end
    if event == "ZONE_CHANGED_NEW_AREA" then
        Trace("zone change")
        C_Timer.After(2, function() Trace("2 s after the zone change") end)
        if ChannelId() then ScheduleMove(5) end
        return
    end
    if event == "CHAT_MSG_CHANNEL_NOTICE" then
        -- prefix = notice code, text = player, dist = language, sender = channel string, baseName = channel name
        local code = type(prefix) == "string" and not ns.issecret(prefix) and prefix or nil
        local chan = type(sender) == "string" and not ns.issecret(sender) and sender or ""
        local base = type(baseName) == "string" and not ns.issecret(baseName) and baseName or ""
        if code and (chan:find(CHANNEL, 1, true) or base:find(CHANNEL, 1, true)) then
            stats.notices[code] = (stats.notices[code] or 0) + 1
            Trace("channel notice", code)
            if IsProblemNotice(code) then Problem("channel", code) end
        end
        return
    end
    do   -- incoming traffic per minute
        local now = time()
        if now - inWindowAt >= 60 then
            stats.peakPerMinute = math.max(stats.peakPerMinute or 0, inWindow)
            inWindowAt, inWindow = now, 0
        end
        inWindow = inWindow + 1
        if inWindow == TRAFFIC_WARN then Problem("traffic", "very high incoming traffic") end
    end
    if ns.issecret(prefix) or ns.issecret(text) or ns.issecret(dist) or ns.issecret(sender) then return end
    if prefix ~= PREFIX or dist ~= "CHANNEL" or type(text) ~= "string" or type(sender) ~= "string" then return end
    local ok, err = pcall(OnMessage, text, sender)
    if not ok then stats.errors = stats.errors + 1; ns.LogError("sync", err) end
end)

---------------------------------------------------------------- connection
local function Announce()
    if announced then return end
    announced = true
    local mine = {}
    for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
        for target, byTarget in pairs(store) do
            local v = byTarget[ns.me]
            if v and ns.AgeWeight(v.t) > 0 then mine[#mine + 1] = { target, v.t } end
        end
    end
    table.sort(mine, function(x, y) return x[2] > y[2] end)
    for i = 1, math.min(#mine, ANNOUNCE_MAX) do Sync.OnReport(mine[i][1]) end
end

-- The channel is joined as a TEMPORARY channel: the server does not remember it, so at the next login the game's own
-- channels (General, Trade...) get their usual numbers first and ours comes after them. A permanent channel
-- (JoinChannelByName, used by older versions) is restored by the server at login in the first free slot and
-- pushes the others down, so an old membership is left once and joined again as a temporary one.
local ourJoin = false

-- Channel numbers are given to the first free slot, and the server restores our channel at login before the game's own
-- channels exist, so it takes a low number and pushes General, Trade... down. Where the client allows it, the channel
-- is moved to the end by swapping it with the next one, one step at a time, which leaves the others in their order.
local moveToken = 0
local function MoveToEnd()
    local swap = C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex
    if not swap then stats.moveUnavailable = true; return end
    for _ = 1, 20 do
        local mine = ChannelId()
        if not mine or not GetChannelList then return end
        local nextId
        local list = { GetChannelList() }
        for i = 1, #list, 3 do
            local id = list[i]
            if type(id) == "number" and id > mine and (not nextId or id < nextId) then nextId = id end
        end
        if not nextId then return end
        local ok = pcall(swap, mine, nextId)
        if not ok then stats.moveFailed = (stats.moveFailed or 0) + 1; return end
        stats.moved = (stats.moved or 0) + 1
        if ChannelId() == mine then stats.moveFailed = (stats.moveFailed or 0) + 1; return end   -- no effect: stop
    end
end

-- Several tries: the other channels join a few seconds after login and again when the zone changes
function ScheduleMove(delay)
    moveToken = moveToken + 1
    local token = moveToken
    C_Timer.After(delay, function() if token == moveToken and enabled then pcall(MoveToEnd) end end)
end

local function Connect(tries)
    if not enabled then return end
    Trace("connect", "try " .. tries)
    if ChannelId() then
        if not ourJoin and tries <= 3 then
            stats.migrated = true
            LeaveChannelByName(CHANNEL)
            C_Timer.After(2, function() Connect(tries + 1) end)
            return
        end
        HideChannel()
        stats.connectedAt = stats.connectedAt or time()
        ScheduleMove(3)
        Announce()
        if not stats.loginSyncAt then C_Timer.After(8, function() Sync.LoginSync() end) end   -- once the channel is up
        return
    end
    if tries > 6 then
        if not stats.joinFailed then stats.joinFailed = true; Problem("join", "could not join the sharing channel") end
        return
    end
    ourJoin = true
    if JoinTemporaryChannel then
        local ok = pcall(JoinTemporaryChannel, CHANNEL)
        if not ok then JoinChannelByName(CHANNEL) end
    else
        JoinChannelByName(CHANNEL)
    end
    HideChannel()
    C_Timer.After(10, function() Connect(tries + 1) end)
end

function Sync.SetEnabled(on, delayed)
    on = on and true or false
    if on == enabled then return end
    enabled = on
    Trace(on and "sharing switched on" or "sharing switched off")
    if on then
        announced = false
        -- join late so the default channels (General, Trade...) keep their numbers
        C_Timer.After(delayed and 10 or 0.5, function() Connect(1) end)
    else
        wipe(queue); wipe(queued)
        if ticker then ticker:Cancel(); ticker = nil end
        if ChannelId() then LeaveChannelByName(CHANNEL) end
    end
end

ns.RegisterModule({
    OnLogin = function()
        if registerPrefix then registerPrefix(PREFIX) end
        -- nothing is sent or received before the player has agreed (Consent.lua)
        if ns.db.settings.consent ~= true or ns.db.settings.sync == false then return end
        Sync.SetEnabled(true, true)
    end,
})
