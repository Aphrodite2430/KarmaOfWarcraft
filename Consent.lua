-- Karma of Warcraft - consent to share reports, asked once at the first start.
-- Until the player answers, nothing is sent or received (see Sync.lua). Closing the window without choosing
-- is not an answer: the question comes back at the next login. /karma debug consent shows it again for tests.
local _, ns = ...
local L = ns.L

local window

local function Settings() return ns.db.settings end

-- The answer: nil = not asked yet, true = shares, false = does not share
function ns.ConsentAnswer() return Settings().consent end

local function Answer(yes)
    local s = Settings()
    s.consent = yes and true or false
    s.consentVersion = ns.CONSENT_VERSION
    s.consentRenewed = nil
    s.sync = yes and true or false
    if ns.Sync then ns.Sync.SetEnabled(yes) end
    ns.Print(yes
        and L["Sharing is on. Your reports are shared with other Karma of Warcraft users. You can change this in the options or with /karma sync off."]
        or L["Sharing is off. Your reports stay on this computer and you will not receive reports from others. You can change this in the options or with /karma sync on."])
    if ns.RefreshWindow then ns.RefreshWindow() end
end

local function Build()
    local sk = ns.NewSkin(ns.ActiveTheme())
    ns.consentSeq = (ns.consentSeq or 0) + 1
    local f = sk:Window("KarmaOfWarcraftConsent" .. ns.consentSeq)
    f:SetSize(520, 440)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    f:SetKarmaTitle("Karma of Warcraft")
    f.sk = sk

    local head = sk:Text(f, 15, "heading")
    head:SetPoint("TOPLEFT", 20, -46)
    head:SetText(L["Sharing your reports"])

    local body = sk:Text(f, 13, "text")
    body:SetPoint("TOPLEFT", 20, -76)
    body:SetWidth(480)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetText(L["Karma of Warcraft can share the reports you write with other players who use the addon, and receive theirs. Without sharing you only see your own ratings.\n\nWhat is sent: the reports you write (the name, level and guild of the player you rate, the category, your short note of 190 characters at most, the date) and requests that ask the others for the reports about a name. A request is sent when you look at a player, join a group or open a window, so other users can see which names you looked up. Nothing else from your game.\n\nHow: through a hidden chat channel. Other users of the addon can technically see which character sent a message.\n\nYou can change your mind at any time in the options or with /karma sync on|off."])

    local later = sk:Text(f, 11, "muted")
    later:SetPoint("BOTTOMLEFT", 20, 58)
    later:SetWidth(480)
    later:SetJustifyH("LEFT")
    later:SetWordWrap(true)
    later:SetText(L["If you close this window without choosing, nothing is shared and the question comes back at the next login."])

    local yes = sk:Button(f, 230, 28, L["Accept and share"], { primary = true })
    yes:SetPoint("BOTTOMLEFT", 20, 16)
    yes:SetScript("OnClick", function() f.answered = true; Answer(true); f:Hide() end)
    local no = sk:Button(f, 230, 28, L["Keep my reports private"])
    no:SetPoint("BOTTOMRIGHT", -20, 16)
    no:SetScript("OnClick", function() f.answered = true; Answer(false); f:Hide() end)

    f.yes, f.no = yes, no
    f:SetScript("OnHide", function(self)
        self.answered = nil
        if ns.ShowNotice then C_Timer.After(0.5, ns.ShowNotice) end   -- the early development notice comes after
    end)
    return f
end

-- Rebuilt on every call, so that it follows the language and the theme
function ns.ShowConsent()
    if window then window:Hide() end
    window = Build()
    ns.consentWindow = window
    window:Show()
    if window.Raise then window:Raise() end
end

local function Check(tries)
    if ns.db.settings.consent ~= nil then return end
    if InCombatLockdown and InCombatLockdown() then
        if (tries or 1) <= 6 then C_Timer.After(15, function() Check((tries or 1) + 1) end) end
        return
    end
    if ns.db.settings.consentRenewed then
        ns.Print(L["The text of the sharing window has changed: it now says that requests with the names you look up are sent too. Sharing stays off until you answer again."])
    end
    ns.ShowConsent()
end

-- Debug (to be removed when the flow is proven): show the window again; reset = also forget the answer
-- and stop sharing, as on a first start.
function ns.DebugConsent(reset)
    if reset then
        ns.db.settings.consent = nil
        if ns.Sync then ns.Sync.SetEnabled(false) end
        ns.Print(L["Debug: the answer was forgotten. Sharing is off until you answer."])
    end
    ns.ShowConsent()
end

ns.RegisterModule({
    OnLogin = function()
        C_Timer.After(3, function() pcall(Check, 1) end)
    end,
})
