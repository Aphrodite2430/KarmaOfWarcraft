-- Karma of Warcraft - /karma report
-- A text report for bug reports: versions, settings, sync status, data counters and the last errors.
-- It contains NO character names, notes or account secrets: only numbers and states.
local _, ns = ...
local L = ns.L

local function YesNo(v) return v and "yes" or "no" end
local function OnOff(v) return v and "on" or "off" end

local function Ago(t)
    if not t then return "never" end
    local d = math.max(0, time() - t)
    if d < 60 then return d .. "s ago" end
    if d < 3600 then return math.floor(d / 60) .. "m ago" end
    return math.floor(d / 3600) .. "h ago"
end

local function CountStore(store)
    local targets, reports, remote = 0, 0, 0
    for _, byReviewer in pairs(store) do
        targets = targets + 1
        for reviewer, v in pairs(byReviewer) do
            reports = reports + 1
            if reviewer ~= ns.me then remote = remote + 1 end
        end
    end
    return targets, reports, remote
end

function ns.DebugReport()
    local out = {}
    local function Add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt end
    local s = ns.db.settings

    local gameVersion, build, _, interface = "?", "?", nil, "?"
    if GetBuildInfo then gameVersion, build, _, interface = GetBuildInfo() end

    Add("Karma of Warcraft %s - debug report", tostring(ns.version))
    Add("Game %s (build %s, interface %s), client locale %s", tostring(gameVersion), tostring(build),
        tostring(interface), GetLocale and GetLocale() or "?")
    -- how the game names characters: only the SHAPE of the names (length, space, hyphen, capital), never the names
    do
        local function Shape(v)
            if v == nil then return "nil" elseif ns.issecret(v) then return "secret" end
            v = tostring(v)
            local t = { string.format("%d chars", #v) }
            if v:find("%s") then t[#t + 1] = "space" end
            if v:find("-", 1, true) then t[#t + 1] = "hyphen" end
            if v:find("^%u") then t[#t + 1] = "capital" end
            return table.concat(t, ", ")
        end
        local n, r = UnitFullName("player")
        Add("Identity (shapes only): UnitName %s | UnitFullName %s, %s | GetUnitName(true) %s | GetNormalizedRealmName %s | my key %s",
            Shape(UnitName("player")), Shape(n), Shape(r), Shape(GetUnitName and GetUnitName("player", true)), Shape(GetNormalizedRealmName()), Shape(ns.me))
        if UnitExists("target") and UnitIsPlayer("target") then
            local tn, tr = UnitFullName("target")
            Add("  target: UnitName %s | UnitFullName %s, %s | GetUnitName(true) %s | key built: %s", Shape(UnitName("target")), Shape(tn), Shape(tr),
                Shape(GetUnitName and GetUnitName("target", true)), ns.UnitKey("target") and "yes" or "no")
        end
    end
    Add("Ruleset: %s | Level: %s (can review: %s)", ns.Ruleset(), tostring(UnitLevel("player")), YesNo(ns.CanReview()))
    Add("Language: setting=%s, active=%s | Theme: %s", tostring(s.language), tostring(ns.activeLanguage), tostring(s.theme))
    if ns.HolidayStatus then
        local st, theme, ev = ns.HolidayStatus()
        Add("Festival theme: auto %s | state %s | festival %s (%s) | chosen theme %s | in use %s | remembered periods %d",
            s.autoTheme and "on" or "off", tostring(st), tostring(theme), tostring(ev), tostring(s.theme),
            tostring(ns.ActiveTheme and ns.ActiveTheme() or "?"), ns.HolidayCacheCount and ns.HolidayCacheCount() or 0)
    end
    Add("Window: scale=%s pos=%s", tostring(s.windowScale or 1), s.windowPos and table.concat({ tostring(s.windowPos[1]), tostring(s.windowPos[3]), tostring(s.windowPos[4]) }, ",") or "default")
    Add("Settings: consent=%s sync=%s warn=%s (threshold %s) notes=%s lfg=%s remind=%s",
        (s.consent == nil and "not asked" or tostring(s.consent)) .. " (text v" .. tostring(s.consentVersion or 1) .. "/" .. tostring(ns.CONSENT_VERSION) .. ")", OnOff(s.sync ~= false), OnOff(s.warn ~= false), tostring(s.threshold), OnOff(s.showNotes ~= false),
        OnOff(s.lfg ~= false), OnOff(s.remind ~= false))

    local libStub = _G.LibStub
    Add("Minimap: %s | LibStub: %s | LibDBIcon: %s", ns.MinimapMode and tostring(ns.MinimapMode()) or "?",
        YesNo(libStub ~= nil), YesNo(libStub and libStub("LibDBIcon-1.0", true) ~= nil))
    Add("SHA-256 (account token): %s", YesNo(ns.hashSelfTest))

    if ns.Sync and ns.Sync.Stats then
        local st = ns.Sync.Stats()
        Add("Sync: %s, channel %s%s, queued %d", OnOff(st.enabled), st.connected and "connected" or "NOT connected",
            st.channelId and (" (#" .. st.channelId .. ")") or "", st.queued)
        Add("  sent %d, received %d, accepted %d, rate-limited %d, queries in/out %d/%d, errors %d",
            st.sent, st.received, st.accepted, st.dropped, st.queriesIn, st.queriesOut, st.errors)
        if (st.evicted or 0) > 0 then Add("  reports replaced because a sender reached the limit: %d", st.evicted) end
        Add("  own messages echoed back and ignored: %d | sender name shape seen: %s", st.selfEcho or 0, st.senderShape or "none")
        if st.joinFailed then Add("  PROBLEM: could not join the channel after several tries") end
        if st.locked then Add("  addon messages locked by the game (e.g. in an instance), kept and retried: %d times", st.locked) end
        if st.lastProblem then Add("  last problem: %s (%s) | warnings: %s", st.lastProblem, Ago(st.lastProblemAt), (function()
            local t = {}
            for k, v in pairs(st.problems or {}) do t[#t + 1] = k .. "=" .. v end
            table.sort(t); return table.concat(t, ", ")
        end)()) end
        do
            local t = {}
            for k, v in pairs(st.notices or {}) do t[#t + 1] = k .. "=" .. v end
            table.sort(t)
            Add("  channel notices: %s | sends refused: %d (last result %s) | incoming peak per minute: %d",
                #t > 0 and table.concat(t, ", ") or "none", st.sendRefused or 0, tostring(st.lastSendResult or "-"), st.peakPerMinute or 0)
        end
        if st.trace and #st.trace > 0 then
            Add("  sync timeline (oldest first, %d entries):", #st.trace)
            for _, l in ipairs(st.trace) do Add("    %s", l) end
        end
        if st.moveUnavailable then Add("  channel order: the client cannot swap channels, so ours stays where the server puts it") end
        if st.moved or st.moveFailed then Add("  channel order: moved %d step(s), %d failed | channel number now %s", st.moved or 0, st.moveFailed or 0, tostring(st.channelId)) end
        if st.migrated then Add("  old permanent channel membership left and joined again as a temporary one") end
        Add("  my key has a surname: %s%s", tostring(ns.me and ns.me:find("-", 1, true) ~= nil), st.meWithoutSurname and " (echo matched by first name only)" or "")
        Add("  connected %s | login sync %s (%d queries)", Ago(st.connectedAt), Ago(st.loginSyncAt), st.loginQueries)
    end

    local pt, pr, prr = CountStore(ns.db.votes)
    local gt, gr, grr = CountStore(ns.db.gvotes)
    local played, myChars, profiles = 0, 0, 0
    for _ in pairs(ns.db.played) do played = played + 1 end
    for _ in pairs(ns.db.myChars) do myChars = myChars + 1 end
    for _ in pairs(ns.db.profiles) do profiles = profiles + 1 end
    Add("Newer version seen: %s | saved: %s", tostring(ns.newerVersion), tostring(ns.db.newerSeen))
    Add("Data format: %d (this addon %d)%s%s", tonumber(ns.db.dataVersion) or 0, ns.DATA_VERSION or 0,
        ns.dataFromNewer and " | FROM A NEWER VERSION" or "", ns.dataError and (" | MIGRATION ERROR step " .. ns.dataError.step) or "")
    do
        local na, ni = 0, 0
        for _ in pairs(ns.db.aliases or {}) do na = na + 1 end
        for _ in pairs(ns.db.ignored or {}) do ni = ni + 1 end
        Add("Reviewers: pseudonyms %d, ignored %d", na, ni)
    end
    if ns.Blacklist then
        Add("Blacklist (written by the player, local only): %d names | game ignore: %s, added by the addon %d", ns.Blacklist.Count(), ns.Blacklist.IgnoreEnabled() and "on" or "off", ns.Blacklist.IgnoredByUs())
        if ns.BlacklistShare then
            local st, waiting, receiving = ns.BlacklistShare.Status()
            Add("  blacklist sharing: receiving %s | messages sent %d | offers received %d, accepted %d, declined %d, dropped %d | waiting %d, being received %d | last send result %s",
                ns.BlacklistShare.ReceiveEnabled() and "on" or "off", st.sent, st.offersIn, st.accepted, st.declined, st.dropped, waiting, receiving, tostring(st.lastResult))
        end
        local r = ns.Blacklist.lastRun
        if r then Add("  last ignore run: added %d, removed %d, list full %d, skipped %d", r.added, r.removed, r.full, r.skipped) end
    end
    do
        local G = ns.Guids
        if G then
            local ids, renames = G.Counts()
            local parts = {}
            for _, src in ipairs({ "self", "group", "trade", "look" }) do
                local s = G.stats[src]
                parts[#parts + 1] = s and string.format("%s %d ok/%d secret/%d none/%d other", src, s.read, s.secret, s.none, s.other) or (src .. " -")
            end
            Add("Character ids (local only): stored %d | renames noted %d | this session: %s", ids, renames, table.concat(parts, " | "))
            for _, src in ipairs({ "self", "group", "trade", "look" }) do
                if G.shapes[src] then Add("  id shape from %s: %s", src, G.shapes[src]) end
            end
            local former, names = 0, 0
            local myId = ns.me and ns.db.guidKeys and ns.db.guidKeys[ns.me]
            local myE = myId and ns.db.guids[myId]
            if myE then names = #(myE.names or {}) end
            for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
                for _, byR in pairs(store) do
                    for reviewer in pairs(byR) do if reviewer ~= ns.me and ns.IsMyName(reviewer) then former = former + 1 end end
                end
            end
            Add("  this character: identifier %s, %d name(s) known | reports of mine under a former name: %d", myE and "known" or "NOT KNOWN", names, former)
            for _, ev in ipairs(ns.db.guidLog or {}) do
                Add("  event %s: %s%s via %s (id ends ...%s)", date("%Y-%m-%d %H:%M", ev.t or 0), tostring(ev.kind), ev.mine and " (my character)" or "", tostring(ev.source), tostring(ev.tail))
            end
        end
        local A = ns.DebugAsk
        if A then
            local on, n, at = A.Status()
            Add("Debug request window: %s | shown %d times | last %s | every %d days", on and "on" or "off", n or 0,
                at and date("%Y-%m-%d %H:%M", at) or "never", A.EVERY / 86400)
        end
    end
    Add("Data: players %d (reports %d, from others %d) | guilds %d (reports %d, from others %d)", pt, pr, prr, gt, gr, grr)
    Add("  played-with %d | profiles %d | own characters %d", played, profiles, myChars)

    Add("Group: in group %s, raid %s | instance %s", YesNo(IsInGroup()), YesNo(IsInRaid and IsInRaid()),
        YesNo(IsInInstance and IsInInstance()))

    if ns.Trade then
        local ok, bad, lines, complete, cancelled, count, last = ns.Trade.Status()
        Add("Trade probe: events %s%s", #ok > 0 and table.concat(ok, ", ") or "none", #bad > 0 and (" | NOT registered: " .. table.concat(bad, ", ")) or "")
        Add("  ERR_TRADE_COMPLETE=%s | ERR_TRADE_CANCELLED=%s | trades counted this session: %d (last: %s)", complete, cancelled, count or 0, tostring(last))
        if #lines == 0 then Add("  no trade seen yet (trade with someone, then run /karma report again)") end
        for _, l in ipairs(lines) do Add("  %s", l) end
    end

    if ns.Runs then
        for _, l in ipairs(ns.Runs.Status()) do Add("%s", l) end
    end

    if ns.Place then
        local now, key, log = ns.Place.Status()
        Add("Place probe (for dividing the recent players by activity): now %s", now)
        Add("  key now: %s | changes seen this session: %d", key, #log)
        for _, l in ipairs(log) do Add("  %s", l) end
        for _, l in ipairs(ns.Place.LockInfo()) do Add("  %s", l) end
    end

    if ns.Lfg then
        local st, missing, found, sample = ns.Lfg.Status()
        Add("Group Finder: applicants %d, groups %d, hidden names %d, no name %d, errors %d", st.applicants, st.results,
            st.secret, st.noname, st.errors)
        Add("  hooked: %s", #found > 0 and table.concat(found, ", ") or "nothing")
        Add("  not found: %s", #missing > 0 and table.concat(missing, ", ") or "nothing")
        if sample.entry then
            Add("  row fields: %s", table.concat(sample.entry, ", "):sub(1, 700))
            Add("  result info: %s | leader name type: %s", table.concat(sample.info or {}, ", "):sub(1, 700), tostring(sample.leaderType))
        end
        if sample.memberApi then Add("  member info (first group, member 1): %s", sample.memberApi) end
        if sample.nSolo then Add("  rows seen: %d single players, %d groups (single = 1 member)", sample.nSolo, sample.nGroup) end
        if sample.tip then Add("  member list: %s", sample.tip) end
        if sample.tipError then Add("  member list error: %s", sample.tipError) end
        if sample.draw then Add("  first drawn row: %s", sample.draw) end
        if sample.noResultID then Add("  rows without a result id seen") end
        if sample.error then Add("  last row error: %s", sample.error) end
        local funcs, mixins, frames = ns.Lfg.Scan()
        local function List(list, max)
            local part = {}
            for i = 1, math.min(#list, max) do part[i] = list[i] end
            return table.concat(part, ", ") .. (#list > max and (", ... (" .. #list .. " total)") or "")
        end
        Add("  frames: %s", #frames > 0 and table.concat(frames, ", ") or "none")
        Add("  mixins: %s", #mixins > 0 and List(mixins, 12) or "none")
        Add("  functions: %s", #funcs > 0 and List(funcs, 120) or "none")
    end

    if #ns.errors == 0 then
        Add("Errors: none")
    else
        Add("Errors (last %d):", #ns.errors)
        for _, e in ipairs(ns.errors) do Add("  %s [%s] %s", Ago(e.t), e.where, e.err) end
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------- window
local window

local function Build()
    local sk = ns.NewSkin(ns.ActiveTheme())
    local f = sk:Window("KarmaOfWarcraftDebug")
    f:SetSize(680, 440)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    f:SetKarmaTitle("Karma of Warcraft - Debug")

    local hint = sk:Text(f, 12, "muted")
    hint:SetPoint("TOPLEFT", 16, -42)
    hint:SetWidth(648)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Press Ctrl+C to copy this report and paste it in your message. The window closes after copying. It contains no names of other players, no notes and no secrets."])

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -78)
    scroll:SetPoint("BOTTOMRIGHT", -36, 52)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(620)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    -- Ctrl+C (Cmd+C on Mac): the text is copied by the game, then the window closes by itself
    edit:SetScript("OnKeyDown", function(_, key)
        if key == "C" and ((IsControlKeyDown and IsControlKeyDown()) or (IsMetaKeyDown and IsMetaKeyDown())) then
            C_Timer.After(0.2, function() f:Hide() end)
        end
    end)
    edit:SetScript("OnTextChanged", function(self, user)
        if user and f.text then self:SetText(f.text); self:HighlightText() end   -- read-only
    end)
    scroll:SetScrollChild(edit)
    f.edit = edit

    local select = sk:Button(f, 140, 24, L["Select all"])
    select:SetPoint("BOTTOMLEFT", 16, 14)
    select:SetScript("OnClick", function() edit:SetFocus(); edit:HighlightText() end)
    local refresh = sk:Button(f, 140, 24, L["Refresh"])
    refresh:SetPoint("LEFT", select, "RIGHT", 8, 0)
    refresh:SetScript("OnClick", function() ns.ShowDebug() end)
    return f
end

---------------------------------------------------------------- Links, reports and debug report (one window)
-- The addon cannot open a web page or write to the clipboard: the addresses and the debug report are shown selected
-- and the player presses Ctrl+C. After copying an address the window stays; after copying the debug report it closes
-- by itself, and the window says so beforehand so that it is not taken for an error.
-- A link with an empty address is not shown.
ns.LINKS = {
    { id = "discord",    url = "https://discord.gg/7tfKq2wEM8" },
    { id = "github",     url = "https://github.com/Aphrodite2430/KarmaOfWarcraft/issues" },
    { id = "curseforge", url = "https://www.curseforge.com/wow/addons/karma-of-warcraft/comments" },
}
local LINK_LABELS = {                                    -- read at use time, so a language change is followed
    discord    = function() return L["Discord: reports, suggestions and translations"] end,
    github     = function() return L["GitHub: bug reports (issues)"] end,
    curseforge = function() return L["CurseForge: addon page and comments"] end,
}

local function CtrlC(key)
    return key == "C" and ((IsControlKeyDown and IsControlKeyDown()) or (IsMetaKeyDown and IsMetaKeyDown()))
end

-- The page "Links and reports" of the options: parent is the frame of the page, W its width. Returns { Refresh, height }.
function ns.BuildReportPage(parent, sk, W)
    local page = { frame = parent, height = 0 }
    local f = parent                                   -- (named f below like the old window)
    f.rows = {}
    local function Para(size, kind)
        local t = sk:Text(f, size, kind)
        t:SetWidth(W - 12)
        t:SetJustifyH("LEFT")
        t:SetJustifyV("TOP")
        t:SetWordWrap(true)
        return t
    end
    local intro = Para(12, "muted")
    intro:SetPoint("TOPLEFT", 6, -8)
    intro:SetHeight(34)
    local status = Para(12, "text")
    status:SetHeight(34)
    local debugLabel = Para(12, "muted")
    debugLabel:SetHeight(20)

    -- only one box is selected at a time: the others lose focus and their highlight
    local debugEdit
    local function Deselect()
        for _, row in ipairs(f.rows) do row.edit:ClearFocus(); row.edit:HighlightText(0, 0) end
        if debugEdit then debugEdit:ClearFocus(); debugEdit:HighlightText(0, 0) end
    end
    local function SelectBox(edit)
        Deselect()
        edit:SetFocus()
        edit:HighlightText()
        status:SetText(L["Selected: now press Ctrl+C."])
    end

    -- links: label, read-only box, Copy button
    for i, link in ipairs(ns.LINKS) do
        local row = { link = link }
        row.label = sk:Text(f, 12, "muted")
        row.label:SetJustifyH("LEFT")
        row.edit = sk:EditBox(f, W - 112, 28)
        row.edit:SetAutoFocus(false)
        row.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        row.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        row.edit:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
        row.edit:SetScript("OnKeyDown", function(_, key)
            if CtrlC(key) then status:SetText(L["Address copied. Paste it in your browser."]) end
        end)
        row.edit:SetScript("OnTextChanged", function(self, user)
            if user then self:SetText(link.url); self:HighlightText() end     -- read-only
        end)
        row.copy = sk:Button(f, 96, 28, "")
        row.copy:SetScript("OnClick", function() SelectBox(row.edit) end)
        f.rows[i] = row
    end

    -- debug report: scrolling read-only text
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(W - 40)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    edit:SetScript("OnKeyDown", function(_, key)
        if CtrlC(key) then status:SetText(L["Debug report copied. Paste it in your message."]) end
    end)
    edit:SetScript("OnTextChanged", function(self, user)
        if user and page.text then self:SetText(page.text); self:HighlightText() end   -- read-only
    end)
    scroll:SetScrollChild(edit)
    debugEdit = edit

    local copyDebug = sk:Button(f, 120, 26, "", { primary = true })
    local refresh = sk:Button(f, 120, 26, "")
    refresh:SetScript("OnClick", function() page:Refresh() end)
    local reload = sk:Button(f, 120, 26, "")
    reload:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
    ns.Tip(reload, L["Reload the interface"], L["Does the same as typing /reload."])
    copyDebug:SetScript("OnClick", function() SelectBox(edit) end)
    page.copyDebug, page.refreshBtn, page.reloadBtn = copyDebug, refresh, reload

    local function Fit(b, minW)
        local fs = rawget(b, "label") or (b.GetFontString and b:GetFontString())
        local w = fs and fs.GetStringWidth and fs:GetStringWidth()
        b:SetWidth(math.max(minW, math.ceil((type(w) == "number" and w or 60) + 24)))
    end

    -- texts, rows and report: redone every time the page is shown
    function page:Refresh()
        intro:SetText(L["Click Copy, press Ctrl+C, then paste the address in your browser. Discord is the best place for reports and suggestions."])
        local y = -48
        for _, row in ipairs(f.rows) do
            if row.link.url ~= "" then
                row.label:ClearAllPoints()
                row.label:SetPoint("TOPLEFT", 6, y)
                row.label:SetText(LINK_LABELS[row.link.id]())
                row.label:Show()
                row.edit:ClearAllPoints()
                row.edit:SetPoint("TOPLEFT", 6, y - 18)
                row.edit:SetText(row.link.url)
                row.edit:Show()
                row.copy:ClearAllPoints()
                row.copy:SetPoint("LEFT", row.edit, "RIGHT", 8, 0)
                row.copy:SetText(L["Copy"])
                row.copy:Show()
                y = y - 56
            else
                row.label:Hide(); row.edit:Hide(); row.copy:Hide()
            end
        end
        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", 6, y - 2)
        status:SetText(L["Please add the debug report to your message: it helps a lot to find the problem."])
        debugLabel:ClearAllPoints()
        debugLabel:SetPoint("TOPLEFT", 6, y - 40)
        debugLabel:SetText(L["Debug report (no character names, no notes)."])
        copyDebug:SetText(L["Copy debug report"]); Fit(copyDebug, 120)
        refresh:SetText(L["Refresh"]); Fit(refresh, 100)
        reload:SetText(L["Reload the interface"]); Fit(reload, 120)
        -- the buttons are above the text, so they are in view without scrolling down
        local by = y - 62
        copyDebug:ClearAllPoints(); copyDebug:SetPoint("TOPLEFT", 6, by)
        refresh:ClearAllPoints(); refresh:SetPoint("LEFT", copyDebug, "RIGHT", 8, 0)
        reload:ClearAllPoints(); reload:SetPoint("LEFT", refresh, "RIGHT", 8, 0)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 6, by - 34)
        scroll:SetSize(W - 28, 260)
        page.text = ns.DebugReport()
        debugEdit:SetText(page.text)
        page.height = -(by - 34) + 260 + 12
        Deselect()
    end
    return page
end

-- /karma report and Shift-click on the minimap button: the options, on the page "Links and reports"
function ns.ShowReport()
    local ok = pcall(function()
        ns.OpenOptions("report")
    end)
    if not ok then                                       -- no window: print the addresses and the report instead
        for _, link in ipairs(ns.LINKS) do
            if link.url ~= "" then print("Karma of Warcraft: " .. link.url) end
        end
        for line in ns.DebugReport():gmatch("[^\n]+") do print(line) end
    end
end
ns.ShowDebug = ns.ShowReport                              -- the minimap button (Shift-click) opens the same page

---------------------------------------------------------------- calendar probe (temporary, English only)
-- Tells whether the game calendar can be read on this client, to decide on an automatic seasonal theme.
-- Read only: it does not change the month the player is looking at.
local function Safe(fn, ...)
    local r = { pcall(fn, ...) }
    if not r[1] then return false, tostring(r[2]) end
    return true, unpack(r, 2)
end

function ns.CalendarProbe(open)
    local out = {}
    local function add(s) out[#out + 1] = s end
    add("Karma of Warcraft " .. tostring(ns.version or "?") .. " - calendar probe")
    add("C_Calendar: " .. (type(C_Calendar) == "table" and "present" or "MISSING"))
    add("C_DateAndTime: " .. (type(C_DateAndTime) == "table" and "present" or "MISSING"))
    add("PC date: " .. date("%Y-%m-%d %H:%M") .. "   game time: " .. tostring(select(1, Safe(GetGameTime))) .. ":" ..
        tostring(select(3, Safe(GetGameTime)) or "?"))

    local today
    if type(C_DateAndTime) == "table" and C_DateAndTime.GetCurrentCalendarTime then
        local ok, t = Safe(C_DateAndTime.GetCurrentCalendarTime)
        if ok and type(t) == "table" then
            today = t
            add(string.format("server date: %s-%s-%s %s:%s", tostring(t.year), tostring(t.month), tostring(t.monthDay),
                tostring(t.hour), tostring(t.minute)))
        else
            add("GetCurrentCalendarTime failed: " .. tostring(t))
        end
    end

    if type(C_Calendar) ~= "table" then
        add("Result: the calendar API does not exist on this client.")
        return table.concat(out, "\n")
    end

    if open and C_Calendar.OpenCalendar then
        add("OpenCalendar: " .. tostring(select(1, Safe(C_Calendar.OpenCalendar))))
    end
    local funcs = {}
    for _, name in ipairs({ "GetMonthInfo", "GetNumDayEvents", "GetDayEvent", "GetHolidayInfo", "OpenCalendar",
        "GetNumPendingInvites", "IsEventOpen" }) do
        funcs[#funcs + 1] = name .. "=" .. (type(C_Calendar[name]) == "function" and "yes" or "no")
    end
    add("functions: " .. table.concat(funcs, " "))

    local ok, mi = Safe(C_Calendar.GetMonthInfo, 0)
    local days
    if ok and type(mi) == "table" then
        days = mi.numDays
        add(string.format("calendar month (offset 0): %s-%s, %s days, first weekday %s", tostring(mi.year),
            tostring(mi.month), tostring(mi.numDays), tostring(mi.firstWeekday)))
        if today and (mi.month ~= today.month or mi.year ~= today.year) then
            add("note: the calendar is showing a different month than the server date")
        end
    else
        add("GetMonthInfo failed: " .. tostring(mi))
    end

    -- every holiday of the month once (an event lasting a week appears on each of its days), with its dates;
    -- the player's own and guild events are left out
    local function Num(x) return type(x) == "table" and ((tonumber(x.year) or 0) * 10000 + (tonumber(x.month) or 0) * 100 + (tonumber(x.monthDay) or 0)) or nil end
    local function Txt(x) return type(x) == "table" and string.format("%s-%s-%s", tostring(x.year), tostring(x.month), tostring(x.monthDay)) or "-" end
    local nowNum = Num(today)
    local seen, list, total = {}, {}, 0
    if days and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent then
        for day = 1, days do
            local okn, n = Safe(C_Calendar.GetNumDayEvents, 0, day)
            if okn and type(n) == "number" then
                for i = 1, n do
                    local oke, ev = Safe(C_Calendar.GetDayEvent, 0, day, i)
                    if oke and type(ev) == "table" then
                        total = total + 1
                        if ev.calendarType ~= "PLAYER" and ev.calendarType ~= "GUILD_EVENT" and ev.calendarType ~= "GUILD_ANNOUNCEMENT" then
                            local k = tostring(ev.eventID) .. "|" .. Txt(ev.startTime)
                            if not seen[k] then
                                seen[k] = true
                                list[#list + 1] = { title = ev.title, id = ev.eventID, ct = ev.calendarType, s = ev.startTime, e = ev.endTime }
                            end
                        end
                    end
                end
            elseif not okn and day == 1 then
                add("GetNumDayEvents failed: " .. tostring(n))
            end
        end
        table.sort(list, function(a, b) return (Num(a.s) or 0) < (Num(b.s) or 0) end)
        for _, ev in ipairs(list) do
            local sN, eN = Num(ev.s), Num(ev.e)
            local active = nowNum and sN and eN and nowNum >= sN and nowNum <= eN
            add(string.format("%s \"%s\" id=%s %s  %s -> %s", active and "ACTIVE" or "      ", tostring(ev.title),
                tostring(ev.id), tostring(ev.ct), Txt(ev.s), Txt(ev.e)))
        end
        add(string.format("%d events counted this month, %d different ones listed", total, #list))
        if total == 0 then
            add("Result: the calendar answers but has no events (disabled, or data not loaded yet - try again after " ..
                "/karma calendar open).")
        end
    end
    if ns.HolidayStatus then
        local st, theme = ns.HolidayStatus()
        add(string.format("festival themes: option %s, state %s, theme %s, remembered festival periods %d",
            (ns.db and ns.db.settings.autoTheme) and "on" or "off", tostring(st), tostring(theme), ns.HolidayCacheCount and ns.HolidayCacheCount() or 0))
    end
    return table.concat(out, "\n")
end

function ns.ShowCalendarProbe(open)
    local text = ns.CalendarProbe(open)
    local ok = pcall(function()
        window = window or Build()
        window.text = text
        window.edit:SetText(text)
        window:Show()
        window.edit:SetFocus()
        window.edit:HighlightText()
    end)
    if not ok then for line in text:gmatch("[^\n]+") do print(line) end end
end
