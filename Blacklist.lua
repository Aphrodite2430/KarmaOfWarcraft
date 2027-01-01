-- Karma of Warcraft - blacklist
-- The player writes here the people he does not want to play with (options, "Blacklist"): one name per line, "Name Surname".
-- The text is kept on this computer only. A listed player is shown as "Blacklist" instead of the karma, everywhere the karma
-- would be shown; the karma itself is not changed, nothing is stored about the player and nothing is sent.
-- A name is matched by its key and also through the game's own identifier of the character that Guids.lua keeps locally:
-- a listed character that was renamed is still recognized.
-- A guild is written between braces, "{Guild Name}" (with the same "-Source" after it): its members are announced when one of
-- them is in the group (Group.lua). A guild entry is kept in the same set as the players under the key "{guild name}".
local _, ns = ...
local L = ns.L

local Blacklist = {}
ns.Blacklist = Blacklist

local cacheKey, cacheSet, cacheCount, cacheNames, cacheSources

local function Store()
    return ns.db and ns.db.blacklist
end

Blacklist.DISCORD = "Discord Community Server"        -- the one source, besides the player himself, that can be written by hand

local function Trim(x) return ((x:gsub("^%s+", "")):gsub("%s+$", "")) end

-- "Name Surname-Source" -> "Name Surname", "Source" (the source may be missing). nil for a line that is not a name.
local function Split(line)
    local t = Trim(line or "")
    if t == "" or t:sub(1, 1) == "#" or t:find("[;|%c]") then return nil end
    if t:sub(1, 1) == "{" then                                     -- a guild: {Guild Name} or {Guild Name}-Source
        local g, rest = t:match("^{([^{}]*)}%s*(.*)$")
        if not g then return nil end
        g = (Trim(g):gsub("%s+", " "))
        if g == "" or #g > 60 then return nil end
        local source
        if rest ~= "" then
            if rest:sub(1, 1) ~= "-" then return nil end
            source = Trim(rest:sub(2))
            if source == "" then source = nil elseif #source > 100 then return nil end
        end
        return "{" .. g .. "}", source
    end
    local name, source = t:match("^([^%-]+)%-(.+)$")
    name = Trim(name or t)
    source = source and Trim(source) or nil
    if source == "" then source = nil end
    if #name > 60 or not name:find("%s") or (source and #source > 100) then return nil end
    return (name:gsub("%s+", " ")), source
end
Blacklist.Split = Split

-- Adds the names of a text to a set: { lower-case key = number of the line }. One name per line, as "Name Surname" or
-- "Name Surname-Source"; blank lines, lines that start with # (comments, and the date of the update), lines without a surname
-- and lines with ; or | are skipped. names: key -> the name as written; sources: key -> the source.
local function Parse(text, set, n, names, sources)
    local no = 0
    for line in string.gmatch((text or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        no = no + 1
        local name, source = Split(line)
        if name then
            local key = name:sub(1, 1) == "{" and name or ns.FullName(name)
            if key then
                key = key:lower()
                if not set[key] then
                    set[key] = no; n = n + 1
                    if names then names[key] = name end
                    if sources and source then sources[key] = source end
                end
            end
        end
    end
    return set, n
end

-- One text. (A test version kept a second text for a community list: it is joined to the first one here.)
local function Set()
    local s = Store()
    if s and type(s.community) == "string" then
        if s.community ~= "" then s.text = (s.text and s.text ~= "" and (s.text .. "\n") or "") .. s.community end
        s.community = nil
    end
    local text = s and s.text or ""
    if text ~= cacheKey then
        local names, sources = {}, {}
        local set, n = Parse(text, {}, 0, names, sources)
        cacheKey, cacheSet, cacheCount, cacheNames, cacheSources = text, set, n, names, sources
    end
    return cacheSet
end

-- how many names a text holds
function Blacklist.CountText(text)
    local _, n = Parse(text, {}, 0)
    return n
end

-- the date written in a comment line of the text ("# Last update: 2026-12-31"), or nil
function Blacklist.UpdateDate()
    local s = Store()
    for line in string.gmatch(((s and s.text) or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        if line:match("^%s*#") then
            local y, m, d = line:match("(%d%d%d%d)%-(%d%d)%-(%d%d)")
            if y then return y .. "-" .. m .. "-" .. d end
        end
    end
    return nil
end

-- how many names the saved text holds
function Blacklist.Count()
    Set()
    return cacheCount or 0
end

function Blacklist.Enabled()
    return Blacklist.Count() > 0
end

-- nil when the player is not listed; otherwise true, the other name when the match came through the identifier of a
-- character that had another name (as a key, else nil), and the number of the line.
function Blacklist.Listed(key)
    if type(key) ~= "string" or not ns.db or key:sub(1, 1) == "{" then return nil end        -- (a guild is not a player)
    local set = Set()
    if next(set) == nil then return nil end
    local line = set[key:lower()]
    if line then return true, nil, line end
    local d = ns.db
    local uid = d.guidKeys and d.guidKeys[key]
    local e = uid and d.guids and d.guids[uid]
    if e and e.names then
        for _, other in ipairs(e.names) do
            if type(other) == "string" and set[other:lower()] then return true, other, set[other:lower()] end
        end
    end
    return nil
end

-- The key of a guild in the set.
local function GuildKey(guild) return "{" .. (Trim(guild):gsub("%s+", " ")):lower() .. "}" end

-- true, and the number of the line, when the guild is on the list.
function Blacklist.GuildListed(guild)
    if type(guild) ~= "string" or guild == "" or not ns.db then return nil end
    local set = Set()
    if next(set) == nil then return nil end
    local line = set[GuildKey(guild)]
    if line then return true, line end
    return nil
end

-- The source of a listed guild, or nil.
function Blacklist.GuildSource(guild)
    if not Blacklist.GuildListed(guild) then return nil end
    return cacheSources and cacheSources[GuildKey(guild)] or nil
end

-- Is this entry (a player as "Name Surname", a guild as "{Guild Name}") already in the text?
function Blacklist.HasEntry(name)
    if type(name) ~= "string" then return false end
    if name:sub(1, 1) == "{" then return Blacklist.GuildListed(name:match("^{(.*)}$") or "") == true end
    return Blacklist.Listed(ns.FullName(name)) == true
end

-- who put the name on the list ("Discord Community Server", the player who shared it, or the player himself), or nil
function Blacklist.Source(key)
    local ok, via = Blacklist.Listed(key)
    if not ok then return nil end
    return cacheSources and cacheSources[(via or key):lower()] or nil
end

-- the text shown instead of the karma
function Blacklist.Describe(key)
    local ok, via = Blacklist.Listed(key)
    if not ok then return nil end
    local text = via and string.format(L["Blacklist, as %s"], ns.ShortName(via)) or L["Blacklist"]
    local source = cacheSources and cacheSources[(via or key):lower()]
    if source then text = text .. " (" .. source .. ")" end
    return text
end

-- the text shown instead of the guild karma, or nil
function Blacklist.DescribeGuild(guild)
    if not Blacklist.GuildListed(guild) then return nil end
    local text = L["Blacklist"]
    local source = Blacklist.GuildSource(guild)
    if source then text = text .. " (" .. source .. ")" end
    return text
end

-- the word shown instead of the karma, in red
function Blacklist.Word()
    return "|cffff3333" .. L["Blacklist"] .. "|r"
end

-- The message in the middle of the screen when listed players are in the group: big, red, a dark band behind it, it stays
-- a few seconds (a click closes it). names: the listed players in the group; members: the players whose guild is listed.
local HOLD = 7
local alertFrame, alertToken = nil, 0

local function ShortList(keys)
    local list = {}
    for i, n in ipairs(keys) do
        if i > 4 then list[#list + 1] = string.format(L["… and %d more"], #keys - 4); break end
        list[#list + 1] = ns.ShortName(n)
    end
    return table.concat(list, ", ")
end

function Blacklist.Alert(names, members)
    names = type(names) == "table" and names or {}
    members = type(members) == "table" and members or {}
    if #names == 0 and #members == 0 then return end
    if not alertFrame then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetSize(760, 110)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
        f:EnableMouse(true)
        f.band = f:CreateTexture(nil, "BACKGROUND")
        f.band:SetAllPoints()
        f.band:SetColorTexture(0.35, 0, 0, 0.75)
        f.line1 = f:CreateTexture(nil, "BORDER")
        f.line1:SetPoint("TOPLEFT")
        f.line1:SetPoint("TOPRIGHT")
        f.line1:SetHeight(3)
        f.line1:SetColorTexture(1, 0.2, 0.2, 1)
        f.line2 = f:CreateTexture(nil, "BORDER")
        f.line2:SetPoint("BOTTOMLEFT")
        f.line2:SetPoint("BOTTOMRIGHT")
        f.line2:SetHeight(3)
        f.line2:SetColorTexture(1, 0.2, 0.2, 1)
        f.title = f:CreateFontString(nil, "OVERLAY")
        f.title:SetFont(ns.TextFont(), 38, "OUTLINE")
        f.title:SetPoint("TOP", 0, -14)
        f.title:SetTextColor(1, 0.2, 0.2)
        f.names = f:CreateFontString(nil, "OVERLAY")
        f.names:SetFont(ns.TextFont(), 22, "OUTLINE")
        f.names:SetPoint("TOP", f.title, "BOTTOM", 0, -8)
        f.names:SetWidth(720)
        f.names:SetTextColor(1, 1, 1)
        f:SetScript("OnMouseDown", function(self) self:Hide() end)
        f:Hide()
        alertFrame = f
    end
    local lines = {}
    if #names > 0 then lines[#lines + 1] = string.format(L["In your group: %s"], ShortList(names)) end
    if #members > 0 then lines[#lines + 1] = string.format(L["Member of a blacklisted guild: %s"], ShortList(members)) end
    alertFrame:SetHeight(#lines > 1 and 146 or 110)
    alertFrame.title:SetText(string.upper(L["Blacklist"]))
    alertFrame.names:SetText(table.concat(lines, "\n"))
    alertFrame:SetAlpha(1)
    alertFrame:Show()
    alertToken = alertToken + 1
    local mine = alertToken
    C_Timer.After(HOLD, function()
        if mine == alertToken and alertFrame then alertFrame:Hide() end
    end)
end

function Blacklist.AlertFrame() return alertFrame end

-- the options page lets us know when the text changed from somewhere else (the menu of a player, an accepted share)
Blacklist.onChange = nil
local function Changed()
    if Blacklist.onChange then pcall(Blacklist.onChange) end
end

-- the names of the list in the order of the text, at most max of them
function Blacklist.NameList(max)
    Set()
    local list = {}
    for key, line in pairs(cacheSet) do list[#list + 1] = { line = line, name = cacheNames[key] } end
    table.sort(list, function(a, b) return a.line < b.line end)
    local out = {}
    for i, e in ipairs(list) do
        if max and i > max then break end
        out[#out + 1] = e.name
    end
    return out
end

-- What is offered to another player: one string for every name, in the order of the text: "Name Surname", or
-- "Name Surname=Origin" when the name has a source that is not the player himself: Origin is where it came from in the first
-- place ("D" for Discord Community Server, or the character that first listed it). The receiver always writes the sender as
-- the source and keeps this only as "via Origin": what the sender says about the origin is his word, shown as his.
function Blacklist.ShareList(max)
    Set()
    local list = {}
    for key, line in pairs(cacheSet) do list[#list + 1] = { line = line, key = key } end
    table.sort(list, function(a, b) return a.line < b.line end)
    local mine = { [(ns.me and ns.ShortName(ns.me) or "?"):lower()] = true }
    for key in pairs((ns.db and ns.db.myChars) or {}) do mine[ns.ShortName(key):lower()] = true end
    local out = {}
    for i, e in ipairs(list) do
        if max and i > max then break end
        local name, source = cacheNames[e.key], cacheSources[e.key]
        local entry = name
        if source then
            local root = source:match(".*, via (.+)$") or source              -- the first one of the chain
            if root:lower() == Blacklist.DISCORD:lower() then entry = name .. "=D"
            elseif not mine[root:lower()] then entry = name .. "=" .. root end
        end
        out[#out + 1] = entry
    end
    return out
end

-- Entries that come from outside (another player's list, see ShareList): the ones that can be used, as { name, origin }, with
-- the same rules as a line of the text. The origin has to look like a character name, or be "D".
function Blacklist.Clean(entries)
    local out, seen = {}, {}
    for _, raw in ipairs(entries or {}) do
        local nameRaw, originRaw
        if type(raw) == "string" then nameRaw, originRaw = raw:match("^([^=]*)=(.*)$"); nameRaw = nameRaw or raw end
        local name = type(nameRaw) == "string" and Trim(nameRaw) or ""
        local guild = name:match("^{([^{}=;|%c]+)}$")
        if guild then
            guild = (Trim(guild):gsub("%s+", " "))
            if guild ~= "" and #guild <= 60 then name = "{" .. guild .. "}" else guild = nil end
        end
        local valid = false
        local key
        if guild then
            key = GuildKey(guild); valid = true
        elseif name ~= "" and #name <= 60 and name:sub(1, 1) ~= "#" and name:sub(1, 1) ~= "{" and name:find("%s") and not name:find("[;|%c%-=]") then
            key = ns.FullName(name)
            valid = key and key:find("-", 1, true) and key:lower() ~= (ns.me or ""):lower()
        end
        if valid and not seen[key:lower()] then
            do
                seen[key:lower()] = true
                local origin
                if originRaw then
                    originRaw = Trim(originRaw)
                    if originRaw == "D" then origin = Blacklist.DISCORD
                    elseif originRaw ~= "" and #originRaw <= 40 and originRaw:find("%s") and not originRaw:find("[;|%c%-=,]") then
                        origin = (originRaw:gsub("%s+", " "))
                    end
                end
                out[#out + 1] = { name = (name:gsub("%s+", " ")), origin = origin }
            end
        end
    end
    return out
end

-- Adds the names that are not in the text yet. Each one gets the player who shared it as its source and, when the sender
-- said where it came from, "Sender, via Origin" ("Name Surname-Sender, via Origin"). Returns how many were added and how
-- many were already there.
function Blacklist.AddMany(entries, sender)
    ns.db.blacklist = ns.db.blacklist or { text = "" }
    local added, had, lines = 0, 0, {}
    local items = entries
    if type(entries and entries[1]) == "string" then items = Blacklist.Clean(entries) end      -- already clean: { name, origin }
    for _, item in ipairs(items or {}) do
        if Blacklist.HasEntry(item.name) then had = had + 1
        else
            added = added + 1
            local source = sender and sender ~= "" and sender or nil
            if source and item.origin and item.origin:lower() ~= source:lower() then source = source .. ", via " .. item.origin end
            lines[#lines + 1] = item.name .. (source and ("-" .. source) or "")
        end
    end
    if added == 0 then return 0, had end
    local text = ns.db.blacklist.text or ""
    local extra = table.concat(lines, "\n")
    if #text + #extra + 2 > 600000 then return 0, had end
    if text ~= "" and not text:find("\n$") then text = text .. "\n" end
    ns.db.blacklist.text = text .. extra
    Changed()
    return added, had
end

-- The sources of a text that the player has just written or pasted. A name that was already in the saved text keeps what it had
-- (it came from a share, from Discord or from himself). A new line may only say that the player himself, one of his characters,
-- or Discord Community Server put it there: a line without a source gets the player's own name, and any other source is
-- replaced by it, so that nobody can write that a list or a name comes from somebody else. Returns the new text and a list of
-- { name, from } for the sources that were replaced.
function Blacklist.Normalize(newText, oldText)
    local old = {}
    for line in string.gmatch((oldText or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do old[Trim(line)] = true end
    local me = ns.me and ns.ShortName(ns.me) or "?"
    local mine = { [me:lower()] = true }
    for key in pairs((ns.db and ns.db.myChars) or {}) do mine[ns.ShortName(key):lower()] = true end
    local out, changed = {}, {}
    for line in string.gmatch((newText or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        local t = Trim(line)
        local name, source = Split(t)
        if t == "" or old[t] or not name then
            out[#out + 1] = t
        elseif not source then
            out[#out + 1] = name .. "-" .. me
        elseif source:lower() == Blacklist.DISCORD:lower() then
            out[#out + 1] = name .. "-" .. Blacklist.DISCORD
        elseif mine[source:lower()] then
            out[#out + 1] = name .. "-" .. source
        else
            out[#out + 1] = name .. "-" .. me
            changed[#changed + 1] = { name = name, from = source }
        end
    end
    while #out > 0 and out[#out] == "" do out[#out] = nil end
    return table.concat(out, "\n"), changed
end

-- The window that explains why a source was replaced.
function Blacklist.ExplainChanged(changed)
    if type(changed) ~= "table" or #changed == 0 then return end
    local me = ns.me and ns.ShortName(ns.me) or "?"
    local shown = {}
    for i, c in ipairs(changed) do
        if i > 5 then shown[#shown + 1] = string.format(L["… and %d more"], #changed - 5); break end
        shown[#shown + 1] = string.format("%s (%s)", c.name, c.from)
    end
    StaticPopupDialogs = StaticPopupDialogs or {}
    if not StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSOURCE"] then
        StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSOURCE"] = {
            text = "%s", button1 = CLOSE or "Close",
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
    end
    local text = string.format(L["The source of %d name(s) was changed to %s."], #changed, me)
        .. "\n\n" .. string.format(L["Only your own character names or \"%s\" can be written as the source of a name, so that nobody can make a list look as if it came from somebody else. A name that comes from another player is added only when that player shares it with you."], Blacklist.DISCORD)
        .. "\n\n" .. table.concat(shown, "\n")
    pcall(StaticPopup_Show, "KARMAOFWARCRAFT_BLACKLISTSOURCE", text)
end

-- Adds a player to the text (from the menu of a player). Returns true, or false when he is already there.
function Blacklist.Add(key)
    if type(key) ~= "string" or not ns.db then return false end
    if Blacklist.Listed(key) then return false end
    ns.db.blacklist = ns.db.blacklist or { text = "" }
    local text = ns.db.blacklist.text or ""
    if text ~= "" and not text:find("\n$") then text = text .. "\n" end
    if #text + 70 > 600000 then return false end
    ns.db.blacklist.text = text .. ns.ShortName(key) .. "-" .. ns.ShortName(ns.me)
    Changed()
    return true
end

-- The name of a guild as it is written in the list, or nil when it cannot be.
local function GuildText(guild)
    if type(guild) ~= "string" then return nil end
    guild = Trim(guild):gsub("%s+", " ")
    if guild == "" or #guild > 60 or guild:find("[{}=;|%c]") then return nil end
    return guild
end

-- Adds a guild to the text (from its page). Returns true, or false when it is already there or cannot be written.
function Blacklist.AddGuild(guild)
    guild = GuildText(guild)
    if not guild or not ns.db or Blacklist.GuildListed(guild) then return false end
    ns.db.blacklist = ns.db.blacklist or { text = "" }
    local text = ns.db.blacklist.text or ""
    if text ~= "" and not text:find("\n$") then text = text .. "\n" end
    if #text + 130 > 600000 then return false end
    ns.db.blacklist.text = text .. "{" .. guild .. "}-" .. ns.ShortName(ns.me)
    Changed()
    return true
end

-- Removes a guild from the text: every line with its name. Returns how many lines were removed.
function Blacklist.RemoveGuild(guild)
    guild = GuildText(guild)
    if not guild or not Blacklist.GuildListed(guild) then return 0 end
    local want = GuildKey(guild)
    local out, removed = {}, 0
    for line in string.gmatch((ns.db.blacklist.text or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        local name = Split(line)
        if name and name:sub(1, 1) == "{" and name:lower() == want then removed = removed + 1 else out[#out + 1] = line end
    end
    if removed > 0 then
        while #out > 0 and out[#out] == "" do out[#out] = nil end
        ns.db.blacklist.text = table.concat(out, "\n")
        Changed()
    end
    return removed
end

-- Removes a player from the text: every line with his name, and with the other name he had when the match was through the
-- identifier. Returns how many lines were removed.
function Blacklist.Remove(key)
    local ok, via = Blacklist.Listed(key)
    if not ok then return 0 end
    local out, removed = {}, 0
    local drop = { [key:lower()] = true }
    if via then drop[via:lower()] = true end
    for line in string.gmatch((ns.db.blacklist.text or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        local name = Split(line)
        local k = name and name:sub(1, 1) ~= "{" and ns.FullName(name)
        if k and drop[k:lower()] then removed = removed + 1 else out[#out + 1] = line end
    end
    if removed > 0 then
        while #out > 0 and out[#out] == "" do out[#out] = nil end
        ns.db.blacklist.text = table.concat(out, "\n")
        Changed()
    end
    return removed
end

---------------------------------------------------------------- the game's ignore list
-- Option: the listed players are also put on the ignore list of the game, and taken off when they leave the list. Only the
-- names that the addon added itself are ever taken off (db.blacklist.ignored): what the player ignored by hand stays.
local MAX_IGNORE = 50                  -- places of the ignore list of the game (private constant)
local STEP = 5                         -- names per step, a short pause between the steps
local runToken = 0
Blacklist.lastRun = nil                -- { added, removed, full, skipped } of the last run, for the debug report

local function Num()
    local ok, n = pcall(function() return C_FriendList and C_FriendList.GetNumIgnores and C_FriendList.GetNumIgnores() or (GetNumIgnores and GetNumIgnores()) end)
    return ok and tonumber(n) or 0
end

local function IsIgnoredByGame(name)
    local ok, r = pcall(function()
        if C_FriendList and C_FriendList.IsIgnored then return C_FriendList.IsIgnored(name) end
        return nil
    end)
    if not ok then return nil end
    return r
end

local function GameAdd(name)
    return pcall(function()
        if C_FriendList and C_FriendList.AddIgnore then C_FriendList.AddIgnore(name) elseif AddIgnore then AddIgnore(name) else error("no api") end
    end)
end

local function GameDel(name)
    return pcall(function()
        if C_FriendList and C_FriendList.DelIgnore then C_FriendList.DelIgnore(name) elseif DelIgnore then DelIgnore(name) else error("no api") end
    end)
end

function Blacklist.IgnoreEnabled()
    local s = Store()
    return s ~= nil and s.ignoreOn == true
end

function Blacklist.IgnoredByUs()
    local s = Store()
    local n = 0
    for _ in pairs((s and s.ignored) or {}) do n = n + 1 end
    return n
end

-- Brings the ignore list of the game in line with the text. release: take off everything we added (option turned off,
-- data deleted). It works in small steps, so that the game does not refuse the names.
function Blacklist.SyncIgnore(release)
    local s = Store()
    if not s then return end
    Set()
    runToken = runToken + 1
    local token = runToken
    s.ignored = s.ignored or {}
    local wantOn = (not release) and s.ignoreOn == true
    local me = ns.me and ns.me:lower()
    local todo = {}                                              -- { "del" | "add", key, name }
    for key, name in pairs(s.ignored) do
        if not (wantOn and cacheSet[key]) then todo[#todo + 1] = { "del", key, type(name) == "string" and name or key } end
    end
    if wantOn then
        for key in pairs(cacheSet) do
            if not s.ignored[key] and key ~= me and key:sub(1, 1) ~= "{" then todo[#todo + 1] = { "add", key, cacheNames[key] or key } end
        end
    end
    table.sort(todo, function(a, b) if a[1] ~= b[1] then return a[1] == "del" end return a[2] < b[2] end)
    local run = { added = 0, removed = 0, full = 0, skipped = 0 }
    Blacklist.lastRun = run
    local i = 1
    local function Step()
        if token ~= runToken then return end                     -- a newer run took over
        local n = 0
        local before, sent = Num(), 0                            -- the game updates its count after the step, not during it
        while i <= #todo and n < STEP do
            local op, key, name = todo[i][1], todo[i][2], todo[i][3]
            i = i + 1
            n = n + 1
            if op == "del" then
                if IsIgnoredByGame(name) ~= false then GameDel(name) end
                s.ignored[key] = nil
                run.removed = run.removed + 1
            else
                if IsIgnoredByGame(name) == true then
                    run.skipped = run.skipped + 1                -- already ignored by the player: it stays his
                elseif math.max(Num(), before + sent) >= MAX_IGNORE then
                    run.full = run.full + 1
                elseif GameAdd(name) then
                    sent = sent + 1
                    s.ignored[key] = name
                    run.added = run.added + 1
                else
                    run.skipped = run.skipped + 1
                end
            end
        end
        if i <= #todo then
            C_Timer.After(0.6, Step)
        elseif run.added + run.removed + run.full > 0 then
            ns.Print(string.format(L["Blacklist: %d added to your ignore list, %d removed."], run.added, run.removed))
            if run.full > 0 then
                ns.Print(string.format(L["Your ignore list is full: %d names of the blacklist were not added."], run.full))
            end
        end
    end
    Step()
end

ns.RegisterModule({
    OnLogin = function()
        C_Timer.After(6, function() if Blacklist.IgnoreEnabled() or Blacklist.IgnoredByUs() > 0 then Blacklist.SyncIgnore() end end)
    end,
})
