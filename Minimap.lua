-- Karma of Warcraft - minimap button
-- Preferred: LibDataBroker + LibDBIcon-1.0 (the standard minimap button, so that
-- minimap managers and the game's own minimap tools can find and organise it).
-- Fallback: our own button, used only when the libraries are not available.
local _, ns = ...
local L = ns.L
local atan2 = math.atan2 or math.atan

local ICON = "Interface\\AddOns\\KarmaOfWarcraft\\Media\\MinimapIcon"
local LDB_NAME = "KarmaOfWarcraft"

local LibStub = _G.LibStub
local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
local useLib = (LDB and DBIcon) and true or false

local function Settings()
    -- LibDBIcon keeps its state in this table: { hide = bool, minimapPos = degrees }
    local s = ns.db.settings
    s.minimap = s.minimap or {}
    if s.minimapAngle and s.minimap.minimapPos == nil then s.minimap.minimapPos = s.minimapAngle end
    if s.minimapHide ~= nil and s.minimap.hide == nil then s.minimap.hide = s.minimapHide end
    s.minimapAngle, s.minimapHide = nil, nil
    return s.minimap
end

local function ShowTooltip(tooltip)
    tooltip:SetText("Karma of Warcraft")
    tooltip:AddLine(L["Left-click: open your karma"], 1, 1, 1)
    tooltip:AddLine(L["Right-click: options"], 1, 1, 1)
    tooltip:AddLine(L["Shift-click: debug report"], 1, 1, 1)
    tooltip:AddLine(L["Drag: move this icon"], 0.7, 0.7, 0.7)
end

---------------------------------------------------------------- library path
local function CreateWithLib()
    local data = LDB:NewDataObject(LDB_NAME, {
        type = "launcher",
        text = "Karma of Warcraft",
        icon = ICON,
        OnClick = function(_, button)
            if button == "RightButton" then ns.ToggleOptions()
            elseif IsShiftKeyDown() then ns.ShowDebug()
            else ns.ToggleHome() end
        end,
        OnTooltipShow = ShowTooltip,
    })
    DBIcon:Register(LDB_NAME, data, Settings())
end

---------------------------------------------------------------- fallback path
local button

local function Reposition()
    if not button then return end
    local angle = math.rad(Settings().minimapPos or 215)
    local radius = Minimap:GetWidth() / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateFallback()
    if button or not Minimap then return end
    button = CreateFrame("Button", "KarmaOfWarcraftMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture(ICON)
    icon:SetPoint("TOPLEFT", 6.5, -5.5)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then ns.ToggleOptions()
            elseif IsShiftKeyDown() then ns.ShowDebug()
            else ns.ToggleHome() end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        ShowTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            Settings().minimapPos = math.deg(atan2(cy / scale - my, cx / scale - mx))
            Reposition()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)

    Reposition()
    if Settings().hide then button:Hide() end
end

---------------------------------------------------------------- public
function ns.MinimapShown()
    return not Settings().hide
end

function ns.SetMinimapShown(show)
    local s = Settings()
    s.hide = not show
    if useLib then
        if s.hide then DBIcon:Hide(LDB_NAME) else DBIcon:Show(LDB_NAME) end
    elseif button then
        if s.hide then button:Hide() else button:Show() end
    end
end

function ns.ToggleMinimapIcon()
    ns.SetMinimapShown(not ns.MinimapShown())
    ns.Print(string.format(L["Minimap icon: %s"], ns.MinimapShown() and L["shown"] or L["hidden"]))
end

function ns.MinimapMode()
    return useLib and "LibDBIcon" or "built-in"
end

ns.RegisterModule({
    OnLogin = function()
        if useLib then CreateWithLib() else CreateFallback() end
    end,
})
