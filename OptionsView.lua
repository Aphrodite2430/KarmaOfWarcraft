-- Karma of Warcraft - options view (inside the karma window)
-- Shown instead of the karma panels when the Options button is pressed (or with /karma options and the
-- minimap right-click). Built with the window's own skin, so it follows the theme.
-- A menu on the left chooses the category (General, Theme, Accessibility, Experimental); the page of the chosen
-- category is shown in a scrolling area, so there is room for more options later without making anything smaller.
local _, ns = ...
local L = ns.L

local MENU_W = 150
local PAGE_W = 612
local CARD_W, CARD_H, CARD_STEP = 196, 112, 208

function ns.BuildOptionsView(f, sk)
    -- looked up here (not at load time) so that they follow the active language
    local THEME_NAMES = {
        ["modern-gold"] = L["Modern gold"],
        ["modern-dark"] = L["Modern dark"],
        ["forever"] = L["Forever"],
        ["christmas"] = L["Christmas"],
        ["darkmoon"] = L["Darkmoon Faire"],
        ["lunar"] = L["Lunar Festival"],
        ["love"] = L["Love is in the Air"],
        ["noblegarden"] = L["Noblegarden"],
        ["midsummer"] = L["Midsummer"],
        ["harvest"] = L["Harvest Festival"],
        ["hallow"] = L["Hallow's End"],
    }
    local CATEGORIES = {
        { id = "general", label = L["General"] },
        { id = "theme", label = L["Theme"] },
        { id = "access", label = L["Accessibility"] },
        { id = "ignored", label = L["Ignored reviewers"] },
        { id = "blacklist", label = L["Blacklist"] },
        { id = "experimental", label = L["Experimental"] },
        { id = "report", label = L["Links and reports"] },
    }

    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()
    p.controls = {}
    p.cards = {}
    local refreshers = {}
    local Tip = ns.Tip

    ---------------------------------------------------------------- menu on the left
    p.menu = {}
    for i, cat in ipairs(CATEGORIES) do
        local b = sk:Button(p, MENU_W, 28, cat.label, { align = "LEFT" })
        b:SetPoint("TOPLEFT", 12, -12 - (i - 1) * 34)
        b:SetScript("OnClick", function() p:ShowCategory(cat.id) end)
        p.menu[cat.id] = b
    end
    local divider = p:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(sk.c.line[1], sk.c.line[2], sk.c.line[3], sk.c.line[4] or 1)
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", MENU_W + 22, -10)
    divider:SetPoint("BOTTOMLEFT", MENU_W + 22, 10)

    ---------------------------------------------------------------- scrolling area
    local scroll = ns.NewScroll(p, sk, { left = MENU_W + 34, top = 8, right = 24, bottom = 8, width = PAGE_W, step = 40, fallbackH = 460 })
    local child = scroll.child

    ---------------------------------------------------------------- pages
    local pages = {}
    local function NewPage(id)
        local fr = CreateFrame("Frame", nil, child)
        fr:SetPoint("TOPLEFT", 0, 0)
        fr:SetSize(PAGE_W, 10)
        fr:Hide()
        local page = { frame = fr, y = -8 }
        pages[id] = page
        return page
    end

    local function Check(page, key, label, tip, get, set)
        local cb = sk:CheckBox(page.frame)
        cb:SetPoint("TOPLEFT", 6, page.y + 2)
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            p:Refresh()
        end)
        local fs = sk:Text(page.frame, 13, "text")
        fs:SetPoint("LEFT", cb, "RIGHT", 8, 0)
        fs:SetText(label)
        Tip(cb, label, tip)
        p.controls[key] = cb
        refreshers[#refreshers + 1] = function() cb:SetChecked(get() and true or false) end
        page.y = page.y - 30
    end

    local function Heading(page, text)
        local h = sk:Text(page.frame, 11, "muted")
        h:SetPoint("TOPLEFT", 6, page.y - 2)
        h:SetText(text)
        page.y = page.y - 22
        return h
    end

    local function Note(page, text)
        local n = sk:Text(page.frame, 12, "muted")
        n:SetPoint("TOPLEFT", 6, page.y)
        n:SetWidth(PAGE_W - 12)
        n:SetWordWrap(true)
        n:SetJustifyV("TOP")
        n:SetText(text)
        page.y = page.y - 34
    end

    ---------------------------------------------------------------- General
    do
        local g = NewPage("general")
        local fs = sk:Text(g.frame, 13, "text")
        fs:SetPoint("TOPLEFT", 6, g.y - 5)
        fs:SetWidth(230)
        fs:SetText(L["Language"])
        local b = sk:Button(g.frame, 200, 24, "")
        b:SetPoint("TOPLEFT", 250, g.y)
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
        g.y = g.y - 34

        local line = sk:Line(g.frame)
        line:SetPoint("TOPLEFT", 6, g.y + 12)
        line:SetPoint("TOPRIGHT", -6, g.y + 12)
        g.y = g.y - 8

        Check(g, "minimap", L["Minimap button"], L["Show or hide the button near the minimap. Left-click opens the window, right-click the options, Shift-click the links and reports."],
            function() return ns.MinimapShown() end,
            function(v) ns.SetMinimapShown(v) end)
        Check(g, "sync", L["Share reports with other users"],
            L["Uses a hidden chat channel. Your reports, including the short note, are visible to other Karma of Warcraft users."],
            function() return ns.db.settings.consent == true and ns.db.settings.sync ~= false end,
            function(v)
                if v and ns.db.settings.consent == nil then ns.ShowConsent(); return end   -- answered in the window
                ns.db.settings.sync = v
                if v then ns.db.settings.consent = true; ns.db.settings.consentVersion = ns.CONSENT_VERSION end
                ns.Sync.SetEnabled(v)
            end)
        Check(g, "notes", L["Show notes written by other users"], L["Notes are filtered for offensive words. Your own notes are always shown."],
            function() return ns.db.settings.showNotes ~= false end,
            function(v) ns.db.settings.showNotes = v end)
        Check(g, "warn", L["Warn when I join a group with low-karma players"], L["A message in the chat when someone in your group has a karma at or below the threshold."],
            function() return ns.db.settings.warn ~= false end,
            function(v) ns.db.settings.warn = v end)
        -- warning threshold: free number, checked when you press Enter or leave the box.
        -- Sits under the warning check box and is switched off with it.
        do
            local label = sk:Text(g.frame, 13, "text")
            label:SetPoint("TOPLEFT", 38, g.y - 5)
            label:SetWidth(250)
            label:SetText(string.format(L["Warning threshold (%d-%d)"], ns.THRESHOLD_MIN, ns.THRESHOLD_MAX))
            local edit = sk:EditBox(g.frame, 80, 24)
            edit:SetPoint("TOPLEFT", 300, g.y)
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
                label:SetAlpha(on and 1 or 0.4)
            end
            g.y = g.y - 33
        end
        Check(g, "remind", L["Remind me to rate the players I played with"],
            L["When you leave a group, a small message offers to rate the players you played with for at least 5 minutes. A number on the minimap button shows how many are waiting."],
            function() return ns.db.settings.remind ~= false end,
            function(v) ns.db.settings.remind = v end)
        Check(g, "askDebug", L["Ask me to send the debug report (beta)"],
            L["From time to time a window asks you to copy the debug report and send it, so that we can see how the addon behaves. Turn this off if you do not want to see it."],
            function() return ns.db.settings.askDebug ~= false end,
            function(v) ns.db.settings.askDebug = v end)
        local line2 = sk:Line(g.frame)
        line2:SetPoint("TOPLEFT", 6, g.y + 4)
        line2:SetPoint("TOPRIGHT", -6, g.y + 4)
        g.y = g.y - 12
        local del = sk:Button(g.frame, 200, 24, L["Delete my data..."])
        del:SetPoint("TOPLEFT", 6, g.y)
        del:SetScript("OnClick", function() ns.AskDeleteData() end)
        Tip(del, L["Delete my data..."], L["Shows what is stored and asks before deleting it: your reports, the reports you received, the players you played with. Your settings stay."])
        p.controls.deleteData = del
        g.y = g.y - 34
        g.height = -g.y + 12
    end

    ---------------------------------------------------------------- Theme
    do
        local t = NewPage("theme")
        Heading(t, L["WINDOW THEME"])
        local PER_ROW, ROW_STEP = 3, CARD_H + 38
        local base, season = {}, {}
        for _, th in ipairs(ns.THEMES) do
            if th.group == "season" then season[#season + 1] = th else base[#base + 1] = th end
        end
        local function Cards(list)
            local top = t.y
            for i, th in ipairs(list) do
                local x = 6 + ((i - 1) % PER_ROW) * CARD_STEP
                local y = top - math.floor((i - 1) / PER_ROW) * ROW_STEP
                local sel = CreateFrame("Frame", nil, t.frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
                sel:SetPoint("TOPLEFT", x - 3, y + 3)
                sel:SetSize(CARD_W + 6, CARD_H + 6)
                if sel.SetBackdrop then
                    sel:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
                end
                local card = ns.BuildThemePreview(t.frame, th.id, CARD_W, CARD_H)
                card:SetPoint("TOPLEFT", x, y)
                card:SetScript("OnClick", function() ns.SetTheme(th.id) end)
                local name = sk:Text(t.frame, 12, "text")
                name:SetPoint("TOPLEFT", x, y - CARD_H - 8)
                p.cards[th.id] = { card = card, sel = sel, name = name }
            end
            t.y = top - math.ceil(#list / PER_ROW) * ROW_STEP
        end
        Cards(base)

        -- separator, then the festival themes and the option that switches to them by itself
        t.y = t.y - 6
        local sep = sk:Line(t.frame)
        sep:SetPoint("TOPLEFT", 6, t.y)
        sep:SetWidth(PAGE_W - 12)
        t.y = t.y - 12
        Heading(t, L["SEASONAL AND FESTIVE THEMES"])
        Check(t, "autoTheme", L["Change theme with the in-game festivals"],
            L["When a festival from the game calendar is on (Winter Veil, Darkmoon Faire and others), the window wears its theme. Your own choice is kept and comes back when the festival ends. Off by default."],
            function() return ns.db.settings.autoTheme == true end,
            function(v) ns.SetAutoTheme(v) end)
        local status = sk:Text(t.frame, 12, "muted")
        status:SetPoint("TOPLEFT", 6, t.y + 2)
        status:SetWidth(PAGE_W - 12)
        t.y = t.y - 26
        refreshers[#refreshers + 1] = function()
            local st, theme, ev = ns.HolidayStatus()
            if st == "active" then
                status:SetText(string.format(L["Now using the %s theme (%s)."], THEME_NAMES[theme] or theme, tostring(ev or "")))
            elseif st == "none" then
                status:SetText(L["No festival is on today: your chosen theme is used."])
            elseif st == "waiting" then
                status:SetText(L["Waiting for the game calendar..."])
            else
                status:SetText("")
            end
        end
        Cards(season)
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
        t.height = -t.y + 12
    end

    ---------------------------------------------------------------- Accessibility
    do
        local a = NewPage("access")
        Heading(a, L["WINDOW SIZE"])
        local minus = sk:Button(a.frame, 28, 24, "-")
        minus:SetPoint("TOPLEFT", 6, a.y)
        local pct = sk:Text(a.frame, 13, "text")
        pct:SetPoint("LEFT", minus, "RIGHT", 6, 0)
        pct:SetWidth(50)
        pct:SetJustifyH("CENTER")
        local plus = sk:Button(a.frame, 28, 24, "+")
        plus:SetPoint("LEFT", pct, "RIGHT", 6, 0)
        local reset = sk:Button(a.frame, 100, 24, L["Reset"])
        reset:SetPoint("LEFT", plus, "RIGHT", 16, 0)
        local function Step(d) ns.SetWindowScale(ns.GetWindowScale() + d) end
        plus:SetScript("OnClick", function() Step(0.05) end)
        minus:SetScript("OnClick", function() Step(-0.05) end)
        reset:SetScript("OnClick", function() ns.ResetWindow(); p:Refresh() end)
        Tip(plus, L["Window size"], L["Make the window bigger."])
        Tip(minus, L["Window size"], L["Make the window smaller."])
        Tip(reset, L["Reset"], L["Puts the window back in the centre at the normal size."])
        p.controls.scaleUp, p.controls.scaleDown, p.controls.scaleReset = plus, minus, reset
        refreshers[#refreshers + 1] = function()
            pct:SetText(string.format("%d%%", math.floor(ns.GetWindowScale() * 100 + 0.5)))
        end
        a.y = a.y - 34
        Note(a, L["You can also drag the grip in the bottom-right corner of the window."])
        a.y = a.y - 8
        Check(a, "marks", L["Icons next to scores (tick above the starting karma, cross below)"],
            L["Helps tell good and bad scores apart without relying on colour alone."],
            function() return ns.db.settings.marks ~= false end,
            function(v) ns.db.settings.marks = v; if ns.RefreshWindow then ns.RefreshWindow() end end)
        a.height = -a.y + 12
    end

    ---------------------------------------------------------------- Experimental
    do
        local e = NewPage("experimental")
        Note(e, L["These options are experimental: they may change or disappear in a future version."])
        Check(e, "lfg", L["Karma in the Group Finder (experimental)"], L["Shows the karma of group leaders next to each group in the Group Finder."],
            function() return ns.db.settings.lfg ~= false end,
            function(v) ns.db.settings.lfg = v end)
        Check(e, "words", L["Words instead of numbers for karma (experimental)"],
            L["Shows a word (Trusted, Risky, Avoid...) next to the number in tooltips, lists and the karma window. The score itself does not change."],
            function() return ns.db.settings.wordScale == true end,
            function(v) ns.db.settings.wordScale = v; if ns.RefreshWindow then ns.RefreshWindow() end end)
        e.height = -e.y + 12
    end

    ---------------------------------------------------------------- Ignored reviewers
    do
        local ig = NewPage("ignored")
        Note(ig, L["Reviewers you ignore: their reports are hidden and do not count in the scores you see. They are shown by their pseudonym, never by name."])
        local ROWS, top = 12, ig.y - 6
        local rows = {}
        for i = 1, ROWS do
            local r = {}
            r.text = sk:Text(ig.frame, 13)
            r.text:SetPoint("TOPLEFT", 6, top - (i - 1) * 30 - 5)
            r.btn = sk:Button(ig.frame, 150, 24, "")
            r.btn:SetPoint("TOPLEFT", 280, top - (i - 1) * 30)
            r.btn:SetScript("OnClick", function()
                if r.key then ns.UnignoreReviewer(r.key) end
                if ns.RefreshWindow then ns.RefreshWindow() end
                ig.rebuild()
            end)
            rows[i] = r
        end
        ig.empty = sk:Text(ig.frame, 13, "muted")
        ig.empty:SetPoint("TOPLEFT", 6, top - 5)
        ig.empty:SetWidth(PAGE_W - 12)
        ig.empty:SetWordWrap(true)
        ig.more = sk:Text(ig.frame, 12, "muted")
        ig.more:SetPoint("TOPLEFT", 6, top - ROWS * 30 - 4)
        ig.all = sk:Button(ig.frame, 180, 24, "")
        ig.all:SetPoint("TOPLEFT", 6, top - ROWS * 30 - 30)
        ig.all:SetScript("OnClick", function()
            ns.UnignoreAll()
            if ns.RefreshWindow then ns.RefreshWindow() end
            ig.rebuild()
        end)
        ig.height = -top + ROWS * 30 + 70
        ig.rebuild = function()
            local list = ns.IgnoredList and ns.IgnoredList() or {}
            for i = 1, ROWS do
                local r, e = rows[i], list[i]
                if e then
                    r.key = e.key
                    r.text:SetText(e.alias)
                    r.btn:SetText(L["Stop ignoring"])
                    r.text:Show(); r.btn:Show()
                else
                    r.key = nil
                    r.text:Hide(); r.btn:Hide()
                end
            end
            ig.empty:SetText(#list == 0 and L["Nobody is ignored. Use the Ignore button on a report to ignore its reviewer."] or "")
            ig.more:SetText(#list > ROWS and string.format(L["… and %d more"], #list - ROWS) or "")
            ig.all:SetText(L["Stop ignoring all"])
            ig.all:SetShown(#list > 0)
        end
        ig.rebuild()
    end

    ---------------------------------------------------------------- Blacklist
    -- The text written here is only stored on this computer (in the saved variables). One name per line.
    do
        local bl = NewPage("blacklist")
        local function Store()
            ns.db.blacklist = ns.db.blacklist or { text = "" }
            return ns.db.blacklist
        end
        local intro = sk:Text(bl.frame, 13, "text")
        intro:SetPoint("TOPLEFT", 6, bl.y)
        intro:SetWidth(PAGE_W - 12)
        intro:SetWordWrap(true)
        intro:SetJustifyV("TOP")
        intro:SetText(L["You can write here the people you do not want to play with. You will be warned when you are in a group with them or when they are in the Group Finder."])
        -- the last words of the sentence end with a link that opens the page of the links
        local lineY = bl.y - 48
        local before = sk:Text(bl.frame, 13, "text")
        before:SetPoint("TOPLEFT", 6, lineY)
        before:SetText(L["For a list of players known for bad behaviour visit"])
        local link = CreateFrame("Button", nil, bl.frame)
        link:SetHeight(18)
        local linkText = sk:Text(link, 13, "accent")
        linkText:SetPoint("LEFT", 0, 0)
        linkText:SetText(L["Discord"])
        link:SetWidth(math.max(40, (tonumber(linkText:GetStringWidth()) or 50) + 2))
        link:SetPoint("LEFT", before, "RIGHT", 6, 0)
        link:SetScript("OnClick", function() p:ShowCategory("report") end)
        link:SetScript("OnEnter", function(self) linkText:SetText(sk.hex("text") .. L["Discord"] .. "|r") end)
        link:SetScript("OnLeave", function(self) linkText:SetText(L["Discord"]) end)
        Tip(link, L["Discord"], L["Opens the page with the links."])
        bl.link = link
        bl.y = lineY - 30
        local hint = sk:Text(bl.frame, 12, "muted")
        hint:SetPoint("TOPLEFT", 6, bl.y)
        hint:SetWidth(PAGE_W - 12)
        hint:SetWordWrap(true)
        hint:SetText(L["One name per line, as Name Surname. After a hyphen the addon writes the source of the name: you, the player who shared it with you, or Discord Community Server. A listed player is shown as Blacklist instead of the karma, everywhere. The karma and the reports do not change. The list stays on this computer and leaves it only when you offer it. A line that starts with # is a comment."] .. " " .. L["A guild is written between braces, as {Guild Name}: you are warned when one of its members is in your group."])
        -- the height of the text depends on the language: it is measured, with room for six lines when it cannot be
        local hintH = 90
        pcall(function()
            local h = tonumber(hint:GetStringHeight())
            if h and h > 0 then hintH = math.ceil(h) end
        end)
        bl.y = bl.y - hintH - 12
        Check(bl, "blacklistIgnore", L["Also ignore them in the game"],
            L["The listed players are put on the ignore list of the game, and taken off when they leave your list. Only the ones the addon added are taken off. The game has a limited number of places."],
            function() return Store().ignoreOn == true end,
            function(v) Store().ignoreOn = v and true or false; ns.Blacklist.SyncIgnore() end)
        Check(bl, "blacklistReceive", L["Let others offer me their blacklist"],
            L["Another player can offer you his blacklist. A window asks you each time, and nothing is added unless you accept."],
            function() return Store().receive ~= false end,
            function(v) Store().receive = v and true or false end)
        bl.y = bl.y - 6
        local BOX_H = 300
        local top = bl.y
        local box = sk:Panel(bl.frame)
        box:SetPoint("TOPLEFT", 6, top)
        box:SetSize(PAGE_W - 12, BOX_H)
        local sc = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
        sc:SetPoint("TOPLEFT", 8, -8)
        sc:SetPoint("BOTTOMRIGHT", -28, 8)
        local edit = CreateFrame("EditBox", nil, sc)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(PAGE_W - 60)
        edit:SetMaxLetters(600000)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        sc:SetScrollChild(edit)
        bl.edit = edit
        -- a click anywhere in the box (also below the last line, or when it is empty) writes at the end of the text
        local function FocusEnd()
            edit:SetFocus()
            edit:SetCursorPosition(tonumber(edit:GetNumLetters()) or 0)
        end
        box:EnableMouse(true)
        box:SetScript("OnMouseDown", FocusEnd)
        sc:EnableMouse(true)
        sc:SetScript("OnMouseDown", FocusEnd)
        bl.focusEnd = FocusEnd
        p.blacklistFocusEnd = FocusEnd
        -- the cursor stays in view when the text is longer than the box
        edit:SetScript("OnCursorChanged", function(self, x, y, w, h)
            pcall(function()
                local off, view = sc:GetVerticalScroll(), sc:GetHeight()
                y = -y
                if y < off then sc:SetVerticalScroll(y)
                elseif y + h > off + view then sc:SetVerticalScroll(y + h - view) end
            end)
        end)
        local status = sk:Text(bl.frame, 12, "muted")
        status:SetPoint("TOPLEFT", 6, top - BOX_H - 40)
        status:SetWidth(PAGE_W - 12)
        local function Status()
            local line = string.format(L["Saved on this computer: %d names."], ns.Blacklist.CountText(Store().text or ""))
            local date = ns.Blacklist.UpdateDate()
            if date then line = line .. "   " .. string.format(L["Last update: %s"], date) end
            status:SetText(line)
        end
        local function After()
            edit:ClearFocus()
            Status()
            if ns.RefreshWindow then pcall(ns.RefreshWindow) end
            if ns.CheckGroup then ns.CheckGroup() end
            ns.Blacklist.SyncIgnore()
        end
        local save = sk:Button(bl.frame, 140, 24, L["Save"])
        save:SetPoint("TOPLEFT", 6, top - BOX_H - 10)
        local function DoSave()
            local text, changed = ns.Blacklist.Normalize(edit:GetText() or "", Store().text)
            Store().text = text
            edit:SetText(text)
            After()
            ns.Blacklist.ExplainChanged(changed)
        end
        save:SetScript("OnClick", DoSave)
        p.blacklistSave, p.blacklistEdit = DoSave, edit                   -- for the tests
        local clear = sk:Button(bl.frame, 180, 24, L["Empty the list"])
        clear:SetPoint("LEFT", save, "RIGHT", 8, 0)
        local function DoClear()
            Store().text = ""
            edit:SetText("")
            After()
        end
        clear:SetScript("OnClick", DoClear)
        p.blacklistClear = DoClear
        -- offering the list: only when the player presses a button, and the other side has to accept
        local sy = top - BOX_H - 72
        local offerHead = sk:Text(bl.frame, 13, "accent")
        offerHead:SetPoint("TOPLEFT", 6, sy)
        offerHead:SetText(L["Offer your blacklist to"])
        local function OfferButton(label, x, y, w, scope, tip)
            local b = sk:Button(bl.frame, w, 24, label)
            b:SetPoint("TOPLEFT", x, y)
            b:SetScript("OnClick", function() ns.BlacklistShare.OfferTo(scope, bl.offerName and bl.offerName:GetText()) end)
            Tip(b, label, tip)
            return b
        end
        OfferButton(L["Group"], 6, sy - 24, 120, "group", L["Offers your list to the players of your party. Each of them chooses whether to accept."])
        OfferButton(L["Raid"], 134, sy - 24, 120, "raid", L["Offers your list to the players of your raid. Each of them chooses whether to accept."])
        OfferButton(L["Guild"], 262, sy - 24, 120, "guild", L["Offers your list to your guild. Each member chooses whether to accept."])
        bl.offerName = sk:EditBox(bl.frame, 200, 24)
        bl.offerName:SetPoint("TOPLEFT", 6, sy - 56)
        bl.offerName:SetAutoFocus(false)
        bl.offerName:SetMaxLetters(60)
        bl.offerName:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        OfferButton(L["Player"], 214, sy - 56, 120, "player", L["Offers your list to the player whose name you wrote. He chooses whether to accept."])
        bl.height = -top + BOX_H + 190
        ns.Blacklist.onChange = function() if pages.blacklist and p.category == "blacklist" then bl.rebuild() end end
        bl.rebuild = function()
            ns.Blacklist.Count()                     -- joins an old second text, if there is one
            edit:SetText(Store().text or "")
            Status()
        end
    end

    ---------------------------------------------------------------- Links and reports
    do
        local r = NewPage("report")
        local rp = ns.BuildReportPage(r.frame, sk, PAGE_W)
        p.controls.report = p.menu.report
        p.reportPage = rp
        r.height = 760
        r.rebuild = function() rp:Refresh(); r.height = rp.height + 8 end
    end

    ---------------------------------------------------------------- category switching
    function p:ShowCategory(id)
        if not pages[id] then id = "general" end
        p.category = id
        ns.optionsCategory = id                       -- remembered when the window is rebuilt (theme, language)
        for pid, page in pairs(pages) do page.frame:SetShown(pid == id) end
        for _, cat in ipairs(CATEGORIES) do
            local on = (cat.id == id)
            p.menu[cat.id]:SetText((on and (sk.hex("accent") .. "> |r") or "") .. cat.label)
        end
        if pages[id].rebuild then pages[id].rebuild() end        -- the report is made when its page opens
        scroll:SetContentH(pages[id].height or 0)
        scroll:Set(0)
    end

    function p:Refresh()
        for _, fn in ipairs(refreshers) do fn() end
        scroll:Update()
    end
    p:SetScript("OnShow", function() p:ShowCategory(p.category or "general") end)
    p:ShowCategory(ns.optionsCategory or "general")
    return p
end
