-- Karma of Warcraft - karma window (players and guilds)
-- Top: search bar. Left: summary with two karma values (total, and without the
-- reports written by members of the same guild). Right top: report history.
-- Right bottom: new report. The home screen is your own karma.
-- The Options button swaps these panels for the options view (OptionsView.lua).
-- One window is built per theme (see Theme.lua); state lives in `state`.
local _, ns = ...
local L = ns.L

local MAX_ROWS = 8
local ROW_H = 40
local ROW_NOTE_CHARS = 85       -- characters of a note shown in a history row; the whole note is in its tooltip

local windows = {}   -- themeId -> window
local dialog         -- current window
local state = { key = nil, notFound = false, query = nil, options = false, recent = false, quick = false,
                search = false, results = nil }

local function CategoryText(cat)
    return string.format("%s (%+d)", cat.label, cat.weight)
end

-- Grey hint text inside an edit box, hidden while it has text or focus.
local function AttachPlaceholder(sk, edit, text)
    local ph = sk:Text(edit, 12, "muted")
    ph:SetPoint("LEFT", sk.forever and 2 or sk.inputInset, 0)
    ph:SetText(text)
    local function Update()
        if edit:GetText() == "" and not edit:HasFocus() then ph:Show() else ph:Hide() end
    end
    edit:HookScript("OnTextChanged", Update)
    edit:HookScript("OnEditFocusGained", Update)
    edit:HookScript("OnEditFocusLost", Update)
    return Update
end

-- Tooltip on a control. HookScript keeps the themed hover effect and works on the native buttons too.
-- title and body may be functions (evaluated when the tooltip opens, so they follow the language).
local function Tip(widget, title, body)
    widget:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(type(title) == "function" and title() or title)
        local b = type(body) == "function" and body() or body
        if b and b ~= "" then GameTooltip:AddLine(b, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end
ns.Tip = Tip

local TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:14|t"

-- what a category is for, when its name is not enough (read at use time, so a language change is followed)
local CATEGORY_HINTS = {
    mechanics = function()
        return L["For players who ignore or refuse the mechanics or the instructions of the fight on purpose. Not for those who are just not good at it."]
    end,
}

-- what a category means for the score, for its tooltip
local function CategoryTip(cat)
    local tip = string.format(L["Counts as %s karma for one event. Reports of the same kind on the same day are one event seen by several people: each witness adds a quarter, up to twice the weight. Events on different days add up. A report keeps its full weight for 3 months, then loses weight: half after 3 months, a quarter after 6, nothing after a year."],
        ns.FormatNumber(cat.weight, true))
    local hint = CATEGORY_HINTS[cat.id]
    if hint then tip = hint() .. "\n\n" .. tip end
    return tip
end
ns.CategoryTip = CategoryTip

local function CharCount(text)
    return (strlenutf8 or string.len)(text or "")
end

---------------------------------------------------------------- position and size
-- The window can be moved (drag) and scaled (corner grip, options, /karma window). Scaling keeps the layout
-- intact because the whole window grows or shrinks together; only the scale and the position are saved.
local SCALE_MIN, SCALE_MAX = 0.7, 1.4
local BASE_W = 860
ns.WINDOW_SCALE_MIN, ns.WINDOW_SCALE_MAX = SCALE_MIN, SCALE_MAX

local function ClampScale(x)
    if type(x) ~= "number" then return 1 end
    return math.max(SCALE_MIN, math.min(SCALE_MAX, math.floor(x * 100 + 0.5) / 100))
end

function ns.GetWindowScale() return ClampScale(ns.db and ns.db.settings.windowScale) end

function ns.SaveWindowPosition(f)
    local point, _, rel, x, y = f:GetPoint()
    if type(point) == "string" then ns.db.settings.windowPos = { point, rel, x, y } end
end

function ns.ApplyWindowPosition(f)
    local pos = ns.db.settings.windowPos
    f:ClearAllPoints()
    if type(pos) == "table" and type(pos[1]) == "string" then
        f:SetPoint(pos[1], UIParent, type(pos[2]) == "string" and pos[2] or pos[1], tonumber(pos[3]) or 0, tonumber(pos[4]) or 0)
    else
        f:SetPoint("CENTER")
    end
end

-- Change the scale of a window keeping its top-left corner where it is
local function ScaleKeepingCorner(f, new)
    local old = f:GetScale()
    local l, t = f:GetLeft(), f:GetTop()
    f:SetScale(new)
    if type(l) == "number" and type(t) == "number" and type(old) == "number" then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / new, t * old / new)
    end
end

-- Corner grip: dragging it changes the size of the whole window, proportionally
function ns.AddResizeGrip(f)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(self) self.sizing = true end)
    grip:SetScript("OnMouseUp", function(self)
        if self.sizing then self.sizing = false; ns.SetWindowScale(f:GetScale(), true) end
    end)
    grip:SetScript("OnUpdate", function(self)
        if not self.sizing then return end
        local s, left = f:GetScale(), f:GetLeft()
        local cx = GetCursorPosition and GetCursorPosition()
        if type(left) ~= "number" or type(cx) ~= "number" then return end
        local want = ClampScale((cx / UIParent:GetEffectiveScale() - left * s) / BASE_W)
        if math.abs(want - s) >= 0.01 then ScaleKeepingCorner(f, want) end
    end)
    if ns.Tip then
        ns.Tip(grip, L["Window size"], L["Drag to make the window bigger or smaller. Everything scales together. Reset it in the options or with /karma window reset."])
    end
    f.grip = grip
end

---------------------------------------------------------------- build
local function Build(sk, id)
    -- A new name every time: if a frame with the same name is created again (language or theme change), the game may
    -- keep the global pointing to the OLD frame, and then Esc (UISpecialFrames) would close a window that is not shown.
    ns.windowSeq = (ns.windowSeq or 0) + 1
    local f = sk:Window("KarmaOfWarcraftDialog_" .. (id:gsub("%-", "_")) .. "_" .. ns.windowSeq)
    f.sk = sk
    f:SetSize(860, 580)
    f:SetScale(ns.GetWindowScale())
    ns.ApplyWindowPosition(f)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); ns.SaveWindowPosition(self) end)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    ns.AddResizeGrip(f)

    ------------------------------------------------ top: search bar + theme
    local function DoSearch()
        ns.SearchPlayer(f.search:GetText())
        f.search:ClearFocus()
    end

    f.search = sk:EditBox(f, 330, 24)
    f.search:SetPoint("TOPLEFT", sk.forever and 22 or 12, -32)
    f.search:SetMaxLetters(60)
    f.search:SetScript("OnEnterPressed", DoSearch)
    f.search:SetScript("OnEscapePressed", f.search.ClearFocus)
    f.UpdateSearchPlaceholder = AttachPlaceholder(sk, f.search, L["Search player or guild…"])

    local searchBtn = sk:Button(f, 80, 24, L["Search"], { primary = true })
    searchBtn:SetPoint("LEFT", f.search, "RIGHT", 8, 0)
    searchBtn:SetScript("OnClick", DoSearch)

    Tip(f.search, L["Search"], L["Type the name and surname of a character, or a guild name, and press Enter. Search finds the players and guilds that have reports."])
    Tip(searchBtn, L["Search"], L["Look up a player or a guild."])

    f.helpBtn = sk:Button(f, 24, 24, "?")
    f.helpBtn:SetPoint("LEFT", searchBtn, "RIGHT", 6, 0)
    f.helpBtn:SetScript("OnClick", function() ns.ShowWelcome() end)
    Tip(f.helpBtn, L["How it works"], L["Show the welcome guide again."])

    local homeBtn = sk:Button(f, 110, 24, L["My karma"])
    homeBtn:SetPoint("TOPRIGHT", -12, -32)
    homeBtn:SetScript("OnClick", function() ns.OpenHome() end)

    f.optionsBtn = sk:Button(f, 110, 24, L["Options"])
    f.optionsBtn:SetPoint("RIGHT", homeBtn, "LEFT", -8, 0)
    f.optionsBtn:SetScript("OnClick", function() ns.ToggleOptionsView() end)
    Tip(homeBtn, L["My karma"], L["Your own karma and the reports about you."])
    Tip(f.optionsBtn, function() return state.options and L["Back"] or L["Options"] end,
        L["Window theme, language and the features you can turn on or off."])

    f.recentBtn = sk:Button(f, 130, 24, L["Recent players"])
    f.recentBtn:SetPoint("RIGHT", f.optionsBtn, "LEFT", -8, 0)
    f.recentBtn:SetScript("OnClick", function() ns.ToggleRecentView() end)
    Tip(f.recentBtn, function() return (state.recent or state.quick) and L["Back"] or L["Recent players"] end,
        L["The players you were in a group with recently. Click one to rate them."])

    ------------------------------------------------ left: summary
    local left = sk:Panel(f)
    left:SetPoint("TOPLEFT", 12, -66)
    left:SetPoint("BOTTOMLEFT", 12, 12)
    left:SetWidth(200)
    f.left = left

    f.name = sk:Text(left, 20)
    f.name:SetPoint("TOPLEFT", 16, -16)
    f.name:SetWidth(168)
    f.classLine = sk:Text(left, 13)
    f.classLine:SetPoint("TOPLEFT", 16, -46)
    f.classLine:SetWidth(168)
    f.guild = sk:Text(left, 13, "muted")
    f.guild:SetPoint("TOPLEFT", 16, -66)
    f.guild:SetWidth(168)

    -- the guild line of a player is a link to the guild's own page
    f.guildBtn = CreateFrame("Button", nil, left)
    f.guildBtn:SetPoint("TOPLEFT", f.guild, "TOPLEFT", 0, 2)
    f.guildBtn:SetSize(168, 18)
    f.guildBtn:SetScript("OnClick", function()
        if f.guildTarget then ns.OpenGuild(f.guildTarget) end
    end)
    f.guildBtn:SetScript("OnEnter", function(self)
        if f.guildTarget then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["View guild karma"])
            GameTooltip:Show()
        end
    end)
    f.guildBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local div = sk:Line(left)
    div:SetPoint("TOPLEFT", 16, -94)
    div:SetPoint("TOPRIGHT", -16, -94)

    local karmaLabel = sk:Text(left, 11, "muted")
    karmaLabel:SetPoint("TOPLEFT", 16, -108)
    karmaLabel:SetText(L["KARMA"])
    f.score = sk:Text(left, 48, "text", "OUTLINE")
    f.score:SetPoint("TOPLEFT", 16, -124)
    f.scoreNum = sk:Text(left, 16, "muted")                  -- the number under the word (word scale only)
    f.scoreNum:SetPoint("TOPLEFT", 16, -158)
    f.scoreMark = left:CreateTexture(nil, "OVERLAY")
    f.scoreMark:SetSize(34, 34)
    f.scoreMark:SetPoint("TOPLEFT", 14, -132)
    f.scoreMark:Hide()

    f.extLabel = sk:Text(left, 11, "muted")
    f.extLabel:SetPoint("TOPLEFT", 16, -188)
    f.extScore = sk:Text(left, 30, "text", "OUTLINE")
    f.extScore:SetPoint("TOPLEFT", 16, -204)
    f.extMark = left:CreateTexture(nil, "OVERLAY")
    f.extMark:SetSize(22, 22)
    f.extMark:SetPoint("TOPLEFT", 14, -208)
    f.extMark:Hide()

    f.reports = sk:Text(left, 13, "muted")
    f.reports:SetPoint("TOPLEFT", 16, -248)
    f.sameGuild = sk:Text(left, 12, "muted")
    f.sameGuild:SetPoint("TOPLEFT", 16, -268)
    f.confidence = sk:Text(left, 12, "accent")
    f.confidence:SetPoint("TOPLEFT", 16, -290)
    f.confidence:SetWidth(168)
    f.confidence:SetHeight(48)
    f.confidence:SetJustifyV("TOP")
    f.confidence:SetWordWrap(true)

    f.tendency = sk:Text(left, 12, "muted")
    f.tendency:SetPoint("TOPLEFT", 16, -342)
    f.tendency:SetWidth(168)
    f.tendency:SetHeight(34)
    f.tendency:SetJustifyV("TOP")
    f.tendency:SetWordWrap(true)
    f.renamed = sk:Text(left, 12, "accent")
    f.renamed:SetPoint("TOPLEFT", 16, -382)
    f.renamed:SetWidth(168)
    f.renamed:SetHeight(34)
    f.renamed:SetJustifyV("TOP")
    f.renamed:SetWordWrap(true)
    f.renameHit = CreateFrame("Frame", nil, left)
    f.renameHit:SetPoint("TOPLEFT", 12, -380)
    f.renameHit:SetSize(176, 38)
    f.renameHit:EnableMouse(true)
    Tip(f.renameHit, L["Renamed character"], function()
        local other = f.renameOther
        if not other then return nil end
        return string.format(L["The game's own identifier of this character, seen on this computer, is the same as that of %s. The reports of each name stay with that name; this is only a note for you."], ns.ShortName(other))
    end)
    f.blacklistText = sk:Text(left, 12, "red")
    f.blacklistText:SetPoint("TOPLEFT", 16, -424)
    f.blacklistText:SetWidth(168)
    f.blacklistText:SetHeight(34)
    f.blacklistText:SetJustifyV("TOP")
    f.blacklistText:SetWordWrap(true)
    -- add the character, or the guild, to the player's own blacklist (or take it off)
    f.blacklistBtn = sk:Button(left, 168, 24, L["Add to blacklist"])
    f.blacklistBtn:SetPoint("BOTTOMLEFT", 16, 14)
    f.blacklistBtn:SetScript("OnClick", function()
        local key = state.key
        if not key or not ns.Blacklist then return end
        local isGuild = ns.IsGuildKey(key)
        if isGuild then
            local g = ns.GuildName(key)
            if ns.Blacklist.GuildListed(g) then
                if ns.Blacklist.RemoveGuild(g) > 0 then ns.Print(string.format(L["%s was removed from your blacklist."], "<" .. g .. ">")) end
            elseif ns.Blacklist.AddGuild(g) then
                ns.Print(string.format(L["%s was added to your blacklist."], "<" .. g .. ">"))
                if ns.CheckGroup then ns.CheckGroup() end
            end
        elseif ns.Blacklist.Listed(key) then
            if ns.Blacklist.Remove(key) > 0 then ns.Print(string.format(L["%s was removed from your blacklist."], ns.ShortName(key))) end
            ns.Blacklist.SyncIgnore()
        elseif ns.Blacklist.Add(key) then
            ns.Print(string.format(L["%s was added to your blacklist."], ns.ShortName(key)))
            if ns.CheckGroup then ns.CheckGroup() end
            ns.Blacklist.SyncIgnore()
        end
        if ns.RefreshWindow then pcall(ns.RefreshWindow) end
    end)
    Tip(f.blacklistBtn, function() return f.blacklistBtn:GetText() or "" end,
        L["Your own list of the players and guilds you do not want to play with. It stays on your computer; the karma and the reports are not changed."])
    local tendHit = CreateFrame("Frame", nil, left)
    f.tendHit = tendHit
    tendHit:SetPoint("TOPLEFT", 12, -340)
    tendHit:SetSize(176, 38)
    tendHit:EnableMouse(true)
    Tip(tendHit, L["Tends to leave reports"], function()
        return f.tendency:GetText() ~= "" and L["What this player tends to write in the reports they leave about others: how many of those you have received are of that kind, out of all of them. With the same number of each, it counts as positive."] or nil
    end)

    local scoreHit = CreateFrame("Frame", nil, left)
    scoreHit:SetPoint("TOPLEFT", 12, -104)
    scoreHit:SetSize(176, 78)
    scoreHit:EnableMouse(true)
    Tip(scoreHit, L["KARMA"], function()
        return string.format(L["Everyone starts at %d. Good reports add karma, bad ones take it away, and reports lose weight as they age."], ns.BASE_KARMA)
    end)
    local extHit = CreateFrame("Frame", nil, left)
    extHit:SetPoint("TOPLEFT", 12, -184)
    extHit:SetSize(176, 58)
    extHit:EnableMouse(true)
    Tip(extHit, function() return f.extLabel:GetText() or "" end, function()
        return ns.IsGuildKey(state.key or "") and L["The same score without the reports written by members of that guild. Members cannot raise the karma of their own guild: their positive reports are listed but do not count."]
            or L["The same score without the reports written by members of the same guild as the player."]
    end)

    ------------------------------------------------ right top: history
    local history = sk:Panel(f)
    history:SetPoint("TOPLEFT", 224, -66)
    history:SetPoint("BOTTOMRIGHT", -12, 120)
    f.history = history

    local hTitle = sk:Text(history, 11, "muted")
    hTitle:SetPoint("TOPLEFT", 14, -12)
    hTitle:SetText(L["REPORT HISTORY"])

    f.rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, history)
        row:SetHeight(ROW_H)
        row:SetPoint("TOPLEFT", 14, -34 - (i - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", -14, -34 - (i - 1) * ROW_H)
        row.delta = sk:Text(row, 15)
        row.delta:SetPoint("RIGHT", 0, 0)
        row.delta:SetJustifyH("RIGHT")
        row.ignore = sk:Button(row, 70, 20, "")
        row.ignore:SetPoint("RIGHT", row.delta, "LEFT", -10, 0)
        row.ignore:SetScript("OnClick", function(self)
            if not row.reviewer then return end
            if not row.armed then                                  -- the first click asks, the second one does it
                row.armed = true
                self:SetText(L["Sure?"])
                C_Timer.After(5, function() if row.armed then row.armed = false; self:SetText(L["Ignore"]) end end)
                return
            end
            row.armed = false
            ns.IgnoreReviewer(row.reviewer)
            if ns.RefreshWindow then ns.RefreshWindow() end
        end)
        ns.Tip(row.ignore, L["Ignore this reviewer"], L["Hides their reports and leaves them out of the scores you see. Their name is never shown. You can undo it in the options."])
        row.title = sk:Text(row, 14)
        row.title:SetPoint("TOPLEFT", 0, -4)
        row.title:SetPoint("RIGHT", row.ignore, "LEFT", -10, 0)
        row.sub = sk:Text(row, 11, "muted")
        row.sub:SetPoint("TOPLEFT", 0, -22)
        row.sub:SetPoint("RIGHT", row.delta, "LEFT", -10, 0)
        row:EnableMouse(true)             -- a long note is cut in the row and shown whole when the mouse is over it
        row:SetScript("OnEnter", function(self)
            if self.fullNote or self.aliasTip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if self.fullNote then
                    GameTooltip:SetText(L["Note"])
                    GameTooltip:AddLine(self.fullNote, 1, 1, 1, true)
                end
                if self.aliasTip then
                    if self.fullNote then GameTooltip:AddLine(" ") else GameTooltip:SetText(L["Reviewer"]) end
                    GameTooltip:AddLine(self.aliasTip, 0.8, 0.8, 0.8, true)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        local sep = sk:Line(row)
        sep:SetPoint("BOTTOMLEFT", 0, 0)
        sep:SetPoint("BOTTOMRIGHT", 0, 0)
        f.rows[i] = row
    end

    f.empty = sk:Text(history, 13, "muted")
    f.empty:SetPoint("TOPLEFT", 14, -48)
    f.empty:SetWidth(560)
    f.empty:SetJustifyV("TOP")
    f.empty:SetWordWrap(true)
    f.more = sk:Text(history, 11, "muted")
    f.more:SetPoint("BOTTOMLEFT", 14, 10)

    ------------------------------------------------ right bottom: new report
    local footer = sk:Panel(f)
    footer:SetPoint("BOTTOMLEFT", 224, 12)
    footer:SetPoint("BOTTOMRIGHT", -12, 12)
    footer:SetHeight(100)
    f.footer = footer

    local fTitle = sk:Text(footer, 11, "muted")
    fTitle:SetPoint("TOPLEFT", 14, -10)
    fTitle:SetText(L["NEW REPORT"])

    f.remove = sk:Button(footer, 80, 20, L["Remove"])
    f.remove:SetPoint("TOPRIGHT", -10, -6)
    f.remove:SetScript("OnClick", function()
        ns.RemoveVote(state.key)
        ns.Print(string.format(L["Rating for %s removed."], ns.ShortName(state.key)))
        f:Flash(L["Report removed."])
        f:Refresh()
    end)
    Tip(f.remove, L["Remove"], L["Take back your report. Possible during the hour after you wrote it."])

    -- confirmation next to the title of the panel: a tick (a shape, not only a colour) and a short text, for a few seconds
    f.flash = sk:Text(footer, 12, "green")
    f.flash:SetPoint("LEFT", fTitle, "RIGHT", 18, 0)
    f.flash:SetWidth(380)
    local flashId = 0
    function f:Flash(msg)
        flashId = flashId + 1
        local mine = flashId
        self.flashKey = state.key
        self.flash:SetText(TICK .. " " .. msg)
        C_Timer.After(6, function() if flashId == mine then f.flash:SetText("") end end)
    end

    -- category drop-down (own implementation, no template dependency).
    -- It holds the player categories and the guild categories; only the ones
    -- matching what is on screen are shown.
    f.dd = sk:Button(footer, 200, 26, "", { align = "LEFT" })
    f.dd:SetPoint("TOPLEFT", 14, -30)

    local list = sk:Panel(f)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetFrameLevel(f:GetFrameLevel() + 30)
    list:SetSize(200, 100)
    list:SetPoint("BOTTOMLEFT", f.dd, "TOPLEFT", 0, 2)
    list:Hide()
    f.list = list

    f.catButtons = {}
    local function AddCategory(cat)
        local b = CreateFrame("Button", nil, list)
        b:SetHeight(24)
        b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.15)
        b.text = sk:Text(b, 13, cat.weight > 0 and "green" or "red")
        b.text:SetPoint("LEFT", 8, 0)
        b.text:SetText(CategoryText(cat))
        b.cat = cat
        Tip(b, function() return cat.label end, function() return CategoryTip(cat) end)
        b:SetScript("OnClick", function()
            f.selected = cat.id
            f.dd:SetText(CategoryText(cat))
            list:Hide()
        end)
        b:Hide()
        f.catButtons[#f.catButtons + 1] = b
    end
    for _, cat in ipairs(ns.CATEGORIES) do AddCategory(cat) end
    for _, cat in ipairs(ns.GUILD_CATEGORIES) do AddCategory(cat) end

    function f:LayoutCategories(scope)
        local n = 0
        for _, b in ipairs(self.catButtons) do
            if b.cat.scope == scope then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 6, -6 - n * 24)
                b:SetPoint("TOPRIGHT", -6, -6 - n * 24)
                b:Show()
                n = n + 1
            else
                b:Hide()
            end
        end
        self.list:SetSize(200, n * 24 + 12)
    end

    f.dd:SetScript("OnClick", function()
        if list:IsShown() then list:Hide() else list:Show() end
    end)
    Tip(f.dd, L["Category"], L["Choose the category that best describes your experience. Each one has its own weight."])

    -- optional note (shared with other users)
    local edit = sk:EditBox(footer, 230, 26)
    edit:SetPoint("TOPLEFT", f.dd, "TOPRIGHT", 10, 0)
    edit:SetMaxLetters(ns.NOTE_MAX_CHARS)
    edit:SetScript("OnEscapePressed", edit.ClearFocus)
    f.edit = edit
    f.UpdateNotePlaceholder = AttachPlaceholder(sk, edit, L["Note (optional, shared)"])
    Tip(edit, L["Note"], string.format(L["A short note, visible to other users of the addon. At most %d characters."], ns.NOTE_MAX_CHARS))

    -- character counter, e.g. 12/50; it changes colour near the limit
    f.noteCount = sk:Text(footer, 11, "muted")
    f.noteCount:SetPoint("LEFT", edit, "RIGHT", 8, 0)
    f.UpdateNoteCount = function()
        local n = CharCount(edit:GetText())
        f.noteCount:SetText(n .. "/" .. ns.NOTE_MAX_CHARS)
        sk:Paint(f.noteCount, n >= ns.NOTE_MAX_CHARS - 5 and "accent" or "muted")
    end
    edit:HookScript("OnTextChanged", f.UpdateNoteCount)

    f.submit = sk:Button(footer, 80, 26, L["Submit"], { primary = true })
    f.submit:SetPoint("TOPRIGHT", -14, -30)
    f.submit:SetScript("OnClick", function()
        if not f.selected then ns.Print(L["Choose a category first."]); return end
        local result, reason, remaining = ns.SaveVote(state.key, f.selected, f.edit:GetText())
        if result then
            local raw = ns.CleanNote(f.edit:GetText())
            if ns.FilterNote(raw) ~= raw then ns.Print(L["Offensive words in your note will be shown as asterisks."]) end
            local score, count = ns.GetScore(state.key)
            ns.Print(string.format(L["%s: %s saved. Karma %s."],
                ns.ShortName(state.key), ns.CAT_BY_ID[f.selected].label,
                ((ns.Blacklist and (ns.IsGuildKey(state.key) and ns.Blacklist.GuildListed(ns.GuildName(state.key)) or ns.Blacklist.Listed(state.key))) and ns.Blacklist.Word() or (ns.ColorScore(score, nil, count) .. " (" .. ns.Votes(count) .. ")"))))
            f:Flash(string.format(L["Saved: %s"], ns.CAT_BY_ID[f.selected].label))
        elseif reason == "level" then
            ns.Print(string.format(L["Only level %d characters can leave reports."], ns.MinReviewerLevel()))
        elseif reason == "cooldown" then
            ns.Print(string.format(L["You rated %s recently. You can rate them again in %s."],
                ns.ShortName(state.key), ns.FormatDuration(remaining)))
        elseif reason == "noplay" then
            ns.Print(ns.IsGuildKey(state.key)
                and L["You can rate a guild if you are a member, or if you recently played with one of its members."]
                or string.format(L["You can only rate players you spent at least %d seconds with in a group, or traded with, in the last %d days."], ns.MinSharedSecs(), (ns.PlayRules())))
        elseif reason == "alt" then
            ns.Print(string.format(L["Your character %s already reported %s."],
                ns.ShortName(remaining), ns.ShortName(state.key)))
        elseif reason == "self" then
            ns.Print(L["That is one of your characters."])
        end
        f.edit:ClearFocus()
        f:Refresh()
    end)

    Tip(f.submit, L["Submit"], L["Save your report. You can change or remove it during the next hour."])

    f.hint = sk:Text(footer, 11, "muted")
    f.hint:SetPoint("TOPLEFT", 14, -66)
    f.hint:SetWidth(590)
    f.hint:SetWordWrap(true)

    ------------------------------------------------ first start: short guide over the history panel
    local w = sk:Panel(f)
    w:SetPoint("TOPLEFT", history, "TOPLEFT", 0, 0)
    w:SetPoint("BOTTOMRIGHT", history, "BOTTOMRIGHT", 0, 0)
    w:SetFrameLevel(history:GetFrameLevel() + 10)
    w:EnableMouse(true)
    w:Hide()
    f.welcome = w
    local wTitle = sk:Text(w, 16, "heading")
    wTitle:SetPoint("TOPLEFT", 16, -14)
    wTitle:SetText(L["Welcome to Karma of Warcraft"])
    w.lines = {}
    local y = -48
    for i = 1, 5 do
        local t = sk:Text(w, 13, "text")
        t:SetPoint("TOPLEFT", 16, y)
        t:SetWidth(560)
        t:SetJustifyV("TOP")
        t:SetWordWrap(true)
        t:SetHeight(46)
        w.lines[i] = t
        y = y - 54
    end
    w.ok = sk:Button(w, 120, 26, L["Got it"], { primary = true })
    w.ok:SetPoint("BOTTOMLEFT", 16, 14)
    w.ok:SetScript("OnClick", function() ns.db.settings.welcomeSeen = true; f:Refresh() end)
    function w:Fill()
        local lines = {
            string.format(L["Every character starts with %d karma. The reports of other players raise it or lower it."], ns.BASE_KARMA),
            string.format(L["You can rate players you were in a group with in the last %d days. Your character must be level %d."], (ns.PlayRules()), ns.MinReviewerLevel()),
            L["Open this window with the minimap button, or from the portrait menu of a player: Karma of Warcraft."],
            L["Reports of the same event count once, with a bonus for witnesses; events on different days add up. Reports fade with time: they lose weight after 3 months and stop counting after a year. A score built on very few reports is marked as low confidence."],
            L["Your reports, with the short note, are shared with the other users of the addon. You can turn sharing off in the options."],
        }
        for i, line in ipairs(lines) do self.lines[i]:SetText(TICK .. " " .. line) end
    end

    f:SetScript("OnHide", function() list:Hide() end)

    ------------------------------------------------ refresh
    local function SetFooter(self, enabled, hint)
        self.canRate = enabled
        self.dd:SetEnabled(enabled)
        self.submit:SetEnabled(enabled)
        self.edit:EnableMouse(enabled)
        self.edit:SetAlpha(enabled and 1 or 0.5)
        self.hint:SetText(hint or "")
    end

    local function HideRows(self)
        for i = 1, MAX_ROWS do self.rows[i]:Hide() end
        self.more:SetText("")
    end

    function f:Refresh()
        self.list:Hide()
        self.guildTarget = nil

        ---- options / recent players: these views replace the karma panels
        local special = (state.options and self.opts) or (state.quick and self.quickView)
            or (state.recent and self.recentView) or (state.search and self.searchView) or nil
        if self.opts then self.opts:Hide() end
        if self.searchView then self.searchView:Hide() end
        if self.recentView then self.recentView:Hide() end
        if self.quickView then self.quickView:Hide() end
        self.welcome:Hide()
        self.optionsBtn:SetText(state.options and L["Back"] or L["Options"])
        self.recentBtn:SetText((state.recent or state.quick) and L["Back"] or L["Recent players"])
        if special then
            self.left:Hide(); self.history:Hide(); self.footer:Hide()
            self:SetKarmaTitle(state.options and L["Options"] or (state.quick and L["Rate players"]
                or (state.recent and ((self.recentView and self.recentView.tab == "group") and L["My group"] or L["Recent players"])
                or string.format(L["Search: %s"], state.query or ""))))
            special:Show()
            special:Refresh()
            return
        end
        self.left:Show(); self.history:Show(); self.footer:Show()
        if self.flashKey ~= state.key then self.flash:SetText("") end
        if not ns.db.settings.welcomeSeen then self.welcome:Fill(); self.welcome:Show() end

        ---- nothing found by the search
        if state.notFound then
            self:SetKarmaTitle(string.format(L["Karma: %s"], state.query))
            self.name:SetText(state.query)
            self.classLine:SetText("")
            self.guild:SetText("")
            self.score:SetText(sk.hex("muted") .. "-|r")
            self.scoreNum:SetText("")
            self.extLabel:SetText("")
            self.extScore:SetText("")
            self.reports:SetText("")
            self.sameGuild:SetText("")
            self.confidence:SetText("")
            self.blacklistBtn:Hide()
            HideRows(self)
            self.empty:SetText(L["Not found. Search finds the players and guilds that have reports: type the exact name and surname."])
            self.empty:Show()
            self.selected = nil
            self:LayoutCategories("player")
            self.dd:SetText(L["Choose a category…"])
            self.edit:SetText("")
            self.UpdateNotePlaceholder()
            self.UpdateNoteCount()
            self.remove:Hide()
            SetFooter(self, false, "")
            return
        end

        local key = state.key
        local isGuild = ns.IsGuildKey(key)
        local name = ns.ShortName(key)
        local shown = isGuild and ("<" .. name .. ">") or name
        self:SetKarmaTitle(string.format(L["Karma: %s"], shown))
        self.name:SetText(shown)

        ---- identity block
        if isGuild then
            self.classLine:SetText(string.format(L["Guild (%s)"], ns.GuildRuleset(key)))
            sk:Paint(self.classLine, "accent")
            local mine = ns.UnitGuild("player")
            local isMine = mine and mine:lower() == name:lower() and ns.GuildRuleset(key) == ns.Ruleset()
            self.guild:SetText(isMine and L["Your guild"] or "")
            sk:Paint(self.guild, "muted")
        else
            local p = ns.db.profiles[key]
            if p and p.className then
                self.classLine:SetText(p.level and string.format(L["Level %d %s"], p.level, p.className) or p.className)
                local cc = p.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
                if cc then self.classLine:SetTextColor(cc.r, cc.g, cc.b) else sk:Paint(self.classLine, "muted") end
                if p.guild then
                    self.guild:SetText("<" .. p.guild .. ">")
                    sk:Paint(self.guild, "accent")
                    self.guildTarget = p.guild
                else
                    self.guild:SetText(L["No guild"])
                    sk:Paint(self.guild, "muted")
                end
            else
                self.classLine:SetText(L["Unknown class"])
                sk:Paint(self.classLine, "muted")
                self.guild:SetText("")
            end
        end

        ---- the two karma values
        local score, count, _, same, outside = ns.GetScore(key)
        local function Place(text, mark, x, y, value, size)
            local path = ns.ScoreMarkPath(value)
            text:ClearAllPoints()
            if path then
                mark:SetTexture(path)
                mark:SetSize(size, size)
                mark:ClearAllPoints()
                mark:SetPoint("RIGHT", text, "LEFT", -4, 0)      -- centred on the text line, whatever its size
                mark:Show()
                text:SetPoint("TOPLEFT", 16 + size + 4, y)
            else
                mark:Hide()
                text:SetPoint("TOPLEFT", 16, y)
            end
        end
        -- word scale: the word is the big text (shrunk to fit the narrow column), the number goes under it
        local function Big(fs, base, minSize, value, cnt, width)
            local flags = "OUTLINE"
            if ns.WordScaleOn() then
                local path = ns.ScoreMarkPath(value)
                local room = width - (path and (base + 8) or 0)
                local size = math.min(base, 28)
                fs:SetFont(ns.TextFont(), size, flags)
                fs:SetText(ns.ScoreWord(value, cnt))
                while size > minSize and (tonumber(fs:GetStringWidth()) or 0) > room do
                    size = size - 1
                    fs:SetFont(ns.TextFont(), size, flags)
                end
            else
                fs:SetFont(ns.TextFont(), base, flags)
                fs:SetText(ns.ColorScore(value, base, cnt, true))
            end
        end
        local words = ns.WordScaleOn()
        local listed, via = false, nil
        if ns.Blacklist then
            if isGuild then listed = ns.Blacklist.GuildListed(ns.GuildName(key)) == true
            else listed, via = ns.Blacklist.Listed(key) end
        end
        self.blacklistBtn:SetShown(key ~= ns.me)
        self.blacklistBtn:SetText(listed and L["Remove from blacklist"] or L["Add to blacklist"])
        Big(self.score, 48, 14, score, count, 168)
        self.scoreNum:SetText((words and count > 0) and ns.FormatNumber(score) or "")
        Place(self.score, self.scoreMark, 16, -124, score, words and 22 or 34)
        self.extLabel:SetText(isGuild and L["WITHOUT MEMBERS"] or L["WITHOUT SAME GUILD"])
        if words then
            self.extScore:SetFont(ns.TextFont(), 18, "OUTLINE")
            self.extScore:SetText(ns.ColorScore(outside, 18, count, true))
        else
            self.extScore:SetFont(ns.TextFont(), 30, "OUTLINE")
            self.extScore:SetText(ns.ColorScore(outside, 30, count, true))
        end
        Place(self.extScore, self.extMark, 16, -204, outside, words and 18 or 22)
        if listed then                                      -- the player's own blacklist: the word instead of the karma
            self.score:SetFont(ns.TextFont(), 30, "OUTLINE")
            self.score:SetText(ns.Blacklist.Word())
            self.score:ClearAllPoints()
            self.score:SetPoint("TOPLEFT", 16, -136)
            self.extLabel:SetText("")
            self.scoreNum:SetText("")
            self.scoreMark:Hide()
            self.extScore:SetText("")
            self.extMark:Hide()
        end
        self.reports:SetText(ns.Votes(count))
        self.confidence:SetText(ns.LowConfidence(count)
            and string.format(L["Low confidence: only %s so far. Take this score with care."], ns.Votes(count)) or "")
        local tend, tn, tt = nil, 0, 0
        if not isGuild and ns.Tendency then tend, tn, tt = ns.Tendency(key) end
        if tend then
            self.tendency:SetText(string.format(L["Tends to leave reports: %s (%d/%d)"], tend == "positive" and L["Positive"] or L["Negative"], tn, tt))
            sk:Paint(self.tendency, tend == "positive" and "green" or "red")
        else
            self.tendency:SetText("")
        end
        self.tendHit:SetShown(tend ~= nil)
        local rn, rother
        if not isGuild and ns.Guids then rn, rother = ns.Guids.Note(key) end
        self.renameOther = rother
        self.renamed:SetText(rn or "")
        self.renameHit:SetShown(rn ~= nil)
        self.blacklistText:SetText((ns.Blacklist and (isGuild and ns.Blacklist.DescribeGuild(ns.GuildName(key)) or (not isGuild and ns.Blacklist.Describe(key)))) or "")
        self.sameGuild:SetText(same > 0
            and string.format(isGuild and L["%d from members"] or L["%d from same guild"], same) or "")

        ---- history
        local entries = ns.GetVotes(key)
        for i = 1, MAX_ROWS do
            local row, e = self.rows[i], entries[i]
            if e then
                local title = e.cat.label
                if e.mine then
                    title = title .. "  " .. sk.hex("accent") .. "[" .. L["You"] .. "]|r"
                elseif e.reviewer and ns.ReviewerLabel then
                    title = title .. "  " .. sk.hex("muted") .. ns.ReviewerLabel(e.reviewer) .. "|r"
                end
                row.reviewer, row.armed = (not e.mine) and e.reviewer or nil, false
                row.aliasTip = row.reviewer and L["The pseudonym exists only on this computer. The number after ~ is the reviewer's karma, rounded to the nearest hundred."] or nil
                row.ignore:SetShown(row.reviewer ~= nil)
                row.ignore:SetText(L["Ignore"])
                if e.same then
                    title = title .. "  " .. sk.hex("muted") .. "[" .. (e.skip and L["Member, not counted"] or isGuild and L["Member"] or L["Same guild"]) .. "]|r"
                end
                if e.weight == 0 then
                    title = title .. "  " .. sk.hex("muted") .. "[" .. L["Expired"] .. "]|r"
                end
                row.title:SetText(title)
                local sub = ns.TimeAgo(e.t)
                row.fullNote = nil
                if e.note and e.note ~= "" and (e.mine or ns.db.settings.showNotes ~= false) then
                    local note = ns.FilterNote(e.note)
                    local shown, count = {}, 0
                    for ch in note:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                        count = count + 1
                        if count <= ROW_NOTE_CHARS then shown[#shown + 1] = ch end
                    end
                    if count > ROW_NOTE_CHARS then
                        note = table.concat(shown) .. "..."
                        row.fullNote = ns.FilterNote(e.note)
                    end
                    sub = sub .. " - " .. note
                end
                row.sub:SetText(sub)
                row.delta:SetText((e.weight == 0 or e.skip) and "0" or ns.FormatNumber(e.share, true))   -- its part of the episode: the rows add up to the score
                sk:Paint(row.delta, (e.weight == 0 or e.skip) and "muted" or (e.cat.weight > 0 and "green" or "red"))
                row:Show()
            else
                row:Hide()
            end
        end
        local moreText = #entries > MAX_ROWS and string.format(L["… and %d more"], #entries - MAX_ROWS) or ""
        local hiddenN = ns.IgnoredCount and ns.IgnoredCount(key) or 0
        if hiddenN > 0 then
            moreText = moreText .. ((moreText ~= "") and "   " or "") .. string.format(L["%d hidden (ignored reviewers)"], hiddenN)
        end
        self.more:SetText(moreText)
        if #entries == 0 then self.empty:Show() else self.empty:Hide() end

        ---- new report / edit
        local store = ns.Store(key)
        local mine = store[key] and store[key][ns.me]
        local remaining = ns.CooldownRemaining(key)

        self:LayoutCategories(isGuild and "guild" or "player")
        self.selected = mine and mine.cat or nil
        local cat = self.selected and ns.CAT_BY_ID[self.selected]
        self.dd:SetText(cat and CategoryText(cat) or L["Choose a category…"])
        self.edit:SetText(mine and mine.note or "")
        self.UpdateNotePlaceholder()
        self.UpdateNoteCount()
        if mine and key ~= ns.me then self.remove:Show() else self.remove:Hide() end

        local alt = (not mine) and ns.AltReporter(key) or nil
        if key == ns.me then
            SetFooter(self, false, L["You can't rate yourself."])
        elseif ns.db.myChars[key] then
            SetFooter(self, false, L["That is one of your characters."])
        elseif not ns.CanReview() then
            SetFooter(self, false, string.format(L["Only level %d characters can leave reports."], ns.MinReviewerLevel()))
        elseif alt and ns.IsMyName(alt) then
            SetFooter(self, false, string.format(L["You already reported %s with your previous name %s."], name, ns.ShortName(alt)))
        elseif alt then
            SetFooter(self, false, string.format(L["Your character %s already reported %s."], ns.ShortName(alt), name))
        elseif remaining == 0 and not ns.HavePlayedWith(key) then
            SetFooter(self, false, isGuild
                and L["You can rate a guild if you are a member, or if you recently played with one of its members."]
                or string.format(L["You can only rate players you spent at least %d seconds with in a group, or traded with, in the last %d days."], ns.MinSharedSecs(), (ns.PlayRules())))
        elseif remaining == 0 and not isGuild and not ns.LevelInRange(key) then
            SetFooter(self, false, select(2, ns.LevelInRange(key)) == "unknown"
                and L["Their level is not known, so they can't be rated."]
                or string.format(L["You can only rate players within %d levels of your own."], ns.LevelRange()))
        elseif remaining > 0 and not mine then
            SetFooter(self, false, string.format(L["You rated %s recently. You can rate them again in %s."],
                name, ns.FormatDuration(remaining)))
        elseif remaining > 0 then
            SetFooter(self, true, string.format(L["You can edit or remove this rating for the next %s."],
                ns.FormatDuration(remaining)))
        else
            SetFooter(self, true, "")
        end

        ---- what to say when there is nothing in the history yet
        if #entries == 0 then
            local text
            if key == ns.me then
                text = string.format(L["No reports about you yet. You start at %d karma; it changes as other players rate you."], ns.BASE_KARMA)
            elseif self.canRate then
                text = L["No reports yet. Be the first: choose a category below and press Submit."]
            elseif isGuild then
                text = L["No reports yet. You can rate a guild if you are a member, or after playing with one of its members."]
            else
                text = L["No reports yet. You can rate this player after you have been in a group or traded together."]
            end
            self.empty:SetText(text)
        end
    end

    f.opts = ns.BuildOptionsView and ns.BuildOptionsView(f, sk) or nil
    f.recentView = ns.BuildRecentView and ns.BuildRecentView(f, sk) or nil
    f.quickView = ns.BuildQuickView and ns.BuildQuickView(f, sk) or nil
    f.searchView = ns.BuildSearchView and ns.BuildSearchView(f, sk) or nil
    return f
end

local function GetWindow()
    local id = ns.ActiveTheme()
    if not windows[id] then windows[id] = Build(ns.NewSkin(id), id) end
    return windows[id]
end

-- save = true: remember it (the grip calls this when released)
function ns.SetWindowScale(scale, save)
    scale = ClampScale(scale)
    ns.db.settings.windowScale = scale
    for _, w in pairs(windows) do
        if w:GetScale() ~= scale then ScaleKeepingCorner(w, scale) end
    end
    if dialog then ns.SaveWindowPosition(dialog) end
    if ns.RefreshWindow then ns.RefreshWindow() end
    return scale
end

function ns.ResetWindow()
    ns.db.settings.windowScale, ns.db.settings.windowPos = nil, nil
    for _, w in pairs(windows) do
        w:SetScale(1)
        w:ClearAllPoints()
        w:SetPoint("CENTER")
    end
end

---------------------------------------------------------------- public API
-- Show a player or a guild (key = "Name-Surname" or "Guild Name#ruleset"). Works even
-- with no data yet: the first report creates the record. unit: optional unit token.
function ns.OpenDialog(key, unit)
    if not key then
        ns.Print(L["No player specified (select a target or type a name)."])
        return
    end
    if not ns.IsGuildKey(key) then
        if key == ns.me then unit = "player" end
        ns.CacheProfile(key, unit)
    end
    if ns.Sync then ns.Sync.Query(key) end
    state.key, state.notFound, state.query = key, false, nil
    state.options, state.recent, state.quick, state.search = false, false, false, false
    dialog = GetWindow()
    dialog.search:SetText("")
    dialog.search:ClearFocus()
    dialog.UpdateSearchPlaceholder()
    dialog:Refresh()
    dialog:Show()
end

function ns.DialogFrame() return dialog end                     -- (the tests use it)

-- A guild of your own ruleset, by name.
function ns.OpenGuild(name)
    local gk = ns.GuildKey(name)
    if gk then
        ns.OpenDialog(gk)
    else
        ns.Print(L["No guild specified."])
    end
end

-- Home screen: your own karma.
function ns.OpenHome()
    ns.OpenDialog(ns.me)
end

function ns.ToggleHome()
    if dialog and dialog:IsShown() then dialog:Hide() else ns.OpenHome() end
end

-- The list of the last search (read by SearchView.lua)
function ns.SearchResults() return state.results or {} end

-- Search among players and guilds that have data. "Not found" if nobody ever reported them.
function ns.SearchPlayer(text)
    text = text and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if text == "" then return end
    local matches, hasSurname = ns.SearchPlayers(text)
    local guildKey = ns.FindGuild(text)
    local total = #matches + (guildKey and 1 or 0)
    state.search, state.results = false, nil
    -- one exact answer (a full "Name Surname", or a guild) opens the page; anything else is a list to choose from,
    -- because several characters can share a name
    local direct = (total == 1 and ((#matches == 1 and hasSurname and matches[1].exact) or (guildKey and #matches == 0)))
    if direct then
        local key = guildKey or matches[1].key
        if key == ns.me then ns.CacheProfile(key, "player") end
        state.key, state.notFound, state.query = key, false, nil
    elseif total > 0 then
        local list = {}
        for _, m in ipairs(matches) do list[#list + 1] = m end
        if guildKey then
            local score, count = ns.GetScore(guildKey)
            table.insert(list, { key = guildKey, count = count, score = score, guild = true })
        end
        state.search, state.results, state.query = true, list, text
        state.key = state.key or ns.me
    else
        state.key, state.notFound, state.query = nil, true, text
    end
    state.options, state.recent, state.quick = false, false, false
    dialog = GetWindow()
    dialog:Refresh()
    dialog:Show()
end

-- Options view (inside the window). OpenOptions always shows it; ToggleOptionsView is the
-- window button (Options <-> Back); ToggleOptions is the minimap right-click.
local function EnsureTarget()
    -- coming straight to the options (minimap right-click): "Back" shows your own karma
    if not state.key and not state.notFound then
        state.key = ns.me
        if ns.me then ns.CacheProfile(ns.me, "player") end
    end
end

function ns.OpenOptions(category)
    EnsureTarget()
    state.options, state.recent, state.quick = true, false, false
    dialog = GetWindow()
    dialog:Refresh()
    dialog:Show()
    if category and dialog.opts and dialog.opts.ShowCategory then dialog.opts:ShowCategory(category) end
end

function ns.ToggleOptionsView()
    EnsureTarget()
    state.options = not state.options
    if state.options then state.recent, state.quick = false, false end
    dialog = GetWindow()
    dialog:Refresh()
end

function ns.OpenRecent()
    EnsureTarget()
    state.options, state.recent, state.quick = false, true, false
    dialog = GetWindow()
    if dialog.recentView then dialog.recentView.tab = "recent"; dialog.recentView.toTop = true end
    dialog:Refresh()
    dialog:Show()
end

function ns.OpenGroup()
    EnsureTarget()
    state.options, state.recent, state.quick = false, true, false
    dialog = GetWindow()
    if dialog.recentView then dialog.recentView.tab = "group"; dialog.recentView.toTop = true end
    dialog:Refresh()
    dialog:Show()
end

function ns.ToggleRecentView()
    EnsureTarget()
    if state.quick then
        state.quick, state.recent = false, false             -- "Back" from the quick rating
    else
        state.recent = not state.recent
        if state.recent then state.options = false end
    end
    dialog = GetWindow()
    if state.recent and dialog.recentView then dialog.recentView.tab = "recent"; dialog.recentView.toTop = true end
    dialog:Refresh()
end

-- Rate the players you played with, one after the other.
-- only: optional set { [key] = true }, to rate just these people (the ones of a reminder)
function ns.OpenQuick(only)
    EnsureTarget()
    state.options, state.recent, state.quick = false, false, true
    dialog = GetWindow()
    if dialog.quickView then dialog.quickView:Reset(type(only) == "table" and only or nil) end
    dialog:Refresh()
    dialog:Show()
end

-- The welcome guide is shown again (the "?" button).
function ns.ShowWelcome()
    ns.db.settings.welcomeSeen = nil
    state.options, state.recent, state.quick = false, false, false
    EnsureTarget()
    dialog = GetWindow()
    dialog:Refresh()
    dialog:Show()
end

-- Back to the karma view after the quick rating is finished.
function ns.CloseQuick()
    state.quick = false
    dialog = GetWindow()
    dialog:Refresh()
end

function ns.ToggleOptions()
    if dialog and dialog:IsShown() and state.options then dialog:Hide() else ns.OpenOptions() end
end

-- Called when reports about `target` arrive from other users.
function ns.NotifyDataChanged(target)
    if dialog and dialog:IsShown() and not state.notFound and state.key == target then
        dialog:Refresh()
    end
end

function ns.RefreshWindow()
    if dialog and dialog:IsShown() then dialog:Refresh() end
end

-- Show the window of the active theme (the chosen one, or a festival's); keeps position, content and visibility.
function ns.ApplyTheme()
    local old = dialog
    if not old then return end                            -- no window yet: it is built in the right theme when needed
    local new = GetWindow()
    if old ~= new then
        local point, _, relPoint, x, y = old:GetPoint()
        new:ClearAllPoints()
        new:SetPoint(point or "CENTER", UIParent, relPoint or "CENTER", x or 0, y or 0)
        new.search:SetText(old.search:GetText())
        new.UpdateSearchPlaceholder()
        local shown = old:IsShown()
        old:Hide()
        dialog = new
        if shown then new:Refresh(); new:Show() end
    else
        old:Refresh()
    end
end

-- Choose the window theme (the player's own choice).
function ns.SetTheme(id)
    if not ns.THEME_BY_ID[id] then return false end
    ns.db.settings.theme = id
    if not dialog then GetWindow() end                    -- keeps the old behaviour: the window exists after a choice
    ns.ApplyTheme()
    return true
end

-- Redraw the windows after a language change (texts are set when a window is built).
function ns.RebuildWindows()
    local old = dialog
    local shown, point, relPoint, x, y, search
    if old then
        point, _, relPoint, x, y = old:GetPoint()
        shown, search = old:IsShown(), old.search:GetText()
    end
    for _, w in pairs(windows) do
        w:Hide()
        for i = #UISpecialFrames, 1, -1 do
            if UISpecialFrames[i] == w:GetName() then table.remove(UISpecialFrames, i) end
        end
    end
    for id in pairs(windows) do windows[id] = nil end
    if old then
        dialog = GetWindow()
        dialog:ClearAllPoints()
        dialog:SetPoint(point or "CENTER", UIParent, relPoint or "CENTER", x or 0, y or 0)
        dialog.search:SetText(search or "")
        dialog.UpdateSearchPlaceholder()
        if shown then dialog:Refresh(); dialog:Show() end
    end
end

function ns.SetLanguage(choice)
    ns.db.settings.language = choice
    ns.ApplyLanguage(choice)
    ns.RebuildWindows()
    if ns.RelabelOptionsPage then ns.RelabelOptionsPage() end
end

function ns.CycleTheme()
    local current = ns.db.settings.theme
    for i, t in ipairs(ns.THEMES) do
        if t.id == current then
            ns.SetTheme(ns.THEMES[i % #ns.THEMES + 1].id)
            return
        end
    end
    ns.SetTheme(ns.THEMES[1].id)
end
