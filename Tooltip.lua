-- Karma of Warcraft - tooltip and context menu
local _, ns = ...
local L = ns.L

local function Decorate(tooltip)
    pcall(function()
        local _, unit = tooltip:GetUnit()
        local key = ns.UnitKey(unit)
        if not key or key == ns.me then return end
        if ns.Sync then ns.Sync.Query(key) end
        local touched = false
        local NONE = ns.NoKarma()                            -- nobody has written a report (yet)

        local listed = ns.Blacklist and ns.Blacklist.Describe(key)
        if listed then tooltip:AddLine("|cffff3333" .. string.format(L["Karma: %s"], listed) .. "|r"); touched = true end   -- instead of the karma

        local score, count, top, same, outside = ns.GetScore(key)
        if not listed and count == 0 then
            tooltip:AddLine(string.format(L["Karma: %s"], NONE))
            touched = true
        end
        if not listed and count > 0 then
            ns.CacheProfile(key, unit)
            local words, numbers = ns.TooltipKarma(score, count, top, same, outside)
            if words then tooltip:AddLine(words) end
            tooltip:AddLine(string.format(L["Karma: %s"], numbers))
            local mine = ns.MyVote(ns.db.votes[key])
            if mine and mine.note and mine.note ~= "" then
                tooltip:AddLine(string.format(L["Note: %s"], ns.FilterNote(mine.note)), 0.7, 0.7, 0.7, true)
            end
            touched = true
        end

        -- the player's guild
        local gname = ns.UnitGuild(unit)
        if gname then
            local gkey = ns.GuildKey(gname)
            if ns.Sync then ns.Sync.Query(gkey) end
            local gs, gc, gtop, gsame, goutside = ns.GetScore(gkey)
            local glisted = ns.Blacklist and ns.Blacklist.DescribeGuild(gname)
            if glisted then
                tooltip:AddLine("|cffff3333" .. string.format(L["Guild karma: %s"], glisted) .. "|r")   -- instead of the guild karma
            elseif gc > 0 then
                local words, numbers = ns.TooltipKarma(gs, gc, gtop, gsame, goutside, true)
                if words then tooltip:AddLine(words) end
                tooltip:AddLine(string.format(L["Guild karma: %s"], numbers))
            else
                tooltip:AddLine(string.format(L["Guild karma: %s"], NONE))
            end
            touched = true
        end
        if touched then tooltip:Show() end
    end)
end

local function SetupTooltip()
    if TooltipDataProcessor and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
            if tt == GameTooltip then Decorate(tt) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", Decorate)
    end
end

-- the title of our submenu: the icon of the addon and a short word, so that it is recognized at a glance
local MENU_TITLE = "|TInterface\\AddOns\\KarmaOfWarcraft\\Media\\MinimapIcon:16:16:0:0|t Karma"

local function SetupMenus()
    if not (Menu and Menu.ModifyMenu) then return end
    local tags = {
        "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
        "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS",
        "MENU_UNIT_OTHER_PLAYER", "MENU_UNIT_ENEMY_PLAYER",
    }
    for _, tag in ipairs(tags) do
        pcall(Menu.ModifyMenu, tag, function(_, root, ctx)
            local key, unit
            if ctx and ctx.unit then
                local ok, k = pcall(ns.UnitKey, ctx.unit)
                if ok then key = k; unit = ctx.unit end
            end
            if not key and ctx and ctx.name then key = ns.FullName(ctx.name, ctx.server) end
            if not key or key == ns.me then return end
            -- the guild of the clicked player: from the unit when possible, else what we saw before
            local gname = unit and ns.UnitGuild(unit) or nil
            if not gname then
                local prof = ns.db.profiles[key]
                gname = prof and prof.guild ~= "" and prof.guild or nil
            end
            root:CreateDivider()
            local sub = root:CreateButton(MENU_TITLE)
            sub:CreateButton(L["Rate character"], function() ns.OpenDialog(key, unit) end)
            local gbtn = sub:CreateButton(L["Rate guild"], function()
                if gname then ns.OpenGuild(gname) end
            end)
            if not gname and gbtn and gbtn.SetEnabled then pcall(gbtn.SetEnabled, gbtn, false) end
            if ns.BlacklistShare then
                sub:CreateButton(L["Offer my blacklist to this player"], function()
                    ns.BlacklistShare.OfferTo("player", ns.ShortName(key))
                end)
            end
            if ns.Blacklist then
                if ns.Blacklist.Listed(key) then
                    sub:CreateButton(L["Remove from blacklist"], function()
                        if ns.Blacklist.Remove(key) > 0 then
                            ns.Print(string.format(L["%s was removed from your blacklist."], ns.ShortName(key)))
                            if ns.RefreshWindow then pcall(ns.RefreshWindow) end
                            ns.Blacklist.SyncIgnore()
                        end
                    end)
                else
                    sub:CreateButton(L["Add to blacklist"], function()
                        if ns.Blacklist.Add(key) then
                            ns.Print(string.format(L["%s was added to your blacklist."], ns.ShortName(key)))
                            if ns.RefreshWindow then pcall(ns.RefreshWindow) end
                            if ns.CheckGroup then ns.CheckGroup() end
                            ns.Blacklist.SyncIgnore()
                        end
                    end)
                end
                if gname then                               -- the guild of the player, when we know it
                    local shown = "<" .. gname .. ">"
                    if ns.Blacklist.GuildListed(gname) then
                        sub:CreateButton(L["Remove guild from blacklist"], function()
                            if ns.Blacklist.RemoveGuild(gname) > 0 then
                                ns.Print(string.format(L["%s was removed from your blacklist."], shown))
                                if ns.RefreshWindow then pcall(ns.RefreshWindow) end
                            end
                        end)
                    else
                        sub:CreateButton(L["Add guild to blacklist"], function()
                            if ns.Blacklist.AddGuild(gname) then
                                ns.Print(string.format(L["%s was added to your blacklist."], shown))
                                if ns.RefreshWindow then pcall(ns.RefreshWindow) end
                                if ns.CheckGroup then ns.CheckGroup() end
                            end
                        end)
                    end
                end
            end
        end)
    end
end

ns.RegisterModule({
    OnLogin = function()
        SetupTooltip()
        SetupMenus()
    end,
})
