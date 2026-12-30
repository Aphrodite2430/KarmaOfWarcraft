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


---------------------------------------------------------------- what identifies one run of an instance (probe)
-- Two candidates, to see what this client gives: the game's own list of saved instances (lockouts: id, time to reset,
-- difficulty, bosses killed) and the numbers inside the GUID of a creature met in the instance, which carry the
-- identity of that copy of the instance. Only numbers are kept, never names.
local guidSamples = {}

local function Sample(unit)
    if not (IsInInstance and select(1, IsInInstance())) then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or ns.issecret(guid) then
        if ok and guid ~= nil and ns.issecret(guid) then guidSamples.secret = (guidSamples.secret or 0) + 1 end
        return
    end
    local kind, _, server, map, uid = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return end
    local id = tostring(map) .. "/" .. tostring(uid)
    if guidSamples[id] then return end
    guidSamples[id] = true
    guidSamples[#guidSamples + 1] = string.format("%s from %s: server %s, map %s, copy %s", date("%H:%M:%S"), unit, tostring(server), tostring(map), tostring(uid))
    while #guidSamples > 8 do table.remove(guidSamples, 1) end
end

Place.Sample = Sample

function Place.LockInfo()
    local lines = {}
    local okN, n = pcall(function() return GetNumSavedInstances() end)
    if not okN then
        lines[1] = "saved instances: not available on this client"
    else
        lines[1] = "saved instances: " .. V(n)
        for i = 1, math.min(tonumber(n) or 0, 8) do
            local ok, name, id, reset, diff, locked, extended, _, isRaid, maxP, diffName, total, done = pcall(GetSavedInstanceInfo, i)
            if ok then
                lines[#lines + 1] = string.format("%s lockout id %s | reset in %s s | difficulty %s %s | locked %s | raid %s | max %s | bosses %s/%s",
                    V(name), V(id), V(reset), V(diff), V(diffName), V(locked), V(isRaid), V(maxP), V(done), V(total))
            else
                lines[#lines + 1] = "entry " .. i .. ": error"
            end
        end
    end
    local ok, remain, previous, total, done = pcall(function() return GetInstanceLockTimeRemaining() end)
    lines[#lines + 1] = ok and string.format("lock time remaining here: %s s | previous instance %s | bosses %s/%s", V(remain), V(previous), V(done), V(total))
        or "lock time remaining here: not available"
    if #guidSamples == 0 then
        lines[#lines + 1] = "creature GUID samples: none yet (inside an instance, click a monster or point at one)" .. (guidSamples.secret and (", hidden " .. guidSamples.secret .. " times") or "")
    else
        for _, g in ipairs(guidSamples) do lines[#lines + 1] = "creature GUID: " .. g end
    end
    return lines
end

local frame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then pcall(Sample, "target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(Sample, "mouseover")
    else
        Place.Changed(event)
        if event == "PLAYER_ENTERING_WORLD" and RequestRaidInfo then pcall(RequestRaidInfo) end
    end
end)
