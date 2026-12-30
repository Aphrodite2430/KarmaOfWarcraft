-- Karma of Warcraft - community blacklist
-- The text is pasted by the player in the options and kept on this computer only. One name per line ("Name Surname").
-- A name is matched by its key, and also through the game's own identifier of the character that we keep locally
-- (Guids.lua): a listed character that was renamed is still recognized. Never sent, never counted in a karma.
local _, ns = ...
local L = ns.L

local Blacklist = {}
ns.Blacklist = Blacklist

local cacheText, cacheSet, cacheCount

local function Store()
    return ns.db and ns.db.blacklist
end

function Blacklist.Enabled()
    local s = Store()
    return s ~= nil and s.enabled == true
end

-- text -> set of lower-case keys, and how many names
local function Parse(text)
    local set, n = {}, 0
    for line in string.gmatch(text or "", "[^\r\n]+") do
        local name = (line:gsub("^%s+", "")):gsub("%s+$", "")
        if name ~= "" and #name <= 60 and name:find("%s") and not name:find("[;|]") then
            local key = ns.FullName(name)
            if key then
                key = key:lower()
                if not set[key] then set[key] = true; n = n + 1 end
            end
        end
    end
    return set, n
end

local function Set()
    local s = Store()
    local text = s and s.text or ""
    if text ~= cacheText then cacheText = text; cacheSet, cacheCount = Parse(text) end
    return cacheSet
end

-- how many names the saved text holds
function Blacklist.Count()
    Set()
    return cacheCount or 0
end

-- nil when the function is off or the player is not listed; otherwise true and, when the match came through the
-- identifier of a character that had another name, that other name (as a key).
function Blacklist.Listed(key)
    if not (Blacklist.Enabled() and type(key) == "string") then return nil end
    local set = Set()
    if next(set) == nil then return nil end
    if set[key:lower()] then return true end
    local d = ns.db
    local uid = d.guidKeys and d.guidKeys[key]
    local e = uid and d.guids and d.guids[uid]
    if e and e.names then
        for _, other in ipairs(e.names) do
            if type(other) == "string" and set[other:lower()] then return true, other end
        end
    end
    return nil
end

-- the line shown to the player
function Blacklist.Describe(key)
    local ok, via = Blacklist.Listed(key)
    if not ok then return nil end
    if via then return string.format(L["On the community blacklist, as %s"], ns.ShortName(via)) end
    return L["On the community blacklist"]
end
