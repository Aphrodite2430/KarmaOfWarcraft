-- Karma of Warcraft - during the beta, from time to time a window asks to send the debug report.
-- It only opens the page with the report: nothing is sent by the addon. It can be turned off in the options
-- (General) or with "Don't ask again" in the window itself.
local _, ns = ...
local L = ns.L

local Ask = {}
ns.DebugAsk = Ask

local EVERY = 7 * 86400            -- at most once a week
local FIRST_DELAY = 86400          -- the first request comes a day after the first start
local AFTER_RENAME = 86400         -- after a rename it may come sooner than the week, but not twice in a day
local pending                      -- reason waiting for a quiet moment

local function Rec()
    ns.db.debugAsk = ns.db.debugAsk or { at = time() - EVERY + FIRST_DELAY, n = 0 }
    return ns.db.debugAsk
end

function Ask.Enabled()
    return ns.db and ns.db.settings and ns.db.settings.askDebug ~= false
end

local function Quiet()
    if UnitAffectingCombat and UnitAffectingCombat("player") then return false end
    if IsInGroup and IsInGroup() then return false end
    if IsInInstance then
        local inInst = IsInInstance()
        if inInst then return false end
    end
    return true
end

local function Setup()
    if StaticPopupDialogs["KARMAOFWARCRAFT_SENDDEBUG"] then return end
    StaticPopupDialogs["KARMAOFWARCRAFT_SENDDEBUG"] = {
        text = (L["Karma of Warcraft is in beta and we are watching how it behaves.\n\nCould you copy the debug report and send it on Discord? Read it first if you like: you can see everything it contains.\n\nYou can turn these requests off in the options."]):gsub("%%", "%%%%"),
        button1 = L["Open the report"], button2 = L["Not now"], button3 = L["Don't ask again"],
        OnAccept = function() if ns.OpenOptions then ns.OpenOptions("report") end end,
        OnAlt = function()
            ns.db.settings.askDebug = false
            ns.Print(L["Understood, these requests are off. You can turn them on again in the options, General."])
        end,
        timeout = 0, whileDead = false, hideOnEscape = true, preferredIndex = 3,
    }
end

local function Show(reason)
    Setup()
    local r = Rec()
    r.at, r.n, r.reason = time(), (r.n or 0) + 1, reason
    pending = nil
    pcall(StaticPopup_Show, "KARMAOFWARCRAFT_SENDDEBUG")
end

-- Called when something worth looking at happened (reason is only written in the debug report).
function Ask.Request(reason)
    if not Ask.Enabled() then return end
    local r = Rec()
    if time() - (r.at or 0) < AFTER_RENAME then return end
    pending = reason
end

local function Check()
    if not (ns.db and Ask.Enabled()) then return end
    if not Quiet() then return end
    local r = Rec()
    local reason = pending
    if not reason and time() - (r.at or 0) >= EVERY then reason = "periodic" end
    if reason then Show(reason) end
end
Ask.Check = Check

function Ask.Status()
    local r = ns.db and ns.db.debugAsk
    return Ask.Enabled(), r and r.n or 0, r and r.at, r and r.reason, pending
end

ns.RegisterModule({
    OnLogin = function()
        C_Timer.After(180, Check)
        C_Timer.NewTicker(300, Check)
    end,
})
