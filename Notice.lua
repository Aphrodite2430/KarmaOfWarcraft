-- Karma of Warcraft - early development notice
-- Shown at login. The check box hides it until the next version of the addon.
local _, ns = ...
local L = ns.L

local window

local function Build()
    local sk = ns.NewSkin(ns.db.settings.theme)
    local f = sk:Window("KarmaOfWarcraftNotice")
    f:SetSize(480, 280)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    f:SetKarmaTitle("Karma of Warcraft")

    local head = sk:Text(f, 15, "heading")
    head:SetPoint("TOPLEFT", 20, -46)
    head:SetText(string.format(L["Early development (version %s)"], tostring(ns.version)))

    local body = sk:Text(f, 13, "text")
    body:SetPoint("TOPLEFT", 20, -76)
    body:SetWidth(440)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)         -- sk:Text is single-line by default
    body:SetText(L["Karma of Warcraft is still in an early phase of development. Some features are experimental (for example the Group Finder), things can change between versions and some parts may not work yet.\n\nIf something goes wrong, type /karma debug and send the report to the author."])

    local cb = sk:CheckBox(f)
    cb:SetPoint("BOTTOMLEFT", 16, 52)
    local label = sk:Text(f, 12, "text")
    label:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    label:SetText(L["Don't show this again until the next version"])
    f.check = cb

    local close = sk:Button(f, 120, 26, L["Close"])
    close:SetPoint("BOTTOMRIGHT", -16, 14)
    close:SetScript("OnClick", function() f:Hide() end)

    f:SetScript("OnHide", function()
        if cb:GetChecked() then ns.db.settings.noticeHiddenFor = ns.version end
    end)
    return f
end

local function Show(tries)
    if ns.db.settings.noticeHiddenFor == ns.version then return end
    if ns.db.settings.consent == nil then return end         -- the consent window comes first and calls this when it closes
    if InCombatLockdown and InCombatLockdown() then
        if (tries or 1) <= 6 then C_Timer.After(15, function() Show((tries or 1) + 1) end) end
        return
    end
    window = window or Build()
    window.check:SetChecked(false)
    window:Show()
end

ns.ShowNotice = function() Show(1) end

ns.RegisterModule({
    OnLogin = function()
        C_Timer.After(5, function() pcall(Show, 1) end)       -- after the loading screen and the first chat lines
    end,
})
