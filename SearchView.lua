-- Karma of Warcraft - search results (inside the karma window)
-- Several characters can share a name (the surname differs), so a search by name lists everybody who matches.
local _, ns = ...
local L = ns.L

local POOL = 16                 -- rows that exist: the ones in view (the list scrolls; the rows are reused)
local ROW_H = 30
local ROW_W = 796

local function ClassHex(class)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return string.format("|cff%02x%02x%02x", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5)) end
    return "|cffffffff"
end

function ns.BuildSearchView(f, sk)
    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()

    local head = sk:Text(p, 11, "muted")
    head:SetPoint("TOPLEFT", 16, -12)
    head:SetText(L["SEARCH RESULTS"])
    local hint = sk:Text(p, 12, "muted")
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetWidth(800)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["Several characters can have the same name. Choose the one you mean."])

    local scroll = ns.NewScroll(p, sk, { left = 16, top = 60, right = 24, bottom = 12, width = ROW_W, step = ROW_H,
        fallbackH = 430, onScroll = function() p:Draw() end })
    p.scroll = scroll.frame
    p.list = {}
    function p.SetScroll(v) scroll:Set(v) end

    p.rows = {}
    for i = 1, POOL do
        local b = sk:Button(scroll.child, ROW_W, ROW_H - 4, "", { align = "LEFT" })
        b:Hide()
        p.rows[i] = b
    end

    local function Fill(row, e)
        local text
        if e.guild then
            text = "<" .. (ns.GuildName(e.key) or e.key) .. ">   " .. sk.hex("muted") .. L["Guild"] .. "|r"
        else
            local prof = ns.db.profiles[e.key]
            text = ClassHex(prof and prof.class) .. ns.ShortName(e.key) .. "|r"
            if prof and prof.className then
                text = text .. "   " .. sk.hex("muted") .. (prof.level and (prof.level .. " ") or "") .. prof.className .. "|r"
            end
        end
        if not e.guild and ns.Blacklist and ns.Blacklist.Listed(e.key) then
            text = text .. "   " .. ns.Blacklist.Word() .. "   " .. sk.hex("muted") .. "(" .. ns.Votes(e.count) .. ")|r"
        else
            text = text .. "   " .. ns.ColorScore(e.score, 12, e.count) .. "   " .. sk.hex("muted") .. "(" .. ns.Votes(e.count) .. ")|r"
        end
        row:SetText(text)
        row:SetScript("OnClick", function() ns.OpenDialog(e.key) end)
        if not row.tipped then
            row.tipped = true
            ns.Tip(row, L["Open"], L["Open the karma window of this one."])
        end
        row:Show()
    end

    -- binds the rows that exist to the results in view
    function p:Draw()
        local list = self.list or {}
        scroll:SetContentH(#list * ROW_H)
        local first = math.floor(scroll:Offset() / ROW_H) + 1
        for i, row in ipairs(self.rows) do
            local e = list[first + i - 1]
            if e then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", 0, -(first + i - 2) * ROW_H)
                Fill(row, e)
            else
                row:Hide()
            end
        end
    end

    function p:Refresh()
        local list = ns.SearchResults and ns.SearchResults() or {}
        if self.lastList ~= list then self.lastList = list; scroll:Set(0) end      -- a new search starts at the top
        self.list = list
        self:Draw()
    end
    return p
end
