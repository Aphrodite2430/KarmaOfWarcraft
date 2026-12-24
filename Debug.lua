-- Karma of Warcraft - /karma debug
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
    -- how the game names characters (your own character only, plus the shape of the target's names)
    do
        local function Q(v) return ns.issecret(v) and "<secret>" or (v == nil and "nil" or string.format("%q", tostring(v))) end
        local n, r = UnitFullName("player")
        Add("Identity: UnitName=%s | UnitFullName=%s, %s | GetUnitName(true)=%s | GetNormalizedRealmName=%s | my key=%s",
            Q(UnitName("player")), Q(n), Q(r), Q(GetUnitName and GetUnitName("player", true)), Q(GetNormalizedRealmName()), Q(ns.me))
        if UnitExists("target") and UnitIsPlayer("target") then
            local tn, tr = UnitFullName("target")
            local function Shape(v) if v == nil then return "nil" elseif ns.issecret(v) then return "secret" end return string.format("%d chars%s", #v, v:find("%s") and ", space" or "") end
            Add("  target: UnitName %s | UnitFullName %s, %s | GetUnitName(true) %s | key built: %s", Shape(UnitName("target")), Shape(tn), Shape(tr),
                Shape(GetUnitName and GetUnitName("target", true)), ns.UnitKey("target") and "yes" or "no")
        end
    end
    Add("Ruleset: %s | Level: %s (can review: %s)", ns.Ruleset(), tostring(UnitLevel("player")), YesNo(ns.CanReview()))
    Add("Language: setting=%s, active=%s | Theme: %s", tostring(s.language), tostring(ns.activeLanguage), tostring(s.theme))
    Add("Settings: sync=%s warn=%s (threshold %s) notes=%s lfg=%s remind=%s",
        OnOff(s.sync ~= false), OnOff(s.warn ~= false), tostring(s.threshold), OnOff(s.showNotes ~= false),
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
        Add("  own messages echoed back and ignored: %d | sender name shape seen: %s", st.selfEcho or 0, st.senderShape or "none")
        Add("  my key has a surname: %s%s", tostring(ns.me and ns.me:find("-", 1, true) ~= nil), st.meWithoutSurname and " (echo matched by first name only)" or "")
        Add("  connected %s | login sync %s (%d queries)", Ago(st.connectedAt), Ago(st.loginSyncAt), st.loginQueries)
    end

    local pt, pr, prr = CountStore(ns.db.votes)
    local gt, gr, grr = CountStore(ns.db.gvotes)
    local played, myChars, profiles = 0, 0, 0
    for _ in pairs(ns.db.played) do played = played + 1 end
    for _ in pairs(ns.db.myChars) do myChars = myChars + 1 end
    for _ in pairs(ns.db.profiles) do profiles = profiles + 1 end
    Add("Data: players %d (reports %d, from others %d) | guilds %d (reports %d, from others %d)", pt, pr, prr, gt, gr, grr)
    Add("  played-with %d | profiles %d | own characters %d", played, profiles, myChars)

    Add("Group: in group %s, raid %s | instance %s", YesNo(IsInGroup()), YesNo(IsInRaid and IsInRaid()),
        YesNo(IsInInstance and IsInInstance()))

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
    local sk = ns.NewSkin(ns.db.settings.theme)
    local f = sk:Window("KarmaOfWarcraftDebug")
    f:SetSize(680, 440)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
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
    hint:SetText(L["Press Ctrl+C to copy this report and paste it in your message. The window closes after copying. It contains no names, notes or secrets."])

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

function ns.ShowDebug()
    local text = ns.DebugReport()
    local ok = pcall(function()
        window = window or Build()
        window.text = text
        window.edit:SetText(text)
        window:Show()
        window.edit:SetFocus()
        window.edit:HighlightText()
    end)
    if not ok then                                       -- no window: print it instead
        for line in text:gmatch("[^\n]+") do print(line) end
    end
end
