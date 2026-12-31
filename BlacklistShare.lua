-- Karma of Warcraft - sharing the blacklist
-- Nothing here is automatic. The player chooses to offer his list (to one player, the group, the raid or the guild); whoever
-- receives it sees a window and accepts or declines. The names that are accepted are added to the end of the receiver's own
-- list; the ones he already has are left alone. Own addon prefix, apart from the reports of the sync (Sync.lua).
--
-- Messages (the prefix is KoWB; "1" is the version of this protocol):
--   2;H;<id>;<names>;<chunks>        an offer: how many names, in how many messages
--   2;D;<id>;<n>;<entry>;<entry>...  message n of the offer; an entry is "Name Surname" or "Name Surname=Origin" (Origin is
--                                    "D" for Discord Community Server, or the character that first listed the name)
local _, ns = ...
local L = ns.L

local Share = {}
ns.BlacklistShare = Share

local PREFIX = "KoWB"
local VERSION = "2"
Share.MAX_NAMES = 300              -- names in one offer (private constants, the same for everybody)
local MAX_CHUNKS = 80              -- messages in one offer that we accept to receive
local SEND_CHUNKS = 60             -- messages in one offer that we send (the rest of a very long list is left out)
local CHUNK_BYTES = 225            -- bytes of names in one message (the limit of an addon message is 255)
local SEND_GAP = 0.5               -- seconds between two messages of ours
local ASSEMBLE = 90                -- seconds to receive a whole offer, then it is dropped
local MAX_ASSEMBLING = 5           -- offers that are being received at the same time
local MAX_PENDING = 3              -- offers waiting for an answer (the others are dropped without a word)
local DECLINED_QUIET = 600         -- seconds without new offers from somebody whose offer was declined
local SEND_COOLDOWN = 20           -- seconds between two offers of ours
local DIST_OK = { WHISPER = true, PARTY = true, RAID = true, GUILD = true, INSTANCE_CHAT = true }

local registerPrefix = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
local sendAddonMessage = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage

local assembling = {}              -- "sender|id" -> { from, names, chunks, got = {}, n, t, dist }
local pending = {}                 -- offers waiting for an answer: { from, names, new, dist }
local current                      -- the offer the window is showing
local declinedAt = {}              -- sender key -> time of the last decline
local stats = { sent = 0, offersIn = 0, accepted = 0, declined = 0, dropped = 0, lastResult = nil }
Share.stats = stats

local function Settings()
    ns.db.blacklist = ns.db.blacklist or { text = "" }
    return ns.db.blacklist
end

-- Can others offer me their list? On by default; it is only an offer, the player answers each one.
function Share.ReceiveEnabled()
    return ns.db ~= nil and Settings().receive ~= false
end

---------------------------------------------------------------- sending
local lastSendAt = 0

local function Chunks(names)
    local out, cur, size = {}, {}, 0
    for _, name in ipairs(names) do
        local add = #name + 1
        if size + add > CHUNK_BYTES and #cur > 0 then out[#out + 1] = cur; cur, size = {}, 0 end
        cur[#cur + 1] = name
        size = size + add
    end
    if #cur > 0 then out[#out + 1] = cur end
    return out
end

local function NewId()
    return string.format("%06x", math.random(0, 0xFFFFFF))
end

-- Offers the list. kind: "WHISPER", "PARTY", "RAID", "INSTANCE_CHAT" or "GUILD"; target: the name for a whisper.
-- Returns true, or false and the reason ("empty", "wait", "api").
function Share.Offer(kind, target)
    if not DIST_OK[kind] then return false, "api" end
    local names = ns.Blacklist.ShareList(Share.MAX_NAMES)
    if #names == 0 then return false, "empty" end
    local now = GetTime and GetTime() or 0
    if lastSendAt > 0 and now - lastSendAt < SEND_COOLDOWN then return false, "wait", math.ceil(SEND_COOLDOWN - (now - lastSendAt)) end
    lastSendAt = now
    local chunks = Chunks(names)
    while #chunks > SEND_CHUNKS do                              -- a very long list: the rest is left out
        names = {}
        table.remove(chunks)
        for _, c in ipairs(chunks) do for _, e in ipairs(c) do names[#names + 1] = e end end
    end
    local id = NewId()
    local queue = { string.format("%s;H;%s;%d;%d", VERSION, id, #names, #chunks) }
    for i, c in ipairs(chunks) do
        queue[#queue + 1] = string.format("%s;D;%s;%d;%s", VERSION, id, i, table.concat(c, ";"))
    end
    local i, failed = 1, 0
    local function Next()
        if i > #queue then return end
        local ok, result = pcall(sendAddonMessage, PREFIX, queue[i], kind, target)
        stats.lastResult = ok and result or "error"
        -- the result is 0 / true when the message went; anything else is a refusal (throttled, locked in a fight...)
        local good = ok and (result == nil or result == 0 or result == true or (Enum and Enum.SendAddonMessageResult and result == Enum.SendAddonMessageResult.Success))
        if good then
            stats.sent = stats.sent + 1
            i, failed = i + 1, 0
            if i <= #queue then C_Timer.After(SEND_GAP, Next) end
        else
            failed = failed + 1
            if failed >= 4 then
                ns.Print(L["The blacklist could not be sent: the game refused the messages. Try again in a moment."])
                return
            end
            C_Timer.After(2, Next)
        end
    end
    Next()
    return true, #names
end

-- The way to send to the group the player is in.
function Share.GroupKind()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- what the buttons call: scope = "group" | "raid" | "guild" | "player" (name for a player)
function Share.OfferTo(scope, name)
    local kind, target
    if scope == "player" then
        local key = name and ns.FullName(name)
        if not key or not key:find("-", 1, true) then ns.Print(L["Write the name and the surname of the player."]); return false end
        if key == ns.me then ns.Print(L["That is you."]); return false end
        kind, target = "WHISPER", ns.ShortName(key)
    elseif scope == "guild" then
        if not (IsInGuild and IsInGuild()) then ns.Print(L["You are not in a guild."]); return false end
        kind = "GUILD"
    elseif scope == "raid" then
        if not (IsInRaid and IsInRaid()) then ns.Print(L["You are not in a raid."]); return false end
        kind = Share.GroupKind()
    else
        if not Share.GroupKind() or (IsInRaid and IsInRaid()) then ns.Print(L["You are not in a group."]); return false end
        kind = Share.GroupKind()
    end
    local ok, a, b = Share.Offer(kind, target)
    if ok then
        ns.Print(string.format(L["Your blacklist (%d names) was offered. Whoever receives it chooses whether to accept."], a))
        if a < ns.Blacklist.Count() then
            ns.Print(string.format(L["Only the first %d names are offered."], a))
        end
    elseif a == "empty" then ns.Print(L["Your blacklist is empty."])
    elseif a == "wait" then ns.Print(string.format(L["Wait %d seconds before offering it again."], b or SEND_COOLDOWN))
    end
    return ok
end

---------------------------------------------------------------- receiving
local function Quiet()
    return not (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function KeyOfSender(sender)
    if type(sender) ~= "string" or sender == "" then return nil end
    local key = ns.FullName(sender)
    if not key or not key:find("-", 1, true) then return nil end
    return key
end

local function IgnoredByGame(key)
    local ok, r = pcall(function()
        if C_FriendList and C_FriendList.IsIgnored then return C_FriendList.IsIgnored(ns.ShortName(key)) end
    end)
    return ok and r == true
end

local ShowNext

local function Done(accepted)
    local o = current
    current = nil
    if o then
        if accepted then stats.accepted = stats.accepted + 1 else stats.declined = stats.declined + 1; declinedAt[o.from] = time() end
    end
    C_Timer.After(0.5, ShowNext)
end

local function Setup()
    if StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSHARE"] then return end
    StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSHARE"] = {
        text = "%s",
        button1 = ACCEPT or "Accept", button2 = DECLINE or "Decline",
        OnAccept = function()
            local o = current
            if o then
                local added, had = ns.Blacklist.AddMany(o.names, ns.ShortName(o.from))
                ns.Print(string.format(L["%d names added to your blacklist from %s (%d were already there)."], added, ns.ShortName(o.from), had))
                if ns.Blacklist.SyncIgnore then ns.Blacklist.SyncIgnore() end
                if ns.RefreshWindow then pcall(ns.RefreshWindow) end
                if ns.CheckGroup then ns.CheckGroup() end
            end
            Done(true)
        end,
        OnCancel = function(_, _, reason)
            if reason == "override" then return end
            Done(false)
        end,
        timeout = 0, whileDead = false, hideOnEscape = true, preferredIndex = 3,
    }
end

local tries = 0
ShowNext = function()
    if current then return end
    local o = table.remove(pending, 1)
    if not o then tries = 0; return end
    if not Quiet() and tries < 40 then                          -- not in the middle of a fight
        table.insert(pending, 1, o)
        tries = tries + 1
        C_Timer.After(3, ShowNext)
        return
    end
    tries = 0
    current = o
    Setup()
    local first = string.format(L["%s wants to share their blacklist with you"], ns.ShortName(o.from))
    local second = string.format(L["%d names, %d of them new to your list."], #o.names, o.new)
    local ok = pcall(StaticPopup_Show, "KARMAOFWARCRAFT_BLACKLISTSHARE", first .. "\n\n" .. second)
    if not ok then current = nil end
end

local function Complete(a)
    assembling[a.key] = nil
    local from = a.from
    -- somebody on my own list, or ignored in the game, does not get to ask me anything
    if ns.Blacklist.Listed(from) or IgnoredByGame(from) then stats.dropped = stats.dropped + 1; return end
    local names = ns.Blacklist.Clean(a.names)
    if #names == 0 then stats.dropped = stats.dropped + 1; return end
    if #pending >= MAX_PENDING then stats.dropped = stats.dropped + 1; return end
    for _, p in ipairs(pending) do if p.from == from then stats.dropped = stats.dropped + 1; return end end
    if current and current.from == from then stats.dropped = stats.dropped + 1; return end
    local new = 0
    for _, n in ipairs(names) do if not ns.Blacklist.Listed(ns.FullName(n.name)) then new = new + 1 end end
    if new == 0 then stats.dropped = stats.dropped + 1; return end            -- nothing new: nothing to ask
    pending[#pending + 1] = { from = from, names = names, new = new, dist = a.dist }
    stats.offersIn = stats.offersIn + 1
    ShowNext()
end

local function Expire()
    local now = time()
    for k, a in pairs(assembling) do
        if now - a.t > ASSEMBLE then assembling[k] = nil; stats.dropped = stats.dropped + 1 end
    end
end

local function OnMessage(text, dist, sender)
    if not Share.ReceiveEnabled() then return end
    if not DIST_OK[dist] then return end
    local from = KeyOfSender(sender)
    if not from or from == ns.me then return end
    local ver, kind, id, a, b = strsplit(";", text, 5)
    if ver ~= VERSION or not id or #id ~= 6 or not id:find("^%x+$") then return end
    Expire()
    local key = from .. "|" .. id
    if kind == "H" then
        local total, chunks = tonumber(a), tonumber(b)
        if not total or not chunks or chunks < 1 or chunks > MAX_CHUNKS or total < 1 or total > Share.MAX_NAMES then return end
        if declinedAt[from] and time() - declinedAt[from] < DECLINED_QUIET then stats.dropped = stats.dropped + 1; return end
        local count = 0
        for _ in pairs(assembling) do count = count + 1 end
        if count >= MAX_ASSEMBLING or assembling[key] then stats.dropped = stats.dropped + 1; return end
        assembling[key] = { key = key, from = from, names = {}, chunks = chunks, got = {}, n = 0, t = time(), dist = dist, total = total }
    elseif kind == "D" then
        local asm = assembling[key]
        local n = tonumber(a)
        if not asm or not n or n < 1 or n > asm.chunks or asm.got[n] or asm.dist ~= dist then return end
        local rest = text:match("^[^;]*;[^;]*;[^;]*;[^;]*;(.*)$")
        if not rest or rest == "" then return end
        asm.got[n] = true
        asm.n = asm.n + 1
        for name in string.gmatch(rest, "[^;]+") do
            if #asm.names < Share.MAX_NAMES then asm.names[#asm.names + 1] = name end
        end
        if asm.n >= asm.chunks then Complete(asm) end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, event, prefix, text, dist, sender)
    if event ~= "CHAT_MSG_ADDON" then return end
    if ns.issecret(prefix) or ns.issecret(text) or ns.issecret(dist) or ns.issecret(sender) then return end
    if prefix ~= PREFIX or type(text) ~= "string" or type(dist) ~= "string" or #text > 255 then return end
    local ok, err = pcall(OnMessage, text, dist, sender)
    if not ok then ns.LogError("BlacklistShare", err) end
end)

function Share.Status()
    local a = 0
    for _ in pairs(assembling) do a = a + 1 end
    return stats, #pending, a
end

-- for the tests
function Share.Reset()
    assembling, pending, current, declinedAt = {}, {}, nil, {}
    lastSendAt = 0
end

ns.RegisterModule({
    OnLogin = function()
        if registerPrefix then pcall(registerPrefix, PREFIX) end
    end,
})
