-- Karma of Warcraft - Core: data, utilities, module lifecycle
-- Data layout (designed for future sharing between users):
-- db.votes[target][reviewer] = { cat = "id", note = "", t = timestamp }
-- The score is NOT stored: it is computed as BASE_KARMA + the sum of the
-- category weights of all votes, so changing the scale below applies
-- retroactively to every existing vote.
-- db.lastRated[target] = timestamp of the last NEW rating given to that player
-- (anti-spam window, see REVIEW_COOLDOWN).
-- db.profiles[target] = last known class/level/guild (cached when a unit is available).
-- db.gvotes[guildKey][reviewer] = same layout for guild reports; guildKey = "Guild Name#ruleset".
-- db.account = random secret of this account (never sent); db.myChars[name] = true for every
-- character of this account that logged in with the addon (SavedVariables are account-wide).
-- Every target (player or guild) has two scores: the total, and one that leaves out
-- the reports written by members of the same guild (for a guild: by its own members).

local ADDON, ns = ...
local L = ns.L
ns.name = ADDON
ns.PREFIX = "|cff33ccff[Karma]|r "
ns.issecret = issecretvalue or function() return false end
do
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    ns.version = (meta and meta(ADDON, "Version")) or "?"
end

---------------------------------------------------------------- karma scale
-- Every player without data starts at BASE_KARMA. Each vote adds its
-- category weight. Negative weights are larger than positive ones on
-- purpose: trust is slower to earn than to lose.
ns.BASE_KARMA = 1000
ns.MIN_KARMA = 0
-- Hardcoded rules: only characters of this level (or higher) can leave reports, and only about players whose level
-- is within LEVEL_RANGE levels of theirs (as it was when they met). The first dungeons open at 15.
-- Deliberately private locals: not in the shared namespace, not in the saved
-- variables, not changeable by any setting or command.
local MIN_REVIEWER_LEVEL = 15
local LEVEL_RANGE = 10
ns.REVIEW_COOLDOWN = 3600   -- seconds: one new rating per target per hour
ns.NOTE_MAX_CHARS = 190      -- the longest note: a report carries the first NOTE_SHORT characters, the rest follows in a second message
ns.NOTE_SHORT = 50           -- characters of the note inside the report message (what older versions show)
ns.DEFAULT_THRESHOLD = 960   -- warn at or below this value (one toxic/ninja/scam vote is enough)
ns.THRESHOLD_MIN, ns.THRESHOLD_MAX = ns.MIN_KARMA, ns.BASE_KARMA

-- Reports lose weight with age (months are counted as 30 days). The same table is used by everybody, so
-- scores agree between users. Reports older than the last step no longer count at all.
ns.DECAY = {
    { days =  90, weight = 1 },      -- up to 3 months: full value
    { days = 180, weight = 0.5 },    -- 3 to 6 months: half
    { days = 365, weight = 0.25 },   -- 6 to 12 months: a quarter
}
ns.DECAY_END = ns.DECAY[#ns.DECAY].days * 86400
local PRUNE_AFTER = ns.DECAY_END + 30 * 86400   -- expired reports are kept a little longer, then deleted

-- 1, 0.5, 0.25 or 0 for a report last written at time t
function ns.AgeWeight(t, now)
    local age = (now or time()) - (t or 0)
    if age < 0 then age = 0 end
    for _, step in ipairs(ns.DECAY) do
        if age <= step.days * 86400 then return step.weight end
    end
    return 0
end

-- Hardcoded rule, like the level limit: you can only start a new report about somebody you have actually
-- been in a group with, recently. At least MIN_SHARED_SECS together (not a layer swap or a quick invite), or a completed trade.
-- Private constant, no setting, no command.
local PLAY_WINDOW = 14 * 86400      -- seconds: how long after playing together you can still rate
local MIN_SHARED_SECS = 30          -- seconds together before it counts as playing together (a layer swap, a quick
                                    -- invite or a player who leaves at once does not); private, not a setting
function ns.PlayRules()             -- read-only, for messages: days
    return PLAY_WINDOW / 86400
end

-- Warning threshold typed by the player: a whole number inside the valid range, else nil
function ns.ParseThreshold(text)
    if type(text) ~= "string" then return nil end
    text = text:match("^%s*(.-)%s*$")
    if not text:match("^%d+$") or #text > 5 then return nil end
    local n = tonumber(text)
    if n < ns.THRESHOLD_MIN or n > ns.THRESHOLD_MAX then return nil end
    return n
end

ns.CATEGORIES = {
    -- positive
    { id = "helpful",  weight =   10, key = "Helpful" },
    { id = "skilled",  weight =   10, key = "Skilled player" },
    { id = "reliable", weight =   15, key = "Reliable" },
    { id = "teamplayer", weight = 10, key = "Team player" },
    -- negative, from mildest to most severe (four and four: the two sides offer the same number of choices)
    { id = "mechanics", weight = -20, key = "Ignores mechanics" },
    { id = "leaver",   weight =  -25, key = "AFK / leaves the group" },
    { id = "toxic",    weight =  -40, key = "Toxic / abusive" },
    { id = "scam",     weight = -100, key = "Ninja looting / scam" },
}
-- Guild categories: same scale and same weights logic as players.
ns.GUILD_CATEGORIES = {
    -- positive
    { id = "g_org",    weight =   15, key = "Well organized" },
    { id = "g_friend", weight =   10, key = "Friendly and welcoming" },
    { id = "g_fair",   weight =   10, key = "Fair loot rules" },
    { id = "g_help",   weight =   10, key = "Helps new players" },
    -- negative, from mildest to most severe
    { id = "g_drama",  weight =  -15, key = "Constant drama" },
    { id = "g_toxic",  weight =  -40, key = "Toxic community" },
    { id = "g_leader", weight =  -40, key = "Abusive leadership" },
    { id = "g_scam",   weight = -100, key = "Scam / unfair loot rules" },
}
ns.CAT_BY_ID = {}
-- the label follows the active language (it is looked up each time, not stored)
local CatMeta = { __index = function(t, k) if k == "label" then return L[t.key] end end }
for _, c in ipairs(ns.CATEGORIES) do c.scope = "player"; ns.CAT_BY_ID[c.id] = c; setmetatable(c, CatMeta) end
for _, c in ipairs(ns.GUILD_CATEGORIES) do c.scope = "guild"; ns.CAT_BY_ID[c.id] = c; setmetatable(c, CatMeta) end
-- Categories that were merged into another one (0.41.0): the old ids are still read, from the saved data and from the
-- other users, and mean the merged category. Only the ids of ns.CATEGORIES are written and sent.
ns.CAT_ALIAS = { afk = "leaver", ninja = "scam", g_loot = "g_scam" }
for old, new in pairs(ns.CAT_ALIAS) do ns.CAT_BY_ID[old] = ns.CAT_BY_ID[new] end

---------------------------------------------------------------- utilities
function ns.Print(msg) print(ns.PREFIX .. msg) end

-- On Forever a character is "Name Surname" and that pair is unique in the whole game. The key uses a dash:
-- "Name-Surname". The same dash form is used for the realm part on clients that have realms.
function ns.FullName(name, realm)
    if not name then return nil end
    name = (name:gsub("^%s+", "")):gsub("%s+$", "")
    if name:find("%s") then return (name:gsub("%s+", "-")) end            -- "Name Surname" is already complete
    if not realm or realm == "" then realm = GetNormalizedRealmName() end
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

-- Ruleset of the logged-in character. Forever has no realms: every character
-- lives in exactly one ruleset and rulesets are completely separate worlds.
-- Character full names are unique across all rulesets, so players need no
-- ruleset in their key; guild names are only unique inside a ruleset.
-- Codes: normal, pvp, rp, rppvp, hc. Returns "unknown" if the API is not there.
function ns.Ruleset()
    if ns.ruleset then return ns.ruleset end
    local ok, result = pcall(function()
        local rules, E = C_GameRules, Enum and Enum.GameRule
        if not (rules and rules.IsGameRuleActive and E) then return nil end
        local function on(rule) return rule ~= nil and rules.IsGameRuleActive(rule) end
        if on(E.HardcoreRuleset) then return "hc" end
        local pvp, rp = on(E.PvPRuleset), on(E.RPRuleset)
        if pvp and rp then return "rppvp" end
        if pvp then return "pvp" end
        if rp then return "rp" end
        return "normal"
    end)
    if ok and result then ns.ruleset = result; return result end
    return "unknown"           -- not cached: tried again next time
end

-- Unique guild identifier: "Guild Name#ruleset". The ruleset is the one of the
-- player who saw the guild (you can only meet players of your own ruleset).
function ns.GuildKey(name, ruleset)
    if type(name) ~= "string" or name == "" then return nil end
    return name .. "#" .. (ruleset or ns.Ruleset())
end

-- The game gives the name "Unknown" (in the client's language) for a unit whose data has not arrived yet: it is not a name.
function ns.IsPlaceholderName(n)
    if type(n) ~= "string" then return false end
    local l = n:lower()
    if l == "unknown" then return true end
    for _, g in ipairs({ UNKNOWNOBJECT, UNKNOWNBEING }) do
        if type(g) == "string" and g ~= "" and l == g:lower() then return true end
    end
    return false
end

function ns.UnitKey(unit)
    if not unit or not UnitIsPlayer(unit) then return nil end
    local n, r = UnitFullName(unit)
    if ns.issecret(n) or ns.issecret(r) then return nil end
    if ns.IsPlaceholderName(n) then return nil end
    if (not r or r == "") and GetUnitName then            -- the surname may only be in the full unit name
        local full = GetUnitName(unit, true)
        if type(full) == "string" and not ns.issecret(full) and full:find("[%s%-]") then return ns.FullName(full) end
    end
    return ns.FullName(n, r)
end

local function Capitalize(s)
    local b = s:byte(1)
    if b and b < 128 then return s:sub(1, 1):upper() .. s:sub(2):lower() end
    return s
end

function ns.ParseName(input)
    if not input or input:match("^%s*$") then return nil end
    input = input:gsub("^%s+", ""):gsub("%s+$", "")
    if not input:find("-", 1, true) then input = input:gsub("%s+", "-", 1) end   -- "Name Surname" typed with a space
    local name, realm = strsplit("-", input, 2)
    if realm and realm:find("%s") then realm = realm:gsub("%s", "") end
    return ns.FullName(Capitalize(name), realm and Capitalize(realm) or nil)
end

-- A guild key looks like "Guild Name#ruleset"; player names never contain "#".
function ns.IsGuildKey(key)
    return type(key) == "string" and key:find("#", 1, true) ~= nil
end
function ns.GuildName(key) return key:match("^(.*)#[^#]*$") end
function ns.GuildRuleset(key) return key:match("#([^#]*)$") end

-- Random secret that identifies this account to itself. It is never sent: only
-- per-target hashes of it are (see AccountToken).
function ns.RandomSecret()
    local parts = {}
    for i = 1, 8 do parts[i] = string.format("%04x", math.random(0, 65535)) end
    return table.concat(parts) .. string.format("%x%x", time(), math.floor((GetTime() or 0) * 1000))
end

-- Account token for ONE target: first 8 hex characters of SHA-256(secret|target).
-- Two reports about the same target with the same token come from the same account;
-- tokens about different targets can't be linked without the secret. "" if SHA-256 is unavailable.
local tokenCache = {}
function ns.AccountToken(target)
    if not (ns.db and ns.db.account and target and ns.SHA256) then return "" end
    local cached = tokenCache[target]
    if cached and cached.secret == ns.db.account then return cached.token end
    local h = ns.SHA256(ns.db.account .. "|" .. target)
    local token = h and h:sub(1, 8) or ""
    tokenCache[target] = { secret = ns.db.account, token = token }      -- hashing is slowish: do it once per target
    return token
end

-- Another character of THIS account that already reported `key` (name) or nil.
function ns.AltReporter(key)
    local t = ns.Store(key)[key]
    if not t then return nil end
    local token = ns.AccountToken(key)
    for reviewer, v in pairs(t) do
        if reviewer ~= ns.me and (ns.db.myChars[reviewer] or (token ~= "" and v.a == token)) then
            return reviewer
        end
    end
    return nil
end

-- Where the reports about this target live.
function ns.Store(key)
    return ns.IsGuildKey(key) and ns.db.gvotes or ns.db.votes
end

function ns.ShortName(key)
    if ns.IsGuildKey(key) then return ns.GuildName(key) end
    local name, rest = strsplit("-", key, 2)
    if rest and rest ~= "" then return name .. " " .. rest end              -- "Name Surname" as the game shows it
    return name
end

-- Guild name of a unit, or nil.
function ns.UnitGuild(unit)
    local ok, g = pcall(GetGuildInfo, unit)
    if ok and g and not ns.issecret(g) and type(g) == "string" and g ~= "" then return g end
    return nil
end

-- Episodes. Reports about the same target and the same category, written within EPISODE_WINDOW of the first one of
-- the group, are one event seen by several people (a raid that saw a ninja loot): the event counts once, plus
-- EPISODE_BONUS for every other witness, up to EPISODE_MAX times its weight. Events on different days add up in full,
-- so repeating a behaviour keeps costing points and nobody is zeroed by a single evening. Private constants, like the
-- level rules: the same for everybody, not in the saved variables, not changeable by a setting or a command.
local EPISODE_WINDOW = 86400   -- seconds from the first report of the episode
local EPISODE_BONUS = 0.25
local EPISODE_MAX = 2

local function ByTime(a, b)
    if a.t ~= b.t then return a.t < b.t end
    return a.reviewer < b.reviewer              -- the same order on every computer
end

-- list: { reviewer, vote, c = category, t = time, w = age weight }. Sets share on each one: the part of the value
-- of its episode that belongs to it (the shares of an episode add up to its value; expired reports have none).
local function AssignShares(list)
    local groups
    for _, e in ipairs(list) do
        e.share = 0
        if e.w > 0 and not e.skip then
            groups = groups or {}
            local g = groups[e.c]
            if not g then g = {}; groups[e.c] = g end
            g[#g + 1] = e
        end
    end
    if not groups then return end
    for c, g in pairs(groups) do
        if #g > 1 then table.sort(g, ByTime) end
        local i = 1
        while i <= #g do
            local first, j, best = g[i].t, i, g[i].w
            while g[j + 1] and g[j + 1].t - first <= EPISODE_WINDOW do
                j = j + 1
                if g[j].w > best then best = g[j].w end
            end
            local n = j - i + 1
            local value = c.weight * best * math.min(EPISODE_MAX, 1 + EPISODE_BONUS * (n - 1)) / n
            for k = i, j do g[k].share = value end
            i = j + 1
        end
    end
end

-- The hash of the target's guild, worked out once per target: nil means "use what the reviewer saw" (vote.tg).
local function TargetGuildHash(key)
    if ns.IsGuildKey(key) then return ns.GuildHash(ns.GuildName(key), ns.GuildRuleset(key)) end
    local p = ns.db.profiles[key]
    if p and p.guild then return ns.GuildHash(p.guild) end
    return nil
end

local function SameGuild(th, vote)
    local g = vote.g
    if not g or g == "" then return false end
    if th then return th == g end
    return vote.tg == g
end

-- The reports of a target with their shares. keepExpired: also the ones that no longer count.
-- A guild cannot raise its own karma: the positive reports of its members are listed but do not count (the negative
-- ones do: a member is often the best witness of a bad guild). skip marks them; players are not affected.
local function Entries(key, now, keepExpired, th, isGuild)
    local out = {}
    for reviewer, vote in pairs(ns.Store(key)[key] or {}) do
        local c = ns.CAT_BY_ID[vote.cat]
        -- the reviewers you ignore do not count and are not listed (yours always do)
        if c and not (reviewer ~= ns.me and ns.IsIgnored and ns.IsIgnored(reviewer)) then
            local w = ns.AgeWeight(vote.t or vote.c, now)
            if w > 0 or keepExpired then
                out[#out + 1] = { reviewer = reviewer, vote = vote, c = c, w = w, t = vote.c or vote.t or 0,
                                  skip = isGuild and c.weight > 0 and SameGuild(th, vote) or nil }
            end
        end
    end
    AssignShares(out)
    return out
end

-- Returns: karma, number of reports, most impactful category id,
-- number of reports written by members of the same guild, and the karma that
-- leaves those reports out (equal to the first value when there are none).
function ns.GetScore(key)
    local t = ns.Store(key)[key]
    if not t then return ns.BASE_KARMA, 0, nil, 0, ns.BASE_KARMA end
    local total, outside, count, same, cats = 0, 0, 0, 0, {}
    local th, isGuild = TargetGuildHash(key), ns.IsGuildKey(key)
    for _, e in ipairs(Entries(key, time(), false, th, isGuild)) do
        if not e.skip then
            local value = e.share
            total = total + value
            count = count + 1
            if SameGuild(th, e.vote) then
                same = same + 1
            else
                outside = outside + value
            end
            local id = e.c.id
            cats[id] = (cats[id] or 0) + value
        end
    end
    local top, topn
    for id, w in pairs(cats) do
        if not topn or math.abs(w) > topn or (math.abs(w) == topn and id < top) then top, topn = id, math.abs(w) end
    end
    local function Clamp(x) return math.max(ns.MIN_KARMA, math.floor((ns.BASE_KARMA + x) * 100 + 0.5) / 100) end
    return Clamp(total), count, top, same, Clamp(outside)
end

-- Up to two decimals, no trailing zeros: 1000, 996.25, 1003.5. signed = always show + or -.
function ns.FormatNumber(x, signed)
    local s = string.format("%.2f", x)
    s = (s:gsub("(%..-)0+$", "%1"))
    s = (s:gsub("%.$", ""))
    if s == "-0" then s = "0" end
    if signed and x > 0 then s = "+" .. s end
    return s
end

-- A score based on fewer reports than this is shown with a "low confidence" warning.
ns.FEW_REPORTS = 3
function ns.LowConfidence(count) return count ~= nil and count > 0 and count < ns.FEW_REPORTS end

-- Small icon in front of a score, so that good and bad do not depend on colour alone:
-- a tick above the starting karma, a cross below it, nothing at exactly the starting karma.
-- Can be switched off in the options.
local TICK_ICON = "Interface\\Buttons\\UI-CheckBox-Check"
local CROSS_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
function ns.ScoreMark(score, size)
    if ns.db and ns.db.settings.marks == false then return "" end
    size = size or 12
    if score > ns.BASE_KARMA then return "|T" .. TICK_ICON .. ":" .. size .. "|t" end
    if score < ns.BASE_KARMA then return "|T" .. CROSS_ICON .. ":" .. size .. "|t" end
    return ""
end

-- size: icon size; count: number of reports (a score from very few reports is drawn in paler colours)
-- Path of the mark texture for a score ("" for none): for large numbers the mark is drawn as a separate texture,
-- because an icon inside a big text is scaled and pushes the line around.
function ns.ScoreMarkPath(score)
    if ns.db and ns.db.settings.marks == false then return nil end
    if score > ns.BASE_KARMA then return TICK_ICON end
    if score < ns.BASE_KARMA then return CROSS_ICON end
    return nil
end

---------------------------------------------------------------- word scale (experimental, optional)
-- The score does not change; with the option on, a word is shown next to the number. "Average" is a wide band so that
-- one AFK report does not turn it into "Doubtful". Colours: a pale variant is used for few reports.
local BANDS = {
    { min = 1100, color = "3dff3d", pale = "7fbf7f" },   -- Exemplary
    { min = 1040, color = "5fe05f", pale = "86b886" },   -- Trusted
    { min = 1020, color = "9fe09f", pale = "99b899" },   -- Good
    { min =  980, color = "c8c8c8", pale = "a0a0a0" },   -- Average
    { min =  950, color = "ffd24a", pale = "c4ac5c" },   -- Doubtful
    { min =  880, color = "ff9a3c", pale = "c4905a" },   -- Risky
    { min = -1e9, color = "ff4a4a", pale = "c27070" },   -- Avoid
}
local function BandLabel(i)
    if i == 1 then return L["Exemplary"] elseif i == 2 then return L["Trusted"] elseif i == 3 then return L["Good"]
    elseif i == 4 then return L["Average"] elseif i == 5 then return L["Doubtful"] elseif i == 6 then return L["Risky"] end
    return L["Avoid"]
end

function ns.WordScaleOn() return ns.db ~= nil and ns.db.settings.wordScale == true end

-- index, label, color, pale color of the band of a score
function ns.ScoreBand(score)
    for i, b in ipairs(BANDS) do
        if score >= b.min then return i, BandLabel(i), b.color, b.pale end
    end
end

local function IsUnknown(score, count)
    return count == 0 or (count == nil and score == ns.BASE_KARMA)
end

-- The word alone, coloured ("Unknown" in grey when nobody reported the player yet)
function ns.ScoreWord(score, count)
    if IsUnknown(score, count) then return "|cff9a9a9a" .. L["Unknown"] .. "|r" end
    local _, label, color, pale = ns.ScoreBand(score)
    return "|cff" .. (ns.LowConfidence(count) and pale or color) .. label .. "|r"
end

-- Placeholder for "nobody has reported this player": a grey dash, or "Unknown" with the word scale on
function ns.NoKarma()
    if ns.WordScaleOn() then return "|cff9a9a9a" .. L["Unknown"] .. "|r" end
    return "|cff808080-|r"
end

-- nomark: leave the mark out (the caller draws it); numeric: always the plain number, even with the word scale on
function ns.ColorScore(score, size, count, nomark, numeric)
    local text = ns.FormatNumber(score)
    local pale = ns.LowConfidence(count)
    local mark = nomark and "" or ns.ScoreMark(score, size)
    if mark ~= "" then mark = mark .. " " end
    if not numeric and ns.WordScaleOn() then
        if IsUnknown(score, count) then return ns.ScoreWord(score, count) end
        return mark .. ns.ScoreWord(score, count) .. " |cff9a9a9a" .. text .. "|r"
    end
    if score > ns.BASE_KARMA then return mark .. (pale and "|cff6fae6f" or "|cff33ff33") .. text .. "|r" end
    if score < ns.BASE_KARMA then return mark .. (pale and "|cffc27070" or "|cffff3333") .. text .. "|r" end
    return "|cffaaaaaa" .. text .. "|r"
end

function ns.Votes(count)
    if count == 1 then return L["1 report"] end
    return string.format(L["%d reports"], count)
end

function ns.Players(count)
    if count == 1 then return L["1 player"] end
    return string.format(L["%d players"], count)
end

function ns.TopLabel(top)
    local c = top and ns.CAT_BY_ID[top]
    return c and c.label or nil
end

-- "925 (3 reports, 1 from same guild) | 950 without same guild - Ninja looting"
function ns.Summary(score, count, top, same, outside, isGuild)
    local votes = ns.Votes(count)
    if ns.LowConfidence(count) then votes = votes .. ", " .. L["low confidence"] end
    if same and same > 0 then
        votes = votes .. ", " .. string.format(isGuild and L["%d from members"] or L["%d from same guild"], same)
    end
    local s = ns.ColorScore(score, nil, count) .. " (" .. votes .. ")"
    if same and same > 0 and outside then
        s = s .. " | " .. string.format(isGuild and L["%s without members"] or L["%s without same guild"],
            ns.ColorScore(outside))
    end
    local label = ns.TopLabel(top)
    if label then s = s .. " - " .. label end
    return s
end

-- The karma of a player or guild for the tooltip, in two short lines instead of one long one:
--   words:   [word of the scale - ] most reported category      (nil when there is nothing to say)
--   numbers: "tick 1010 | 1000 without guild"                    (the second number only with reports from the same guild)
-- The word of the scale (only with the word scale on) moves up here, so the numbers stay the plain numbers.
function ns.TooltipKarma(score, count, top, same, outside, isGuild)
    local numbers = ns.ColorScore(score, nil, count, false, true)
    if same and same > 0 and outside then
        numbers = numbers .. " | " .. string.format(isGuild and L["%s without members"] or L["%s without guild"],
            ns.ColorScore(outside, nil, nil, true, true))
    end
    local parts = {}
    if ns.WordScaleOn() then parts[#parts + 1] = ns.ScoreWord(score, count) end
    local label = ns.TopLabel(top)
    if label then parts[#parts + 1] = label end
    return (#parts > 0) and table.concat(parts, " - ") or nil, numbers
end

-- Guild names are never sent, only a short hash: enough to tell "same guild"
-- without spending bytes. Compared case-insensitively.
local hashCache, hashCacheSize = {}, 0
function ns.GuildHash(name, ruleset)
    local gk = ns.GuildKey(name, ruleset)      -- hashes "name#ruleset", not just the name
    if not gk then return "" end
    local hit = hashCache[gk]                  -- the same few guilds come back all the time
    if hit then return hit end
    local lname = gk:lower()
    local h = 5381
    -- modulus keeps it to 31 bits: safe for %x on every platform
    for i = 1, #lname do h = (h * 33 + lname:byte(i)) % 2147483647 end
    hit = string.format("%08x", h)
    if hashCacheSize >= 500 then hashCache, hashCacheSize = {}, 0 end
    hashCache[gk] = hit
    hashCacheSize = hashCacheSize + 1
    return hit
end

-- Was this report written by someone from the target's guild?
-- (for a guild: by one of its own members). The score is computed both ways.
-- For players it prefers what WE know about the target's guild, then what the reviewer saw.
function ns.IsSameGuild(target, vote)
    return SameGuild(TargetGuildHash(target), vote)
end

-- Notes are shared with other users: plain text only, no separators, no chat
-- escape sequences, at most maxChars (default NOTE_MAX_CHARS) characters (UTF-8 aware) and,
-- optionally, maxBytes bytes.
function ns.CleanNote(s, maxBytes, maxChars)
    if type(s) ~= "string" then return "" end
    s = s:gsub("|", "")
    s = s:gsub("[%c;]", " ")
    s = s:gsub("^%s+", "")
    local out, n, bytes = {}, 0, 0
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if n >= (maxChars or ns.NOTE_MAX_CHARS) or (maxBytes and bytes + #ch > maxBytes) then break end
        out[#out + 1] = ch
        n, bytes = n + 1, bytes + #ch
    end
    s = table.concat(out)
    s = s:gsub("%s+$", "")
    return s
end

-- List of reports received by a player or guild, newest first.
-- { cat = category, t = timestamp, note = string|nil, mine = boolean, same = boolean,
--   weight = age weight (0 = expired), share = points this report contributes (the shares add up to the total),
--   skip = a positive report of a member of the guild: listed, not counted }
function ns.GetVotes(key)
    local out = {}
    local th = TargetGuildHash(key)
    for _, e in ipairs(Entries(key, time(), true, th, ns.IsGuildKey(key))) do
        out[#out + 1] = {
            cat = e.c, t = e.vote.t or 0, note = e.vote.note, weight = e.w, share = e.share, skip = e.skip,
            mine = ns.IsMyName(e.reviewer), same = SameGuild(th, e.vote),
            reviewer = e.reviewer,
        }
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

function ns.TimeAgo(t)
    local d = time() - t
    if d < 60 then return L["just now"] end
    if d < 3600 then return string.format(L["%d min ago"], math.floor(d / 60)) end
    if d < 86400 then return string.format(L["%d h ago"], math.floor(d / 3600)) end
    if d < 2592000 then return string.format(L["%d d ago"], math.floor(d / 86400)) end
    return string.format(L["%d mo ago"], math.floor(d / 2592000))
end

-- Remember class/level/guild of a player while we have a unit token for them.
function ns.CacheProfile(key, unit)
    if not key or not unit then return end
    pcall(function()
        if ns.UnitKey(unit) ~= key then return end
        if ns.Guids then pcall(ns.Guids.Seen, key, unit) end           -- same character under another name?
        local className, classFile = UnitClass(unit)
        local level = UnitLevel(unit)
        local guild = GetGuildInfo(unit)
        if ns.issecret(className) or ns.issecret(classFile) or ns.issecret(level) or ns.issecret(guild) then return end
        local old = ns.db.profiles[key] or {}
        ns.db.profiles[key] = {
            class = classFile or old.class,
            className = className or old.className,
            level = (level and level > 0) and level or old.level,
            guild = guild or false,
            t = time(),
        }
    end)
end

-- A player "exists" in the database once somebody has reported them
-- (you always exist for yourself). Accepts "Name" or "Name-Surname" (or "Name Surname"), ignores case.
-- Several realms for the same name: your realm first, then the most reported.
function ns.FindPlayer(input)
    if not input then return nil end
    input = (input:gsub("^%s+", "")):gsub("%s+$", "")
    if input == "" then return nil end
    if not input:find("-", 1, true) then input = input:gsub("%s+", "-", 1) end
    local name, realm = strsplit("-", input, 2)
    name = name:lower()
    realm = (realm and realm ~= "") and (realm:gsub("%s", ""):lower()) or nil
    local myRealm = (GetNormalizedRealmName() or ""):lower()

    local best, bestCount, bestOwn
    local function Consider(key, count)
        local kn, kr = strsplit("-", key, 2)
        if kn:lower() ~= name then return end
        if not count then count = select(2, ns.GetScore(key)) end     -- only for the names that match
        kr = (kr or ""):lower()
        if realm and kr ~= realm then return end
        local own = (kr == myRealm)
        if not best or (own and not bestOwn) or (own == bestOwn and count > bestCount) then
            best, bestCount, bestOwn = key, count, own
        end
    end
    if ns.me then Consider(ns.me, math.huge) end
    for key in pairs(ns.db.votes) do Consider(key) end
    return best
end

-- All the players that match a search: "Name" lists every character with that name (and names that start with it),
-- "Name Surname" narrows it to that surname (or the start of it). Best first: exact name, then most reported.
-- Returns a list of { key, count, score } and whether the text had a surname.
function ns.SearchPlayers(input)
    local out = {}
    if type(input) ~= "string" then return out, false end
    input = (input:gsub("^%s+", "")):gsub("%s+$", "")
    if input == "" then return out, false end
    local name, surname = strsplit("-", (input:gsub("%s+", "-", 1)), 2)
    name = name:lower()
    surname = (surname and surname ~= "") and surname:gsub("%s", ""):lower() or nil
    local seen = {}
    local function Consider(key)
        if seen[key] then return end
        local kn, ks = strsplit("-", key, 2)
        kn, ks = kn:lower(), (ks or ""):lower()
        if kn:sub(1, #name) ~= name then return end
        if surname and ks:sub(1, #surname) ~= surname then return end
        seen[key] = true
        local score, count = ns.GetScore(key)
        out[#out + 1] = { key = key, count = count, score = score, exact = (kn == name and (not surname or ks == surname)) }
    end
    if ns.me then Consider(ns.me) end
    for key in pairs(ns.db.votes) do Consider(key) end
    table.sort(out, function(a, b)
        if a.exact ~= b.exact then return a.exact end
        if a.count ~= b.count then return a.count > b.count end
        return a.key < b.key
    end)
    return out, surname ~= nil
end

-- Guilds exist in the database once somebody has reported them; your own guild always does.
-- Only guilds of YOUR ruleset are searched (rulesets are separate worlds).
function ns.FindGuild(input)
    if type(input) ~= "string" then return nil end
    input = (input:gsub("^%s+", "")):gsub("%s+$", "")
    if input == "" then return nil end
    local want, rs = input:lower(), ns.Ruleset()
    local best, bestCount
    local function Consider(key, count)
        if ns.GuildRuleset(key) ~= rs then return end
        if (ns.GuildName(key) or ""):lower() ~= want then return end
        if not count then count = select(2, ns.GetScore(key)) end     -- only for the names that match
        if not best or count > bestCount then best, bestCount = key, count end
    end
    local mine = ns.UnitGuild("player")
    if mine then Consider(ns.GuildKey(mine), math.huge) end
    for key in pairs(ns.db.gvotes) do Consider(key) end
    return best
end

-- Read-only access, for messages and lists.
function ns.MinSharedSecs() return MIN_SHARED_SECS end

-- Entry of ns.db.played for a player if you were in a group with them recently (and long enough), else nil.
function ns.PlayedEntry(key)
    local e = ns.db.played and ns.db.played[key]
    if e and (e.t or 0) >= time() - PLAY_WINDOW
        and ((e.secs or 0) >= MIN_SHARED_SECS or ns.HasRecentTrade(e)) then return e end
    return nil
end

-- A completed trade (Trade.lua) also counts as having met somebody, for the same number of days.
function ns.HasRecentTrade(e)
    return e ~= nil and type(e.trade) == "number" and e.trade >= time() - PLAY_WINDOW
end

-- May you START a report about this target (player key or guild key)?
-- Guild: you belong to it now, or you have played with one of its members.
function ns.HavePlayedWith(key)
    if not ns.IsGuildKey(key) then return ns.PlayedEntry(key) ~= nil end
    local want = (ns.GuildName(key) or ""):lower()
    local mine = ns.UnitGuild("player")
    if mine and mine:lower() == want then return true end
    for k, e in pairs(ns.db.played or {}) do
        if e.guild and e.guild:lower() == want and ns.PlayedEntry(k) then return true end
    end
    return false
end

function ns.CanReview()
    return (UnitLevel("player") or 0) >= MIN_REVIEWER_LEVEL
end

-- Read-only access, for messages only.
function ns.MinReviewerLevel()
    return MIN_REVIEWER_LEVEL
end
function ns.LevelRange()
    return LEVEL_RANGE
end

-- Do these two levels allow a report? (the reviewer's level and the target's level when they met)
function ns.LevelsMatch(mine, theirs)
    return type(mine) == "number" and type(theirs) == "number" and mine > 0 and theirs > 0
        and math.abs(mine - theirs) <= LEVEL_RANGE
end

-- Level of a player as we saw it when we met (group or trade); older entries fall back to the cached profile.
function ns.TargetLevel(key)
    local e = ns.db.played and ns.db.played[key]
    local lvl = e and e.lvl
    if type(lvl) ~= "number" then
        local prof = ns.db.profiles and ns.db.profiles[key]
        lvl = prof and prof.level
    end
    return type(lvl) == "number" and lvl > 0 and lvl or nil
end

-- May you rate this PLAYER given the level difference? true, or false + "unknown" / "range". Guilds have no level.
function ns.LevelInRange(key)
    if ns.IsGuildKey(key) then return true end
    local theirs = ns.TargetLevel(key)
    if not theirs then return false, "unknown" end
    if not ns.LevelsMatch(UnitLevel("player"), theirs) then return false, "range" end
    return true
end

---------------------------------------------------------------- anti-spam
-- Rules (per reviewer/target pair):
--  * A new rating starts a window of REVIEW_COOLDOWN seconds.
--  * During the window the existing rating can only be edited or removed;
--    editing does NOT extend the window, and a new rating can't be created
--    (not even after removing it) until the window ends.
--  * After the window, rating again replaces the old rating and starts a new window.

-- Seconds left in the window for this target (0 = no active window).
function ns.CooldownRemaining(key)
    local last = ns.db.lastRated[key]
    if not last then return 0 end
    local elapsed = time() - last
    if elapsed < 0 or elapsed >= ns.REVIEW_COOLDOWN then return 0 end
    return ns.REVIEW_COOLDOWN - elapsed
end

function ns.FormatDuration(seconds)
    return string.format(L["%d min"], math.max(1, math.ceil(seconds / 60)))
end

-- "3 d" (days) for how long ago something was
function ns.FormatDays(seconds)
    return string.format(L["%d d"], math.max(1, math.floor(seconds / 86400)))
end

-- Text for a refused SaveVote (reason, remaining as returned by it)
function ns.SaveErrorText(key, reason, remaining)
    if reason == "level" then return string.format(L["Only level %d characters can leave reports."], ns.MinReviewerLevel())
    elseif reason == "cooldown" then
        return string.format(L["You rated %s recently. You can rate them again in %s."], ns.ShortName(key), ns.FormatDuration(remaining))
    elseif reason == "noplay" then
        return string.format(L["You can only rate players you spent at least %d seconds with in a group, or traded with, in the last %d days."], ns.MinSharedSecs(), (ns.PlayRules()))
    elseif reason == "range" then return string.format(L["You can only rate players within %d levels of your own."], ns.LevelRange())
    elseif reason == "unknown" then return L["Their level is not known, so they can't be rated."]
    elseif reason == "alt" then return string.format(L["Your character %s already reported %s."], ns.ShortName(remaining), ns.ShortName(key))
    elseif reason == "self" then return L["That is one of your characters."] end
    return L["This report could not be saved."]
end

-- Returns "created" or "edited" on success.
-- Blocked: nil, "level" (reviewer too low), nil, "cooldown", secondsRemaining, nil, "alt", otherCharacter,
-- or nil, "noplay" (you haven't played with them recently), or nil, "range" / "unknown" (their level).
-- Works for players and guilds (key = guild key); the category must match the kind.
function ns.SaveVote(key, catId, note)
    local cat = ns.CAT_BY_ID[catId]
    if not cat then return nil, "invalid" end
    local guild = ns.IsGuildKey(key)
    if cat.scope ~= (guild and "guild" or "player") then return nil, "invalid" end
    if key == ns.me or ns.db.myChars[key] then return nil, "self" end   -- yourself or one of your alts
    if not ns.CanReview() then return nil, "level" end
    local alt = ns.AltReporter(key)                                    -- one voice per account and target
    if alt then return nil, "alt", alt end
    local store = ns.Store(key)
    local existing = store[key] and store[key][ns.me]
    local remaining = ns.CooldownRemaining(key)
    if remaining > 0 and not existing then return nil, "cooldown", remaining end
    if remaining == 0 and not ns.HavePlayedWith(key) then return nil, "noplay" end   -- a NEW report needs shared play
    if remaining == 0 and not guild then                                -- ... with somebody of a similar level
        local okLevel, why = ns.LevelInRange(key)
        if not okLevel then return nil, why end
    end

    local now = time()
    local result = "edited"
    local started = existing and (existing.c or existing.t) or now   -- start of the 1h window
    if remaining == 0 then
        ns.db.lastRated[key] = now
        result, started = "created", now
    end
    store[key] = store[key] or {}
    local tp = (not guild) and ns.db.profiles[key] or nil
    store[key][ns.me] = {
        cat = cat.id, note = ns.CleanNote(note), t = now, c = started, lvl = UnitLevel("player"),
        tl = (not guild) and (ns.TargetLevel(key) or (existing and existing.tl)) or nil,   -- target's level when we met
        g = ns.GuildHash((GetGuildInfo("player"))),          -- my guild
        tg = ns.GuildHash(tp and tp.guild or ""),            -- target's guild as I saw it (players)
        a = ns.AccountToken(key),                            -- account token for this target
    }
    local pe = (not guild) and ns.db.played[key] or nil
    if pe then pe.secs0 = pe.secs or 0 end           -- time together at this rating: only new play makes it due again
    if ns.Sync then ns.Sync.OnReport(key) end
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
    return result
end

function ns.RemoveVote(key)
    local store = ns.Store(key)
    local t = store[key]
    if not (t and t[ns.me]) then return false end
    local old = t[ns.me]
    t[ns.me] = nil
    if ns.Sync then ns.Sync.OnRemove(key, old.c or old.t, old.t) end
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
    if not next(t) then
        store[key] = nil
        ns.db.profiles[key] = nil
    end
    return true
end

-- Delete what is too old to matter: expired reports, forgotten played-with entries, profiles nobody needs.
-- The text of the consent window changes when what is sent changes. An answer given to an older text is not an answer
-- to the new one: everybody is asked again, and nothing is shared until they answer.
ns.CONSENT_VERSION = 2          -- 2 (0.38.0): the text now says that requests with the names you look up are sent too
function ns.CheckConsentVersion()
    local s = ns.db and ns.db.settings
    if not s then return false end
    if s.consent ~= nil and (tonumber(s.consentVersion) or 1) < ns.CONSENT_VERSION then
        s.consent = nil
        s.consentRenewed = true
        return true
    end
    return false
end

ns.MAX_PLAYED = 1500            -- players played with that are remembered (a raid of 40 fills the old limit of 500 in a few nights)
function ns.PruneOld()
    local now = time()
    for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
        for target, byReviewer in pairs(store) do
            for reviewer, v in pairs(byReviewer) do
                if now - (v.t or 0) > PRUNE_AFTER then byReviewer[reviewer] = nil end
            end
            if not next(byReviewer) then store[target] = nil end
        end
    end
    local list = {}
    for k, e in pairs(ns.db.played) do
        if now - (e.t or 0) > PLAY_WINDOW * 2 then ns.db.played[k] = nil else list[#list + 1] = k end
    end
    if #list > ns.MAX_PLAYED then                         -- hard cap: forget the oldest
        table.sort(list, function(a, b) return ns.db.played[a].t > ns.db.played[b].t end)
        for i = ns.MAX_PLAYED + 1, #list do ns.db.played[list[i]] = nil end
    end
    for k in pairs(ns.db.profiles) do
        if not (ns.db.votes[k] or ns.db.played[k] or ns.db.myChars[k]) then ns.db.profiles[k] = nil end
    end
    -- entries made under the name "Unknown" by versions before 0.38.2 (units whose data had not arrived)
    for _, tbl in ipairs({ ns.db.played, ns.db.profiles }) do
        for k in pairs(tbl) do if ns.IsPlaceholderName(k) then tbl[k] = nil end end
    end
    if ns.db.runs and ns.db.runs.list then
        for _, r in ipairs(ns.db.runs.list) do
            for k in pairs(r.members or {}) do
                if ns.IsPlaceholderName(k) then r.members[k] = nil; r.nmem = math.max((r.nmem or 1) - 1, 0) end
            end
        end
    end
    if ns.PruneAliases then ns.PruneAliases() end
    if ns.Guids then ns.Guids.Prune() end
end

---------------------------------------------------------------- modules and events
-- A module may define: OnLogin(), OnGroupUpdate()
ns.modules = {}
function ns.RegisterModule(m) ns.modules[#ns.modules + 1] = m end

-- The last few errors caught inside the addon, for /karma report
ns.errors = {}
function ns.LogError(where, err)
    local list = ns.errors
    list[#list + 1] = { t = time(), where = tostring(where), err = tostring(err):sub(1, 300) }
    while #list > 10 do table.remove(list, 1) end
end

-- One line after a problem: where to report it (the window with the addresses is /karma report)
local hinted
function ns.ReportHint(always)
    if hinted and not always then return end
    hinted = true
    ns.Print(L["Please report it on Discord: type /karma report for the link and add the debug report."])
end

local function Fire(hook)
    for _, m in ipairs(ns.modules) do
        if m[hook] then
            local ok, err = pcall(m[hook])
            if not ok then
                ns.LogError(hook, err)
                ns.Print(string.format(L["Error in %s: %s"], hook, tostring(err)))
                ns.ReportHint()
            end
        end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        KarmaOfWarcraftDB = KarmaOfWarcraftDB or {}
        -- migrate from the old "PlayerKarma" version
        if PlayerKarmaDB and PlayerKarmaDB.votes and not KarmaOfWarcraftDB.votes then
            KarmaOfWarcraftDB = PlayerKarmaDB
        end
        PlayerKarmaDB = nil
        ns.db = KarmaOfWarcraftDB
        ns.db.votes = ns.db.votes or {}
        ns.db.gvotes = ns.db.gvotes or {}
        ns.db.myChars = ns.db.myChars or {}
        if type(ns.db.account) ~= "string" or #ns.db.account < 24 then ns.db.account = ns.RandomSecret() end
        ns.db.lastRated = ns.db.lastRated or {}
        ns.db.profiles = ns.db.profiles or {}
        ns.db.played = ns.db.played or {}
        local now = time()
        for k, t in pairs(ns.db.lastRated) do   -- drop expired windows
            if type(t) ~= "number" or t > now or now - t >= ns.REVIEW_COOLDOWN then ns.db.lastRated[k] = nil end
        end
        ns.db.settings = ns.db.settings or {}
        if ns.db.settings.warn == nil then ns.db.settings.warn = true end
        if ns.db.settings.remind == nil then ns.db.settings.remind = true end
        if ns.db.settings.showNotes == nil then ns.db.settings.showNotes = true end
        if ns.db.settings.marks == nil then ns.db.settings.marks = true end
        local function Safe(what, fn, ...)                 -- a damaged piece of saved data must not stop the rest from loading
            local ok, err = pcall(fn, ...)
            if not ok then ns.LogError("load: " .. what, err) end
        end
        Safe("consent", ns.CheckConsentVersion)
        if ns.db.settings.askDebug == nil then ns.db.settings.askDebug = true end
        -- settings v2: karma now starts at 1000, so the old threshold (-1) is reset
        if not ns.THEME_BY_ID[ns.db.settings.theme or ""] then ns.db.settings.theme = "modern-gold" end
        if type(ns.db.settings.language) ~= "string" then ns.db.settings.language = "auto" end
        Safe("language", ns.ApplyLanguage, ns.db.settings.language)
        Safe("prune", ns.PruneOld)
        Safe("migrations", ns.RunMigrations)
    elseif event == "PLAYER_LOGIN" then
        if ns.db and ns.db.settings then ns.db.settings.senderSuffix = nil end   -- left by 0.19.9
        ns.me = ns.UnitKey("player")
        if ns.me then ns.db.myChars[ns.me] = true end
        Fire("OnLogin")
        ns.Print(L["Loaded. Type /karma for commands."])
    elseif event == "GROUP_ROSTER_UPDATE" then
        if ns.db and ns.me then Fire("OnGroupUpdate") end
    end
end)
