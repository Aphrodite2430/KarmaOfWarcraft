-- Karma of Warcraft - blacklist
-- The player writes here the people he does not want to play with (options, "Blacklist"): one name per line, "Name Surname".
-- The text is kept on this computer only. A listed player gets a report that is not stored anywhere: it is made on the fly,
-- from the line, so it disappears with the line. It is never sent and nobody else sees it.
-- A name is matched by its key and also through the game's own identifier of the character that Guids.lua keeps locally:
-- a listed character that was renamed is still recognized.
local _, ns = ...
local L = ns.L

local Blacklist = {}
ns.Blacklist = Blacklist

Blacklist.WEIGHT = -750                          -- points of the report that a listed player gets (private, the same for everybody)

local cacheText, cacheSet, cacheCount

local function Store()
    return ns.db and ns.db.blacklist
end

-- text -> { lower-case key = number of the line }, and how many names. The number is the line of the text.
local function Parse(text)
    local set, n = {}, 0
    local no = 0
    for line in string.gmatch((text or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        no = no + 1
        local name = (line:gsub("^%s+", "")):gsub("%s+$", "")
        if name ~= "" and #name <= 60 and name:find("%s") and not name:find("[;|]") then
            local key = ns.FullName(name)
            if key then
                key = key:lower()
                if not set[key] then set[key] = no; n = n + 1 end
            end
        end
    end
    return set, n
end

local function Set()
    local s = Store()
    local text = s and s.text or ""
    if text ~= cacheText then cacheText, cacheSet, cacheCount = text, Parse(text) end
    return cacheSet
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
    if type(key) ~= "string" or not ns.db then return nil end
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

-- the text shown instead of the karma
function Blacklist.Describe(key)
    local ok, via = Blacklist.Listed(key)
    if not ok then return nil end
    if via then return string.format(L["Blacklist, as %s"], ns.ShortName(via)) end
    return L["Blacklist"]
end

local CAT = { id = "blacklist", weight = Blacklist.WEIGHT, blacklist = true }

-- The report of a listed player, in the shape of the others (see Entries in Core.lua), or nil.
function Blacklist.Entry(key, now)
    local ok, _, line = Blacklist.Listed(key)
    if not ok then return nil end
    CAT.label = L["Blacklist"]
    return { reviewer = "Blacklist#" .. line, vote = { cat = "blacklist", t = now }, c = CAT, w = 1, t = now,
             share = Blacklist.WEIGHT, blacklist = true }
end
