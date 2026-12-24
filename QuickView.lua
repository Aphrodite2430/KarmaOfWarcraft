-- Karma of Warcraft - quick rating (inside the karma window)
-- Goes through the players you played with and have not rated yet, one at a time: pick a category,
-- optionally write a short note, Submit (or Skip) and the next player appears.
local _, ns = ...
local L = ns.L

local TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:14|t"
local COLS, BTN_W, BTN_H, GAP = 3, 262, 30, 8

local function ClassHex(class)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return string.format("|cff%02x%02x%02x", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5)) end
    return "|cffffffff"
end

function ns.BuildQuickView(f, sk)
    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()
    p.needReset = true
    p.queue, p.i, p.saved, p.selected = {}, 1, 0, false

    local head = sk:Text(p, 11, "muted")
    head:SetPoint("TOPLEFT", 16, -12)
    head:SetText(L["RATE PLAYERS"])
    p.progress = sk:Text(p, 12, "muted")
    p.progress:SetPoint("TOPRIGHT", -16, -12)
    p.progress:SetJustifyH("RIGHT")
    p.progress:SetWidth(200)

    ---------------------------------------------------------------- the player
    p.name = sk:Text(p, 24, "text")
    p.name:SetPoint("TOPLEFT", 16, -40)
    p.name:SetWidth(560)
    p.detail = sk:Text(p, 13, "muted")
    p.detail:SetPoint("TOPLEFT", 16, -74)
    p.detail:SetWidth(780)

    local line = sk:Line(p)
    line:SetPoint("TOPLEFT", 16, -100)
    line:SetPoint("TOPRIGHT", -16, -100)

    ---------------------------------------------------------------- categories
    local choose = sk:Text(p, 11, "muted")
    choose:SetPoint("TOPLEFT", 16, -114)
    choose:SetText(L["HOW WAS IT TO PLAY WITH THEM?"])

    p.buttons = {}
    for i, cat in ipairs(ns.CATEGORIES) do
        local b = sk:Button(p, BTN_W, BTN_H, "", { align = "LEFT" })
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        b:SetPoint("TOPLEFT", 16 + col * (BTN_W + GAP), -138 - row * (BTN_H + GAP))
        b.cat = cat
        b:SetScript("OnClick", function() p.selected = cat.id; p:Paint() end)
        ns.Tip(b, function() return cat.label end, function() return ns.CategoryTip(cat) end)
        p.buttons[i] = b
    end

    ---------------------------------------------------------------- note
    local noteY = -138 - 3 * (BTN_H + GAP) - 10
    p.edit = sk:EditBox(p, 420, 26)
    p.edit:SetPoint("TOPLEFT", 16, noteY)
    p.edit:SetMaxLetters(ns.NOTE_MAX_CHARS)
    p.edit:SetScript("OnEscapePressed", p.edit.ClearFocus)
    p.edit:SetScript("OnEnterPressed", function() p:Submit() end)
    local ph = sk:Text(p.edit, 12, "muted")
    ph:SetPoint("LEFT", sk.forever and 2 or sk.inputInset, 0)
    ph:SetText(L["Note (optional, shared)"])
    p.count = sk:Text(p, 11, "muted")
    p.count:SetPoint("LEFT", p.edit, "RIGHT", 8, 0)
    p.edit:HookScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        local n = (strlenutf8 or string.len)(text)
        p.count:SetText(n .. "/" .. ns.NOTE_MAX_CHARS)
        sk:Paint(p.count, n >= ns.NOTE_MAX_CHARS - 5 and "accent" or "muted")
        if text == "" and not self:HasFocus() then ph:Show() else ph:Hide() end
    end)
    p.edit:HookScript("OnEditFocusGained", function() ph:Hide() end)
    p.edit:HookScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" then ph:Show() end end)
    ns.Tip(p.edit, L["Note"], string.format(L["A short note, visible to other users of the addon. At most %d characters."], ns.NOTE_MAX_CHARS))

    ---------------------------------------------------------------- actions and messages
    p.submit = sk:Button(p, 150, 28, L["Submit and next"], { primary = true })
    p.submit:SetPoint("TOPLEFT", 16, noteY - 44)
    p.submit:SetScript("OnClick", function() p:Submit() end)
    ns.Tip(p.submit, L["Submit"], L["Save your report and go to the next player. You can change or remove it during the next hour."])
    p.skip = sk:Button(p, 110, 28, L["Skip"])
    p.skip:SetPoint("LEFT", p.submit, "RIGHT", 8, 0)
    p.skip:SetScript("OnClick", function() p:Next(false) end)
    ns.Tip(p.skip, L["Skip"], L["Leave this player for now. They stay in the list of recent players."])

    p.msg = sk:Text(p, 13, "green")
    p.msg:SetPoint("TOPLEFT", 16, noteY - 86)
    p.msg:SetWidth(780)
    p.msg:SetHeight(40)
    p.msg:SetJustifyV("TOP")
    p.msg:SetWordWrap(true)

    ---------------------------------------------------------------- nothing (left) to rate
    p.done = sk:Text(p, 14, "text")
    p.done:SetPoint("TOPLEFT", 16, -60)
    p.done:SetWidth(780)
    p.done:SetJustifyV("TOP")
    p.done:SetWordWrap(true)
    p.done:SetHeight(80)
    p.back = sk:Button(p, 200, 28, L["Back to the window"], { primary = true })
    p.back:SetPoint("TOPLEFT", 16, -150)
    p.back:SetScript("OnClick", function() ns.CloseQuick() end)

    ---------------------------------------------------------------- logic
    -- who can be rated right now, most recent first
    function p:Reset()
        self.needReset = false
        self.queue, self.i, self.saved, self.selected = {}, 1, 0, false
        self.msg:SetText("")
        self.edit:SetText("")
        for _, e in ipairs(ns.Played.List({ unrated = true })) do
            local key = e.key
            if key ~= ns.me and not ns.db.myChars[key] and not ns.AltReporter(key) and ns.CooldownRemaining(key) == 0
                and ns.HavePlayedWith(key) then
                self.queue[#self.queue + 1] = e
            end
        end
    end

    function p:Current() return self.queue[self.i] end

    function p:Next(saved)
        if saved then self.saved = self.saved + 1 end
        self.i = self.i + 1
        self.selected = false
        self.edit:SetText("")
        self.edit:ClearFocus()
        if not saved then self.msg:SetText("") end
        self:Refresh()
    end

    function p:Paint()
        for _, b in ipairs(self.buttons) do
            local text = string.format("%s (%s)", b.cat.label, ns.FormatNumber(b.cat.weight, true))
            if self.selected == b.cat.id then text = TICK .. " " .. text end        -- a tick, not only a colour change
            b:SetText(text)
        end
        self.submit:SetEnabled(self.selected and true or false)
    end

    function p:Submit()
        local e = self:Current()
        if not e then return end
        if not self.selected then
            self.msg:SetText(L["Choose a category first."])
            sk:Paint(self.msg, "accent")
            return
        end
        local label = ns.CAT_BY_ID[self.selected].label
        local ok, reason, remaining = ns.SaveVote(e.key, self.selected, self.edit:GetText())
        if ok then
            self:Next(true)
            local last = string.format(L["Saved: %s for %s."], label, ns.ShortName(e.key))
            self.msg:SetText(TICK .. " " .. last)
            sk:Paint(self.msg, "green")
            return
        end
        local text
        if reason == "level" then text = string.format(L["Only level %d characters can leave reports."], ns.MinReviewerLevel())
        elseif reason == "cooldown" then
            text = string.format(L["You rated %s recently. You can rate them again in %s."], ns.ShortName(e.key), ns.FormatDuration(remaining))
        elseif reason == "noplay" then
            text = string.format(L["You can only rate players you were in a group with in the last %d days."], (ns.PlayRules()))
        elseif reason == "alt" then text = string.format(L["Your character %s already reported %s."], ns.ShortName(remaining), ns.ShortName(e.key))
        elseif reason == "self" then text = L["That is one of your characters."]
        else text = L["This report could not be saved."] end
        self.msg:SetText(text)
        sk:Paint(self.msg, "accent")
    end

    function p:Refresh()
        if self.needReset then self:Reset() end
        local e = self:Current()
        local total = #self.queue
        if not e then
            -- finished, or nobody to rate
            for _, b in ipairs(self.buttons) do b:Hide() end
            self.name:SetText(""); self.detail:SetText("")
            self.edit:Hide(); self.count:Hide(); self.submit:Hide(); self.skip:Hide(); self.msg:Hide()
            self.progress:SetText("")
            self.done:Show(); self.back:Show()
            if total == 0 then
                self.done:SetText(L["Nobody to rate right now. Play in a group and the players will show up here."])
            else
                self.done:SetText(TICK .. " " .. string.format(L["All done. You saved %d of %d reports. Thank you!"], self.saved, total))
            end
            return
        end
        self.done:Hide(); self.back:Hide()
        for _, b in ipairs(self.buttons) do b:Show() end
        self.edit:Show(); self.count:Show(); self.submit:Show(); self.skip:Show(); self.msg:Show()
        self.progress:SetText(string.format(L["Player %d of %d"], self.i, total))
        local prof = ns.db.profiles[e.key]
        self.name:SetText(ClassHex(prof and prof.class) .. ns.ShortName(e.key) .. "|r")
        local bits = {}
        if prof and prof.className then
            bits[#bits + 1] = prof.level and string.format(L["Level %d %s"], prof.level, prof.className) or prof.className
        end
        bits[#bits + 1] = (e.secs or 0) < 60 and L["less than a minute together"]
            or string.format(L["%d min together"], math.floor(e.secs / 60))
        bits[#bits + 1] = ns.TimeAgo(e.t)
        if e.guild then bits[#bits + 1] = "<" .. e.guild .. ">" end
        self.detail:SetText(table.concat(bits, " - "))
        self:Paint()
    end

    return p
end
