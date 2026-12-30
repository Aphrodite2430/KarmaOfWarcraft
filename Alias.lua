-- Karma of Warcraft - the reviewers you see are pseudonyms ("Murloc#0014"), never names.
-- The pseudonym of a reviewer exists only on this computer: it comes from your own secret, so nobody else sees the
-- same pseudonym for the same person and it cannot be turned back into a name. It lets you recognise the same
-- reviewer on several pages, ignore them, and see their karma (rounded to the hundred) at a glance.
-- Nothing here is sent to anybody.
local _, ns = ...
local L = ns.L

-- Classic creatures that come in groups. English names in every language (they are labels, not words to translate).
local CREATURES = {
    "Murloc", "Gnoll", "Kobold", "Trogg", "Quilboar", "Harpy", "Centaur", "Furbolg",
    "Ogre", "Satyr", "Naga", "Troll", "Raptor", "Wolf", "Boar", "Bat",
    "Spider", "Scorpid", "Crocolisk", "Gorilla", "Yeti", "Wendigo", "Skeleton", "Imp",
}
ns.ALIAS_CREATURES = #CREATURES
local NUMBERS = 10000                                     -- 0000 to 9999
local MAX_IGNORED = 200

local used                                                -- label -> reviewer key, built when needed

local function Store()
    ns.db.aliases = ns.db.aliases or {}
    return ns.db.aliases
end

local function Used()
    if not used then
        used = {}
        for key, a in pairs(Store()) do used[a.c .. ":" .. a.n] = key end
    end
    return used
end

local function Number(text)
    local h = ns.SHA256 and ns.SHA256(text)
    if type(h) == "string" and #h >= 8 then return tonumber(h:sub(1, 8), 16) end
    local v = 5381                                         -- no SHA-256: a simple hash, only for the label
    for i = 1, #text do v = (v * 33 + text:byte(i)) % 4294967296 end
    return v
end

-- The label of a reviewer: same every time on this computer
function ns.Alias(key)
    if not key then return "?" end
    local a = Store()[key]
    if not a then
        local u = Used()
        for attempt = 0, 50 do
            local v = Number((ns.db.account or "") .. "|alias|" .. key .. "|" .. attempt)
            local c, n = v % #CREATURES + 1, math.floor(v / #CREATURES) % NUMBERS
            if not u[c .. ":" .. n] or attempt == 50 then
                a = { c = c, n = n }
                Store()[key] = a
                u[c .. ":" .. n] = key
                break
            end
        end
    end
    return string.format("%s#%04d", CREATURES[a.c], a.n)
end

-- The karma of a reviewer rounded to the hundred: enough to see if they are trusted, too coarse to tell who they are
function ns.RoundedKarma(key)
    local score = ns.GetScore(key)
    return math.floor(score / 100 + 0.5) * 100
end

-- "Murloc#0014 ~1200"
function ns.ReviewerLabel(key)
    return string.format("%s ~%d", ns.Alias(key), ns.RoundedKarma(key))
end

---------------------------------------------------------------- ignored reviewers
function ns.IsIgnored(key)
    return ns.db and ns.db.ignored ~= nil and ns.db.ignored[key] ~= nil
end

function ns.IgnoreReviewer(key)
    if not key or key == ns.me then return false end
    ns.db.ignored = ns.db.ignored or {}
    local n = 0
    for _ in pairs(ns.db.ignored) do n = n + 1 end
    if n >= MAX_IGNORED and not ns.db.ignored[key] then return false end
    ns.db.ignored[key] = time()
    ns.Alias(key)                                          -- keep the pseudonym for the list in the options
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
    return true
end

function ns.UnignoreReviewer(key)
    if ns.db.ignored then ns.db.ignored[key] = nil end
end

function ns.UnignoreAll() ns.db.ignored = {} end

-- The ignored reviewers as { key, alias }, by pseudonym (the list in the options never shows names)
function ns.IgnoredList()
    local out = {}
    for key in pairs(ns.db.ignored or {}) do out[#out + 1] = { key = key, alias = ns.Alias(key) } end
    table.sort(out, function(a, b) return a.alias < b.alias end)
    return out
end

-- How many reports about `key` are hidden because of ignored reviewers
function ns.IgnoredCount(key)
    local n = 0
    for reviewer in pairs(ns.Store(key)[key] or {}) do
        if reviewer ~= ns.me and ns.IsIgnored(reviewer) then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------- what a reviewer tends to write
-- Reports of this reviewer that you have received (all of them, ignored or not: ignoring must not change anything
-- that is shown about a named person, or ignoring would tell you who wrote what).
-- Returns "positive" or "negative" (a tie counts as positive), the number of that kind, and the total; nil if none.
function ns.Tendency(key)
    local pos, neg = 0, 0
    for _, store in ipairs({ ns.db.votes or {}, ns.db.gvotes or {} }) do
        for _, byReviewer in pairs(store) do
            local v = byReviewer[key]
            local c = v and ns.CAT_BY_ID[v.cat]
            if c then
                if c.weight > 0 then pos = pos + 1 elseif c.weight < 0 then neg = neg + 1 end
            end
        end
    end
    local total = pos + neg
    if total == 0 then return nil end
    if pos >= neg then return "positive", pos, total end
    return "negative", neg, total
end

-- Pseudonyms of reviewers who have no report left are forgotten (the ones you ignore are kept)
function ns.PruneAliases()
    local present = {}
    for _, store in ipairs({ ns.db.votes or {}, ns.db.gvotes or {} }) do
        for _, byReviewer in pairs(store) do
            for reviewer in pairs(byReviewer) do present[reviewer] = true end
        end
    end
    for key in pairs(Store()) do
        if not present[key] and not (ns.db.ignored and ns.db.ignored[key]) then Store()[key] = nil end
    end
    used = nil
end

-- "Delete my data" and the like: forget the pseudonyms and the ignored reviewers
function ns.ResetAliases()
    ns.db.aliases, ns.db.ignored = {}, {}
    used = nil
end
