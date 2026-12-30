-- Karma of Warcraft - where you are (a probe for /karma report)
--
-- Only a log, for now: each time you change zone or enter or leave an instance, one line says what the game tells us
-- about the place (type, name, id, difficulty, zone) and how big the group is. It is meant to show whether those
-- values can be read on this client, before the recent players are divided by activity. It stores nothing in the
-- saved variables, and has no player names. Everything is protected with pcall.
local _, ns = ...

local Place = {}
ns.Place = Place

local MAX = 16
local log = {}
local lastKey

local function V(v)
    if v == nil then return "nil" end
    if ns.issecret(v) then return "secret" end
    if type(v) == "string" then
        if v == "" then return "''" end
        return "'" .. v:sub(1, 40) .. "'"
    end
    return tostring(v)
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return "missing" end
    local ok, a, b, c, d, e, f, g, h, i = pcall(fn, ...)
    if not ok then return "error" end
    return a, b, c, d, e, f, g, h, i
end

-- What the game says about the place right now, as one line, and a key that tells two activities apart
function Place.Describe()
    local inInst, kind = Call(IsInInstance)
    local name, itype, diffId, diffName, maxP, _, _, instId = Call(GetInstanceInfo)
    local zone = Call(GetRealZoneText)
    local sub = Call(GetSubZoneText)
    local map = "missing"
    if C_Map and C_Map.GetBestMapForUnit then map = Call(C_Map.GetBestMapForUnit, "player") end
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local grp = (IsInRaid and IsInRaid()) and "raid" or ((IsInGroup and IsInGroup()) and "party" or "alone")
    local line = string.format("instance %s (%s) | name %s type %s id %s | difficulty %s %s, max %s | zone %s sub %s map %s | group %s %d",
        V(inInst), V(kind), V(name), V(itype), V(instId), V(diffId), V(diffName), V(maxP), V(zone), V(sub), V(map), grp, n)
    local pid
    if inInst and not ns.issecret(inInst) and inInst ~= "missing" and inInst ~= "error" and type(instId) == "number" and not ns.issecret(instId) then
        pid = "instance:" .. instId
    elseif type(zone) == "string" and not ns.issecret(zone) and zone ~= "" then
        pid = "zone:" .. zone
    else
        pid = "unknown"
    end
    return line, pid
end

function Place.Changed(event)
    local ok, line, key = pcall(Place.Describe)
    if not ok then return end
    if key == lastKey and event ~= "PLAYER_ENTERING_WORLD" then return end
    lastKey = key
    log[#log + 1] = string.format("%s %s | key %s | %s", date("%H:%M:%S"), (event or "?"):gsub("PLAYER_", ""):gsub("ZONE_CHANGED_", "zone "):lower(), key, line)
    while #log > MAX do table.remove(log, 1) end
end

function Place.Status()
    local ok, line, key = pcall(Place.Describe)
    return ok and line or "error", ok and key or "?", log
end

local frame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event) Place.Changed(event) end)
