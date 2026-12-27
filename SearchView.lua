-- Karma of Warcraft - search results (inside the karma window)
-- Several characters can share a name (the surname differs), so a search by name lists everybody who matches.
local _, ns = ...
local L = ns.L

local PER_PAGE = 12
local ROW_H = 30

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
    p.page = 1

    local head = sk:Text(p, 11, "muted")
    head:SetPoint("TOPLEFT", 16, -12)
    head:SetText(L["SEARCH RESULTS"])
    local hint = sk:Text(p, 12, "muted")
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetWidth(800)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["Several characters can have the same name. Choose the one you mean."])

    p.rows = {}
    for i = 1, PER_PAGE do
        local b = sk:Button(p, 804, ROW_H - 4, "", { align = "LEFT" })
        b:SetPoint("TOPLEFT", 16, -60 - (i - 1) * ROW_H)
        b:Hide()
        p.rows[i] = b
    end

    p.prev = sk:Button(p, 90, 24, L["Previous"])
    p.prev:SetPoint("BOTTOMLEFT", 16, 12)
    p.next = sk:Button(p, 90, 24, L["Next"])
    p.next:SetPoint("LEFT", p.prev, "RIGHT", 8, 0)
    p.pageText = sk:Text(p, 12, "muted")
    p.pageText:SetPoint("LEFT", p.next, "RIGHT", 12, 0)
    p.prev:SetScript("OnClick", function() p.page = p.page - 1; p:Refresh() end)
    p.next:SetScript("OnClick", function() p.page = p.page + 1; p:Refresh() end)

    function p:Refresh()
        local list = ns.SearchResults and ns.SearchResults() or {}
        local pages = math.max(1, math.ceil(#list / PER_PAGE))
        if self.lastList ~= list then self.page = 1; self.lastList = list end
        self.page = math.max(1, math.min(self.page, pages))
        for i = 1, PER_PAGE do
            local row, e = self.rows[i], list[(self.page - 1) * PER_PAGE + i]
            if e then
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
                text = text .. "   " .. ns.ColorScore(e.score, 12, e.count) .. "   " .. sk.hex("muted") .. "(" .. ns.Votes(e.count) .. ")|r"
                row:SetText(text)
                row:SetScript("OnClick", function() ns.OpenDialog(e.key) end)
                if not row.tipped then
                    row.tipped = true
                    ns.Tip(row, L["Open"], L["Open the karma window of this one."])
                end
                row:Show()
            else
                row:Hide()
            end
        end
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pages)
        self.pageText:SetText(pages > 1 and string.format(L["Page %d of %d"], self.page, pages) or "")
    end
    return p
end
