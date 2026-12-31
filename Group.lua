-- Karma of Warcraft - group members: ask the network, warn about low karma
local _, ns = ...
local L = ns.L
local warned = {}
local warnedList = {}                                  -- listed players already announced (apart: the karma warning may have come first)

local function Check()
    if not IsInGroup() then wipe(warned); wipe(warnedList); return end
    local prefix = IsInRaid() and "raid" or "party"
    local newListed = {}                                    -- listed players that joined since the last check
    for i = 1, GetNumGroupMembers() do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local ok, key = pcall(ns.UnitKey, unit)
            if ok and key then
                if ns.Sync then ns.Sync.Query(key) end
                local listed = ns.Blacklist and ns.Blacklist.Listed(key)
                if listed then
                    if not warnedList[key] then
                        warnedList[key] = true
                        local text = string.format(L["Blacklist warning: %s is in your group."], ns.ShortName(key))
                        ns.Print("|cffff3333" .. text .. "|r")
                        newListed[#newListed + 1] = key
                    end
                elseif ns.db.settings.warn and not warned[key] then
                    local score, count, top = ns.GetScore(key)
                    if count > 0 and score <= ns.db.settings.threshold then
                        warned[key] = true
                        local name, label = ns.ShortName(key), ns.TopLabel(top)
                        local msg
                        if label then
                            msg = string.format(L["%s has karma %s (%s)"], name, ns.FormatNumber(score), label)
                        else
                            msg = string.format(L["%s has karma %s"], name, ns.FormatNumber(score))
                        end
                        local text = string.format(L["Karma warning: %s"], msg)
                        ns.Print("|cffff3333" .. text .. "|r")
                        if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.2, 0.2) end
                        if SOUNDKIT then PlaySound(SOUNDKIT.RAID_WARNING) end
                    end
                end
            end
        end
    end
    if #newListed > 0 then                                  -- one message for everybody who joined together
        ns.Blacklist.Alert(newListed)
        if SOUNDKIT then PlaySound(SOUNDKIT.RAID_WARNING) end
    end
end

-- The roster changes in bursts (a raid forming, groups moved) and every report that arrives asks for a check: the check
-- runs once, a second after the first request.
local pending = false
local function CheckSoon()
    if pending then return end
    pending = true
    C_Timer.After(1, function()
        pending = false
        Check()
    end)
end

ns.CheckGroup = CheckSoon
ns.RegisterModule({ OnGroupUpdate = CheckSoon })
