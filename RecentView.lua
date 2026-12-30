-- Karma of Warcraft - "Recent players" view (inside the karma window)
-- Three tabs: Recent (grouped with, not rated yet), Just rated (rated within the last hour) and My group
-- (the karma of the players in the current group).
-- The list scrolls (mouse wheel and a bar, like the options); only the rows in view exist, and they are reused.
-- A recent row: name (opens the rating page) | quick rating, one click per category | x (hide this player).
local _, ns = ...
local L = ns.L

local POOL_RECENT = 14        -- rows that exist: the ones in view (the list scrolls; the rows are reused)
local POOL_RATED = 16
local ROW_H = 40
local ROW_H_RATED = 30
local NAME_W = 200
local CHIP_MIN, CHIP_PAD, CHIP_GAP, GROUP_GAP, MIN_FONT = 40, 10, 3, 6, 9
local QROW_W, XBTN_W, XBTN_GAP, CHIP_FONT, CHIP_FONT_NARROW = 796, 26, 4, 12, 15
local CONFIRM_SECONDS = 4

local function ClassHex(class)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return string.format("|cff%02x%02x%02x", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5)) end
    return "|cffffffff"
end

-- One word per category for the quick buttons (the full name is in the tooltip)

function ns.BuildRecentView(f, sk)
    -- read now, not when the file loads: the language is set after loading
    local SHORT = {
        helpful = L["Helpful"], skilled = L["Skilled"], reliable = L["Reliable"],
        afk = L["AFK"], mechanics = L["Mechanics"], leaver = L["Leaver"], toxic = L["Toxic"], ninja = L["Ninja"], scam = L["Scam"],
    }
    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()
    p.toTop = true
    p.tab = "recent"

    ---------------------------------------------------------------- top: tabs, clear
    p.tabRecent = sk:Button(p, 120, 24, "")
    p.tabRecent:SetPoint("TOPLEFT", 16, -8)
    p.tabRecent:SetScript("OnClick", function() p.tab = "recent"; p.toTop = true; p:Refresh() end)
    ns.Tip(p.tabRecent, L["Recent"], L["Players you were in a group with and have not rated yet."])
    p.tabRated = sk:Button(p, 120, 24, "")
    p.tabRated:SetPoint("LEFT", p.tabRecent, "RIGHT", 6, 0)
    p.tabRated:SetScript("OnClick", function() p.tab = "rated"; p.toTop = true; p:Refresh() end)
    ns.Tip(p.tabRated, L["Just rated"], L["Players you rated in the last hour. You can still edit or remove those ratings."])

    p.tabGroup = sk:Button(p, 120, 24, "")
    p.tabGroup:SetPoint("LEFT", p.tabRated, "RIGHT", 6, 0)
    p.tabGroup:SetScript("OnClick", function() p.tab = "group"; p.toTop = true; p:Refresh() end)
    ns.Tip(p.tabGroup, L["My group"], L["The karma of the other players in your current group or raid, lowest first."])

    p.clear = sk:Button(p, 170, 24, L["Clear the list"])
    p.clear:SetPoint("TOPRIGHT", -16, -8)
    p.clear:SetScript("OnClick", function()
        if not p.clearArmed then                                  -- first click asks, second one does it
            p.clearArmed = true
            p.clear:SetText(L["Click again to clear"])
            p:Layout()
            C_Timer.After(5, function() if p.clearArmed then p.clearArmed = false; p.clear:SetText(L["Clear the list"]); p:Layout() end end)
            return
        end
        p.clearArmed = false
        p.clear:SetText(L["Clear the list"])
        p:Layout()
        ns.Played.ClearRecent(p.byRun and ns.Runs ~= nil)
        if p.byRun and ns.Runs then ns.Runs.ClearShown() end
        p:Refresh()
    end)
    ns.Tip(p.clear, L["Clear the list"], L["Hides the players in this list. They come back if you play with them again."])

    -- The widths of the top buttons follow their text (other languages, the numbers between brackets); if they do
    -- not fit, the padding shrinks
    local function TextWidth(b)
        local fs = rawget(b, "label") or (b.GetFontString and b:GetFontString())
        local w = fs and fs.GetStringWidth and fs:GetStringWidth()
        return type(w) == "number" and w or 60
    end
    function p:Layout()
        local list = { self.tabRecent, self.tabRated, self.tabGroup }
        if self.view and self.view:IsShown() then list[#list + 1] = self.view end
        list[#list + 1] = self.clear
        local total, avail = 0, (self:GetWidth() or 0) - 32 - 6 * (#list - 1)
        for _, b in ipairs(list) do total = total + TextWidth(b) end
        local pad = math.max(10, math.min(28, (avail - total) / #list))
        for _, b in ipairs(list) do b:SetWidth(math.ceil(TextWidth(b) + pad)) end
    end

    -- the list of the "Recent" tab: divided by activity (run) or flat
    p.collapsed, p.expanded = {}, {}
    p.view = sk:Button(p, 100, 24, "")
    p.view:SetPoint("RIGHT", p.clear, "LEFT", -6, 0)
    p.view:SetScript("OnClick", function()
        p.byRun = not p.byRun
        ns.db.settings.recentByRun = p.byRun
        p.toTop = true
        p:Refresh()
    end)
    ns.Tip(p.view, L["View"], L["Switch between the list divided by activity (dungeon, raid, group...) and the flat list of players."])

    local rule = sk:Text(p, 12, "muted")
    rule:SetPoint("TOPLEFT", 16, -36)
    rule:SetWidth(800)
    rule:SetJustifyH("LEFT")
    rule:SetWordWrap(true)
    p.rule = rule

    p.hdrName = sk:Text(p, 10, "muted")
    p.hdrName:SetPoint("TOPLEFT", 20, -70)
    p.hdrName:SetText(L["PLAYER"])
    p.hdrQuick = sk:Text(p, 10, "muted")
    p.hdrQuick:SetPoint("TOPLEFT", 16 + NAME_W + 6, -70)
    p.hdrQuick:SetText(L["QUICK RATING (one click)"])

    ---------------------------------------------------------------- the scrolling area
    local TOP_Y, BOTTOM_Y = 86, 44
    local sf = CreateFrame("ScrollFrame", nil, p)
    sf:SetPoint("TOPLEFT", 16, -TOP_Y)
    sf:SetPoint("BOTTOMRIGHT", -24, BOTTOM_Y)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(QROW_W, 1)
    sf:SetScrollChild(child)
    sf:EnableMouseWheel(true)
    p.scroll, p.child = sf, child
    child.contentH = 0

    local bar = CreateFrame("Frame", nil, p)
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT", -10, -TOP_Y)
    bar:SetPoint("BOTTOMRIGHT", -10, BOTTOM_Y)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(sk.c.line[1], sk.c.line[2], sk.c.line[3], 0.5)
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(6)
    local thumbTex = thumb:CreateTexture(nil, "OVERLAY")
    thumbTex:SetAllPoints()
    thumbTex:SetColorTexture(sk.c.accent[1], sk.c.accent[2], sk.c.accent[3], 0.9)

    local function Num(v, fallback) v = tonumber(v); return (v and v > 0) and v or fallback end
    local function ViewH() return Num(sf:GetHeight(), 372) end
    local function MaxScroll() return math.max(0, (child.contentH or 0) - ViewH()) end
    local function Offset() return math.max(0, math.min(MaxScroll(), tonumber(sf:GetVerticalScroll()) or 0)) end
    local function UpdateBar()
        local max = MaxScroll()
        if max <= 0 then bar:Hide(); return end
        bar:Show()
        local trackH = Num(bar:GetHeight(), ViewH())
        local thumbH = math.max(24, trackH * ViewH() / (child.contentH or 1))
        thumb:SetHeight(thumbH)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -(Offset() / max) * (trackH - thumbH))
    end
    local function SetScroll(v)
        sf:SetVerticalScroll(math.max(0, math.min(MaxScroll(), v)))
        p:Draw()
    end
    p.SetScroll = SetScroll
    sf:SetScript("OnMouseWheel", function(_, delta) SetScroll(Offset() - delta * ROW_H) end)
    thumb:SetScript("OnMouseDown", function(self)
        self.dragging = true
        self.startY = select(2, GetCursorPosition())
        self.startScroll = Offset()
    end)
    thumb:SetScript("OnMouseUp", function(self) self.dragging = false end)
    thumb:SetScript("OnUpdate", function(self)
        if not self.dragging then return end
        local cy = select(2, GetCursorPosition())
        if type(cy) ~= "number" or type(self.startY) ~= "number" then return end
        local trackH = Num(bar:GetHeight(), ViewH())
        local range = trackH - (tonumber(self:GetHeight()) or 24)
        if range <= 0 then return end
        local dy = (self.startY - cy) / Num(sf:GetEffectiveScale(), 1)
        SetScroll(self.startScroll + dy * MaxScroll() / range)
    end)

    ---------------------------------------------------------------- rows of the "Recent" tab
    local cats = {}
    for _, c in ipairs(ns.CATEGORIES) do cats[#cats + 1] = c end
    local negStart
    for i, c in ipairs(cats) do if c.weight < 0 then negStart = negStart or i end end

    local function Armed(row, chip, on)
        if on then
            chip.armed = true
            chip:SetText(sk.hex("accent") .. L["Confirm?"] .. "|r")
            local token = (chip.token or 0) + 1
            chip.token = token
            C_Timer.After(CONFIRM_SECONDS, function() if chip.token == token and chip.armed then row:Disarm() end end)
        else
            chip.armed = false
            chip.token = (chip.token or 0) + 1
            chip:SetText(chip.normalText)
        end
    end

    -- Width of each button: what its text needs (also "Confirm?"), measured on a real button so the font is the one
    -- that is drawn. If all of them together are too wide for the row, the font of ALL the buttons gets smaller
    -- (down to a minimum) so that the text always stays inside the borders; only as a last resort are they narrowed.
    local function FontOf(b)
        local fs = b.label
        if type(fs) ~= "table" and b.GetFontString then fs = b:GetFontString() end
        return type(fs) == "table" and fs or nil
    end
    local widths, chipFont = {}, nil
    do
        local probe = sk:Button(p, 100, 24, "")
        probe:Hide()
        local pfs = FontOf(probe)
        -- Measure and draw with the SAME font: the addon's text font at a fixed base size (the template font of the
        -- button can differ, e.g. it has no Cyrillic, and then the measure is wrong and the text shrinks for nothing).
        local path, flags = ns.TextFont(), ""
        local base = (path ~= STANDARD_TEXT_FONT) and CHIP_FONT_NARROW or CHIP_FONT   -- the fallback Cyrillic font is small and narrow
        if pfs and pfs.SetFont then pfs:SetFont(path, base, flags) end
        local function Measure(text)
            probe:SetText(text)
            local w = pfs and pfs.GetStringWidth and pfs:GetStringWidth()
            return type(w) == "number" and w or 50
        end
        local confirmW = Measure(L["Confirm?"])
        local raw = {}
        for ci, c in ipairs(cats) do
            raw[ci] = math.max(Measure(SHORT[c.id] or c.label), c.weight < 0 and confirmW or 0)
        end
        local avail = QROW_W - XBTN_W - XBTN_GAP - (NAME_W + 6) - GROUP_GAP - CHIP_GAP * (#cats - 1)
        local function WidthAt(ci, size) return math.max(CHIP_MIN, math.ceil(raw[ci] * size / base) + CHIP_PAD) end
        local function Total(size)
            local t = 0
            for ci = 1, #cats do t = t + WidthAt(ci, size) end
            return t
        end
        local size = base
        while size > MIN_FONT and Total(size) > avail do size = size - 1 end
        local total = 0
        for ci = 1, #cats do widths[ci] = WidthAt(ci, size); total = total + widths[ci] end
        if total > avail then
            local k = avail / total
            for ci = 1, #cats do widths[ci] = math.floor(widths[ci] * k) end
        end
        chipFont = { path, size, flags }
    end

    p.qrows = {}
    for i = 1, POOL_RECENT do
        local row = CreateFrame("Frame", nil, child)
        row:SetSize(QROW_W, ROW_H - 2)
        row:Hide()

        local line = sk:Line(row)
        line:SetPoint("BOTTOMLEFT", 0, 0)
        line:SetPoint("BOTTOMRIGHT", 0, 0)

        local nm = CreateFrame("Button", nil, row)
        nm:SetSize(NAME_W, ROW_H - 4)
        nm:SetPoint("LEFT", 0, 0)
        nm.hl = nm:CreateTexture(nil, "BACKGROUND")
        nm.hl:SetAllPoints()
        nm.hl:SetColorTexture(1, 1, 1, 0.08)
        nm.hl:Hide()
        nm:HookScript("OnEnter", function() nm.hl:Show() end)
        nm:HookScript("OnLeave", function() nm.hl:Hide() end)
        nm.l1 = sk:Text(nm, 13, "text")
        nm.l1:SetPoint("TOPLEFT", 4, -4)
        nm.l1:SetWidth(NAME_W - 8)
        nm.l1:SetJustifyH("LEFT")
        nm.l2 = sk:Text(nm, 11, "muted")
        nm.l2:SetPoint("TOPLEFT", 4, -21)
        nm.l2:SetWidth(NAME_W - 8)
        nm.l2:SetJustifyH("LEFT")
        nm:SetScript("OnClick", function() if row.e then ns.OpenDialog(row.e.key) end end)
        ns.Tip(nm, L["Rate this player"], L["Open this player's karma window to rate them."])
        row.name = nm

        row.chips = {}
        row.far = sk:Text(row, 12, "muted")
        row.far:SetPoint("LEFT", NAME_W + 10, 0)
        row.far:Hide()
        local x = NAME_W + 6
        for ci, c in ipairs(cats) do
            if ci == negStart then x = x + GROUP_GAP end
            local w = widths[ci]
            local chip = sk:Button(row, w, 24, "")
            chip:SetPoint("LEFT", x, 0)
            chip.cat = c
            if chipFont then
                local fs = FontOf(chip)
                if fs and fs.SetFont then fs:SetFont(chipFont[1], chipFont[2], chipFont[3] or "") end
            end
            chip.armed, chip.token = false, 0
            local color = c.weight > 0 and "|cff4be04b" or "|cffff6a55"
            chip.normalText = color .. (SHORT[c.id] or c.label) .. "|r"
            chip:SetText(chip.normalText)
            chip:SetScript("OnClick", function() p:QuickRate(row, chip) end)
            ns.Tip(chip, function()
                return string.format("%s (%s)", c.label, ns.FormatNumber(c.weight, true))
            end, function()
                local who = row.e and ns.ShortName(row.e.key) or ""
                local t = string.format(L["Rate %s now with one click, without a note. You can still edit or remove it for %d minutes."], who, ns.REVIEW_COOLDOWN / 60)
                if c.weight < 0 then t = t .. " " .. L["Click twice to confirm."] end
                return t
            end)
            row.chips[ci] = chip
            x = x + w + CHIP_GAP
        end
        function row:Disarm() for _, ch in ipairs(self.chips) do if ch.armed then Armed(self, ch, false) end end end

        local rm = sk:Button(row, 26, 24, "x")
        rm:SetPoint("RIGHT", 0, 0)
        rm:SetScript("OnClick", function()
            local e = row.e
            if not e then return end
            if e.sec and e.sec.kind == "run" then ns.Runs.HideMember(e.sec.run, e.key)
            elseif e.sec and e.sec.kind == "trades" then ns.Runs.HideTrade(e.tradeEvent)
            else ns.Played.Hide(e.key) end
            p:Refresh()
        end)
        ns.Tip(rm, L["Remove from the list"], function()
            local e = row.e
            if e and e.sec and e.sec.kind == "run" then return L["Hides only this player in this activity. They stay in the other places."] end
            if e and e.sec and e.sec.kind == "trades" then return L["Hides only this trade."] end
            return L["Hides only this player. They come back if you play with them again."]
        end)
        row.remove = rm

        -- heading of a section (activity, trades, other players) and the "N more players" line
        local hd = CreateFrame("Frame", nil, row)
        hd:SetAllPoints(row)
        hd.bg = hd:CreateTexture(nil, "BACKGROUND")
        hd.bg:SetAllPoints()
        hd.bg:SetColorTexture(1, 1, 1, 0.06)
        hd.toggle = sk:Button(hd, 26, 24, "-")
        hd.toggle:SetPoint("LEFT", 0, 0)
        hd.title = sk:Text(hd, 13, "text")
        hd.title:SetPoint("TOPLEFT", 36, -4)
        hd.title:SetWidth(QROW_W - 36 - XBTN_W - 12)
        hd.title:SetJustifyH("LEFT")
        hd.meta = sk:Text(hd, 11, "muted")
        hd.meta:SetPoint("TOPLEFT", 36, -21)
        hd.meta:SetWidth(QROW_W - 36 - XBTN_W - 12)
        hd.meta:SetJustifyH("LEFT")
        hd.close = sk:Button(hd, 26, 24, "x")
        hd.close:SetPoint("RIGHT", 0, 0)
        hd.more = CreateFrame("Button", nil, hd)
        hd.more:SetAllPoints(hd)
        hd.more:SetScript("OnClick", function() if row.item and row.item.sec then p.expanded[row.item.sec.id] = true; p:Refresh() end end)
        hd.toggle:SetScript("OnClick", function()
            local it = row.item
            if it and it.sec then p.collapsed[it.sec.id] = not p.collapsed[it.sec.id]; p:Refresh() end
        end)
        hd.close:SetScript("OnClick", function()
            local it = row.item
            if it and it.sec then ns.Runs.HideSection(it.sec); p:Refresh() end
        end)
        ns.Tip(hd.toggle, function() return (row.item and row.item.sec and p.collapsed[row.item.sec.id]) and L["Expand"] or L["Collapse"] end, "")
        ns.Tip(hd.close, function() return (row.item and row.item.sec and row.item.sec.kind == "run") and L["Close this run"] or L["Close this section"] end,
            function() return (row.item and row.item.sec and row.item.sec.kind == "run")
                and L["Hides this activity and its players from the list. They stay in the other activities and in the flat list."]
                or L["Hides everybody in this section from the list. They come back if you play with them again."] end)
        hd:Hide()
        row.hd = hd

        p.qrows[i] = row
    end

    ---------------------------------------------------------------- rows of the "Just rated" tab
    p.rows = {}
    for i = 1, POOL_RATED do
        local b = sk:Button(child, QROW_W, ROW_H_RATED - 4, "", { align = "LEFT" })
        b.right = sk:Text(b, 13, "text")                  -- used by the group tab: the karma, on the right
        b.right:SetPoint("RIGHT", -10, 0)
        b.right:SetJustifyH("RIGHT")
        b:Hide()
        p.rows[i] = b
    end

    p.empty = sk:Text(p, 13, "muted")
    p.empty:SetPoint("TOPLEFT", 20, -80)
    p.empty:SetWidth(780)
    p.empty:SetWordWrap(true)

    ---------------------------------------------------------------- bottom: summary, message
    p.summary = sk:Text(p, 13, "text")
    p.summary:SetPoint("BOTTOMRIGHT", -16, 16)
    p.summary:SetWidth(560)
    p.summary:SetJustifyH("RIGHT")
    p.msg = sk:Text(p, 12, "green")
    p.msg:SetPoint("BOTTOMRIGHT", -16, 16)
    p.msg:SetWidth(520)
    p.msg:SetJustifyH("RIGHT")

    ---------------------------------------------------------------- one click rating
    function p:QuickRate(row, chip)
        local e = row.e
        if not e then return end
        local c = chip.cat
        if c.weight < 0 and not chip.armed then            -- negative: ask by pressing the same button again
            row:Disarm()
            Armed(row, chip, true)
            return
        end
        row:Disarm()
        local ok, reason, remaining = ns.SaveVote(e.key, c.id, "")
        if ok then
            self.msg:SetText(string.format(L["Saved: %s for %s."], c.label, ns.ShortName(e.key)))
            sk:Paint(self.msg, "green")
        else
            self.msg:SetText(ns.SaveErrorText(e.key, reason, remaining))
            sk:Paint(self.msg, "accent")
        end
        self:Refresh()
    end

    ---------------------------------------------------------------- the people in the current group
    -- Lowest karma first; players nobody has reported yet come last.
    local function GroupList()
        local out = {}
        if not IsInGroup() then return out, false end
        local prefix = IsInRaid() and "raid" or "party"
        for i = 1, GetNumGroupMembers() do
            local unit = prefix .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                local ok, key = pcall(ns.UnitKey, unit)
                if ok and key then
                    local score, count = ns.GetScore(key)
                    local _, class = UnitClass(unit)
                    local guild = GetGuildInfo and GetGuildInfo(unit)
                    out[#out + 1] = { key = key, score = score, count = count, class = class,
                        guild = type(guild) == "string" and guild or nil }
                end
            end
        end
        table.sort(out, function(a, b)
            local ak, bk = a.count > 0, b.count > 0
            if ak ~= bk then return ak end
            if ak and a.score ~= b.score then return a.score < b.score end
            return a.key < b.key
        end)
        return out, true
    end

    ---------------------------------------------------------------- filling the rows in view
    local function FillQuick(row, item, e)
        row.item = item or false
        if item and item.kind ~= "player" then
            row.e = false
            row:Disarm()
            row.name:Hide(); row.far:Hide(); row.remove:Hide()
            for _, ch in ipairs(row.chips) do ch:Hide() end
            local sec, hd = item.sec, row.hd
            hd:Show()
            hd.more:SetShown(item.kind == "more")
            if item.kind == "more" then
                hd.toggle:Hide(); hd.close:Hide(); hd.meta:SetText("")
                hd.title:SetText(sk.hex("muted") .. string.format(L["%d more players. Click to show them."], item.n) .. "|r")
            else
                hd.toggle:Show()
                hd.toggle:SetText(p.collapsed[sec.id] and "+" or "-")
                local title, meta
                if sec.kind == "run" then
                    local r = sec.run
                    title = (p.KIND[r.kind] or L["Activity"]) .. ": " .. tostring(r.name or "?")
                    if r.diff and r.diff ~= "" and r.kind ~= "world" then title = title .. " (" .. r.diff .. ")" end
                    meta = ns.Runs.When(r.t0 or 0, r.t1) .. "  -  " .. string.format(L["Players: %d"], #sec.players)
                elseif sec.kind == "trades" then
                    title = L["Trades"]
                    meta = string.format(L["Players: %d"], #sec.players)
                else
                    title = L["Other players"]
                    meta = L["Not in a recorded activity: met earlier, or in a short group outside instances."]
                end
                if item.cont then title = title .. "  " .. sk.hex("muted") .. "(" .. L["continued"] .. ")|r" end
                hd.title:SetText(title)
                hd.meta:SetText(meta)
                hd.close:Show()
            end
            row:SetAlpha(1)
            row:Show()
        elseif item or e then
            if row.hd then row.hd:Hide() end
            row.name:Show(); row.remove:Show()
            if item then                                         -- a player of a section: seconds of THIS activity
                local pe, v = item.p.e, {}
                for k, val in pairs(pe) do v[k] = val end
                v.sec = item.sec
                if item.sec.kind == "run" then v.secs, v.trade = item.p.secs, nil
                elseif item.sec.kind == "trades" then v.tradeEvent = item.p.trade end
                e = v
            end
            row.e = e
            row:Disarm()
            local prof = ns.db.profiles[e.key]
            row.name.l1:SetText(ClassHex(prof and prof.class) .. ns.ShortName(e.key) .. "|r")
            local together
            if e.tradeEvent then
                local ev = e.tradeEvent
                together = (ev.zone and string.format(L["Trade in %s"], ev.zone) or L["trade completed"])
                    .. ((ev.n or 1) > 1 and (" (x" .. ev.n .. ")") or "") .. "  -  " .. ns.Runs.When(ev.t or 0)
            else
                together = (e.secs < ns.MinSharedSecs() and e.trade) and L["trade completed"]
                    or (e.secs < 60 and L["less than a minute together"])
                    or string.format(L["%d min together"], math.floor(e.secs / 60))
            end
            local guild = e.guild and ("<" .. e.guild .. ">  ") or ""
            local again = e.ratedAgo and ("  -  " .. string.format(L["rated %s ago"], ns.FormatDays(e.ratedAgo))) or ""
            row.name.l2:SetText(guild .. together .. again)
            -- already rated (one rating per player, the same in every activity): no buttons, only what was given
            local done = e.rated and not e.ratedAgo
            local why = e.levelProblem
            for _, ch in ipairs(row.chips) do ch:SetShown(not why and not done) end
            if done then
                local mine = ns.MyVote(ns.db.votes[e.key])
                local cat = mine and ns.CAT_BY_ID[mine.cat]
                row.far:SetText(string.format(L["Rated: %s"], cat and cat.label or "?") .. (mine and ("  -  " .. ns.TimeAgo(mine.t)) or ""))
                row.far:Show()
            elseif why then
                row.far:SetText(why == "unknown" and L["Level unknown: can't be rated."]
                    or string.format(L["More than %d levels away: can't be rated."], ns.LevelRange()))
                row.far:Show()
            else
                row.far:Hide()
            end
            row:SetAlpha(done and 0.75 or 1)
            row:Show()
        else
            row.e = false
            row:Hide()
        end
    end

    local function FillLine(row, e, showGroup)
        if e and showGroup then
            local prof = ns.db.profiles[e.key]
            local text = ClassHex(e.class or (prof and prof.class)) .. ns.ShortName(e.key) .. "|r"
            if e.guild then text = text .. "  " .. sk.hex("muted") .. "<" .. e.guild .. ">|r" end
            row:SetText(text)
            if e.count > 0 then
                row.right:SetText(ns.ColorScore(e.score, 13, e.count) .. "  " .. sk.hex("muted") .. ns.Votes(e.count) .. "|r")
            else
                row.right:SetText(sk.hex("muted") .. "-   " .. L["No reports yet"] .. "|r")
            end
            row:SetScript("OnClick", function() ns.OpenDialog(e.key) end)
            if not row.tipped then
                row.tipped = true
                ns.Tip(row, L["Open this player's page"], L["Shows the karma, the reports and the rating options of this player."])
            end
            row:Show()
        elseif e then
            local prof = ns.db.profiles[e.key]
            local text = ClassHex(prof and prof.class) .. ns.ShortName(e.key) .. "|r"
                .. "   " .. sk.hex("muted") .. ns.TimeAgo(e.at) .. " - "
                .. string.format(L["%s left to edit"], ns.FormatDuration(e.left))
            if e.guild then text = text .. " - <" .. e.guild .. ">" end
            text = text .. "|r"
            row:SetText(text)
            row.right:SetText("")
            row:SetScript("OnClick", function() ns.OpenDialog(e.key) end)
            if not row.tipped then
                row.tipped = true
                ns.Tip(row, L["Rate this player"], L["Open this player's karma window to rate them."])
            end
            row:Show()

        end
    end

    -- Binds the rows that exist to the items in view (the position depends on the scroll)
    function p:Draw()
        local items, h = self.items or {}, self.rowH or ROW_H
        child.contentH = #items * h
        child:SetHeight(math.max(1, child.contentH))
        local off = Offset()
        if tonumber(sf:GetVerticalScroll()) and sf:GetVerticalScroll() ~= off then sf:SetVerticalScroll(off) end
        local first = math.floor(off / h) + 1
        local recent = self.tab == "recent"
        local pool, other = recent and self.qrows or self.rows, recent and self.rows or self.qrows
        for _, r in ipairs(other) do r:Hide() end
        for i, row in ipairs(pool) do
            local it = items[first + i - 1]
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(first + i - 2) * h)
            if recent then
                if it and it.kind == "flat" then FillQuick(row, nil, it.e)
                elseif it then FillQuick(row, it, nil)
                else FillQuick(row, nil, nil) end
            elseif it then
                FillLine(row, it, self.tab == "group")
            else
                row:Hide()
            end
        end
        UpdateBar()
    end

    ---------------------------------------------------------------- refresh
    function p:Refresh()
        local recent = ns.Played.List({ unrated = true })
        local rated = ns.Played.JustRated()
        local members, inGroup = GroupList()
        local tab = self.tab
        local showRated, showGroup = tab == "rated", tab == "group"
        local list = showGroup and members or (showRated and rated or recent)
        local function Tab(btn, label, n, active)
            btn:SetText((active and sk.hex("accent") or "") .. label .. " (" .. n .. ")" .. (active and "|r" or ""))
        end
        Tab(self.tabRecent, L["Recent"], #recent, tab == "recent")
        Tab(self.tabRated, L["Just rated"], #rated, showRated)
        Tab(self.tabGroup, L["My group"], #members, showGroup)
        if showGroup then
            self.rule:SetText(L["The karma of the other players in your group, lowest first. Click a name to open their page."])
            self.empty:SetText(inGroup and L["Nobody else is in your group."] or L["You are not in a group."])
        elseif showRated then
            self.rule:SetText(string.format(L["You can edit or remove a rating for %d minutes after you gave it."], ns.REVIEW_COOLDOWN / 60))
            self.empty:SetText(L["Nobody rated in the last hour."])
        else
            self.rule:SetText(string.format(L["You can rate players for %d days after you were in a group with them."], ns.PlayRules())
                .. " " .. string.format(L["Only players you spent at least %d seconds with, or traded with, are listed."], ns.Played.MIN_LISTED))
            self.empty:SetText(L["Nobody yet. Play in a group and they will show up here."])
        end
        if self.byRun == nil then self.byRun = ns.db.settings.recentByRun ~= false end
        local runPages, nothing
        if tab == "recent" and self.byRun and ns.Runs then
            local byKey = {}
            for _, e in ipairs(ns.Played.List({})) do byKey[e.key] = e end
            local sections = ns.Runs.Sections(byKey)
            runPages = ns.Runs.Pages(sections, self, 1e9)      -- one long page: the list scrolls
            nothing = #sections == 0
        end

        -- group summary: average of the known karmas
        if showGroup and #members > 0 then
            local known, sum = 0, 0
            for _, m in ipairs(members) do if m.count > 0 then known = known + 1; sum = sum + m.score end end
            if known > 0 then
                self.summary:SetText(string.format(L["Group average: %s (%d of %d players with reports)"],
                    ns.ColorScore(sum / known, 12, known), known, #members))
            else
                self.summary:SetText(string.format(L["Group average: %s (%d of %d players with reports)"], ns.WordScaleOn() and ns.NoKarma() or "-", 0, #members))
            end
        else
            self.summary:SetText("")
        end

        -- what the list holds: by activity (headings and players), flat (players), or one line each
        self.KIND = { party = L["Dungeon"], raid = L["Raid"], pvp = L["Battleground"], arena = L["Arena"], world = L["Group, open world"] }
        local items = {}
        if tab == "recent" then
            if runPages then
                for _, pg in ipairs(runPages) do for _, it in ipairs(pg) do items[#items + 1] = it end end
            else
                for _, e in ipairs(list) do items[#items + 1] = { kind = "flat", e = e } end
            end
        else
            items = list
        end
        self.items, self.rowH = items, (tab == "recent") and ROW_H or ROW_H_RATED
        if self.toTop == true then sf:SetVerticalScroll(0); self.toTop = false end
        self:Draw()
        self.hdrName:SetShown(tab == "recent")
        self.hdrQuick:SetShown(tab == "recent")
        self.clear:SetShown(tab == "recent")
        self.clear:SetEnabled(#recent > 0)
        self.view:SetShown(tab == "recent")
        self.view:SetText(self.byRun and L["By run"] or L["By player"])
        self:Layout()
        local isEmpty = (runPages and nothing) or (not runPages and #list == 0)
        if isEmpty then self.empty:Show() else self.empty:Hide() end
    end
    p.GroupList = GroupList
    ns.recentViewPanel = p
    return p
end

-- the group changes: refresh the "My group" tab if it is on screen
ns.RegisterModule({
    OnGroupUpdate = function()
        local p = ns.recentViewPanel
        if p and p:IsShown() and p.tab == "group" then p:Refresh() end
    end,
})
