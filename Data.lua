-- Karma of Warcraft - the saved data: its format number, the steps that bring older data to the current format,
-- what is stored, and the command that deletes it.
local _, ns = ...
local L = ns.L

-- The number of the format of the saved data. Raise it when the layout changes and add the step below.
-- Data with no number is from before this existed (step 1 is the first one).
ns.DATA_VERSION = 1

-- MIGRATIONS[n](db) brings data of format n-1 to format n. Each step must be safe to run on any older data and
-- must not fail on missing fields. A step that fails stops the others and the number is not advanced.
local MIGRATIONS = {
    [1] = function(db)
        -- karma started at 1000 in settings version 2: the old warning threshold (-1) is reset
        db.settings = db.settings or {}
        if (db.settings.version or 0) < 2 then
            db.settings.threshold = ns.DEFAULT_THRESHOLD
            db.settings.version = 2
        end
    end,
}

-- Called once when the saved data is loaded (after the tables exist)
function ns.RunMigrations()
    local db = ns.db
    local have = tonumber(db.dataVersion) or 0
    if have > ns.DATA_VERSION then               -- written by a newer version: leave it alone, say so at login
        ns.dataFromNewer = have
        return
    end
    for n = have + 1, ns.DATA_VERSION do
        local step = MIGRATIONS[n]
        local ok, err = true, nil
        if step then ok, err = pcall(step, db) end
        if not ok then
            ns.dataError = { step = n, err = tostring(err) }
            if ns.LogError then ns.LogError("migration " .. n, err) end
            return
        end
        db.dataVersion = n
    end
end

local function Count(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

-- What is stored, as numbers
function ns.DataSummary()
    local s = { version = tonumber(ns.db.dataVersion) or 0, mine = 0, myGuild = 0, players = 0, guilds = 0 }
    for _, v in pairs(ns.db.votes or {}) do
        s.players = s.players + 1
        if ns.MyVote(v) then s.mine = s.mine + 1 end
    end
    for _, v in pairs(ns.db.gvotes or {}) do
        s.guilds = s.guilds + 1
        if ns.MyVote(v) then s.myGuild = s.myGuild + 1 end
    end
    s.played = Count(ns.db.played)
    s.runs = ns.db.runs and #(ns.db.runs.list or {}) or 0
    s.trades = #(ns.db.trades or {})
    s.chars = Count(ns.db.myChars)
    s.ids, s.renames = 0, 0
    if ns.Guids then s.ids, s.renames = ns.Guids.Counts() end
    return s
end

-- Withdraws the reports written by this character from the other players (when sharing is on) and clears everything
-- the addon stored: reports, players played with, activities, trades, profiles, your list of characters, and the
-- secret that ties your reports together. The settings stay. Returns how many reports were withdrawn.
function ns.DeleteMyData()
    local withdrawn = 0
    if ns.me then
        for _, storeName in ipairs({ "votes", "gvotes" }) do
            local keys = {}
            for target, byReviewer in pairs(ns.db[storeName] or {}) do
                if byReviewer[ns.me] then keys[#keys + 1] = target end
            end
            for _, target in ipairs(keys) do
                if ns.RemoveVote(target) then withdrawn = withdrawn + 1 end
            end
        end
    end
    ns.db.votes, ns.db.gvotes = {}, {}
    ns.db.played, ns.db.profiles, ns.db.lastRated = {}, {}, {}
    ns.db.trades = {}
    if ns.Blacklist then ns.Blacklist.SyncIgnore(true) end        -- takes off the names that the addon had put on the ignore list
    ns.db.blacklist = nil
    if ns.db.runs then ns.db.runs = { seq = 0, list = {} } end
    ns.db.myChars = {}
    if ns.me then ns.db.myChars[ns.me] = true end
    ns.db.account = ns.RandomSecret()
    if ns.ResetAliases then ns.ResetAliases() end
    if ns.Guids then ns.Guids.Wipe() end
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
    if ns.RefreshWindow then pcall(ns.RefreshWindow) end
    return withdrawn
end

function ns.PrintData()
    local s = ns.DataSummary()
    ns.Print(string.format(L["Saved data (format %d):"], s.version))
    print(string.format(L["  Reports: %d about players and %d about guilds, %d of them written by you."], s.players, s.guilds, s.mine + s.myGuild))
    print(string.format(L["  Players played with: %d. Recent activities: %d. Trades: %d."], s.played, s.runs, s.trades))
    if ns.Blacklist and ns.Blacklist.Count() > 0 then
        print(string.format(L["  Blacklist on this computer: %d names."], ns.Blacklist.Count()))
    end
    print(string.format(L["  Character identifiers kept on this computer: %d. Renames noted: %d."], s.ids, s.renames))
    print(L["  Delete all of it with /karma data delete. Your settings stay."])
end

-- Asks first: the deletion cannot be undone
function ns.AskDeleteData()
    if not (StaticPopupDialogs and StaticPopup_Show) then
        ns.Print(L["Type /karma data delete again to confirm."])
        ns.deleteArmed = true
        return
    end
    StaticPopupDialogs["KARMAOFWARCRAFT_DELETEDATA"] = {
        text = (L["Delete all the data of Karma of Warcraft?\n\nThis removes your reports (they are withdrawn from the other players while sharing is on), the reports you received, the players you played with, the recent activities and the trades. Your settings stay. This cannot be undone.\n\nOther players keep a copy of your reports until they receive the withdrawal."]):gsub("%%", "%%%%"),
        button1 = L["Delete everything"], button2 = CANCEL or "Cancel",
        OnAccept = function()
            local n = ns.DeleteMyData()
            ns.Print(string.format(L["Data deleted. Reports withdrawn: %d. Wait a minute before you log out, so that the withdrawals are sent."], n))
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true, preferredIndex = 3,
    }
    pcall(StaticPopup_Show, "KARMAOFWARCRAFT_DELETEDATA")
end

ns.RegisterModule({
    OnLogin = function()
        if ns.dataFromNewer then
            ns.Print(string.format(L["The saved data comes from a newer version of the addon (format %d, this one knows %d). Update the addon."], ns.dataFromNewer, ns.DATA_VERSION))
        end
        if ns.dataError then
            ns.Print(string.format(L["The saved data could not be updated (step %d): %s. Please report it on Discord with the debug report."], ns.dataError.step, ns.dataError.err))
        end
    end,
})
