-- Karma of Warcraft - options view (inside the karma window)
-- Shown instead of the karma panels when the Options button is pressed (or with /karma options and the
-- minimap right-click). Built with the window's own skin, so it follows the theme.
local _, ns = ...
local L = ns.L

local CARD_W, CARD_H, CARD_STEP = 250, 130, 272

function ns.BuildOptionsView(f, sk)
    -- looked up here (not at load time) so that they follow the active language
    local THEME_NAMES = {
        ["modern-gold"] = L["Modern gold"],
        ["modern-dark"] = L["Modern dark"],
        ["forever"] = L["Forever"],
    }

    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()
    p.controls = {}
    local refreshers = {}

    ---------------------------------------------------------------- theme previews
    local head = sk:Text(p, 11, "muted")
    head:SetPoint("TOPLEFT", 16, -12)
    head:SetText(L["WINDOW THEME"])

    p.cards = {}
    for i, t in ipairs(ns.THEMES) do
        local x = 20 + (i - 1) * CARD_STEP
        local sel = CreateFrame("Frame", nil, p, BackdropTemplateMixin and "BackdropTemplate" or nil)
        sel:SetPoint("TOPLEFT", x - 3, -33)
        sel:SetSize(CARD_W + 6, CARD_H + 6)
        if sel.SetBackdrop then
            sel:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
        end

        local card = ns.BuildThemePreview(p, t.id, CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", x, -36)
        card:SetScript("OnClick", function() ns.SetTheme(t.id) end)

        local name = sk:Text(p, 12, "text")
        name:SetPoint("TOPLEFT", x, -36 - CARD_H - 8)
        p.cards[t.id] = { card = card, sel = sel, name = name }
    end
    refreshers[#refreshers + 1] = function()
        local c = sk.c
        for id, w in pairs(p.cards) do
            local on = (id == ns.db.settings.theme)
            if w.sel.SetBackdropBorderColor then
                if on then
                    w.sel:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1)
                else
                    w.sel:SetBackdropBorderColor(0, 0, 0, 0)
                end
            end
            w.name:SetText((on and (sk.hex("accent") .. "> |r") or "") .. (THEME_NAMES[id] or id))
        end
    end

    ---------------------------------------------------------------- check boxes
    local y = -36 - CARD_H - 36
    local function Tip(widget, title, tip)
        if not tip then return end
        widget:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    local function Check(key, label, tip, get, set)
        local cb = sk:CheckBox(p)
        cb:SetPoint("TOPLEFT", 18, y + 2)
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            p:Refresh()
        end)
        local fs = sk:Text(p, 13, "text")
        fs:SetPoint("LEFT", cb, "RIGHT", 8, 0)
        fs:SetText(label)
        Tip(cb, label, tip)
        p.controls[key] = cb
        refreshers[#refreshers + 1] = function() cb:SetChecked(get() and true or false) end
        y = y - 30
    end

    Check("minimap", L["Minimap button"], L["Show or hide the button near the minimap. Left-click opens the window, right-click the options, Shift-click the debug report."],
        function() return ns.MinimapShown() end,
        function(v) ns.SetMinimapShown(v) end)
    Check("sync", L["Share reports with other users"],
        L["Uses a hidden chat channel. Your reports, including the short note, are visible to other Karma of Warcraft users."],
        function() return ns.db.settings.sync ~= false end,
        function(v) ns.db.settings.sync = v; ns.Sync.SetEnabled(v) end)
    Check("notes", L["Show notes written by other users"], L["Notes are filtered for offensive words. Your own notes are always shown."],
        function() return ns.db.settings.showNotes ~= false end,
        function(v) ns.db.settings.showNotes = v end)
    Check("warn", L["Warn when I join a group with low-karma players"], L["A message in the chat when someone in your group has a karma at or below the threshold."],
        function() return ns.db.settings.warn ~= false end,
        function(v) ns.db.settings.warn = v end)
    -- warning threshold: free number, checked when you press Enter or leave the box.
    -- Sits under the warning check box and is switched off with it.
    do
        local fs = sk:Text(p, 13, "text")
        fs:SetPoint("TOPLEFT", 50, y - 5)
        fs:SetWidth(250)
        fs:SetText(string.format(L["Warning threshold (%d-%d)"], ns.THRESHOLD_MIN, ns.THRESHOLD_MAX))
        local edit = sk:EditBox(p, 80, 24)
        edit:SetPoint("TOPLEFT", 310, y)
        edit:SetNumeric(true)
        edit:SetMaxLetters(5)
        edit:SetAutoFocus(false)
        local function Show() edit:SetText(tostring(ns.db.settings.threshold or ns.DEFAULT_THRESHOLD)) end
        local function Commit()
            local text = edit:GetText() or ""
            local n = ns.ParseThreshold(text)
            if n then
                ns.db.settings.threshold = n
            elseif text ~= "" then
                ns.Print(string.format(L["Enter a whole number between %d and %d."], ns.THRESHOLD_MIN, ns.THRESHOLD_MAX))
            end
            Show()                                    -- an invalid entry goes back to the current value
        end
        edit:SetScript("OnEnterPressed", function(self) Commit(); self:ClearFocus() end)
        edit:SetScript("OnEditFocusLost", Commit)
        edit:SetScript("OnEscapePressed", function(self) Show(); self:ClearFocus() end)
        Tip(edit, L["Warning threshold"], L["Warn at or below this karma."])
        p.controls.threshold = edit
        p.CommitThreshold = Commit
        refreshers[#refreshers + 1] = function()
            local on = ns.db.settings.warn ~= false
            if not on and edit:HasFocus() then edit:ClearFocus() end
            if not edit:HasFocus() then Show() end
            -- only meaningful while the warning is on
            edit:SetEnabled(on)
            edit:EnableMouse(on)
            edit:SetAlpha(on and 1 or 0.4)
            fs:SetAlpha(on and 1 or 0.4)
        end
        y = y - 36
    end

    Check("lfg", L["Karma in the Group Finder (experimental)"], L["Shows the karma of group leaders next to each group in the Group Finder."],
        function() return ns.db.settings.lfg ~= false end,
        function(v) ns.db.settings.lfg = v end)

    Check("remind", L["Remind me to rate the players I played with"],
        L["After a dungeon, raid or battleground (or when you leave a group) a small message offers to rate the players you played with for at least 5 minutes."],
        function() return ns.db.settings.remind ~= false end,
        function(v) ns.db.settings.remind = v end)

    Check("marks", L["Icons next to scores (tick above the starting karma, cross below)"],
        L["Helps tell good and bad scores apart without relying on colour alone."],
        function() return ns.db.settings.marks ~= false end,
        function(v) ns.db.settings.marks = v; if ns.RefreshWindow then ns.RefreshWindow() end end)

    ---------------------------------------------------------------- number and language
    y = y - 8
    local line = sk:Line(p)
    line:SetPoint("TOPLEFT", 16, y + 4)
    line:SetPoint("TOPRIGHT", -16, y + 4)
    y = y - 14

    -- language: one button, each click goes to the next entry
    do
        local fs = sk:Text(p, 13, "text")
        fs:SetPoint("TOPLEFT", 20, y - 5)
        fs:SetWidth(280)
        fs:SetText(L["Language"])
        local b = sk:Button(p, 200, 24, "")
        b:SetPoint("TOPLEFT", 310, y)
        local order = { "auto" }
        for _, l in ipairs(ns.LANGUAGES) do order[#order + 1] = l.code end
        b:SetScript("OnClick", function()
            local cur = ns.db.settings.language or "auto"
            local nextIndex = 1
            for i, code in ipairs(order) do if code == cur then nextIndex = i % #order + 1 end end
            ns.SetLanguage(order[nextIndex])          -- rebuilds the window: this view is replaced
        end)
        Tip(b, L["Language"], L["Click to change the language."])
        p.controls.language = b
        refreshers[#refreshers + 1] = function()
            local cur = ns.db.settings.language or "auto"
            if cur == "auto" then
                b:SetText(L["Automatic"] .. " (" .. ns.LanguageName(ns.activeLanguage or "enUS") .. ")")
            else
                b:SetText(ns.LanguageName(cur))
            end
        end
    end

    function p:Refresh()
        for _, fn in ipairs(refreshers) do fn() end
    end
    return p
end
