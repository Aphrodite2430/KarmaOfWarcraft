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
local sample = {}                -- what the first rows looked like, for /karma debug
local hooked = {}                    -- name of hooked function -> true
local rows = setmetatable({}, { __mode = "k" })   -- fontstring -> player key (for refreshing)
local budget, budgetAt = 15, 0       -- Sync queries allowed for search results per minute

local function Enabled() return ns.db and ns.db.settings.lfg ~= false end

local function KeyFromName(name)
    if type(name) ~= "string" or ns.issecret(name) or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    return ns.FullName(name)
end

local function Render(fs, key)
    local score, count = ns.GetScore(key)
    if count > 0 then
        fs:SetText(ns.ColorScore(score, 11, count))
    else
        fs:SetText("|cff808080-|r")
    end
end

-- One FontString per row, created lazily and stored on the row frame
local function RowText(row, anchor, x, y)
    if not row.KarmaOfWarcraftText then
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint(anchor, row, anchor, x, y)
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
    Render(fs, key)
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
        if fs.IsShown and fs:IsShown() then pcall(Render, fs, key) end
    end
end

---------------------------------------------------------------- hooks
-- Group leader's view: one row per applicant (member frame, appID, member index)
local function OnApplicantMember(member, appID, memberIdx)
    local ok = pcall(function()
        local name = C_LFGList.GetApplicantMemberInfo(appID, memberIdx)
        stats.applicants = stats.applicants + 1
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
        stats.results = stats.results + 1
        Decorate(entry, info and info.leaderName, "BOTTOMRIGHT", -8, 6, true)
    end)
    if not ok then sample.error = tostring(err):sub(1, 200) end
    if not ok then stats.errors = stats.errors + 1 end
end

local HOOKS = {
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

-- Names of Group Finder related globals, to find out what this client calls things (for /karma debug)
function Lfg.Scan()
    local funcs, mixins, frames = {}, {}, {}
    for name, value in pairs(_G) do
        if type(name) == "string" then
            local t = type(value)
            if t == "function" and (name:find("^LFGList") or name:find("Applicant") or name:find("SearchEntry")) then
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
