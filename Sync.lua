-- Karma of Warcraft - Sync: share first-hand reports through a hidden chat channel.
--
-- Protocol v2, one addon message per line, fields separated by ";":
--   2;R;<player>;<cat>;<created>;<modified>;<reviewerLevel>;<reviewerGuildHash>;<targetGuildHash>;<note>;<token>
--   2;D;<player>;<created>;<modified>                      the reviewer removed a player report
--   2;Q;<player>                                           "who has reported <player>?"
--   2;GR;<guildKey>;<cat>;<created>;<modified>;<reviewerLevel>;<reviewerGuildHash>;<note>;<token>
--   2;GD;<guildKey>;<created>;<modified>                   the reviewer removed a guild report
--   2;GQ;<guildKey>                                        "who has reported this guild?"
-- <guildKey> is "Guild Name#ruleset" (e.g. "Nightwatch#pvp").
-- <token> is the LAST field and optional (older clients ignore it): 8 hex characters,
-- SHA-256(accountSecret|target). Receivers keep one report per token and target, so the
-- characters of one account can't vote twice; tokens of different targets can't be linked.
--
-- Trust model: the reviewer is NEVER in the payload; it is the sender, whose
-- name is stamped by the game. So only first-hand reports are accepted and
-- nobody can speak for somebody else. Notes are short and sanitized by both sides.
-- Older clients ignore the guild message kinds they don't know.

local _, ns = ...
local L = ns.L

local PREFIX = "KoW"
local CHANNEL = "KoWSync"
local PROTO = "2"

local SEND_INTERVAL = 1.0      -- seconds between outgoing messages
local QUERY_COOLDOWN = 600     -- don't ask about the same target more than every 10 min
local REPLY_COOLDOWN = 60      -- don't answer queries about the same target more than every minute
local ANNOUNCE_MAX = 40        -- own reports announced after connecting (newest first)
local CLOCK_SKEW = 900         -- tolerated clock difference between users (seconds)
local MAX_PER_SENDER = 300     -- stored reports per reviewer (players and guilds together)
local BUCKET_SIZE, BUCKET_RATE = 40, 2   -- incoming messages per sender: burst, refill per second

local Sync = {}
ns.Sync = Sync

local enabled = false
local announced = false
local queue, queued, ticker = {}, {}, nil
local queriedAt, repliedAt, replyPending, buckets = {}, {}, {}, {}
local counts
local stats = { sent = 0, received = 0, accepted = 0, dropped = 0, queriesIn = 0, queriesOut = 0, errors = 0,
                loginQueries = 0 }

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

---------------------------------------------------------------- sending
local function Pump()
    local id = ChannelId()
    if not id then return end                 -- wait until connected
    local msg = table.remove(queue, 1)
    if not msg then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    queued[msg] = nil
    pcall(sendAddonMessage, PREFIX, msg, "CHANNEL", id)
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
            PROTO, "GR", target, v.cat, v.c or v.t, v.t, v.lvl or UnitLevel("player"), v.g or "",
        }, ";")
    else
        head = table.concat({
            PROTO, "R", target, v.cat, v.c or v.t, v.t, v.lvl or UnitLevel("player"), v.g or "", v.tg or "",
        }, ";")
    end
    local tail = ";" .. (v.a or ns.AccountToken(target))
    -- addon messages are limited to 255 bytes: the note gets what is left
    return head .. ";" .. ns.CleanNote(ns.FilterNote(v.note), 250 - #head - 1 - #tail) .. tail
end

---------------------------------------------------------------- public (called by the rest of the addon)
function Sync.OnReport(target)
    local byTarget = ns.Store(target)[target]
    local v = byTarget and byTarget[ns.me]
    if v then Enqueue(ReportMsg(target, v)) end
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

-- For /karma debug: counters since login (no names, no content)
function Sync.Stats()
    local out = {}
    for k, v in pairs(stats) do out[k] = v end
    out.enabled, out.connected, out.queued = enabled, ChannelId() ~= nil, #queue
    out.channelId = ChannelId()
    return out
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
    stats.loginSyncAt, stats.loginQueries = time(), #keys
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

-- A report about a player (guild = false) or a guild (guild = true).
local function HandleReport(guild, from, target, catId, c, t, lvl, g, tg, note, token)
    local cat = ns.CAT_BY_ID[catId]
    if not (cat and c and t and lvl) then return end
    if cat.scope ~= (guild and "guild" or "player") then return end      -- right kind of category
    if guild then
        if not ValidGuildKey(target) then return end
    else
        if not ValidName(target) or target == from then return end       -- no self-reports
    end
    if not (ValidHash(g) and ValidHash(tg)) then return end
    token = ValidHash(token) and token or ""                              -- optional, lenient
    c, t, lvl = math.floor(c), math.floor(t), math.floor(lvl)
    if lvl < ns.MinReviewerLevel() or lvl > 200 then return end          -- reviewer level rule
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
        if (n[from] or 0) >= MAX_PER_SENDER then return end
        n[from] = (n[from] or 0) + 1
    end

    store[target] = byTarget or {}
    store[target][from] = {
        cat = cat.id, note = ns.CleanNote(note), t = t, c = c, lvl = lvl,
        g = g, tg = tg, a = (token ~= "") and token or nil, remote = true,
    }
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
    local ver, kind, a, b, c, d, e, f, g, h, i = strsplit(";", text)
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
        HandleReport(false, from, a, b, tonumber(c), tonumber(d), tonumber(e), f, g, h, i)
    elseif kind == "GR" then
        HandleReport(true, from, a, b, tonumber(c), tonumber(d), tonumber(e), f, "", g, h)
    elseif kind == "D" then
        HandleRemove(false, from, a, tonumber(b), tonumber(c))
    elseif kind == "GD" then
        HandleRemove(true, from, a, tonumber(b), tonumber(c))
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
frame:SetScript("OnEvent", function(_, _, prefix, text, dist, sender)
    if not enabled then return end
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

local function Connect(tries)
    if not enabled then return end
    if ChannelId() then
        HideChannel()
        stats.connectedAt = stats.connectedAt or time()
        Announce()
        if not stats.loginSyncAt then C_Timer.After(8, function() Sync.LoginSync() end) end   -- once the channel is up
        return
    end
    if tries > 6 then return end
    JoinChannelByName(CHANNEL)
    HideChannel()
    C_Timer.After(10, function() Connect(tries + 1) end)
end

function Sync.SetEnabled(on, delayed)
    on = on and true or false
    if on == enabled then return end
    enabled = on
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
        if ns.db.settings.sync == false then return end
        if not ns.db.settings.syncNoticeV2 then
            ns.db.settings.syncNoticeV2 = true
            ns.Print(L["Your reports, including the short note, are now shared with other Karma of Warcraft users. Turn sharing off with /karma sync off."])
        end
        Sync.SetEnabled(true, true)
    end,
})
