-- Karma of Warcraft - slash commands
-- Command words are English only for now (/karma rate, info, remove, list, warnings, threshold).
local _, ns = ...
local L = ns.L

local function TargetKey()
    return UnitExists("target") and ns.UnitKey("target") or nil
end

-- Returns key, unit (unit only when the player is your current target)
local function KeyFromArg(arg)
    local key = ns.ParseName(arg)
    if key then
        if UnitExists("target") and ns.UnitKey("target") == key then return key, "target" end
        return key
    end
    key = TargetKey()
    return key, key and "target" or nil
end

local function Help()
    ns.Print(L["Commands (/karma or /kow):"])
    print(L["  (no argument) - open your karma window"])
    print(L["  search <name> - look up a player or a guild"])
    print(L["  rate [name] - open the rating window (uses your target if no name)"])
    print(L["  info [name] - show a player's karma"])
    print(L["  guild [name] - open a guild (your target's, or yours if no name)"])
    print(L["  remove [name] - remove your rating"])
    print(L["  list - list your ratings"])
    print(L["  data [delete] - show the saved data, or delete all of it"])
    print(L["  group - show the karma of the players in your group"])
    print(L["  words [on|off] - show karma as words (experimental)"])
    print(L["  window - reset the window position and size, or set its scale"])
    print(L["  minimap - show or hide the minimap icon"])
    print(L["  options - open the options page"])
    print(L["  language [auto|code] - change the addon language"])
    print(L["  report - links to report a problem, and the debug report"])
    print(L["  recent - players you played with recently"])
    print(L["  quick - rate the players you played with, one after the other"])
    print(L["  remind [on|off] - reminder to rate the players you played with"])
    print(L["  theme [name] - show or change the window style"])
    print(L["  sync [on|off|now] - share reports with other users"])
    print(L["  notes on|off - show or hide notes written by other users"])
    print(L["  lfg [on|off|status] - karma in the Group Finder"])
    print(L["  warnings on|off - warn when you join a group with low-karma players"])
    print(string.format(L["  threshold N - warn at or below this karma (currently %d)"], ns.db.settings.threshold))
end

SLASH_KARMAOFWARCRAFT1 = "/karma"
SLASH_KARMAOFWARCRAFT2 = "/kow"
SlashCmdList["KARMAOFWARCRAFT"] = function(msg)
    local cmd, arg = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" then
        ns.ToggleHome()
    elseif cmd == "debug" and arg:lower():match("^consent") then
        ns.DebugConsent(arg:lower():find("reset", 1, true) ~= nil)      -- test only: shows the consent window again
    elseif cmd == "calendar" then
        ns.ShowCalendarProbe(arg:lower():find("open", 1, true) ~= nil)      -- test only: can the game calendar be read?
    elseif cmd == "recent" then
        ns.OpenRecent()
    elseif cmd == "remind" then
        local a = arg:lower()
        if a == "on" or a == "off" then ns.db.settings.remind = (a == "on") end
        ns.Print(string.format(L["Reminder to rate players: %s"], ns.db.settings.remind ~= false and L["on"] or L["off"]))
    elseif cmd == "language" then
        local choice = arg:match("^%S+")
        if choice then
            local ok = (choice:lower() == "auto")
            for _, l in ipairs(ns.LANGUAGES) do
                if l.code:lower() == choice:lower() then ok = true; choice = l.code end
            end
            if ok then
                ns.SetLanguage(choice:lower() == "auto" and "auto" or choice)
            else
                ns.Print(L["Unknown language."])
            end
        end
        local codes = {}
        for _, l in ipairs(ns.LANGUAGES) do codes[#codes + 1] = l.code end
        local cur = ns.db.settings.language
        ns.Print(string.format(L["Language: %s"], cur == "auto" and (L["Automatic"] .. " / " .. ns.LanguageName(ns.activeLanguage)) or ns.LanguageName(cur)))
        print("  " .. string.format(L["Available languages: %s"], "auto, " .. table.concat(codes, ", ")))
    elseif cmd == "window" then
        local a, v = arg:lower():match("^(%S*)%s*(%S*)")
        if a == "reset" then
            ns.ResetWindow()
            ns.Print(L["Window position and size reset."])
        elseif a == "scale" and tonumber((v:gsub(",", "."))) then
            ns.SetWindowScale(tonumber((v:gsub(",", "."))))
        elseif a ~= "" then
            ns.Print(string.format(L["Usage: /karma window reset, or /karma window scale %s-%s"], ns.WINDOW_SCALE_MIN, ns.WINDOW_SCALE_MAX))
        end
        ns.Print(string.format(L["Window size: %d%%"], math.floor(ns.GetWindowScale() * 100 + 0.5)))
    elseif cmd == "words" then
        local a = arg:lower()
        if a == "on" or a == "off" then ns.db.settings.wordScale = (a == "on") end
        ns.Print(string.format(L["Words instead of numbers (experimental): %s"], ns.db.settings.wordScale and L["on"] or L["off"]))
        if ns.RefreshWindow then ns.RefreshWindow() end
    elseif cmd == "group" or cmd == "party" then
        ns.OpenGroup()
    elseif cmd == "options" or cmd == "config" then
        ns.OpenOptions()
    elseif cmd == "search" then
        ns.SearchPlayer(arg)
    elseif cmd == "minimap" then
        ns.ToggleMinimapIcon()
        print("  " .. string.format(L["Minimap button: %s"], ns.MinimapMode()))
    elseif cmd == "notes" then
        if arg:lower() == "on" or arg:lower() == "off" then
            ns.db.settings.showNotes = (arg:lower() == "on")
            ns.RefreshWindow()
        end
        ns.Print(string.format(L["Notes from other users: %s"], ns.db.settings.showNotes and L["on"] or L["off"]))
    elseif cmd == "sync" then
        arg = arg:lower()
        if arg == "on" and ns.db.settings.consent == nil then
            ns.ShowConsent()                                   -- the answer is given in the window, after reading it
        elseif arg == "on" or arg == "off" then
            ns.db.settings.sync = (arg == "on")
            if arg == "on" then ns.db.settings.consent = true; ns.db.settings.consentVersion = ns.CONSENT_VERSION end
            ns.Sync.SetEnabled(arg == "on")
        elseif arg == "now" then
            local n = ns.Sync.LoginSync(true)
            ns.Print(n > 0 and string.format(L["Asking other users about %d targets."], n) or L["Not connected to the channel yet."])
        end
        local enabled, connected, queued = ns.Sync.Status()
        ns.Print(string.format(L["Sharing: %s"], enabled and L["on"] or L["off"]))
        print("  " .. string.format(L["Ruleset: %s"], ns.Ruleset()))
        if enabled then
            print("  " .. (connected and string.format(L["Channel: connected (%d queued)"], queued)
                or L["Channel: not connected"]))
        end
    elseif cmd == "theme" then
        arg = arg:lower()
        if arg == "" then
            local ids = {}
            for _, t in ipairs(ns.THEMES) do ids[#ids + 1] = t.id end
            ns.Print(string.format(L["Theme: %s"], ns.db.settings.theme))
            print("  " .. string.format(L["Available themes: %s"], table.concat(ids, ", ")))
        elseif ns.THEME_BY_ID[arg] then
            ns.SetTheme(arg)
            
            ns.Print(string.format(L["Theme: %s"], arg))
        else
            ns.Print(L["Unknown theme."])
        end
    elseif cmd == "rate" then
        local key, unit = KeyFromArg(arg)
        ns.OpenDialog(key, unit)
    elseif cmd == "report" then
        ns.ShowReport()
    elseif cmd == "quick" then
        ns.OpenQuick()
    elseif cmd == "info" then
        local key = KeyFromArg(arg)
        if not key then ns.Print(L["Invalid player."]); return end
        local score, count, top, same, outside = ns.GetScore(key)
        if ns.Blacklist and ns.Blacklist.Listed(key) then
            ns.Print(string.format(L["%s: karma %s"], ns.ShortName(key), ns.Blacklist.Word()))
            return
        end
        if count == 0 then
            ns.Print(string.format(L["%s: karma %s (no ratings)"], ns.ShortName(key), ns.ColorScore(score)))
            return
        end
        ns.Print(string.format(L["%s: karma %s"], ns.ShortName(key), ns.Summary(score, count, top, same, outside)))
    elseif cmd == "guild" then
        local name = (arg ~= "") and arg or nil
        if not name and UnitExists("target") then name = ns.UnitGuild("target") end
        if not name then name = ns.UnitGuild("player") end
        ns.OpenGuild(name)
    elseif cmd == "remove" then
        local key = KeyFromArg(arg)
        if key and ns.RemoveVote(key) then
            ns.Print(string.format(L["Rating for %s removed."], ns.ShortName(key)))
        else
            ns.Print(L["You have no rating to remove."])
        end
    elseif cmd == "data" then
        local a = arg:lower()
        if a == "delete" then
            if ns.deleteArmed then
                ns.deleteArmed = false
                ns.Print(string.format(L["Data deleted. Reports withdrawn: %d. Wait a minute before you log out, so that the withdrawals are sent."], ns.DeleteMyData()))
            else
                ns.AskDeleteData()
            end
        else
            ns.PrintData()
        end
    elseif cmd == "list" then
        local n = 0
        for _, store in ipairs({ ns.db.votes, ns.db.gvotes }) do
            for key, t in pairs(store) do
                local mine = ns.MyVote(t)
                if mine then
                    n = n + 1
                    local c = ns.CAT_BY_ID[mine.cat]
                    local label = c and c.label or mine.cat
                    local shown = ns.IsGuildKey(key) and ("<" .. ns.ShortName(key) .. ">") or key
                    if mine.note and mine.note ~= "" then
                        print("  " .. string.format(L["%s: %s (%s)"], shown, label, ns.FilterNote(mine.note)))
                    else
                        print("  " .. string.format(L["%s: %s"], shown, label))
                    end
                end
            end
        end
        if n == 0 then ns.Print(L["You haven't rated anyone yet."]) end
    elseif cmd == "lfg" then
        local a = arg:lower()
        if a == "on" or a == "off" then
            ns.db.settings.lfg = (a == "on")
            ns.Print(string.format(L["Group Finder karma: %s"], ns.db.settings.lfg and L["on"] or L["off"]))
        else
            local st, missing = ns.Lfg.Status()
            ns.Print(string.format(L["Group Finder karma: %s"], ns.db.settings.lfg ~= false and L["on"] or L["off"]))
            print("  " .. string.format(L["Rows decorated: %d applicants, %d groups; hidden names: %d, no name: %d, errors: %d"],
                st.applicants, st.results, st.secret, st.noname, st.errors))
            if #missing > 0 then
                print("  " .. string.format(L["Not found: %s"], table.concat(missing, ", ")))
            end
        end
    elseif cmd == "warnings" then
        ns.db.settings.warn = (arg:lower() ~= "off")
        ns.Print(string.format(L["Group warnings: %s"], ns.db.settings.warn and L["on"] or L["off"]))
    elseif cmd == "threshold" then
        local n = ns.ParseThreshold(arg)
        if n then
            ns.db.settings.threshold = n
            ns.Print(string.format(L["Warning threshold: %d"], n))
            ns.RefreshWindow()
        elseif arg == "" then
            ns.Print(L["Usage: /karma threshold <number>"])
        else
            ns.Print(string.format(L["Enter a whole number between %d and %d."], ns.THRESHOLD_MIN, ns.THRESHOLD_MAX))
        end
    else
        Help()
    end
end
