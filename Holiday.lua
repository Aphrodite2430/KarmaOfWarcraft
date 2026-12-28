-- Karma of Warcraft - festival themes
-- With the option "Change theme with the in-game festivals" on, the window wears the theme of the festival that the
-- game calendar lists for today. The theme the player picked is never overwritten: it is used again when no festival
-- is on, or when the option is switched off. Off by default.
--
-- How it reads the calendar (found with /karma calendar on WoW: Forever):
--  * festivals are recognised by their event ID, which does not depend on the language; the English title is only a
--    fallback (the Darkmoon Faire has more than one ID, one for each place where it is held);
--  * the calendar shows the month the player selected (it may be anything, or the year 2004 before it is loaded), so
--    nothing is read for "today" from a month that is far away, and a month that makes no sense means "not ready";
--  * the dates of the festivals seen in the calendar (any month the player looks at, and the current one) are kept in
--    the saved variables. Today's festival is found from those dates, so it is known at once after the login, and it
--    does not change when the player browses the calendar;
--  * after the login the calendar is asked to load (OpenCalendar, a few times) and read again when the game updates it;
--  * nothing is read in combat; every call is protected.
local _, ns = ...
local L = ns.L

-- In order of priority (the first one that is on wins): the festivals first, the Darkmoon Faire last.
local FESTIVALS = {
    { theme = "love",        ids = { 335 },      title = "love is in the air" },
    { theme = "lunar",       ids = { 327 },      title = "lunar festival" },
    { theme = "christmas",   ids = { 141 },      title = "winter veil" },
    { theme = "noblegarden", ids = { 181 },      title = "noblegarden" },
    { theme = "midsummer",   ids = { 341 },      title = "midsummer" },
    { theme = "harvest",     ids = { 321 },      title = "harvest festival" },
    { theme = "hallow",      ids = { 324 },      title = "hallow" },
    { theme = "darkmoon",    ids = { 263, 264 }, title = "darkmoon" },
}
local CHECK_EVERY = 300                    -- seconds between two checks (events do the rest)
local RETRIES = { 5, 15, 40 }              -- seconds after the start: ask the calendar again while it is not ready
local MAX_OFFSET = 12                      -- a calendar further away than this is "not ready" (e.g. the year 2004 at login)

local state, title = "off", nil            -- "off", "waiting", "none", "active"
local ticker
local attempts = 0

local function Num(t)
    if type(t) ~= "table" then return nil end
    local y, m, d = tonumber(t.year), tonumber(t.month), tonumber(t.monthDay)
    if not (y and m and d) then return nil end
    return y * 10000 + m * 100 + d
end

-- Server date: the number yyyymmdd and the table
local function Today()
    if type(C_DateAndTime) == "table" and C_DateAndTime.GetCurrentCalendarTime then
        local ok, now = pcall(C_DateAndTime.GetCurrentCalendarTime)
        if ok and Num(now) then return Num(now), now end
    end
    local d = date("*t")
    local now = { year = d.year, month = d.month, monthDay = d.day }
    return Num(now), now
end

local function FestivalOf(ev)
    if type(ev) ~= "table" then return nil end
    for _, f in ipairs(FESTIVALS) do
        for _, id in ipairs(f.ids) do if ev.id == id or ev.eventID == id then return f end end
        local t = ev.title
        if type(t) == "string" and t:lower():find(f.title, 1, true) then return f end
    end
end

-- Theme of the first festival (in priority order) among events { id =, title = }, and its title
local function Match(events)
    for _, f in ipairs(FESTIVALS) do
        for _, ev in ipairs(events) do
            if FestivalOf(ev) == f then return f.theme, ev.title end
        end
    end
end
ns.HolidayMatch = Match                        -- for the tests

local function Enabled() return ns.db ~= nil and ns.db.settings.autoTheme == true end

---------------------------------------------------------------- remembered dates
local function Cache()
    ns.db.holidayCache = ns.db.holidayCache or {}
    return ns.db.holidayCache
end

local function Remember(ev)
    local f = FestivalOf(ev)
    if not f then return end
    local s, e = Num(ev.startTime), Num(ev.endTime)
    if not s or not e or e < s then return end
    Cache()[f.theme .. "|" .. s] = { theme = f.theme, title = ev.title, s = s, e = e }
end

function ns.HolidayCacheCount()
    local n = 0
    for _ in pairs((ns.db and ns.db.holidayCache) or {}) do n = n + 1 end
    return n
end

-- Festival on the given day according to the remembered dates: theme and title
local function FromCache(today)
    local best, bestTitle
    local list = (ns.db and ns.db.holidayCache) or {}
    for _, f in ipairs(FESTIVALS) do
        for _, c in pairs(list) do
            if c.theme == f.theme and c.s <= today and today <= c.e then return f.theme, c.title end
        end
    end
    return best, bestTitle
end

-- Reads the selected month and its neighbours and remembers the festivals (and the dates they last)
local function Learn(now)
    if type(C_Calendar) ~= "table" or not C_Calendar.GetMonthInfo or not C_Calendar.GetNumDayEvents or not C_Calendar.GetDayEvent then return end
    local ok, info = pcall(C_Calendar.GetMonthInfo, 0)
    if not ok or type(info) ~= "table" or not info.year or not info.month then return end
    if math.abs((now.year - info.year) * 12 + (now.month - info.month)) > MAX_OFFSET then return end   -- not loaded
    for off = -1, 1 do
        local okm, mi = pcall(C_Calendar.GetMonthInfo, off)
        if okm and type(mi) == "table" and tonumber(mi.numDays) then
            for day = 1, mi.numDays do
                local okn, n = pcall(C_Calendar.GetNumDayEvents, off, day)
                if okn and type(n) == "number" then
                    for i = 1, n do
                        local oke, ev = pcall(C_Calendar.GetDayEvent, off, day, i)
                        if oke and type(ev) == "table" and (ev.calendarType == nil or ev.calendarType == "HOLIDAY") then
                            Remember(ev)
                        end
                    end
                end
            end
        end
    end
    local today = Num(now)
    for k, c in pairs(Cache()) do                     -- forget what ended long ago
        if c.e < today - 1 then Cache()[k] = nil end
    end
end

-- Events of today read live: only when the selected month is today's month or next to it (further away the game
-- may simply not have loaded it, and "no events" would be a wrong answer). Returns a list or nil.
local function ReadToday(now)
    if type(C_Calendar) ~= "table" then return nil end
    local ok, info = pcall(C_Calendar.GetMonthInfo, 0)
    if not ok or type(info) ~= "table" or not info.year or not info.month then return nil end
    local offset = (now.year - info.year) * 12 + (now.month - info.month)
    if math.abs(offset) > 1 then return nil end
    local ok2, n = pcall(C_Calendar.GetNumDayEvents, offset, now.monthDay)
    if not ok2 or type(n) ~= "number" then return nil end
    local events = {}
    for i = 1, n do
        local ok3, ev = pcall(C_Calendar.GetDayEvent, offset, now.monthDay, i)
        if ok3 and type(ev) == "table" and (ev.calendarType == nil or ev.calendarType == "HOLIDAY") then
            events[#events + 1] = { id = ev.eventID, title = ev.title }
        end
    end
    return events
end

---------------------------------------------------------------- state
local function Set(newState, theme, evTitle)
    local before = ns.ActiveTheme()
    local changed = (state ~= newState) or (ns.holidayTheme ~= theme)
    state, title, ns.holidayTheme = newState, evTitle, theme
    if newState ~= "waiting" then attempts = 0 end
    if ns.ActiveTheme() ~= before then
        if ns.ApplyTheme then ns.ApplyTheme() end
    elseif changed and ns.RefreshWindow then
        ns.RefreshWindow()
    end
end

local function DoCheck()
    local today, now = Today()
    Learn(now)
    local theme, evTitle = FromCache(today)
    if not theme then
        local events = ReadToday(now)
        if events then theme, evTitle = Match(events) end
        if not theme then
            if events then Set("none", nil, nil) elseif state == "off" then Set("waiting", nil, nil) end
            return
        end
    end
    if ns.THEME_BY_ID[theme] then Set("active", theme, evTitle) end
end

function ns.HolidayCheck()
    if not Enabled() then
        if state ~= "off" or ns.holidayTheme then Set("off", nil, nil) end
        return
    end
    if InCombatLockdown and InCombatLockdown() then return end        -- the old result stays; see PLAYER_REGEN_ENABLED
    pcall(DoCheck)
end

-- "off", "waiting", "none" or "active"; the theme and the event title when active
function ns.HolidayStatus() return state, ns.holidayTheme, title end

---------------------------------------------------------------- asking the game for the calendar
-- OpenCalendar asks for the data. If the selected month is still nonsense (e.g. 2004) after a few tries, the calendar
-- is moved to the current month, as the calendar window does when it opens.
local function Kick()
    attempts = attempts + 1
    if type(C_Calendar) ~= "table" then return end
    if C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
    if attempts >= 2 and C_Calendar.SetAbsMonth and C_Calendar.GetMonthInfo then
        local ok, info = pcall(C_Calendar.GetMonthInfo, 0)
        local _, now = Today()
        if ok and type(info) == "table" and info.year and info.month
            and math.abs((now.year - info.year) * 12 + (now.month - info.month)) > MAX_OFFSET then
            pcall(C_Calendar.SetAbsMonth, now.month, now.year)
        end
    end
end

local frame = CreateFrame("Frame")
local pending = false
local function Later(delay)
    if pending then return end
    pending = true
    C_Timer.After(delay, function() pending = false; ns.HolidayCheck() end)
end

local function Start()
    for _, ev in ipairs({ "CALENDAR_UPDATE_EVENT_LIST", "PLAYER_REGEN_ENABLED" }) do
        pcall(frame.RegisterEvent, frame, ev)
    end
    attempts = 0
    Kick()
    ns.HolidayCheck()                                      -- the remembered dates already tell today's festival
    for _, d in ipairs(RETRIES) do
        C_Timer.After(d, function()
            if Enabled() and state == "waiting" then Kick() end
            ns.HolidayCheck()
        end)
    end
    if not ticker and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(CHECK_EVERY, function()
            if state == "waiting" then Kick() end
            ns.HolidayCheck()
        end)
    end
end

local function Stop()
    pcall(frame.UnregisterEvent, frame, "CALENDAR_UPDATE_EVENT_LIST")
    pcall(frame.UnregisterEvent, frame, "PLAYER_REGEN_ENABLED")
    if ticker and ticker.Cancel then ticker:Cancel() end
    ticker = nil
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if Enabled() then Start() end
    else
        Later(1)                                           -- several updates in a row are read once
    end
end)

function ns.SetAutoTheme(on)
    ns.db.settings.autoTheme = on and true or false
    if on then Start() else Stop(); ns.HolidayCheck() end
    if not on and ns.ApplyTheme then ns.ApplyTheme() end
end
