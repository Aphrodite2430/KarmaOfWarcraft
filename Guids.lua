-- Karma of Warcraft - recognise a renamed character, on this computer only.
-- Reports follow the NAME of a character (the game has no realms: "Name Surname"). The game also has an identifier of
-- each character that does not change with the name. Here we remember, locally, which identifier went with which name
-- for the players you meet. If the same identifier shows up with another name, we note "formerly X" on both pages
-- and carry over your "played with" time, so you can still rate the person you played with.
-- Nothing here is sent to anybody, and the shared reports are not touched: they stay with the name they were written for.
-- Only the part of the identifier that belongs to the character is used; the debug report shows its shape, never its value.
local _, ns = ...
local L = ns.L

local Guids = {}
ns.Guids = Guids

local MAX_IDS = 1500
local KEEP = 90 * 86400            -- an identifier is forgotten after 90 days without seeing the player
local KEEP_RENAMES = 365 * 86400
local MAX_RENAMES = 200
local MAX_LOG = 20

local stats = {}                   -- this session: what the game gave us, by where the unit came from
local function Stat(source)
    stats[source] = stats[source] or { read = 0, secret = 0, none = 0, other = 0 }
    return stats[source]
end
Guids.stats = stats
Guids.shapes = {}                  -- source -> "Player, server id 4 digits, id 8 characters"

local function Db()
    local d = ns.db
    d.guids = d.guids or {}        -- id -> { k = key, s = server part, t = last seen }
    d.guidKeys = d.guidKeys or {}  -- key -> id (the reverse, to see a name taken by somebody else)
    d.renames = d.renames or {}    -- new key -> { from = old key, t = time }
    d.renamedTo = d.renamedTo or {}-- old key -> new key
    d.guidLog = d.guidLog or {}    -- what happened, without names: { t, kind, mine, source, tail }
    return d
end

local function Log(kind, mine, source, uid)
    local d = Db()
    d.guidLog[#d.guidLog + 1] = { t = time(), kind = kind, mine = mine and true or false, source = source, tail = uid:sub(-4) }
    while #d.guidLog > MAX_LOG do table.remove(d.guidLog, 1) end
end

local function SourceOf(unit)
    if unit == "player" then return "self" end
    if unit == "NPC" then return "trade" end
    if type(unit) == "string" and (unit:find("^party") or unit:find("^raid")) then return "group" end
    return "look"                  -- target, mouseover, the unit of a tooltip...
end

-- Carry what we know about the old name over to the new one.
local function Carry(old, new)
    local d = ns.db
    local po = d.played and d.played[old]
    if po then
        local pn = d.played[new]
        if pn then
            pn.secs = (pn.secs or 0) + (po.secs or 0)
            pn.t = math.max(pn.t or 0, po.t or 0)
        else
            local copy = {}
            for k, v in pairs(po) do copy[k] = v end
            d.played[new] = copy
        end
        d.played[old] = nil
    end
    local lr = d.lastRated and d.lastRated[old]
    if lr and (not d.lastRated[new] or d.lastRated[new] < lr) then d.lastRated[new] = lr end
end

local function Renamed(old, new, kind, mine, source, uid)
    local d = Db()
    d.renames[old], d.renamedTo[new] = nil, nil                  -- a name that goes back, or that is left again
    for k, v in pairs(d.renamedTo) do if v == old then d.renamedTo[k] = new end end   -- a -> b -> c: a is now c
    d.renames[new] = { from = old, t = time() }
    d.renamedTo[old] = new
    local n = 0
    for _ in pairs(d.renames) do n = n + 1 end
    if n > MAX_RENAMES then
        local oldestK, oldestT
        for k, r in pairs(d.renames) do
            if not oldestT or r.t < oldestT then oldestK, oldestT = k, r.t end
        end
        if oldestK then d.renamedTo[d.renames[oldestK].from] = nil; d.renames[oldestK] = nil end
    end
    Carry(old, new)
    Log(kind, mine, source, uid)
    if ns.db.myChars and ns.db.myChars[old] and new == ns.me then ns.db.myChars[new] = true end
    ns.Print(string.format(L["%s is the same character as %s: the name changed. Your play time together was carried over."],
        ns.ShortName(new), ns.ShortName(old)))
    if ns.DebugAsk then ns.DebugAsk.Request("rename") end
    if ns.RefreshWindow then pcall(ns.RefreshWindow) end
end

-- Called with a unit whose key we have just built (from CacheProfile).
function Guids.Seen(key, unit)
    if not (ns.db and key and unit) then return end
    local source = SourceOf(unit)
    local s = Stat(source)
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or guid == nil then s.none = s.none + 1; return end
    if type(guid) ~= "string" or ns.issecret(guid) then s.secret = s.secret + 1; return end
    local kind, server, uid = strsplit("-", guid)
    if kind ~= "Player" or not uid or uid == "" then s.other = s.other + 1; return end
    s.read = s.read + 1
    if not Guids.shapes[source] then
        Guids.shapes[source] = string.format("Player, server part %d chars, id %d chars, %s", #(server or ""), #uid,
            uid:find("^%x+$") and "hex" or "not hex")
    end
    local d = Db()
    local now = time()
    local e = d.guids[uid]
    local oldUid = d.guidKeys[key]
    if oldUid and oldUid ~= uid then
        -- the name is now carried by somebody else: the old note "now X" is no longer true for this name
        d.renamedTo[key] = nil
        Log("reused", false, source, uid)
    end
    d.guidKeys[key] = uid
    if not e then
        d.guids[uid] = { k = key, s = server, t = now }
        return
    end
    e.t = now
    if e.k ~= key then
        local old = e.k
        local kindName = (e.s ~= server) and "both" or "name"
        e.k, e.s = key, server
        Renamed(old, key, kindName, old == ns.me or key == ns.me, source, uid)
    elseif e.s ~= server then
        e.s = server
        Log("server", key == ns.me, source, uid)     -- same name, other server part: a transfer that kept the name
    end
end

-- "Formerly X" / "Now Y" for a key, with the other key; nil when nothing is known.
function Guids.Note(key)
    local d = ns.db
    local r = d and d.renames and d.renames[key]
    if r then return string.format(L["Formerly %s"], ns.ShortName(r.from)), r.from end
    local n = d and d.renamedTo and d.renamedTo[key]
    if n then return string.format(L["Now %s"], ns.ShortName(n)), n end
    return nil
end

function Guids.Counts()
    local d = ns.db
    local a, b = 0, 0
    for _ in pairs(d.guids or {}) do a = a + 1 end
    for _ in pairs(d.renames or {}) do b = b + 1 end
    return a, b
end

function Guids.Prune()
    local d = ns.db
    if not d.guids then return end
    local now = time()
    local list = {}
    for id, e in pairs(d.guids) do
        if now - (e.t or 0) > KEEP then d.guids[id] = nil else list[#list + 1] = { id, e.t or 0 } end
    end
    if #list > MAX_IDS then
        table.sort(list, function(x, y) return x[2] > y[2] end)
        for i = MAX_IDS + 1, #list do d.guids[list[i][1]] = nil end
    end
    d.guidKeys = {}
    for id, e in pairs(d.guids) do d.guidKeys[e.k] = id end
    for new, r in pairs(d.renames or {}) do        -- the old name still belongs to the same identifier
        if d.guidKeys[new] and not d.guidKeys[r.from] then d.guidKeys[r.from] = d.guidKeys[new] end
    end
    for k, r in pairs(d.renames or {}) do
        if now - (r.t or 0) > KEEP_RENAMES then d.renames[k] = nil; if d.renamedTo then d.renamedTo[r.from] = nil end end
    end
end

function Guids.Wipe()
    local d = ns.db
    d.guids, d.guidKeys, d.renames, d.renamedTo, d.guidLog = {}, {}, {}, {}, {}
    d.debugAsk = nil
end
