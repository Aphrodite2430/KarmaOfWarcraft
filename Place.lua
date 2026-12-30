-- Karma of Warcraft - where you are (a probe for /karma report)
--
-- Only a log, for now: each time you change zone or enter or leave an instance, one line says what the game tells us
-- about the place (type, name, id, difficulty, zone) and how big the group is. It is meant to show whether those
-- values can be read on this client, before the recent players are divided by activity. It stores nothing in the
-- saved variables, and has no player names. Everything is protected with pcall.
local _, ns = ...

local Place = {}
ns.Place = Place

local MAX = 40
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

local enteredAt

local function Log(text)
    log[#log + 1] = text
    while #log > MAX do table.remove(log, 1) end
end

-- Group members whose name can be read (inside instances some values are hidden): readable, total
local function Roster()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    if n == 0 then return 0, 0 end
    local raid = IsInRaid and IsInRaid()
    local readable = 0
    for i = 1, n do
        local unit = raid and ("raid" .. i) or (i < n and ("party" .. i) or nil)
        if unit and UnitExists and UnitExists(unit) then
            local ok, key = pcall(ns.UnitKey, unit)
            if ok and key then readable = readable + 1 end
        end
    end
    if not raid then readable = readable + 1 end      -- yourself
    return readable, n
end

-- The saved instance (lockout) that matches the instance we are in, by name and difficulty
local function SavedFor(name, diffId)
    local okN, n = pcall(function() return GetNumSavedInstances() end)
    if not okN or type(n) ~= "number" then return "saved instances not available" end
    for i = 1, n do
        local ok, sname, id, reset, sdiff, locked, _, most, isRaid = pcall(GetSavedInstanceInfo, i)
        if ok and sname == name and sdiff == diffId then
            return string.format("lockout id %s, reset in %s s, locked %s, raid %s, most sig %s", V(id), V(reset), V(locked), V(isRaid), V(most))
        end
    end
    return "no saved instance with this name and difficulty (of " .. n .. ")"
end
Place.SavedFor = SavedFor

-- Lockout id of the saved instance with this name and difficulty, or nil
function Place.FindLockout(name, diffId)
    local okN, n = pcall(function() return GetNumSavedInstances() end)
    if not okN or type(n) ~= "number" then return nil end
    for i = 1, n do
        local ok, sname, id, sreset, sdiff = pcall(GetSavedInstanceInfo, i)
        -- an expired lockout stays in the list with the same id until you enter again: it identifies nothing
        if ok and sname == name and sdiff == diffId and type(id) == "number" and type(sreset) == "number" and sreset > 0 then return id end
    end
    return nil
end

-- A few seconds after a place change the values have settled (right at the change the difficulty and zone lag behind)
function Place.Settled(tag)
    local ok, err = pcall(function()
        local inInst = IsInInstance and (IsInInstance())
        local name, itype, diffId, diffName = GetInstanceInfo()
        local remain, previous, total, done = GetInstanceLockTimeRemaining()
        local r, t = Roster()
        local text = string.format("%s +3 s settled | instance %s | name %s type %s difficulty %s %s | lock time left %s s, previous %s, bosses %s/%s | members readable %d/%d",
            tag, V(inInst), V(name), V(itype), V(diffId), V(diffName), V(remain), V(previous), V(done), V(total), r, t)
        if inInst and type(name) == "string" and not ns.issecret(name) then
            text = text .. " | " .. SavedFor(name, diffId)
        end
        Log("  " .. text)
    end)
    if not ok then Log("  " .. tag .. " +3 s settled | error " .. tostring(err):sub(1, 80)) end
end

function Place.Changed(event, a1, a2)
    local ok, line, key = pcall(Place.Describe)
    if not ok then return end
    if key == lastKey and event ~= "PLAYER_ENTERING_WORLD" then return end
    lastKey = key
    local stamp = date("%H:%M:%S")
    local extra = ""
    if event == "PLAYER_ENTERING_WORLD" then extra = string.format(" | first login %s, reload %s", V(a1), V(a2)) end
    local inside = key:find("^instance:") ~= nil
    if inside and not enteredAt then
        enteredAt = time()
    elseif not inside and enteredAt then
        extra = extra .. string.format(" | left an instance after %d s", time() - enteredAt)
        enteredAt = nil
    end
    Log(string.format("%s %s | key %s | %s%s", stamp, (event or "?"):gsub("PLAYER_", ""):gsub("ZONE_CHANGED_", "zone "):lower(), key, line, extra))
    if C_Timer and C_Timer.After then C_Timer.After(3, function() Place.Settled(stamp) end) end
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
    lines[#lines + 1] = Place.ResetInfo()
    if #guidSamples == 0 then
        lines[#lines + 1] = "creature GUID samples: none yet (inside an instance, click a monster or point at one)" .. (guidSamples.secret and (", hidden " .. guidSamples.secret .. " times") or "")
    else
        for _, g in ipairs(guidSamples) do lines[#lines + 1] = "creature GUID: " .. g end
    end
    return lines
end

---------------------------------------------------------------- the message of a manual reset (probe)
-- When the group leader resets the instances the game prints a system message. Its texts are global strings with a "%s"
-- for the instance name. Only the kind and the instance name are kept.
local RESET_NAMES = { "INSTANCE_RESET_SUCCESS", "INSTANCE_RESET_FAILED", "INSTANCE_RESET_FAILED_OFFLINE", "INSTANCE_RESET_FAILED_ZONING",
    "INSTANCE_RESET_SUCCESS_OTHER", "INSTANCE_RESET_ALL" }
local resetSeen, systemHidden = {}, 0

local function ToPattern(fmt)
    local p = fmt:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    return "^" .. p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)") .. "$"
end

local function OnSystem(text)
    if type(text) ~= "string" then return end
    if ns.issecret(text) then systemHidden = systemHidden + 1; return end
    for _, g in ipairs(RESET_NAMES) do
        local fmt = _G[g]
        if type(fmt) == "string" then
            local ok, inst = pcall(function() return text:match(ToPattern(fmt)) end)
            if ok and inst then
                resetSeen[g] = (resetSeen[g] or 0) + 1
                Log(string.format("%s reset message %s (%s)", date("%H:%M:%S"), g, V(inst)))
                if g == "INSTANCE_RESET_SUCCESS" and ns.Runs and ns.Runs.OnReset then pcall(ns.Runs.OnReset, inst) end
                return
            end
        end
    end
end
Place.OnSystem = OnSystem

function Place.ResetInfo()
    local parts = {}
    for _, g in ipairs(RESET_NAMES) do
        local fmt = _G[g]
        parts[#parts + 1] = string.format("%s=%s (seen %d)", g, type(fmt) == "string" and ("'" .. fmt .. "'") or "missing", resetSeen[g] or 0)
    end
    return "reset messages: " .. table.concat(parts, " | ") .. (systemHidden > 0 and (" | system messages hidden " .. systemHidden .. " times") or "")
end

local lastRoster
local function OnRoster()
    local r, t = Roster()
    local inst = IsInInstance and (IsInInstance()) and true or false
    local sig = r .. "/" .. t .. "/" .. tostring(inst)
    if sig == lastRoster then return end
    lastRoster = sig
    Log(string.format("%s group roster | members %d, names readable %d | instance %s", date("%H:%M:%S"), t, r, tostring(inst)))
end

local frame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "CHAT_MSG_SYSTEM", "GROUP_ROSTER_UPDATE" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "CHAT_MSG_SYSTEM" then pcall(OnSystem, a1)
    elseif event == "GROUP_ROSTER_UPDATE" then pcall(OnRoster)
    elseif event == "PLAYER_TARGET_CHANGED" then pcall(Sample, "target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(Sample, "mouseover")
    else
        Place.Changed(event, a1, a2)
        if event == "PLAYER_ENTERING_WORLD" and RequestRaidInfo then pcall(RequestRaidInfo) end
    end
end)
