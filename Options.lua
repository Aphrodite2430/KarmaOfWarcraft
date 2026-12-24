-- Karma of Warcraft - entry in the game's options menu
-- The real options live inside the addon window (OptionsView.lua). This page only holds a button that opens them.
local _, ns = ...
local L = ns.L

local panel, category

local function Build()
    panel = CreateFrame("Frame", "KarmaOfWarcraftOptions", UIParent)
    panel.name = "Karma of Warcraft"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Karma of Warcraft")

    local info = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    info:SetWidth(520)
    info:SetJustifyH("LEFT")
    info:SetText(L["The options are in the Karma of Warcraft window."])

    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(220, 28)
    button:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -16)
    button:SetText(L["Open the options"])
    button:SetScript("OnClick", function()
        -- the game's options window would stay on top of ours
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
        ns.OpenOptions()
    end)
    panel.openButton = button
    panel.info, panel.button = info, button
end

-- after a language change
function ns.RelabelOptionsPage()
    if not panel or not panel.info then return end
    panel.info:SetText(L["The options are in the Karma of Warcraft window."])
    panel.button:SetText(L["Open the options"])
end

local function Register()
    local S = _G.Settings
    if S and S.RegisterCanvasLayoutCategory and S.RegisterAddOnCategory then
        category = S.RegisterCanvasLayoutCategory(panel, panel.name)
        S.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

ns.Options = { Panel = function() return panel end }

ns.RegisterModule({
    OnLogin = function()
        pcall(function() Build(); Register() end)
    end,
})
