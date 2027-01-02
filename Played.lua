-- Karma of Warcraft - who you played with, and the reminder to rate them
--
-- While you are in a group, every TICK seconds each other player in it gets TICK seconds added in
-- ns.db.played[name] = { t = last seen, secs = time together, guild = guild name, rem = already reminded }.
-- A new report about a player needs to have been in a group with them recently, for at least MIN_LISTED seconds
-- (ns.HavePlayedWith in Core.lua). The reminder only appears for people you spent REMIND_AFTER seconds with.
-- When an activity ends (you leave the group, leave an instance, a dungeon or battleground finishes)
-- and there are players you haven't rated, a small reminder appears (can be switched off in the options).
local _, ns = ...
local L = ns.L

local Played = {}
ns.Played = Played

local TICK = 15
local MIN_LISTED = ns.MinSharedSecs()   -- seconds in a group before somebody appears in the recent players and can be rated
                               -- (layer-swap addons group and leave within moments); defined in Core.lua, not a setting
Played.MIN_LISTED = MIN_LISTED
local REMIND_AFTER = 300       -- seconds together before the reminder offers to rate somebody
local NEW_SESSION_GAP = 1800       -- seconds without seeing someone: next time counts as a new activity
-- A player you already rated is offered again (reminder, Recent list) when you play with them again and your rating is
-- at least this old: sooner for people outside your guild, later for guildmates (you play with them all the time).
local REASK_OTHER = 86400          -- 1 day
local REASK_GUILD = 7 * 86400      -- 7 days
local lastTick
local wasGroup = false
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

local wasInGroupTick = false

function Played.Tick()
    local now = time()
    if ns.Runs then pcall(ns.Runs.Tick) end
    local dt = math.min(now - (lastTick or now), 60)       -- a long pause (loading screen) counts as little
    lastTick = now
    if not IsInGroup() then wasInGroupTick = false; return end
    if not wasInGroupTick then dt = 0 end                  -- the first moment in a group counts as nothing
    wasInGroupTick = true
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
                if ns.Runs then ns.Runs.Member(key, dt) end
                local g = ns.UnitGuild(unit)
                if g then
                    e.guild = g
                    if ns.GroupGuildSeen then ns.GroupGuildSeen(key, g) end
                end
                local okL, lvl = pcall(UnitLevel, unit)
                if okL and type(lvl) == "number" and lvl > 0 and not ns.issecret(lvl) then e.lvl = lvl end   -- level when we met
                ns.CacheProfile(key, unit)
            end
        end
    end
end

-- Seconds that must pass before the same player is offered again (the same for ratings and for trades)
function Played.ReaskGap(key)
    local e = ns.db.played and ns.db.played[key]
    local mine = GetGuildInfo and GetGuildInfo("player")
    return (e and type(mine) == "string" and mine ~= "" and e.guild == mine) and REASK_GUILD or REASK_OTHER
end

-- Is a past rating old enough to be asked again? Needs new play (or a trade) after the rating.
-- Returns stale, seconds together since the rating, traded since the rating.
local function Restale(e, rated, now)
    local ratedAt = rated.t or 0
    local mine = GetGuildInfo and GetGuildInfo("player")
    local gap = (type(mine) == "string" and mine ~= "" and e.guild == mine) and REASK_GUILD or REASK_OTHER
    if now - ratedAt < gap or (e.t or 0) <= ratedAt then return false end
    local fresh = math.max(0, (e.secs or 0) - (e.secs0 or 0))
    local traded = (e.trade or 0) > ratedAt and ns.HasRecentTrade(e) or false
    return true, fresh, traded
end

-- Players you can rate now (played with long enough, recently), longest time together first.
-- opts.unrated: only those you haven't rated (or rated long enough ago, see Restale); opts.fresh: only those not reminded yet;
-- opts.minSecs: only those you spent at least that long with (never less than MIN_LISTED);
-- opts.inRange: only those whose level allows a report (the others have levelProblem = "range" / "unknown").
-- Players cleared from the list stay hidden until you are in a group with them again.
function Played.List(opts)
    opts = opts or {}
    local out = {}
    local minSecs = math.max(opts.minSecs or 0, MIN_LISTED)
    for key, e in pairs(ns.db.played) do
        if ns.PlayedEntry(key) and not (e.hid and (e.t or 0) <= e.hid) then
            local rated = ns.MyVote(ns.db.votes[key])
            local now = time()
            local stale, secs, traded = false, e.secs or 0, ns.HasRecentTrade(e)
            if rated then
                local st, freshSecs, freshTrade = Restale(e, rated, now)
                if st then stale, secs, traded = true, freshSecs, freshTrade end   -- only the time since the rating counts
            end
            -- a completed trade also lists the player, except where a minimum time is asked (the reminder)
            local enough = secs >= minSecs or ((opts.minSecs or 0) <= MIN_LISTED and traded)
            if not (opts.unrated and rated and not stale) and not (opts.fresh and e.rem) and enough then
                local inRange, why = ns.LevelInRange(key)
                if not (opts.inRange and not inRange) then
                    out[#out + 1] = { key = key, t = e.t, secs = secs, rated = rated ~= nil, guild = e.guild,
                        trade = traded or nil, lvl = ns.TargetLevel(key),
                        ratedAgo = stale and (now - (rated.t or now)) or nil,
                        levelProblem = (not inRange) and why or nil }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

-- Players you rated within the last hour (the time you can still edit or remove the rating), newest first.
function Played.JustRated()
    local out = {}
    for key, e in pairs(ns.db.played) do
        local left = ns.CooldownRemaining(key)
        if left > 0 and ns.PlayedEntry(key) then
            out[#out + 1] = { key = key, at = ns.db.lastRated[key], left = left, guild = e.guild }
        end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- The "x" of a row: hide this one player (same rules as the clear button)
function Played.Hide(key)
    local e = ns.db.played[key]
    if e then e.hid = time() end
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
end

-- "Clear the list": hide everybody who is in the recent players now. They are still counted as played with
-- (you can still rate them from the search); they come back if you are grouped with them again.
function Played.ClearRecent(all)
    local now, n = time(), 0
    -- all: also the players you rated (the list by activity shows them too)
    for _, item in ipairs(Played.List(all and {} or { unrated = true })) do
        ns.db.played[item.key].hid = now
        n = n + 1
    end
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
    return n
end

-- Players you could rate right now (no yourself or your alts, nobody you rated recently, only people you played with
-- lately). minSecs: only those you spent at least that long with.
function Played.Rateable(minSecs)
    local out = {}
    for _, e in ipairs(Played.List({ unrated = true, minSecs = minSecs, inRange = true })) do
        local key = e.key
        if key ~= ns.me and not ns.db.myChars[key] and not ns.AltReporter(key) and ns.CooldownRemaining(key) == 0
            and ns.HavePlayedWith(key) then
            out[#out + 1] = e
        end
    end
    return out
end

-- The number shown on the minimap button: same people as the reminder (REMIND_AFTER together), 0 when the
-- reminder is switched off.
function Played.PendingCount()
    if not ns.db or ns.db.settings.remind == false then return 0 end
    return #Played.Rateable(REMIND_AFTER)
end

---------------------------------------------------------------- reminder
local function Hide() if toast then toast:Hide() end end

local function Show(count, batch)
    local sk = ns.NewSkin(ns.ActiveTheme())
    local id = ns.ActiveTheme() .. "/" .. (ns.activeLanguage or "")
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
        f.rate:SetScript("OnClick", function() f:Hide(); ns.OpenQuick(f.batch) end)
        f.later = sk:Button(f, 100, 24, L["Later"])
        f.later:SetPoint("LEFT", f.rate, "RIGHT", 8, 0)
        f.later:SetScript("OnClick", function() f:Hide() end)
        toast = f
    end
    toast.batch = batch          -- the quick rating covers only the people this reminder is about
    toast.text:SetText(string.format(L["You played with %s. Want to rate them?"], ns.Players(count)))
    toast:Show()
    toastId = toastId + 1
    local mine = toastId
    C_Timer.After(45, function() if toastId == mine then Hide() end end)
end

-- Called when you have left a group. Shows the reminder if there is somebody left to rate.
function Played.CheckEnd(tries)
    if not ns.db or not ns.me or ns.db.settings.remind == false then return end
    tries = tries or 1
    if InCombatLockdown and InCombatLockdown() then          -- never pop up in the middle of a fight
        if tries <= 6 then C_Timer.After(10, function() Played.CheckEnd(tries + 1) end) end
        return
    end
    if not ns.CanReview() then return end
    if IsInGroup() then return end                           -- never while you are still in a group
    local list = Played.List({ unrated = true, fresh = true, minSecs = REMIND_AFTER, inRange = true })
    if #list == 0 then return end
    local batch = {}
    for _, item in ipairs(list) do ns.db.played[item.key].rem = true; batch[item.key] = true end
    Show(#list, batch)
end

---------------------------------------------------------------- triggers
local function Later(seconds, reason)
    C_Timer.After(seconds, function() Played.CheckEnd() end)
end

-- The reminder comes only when you LEAVE THE GROUP (or it disbands). Zone changes and the end of an activity do not
-- trigger it: after a wipe you can be out of the instance and still in the group, and rating then is too early.

ns.RegisterModule({
    OnLogin = function()
        wasGroup = IsInGroup() and true or false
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
