-- Karma of Warcraft - "Recent players" view (inside the karma window)
-- Lists the players you have played with recently (see Played.lua): click one to rate them.
local _, ns = ...
local L = ns.L

local PER_PAGE = 12
local ROW_H = 30

local function ClassHex(class)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return string.format("|cff%02x%02x%02x", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5)) end
    return "|cffffffff"
end

function ns.BuildRecentView(f, sk)
    local p = sk:Panel(f)
    p:SetPoint("TOPLEFT", 12, -66)
    p:SetPoint("BOTTOMRIGHT", -12, 12)
    p:Hide()
    p.page = 1

    local head = sk:Text(p, 11, "muted")
    head:SetPoint("TOPLEFT", 16, -12)
    head:SetText(L["PLAYERS YOU PLAYED WITH"])

    local days = ns.PlayRules()
    local rule = sk:Text(p, 12, "muted")
    rule:SetPoint("TOPLEFT", 16, -32)
    rule:SetWidth(800)
    rule:SetJustifyH("LEFT")
    rule:SetWordWrap(true)
    rule:SetText(string.format(L["You can rate players for %d days after you were in a group with them."], days))

    p.rows = {}
    for i = 1, PER_PAGE do
        local b = sk:Button(p, 804, ROW_H - 4, "", { align = "LEFT" })
        b:SetPoint("TOPLEFT", 16, -60 - (i - 1) * ROW_H)
        b:Hide()
        p.rows[i] = b
    end

    p.empty = sk:Text(p, 13, "muted")
    p.empty:SetPoint("TOPLEFT", 20, -70)
    p.empty:SetWidth(780)
    p.empty:SetWordWrap(true)
    p.empty:SetText(L["Nobody yet. Play in a group and they will show up here."])

    p.quick = sk:Button(p, 200, 24, L["Rate them one by one"], { primary = true })
    p.quick:SetPoint("TOPRIGHT", -16, -8)
    p.quick:SetScript("OnClick", function() ns.OpenQuick() end)
    ns.Tip(p.quick, L["Rate them one by one"], L["Go through the players you have not rated yet, one after the other."])

    p.prev = sk:Button(p, 90, 24, L["Previous"])
    p.prev:SetPoint("BOTTOMLEFT", 16, 12)
    p.next = sk:Button(p, 90, 24, L["Next"])
    p.next:SetPoint("LEFT", p.prev, "RIGHT", 8, 0)
    p.pageText = sk:Text(p, 12, "muted")
    p.pageText:SetPoint("LEFT", p.next, "RIGHT", 12, 0)
    p.prev:SetScript("OnClick", function() p.page = p.page - 1; p:Refresh() end)
    p.next:SetScript("OnClick", function() p.page = p.page + 1; p:Refresh() end)

    function p:Refresh()
        local list = ns.Played.List()
        local pages = math.max(1, math.ceil(#list / PER_PAGE))
        self.page = math.max(1, math.min(self.page, pages))
        for i = 1, PER_PAGE do
            local row, e = self.rows[i], list[(self.page - 1) * PER_PAGE + i]
            if e then
                local prof = ns.db.profiles[e.key]
                local text = ClassHex(prof and prof.class) .. ns.ShortName(e.key) .. "|r"
                local together = e.secs < 60 and L["less than a minute together"]
                    or string.format(L["%d min together"], math.floor(e.secs / 60))
                text = text .. "   " .. sk.hex("muted") .. together .. " - " .. ns.TimeAgo(e.t)
                if e.guild then text = text .. " - <" .. e.guild .. ">" end
                text = text .. "|r"
                if e.rated then text = text .. "   " .. sk.hex("green") .. L["Rated"] .. "|r" end
                row:SetText(text)
                row:SetScript("OnClick", function() ns.OpenDialog(e.key) end)
                if not row.tipped then
                    row.tipped = true
                    ns.Tip(row, L["Rate this player"], L["Open this player's karma window to rate them."])
                end
                row:Show()
            else
                row:Hide()
            end
        end
        local unrated = 0
        for _, e in ipairs(list) do if not e.rated then unrated = unrated + 1 end end
        self.quick:SetEnabled(unrated > 0)
        if #list == 0 then self.empty:Show() else self.empty:Hide() end
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pages)
        self.pageText:SetText(pages > 1 and string.format(L["Page %d of %d"], self.page, pages) or "")
    end
    return p
end
