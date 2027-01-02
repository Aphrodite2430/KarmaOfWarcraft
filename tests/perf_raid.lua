date = date or os.date; unpack = unpack or table.unpack
local A = os.getenv("KOW_ADDON") or "../"        -- the folder with the addon files (the repository root)
local pass, fail = 0, 0
local function check(name, cond, extra)
    if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. name .. (extra and (" -> " .. tostring(extra)) or "")) end
end

---------------------------------------------------------------- WoW stubs
-- the game has no usable bit library for us: hashing must not need it (so none is defined)
bit = nil
function strsplit(delim, str, pieces)
    local out, pos = {}, 1
    while true do
        if pieces and #out == pieces - 1 then out[#out + 1] = str:sub(pos); break end
        local i = str:find(delim, pos, true)
        if not i then out[#out + 1] = str:sub(pos); break end
        out[#out + 1] = str:sub(pos, i - 1); pos = i + 1
    end
    return table.unpack(out)
end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
time = os.time
GetTime = os.clock
local grp = { in_group = false, raid = false, members = {}, combat = false, instance = false }
local me = { name = "Alice", level = 60, guild = "Nightwatch" }
UnitLevel = function(u) return u == "player" and me.level or 60 end
GetNormalizedRealmName = function() return "" end
UnitFullName = function(u) if u == "player" then return me.name, "" end local i = tonumber(u:match("%d+")); return grp.members[i], "" end
UnitIsPlayer = function() return true end
GetGuildInfo = function(u) return u == "player" and me.guild or nil end
IsInGroup = function() return grp.in_group end
IsInRaid = function() return grp.raid end
GetNumGroupMembers = function() return grp.in_group and (#grp.members + 1) or 0 end
UnitExists = function(u) return u == "player" or grp.members[tonumber(u:match("%d+") or 0)] ~= nil end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function() return true end
InCombatLockdown = function() return grp.combat end
IsInInstance = function() return grp.instance end
UnitClass = function() return "Warrior", "WARRIOR" end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
local joined = os.getenv("RESTORED") ~= nil          -- RESTORED=1: the server already put us in the channel at login
local tempJoins, permJoins, leaves = 0, 0, 0
GetChannelName = function() return joined and 3 or 0 end
JoinChannelByName = function() joined = true; permJoins = permJoins + 1 end
JoinTemporaryChannel = function() joined = true; tempJoins = tempJoins + 1 end
LeaveChannelByName = function() joined = false; leaves = leaves + 1 end
local ticker
UnitName = UnitName or function() return "Me" end; UnitExists = UnitExists or function() return false end; GetUnitName = GetUnitName or function() return "Me" end
C_Timer = { After = function(_, f) f() end, NewTicker = function(dt, f) if dt <= 10 then ticker = f end; return { Cancel = function() ticker = nil end } end }
local sent = {}
sendResult = nil
C_ChatInfo = { RegisterAddonMessagePrefix = function() end,
               SendAddonMessage = function(prefix, msg, kind, id) sent[#sent + 1] = msg; return sendResult end }
C_GameRules = { IsGameRuleActive = function() return false end }
Enum = { GameRule = { HardcoreRuleset = 10, PvPRuleset = 213, RPRuleset = 214 } }
SlashCmdList = {}
local frames = {}
function CreateFrame(_, fname)
    local f = { scripts = {}, events = {}, fname = fname }
    setmetatable(f, { __index = function(t, k)
        if k == "Low" or k == "High" or k == "Text" or k == "GetID" or k == "TitleText" or k == "TitleContainer" or k == "titleFS" then return nil end
        if k == "GetName" then return function(self) return self.fname end end
        if k == "GetFrameLevel" or k == "GetWidth" or k == "GetHeight" then return function() return 10 end end
        if k == "GetText" then return function(self) return "" end end
        if k == "HasFocus" or k == "IsShown" or k == "IsEnabled" then return function() return false end end
        if k == "CreateFontString" or k == "CreateTexture" then return function() return CreateFrame() end end
        return function(self, ...)
            if k == "SetScript" then self.scripts[(...)] = select(2, ...) end
            return self
        end
    end })
    frames[#frames + 1] = f
    return f
end
Minimap = nil

---------------------------------------------------------------- load addon
local ns = {}
local function load(name) assert(loadfile(A .. name))("KarmaOfWarcraft", ns) end
load("Locales/Locales.lua"); load("Locales/itIT.lua"); load("Locales/frFR.lua"); load("Locales/deDE.lua"); load("Locales/ruRU.lua"); load("Hash.lua"); load("Core.lua"); local coreFrame = frames[#frames]
load("Censor.lua"); load("Theme.lua"); load("Scroll.lua"); load("Group.lua"); load("Tooltip.lua"); load("Played.lua"); load("Trade.lua"); load("Place.lua"); load("Runs.lua"); load("RecentView.lua"); load("SearchView.lua"); load("QuickView.lua"); load("Debug.lua"); load("Data.lua"); load("Alias.lua"); load("Update.lua"); load("Guids.lua"); load("Blacklist.lua"); load("BlacklistShare.lua"); load("DebugAsk.lua"); load("Consent.lua"); load("Notice.lua"); load("Holiday.lua"); local preLfg=#frames; load("Lfg.lua"); local lfgFrame=frames[#frames]; load("Minimap.lua"); load("OptionsView.lua"); load("Options.lua"); load("Sync.lua"); local syncFrame = frames[#frames]
load("Commands.lua")
local registered
local menuFns = {}
Menu = { ModifyMenu = function(tag, fn) menuFns[#menuFns + 1] = fn end }
Settings = { RegisterCanvasLayoutCategory = function(p, n) registered = { p = p, n = n, GetID = function() return 7 end }; return registered end,
             RegisterAddOnCategory = function() end, OpenToCategory = function(id) registered.opened = id end }
KarmaOfWarcraftDB = { settings = { consent = true, consentVersion = 2 } }
coreFrame.scripts.OnEvent(coreFrame, "ADDON_LOADED", "KarmaOfWarcraft")
coreFrame.scripts.OnEvent(coreFrame, "PLAYER_LOGIN")
local db = ns.db

local function flush() local n = 0; while ticker and #sent >= 0 do local before = #sent; ticker(); n = n + 1; if n > 50 then break end; if #sent == before and n > 1 then break end end end
local function recv(sender, text) syncFrame.scripts.OnEvent(syncFrame, "CHAT_MSG_ADDON", "KoW", text, "CHANNEL", sender) end
local now = os.time()

---------------------------------------------------------------- performance simulation: a raid of 40
local function Mem() collectgarbage(); collectgarbage(); return collectgarbage("count") end   -- KB
local function Timed(f, n)
    local t0 = os.clock()
    for _ = 1, n or 1 do f() end
    return (os.clock() - t0) * 1000 / (n or 1)       -- ms per run
end
local calls = {}
local function Count(name)
    local f = _G[name]
    if not f then return end
    _G[name] = function(...) calls[name] = (calls[name] or 0) + 1; return f(...) end
end
for _, n in ipairs({ "UnitFullName", "UnitName", "UnitExists", "UnitIsPlayer", "UnitIsConnected", "UnitClass", "UnitLevel", "GetGuildInfo", "GetNumGroupMembers", "IsInRaid", "IsInGroup", "UnitIsUnit" }) do Count(n) end
local function Calls() local t = {}; for k, v in pairs(calls) do t[#t + 1] = k .. "=" .. v end; table.sort(t); calls = {}; return table.concat(t, " ") end

local T = os.time()
time = function() return T end
GetTime = function() return T end
local function Step(s) T = T + s end

-- a database like one of a player after a few weeks of play: ReportsN targets with 1-5 reports each
local function Fill(targets, played)
    db.votes = {}; db.played = {}; db.profiles = {}
    local cats = { "helpful", "skilled", "reliable", "afk", "mechanics", "leaver", "toxic", "ninja", "scam" }
    for i = 1, targets do
        local key = "Tgt" .. i .. "-Sur"
        local t = {}
        for r = 1, 1 + (i % 5) do
            local rev = "Rev" .. ((i * 7 + r) % 400) .. "-Sur"
            t[rev] = { cat = cats[(i + r) % #cats + 1], t = T - (i * 37 + r * 11) % (200 * 86400), c = T - (i * 37 + r * 11) % (200 * 86400), lvl = 60, tl = 60, note = "a note of some length for the test", remote = true }
        end
        db.votes[key] = t
        db.profiles[key] = { class = "MAGE", className = "Mage", level = 60, guild = "Guild" .. (i % 50), t = T }
    end
    for i = 1, played do
        db.played["Pl" .. i .. "-Sur"] = { secs = 900 + i, t = T - (i * 91) % (13 * 86400), lvl = 60, guild = "Guild" .. (i % 50) }
    end
end

local function Report(title) print(("\n== %s"):format(title)) end
local function Row(fmt, ...) print(("   " .. fmt):format(...)) end

local m0 = Mem()
Fill(5000, 1500)
local m1 = Mem()
Report("saved data")
Row("%d targets with reports, %d played with: %.1f MB of memory", 5000, 1500, (m1 - m0) / 1024)
-- size as a text, like SavedVariables
local function Ser(v, out)
    local t = type(v)
    if t == "table" then out[#out + 1] = "{"; for k, x in pairs(v) do out[#out + 1] = "[" .. (type(k) == "string" and string.format("%q", k) or tostring(k)) .. "]="; Ser(x, out); out[#out + 1] = "," end; out[#out + 1] = "}"
    elseif t == "string" then out[#out + 1] = string.format("%q", v) else out[#out + 1] = tostring(v) end
end
local o = {}; Ser(db, o)
Row("as text (SavedVariables): %.2f MB", #table.concat(o) / 1048576)
Row("PruneOld at login: %.1f ms", Timed(function() ns.PruneOld() end, 3))
Fill(5000, 1500)
Row("Played.List (all): %.1f ms for %d entries", Timed(function() ns.Played.List({}) end, 5), #ns.Played.List({}))

-- the raid
grp.in_group, grp.raid = true, true
grp.members = {}
for i = 1, 39 do grp.members[i] = "Raider" .. i end
for i = 1, 39 do db.votes["Raider" .. i .. ""] = nil end
-- some raiders have reports, as people met before
for i = 1, 39 do
    local k = "Raider" .. i
    db.votes[k] = {}
    for r = 1, (i % 6) do db.votes[k]["Rev" .. r .. "-Sur"] = { cat = (i % 3 == 0) and "toxic" or "helpful", t = T - r * 86400, c = T - r * 86400, lvl = 60, tl = 60, remote = true } end
end
ns.db.settings.warn = true
ns.Sync.SetEnabled(true)
calls = {}

Report("a raid of 40: the group events")
local function GroupUpdate() coreFrame.scripts.OnEvent(coreFrame, "GROUP_ROSTER_UPDATE") end
Row("one GROUP_ROSTER_UPDATE: %.2f ms", Timed(GroupUpdate, 20))
Row("API calls per update: %s", (function() calls = {}; GroupUpdate(); return Calls() end)())
Row("a burst of 200 updates (a raid forming, groups moved): %.0f ms in all", Timed(function() for _ = 1, 200 do GroupUpdate() end end))

Report("a raid of 40: the periodic tick (every 15 s)")
Row("one tick: %.2f ms", Timed(function() Step(15); ns.Played.Tick() end, 50))
calls = {}; Step(15); ns.Played.Tick()
Row("API calls per tick: %s", Calls())
Row("per hour (240 ticks): %.0f ms of CPU", Timed(function() for _ = 1, 240 do Step(15); ns.Played.Tick() end end))

Report("a raid of 40: three hours in an instance (runs)")
local mA = Mem()
-- enter an instance with the raid: use the Runs module the way the game does
grp.instance = true
local ok = pcall(function() ns.Runs.Tick() end)
local tt = Timed(function() for _ = 1, 720 do Step(15); ns.Played.Tick() end end)
Row("720 ticks (3 hours): %.0f ms in all, %.2f ms each", tt, tt / 720)
local mB = Mem()
Row("memory growth in 3 hours: %.0f KB", mB - mA)
local rcount = ns.db.runs and #ns.db.runs.list or 0
local members = 0
if ns.db.runs and ns.db.runs.list[1] then for _ in pairs(ns.db.runs.list[1].members or {}) do members = members + 1 end end
Row("runs stored: %d, members in the first: %d", rcount, members)

Report("a raid of 40: the list by activity")
local byKey
local function Build() byKey = {}; for _, e in ipairs(ns.Played.List({})) do byKey[e.key] = e end; return ns.Runs.Sections(byKey) end
Row("Played.List + Sections: %.1f ms", Timed(Build, 10))
local secs = Build()
Row("Rows of the list: %.2f ms (%d sections)", Timed(function() ns.Runs.Items(secs, { collapsed = {}, expanded = {} }) end, 20), #secs)

Report("a raid of 40: messages from the others")
ns.Sync.maxPerSender = 1000
local before = ns.Sync.Stats()
local function Rm(target, rev, i) return table.concat({ "3", "R", target, "helpful", T - 100 - i, T - 100 - i, 60, 60, "", "", "a note", "" }, ";") end
local count = 0
local mC = Mem()
local realAfter, queued = C_Timer.After, {}
C_Timer.After = function(_, f) queued[#queued + 1] = f end          -- timers wait, as in the game
local tm = Timed(function()
    for s = 1, 40 do                                    -- 40 people log in and announce their last reports
        for i = 1, 40 do
            count = count + 1
            recv("Sender" .. s .. " Sur", Rm("Newt" .. (s * 100 + i) .. "-Sur", "x", i))
        end
    end
    local q = queued; queued = {}
    for _, f in ipairs(q) do f() end                    -- one second later
end)
C_Timer.After = realAfter
Row("%d messages: %.0f ms in all, %.3f ms each", count, tm, tm / count)
local st = ns.Sync.Stats()
Row("accepted %d, rate-limited %d (every sender is limited to a burst of 40, then 2 per second)", st.accepted - (before.accepted or 0), st.dropped - (before.dropped or 0))
Row("memory for what was kept: %.0f KB", Mem() - mC)
Row("queries answered after 40 announcements: queue holds %d messages", #sent)

Report("a raid of 40: opening the windows (the frames are stubs: this is only the Lua side)")
UISpecialFrames = UISpecialFrames or {}; GameTooltip = GameTooltip or CreateFrame("GameTooltip"); ChatFontNormal = ChatFontNormal or {}
load("Dialog.lua")
Row("debug report: %.1f ms", Timed(function() ns.DebugReport() end, 5))
ns.OpenRecent()
local rv = ns.recentViewPanel
Row("recent players, by activity: refresh %.1f ms", Timed(function() rv:Refresh() end, 10))
rv.tab = "group"
Row("recent players, my group tab: refresh %.1f ms", Timed(function() rv:Refresh() end, 10))
ns.OpenDialog("Raider5")
Row("a player's page: refresh %.1f ms", Timed(function() ns.OpenDialog("Raider5") end, 10))
Report("a big blacklist (3000 names): the cost in the busy places")
do
    local lines = {}
    for i = 1, 3000 do lines[i] = string.format("Bad%d Person-Discord Community Server", i) end
    ns.db.blacklist = { text = table.concat(lines, "\n") }
    Row("first parse of the text (once, when it changes): %.1f ms", Timed(function() ns.Blacklist.Count() end, 1))
    Row("is a player listed (not listed): %.4f ms", Timed(function() for i = 1, 1000 do ns.Blacklist.Listed("Raider" .. (i % 40) .. "-Sur") end end, 5) / 1000)
    Row("is a player listed (listed): %.4f ms", Timed(function() for i = 1, 1000 do ns.Blacklist.Listed("Bad" .. (i % 3000 + 1) .. "-Person") end end, 5) / 1000)
    Row("text shown in a tooltip (Describe): %.4f ms", Timed(function() for i = 1, 1000 do ns.Blacklist.Describe("Bad" .. (i % 3000 + 1) .. "-Person") end end, 5) / 1000)
    Row("the list to offer (300 names): %.1f ms", Timed(function() ns.Blacklist.ShareList(300) end, 10))
    Row("a player's page with the list: refresh %.1f ms", Timed(function() ns.OpenDialog("Raider5") end, 10))
    ns.db.blacklist = nil
end
print("")
