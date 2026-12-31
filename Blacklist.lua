-- Karma of Warcraft - blacklist
-- The player writes here the people he does not want to play with (options, "Blacklist"): one name per line, "Name Surname".
-- The text is kept on this computer only. A listed player is shown as "Blacklist" instead of the karma, everywhere the karma
-- would be shown; the karma itself is not changed, nothing is stored about the player and nothing is sent.
-- A name is matched by its key and also through the game's own identifier of the character that Guids.lua keeps locally:
-- a listed character that was renamed is still recognized.
local _, ns = ...
local L = ns.L

local Blacklist = {}
ns.Blacklist = Blacklist

local cacheKey, cacheSet, cacheCount

local function Store()
    return ns.db and ns.db.blacklist
end

-- Adds the names of a text to a set: { lower-case key = number of the line }. One name per line; blank lines, lines that
-- start with # (comments, and the date of the update), lines without a surname and lines with ; or | are skipped.
local function Parse(text, set, n)
    local no = 0
    for line in string.gmatch((text or ""):gsub("\r", "") .. "\n", "([^\n]*)\n") do
        no = no + 1
        local name = (line:gsub("^%s+", "")):gsub("%s+$", "")
        if name ~= "" and name:sub(1, 1) ~= "#" and #name <= 60 and name:find("%s") and not name:find("[;|]") then
            local key = ns.FullName(name)
            if key then
                key = key:lower()
                if not set[key] then set[key] = no; n = n + 1 end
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
        local set, n = Parse(text, {}, 0)
        cacheKey, cacheSet, cacheCount = text, set, n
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

-- the word shown instead of the karma, in red
function Blacklist.Word()
    return "|cffff3333" .. L["Blacklist"] .. "|r"
end

-- The message in the middle of the screen when listed players are in the group: big, red, a dark band behind it, it stays
-- a few seconds (a click closes it). names: the names to show.
local HOLD = 7
local alertFrame, alertToken = nil, 0

function Blacklist.Alert(names)
    if type(names) ~= "table" or #names == 0 then return end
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
    local list = {}
    for i, n in ipairs(names) do
        if i > 4 then list[#list + 1] = string.format(L["… and %d more"], #names - 4); break end
        list[#list + 1] = ns.ShortName(n)
    end
    alertFrame.title:SetText(string.upper(L["Blacklist"]))
    alertFrame.names:SetText(string.format(L["In your group: %s"], table.concat(list, ", ")))
    alertFrame:SetAlpha(1)
    alertFrame:Show()
    alertToken = alertToken + 1
    local mine = alertToken
    C_Timer.After(HOLD, function()
        if mine == alertToken and alertFrame then alertFrame:Hide() end
    end)
end

function Blacklist.AlertFrame() return alertFrame end

-- Adds a player to the text (from the menu of a player). Returns true, or false when he is already there.
function Blacklist.Add(key)
    if type(key) ~= "string" or not ns.db then return false end
    if Blacklist.Listed(key) then return false end
    ns.db.blacklist = ns.db.blacklist or { text = "" }
    local text = ns.db.blacklist.text or ""
    if text ~= "" and not text:find("\n$") then text = text .. "\n" end
    if #text + 70 > 600000 then return false end
    ns.db.blacklist.text = text .. ns.ShortName(key)
    return true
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
        local name = (line:gsub("^%s+", "")):gsub("%s+$", "")
        local k = name ~= "" and name:sub(1, 1) ~= "#" and name:find("%s") and ns.FullName(name)
        if k and drop[k:lower()] then removed = removed + 1 else out[#out + 1] = line end
    end
    if removed > 0 then
        while #out > 0 and out[#out] == "" do out[#out] = nil end
        ns.db.blacklist.text = table.concat(out, "\n")
    end
    return removed
end
