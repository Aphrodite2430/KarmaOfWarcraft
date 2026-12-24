-- Karma of Warcraft - who you played with, and the reminder to rate them
--
-- While you are in a group, every TICK seconds each other player in it gets TICK seconds added in
-- ns.db.played[name] = { t = last seen, secs = time together, guild = guild name, rem = already reminded }.
-- A new report about a player needs to have been in a group with them recently, however briefly
-- (ns.HavePlayedWith in Core.lua). The reminder only appears for people you spent REMIND_AFTER seconds with.
-- When an activity ends (you leave the group, leave an instance, a dungeon or battleground finishes)
-- and there are players you haven't rated, a small reminder appears (can be switched off in the options).
local _, ns = ...
local L = ns.L

local Played = {}
ns.Played = Played

local TICK = 15
local REMIND_AFTER = 300       -- seconds together before the reminder offers to rate somebody
local NEW_SESSION_GAP = 1800       -- seconds without seeing someone: next time counts as a new activity
local lastTick
local wasGroup, wasInstance = false, false
local toast, toastId = nil, 0

---------------------------------------------------------------- tracking
local function GroupUnits()
    local out = {}
    local n = GetNumGroupMembers() or 0
    if IsInRaid() then
        for i = 1, n do out[#out + 1] = "raid" .. i end
    else
        for i = 1, n - 1 do out[#out + 1] = "party" .. i end
    end
    return out
end

function Played.Tick()
    local now = time()
    local dt = math.min(now - (lastTick or now), 60)       -- a long pause (loading screen) counts as little
    lastTick = now
    if not IsInGroup() then return end
    local window = ns.PlayRules() * 86400
    for _, unit in ipairs(GroupUnits()) do
        if UnitExists(unit) and not UnitIsUnit(unit, "player") and UnitIsPlayer(unit) and UnitIsConnected(unit) then
            local key = ns.UnitKey(unit)
            if key and key ~= ns.me and not ns.db.myChars[key] then
                local e = ns.db.played[key]
                if not e or now - (e.t or 0) > window then
                    e = { secs = 0 }
                    ns.db.played[key] = e
                end
                if e.t and now - e.t > NEW_SESSION_GAP then e.rem = nil end
                e.secs = (e.secs or 0) + dt
                e.t = now
                local g = ns.UnitGuild(unit)
                if g then e.guild = g end
                ns.CacheProfile(key, unit)
            end
        end
    end
end

-- Players you can rate now (played with long enough, recently), longest time together first.
-- opts.unrated: only those you haven't rated; opts.fresh: only those not reminded yet;
-- opts.minSecs: only those you spent at least that long with.
function Played.List(opts)
    opts = opts or {}
    local out = {}
    for key, e in pairs(ns.db.played) do
        if ns.PlayedEntry(key) then
            local rated = ns.db.votes[key] and ns.db.votes[key][ns.me]
            if not (opts.unrated and rated) and not (opts.fresh and e.rem) and (e.secs or 0) >= (opts.minSecs or 0) then
                out[#out + 1] = { key = key, t = e.t, secs = e.secs, rated = rated ~= nil, guild = e.guild }
            end
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

---------------------------------------------------------------- reminder
local function Hide() if toast then toast:Hide() end end

local function Show(count)
    local sk = ns.NewSkin(ns.db.settings.theme)
    local id = ns.db.settings.theme .. "/" .. (ns.activeLanguage or "")
    if not toast or toast.buildId ~= id then
        if toast then toast:Hide() end
        local f = sk:Panel(UIParent)
        f:SetSize(380, 112)
        f:SetPoint("TOP", UIParent, "TOP", 0, -140)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f.buildId = id
        f.title = sk:Text(f, 12, "heading")
        f.title:SetPoint("TOPLEFT", 12, -10)
        f.title:SetText("Karma of Warcraft")
        f.text = sk:Text(f, 13, "text")
        f.text:SetPoint("TOPLEFT", 12, -30)
        f.text:SetWidth(356)
        f.text:SetJustifyH("LEFT")
        f.text:SetWordWrap(true)
        f.hint = sk:Text(f, 11, "muted")
        f.hint:SetPoint("TOPLEFT", 12, -58)
        f.hint:SetWidth(356)
        f.hint:SetJustifyH("LEFT")
        f.hint:SetWordWrap(true)
        f.hint:SetText(L["You can turn this reminder off in the options."])
        f.rate = sk:Button(f, 140, 24, L["Rate players"])
        f.rate:SetPoint("BOTTOMLEFT", 12, 10)
        f.rate:SetScript("OnClick", function() f:Hide(); ns.OpenQuick() end)
        f.later = sk:Button(f, 100, 24, L["Later"])
        f.later:SetPoint("LEFT", f.rate, "RIGHT", 8, 0)
        f.later:SetScript("OnClick", function() f:Hide() end)
        toast = f
    end
    toast.text:SetText(string.format(L["You played with %s. Want to rate them?"], ns.Players(count)))
    toast:Show()
    toastId = toastId + 1
    local mine = toastId
    C_Timer.After(45, function() if toastId == mine then Hide() end end)
end

-- Called when an activity may have ended. Shows the reminder if there is somebody left to rate.
function Played.CheckEnd(tries)
    if not ns.db or not ns.me or ns.db.settings.remind == false then return end
    tries = tries or 1
    if InCombatLockdown and InCombatLockdown() then          -- never pop up in the middle of a fight
        if tries <= 6 then C_Timer.After(10, function() Played.CheckEnd(tries + 1) end) end
        return
    end
    if not ns.CanReview() then return end
    local list = Played.List({ unrated = true, fresh = true, minSecs = REMIND_AFTER })
    if #list == 0 then return end
    for _, item in ipairs(list) do ns.db.played[item.key].rem = true end
    Show(#list)
end

---------------------------------------------------------------- triggers
local function Later(seconds, reason)
    C_Timer.After(seconds, function() Played.CheckEnd() end)
end

local frame = CreateFrame("Frame")
for _, ev in ipairs({
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
    "CHALLENGE_MODE_COMPLETED", "LFG_COMPLETION_REWARD", "PVP_MATCH_COMPLETE",
}) do
    pcall(frame.RegisterEvent, frame, ev)                    -- an event this client doesn't know is skipped
end
frame:SetScript("OnEvent", function(_, event)
    if not ns.db or not ns.me then return end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        local inInstance = IsInInstance() and true or false
        if wasInstance and not inInstance then Later(5) end   -- you just left a dungeon, raid or battleground
        wasInstance = inInstance
    else
        Later(15)                                             -- the activity finished: let the loot screens pass
    end
end)

ns.RegisterModule({
    OnLogin = function()
        wasGroup = IsInGroup() and true or false
        wasInstance = IsInInstance() and true or false
        lastTick = time()
        C_Timer.NewTicker(TICK, function() pcall(Played.Tick) end)
    end,
    OnGroupUpdate = function()
        local now = IsInGroup() and true or false
        if wasGroup and not now then Later(3) end            -- group left or disbanded
        wasGroup = now
        if now then pcall(Played.Tick) end
    end,
})
