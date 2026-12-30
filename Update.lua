-- Karma of Warcraft - "a newer version is available". The addon cannot look at CurseForge, so the users tell each other:
-- the sync channel carries the addon version (3;V;<version>) and, when at least two different users report a newer
-- one, the chat says so once. Nothing is downloaded or changed.
local _, ns = ...
local L = ns.L

local NEEDED = 2                 -- different users that must report the same newer version
local seen = {}                  -- version -> { sender = true }
local told = false               -- said once in this session

-- "0.34.0" -> { 0, 34, 0 }; nil when it is not a plain version number
local function Parse(v)
    if type(v) ~= "string" then return nil end
    local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then return nil end
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if a > 99 or b > 999 or c > 999 then return nil end
    return { a, b, c }
end
ns.ParseVersion = Parse

-- true when version a is newer than b (both strings)
function ns.VersionNewer(a, b)
    local x, y = Parse(a), Parse(b)
    if not x or not y then return false end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

local function Tell(v)
    if told then return end
    told = true
    ns.Print(string.format(L["A newer version of Karma of Warcraft is available: %s (you have %s). Update it from CurseForge."], v, ns.version or "?"))
end

-- Called with every version announced by another user. A made-up version number is limited: it has to be well formed,
-- no more than one major version ahead, and reported by two different users.
function ns.OnPeerVersion(from, v)
    local p, mine = Parse(v), Parse(ns.version)
    if not p or not mine or not ns.VersionNewer(v, ns.version) then return end
    if p[1] > mine[1] + 1 then return end
    local who = seen[v]
    if not who then
        who = {}
        seen[v] = who
    end
    who[from] = true
    local n = 0
    for _ in pairs(who) do n = n + 1 end
    if n < NEEDED then return end
    if not ns.newerVersion or ns.VersionNewer(v, ns.newerVersion) then
        ns.newerVersion = v
        if ns.db then ns.db.newerSeen = v end              -- remembered for the next login
    end
    Tell(ns.newerVersion)
end

ns.RegisterModule({
    OnLogin = function()
        local v = ns.db and ns.db.newerSeen
        if v and ns.VersionNewer(v, ns.version) then
            ns.newerVersion = v
            C_Timer.After(6, function() Tell(v) end)       -- after the other messages of the login
        elseif v then
            ns.db.newerSeen = nil                          -- updated since: forget it
        end
    end,
})
