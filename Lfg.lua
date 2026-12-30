-- Karma of Warcraft - Group Finder: karma next to applicants and group leaders
--
-- EXPERIMENTAL: written without access to the Forever Group Finder frames. It hooks the Blizzard
-- update functions with hooksecurefunc (never replaces them, never calls them) and draws one small
-- text per row. Everything is wrapped in pcall and skipped when a function or a name is missing
-- or "secret". `/karma lfg status` shows what was found.
local _, ns = ...
local L = ns.L

local Lfg = {}
ns.Lfg = Lfg

local stats = { applicants = 0, results = 0, secret = 0, noname = 0, errors = 0 }
local sample = {}                -- what the first rows looked like, for /karma report
local hooked = {}                    -- name of hooked function -> true
local rows = setmetatable({}, { __mode = "k" })   -- fontstring -> player key (for refreshing)
local budget, budgetAt = 15, 0       -- Sync queries allowed for search results per minute

local function Enabled() return ns.db and ns.db.settings.lfg ~= false end

local function KeyFromName(name)
    if type(name) ~= "string" or ns.issecret(name) or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    return ns.FullName(name)
end

local groupAvg = {}                  -- resultID -> { score, known, total }, filled when the member list is shown
local rowRes = setmetatable({}, { __mode = "k" })   -- fontstring -> resultID

local rowSolo = setmetatable({}, { __mode = "k" })  -- fontstring -> true when the row is a single player

-- A single player shows his own karma; a group shows the average of its members (known once the member list was shown)
local function Render(fs, key, resultID)
    local text
    if rowSolo[fs] then
        local score, count = ns.GetScore(key)
        if ns.Blacklist and ns.Blacklist.Listed(key) then
            text = "|cffffd100Karma|r |cffff3333" .. L["Blacklist"] .. "|r"
        elseif count > 0 then
            text = "|cffffd100Karma|r " .. ns.ColorScore(score, 12, count)
        else
            text = "|cffffd100Karma|r " .. (ns.WordScaleOn() and ns.NoKarma() or "|cffffffff-|r")
        end
    else
        local avg = resultID and groupAvg[resultID]
        if avg and avg.blacklist then
            text = string.format("|cffffd100%s|r |cffff3333%s|r |cffb0b0b0(%d/%d)|r", L["Avg"], L["Blacklist"], avg.known, avg.total)
        elseif avg and avg.known > 0 then
            text = string.format("|cffffd100%s|r %s |cffb0b0b0(%d/%d)|r", L["Avg"], ns.ColorScore(avg.score, 12, avg.known), avg.known, avg.total)
        else
            text = "|cffffd100" .. L["Avg"] .. "|r " .. (ns.WordScaleOn() and ns.NoKarma() or "|cffffffff-|r")
        end
    end
    fs:SetText(text)
end

-- One FontString per row, created lazily and stored on the row frame
local function RowText(row, anchor, x, y)
    if not row.KarmaOfWarcraftText then
        -- The text goes on a transparent frame above the row: the row's own child frames (icons, role boxes)
        -- are drawn over the row's text and would hide it. Without frames (tests) it goes on the row itself.
        local parent = row
        local ok, holder = pcall(function()
            local h = CreateFrame("Frame", nil, row)
            h:SetAllPoints(row)
            h:SetFrameLevel(row:GetFrameLevel() + 20)
            return h
        end)
        if ok and holder then parent = holder end
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint(anchor, row, anchor, x, y)
        if parent ~= row then      -- dark backing so the text reads on any row background
            pcall(function()
                local bg = parent:CreateTexture(nil, "ARTWORK")
                bg:SetColorTexture(0, 0, 0, 0.65)
                bg:SetPoint("TOPLEFT", fs, "TOPLEFT", -4, 2)
                bg:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 4, -2)
                parent.KarmaOfWarcraftBg = bg
            end)
        end
        row.KarmaOfWarcraftText = fs
    end
    return row.KarmaOfWarcraftText
end

local function Decorate(row, name, anchor, x, y, limited)
    if not row or not Enabled() then return end
    local key = KeyFromName(name)
    local fs = row.KarmaOfWarcraftText
    if not key then
        if type(name) == "string" and ns.issecret(name) then stats.secret = stats.secret + 1 else stats.noname = stats.noname + 1 end
        if fs then fs:SetText("") end
        return
    end
    if key == ns.me then if fs then fs:SetText("") end return end
    fs = RowText(row, anchor, x, y)
    rows[fs] = key
    rowRes[fs] = row.resultID or row.searchResultID
    rowSolo[fs] = row.KarmaOfWarcraftSolo or nil
    Render(fs, key, rowRes[fs])
    if ns.Sync then
        local now = time()
        if limited then
            if now - budgetAt >= 60 then budget, budgetAt = 15, now end
            if budget <= 0 then return end
            budget = budget - 1
        end
        ns.Sync.Query(key)
    end
end

-- Re-draw the numbers of the rows already on screen (after reports arrived); no Blizzard calls
function Lfg.Refresh()
    for fs, key in pairs(rows) do
        if fs.IsShown and fs:IsShown() then pcall(Render, fs, key, rowRes[fs]) end
    end
end

---------------------------------------------------------------- hooks
-- Group leader's view: one row per applicant (member frame, appID, member index)
local function OnApplicantMember(member, appID, memberIdx)
    local ok = pcall(function()
        local name = C_LFGList.GetApplicantMemberInfo(appID, memberIdx)
        stats.applicants = stats.applicants + 1
        member.KarmaOfWarcraftSolo = true
        Decorate(member, name, "RIGHT", -6, 0, false)
    end)
    if not ok then stats.errors = stats.errors + 1 end
end

-- Field names of a table with their types ("resultID:number"), to learn what this client's rows contain
local function KeysOf(t)
    local out = {}
    if type(t) ~= "table" then return out end
    for k, v in pairs(t) do
        if type(k) == "string" then out[#out + 1] = k .. ":" .. type(v) end
    end
    table.sort(out)
    return out
end

-- Search side: one row per group, karma of the group's leader
local function OnSearchEntry(entry)
    local ok, err = pcall(function()
        local resultID = entry and (entry.resultID or entry.searchResultID)
        if not sample.entry then sample.entry = KeysOf(entry) end
        if not resultID then sample.noResultID = true; return end
        local info = C_LFGList.GetSearchResultInfo(resultID)
        if not sample.info then
            sample.info = KeysOf(info)
            sample.leaderType = info and type(info.leaderName) or "no info"
        end
        if not sample.memberApi and C_LFGList.GetSearchResultMemberInfo then
            local t = { pcall(C_LFGList.GetSearchResultMemberInfo, resultID, 1) }
            local parts = {}
            for i = 2, #t do parts[#parts + 1] = type(t[i]) == "string" and not ns.issecret(t[i]) and ("'" .. t[i] .. "'") or type(t[i]) end
            sample.memberApi = table.concat(parts, ", ")
        end
        stats.results = stats.results + 1
        -- The game's rows are reused for other groups: whatever an earlier result left on this one is wiped first,
        -- so an error or a hidden value can never leave the text of another group on screen.
        entry.KarmaOfWarcraftSolo = nil
        if entry.KarmaOfWarcraftText then entry.KarmaOfWarcraftText:SetText("") end
        local members = info and info.numMembers
        if type(members) ~= "number" or ns.issecret(members) then
            stats.secret = stats.secret + 1        -- size hidden by the game: a row with no certain content stays empty
            return
        end
        entry.KarmaOfWarcraftSolo = members <= 1
        sample.nSolo = (sample.nSolo or 0) + (entry.KarmaOfWarcraftSolo and 1 or 0)
        sample.nGroup = (sample.nGroup or 0) + (entry.KarmaOfWarcraftSolo and 0 or 1)
        Decorate(entry, info.leaderName, "BOTTOMRIGHT", -8, 6, true)
        if not sample.draw and entry.KarmaOfWarcraftText then          -- how the first drawn row looked
            local fs = entry.KarmaOfWarcraftText
            sample.draw = string.format("row %sx%s, text '%s', shown %s, alpha %s",
                entry.GetWidth and string.format("%d", entry:GetWidth()) or "?",
                entry.GetHeight and string.format("%d", entry:GetHeight()) or "?",
                tostring(fs.GetText and fs:GetText() or "?"):gsub("|", "||"),
                tostring(fs.IsShown and fs:IsShown()), fs.GetEffectiveAlpha and string.format("%.2f", fs:GetEffectiveAlpha()) or "?")
            pcall(function()
                local h = fs:GetParent()
                sample.draw = sample.draw .. string.format(" | holder level %d (row %d), strata %s, text width %.0f, left %.0f bottom %.0f (row left %.0f bottom %.0f)",
                    h:GetFrameLevel(), entry:GetFrameLevel(), h:GetFrameStrata(), fs:GetStringWidth(),
                    fs:GetLeft() or -1, fs:GetBottom() or -1, entry:GetLeft() or -1, entry:GetBottom() or -1)
            end)
        end
    end)
    if not ok then sample.error = tostring(err):sub(1, 200) end
    if not ok then stats.errors = stats.errors + 1 end
end

---------------------------------------------------------------- member list (shown when hovering a group)
-- Forever draws the members of a group in its own frame. Its internals are unknown, so the lines are found from
-- what is on screen: a line is a name text and a "Lvl 60" text at the same height. The karma goes in a small
-- column attached to the right side of that frame.
local tipBudget, tipBudgetAt = 30, 0

local function Plain(t)
    return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function CollectTexts(frame, out, depth)
    if depth > 4 or not frame then return end
    if frame.GetRegions then
        for _, r in ipairs({ frame:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsShown() then
                local t = r:GetText()
                if type(t) == "string" and not ns.issecret(t) and t ~= "" and r:GetTop() then
                    out[#out + 1] = { fs = r, text = Plain(t), top = r:GetTop(), left = r:GetLeft() or 0 }
                end
            end
        end
    end
    if frame.GetChildren then
        for _, c in ipairs({ frame:GetChildren() }) do
            if c:IsShown() then CollectTexts(c, out, depth + 1) end
        end
    end
end

local function MemberLines(tip)
    local texts = {}
    CollectTexts(tip, texts, 0)
    local lines = {}
    for _, lv in ipairs(texts) do
        if lv.text:find("^Lvl%s*%d") or lv.text:find("^Level%s*%d") or lv.text:find("^Lv%.?%s*%d") then
            local best
            for _, t in ipairs(texts) do
                if t ~= lv and math.abs(t.top - lv.top) < 4 and not t.text:find("^%d+$") and not t.text:find("^Lvl") and t.left < lv.left then
                    if not best or t.left < best.left then best = t end
                end
            end
            if best then lines[#lines + 1] = { name = best.text, top = best.top, fs = best.fs, lvRight = (lv.fs:GetRight() or lv.left) } end
        end
    end
    table.sort(lines, function(a, b) return a.top > b.top end)
    return lines
end

local COLUMN = 58            -- width added to the member list for the karma column

-- Make sure the frame is at least this wide; remember its own width so it is not widened again and again
local function EnsureWidth(tip, needed)
    local w = tip:GetWidth() or 0
    if needed > w then
        if not tip.KarmaSetWidth or math.abs(w - tip.KarmaSetWidth) > 0.5 then tip.KarmaBaseWidth = w end
        tip:SetWidth(needed)
        tip.KarmaSetWidth = needed
    end
end

-- If the client did not reset the width since our last widening, go back to the original one first
local function RestoreWidth(tip)
    if tip.KarmaSetWidth and tip.KarmaBaseWidth and math.abs((tip:GetWidth() or 0) - tip.KarmaSetWidth) < 0.5 then
        tip:SetWidth(tip.KarmaBaseWidth)
    end
    tip.KarmaSetWidth = nil
end

local function OnTooltip(...)
    if not Enabled() then return end
    local args, n = { ... }, select("#", ...)
    local ok, err = pcall(function()
        local tip, resultID
        for i = 1, n do
            local a = args[i]
            if not tip and type(a) == "table" and a.GetObjectType then tip = a end
            if not resultID and type(a) == "number" then resultID = a end
        end
        tip = tip or _G.LFGBrowseSearchEntryTooltip
        if not tip then sample.tipError = "no tooltip frame"; return end
        C_Timer.After(0.05, function()
            local ok2, err2 = pcall(function()
                if not tip:IsShown() then return end
                RestoreWidth(tip)
                local lines = MemberLines(tip)
                tip.KarmaTexts = tip.KarmaTexts or {}
                for _, t in ipairs(tip.KarmaTexts) do t:SetText("") end
                if #lines == 0 then sample.tip = "member lines found: 0"; return end
                if #lines == 1 then sample.tip = "single player: no column (karma is on the row)"; return end
                -- the column goes right of the level / role icons, inside the frame, widened if needed
                local function ColumnX(ls)
                    local right = 0
                    for _, l in ipairs(ls) do if l.lvRight > right then right = l.lvRight end end
                    return right + 28 - (tip:GetLeft() or 0)
                end
                local x = ColumnX(lines)
                EnsureWidth(tip, x + COLUMN)
                lines = MemberLines(tip)                       -- positions after the widening
                if #lines == 0 then return end
                x = ColumnX(lines)
                EnsureWidth(tip, x + COLUMN)
                local now, known, sum, anyListed = time(), 0, 0, false
                if now - tipBudgetAt >= 60 then tipBudget, tipBudgetAt = 30, now end
                local top = tip:GetTop() or lines[1].top
                local names = {}
                for i, line in ipairs(lines) do
                    local fs = tip.KarmaTexts[i]
                    if not fs then
                        fs = tip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        tip.KarmaTexts[i] = fs
                    end
                    fs:ClearAllPoints()
                    fs:SetPoint("TOPLEFT", tip, "TOPLEFT", x, line.top - top)
                    local key = KeyFromName(line.name)
                    names[#names + 1] = line.name
                    if key and key ~= ns.me then
                        local score, count = ns.GetScore(key)
                        if ns.Blacklist and ns.Blacklist.Listed(key) then
                            anyListed = true
                            known, sum = known + 1, sum + score
                            fs:SetText("|cffff3333" .. L["Blacklist"] .. "|r")
                        elseif count > 0 then
                            known, sum = known + 1, sum + score
                            fs:SetText(ns.ColorScore(score, 12, count, false, true))
                        else
                            fs:SetText("|cffffffff-|r")
                            if ns.Sync and tipBudget > 0 then tipBudget = tipBudget - 1; ns.Sync.Query(key) end
                        end
                    else
                        fs:SetText("")
                    end
                end
                if resultID then
                    local avg = known > 0 and (sum / known) or 0
                    groupAvg[resultID] = { score = avg, known = known, total = #lines, blacklist = anyListed }
                    Lfg.Refresh()
                end
                sample.tip = string.format("member lines found: %d (%s), result %s", #lines, table.concat(names, ", "):gsub("|", "||"), tostring(resultID))
            end)
            if not ok2 then sample.tipError = tostring(err2):sub(1, 200) end
        end)
    end)
    if not ok then sample.tipError = tostring(err):sub(1, 200) end
end

local HOOKS = {
    { "LFGBrowseSearchEntryTooltip_UpdateAndShow", OnTooltip },
    { "LFGListApplicationViewer_UpdateApplicantMember", OnApplicantMember },
    { "LFGListSearchEntry_Update", OnSearchEntry },
    { "LFGBrowseSearchEntry_Update", OnSearchEntry },      -- the Group Finder of the Classic-based clients
}

-- The Group Finder may load later than this addon: try again whenever an addon loads
local function TryHook()
    if not hooksecurefunc then return end
    for _, h in ipairs(HOOKS) do
        local fname, fn = h[1], h[2]
        if not hooked[fname] and type(_G[fname]) == "function" then
            hooked[fname] = pcall(hooksecurefunc, fname, fn) or nil
        end
    end
end

-- Names of Group Finder related globals, to find out what this client calls things (for /karma report)
function Lfg.Scan()
    local funcs, mixins, frames = {}, {}, {}
    for name, value in pairs(_G) do
        if type(name) == "string" then
            local t = type(value)
            if t == "function" and (name:find("^LFGList") or name:find("^LFGBrowse") or name:find("Applicant") or name:find("SearchEntry"))
                and not name:find("^ClubFinder") and not name:find("^LFGListing") then
                funcs[#funcs + 1] = name
            elseif t == "table" and name:find("^LFGList.*Mixin$") then
                mixins[#mixins + 1] = name
            end
        end
    end
    for _, name in ipairs({ "LFGListFrame", "PVEFrame", "GroupFinderFrame", "LFGParentFrame", "LFDParentFrame" }) do
        if _G[name] then frames[#frames + 1] = name end
    end
    table.sort(funcs); table.sort(mixins)
    return funcs, mixins, frames
end

function Lfg.Status()
    TryHook()                                 -- the Group Finder may have loaded since login
    local missing = {}
    local function need(name, ok) if not ok then missing[#missing + 1] = name end end
    need("C_LFGList", C_LFGList ~= nil)
    need("C_LFGList.GetApplicantMemberInfo", C_LFGList and C_LFGList.GetApplicantMemberInfo ~= nil)
    need("C_LFGList.GetSearchResultInfo", C_LFGList and C_LFGList.GetSearchResultInfo ~= nil)
    local found = {}
    for _, h in ipairs(HOOKS) do
        if hooked[h[1]] then found[#found + 1] = h[1] else need(h[1], false) end
    end
    return stats, missing, found, sample
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function() TryHook() end)

ns.RegisterModule({
    OnLogin = function()
        TryHook()
        if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, Lfg.Refresh) end
    end,
})
