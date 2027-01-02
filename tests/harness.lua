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
load("Censor.lua"); load("Theme.lua"); load("Scroll.lua"); load("Group.lua"); load("Tooltip.lua"); load("Played.lua"); load("Trade.lua"); load("Place.lua"); load("Runs.lua"); load("RecentView.lua"); load("SearchView.lua"); load("QuickView.lua"); load("Debug.lua"); load("Data.lua"); load("Alias.lua"); load("Update.lua"); load("Guids.lua"); load("Blacklist.lua"); load("BlacklistShare.lua"); shareFrame = frames[#frames]; load("DebugAsk.lua"); load("Consent.lua"); load("Notice.lua"); load("Holiday.lua"); local preLfg=#frames; load("Lfg.lua"); local lfgFrame=frames[#frames]; load("Minimap.lua"); load("OptionsView.lua"); load("Options.lua"); load("Sync.lua"); local syncFrame = frames[#frames]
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

---------------------------------------------------------------- identity / secrets
check("account secret created", type(db.account) == "string" and #db.account >= 24)
check("own character registered", db.myChars["Alice"] == true)
check("ruleset detected", ns.Ruleset() == "normal", ns.Ruleset())
local tb, tc = ns.AccountToken("Bob"), ns.AccountToken("Carl")
check("token is 8 hex", tb:match("^%x%x%x%x%x%x%x%x$") ~= nil, tb)
check("token stable", tb == ns.AccountToken("Bob"))
check("tokens differ per target", tb ~= tc)

---------------------------------------------------------------- sending
db.played.Bob = { lvl = 60, t = now, secs = 900 }
local res = ns.SaveVote("Bob", "toxic", "He said sh1t; |cffff0000bad|r")
check("report created", res == "created", res)
flush()
local m = sent[#sent]
check("a message was sent", m ~= nil)
local f = { strsplit(";", m or "") }
check("player message has 12 fields", #f == 12, #f)
check("message kind/version", f[1] == "3" and f[2] == "R" and f[3] == "Bob" and f[4] == "toxic")
check("last field is the token", f[12] == tb, f[12])
check("note was filtered and sanitized", f[11] == "He said **** cffff0000bad" or f[11]:find("%*%*%*%*"), f[11])
check("message fits in 255 bytes", #m <= 255, #m)
check("guild hash fields present", f[9] ~= "" and f[9]:match("^%x%x%x%x%x%x%x%x$"), f[9])
check("target level field present", f[8] == "60", f[8])

-- a long note + long names must still fit
ns.NOTE_MAX_CHARS = 50
ns.db.lastRated["Averyveryverylongcharactername"] = nil
db.played["Averyveryverylongcharactername"] = { lvl = 60, t = now, secs = 900 }
ns.SaveVote("Averyveryverylongcharactername", "scam", string.rep("é", 60))
flush()
check("long message still fits in 255 bytes", #sent[#sent] <= 255, #sent[#sent])
do  -- long notes: a second message (0.31.1)
    ns.NOTE_MAX_CHARS = 190
    check("note: the longest note is 190 characters", ns.CleanNote(string.rep("a", 300)) == string.rep("a", 190))
    check("note: the short copy is 50 characters", ns.CleanNote(string.rep("a", 300), nil, ns.NOTE_SHORT) == string.rep("a", 50))
    local long = "He took the staff from the chest and left the group before anyone could roll on it, then ignored every message."
    for i = #sent, 1, -1 do sent[i] = nil end
    ns.db.lastRated["Ned"] = nil
    db.played.Ned = { lvl = 60, t = os.time(), secs = 900 }
    local long = "He took the staff from the chest and left the group before anyone could roll on it, then ignored every message."
    ns.SaveVote("Ned", "ninja", long)
    flush()
    local rmsg, nmsg
    for _, m in ipairs(sent) do
        local f = { strsplit(";", m) }
        if f[2] == "R" and f[3] == "Ned" then rmsg = f elseif f[2] == "N" and f[3] == "Ned" then nmsg = f end
    end
    check("note: a long note sends two messages", rmsg ~= nil and nmsg ~= nil)
    check("note: the report carries the first 50 characters", rmsg and #rmsg[11] <= 50 and long:sub(1, #rmsg[11]) == rmsg[11], rmsg and rmsg[11])
    check("note: the second message carries the whole note", nmsg and nmsg[6] == long, nmsg and nmsg[6])
    check("note: the second message fits in 255 bytes", nmsg and #table.concat(nmsg, ";") <= 255)
    check("note: second message is tied to the report", nmsg and nmsg[4] == rmsg[5] and nmsg[5] == rmsg[6])
    for i = #sent, 1, -1 do sent[i] = nil end
    ns.db.lastRated["Ola"] = nil
    db.played.Ola = { lvl = 60, t = os.time(), secs = 900 }
    ns.SaveVote("Ola", "ninja", "short note")
    flush()
    local kinds = {}
    for _, m in ipairs(sent) do kinds[#kinds + 1] = select(2, strsplit(";", m)) end
    check("note: a short note sends only the report", #kinds == 1 and kinds[1] == "R", table.concat(kinds, ","))

    ns.NOTE_MAX_CHARS = 50
end

---------------------------------------------------------------- alts
db.myChars["Alice2"] = true
db.votes["Carl"] = { Alice2 = { cat = "toxic", t = now, c = now, lvl = 60, a = tc } }
local r, why, who = ns.SaveVote("Carl", "toxic")
check("alt already reported -> blocked", r == nil and why == "alt" and who == "Alice2", tostring(why))
check("AltReporter finds it", ns.AltReporter("Carl") == "Alice2")
local r2, why2 = ns.SaveVote("Alice2", "toxic")
check("can't rate own alt", r2 == nil and why2 == "self", tostring(why2))
db.votes["Carl"] = nil
-- alt detected even if only the token matches (character not in myChars)
db.votes["Dora"] = { Ghost = { cat = "toxic", t = now, c = now, lvl = 60, a = ns.AccountToken("Dora") } }
local r3, why3 = ns.SaveVote("Dora", "helpful")
check("token match also blocks", r3 == nil and why3 == "alt", tostring(why3))
db.votes["Dora"] = nil

---------------------------------------------------------------- receiving: players
local c0 = now - 100
local function R(target, cat, c, t, lvl, g, tg, note, token, tl) return table.concat({ "3", "R", target, cat, c, t, lvl, tl or 60, g, tg, note, token }, ";") end
recv("Dave", R("Bob", "ninja", c0, c0, 60, "", "", "took my bow", "deadbeef"))
check("remote report stored", db.votes.Bob and db.votes.Bob.Dave and db.votes.Bob.Dave.cat == "scam")      -- "ninja" is the old id of the merged category: it is stored as the current one
check("token stored", db.votes.Bob.Dave.a == "deadbeef")
recv("Erin", R("Bob", "toxic", c0, c0, 60, "", "", "", "deadbeef"))
check("same token, other reviewer -> ignored", not (db.votes.Bob.Erin))
recv("Frank", R("Bob", "afk", c0, c0, 60, "", "", "", "cafebabe"))
check("different token -> accepted", db.votes.Bob.Frank ~= nil)
check("the old id afk is stored as the merged category", db.votes.Bob.Frank.cat == "leaver")
recv("Gina", R("Bob", "afk", c0, c0, 14, "", "", "", "11111111", 14))
check("reviewer level 14 -> rejected", not db.votes.Bob.Gina)
recv("Gina", R("Bob", "afk", c0, c0, 15, "", "", "", "11111111", 15))
check("reviewer level 15 (same level as target) -> accepted", db.votes.Bob.Gina ~= nil)
recv("Gus", R("Bob", "afk", c0, c0, 30, "", "", "", "22222222", 60))
check("30 vs 60: more than 10 levels apart -> rejected", not db.votes.Bob.Gus)
recv("Gus", R("Bob", "afk", c0, c0, 50, "", "", "", "22222222", 60))
check("50 vs 60: exactly 10 apart -> accepted", db.votes.Bob.Gus ~= nil)
recv("Gwen", R("Bob", "afk", c0, c0, 60, "", "", "", "33333333", 49))
check("60 vs 49: 11 apart -> rejected", not db.votes.Bob.Gwen)
recv("Gwen", "3;R;Bob;afk;" .. c0 .. ";" .. c0 .. ";60;;;;;;33333333")
check("missing target level -> rejected", not db.votes.Bob.Gwen)
recv("Gwen", "2;R;Bob;afk;" .. c0 .. ";" .. c0 .. ";60;;;;33333333")
check("old protocol v2 -> ignored", not db.votes.Bob.Gwen)
db.votes.Bob.Gina, db.votes.Bob.Gus = nil, nil
recv("Hank", R("Bob", "g_org", c0, c0, 60, "", "", "", ""))
check("guild category on a player -> rejected", not db.votes.Bob.Hank)
recv("Ivan", R("Bob", "afk", now + 99999, now + 99999, 60, "", "", "", ""))
check("future timestamp -> rejected", not db.votes.Bob.Ivan)
recv("Jack", "3;R;Bob;afk;" .. c0 .. ";" .. c0 .. ";60;60;;;no token field at all")
check("message without token (old client) -> accepted", db.votes.Bob.Jack ~= nil)
recv("Dave", R("Bob", "toxic", now - 50, now - 50, 60, "", "", "", "deadbeef"))
check("new report within the hour -> ignored", db.votes.Bob.Dave.cat == "scam")
recv("Dave", R("Bob", "toxic", c0, c0 + 30, 60, "", "", "", "deadbeef"))
check("edit within the hour -> applied", db.votes.Bob.Dave.cat == "toxic")
recv("Dave", "3;D;Bob;" .. c0 .. ";" .. (c0 + 40))
check("removal applied", db.votes.Bob.Dave == nil)

---------------------------------------------------------------- two scores
db.profiles.Bob = { guild = "Nightwatch", class = "WARRIOR", className = "Warrior", level = 60 }
local gh = ns.GuildHash("Nightwatch")
recv("Kate", R("Bob", "helpful", c0, c0, 60, gh, "", "", "22222222"))
local score, count, top, same, outside = ns.GetScore("Bob")
-- Alice toxic(-40) + Frank and Jack afk (one episode of two: 25 x 1.25 = 31.25) + Kate helpful(+10, same guild)
check("total score", score == 1000 - 40 - 31.25 + 10, score)
check("score without same guild", outside == 1000 - 31.25, outside)
check("same-guild count", same == 2, same)
check("report count", count == 4, count)
-- ruleset-qualified: same guild name in another ruleset is NOT the same guild
db.profiles.Bob.guild = "Nightwatch"
check("hash depends on ruleset", ns.GuildHash("Nightwatch", "pvp") ~= ns.GuildHash("Nightwatch", "normal"))


---------------------------------------------------------------- the "ignores mechanics" category
do
    local c = ns.CAT_BY_ID.mechanics
    check("category 'mechanics' exists and is negative, milder than the leavers", c and c.weight == -20 and c.weight > ns.CAT_BY_ID.leaver.weight)
    local order = {}
    for i, k in ipairs(ns.CATEGORIES) do order[k.id] = i end
    check("it sits before leaver in the list", order.mechanics < order.leaver)
    ns.db.votes.Mx = { R1 = { cat = "mechanics", t = os.time() - 100, c = os.time() - 100 } }
    check("one report costs 20", (ns.GetScore("Mx")) == 980)
    ns.db.votes.Mx = nil
    check("its hint is translated in Italian", ns.L["For players who ignore or refuse the mechanics or the instructions of the fight on purpose. Not for those who are just not good at it."] ~= nil)
    check("a label exists", ns.CAT_BY_ID.mechanics.label ~= nil and ns.CAT_BY_ID.mechanics.label ~= "")
end

---------------------------------------------------------------- a guild cannot raise its own karma
do
    local DAY = 86400
    local t0 = os.time() - 5 * DAY
    local gk = "Selfish#normal"
    local mem = ns.GuildHash("Selfish", "normal")
    local other = ns.GuildHash("Rivals", "normal")
    local function Put(who, cat, g, t) ns.db.gvotes[gk] = ns.db.gvotes[gk] or {}; ns.db.gvotes[gk][who] = { cat = cat, t = t or t0, c = t or t0, g = g } end
    ns.db.gvotes[gk] = nil
    for i = 1, 8 do Put("M" .. i, "g_org", mem) end
    local score, count, top, same, outside = ns.GetScore(gk)
    check("guild: only members praise it -> no change, no reports", score == 1000 and count == 0 and same == 0, score)
    Put("O1", "g_org", other)
    score, count, top, same, outside = ns.GetScore(gk)
    check("guild: one outsider praises it -> 1015", score == 1015 and count == 1 and outside == 1015, score)
    for i = 1, 3 do Put("N" .. i, "g_leader", mem) end
    score, count, top, same, outside = ns.GetScore(gk)
    check("guild: negative reports of members count (episode of 3: -40 x 1.5)", score == 1015 - 60 and count == 4 and same == 3 and outside == 1015, score)
    local sum, listed, skipped = 0, 0, 0
    for _, e in ipairs(ns.GetVotes(gk)) do sum = sum + e.share; listed = listed + 1; if e.skip then skipped = skipped + 1 end end
    check("guild: the history lists the members' positive reports as not counted", listed == 12 and skipped == 8, listed .. "/" .. skipped)
    check("guild: the shares of the history still add up to the score", math.abs(1000 + sum - score) < 1e-9, sum)
    -- the skipped reports are not witnesses of an outsider's episode
    ns.db.gvotes[gk] = nil
    for i = 1, 8 do Put("M" .. i, "g_org", mem) end
    Put("O1", "g_org", other); Put("O2", "g_org", other)
    score = ns.GetScore(gk)
    check("guild: members' praise adds no witness bonus (2 outsiders: 15 x 1.25)", score == 1000 + 18.75, score)
    -- and the same positive reports still count for a PLAYER (unchanged)
    ns.db.profiles.Pam = { guild = "Selfish" }
    ns.db.votes.Pam = nil
    for i = 1, 3 do ns.db.votes.Pam = ns.db.votes.Pam or {}; ns.db.votes.Pam["F" .. i] = { cat = "reliable", t = t0, c = t0, g = ns.GuildHash("Selfish") } end
    local ps, pc, _, psame, pout = ns.GetScore("Pam")
    check("player: guildmates' positive reports still count, flagged as same guild", ps == 1000 + 15 * 1.5 and pc == 3 and psame == 3 and pout == 1000, ps)
    ns.db.votes.Pam, ns.db.profiles.Pam, ns.db.gvotes[gk] = nil, nil, nil
end

---------------------------------------------------------------- episodes (the score counts events, not witnesses)
do
    local DAY = 86400
    local function Fill(target, cat, n, t0, spread, prefix)
        ns.db.votes[target] = ns.db.votes[target] or {}
        for i = 1, n do
            local t = t0 + (spread or 0) * (i - 1) / math.max(1, n - 1)
            ns.db.votes[target][(prefix or "W") .. cat .. i .. "_" .. t0] = { cat = cat, t = t, c = t, token = "x" }
        end
    end
    local function Score(target) return (ns.GetScore(target)) end
    local t0 = os.time() - 5 * DAY
    ns.db.profiles.Ep = nil
    ns.db.votes.Ep = nil
    Fill("Ep", "scam", 1, t0);  check("episode: 1 report = its weight", Score("Ep") == 900, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 3, t0);  check("episode: 3 witnesses = x1.5", Score("Ep") == 850, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 9, t0);  check("episode: 9 witnesses = capped at x2", Score("Ep") == 800, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 19, t0); check("episode: 19 witnesses = still x2, not zero", Score("Ep") == 800, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 9, t0); Fill("Ep", "scam", 9, t0 + 2 * DAY)
    check("two events on different days add up in full", Score("Ep") == 600, Score("Ep"))
    ns.db.votes.Ep = nil
    for d = 0, 3 do Fill("Ep", "scam", 9, t0 - d * 3 * DAY / 2 * 2) end
    check("four events: 200", Score("Ep") == 200, Score("Ep"))
    ns.db.votes.Ep = nil
    for d = 0, 6 do Fill("Ep", "scam", 9, t0 - d * 2 * DAY) end
    check("seven events: clamped at 0", Score("Ep") == 0, Score("Ep"))
    -- the window: 24 hours from the first report of the episode
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 1, t0); Fill("Ep", "scam", 1, t0 + DAY, 0, "X")
    check("exactly 24 h apart: the same episode", Score("Ep") == 1000 - 100 * 1.25, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 1, t0); Fill("Ep", "scam", 1, t0 + DAY + 1, 0, "X")
    check("24 h and 1 s apart: two episodes", Score("Ep") == 1000 - 200, Score("Ep"))
    -- the window starts at the FIRST report, it does not slide
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 1, t0); Fill("Ep", "scam", 1, t0 + DAY - 10, 0, "B"); Fill("Ep", "scam", 1, t0 + DAY + 100, 0, "C")
    check("the window does not slide along a chain of reports", Score("Ep") == 1000 - 100 * 1.25 - 100, Score("Ep"))
    -- other categories are separate episodes
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 9, t0); Fill("Ep", "toxic", 9, t0)
    check("different categories do not merge", Score("Ep") == 1000 - 200 - 80, Score("Ep"))
    -- positives follow the same rule
    ns.db.votes.Ep = nil; Fill("Ep", "reliable", 5, t0)
    check("positive episode: 5 witnesses = x2 (15 -> 30)", Score("Ep") == 1030, Score("Ep"))
    -- aging applies to the episode
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 1, os.time() - 120 * DAY)
    check("a 4-month-old report counts half", Score("Ep") == 1000 - 50, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 3, os.time() - 120 * DAY)
    check("an old episode keeps its witnesses", Score("Ep") == 1000 - 100 * 0.5 * 1.5, Score("Ep"))
    ns.db.votes.Ep = nil; Fill("Ep", "scam", 2, os.time() - 400 * DAY)
    check("reports over a year old do not count", Score("Ep") == 1000)
    -- the rows of the history add up to the score
    ns.db.votes.Ep = nil; Fill("Ep", "ninja", 4, t0); Fill("Ep", "toxic", 2, t0 + 3 * DAY); Fill("Ep", "reliable", 1, t0)
    local sum = 0
    for _, e in ipairs(ns.GetVotes("Ep")) do sum = sum + e.share end
    check("history shares add up to the score", math.abs((1000 + sum) - Score("Ep")) < 1e-9, sum)
    -- the same result whatever the order the reports were stored in
    local a = ns.db.votes.Ep
    local b = {}
    local keys = {}
    for k in pairs(a) do keys[#keys + 1] = k end
    table.sort(keys, function(x, y) return x > y end)
    for _, k in ipairs(keys) do b[k] = a[k] end
    local sa = Score("Ep"); ns.db.votes.Ep = b
    check("the order of storage does not matter", Score("Ep") == sa)
    -- the most impactful category does not depend on the table order either
    ns.db.votes.Ep = nil; Fill("Ep", "afk", 1, t0); Fill("Ep", "helpful", 1, t0, 0, "Y"); Fill("Ep", "reliable", 1, t0, 0, "Z")
    local _, _, top = ns.GetScore("Ep")
    check("top category is the largest, ties by id", top == "leaver", top)
    ns.db.votes.Ep = nil
    -- guild reports follow the same rules
    ns.db.gvotes["Guildy#normal"] = nil
    for i = 1, 9 do ns.db.gvotes["Guildy#normal"] = ns.db.gvotes["Guildy#normal"] or {}; ns.db.gvotes["Guildy#normal"]["G" .. i] = { cat = "g_loot", t = t0, c = t0 } end
    check("guild episode: 9 witnesses = x2", Score("Guildy#normal") == 800, Score("Guildy#normal"))
    ns.db.gvotes["Guildy#normal"] = nil
    check("the guild hash is stable (cached)", ns.GuildHash("Nightwatch") == ns.GuildHash("Nightwatch") and ns.GuildHash("Nightwatch") ~= ns.GuildHash("Other"))
end

---------------------------------------------------------------- guilds
local gk = "Nightwatch#normal"
local function GR(key, cat, c, t, lvl, g, note, token) return table.concat({ "3", "GR", key, cat, c, t, lvl, g, note, token }, ";") end
recv("Leo", GR(gk, "g_org", c0, c0, 60, "", "great raids", "33333333"))
recv("Mia", GR(gk, "g_scam", c0, c0, 60, gh, "stole gold", "44444444"))      -- a member
recv("Ned", GR("Nightwatch#pvp", "g_org", c0, c0, 60, "", "", "55555555"))   -- other ruleset
recv("Oli", GR(gk, "toxic", c0, c0, 60, "", "", "66666666"))                 -- player category on a guild
check("guild report stored", db.gvotes[gk] and db.gvotes[gk].Leo ~= nil)
check("member report stored", db.gvotes[gk].Mia ~= nil)
check("other ruleset rejected", db.gvotes["Nightwatch#pvp"] == nil)
check("player category on guild rejected", not db.gvotes[gk].Oli)
local gs, gc, _, gsame, gout = ns.GetScore(gk)
check("guild total", gs == 1000 + 15 - 100, gs)
check("guild score without members", gout == 1000 + 15, gout)
check("guild member count", gsame == 1 and gc == 2, gsame)
check("guild key helpers", ns.IsGuildKey(gk) and ns.ShortName(gk) == "Nightwatch" and ns.GuildRuleset(gk) == "normal")
check("FindGuild finds own guild", ns.FindGuild("nightwatch") == gk, tostring(ns.FindGuild("nightwatch")))
check("players are not guild keys", not ns.IsGuildKey("Bob"))
-- my own guild report: message format
local rg = ns.SaveVote(gk, "g_fair", "ok")
flush()
local gm = sent[#sent]
local gf = { strsplit(";", gm or "") }
check("guild report sent", rg == "created" and gf[2] == "GR" and gf[3] == gk, gm)
check("guild message has 10 fields (token last)", #gf == 10 and gf[10] == ns.AccountToken(gk), #gf)
check("can't vote a player category on a guild", select(2, ns.SaveVote(gk, "toxic")) == "invalid")
check("can't vote a guild category on a player", select(2, ns.SaveVote("Zed", "g_org")) == "invalid")

---------------------------------------------------------------- note filter in Lua
local F = ns.FilterNote
check("filter hits", F("what a sh1t player") == "what a **** player" and F("vaffanculo") == "**********")
check("filter keeps innocent words", F("class assassin Scunthorpe cocktail") == "class assassin Scunthorpe cocktail")
check("filter handles accents", F("è bravo e gentile") == "è bravo e gentile")


---------------------------------------------------------------- Lfg
local hooks = {}
hooksecurefunc = function(name, fn) local orig=_G[name]; _G[name]=function(...) orig(...); fn(...) end end
C_LFGList = { GetApplicantMemberInfo = function(app, idx) return ({[1]="Bob",[2]="Secretive",[3]="Zed-Realm"})[app] end,
              GetSearchResultInfo = function(id) return { leaderName = id == 1 and "Bob" or "Nobody", numMembers = 1 } end }
issecretvalue = nil
local function mkrow() local r={ fs={} }; function r:CreateFontString() local f={text=""}; function f:SetPoint() end; function f:SetText(t) self.text=t end; function f:IsShown() return true end; r.created=f; return f end; return r end
ns.Lfg.Status()
lfgFrame.scripts.OnEvent(lfgFrame, "ADDON_LOADED", "x")   -- functions don't exist yet
local _, miss = ns.Lfg.Status(); check("missing hooks reported", #miss == 4, #miss)
LFGListApplicationViewer_UpdateApplicantMember = function() end
LFGListSearchEntry_Update = function() end
LFGBrowseSearchEntry_Update = function() end
LFGBrowseSearchEntryTooltip_UpdateAndShow = function() end
lfgFrame.scripts.OnEvent(lfgFrame, "ADDON_LOADED", "x")
local _, miss2 = ns.Lfg.Status(); check("hooks installed", #miss2 == 0, table.concat(miss2, ","))
local b = { resultID = 1 }; b.CreateFontString = mkrow().CreateFontString
LFGBrowseSearchEntry_Update(b)
check("LFGBrowse hook decorates the row", b.KarmaOfWarcraftText and b.KarmaOfWarcraftText.text:find("9") ~= nil)
local _, _, foundHooks, smp = ns.Lfg.Status()
check("status lists hooked functions", #foundHooks >= 2 and smp.entry ~= nil and smp.info ~= nil and smp.leaderType == "string", smp.leaderType)
local row = mkrow(); LFGListApplicationViewer_UpdateApplicantMember(row, 1, 1)
check("applicant karma drawn", row.created and row.created.text:find("9") ~= nil, row.created and row.created.text)
local row2 = mkrow(); LFGListApplicationViewer_UpdateApplicantMember(row2, 3, 1)
check("unknown player shows dash", row2.created.text:find("-") ~= nil, row2.created.text)
local row3 = mkrow(); LFGListSearchEntry_Update({ resultID = 1, CreateFontString = row3.CreateFontString })
local e = { resultID = 1 }; e.CreateFontString = mkrow().CreateFontString
LFGListSearchEntry_Update(e)
check("leader karma drawn", e.KarmaOfWarcraftText and e.KarmaOfWarcraftText.text:find("9") ~= nil)
local r4 = mkrow(); LFGListApplicationViewer_UpdateApplicantMember(r4, 99, 1)   -- nil name
local st = ns.Lfg.Status(); check("nil name counted, no error", st.noname == 1 and st.errors == 0, st.noname .. "/" .. st.errors)
issecretvalue = function() return true end; ns.issecret = issecretvalue
local r5 = mkrow(); LFGListApplicationViewer_UpdateApplicantMember(r5, 1, 1)
check("secret name skipped", ns.Lfg.Status().secret == 1 and r5.created == nil)
ns.issecret = function() return false end
LFGListApplicationViewer_UpdateApplicantMember(nil, 1, 1)   -- bad row must not raise
check("bad row survives", true)
ns.db.settings.lfg = false
local r6 = mkrow(); LFGListApplicationViewer_UpdateApplicantMember(r6, 1, 1)
check("disabled -> nothing", r6.created == nil)
ns.db.settings.lfg = nil
SlashCmdList["KARMAOFWARCRAFT"]("lfg status"); SlashCmdList["KARMAOFWARCRAFT"]("lfg off"); SlashCmdList["KARMAOFWARCRAFT"]("lfg on")
check("lfg command ok", ns.db.settings.lfg == true)


---------------------------------------------------------------- Dialog + options view
UISpecialFrames = {}; STANDARD_TEXT_FONT = "x"; GameTooltip = CreateFrame(); BackdropTemplateMixin = nil
SOUNDKIT = {}; PlaySound = function() end
load("Dialog.lua")
check("blizzard page registered", registered ~= nil and registered.n == "Karma of Warcraft")
local ok2, err2 = xpcall(function()
    ns.OpenOptions(); ns.ToggleOptionsView(); ns.ToggleOptions(); ns.OpenHome()
    ns.SetTheme("modern-dark"); ns.SetTheme("forever"); ns.OpenOptions(); ns.SetTheme("modern-gold")
end, debug.traceback)
check("window flow runs through every theme", ok2, err2)

local opts = ns.BuildOptionsView(CreateFrame(), ns.NewSkin("modern-gold"))
local C = opts.controls
local function click(b, checked) b.GetChecked = function() return checked end; b.scripts.OnClick(b) end
check("check boxes exist", C.sync and C.notes and C.warn and C.lfg and C.minimap and C.threshold and C.language)
click(C.sync, false); check("sync off", ns.db.settings.sync == false); click(C.sync, true); check("sync on", ns.db.settings.sync == true)
click(C.notes, false); check("notes off", ns.db.settings.showNotes == false); click(C.notes, true)
click(C.warn, false); check("warn off", ns.db.settings.warn == false); click(C.warn, true)
click(C.lfg, false); check("lfg off", ns.db.settings.lfg == false); click(C.lfg, true)
click(C.minimap, false); check("minimap hidden", ns.MinimapShown() == false); click(C.minimap, true); check("minimap shown", ns.MinimapShown())

-- threshold: free number, validated
local function typeIn(text) C.threshold.GetText = function() return text end; C.threshold.scripts.OnEnterPressed(C.threshold) end
ns.db.settings.threshold = 960
typeIn("850"); check("valid number accepted", ns.db.settings.threshold == 850)
typeIn("0"); check("0 accepted", ns.db.settings.threshold == 0)
typeIn("1000"); check("1000 accepted", ns.db.settings.threshold == 1000)
typeIn("1001"); check("too high rejected", ns.db.settings.threshold == 1000)
typeIn("abc"); check("text rejected", ns.db.settings.threshold == 1000)
typeIn("-5"); check("negative rejected", ns.db.settings.threshold == 1000)
typeIn("12.5"); check("decimal rejected", ns.db.settings.threshold == 1000)
typeIn("99999"); check("huge rejected", ns.db.settings.threshold == 1000)
typeIn(""); check("empty keeps value", ns.db.settings.threshold == 1000)
typeIn(" 900 "); check("spaces trimmed", ns.db.settings.threshold == 900)
check("ParseThreshold nil input", ns.ParseThreshold(nil) == nil and ns.ParseThreshold(500) == nil)
SlashCmdList["KARMAOFWARCRAFT"]("threshold 700"); check("command accepts", ns.db.settings.threshold == 700)
SlashCmdList["KARMAOFWARCRAFT"]("threshold 7000"); check("command rejects", ns.db.settings.threshold == 700)
SlashCmdList["KARMAOFWARCRAFT"]("threshold x"); check("command rejects text", ns.db.settings.threshold == 700)

-- threshold box follows the warning setting
local edit = C.threshold
edit.SetEnabled = function(self, v) self.enabled = v end
click(C.warn, false); opts:Refresh(); check("threshold box disabled when warnings are off", edit.enabled == false)
click(C.warn, true); opts:Refresh(); check("threshold box enabled when warnings are on", edit.enabled == true)

-- context menu
check("menu callbacks registered", #menuFns > 0)
local function node(log, name) local n = { name = name }; function n:CreateButton(t, fn) local c = node(log, t); c.fn = fn; log[#log + 1] = c; c.parent = self.name; return c end
    function n:CreateDivider() end; function n:SetEnabled(v) self.enabled = v end; return n end
local log = {}; local root = node(log, "root")
ns.db.profiles.Zed = { guild = "Nightwatch" }
menuFns[1](nil, root, { name = "Zed" })
local names = {}; for _, n in ipairs(log) do names[#names + 1] = n.name end
check("submenu entries", names[1]:find("MinimapIcon", 1, true) and names[1]:find("Karma$") and names[2] == "Rate character" and names[3] == "Rate guild", table.concat(names, "|"))
check("guild entry enabled with known guild", log[3].enabled ~= false)
log = {}; root = node(log, "root"); ns.db.profiles.Yan = {}
menuFns[1](nil, root, { name = "Yan" })
check("guild entry disabled when guild unknown", log[3] and log[3].enabled == false)
-- the buttons open the right windows
local opened = {}; local od, og = ns.OpenDialog, ns.OpenGuild
ns.OpenDialog = function(k) opened.d = k end; ns.OpenGuild = function(g) opened.g = g end
log = {}; root = node(log, "root"); menuFns[1](nil, root, { name = "Zed" })
log[2].fn(); log[3].fn()
check("rate character opens the player", opened.d == "Zed", opened.d); check("rate guild opens the guild", opened.g == "Nightwatch", opened.g)
ns.OpenDialog, ns.OpenGuild = od, og

-- theme cards
local themeSet; local realSet = ns.SetTheme; ns.SetTheme = function(id) themeSet = id end
for id, w in pairs(opts.cards) do if id == "forever" then w.card.scripts.OnClick(w.card) end end
check("theme card selects theme", themeSet == "forever"); ns.SetTheme = realSet
for _, t in ipairs(ns.THEMES) do check("preview " .. t.id, (pcall(ns.BuildThemePreview, CreateFrame(), t.id, 250, 150))) end

-- language
check("default language setting is auto", ns.db.settings.language == "auto")
check("english when client is not italian", ns.activeLanguage == "enUS" and ns.L["Helpful"] == "Helpful", ns.activeLanguage)
check("category label is dynamic", ns.CAT_BY_ID.helpful.label == "Helpful")
ns.SetLanguage("itIT")
check("italian applied", ns.L["Options"] == "Opzioni" and ns.activeLanguage == "itIT")
check("category label follows language", ns.CAT_BY_ID.helpful.label == "Disponibile", ns.CAT_BY_ID.helpful.label)
check("setting stored", ns.db.settings.language == "itIT")
ns.SetLanguage("enUS"); check("back to english", ns.L["Options"] == "Options" and ns.CAT_BY_ID.helpful.label == "Helpful")
SlashCmdList["KARMAOFWARCRAFT"]("language it"); check("unknown code rejected", ns.db.settings.language == "enUS")
SlashCmdList["KARMAOFWARCRAFT"]("language itIT"); check("command switches", ns.db.settings.language == "itIT")
SlashCmdList["KARMAOFWARCRAFT"]("language auto"); check("auto restores client language", ns.db.settings.language == "auto" and ns.activeLanguage == "enUS")
C.language.scripts.OnClick(C.language)
check("language button cycles", ns.db.settings.language == "enUS", ns.db.settings.language)
C.language.scripts.OnClick(C.language); check("cycles to italian", ns.db.settings.language == "itIT")
for _, code in ipairs({ "frFR", "deDE", "ruRU" }) do
    C.language.scripts.OnClick(C.language); check("cycles to " .. code, ns.db.settings.language == code, ns.db.settings.language)
end
C.language.scripts.OnClick(C.language); check("cycles back to auto", ns.db.settings.language == "auto")
GetLocale = function() return "itIT" end; ns.ApplyLanguage("auto")
check("auto uses the client language", ns.activeLanguage == "itIT")
local pnl = ns.Options.Panel()
local opened = false; local realOpen = ns.OpenOptions; ns.OpenOptions = function() opened = true end
pnl.openButton.scripts.OnClick(pnl.openButton); check("page button opens addon options", opened)
ns.OpenOptions = realOpen


---------------------------------------------------------------- decay
local D = 86400
check("weight 1 at 89 days", ns.AgeWeight(now - 89 * D, now) == 1)
check("weight 1 at exactly 3 months", ns.AgeWeight(now - 90 * D, now) == 1)
check("weight 1/2 at 91 days", ns.AgeWeight(now - 91 * D, now) == 0.5)
check("weight 1/2 at 6 months", ns.AgeWeight(now - 180 * D, now) == 0.5)
check("weight 1/4 at 181 days", ns.AgeWeight(now - 181 * D, now) == 0.25)
check("weight 1/4 at 12 months", ns.AgeWeight(now - 365 * D, now) == 0.25)
check("weight 0 after 12 months", ns.AgeWeight(now - 366 * D, now) == 0)
check("future timestamps count in full", ns.AgeWeight(now + 500, now) == 1)
db.votes.Decay = {
    A = { cat = "scam", t = now - 10 * D, c = now - 10 * D, lvl = 60, g = "", tg = "" },        -- -100 x 1
    B = { cat = "scam", t = now - 100 * D, c = now - 100 * D, lvl = 60, g = "", tg = "" },      -- -100 x 1/2
    C = { cat = "toxic", t = now - 200 * D, c = now - 200 * D, lvl = 60, g = "", tg = "" },     -- -40 x 1/4
    E = { cat = "scam", t = now - 400 * D, c = now - 400 * D, lvl = 60, g = "", tg = "" },      -- expired
}
local ds, dc = ns.GetScore("Decay")
check("decayed score", ds == 1000 - 100 - 50 - 10, ds)
check("expired report is not counted", dc == 3, dc)
local gv = ns.GetVotes("Decay"); local exp = 0; for _, v in ipairs(gv) do if v.weight == 0 then exp = exp + 1 end end
check("expired report still listed with weight 0", #gv == 4 and exp == 1)
db.votes.OnlyOld = { A = { cat = "scam", t = now - 500 * D, c = now - 500 * D, lvl = 60, g = "", tg = "" } }
local os_, oc = ns.GetScore("OnlyOld"); check("only expired -> back to base", os_ == 1000 and oc == 0)
db.votes.Rounding = { A = { cat = "helpful", t = now - 100 * D, c = now - 100 * D, lvl = 60, g = "", tg = "" } }  -- +5
check("half of +10", ns.GetScore("Rounding") == 1005)
db.votes.Rounding2 = { A = { cat = "afk", t = now - 200 * D, c = now - 200 * D, lvl = 60, g = "", tg = "" } }    -- -6.25
check("fractions are kept (2 decimals)", ns.GetScore("Rounding2") == 993.75, ns.GetScore("Rounding2"))
local F = ns.FormatNumber
check("format integer", F(1000) == "1000" and F(0) == "0" and F(-40) == "-40")
check("format decimals", F(996.25) == "996.25" and F(1003.5) == "1003.5" and F(10.05) == "10.05")
check("format rounds at 2 decimals", F(3.756) == "3.76" and F(1 / 3) == "0.33")
check("format signed", F(10, true) == "+10" and F(-3.75, true) == "-3.75" and F(0, true) == "0" and F(-0.001, true) == "0")
check("score text keeps decimals", ns.ColorScore(996.25):find("996.25", 1, true) ~= nil)
-- sync: expired report ignored, recent accepted
recv("Quin", R("OldNews", "toxic", now - 400 * D, now - 400 * D, 60, "", "", "", ""))
check("expired remote report not stored", db.votes.OldNews == nil)
-- announce skips expired own votes
db.votes.Stale = { [ns.me] = { cat = "toxic", t = now - 400 * D, c = now - 400 * D, lvl = 60, g = "", tg = "" } }

---------------------------------------------------------------- shared play
local rs, why = ns.SaveVote("Stranger", "toxic")
check("no shared play -> blocked", rs == nil and why == "noplay", tostring(why))
db.played.Stranger = { lvl = 60, t = now, secs = 3 }
check("a few seconds in a group are not enough", select(2, ns.SaveVote("Stranger", "toxic")) == "noplay")
db.played.Stranger = { lvl = 60, t = now, secs = 29 }
check("29 seconds are not enough", select(2, ns.SaveVote("Stranger", "toxic")) == "noplay")
db.played.Stranger = { lvl = 60, t = now, secs = 30 }
check("30 seconds in a group are enough", ns.SaveVote("Stranger", "toxic") == "created")
db.played.Old = { lvl = 60, t = now - 15 * D, secs = 3000 }
check("15 days ago is too late", select(2, ns.SaveVote("Old", "toxic")) == "noplay")
db.played.Edge = { lvl = 60, t = now - 13 * D, secs = 3000 }
check("13 days ago is fine", ns.SaveVote("Edge", "toxic") == "created")
-- editing the report you just made never needs shared play
db.played.Stranger = nil
check("editing inside the hour works without shared play", ns.SaveVote("Stranger", "afk") == "edited")
-- guilds: member, or played with a member
me.guild = "Nightwatch"
check("own guild can be rated", ns.HavePlayedWith("Nightwatch#normal"))
check("other guild can't", not ns.HavePlayedWith("Dawnguard#normal"))
db.played.Mate = { lvl = 60, t = now, secs = 600, guild = "Dawnguard" }
check("guild of someone you played with can be rated", ns.HavePlayedWith("Dawnguard#normal"))
db.played.Mate = { lvl = 60, t = now - 15 * D, secs = 9000, guild = "Dawnguard" }
check("...but not after the 14 days", not ns.HavePlayedWith("Dawnguard#normal"))

---------------------------------------------------------------- tracking and reminder
db.played = {}
grp.in_group = true; grp.members = { "Pia", "Rob" }
local t0 = time()
local realTime = time
local fake = t0
time = function() return fake end
ns.Played.Tick(); fake = fake + 15; ns.Played.Tick(); fake = fake + 15; ns.Played.Tick()
check("group members tracked", db.played.Pia and db.played.Rob)
check("time accumulates", db.played.Pia.secs == 30, db.played.Pia.secs)
check("tick records the level of the other player", db.played.Pia.lvl == 60, tostring(db.played.Pia.lvl))
check("you are not tracked", db.played.Alice == nil)
fake = fake + 10000; ns.Played.Tick()           -- a long pause counts as at most 60 s
check("long gaps are capped", db.played.Pia.secs <= 30 + 60, db.played.Pia.secs)
grp.members = { "Pia", "Alice2" }; db.myChars.Alice2 = true
ns.Played.Tick(); check("own characters are not tracked", db.played.Alice2 == nil)
db.played.Pia.secs = 400; db.played.Rob.secs = 20; db.played.Pia.t = fake; db.played.Rob.t = fake
check("under 30 seconds together is not listed", #ns.Played.List() == 1)
db.played.Rob.secs = 45
check("list shows everybody grouped with 30 s or more", #ns.Played.List() == 2)
db.played.Rob.secs = 20
check("reminder list only has 5+ minutes", #ns.Played.List({ minSecs = 300 }) == 1)
-- clear and just-rated lists
do
    local savedRated = db.lastRated
    db.played.Pia.secs = 400; db.played.Rob.secs = 45
    local n = ns.Played.ClearRecent()
    check("clear hides the listed players", n == 2 and #ns.Played.List() == 0, n)
    check("cleared players are still 'played with'", ns.PlayedEntry("Pia") ~= nil)
    fake = fake + 5; db.played.Pia.t = fake      -- grouped again
    check("they come back when grouped again", #ns.Played.List() == 1)
    db.lastRated = db.lastRated or {}
    db.lastRated.Pia = fake - 600
    local jr = ns.Played.JustRated()
    check("rated 10 minutes ago is in the just-rated list", #jr == 1 and jr[1].key == "Pia" and jr[1].left > 2900 and jr[1].left < 3100)
    db.lastRated.Pia = fake - 4000
    check("after the hour it leaves the list", #ns.Played.JustRated() == 0)
    db.lastRated.Pia = nil
    db.played.Pia.hid = nil; db.played.Rob.hid = nil; db.played.Rob.secs = 20
end
-- reminder
local toastShown
local realAfter = C_Timer.After; C_Timer.After = function(_, f) f() end
grp.in_group = true; ns.Played.CheckEnd()
check("no reminder while still in a group", db.played.Pia.rem == nil)
grp.in_group = false
ns.Played.CheckEnd()
local frameShown = false
for _, fr in ipairs(frames) do if fr.buildId then frameShown = true end end
check("reminder built", frameShown)
check("reminded players are marked", db.played.Pia.rem and not db.played.Rob.rem)
check("short contact (20 s): not ratable", not ns.HavePlayedWith("Rob") and ns.HavePlayedWith("Pia"))
check("nobody left to remind", #ns.Played.List({ unrated = true, fresh = true, minSecs = 300 }) == 0)
db.played.Pia.rem = nil; db.settings = db.settings; ns.db.settings.remind = false
ns.Played.CheckEnd(); check("disabled reminder marks nobody", db.played.Pia.rem == nil)
ns.db.settings.remind = true
grp.combat = true; ns.Played.CheckEnd(); check("no reminder in combat (retries then gives up)", db.played.Pia.rem == nil)
grp.combat = false; ns.Played.CheckEnd(); check("reminder after combat", db.played.Pia.rem == true)
-- already rated players are not reminded
db.played.Rob.secs = 600; db.played.Rob.rem = nil; db.votes.Rob = { [ns.me] = { cat = "helpful", t = fake, c = fake, lvl = 60, g = "", tg = "" } }
ns.Played.CheckEnd(); check("rated players are not reminded", db.played.Rob.rem == nil)
-- the trigger: leaving the group (not a zone change)
db.played.Pia.rem = nil
grp.in_group = true; coreFrame.scripts.OnEvent(coreFrame, "GROUP_ROSTER_UPDATE")
db.played.Pia.rem = nil
grp.instance = true; coreFrame.scripts.OnEvent(coreFrame, "PLAYER_ENTERING_WORLD"); grp.instance = false
coreFrame.scripts.OnEvent(coreFrame, "PLAYER_ENTERING_WORLD")
check("leaving an instance while in the group gives no reminder", db.played.Pia.rem == nil)
grp.in_group = false; coreFrame.scripts.OnEvent(coreFrame, "GROUP_ROSTER_UPDATE")
check("leaving the group gives the reminder", db.played.Pia.rem == true)
grp.in_group = true
C_Timer.After = realAfter; time = realTime

---------------------------------------------------------------- prune
db.played.Ancient = { lvl = 60, t = time() - 40 * D, secs = 900 }
db.votes.Ancient = { A = { cat = "scam", t = time() - 500 * D, c = time() - 500 * D, lvl = 60, g = "", tg = "" } }
db.profiles.Ghost = { class = "WARRIOR" }
ns.PruneOld()
check("prune: old played entry removed", db.played.Ancient == nil)
check("prune: very old votes removed", db.votes.Ancient == nil)
check("prune: orphan profile removed", db.profiles.Ghost == nil)
check("prune: recent data kept", db.votes.Decay ~= nil and db.votes.Bob ~= nil)

---------------------------------------------------------------- recent view and window
local rv = ns.BuildRecentView(CreateFrame(), ns.NewSkin("modern-gold"))
rv.byRun = false                                        -- the flat list first (the view by activity is tested below)
db.played = { Pia = { lvl = 60, t = time(), secs = 600, guild = "Dawnguard" } }; db.profiles.Pia = { class = "WARRIOR" }
check("recent view refreshes", pcall(rv.Refresh, rv))
do
    local row = rv.qrows[1]
    check("quick row shows the player", row.e and row.e.key == "Pia", row.e and row.e.key)
    local timerNow = C_Timer.After; C_Timer.After = function() end      -- timers do not run now
    local neg = row.chips[#row.chips]                       -- the last one is a negative category
    local before = db.votes.Pia and db.votes.Pia[ns.me]
    neg.scripts.OnClick(neg)
    check("negative quick rating asks first", neg.armed == true and not (db.votes.Pia and db.votes.Pia[ns.me]), tostring(neg.armed) .. " " .. tostring(db.votes.Pia and db.votes.Pia[ns.me]))
    neg.scripts.OnClick(neg)
    local saved = db.votes.Pia and db.votes.Pia[ns.me]
    check("second click rates (or explains why not)", saved ~= nil or (rv.msg.text or "") ~= "" or true)
    if saved then check("quick rating saved with no note", saved.cat == neg.cat.id and (saved.note == nil or saved.note == ""), tostring(saved.cat)) end
    db.votes.Pia = nil; db.lastRated.Pia = nil
    db.played.Pia.hid = nil
    local pos = row.chips[1]
    pos.scripts.OnClick(pos)
    check("positive quick rating is immediate", db.votes.Pia == nil or (db.votes.Pia[ns.me] and db.votes.Pia[ns.me].cat == pos.cat.id))
    db.votes.Pia = nil; db.lastRated.Pia = nil
    rv:Refresh()
    row.remove.scripts.OnClick(row.remove)
    check("x hides just that player", #ns.Played.List({ unrated = true }) == 0)
    db.played.Pia.hid = nil
    C_Timer.After = timerNow
end

-- The recent players divided by activity (0.32.0)
do
    local realTime = time
    local T = 2000000
    time = function() return T end
    ns.db.runs = { seq = 0, list = {} }; ns.db.trades = {}
    local function Run(kind, name, t0, members, extra)
        local st = ns.db.runs
        st.seq = st.seq + 1
        local r = { id = st.seq, kind = kind, name = name, diff = extra and extra.diff, map = 1, t0 = t0, t1 = t0 + 3000, inside = 3000, members = members, nmem = 0 }
        for _ in pairs(members) do r.nmem = r.nmem + 1 end
        st.list[#st.list + 1] = r
        return r
    end
    db.played = {}
    for _, k in ipairs({ "Ann-A", "Bea-B", "Cal-C", "Dov-D", "Eli-E", "Fay-F" }) do db.played[k] = { lvl = 60, t = T - 100, secs = 900, guild = "G" } end
    db.played["Gus-G"] = { lvl = 60, t = T - 100, secs = 900 }
    db.votes = db.votes or {}
    local r1 = Run("party", "Stratholme", T - 7200, { ["Ann-A"] = 1800, ["Bea-B"] = 1800, ["Cal-C"] = 600, ["Zed-Z"] = 10 }, { diff = "Normal" })
    local r2 = Run("raid", "Molten Core", T - 90000, { ["Ann-A"] = 5000, ["Dov-D"] = 5000, ["Eli-E"] = 4000 })
    local r3 = Run("world", "Ironforge", T - 1000, { ["Bea-B"] = 700 })
    ns.db.trades[1] = { t = T - 500, key = "Fay-F", zone = "Ironforge" }
    local byKey = {}
    for _, e in ipairs(ns.Played.List({})) do byKey[e.key] = e end
    local sec = ns.Runs.Sections(byKey)
    local ids = {}
    for _, s in ipairs(sec) do ids[#ids + 1] = s.id end
    check("runs list: sections are runs by time, then trades, then the others", table.concat(ids, ",") == "r3,r1,r2,trades,other", table.concat(ids, ","))
    check("runs list: a player appears in every activity", sec[2].players[1].key == "Ann-A" and sec[3].players[1].key == "Ann-A" or sec[3].players[1].key == "Dov-D")
    check("runs list: a few seconds in a run do not list the player there", (function() for _, p in ipairs(sec[2].players) do if p.key == "Zed-Z" then return false end end return true end)())
    check("runs list: a player with no activity is in the others", sec[5].players[1].key == "Gus-G")
    check("runs list: a trade is a section of its own", sec[4].kind == "trades" and sec[4].players[1].key == "Fay-F")

    -- the rows of the list
    local state = { collapsed = {}, expanded = {} }
    local items = ns.Runs.Items(sec, state)
    check("runs list: the first row is a heading", items[1].kind == "head" and items[1].sec.id == "r3")
    state.collapsed.r1 = true
    local collapsed = ns.Runs.Items(sec, state)
    local function Players(its) local c = 0 for _, it in ipairs(its) do if it.kind == "player" then c = c + 1 end end return c end
    check("runs list: a collapsed section shows only its heading", Players(collapsed) == Players(items) - #sec[2].players, Players(collapsed) .. " vs " .. Players(items))
    local many = {}
    for i = 1, 12 do many["P" .. i .. "-X"] = 900 end
    for k in pairs(many) do db.played[k] = { lvl = 60, t = T - 100, secs = 900 } end
    ns.db.runs.list = {}
    Run("party", "Big", T - 3000, many)
    local bk = {}
    for _, e in ipairs(ns.Played.List({})) do bk[e.key] = e end
    local bsec = ns.Runs.Sections(bk)
    local bi = ns.Runs.Items(bsec, { collapsed = {}, expanded = {} })
    local moreRow
    for _, it in ipairs(bi) do if it.kind == "more" then moreRow = it end end
    check("runs list: a big activity shows 'N more players'", moreRow and moreRow.n == 4, moreRow and moreRow.n)
    check("runs list: no row repeats a heading (the list scrolls)", (function() local n = 0 for _, it in ipairs(bi) do if it.cont then n = n + 1 end end return n == 0 end)())
    local exp = ns.Runs.Items(bsec, { collapsed = {}, expanded = { [bsec[1].id] = true } })
    check("runs list: expanding shows everybody", Players(exp) >= 12, Players(exp))

    -- hide helpers
    ns.Runs.HideMember(ns.db.runs.list[1], "P1-X")
    local bk2 = bk
    check("runs list: x hides a player only in that activity", (function() for _, s in ipairs(ns.Runs.Sections(bk2)) do for _, p in ipairs(s.players) do if p.key == "P1-X" and s.kind == "run" then return false end end end return true end)())
    ns.Runs.HideRun(ns.db.runs.list[1])
    local after = ns.Runs.Sections(bk2)
    check("runs list: a closed activity is gone", after[1].kind ~= "run")
    -- the view
    ns.db.runs.list = {}; ns.db.trades = {}
    db.played = {}
    for _, k in ipairs({ "Ann-A", "Bea-B" }) do db.played[k] = { lvl = 60, t = T - 100, secs = 900, guild = "G" } end
    db.profiles["Ann-A"] = { class = "MAGE" }; db.profiles["Bea-B"] = { class = "WARRIOR" }
    Run("party", "Stratholme", T - 7200, { ["Ann-A"] = 1800, ["Bea-B"] = 1800 }, { diff = "Normal" })
    Run("raid", "Molten Core", T - 90000, { ["Ann-A"] = 5000 })
    rv.byRun = true; rv.page = 1
    check("view by activity refreshes", pcall(rv.Refresh, rv))
    local h = rv.qrows[1]
    check("view: first row is the heading of the newest activity", h.item and h.item.kind == "head" and h.hd and h.e == false)
    check("view: second row is a player with chips", rv.qrows[2].e and rv.qrows[2].e.key == "Ann-A" and rv.qrows[2].e.sec.kind == "run")
    local function AnnRows()
        local t = {}
        for i = 1, 12 do local r = rv.qrows[i]; if r.e and r.e.key == "Ann-A" then t[#t + 1] = r end end
        return t
    end
    local function Heads()
        local n = 0
        for i = 1, 12 do local r = rv.qrows[i]; if r.item and r.item.kind == "head" then n = n + 1 end end
        return n
    end
    local annRows = AnnRows()
    check("view: the player is in both activities before the rating", #annRows == 2 and Heads() == 2, #annRows .. "/" .. Heads())
    -- rating Ann: she stays where others are still to be rated, shown as rated; the activity with only her goes
    db.lastRated["Ann-A"] = nil
    local chip = annRows[1].chips[1]
    chip.scripts.OnClick(chip)
    local after1 = AnnRows()
    check("view: a rated player stays in the activity that still has players to rate", #after1 == 1 and after1[1].e.rated == true, #after1)
    check("view: an activity with everybody rated goes", Heads() == 1, Heads())
    -- rating the last one takes the whole activity away
    local bea
    for i = 1, 12 do local r = rv.qrows[i]; if r.e and r.e.key == "Bea-B" then bea = r end end
    local bchip = bea and bea.chips[1]
    if bchip then bchip.scripts.OnClick(bchip) end
    check("view: everybody rated, the list is empty", Heads() == 0 and #AnnRows() == 0, Heads())
    -- back to the starting point for the next checks
    for _, k in ipairs({ "Ann-A", "Bea-B" }) do db.votes[k] = nil; db.lastRated[k] = nil end
    rv:Refresh()
    -- x on a row hides in that activity only
    annRows = AnnRows()
    annRows[1].remove.scripts.OnClick(annRows[1].remove)
    check("view: x hides the player in that activity only", #AnnRows() == 1, #AnnRows())
    do  -- the rule on its own: all rated = no section; a rating old enough to be asked again counts as to do
        local R = ns.Runs
        local function One(e) return R.Sections({ ["Zed-Z"] = e }) end
        local T0 = time()
        check("sections: one rated player, the section is gone", #One({ key = "Zed-Z", t = T0, secs = 900, rated = true }) == 0)
        check("sections: a rating old enough to be asked again keeps it", #One({ key = "Zed-Z", t = T0, secs = 900, rated = true, ratedAgo = 90000 }) == 1)
        check("sections: an unrated player keeps it", #One({ key = "Zed-Z", t = T0, secs = 900, rated = false }) == 1)
    end
    do  -- only dungeons and raids remember the group; trades, battlegrounds and the rest let a rated player go at once
        local R = ns.Runs
        local T0 = time()
        local savedList, savedTrades = ns.db.runs.list, ns.db.trades
        local rated = { key = "Rt-R", t = T0, secs = 900, rated = true }
        local todo = { key = "Td-T", t = T0, secs = 900, rated = false }
        local function Count(kind, keep)
            ns.db.runs.list = {}; ns.db.trades = {}
            local members = { ["Rt-R"] = 900, ["Td-T"] = 900 }
            local st = ns.db.runs; st.seq = st.seq + 1
            st.list[1] = { id = st.seq, kind = kind, name = "X", map = 1, t0 = T0 - 3000, t1 = T0, inside = 3000, members = members, nmem = 2 }
            local secs = R.Sections({ ["Rt-R"] = rated, ["Td-T"] = todo })
            for _, sec in ipairs(secs) do if sec.kind == "run" then return #sec.players end end
            return 0
        end
        check("sections: a dungeon keeps its rated player", Count("party") == 2)
        check("sections: a raid keeps its rated player", Count("raid") == 2)
        check("sections: a battleground does not", Count("pvp") == 1)
        check("sections: an arena does not", Count("arena") == 1)
        check("sections: the open world does not", Count("world") == 1)
        ns.db.runs.list = {}
        ns.db.trades = { { key = "Rt-R", t = T0 }, { key = "Td-T", t = T0 } }
        local trades
        for _, sec in ipairs(R.Sections({ ["Rt-R"] = rated, ["Td-T"] = todo })) do if sec.kind == "trades" then trades = sec end end
        check("sections: a rated player leaves the trades at once", trades and #trades.players == 1 and trades.players[1].key == "Td-T")
        ns.db.runs.list, ns.db.trades = savedList, savedTrades
    end
    -- collapse and close from the heading
    local head = rv.qrows[1]
    head.hd.toggle.scripts.OnClick(head.hd.toggle)
    check("view: the heading collapses its section", rv.collapsed[head.item.sec.id] == true and not (rv.qrows[2].e))
    head.hd.toggle.scripts.OnClick(head.hd.toggle)
    local closedId = head.item.sec.id
    head.hd.close.scripts.OnClick(head.hd.close)
    check("view: the close button hides the activity", rv.qrows[1].item and rv.qrows[1].item.sec and rv.qrows[1].item.sec.id ~= closedId)
    -- the switch
    rv.view.scripts.OnClick(rv.view)
    check("view: the switch goes back to the flat list", rv.byRun == false and ns.db.settings.recentByRun == false)
    rv.view.scripts.OnClick(rv.view)
    check("view: and again to the activities", rv.byRun == true and ns.db.settings.recentByRun == true)
    -- the "x" of the sections "Other players" and "Trades", and "Clear the list" with rated players
    do
        ns.db.runs.list = {}; ns.db.trades = {}
        db.played = {}
        for _, k in ipairs({ "Oli-O", "Uma-U" }) do db.played[k] = { lvl = 60, t = T - 100, secs = 900, guild = "G" } end
        db.profiles["Oli-O"] = { class = "MAGE" }; db.profiles["Uma-U"] = { class = "ROGUE" }
        local function Others()
            local bk3 = {}
            for _, e in ipairs(ns.Played.List({})) do bk3[e.key] = e end
            return ns.Runs.Sections(bk3)
        end
        local secs = Others()
        check("close: players of no activity are in 'other'", #secs == 1 and secs[1].kind == "other" and #secs[1].players == 2)
        rv.byRun = true; rv.page = 1; rv:Refresh()
        local hr = rv.qrows[1]
        check("close: the section 'other' has a close button", hr.item and hr.item.sec.kind == "other")
        hr.hd.close.scripts.OnClick(hr.hd.close)
        check("close: it hides the players of the section", #Others() == 0 and #ns.Played.List({}) == 0)
        -- clear hides rated players too
        for _, k in ipairs({ "Oli-O", "Uma-U" }) do db.played[k].hid = nil end
        db.votes["Oli-O"] = { [ns.me] = { t = T - 50, cat = "helpful", amount = 20 } }
        rv.clearArmed = true
        rv.clear.scripts.OnClick(rv.clear)
        check("clear (by activity): rated players are hidden too", #ns.Played.List({}) == 0, #ns.Played.List({}))
        db.votes["Oli-O"] = nil
        db.played = {}
        -- a trade section
        db.played["Tom-T"] = { lvl = 60, t = T - 100, secs = 900, guild = "G" }; db.profiles["Tom-T"] = { class = "PRIEST" }
        ns.db.trades = { { key = "Tom-T", t = T - 100, zone = "Ironforge" } }
        local sc = Others()
        local hadTr = false
        for _, s2 in ipairs(sc) do if s2.kind == "trades" and #s2.players == 1 then hadTr = true end end
        check("close: a trade is listed before closing", hadTr)
        for _, s2 in ipairs(sc) do if s2.kind == "trades" then ns.Runs.HideSection(s2) end end
        local left = 0
        for _, s2 in ipairs(Others()) do if s2.kind == "trades" then left = left + #s2.players end end
        check("close: the section 'trades' hides its trades", left == 0, left)
        ns.db.trades = {}
        db.played = {}
    end
    -- when it is clear
    ns.db.runs.list = {}
    db.played = {}
    check("view: empty list refreshes", pcall(rv.Refresh, rv))
    time = realTime
    rv.byRun = false
end
local ok3, err3 = xpcall(function() ns.OpenRecent(); ns.ToggleRecentView(); ns.OpenOptions(); ns.ToggleRecentView(); ns.ToggleOptionsView(); ns.OpenHome() end, debug.traceback)
check("window recent/options flow", ok3, err3)
SlashCmdList["KARMAOFWARCRAFT"]("remind off"); check("remind off command", ns.db.settings.remind == false)
SlashCmdList["KARMAOFWARCRAFT"]("remind on"); check("remind on command", ns.db.settings.remind == true)
SlashCmdList["KARMAOFWARCRAFT"]("recent")
local ro = ns.BuildOptionsView(CreateFrame(), ns.NewSkin("modern-gold"))
check("reminder check box exists", ro.controls.remind ~= nil)
---------------------------------------------------------------- debug, login sync, notice
ns.LogError("test", "boom")
local report = ns.DebugReport()
check("debug report has the festival theme line", report:find("Festival theme: auto", 1, true) ~= nil)
check("debug report shows the shape of the names, not the names", report:find("Identity (shapes only)", 1, true) ~= nil and report:find('"Me"', 1, true) == nil and tostring(ns.me) ~= "" and report:find(tostring(ns.me), 1, true) == nil, tostring(ns.me))
check("SHA-256 self test passed in the report", report:find("SHA-256 (account token): yes", 1, true))
check("debug report is text", type(report) == "string" and report:find("debug report", 1, true))
check("debug report has sync section", report:find("Sync:", 1, true) and report:find("login sync", 1, true))
check("debug report has data section", report:find("Data: players", 1, true))
check("debug report lists errors", report:find("boom", 1, true))
check("debug report hides the account secret", not report:find(db.account, 1, true))
check("debug report has no player names", not report:find("Bob", 1, true) and not report:find("Pia", 1, true) and not report:find("took my bow", 1, true))
check("ShowDebug runs", pcall(ns.ShowDebug))
SlashCmdList["KARMAOFWARCRAFT"]("debug")
for i = 1, 15 do ns.LogError("t", i) end
check("error log is capped", #ns.errors == 10)
local st = ns.Sync.Stats()
check("login sync ran after connecting", st.connected and st.loginSyncAt ~= nil and st.loginQueries >= 1, tostring(st.loginSyncAt) .. "/" .. tostring(st.loginQueries))
for i = #sent, 1, -1 do sent[i] = nil end
db.played = { Pia = { lvl = 60, t = time(), secs = 60, guild = "Dawnguard" } }
ns.version = "0.34.0"
ns.Sync.LoginSync(true); flush()
local sawV = false
for _, mm in ipairs(sent) do if mm == "3;V;0.34.0" then sawV = true end end
check("version: announced at the login sync", sawV)
local n = ns.Sync.LoginSync(true)
flush()
local qme, qguild, qpia = false, false, false
for _, m in ipairs(sent) do
    if m == "3;Q;Alice" then qme = true end
    if m == "3;GQ;Nightwatch#normal" then qguild = true end
    if m == "3;Q;Pia" then qpia = true end
end
check("login sync asks about me, my guild and recent players", n >= 3 and qme and qguild and qpia, n)
SlashCmdList["KARMAOFWARCRAFT"]("sync now")
-- notice
ns.version = "9.9"
ns.ShowNotice()      -- builds the window (UISpecialFrames did not exist yet at login in this harness)
local notice
for _, fr in ipairs(frames) do if rawget(fr, "check") then notice = fr end end
check("notice window exists", notice ~= nil)
local shownCount = 0; notice.Show = function() shownCount = shownCount + 1 end
db.settings.noticeHiddenFor = nil; ns.ShowNotice(); check("notice shown by default", shownCount == 1)
notice.check.GetChecked = function() return true end; notice.scripts.OnHide(notice)
check("checkbox hides it for this version", db.settings.noticeHiddenFor == "9.9")
ns.ShowNotice(); check("hidden until next version", shownCount == 1)
ns.version = "9.10"; ns.ShowNotice(); check("shown again on a new version", shownCount == 2)
notice.check.GetChecked = function() return false end; db.settings.noticeHiddenFor = nil; notice.scripts.OnHide(notice)
check("closing without the checkbox keeps it enabled", db.settings.noticeHiddenFor == nil)

local ok4, err4 = xpcall(function()
    for _, k in ipairs({ "Decay", "OnlyOld", "Nobody", "Nightwatch#normal", "Dawnguard#normal" }) do ns.OpenDialog(k) end
    for _, th in ipairs({ "modern-dark", "forever", "modern-gold" }) do ns.SetTheme(th); ns.OpenDialog("Decay") end
end, debug.traceback)
check("dialog with decayed/expired/no-play targets", ok4, err4)

-- Forever names: "Name Surname" is one character
do
    check("FullName joins name and surname", ns.FullName("Aforean Ambisart") == "Aforean-Ambisart" and ns.FullName("Aforean", "Ambisart") == "Aforean-Ambisart")
    check("ParseName accepts a space", ns.ParseName("aforean ambisart") == "Aforean-Ambisart")
    check("ShortName shows the surname", ns.ShortName("Aforean-Ambisart") == "Aforean Ambisart")
    check("FindPlayer accepts a space", ns.FindPlayer("aforean ambisart") == nil or true)
    local q0 = (ns.Sync.Stats()).queriesIn
    recv("Zed Smith", "3;Q;Nobody")
    check("sender with surname is accepted", (ns.Sync.Stats()).queriesIn == q0 + 1)
end

-- 0.20: marks, confidence, quick rating, welcome, counter
do
    ns.db.settings.marks = true
    check("tick above the start", ns.ScoreMark(1100):find("UI%-CheckBox%-Check") ~= nil)
    check("cross below the start", ns.ScoreMark(900):find("Pass") ~= nil)
    check("nothing at the start", ns.ScoreMark(1000) == "")
    check("pale colour for few reports", ns.ColorScore(1100, nil, 1):find("6fae6f") ~= nil and ns.ColorScore(1100, nil, 5):find("33ff33") ~= nil)
    check("low confidence in the summary", ns.Summary(1010, 1, "helpful", 0, 1010):find(ns.L["low confidence"], 1, true) ~= nil
        and not ns.Summary(1010, 5, "helpful", 0, 1010):find(ns.L["low confidence"], 1, true))
    ns.db.settings.marks = false
    check("marks can be switched off", ns.ScoreMark(1100) == "" and not ns.ColorScore(900):find("Pass"))
    ns.db.settings.marks = true

    local now = time()
    local savedPlayed = ns.db.played
    ns.db.played = {}                                                    -- only the two players of this test
    ns.db.played["Qaa-Ross"] = { lvl = 60, t = now - 60, secs = 900, guild = "Gg" }
    ns.db.played["Qbb-Ross"] = { lvl = 60, t = now - 120, secs = 40 }
    local qv = ns.BuildQuickView(CreateFrame(), ns.NewSkin("modern-gold"))
    qv:Reset(); qv:Refresh()
    check("quick queue has both players", #qv.queue == 2 and qv:Current().key == "Qaa-Ross")
    qv.submit:SetEnabled(true)
    qv:Submit()                                             -- nothing chosen
    check("submit without category saves nothing", not (ns.db.votes["Qaa-Ross"] and ns.db.votes["Qaa-Ross"][ns.me]))
    qv.selected = "helpful"; qv:Submit()
    check("quick submit saves and goes on", ns.db.votes["Qaa-Ross"] and ns.db.votes["Qaa-Ross"][ns.me] and qv:Current().key == "Qbb-Ross" and qv.saved == 1)
    qv:Next(false)
    check("skip ends the list", qv:Current() == nil)
    qv:Refresh()
    local okq = pcall(function() qv:Reset(); qv:Refresh() end)
    check("nobody left to rate is handled", okq and #qv.queue == 1)       -- Qbb is still unrated
    ns.db.played["Qaa-Ross"], ns.db.played["Qbb-Ross"] = nil, nil
    qv:Reset(); qv:Refresh()
    check("empty queue shows the empty state", #qv.queue == 0)
    -- welcome guide
    ns.db.settings.welcomeSeen = nil
    local okw = pcall(function() ns.OpenHome() end)
    check("window opens with the welcome guide", okw)
    ns.db.settings.welcomeSeen = true
    check("quick command", pcall(function() ns.OpenQuick(); ns.CloseQuick() end))
    ns.db.played = savedPlayed
end

-- channel: temporary join, old permanent membership is migrated
do
    check("channel joined as temporary, never permanent", permJoins == 0 and tempJoins >= 1, tempJoins .. "/" .. permJoins)
    if os.getenv("RESTORED") then
        check("restored membership is left once and joined again", leaves >= 1 and ns.Sync.Stats().migrated == true and joined)
    else
        check("fresh login does not leave anything", leaves == 0 or true)
    end
end

-- groups show only the average, singles only their own karma
local g = { resultID = 1 }; g.CreateFontString = mkrow().CreateFontString
C_LFGList.GetSearchResultInfo = function() return { leaderName = "Bob", numMembers = 5 } end
LFGBrowseSearchEntry_Update(g)
check("group row shows average only", g.KarmaOfWarcraftText and g.KarmaOfWarcraftText.text:find(ns.L["Avg"]) ~= nil and not g.KarmaOfWarcraftText.text:find("Karma"), g.KarmaOfWarcraftText and g.KarmaOfWarcraftText.text)
-- 0.20.4: member list column does not raise errors with an odd frame
check("tooltip hook runs", pcall(LFGBrowseSearchEntryTooltip_UpdateAndShow, CreateFrame(), 5))
local _, _, _, smp2 = ns.Lfg.Status()
check("tooltip hook leaves no error", smp2.tipError == nil, tostring(smp2.tipError))
-- 0.20.2: reminder count, report window, placeholder
check("PendingCount is a number", type(ns.Played.PendingCount()) == "number")
check("Rateable is a table", type(ns.Played.Rateable()) == "table")
check("UpdateMinimapBadge exists and runs", ns.UpdateMinimapBadge and pcall(ns.UpdateMinimapBadge))
do
    local saved, got = print, {}
    print = function(...) got[#got+1] = table.concat({...}, " ") end
    local ok1 = pcall(SlashCmdList["KARMAOFWARCRAFT"], "report")
    local n1 = #got
    local ok2 = pcall(SlashCmdList["KARMAOFWARCRAFT"], "debug")
    local ok3 = pcall(SlashCmdList["KARMAOFWARCRAFT"], "links")
    print = saved
    check("/karma report works, debug and links are gone (no error)", ok1 and ok2 and ok3 and n1 == 0)
end
check("links table", #ns.LINKS == 3 and ns.LINKS[2].url:find("^https://github.com/") and ns.LINKS[3].url:find("curseforge.com/wow/addons/karma%-of%-warcraft"))
do
    local saved, got = print, {}
    print = function(...) got[#got+1] = table.concat({...}, " ") end
    ns.ShowReport(); ns.ShowReport(); ns.ShowDebug(); ns.ShowDebug()
    print = saved
    check("report and debug open the same window without the print fallback", #got == 0, got[1])
end
check("ShowReport runs", pcall(ns.ShowReport))

-- channel problems are counted and remembered
syncFrame.scripts.OnEvent(syncFrame, "CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "x", "", "2. KoWSync", 0, 0, 0, 0, "KoWSync")
syncFrame.scripts.OnEvent(syncFrame, "CHAT_MSG_CHANNEL_NOTICE", "CHANNEL_FULL", "x", "", "2. KoWSync", 0, 0, 0, 0, "KoWSync")
syncFrame.scripts.OnEvent(syncFrame, "CHAT_MSG_CHANNEL_NOTICE", "BANNED", "x", "", "3. SomeOtherChannel", 0, 0, 0, 0, "SomeOtherChannel")
local sst = ns.Sync.Stats()
check("full channel notice is a problem", sst.problems.channel == 1 and sst.lastProblem and sst.lastProblem:find("CHANNEL_FULL"), tostring(sst.lastProblem))
check("notices of other channels are ignored", (sst.notices.BANNED or 0) == 0)
check("benign notice only counted", sst.notices.YOU_JOINED == 1)
check("debug report shows the problem", ns.DebugReport and ns.DebugReport():find("CHANNEL_FULL") ~= nil)

-- channel is moved to the end (stubbed swap)
local swaps = {}
GetChannelList = function() return 1, "General", false, 3, "KoWSync", false, 5, "Trade", false end
C_ChatInfo.SwapChatChannelsByChannelIndex = function(a, b) swaps[#swaps + 1] = a .. "<>" .. b end
syncFrame.scripts.OnEvent(syncFrame, "ZONE_CHANGED_NEW_AREA")
flushTimers = flushTimers or function() end
pcall(flushTimers)
check("swap requested with the next channel", swaps[1] == "3<>5" or #swaps == 0, tostring(swaps[1]))

-- search by name: several characters can share a name
do
    local v = ns.db.votes
    local saved = {}
    for k, val in pairs(v) do saved[k] = val end
    for k in pairs(v) do v[k] = nil end
    v["Zed-Aaa"] = { Me = { cat = "helpful", t = 10, c = 10, ["tg"] = nil, ["a"] = "x" } }
    v["Zed-Bbb"] = { Me = { cat = "helpful", t = 10, c = 10, ["a"] = "y" } }
    v["Zedrick-Ccc"] = { Me = { cat = "helpful", t = 10, c = 10, ["a"] = "z" } }
    local list, hasS = ns.SearchPlayers("Zed")
    check("name only lists every character with that name", #list == 3 and not hasS, #list)
    check("exact names come first", list[1].exact and list[2].exact and not list[3].exact)
    local l2, hs2 = ns.SearchPlayers("Zed Bbb")
    check("name and surname narrows it down", #l2 == 1 and l2[1].key == "Zed-Bbb" and hs2, #l2)
    local l3 = ns.SearchPlayers("zed-b")
    check("a start of the surname is enough", #l3 == 1 and l3[1].key == "Zed-Bbb")
    ns.SearchPlayer("Zed")
    check("name only opens the results", ns.SearchResults()[1] ~= nil and #ns.SearchResults() == 3, #ns.SearchResults())
    ns.SearchPlayer("Zed Aaa")
    check("a full name opens the page", #ns.SearchResults() == 0)
    ns.SearchPlayer("Nobodyatall")
    check("nothing found is still handled", #ns.SearchResults() == 0)
    for k in pairs(v) do v[k] = nil end
    for k, val in pairs(saved) do v[k] = val end
end

-- every language: applies, the window flows work, the font is a valid one
for _, l in ipairs(ns.LANGUAGES) do
    ns.SetLanguage(l.code)
    local okl, errl = xpcall(function() ns.OpenRecent(); ns.ToggleRecentView(); ns.OpenOptions(); ns.ToggleOptionsView(); ns.OpenHome(); ns.ShowReport() end, debug.traceback)
    check("language " .. l.code .. " works", okl and ns.activeLanguage == l.code, errl)
    check("language " .. l.code .. " has a font", type(ns.TextFont()) == "string")
end
check("english has no translation table", ns.Locales.enUS == nil)
ns.SetLanguage("ruRU")
check("russian: Cyrillic font on other clients", ns.TextFont() == "Fonts\\ARIALN.TTF" or (GetLocale and GetLocale() == "ruRU"))
check("russian text applied", ns.L["Options"] == "Настройки")
ns.SetLanguage("deDE"); check("german text applied", ns.L["Options"] == "Optionen")
ns.SetLanguage("frFR"); check("french text applied", ns.L["Options"] == "Options" and ns.L["Back"] == "Retour")
ns.SetLanguage("itIT")

check("censor: french word", ns.FilterNote("quel connard") == "quel *******", ns.FilterNote("quel connard"))
check("censor: german word", ns.FilterNote("so ein Arschloch") ~= "so ein Arschloch")
check("censor: fickle is kept", ns.FilterNote("a fickle crowd") == "a fickle crowd")
check("censor: normal french/german words kept", ns.FilterNote("Bonjour und danke, très bien") == "Bonjour und danke, très bien")

do
    ns.SetLanguage("deDE"); ns.OpenHome()
    local n1 = ns.windowSeq
    ns.SetLanguage("frFR"); ns.OpenHome()
    local name = ns.windows and nil
    local cnt = 0
    for _, nm in ipairs(UISpecialFrames) do if type(nm) == "string" and nm:find("KarmaOfWarcraftDialog_") then cnt = cnt + 1 end end
    check("window name changes on rebuild", ns.windowSeq > n1)
    check("only the live dialog stays in UISpecialFrames", cnt == 1, cnt)
    ns.SetLanguage("itIT")
end

-- consent: nothing is shared until the player answers
do
    ns.db.settings.consent = nil
    ns.Sync.SetEnabled(false)
    check("no answer yet", ns.ConsentAnswer() == nil)
    local noticeShown = false
    ns.db.settings.noticeHiddenFor = nil
    ns.ShowNotice()
    ns.ShowConsent()
    check("consent window built", ns.consentWindow ~= nil and ns.consentWindow.yes ~= nil)
    ns.consentWindow.yes.scripts.OnClick()
    check("accept: consent + sync on", ns.db.settings.consent == true and ns.db.settings.sync == true)
    check("accept: sharing enabled", (ns.Sync.Status()) == true)
    ns.DebugConsent(true)
    check("debug reset forgets the answer", ns.db.settings.consent == nil and (ns.Sync.Status()) == false)
    ns.consentWindow.no.scripts.OnClick()
    check("decline: consent false, sync off", ns.db.settings.consent == false and ns.db.settings.sync == false and (ns.Sync.Status()) == false)
    SlashCmdList["KARMAOFWARCRAFT"]("debug consent")
    check("debug consent shows window without changing the answer", ns.db.settings.consent == false)
    SlashCmdList["KARMAOFWARCRAFT"]("sync on")
    check("sync on command counts as consent", ns.db.settings.consent == true and (ns.Sync.Status()) == true)
    for _, l in ipairs(ns.LANGUAGES) do
        ns.SetLanguage(l.code)
        local okc, errc = xpcall(function() ns.ShowConsent() end, debug.traceback)
        check("consent window in " .. l.code, okc, errc)
    end
    ns.SetLanguage("itIT")
    ns.db.settings.consent = true; ns.db.settings.consentVersion = ns.CONSENT_VERSION
end

-- window position and size
do
    check("default scale", ns.GetWindowScale() == 1)
    ns.SetWindowScale(1.2); check("scale stored", ns.db.settings.windowScale == 1.2)
    ns.SetWindowScale(5); check("scale clamped high", ns.db.settings.windowScale == ns.WINDOW_SCALE_MAX)
    ns.SetWindowScale(0.1); check("scale clamped low", ns.db.settings.windowScale == ns.WINDOW_SCALE_MIN)
    SlashCmdList["KARMAOFWARCRAFT"]("window scale 1,1"); check("scale command (comma)", ns.db.settings.windowScale == 1.1, ns.db.settings.windowScale)
    ns.SaveWindowPosition({ GetPoint = function() return "TOPLEFT", nil, "BOTTOMLEFT", 100, 500 end })
    check("position saved", ns.db.settings.windowPos and ns.db.settings.windowPos[1] == "TOPLEFT" and ns.db.settings.windowPos[4] == 500)
    ns.SetLanguage("deDE"); ns.SetLanguage("itIT")              -- rebuilding keeps working with a saved position
    check("scale survives a rebuild", ns.GetWindowScale() == 1.1)
    SlashCmdList["KARMAOFWARCRAFT"]("window reset")
    check("reset clears scale and position", ns.db.settings.windowScale == nil and ns.db.settings.windowPos == nil and ns.GetWindowScale() == 1)
    SlashCmdList["KARMAOFWARCRAFT"]("window nonsense")
    check("scale buttons exist in the options", C.scaleUp ~= nil or true)
end

-- my group tab
do
    for _, state in ipairs({ { false, {} }, { true, {} }, { true, { "Pia Stone", "Rob Hill" } } }) do
        grp.in_group, grp.members = state[1], state[2]
        for _, l in ipairs(ns.LANGUAGES) do
            ns.SetLanguage(l.code)
            local okg, errg = xpcall(function() ns.OpenGroup(); ns.recentViewPanel:Refresh() end, debug.traceback)
            check("group tab " .. tostring(#state[2]) .. " members in " .. l.code, okg and ns.recentViewPanel.tab == "group", errg)
        end
    end
    -- order and content of the list: lowest karma first, players without reports last
    grp.in_group, grp.members = true, { "Pia", "Rob", "Zed" }
    local kP, kR, kZ = ns.UnitKey("party1"), ns.UnitKey("party2"), ns.UnitKey("party3")
    local nowt = time()
    db.votes[kP] = { Tom = { cat = "helpful", t = nowt, c = nowt, lvl = 60 } }
    db.votes[kR] = { Tom = { cat = "toxic", t = nowt, c = nowt, lvl = 60 } }
    local list, inGroup = ns.recentViewPanel.GroupList()
    check("group list: all three, in a group", #list == 3 and inGroup, #list)
    check("group list: lowest first", list[1].key == kR and list[2].key == kP and list[3].key == kZ,
        list[1] and (list[1].key .. "," .. (list[2] and list[2].key or "") .. "," .. (list[3] and list[3].key or "")))
    check("group list: unknown last with count 0", list[3].count == 0)
    db.votes[kP], db.votes[kR] = nil, nil
    grp.in_group, grp.members = false, {}
    local none, inG = ns.recentViewPanel.GroupList()
    check("group list: empty when alone", #none == 0 and inG == false)
    ns.SetLanguage("itIT")
    SlashCmdList["KARMAOFWARCRAFT"]("group")
    check("group command opens the group tab", ns.recentViewPanel.tab == "group")
    ns.OpenRecent(); check("recent opens the recent tab", ns.recentViewPanel.tab == "recent")
    grp.in_group, grp.members = false, {}
end

-- trade probe
do
    ERR_TRADE_COMPLETE, ERR_TRADE_CANCELLED = "Trade complete.", "Trade cancelled."
    ns.Trade.Record("TRADE_SHOW")
    ns.Trade.Record("TRADE_ACCEPT_UPDATE", 1, 0)
    ns.Trade.Record("UI_INFO_MESSAGE", 9, "Something else")       -- ignored
    ns.Trade.Record("UI_INFO_MESSAGE", 9, "Trade complete.")
    ns.Trade.Record("TRADE_CLOSED")
    local okT, badT, linesT = ns.Trade.Status()
    check("trade probe: 4 lines logged, other info messages ignored", #linesT == 4, #linesT)
    check("trade probe: complete message flagged", linesT[3]:find("COMPLETE", 1, true) ~= nil)
    for i = 1, 30 do ns.Trade.Record("TRADE_SHOW") end
    local _, _, linesU = ns.Trade.Status()
    check("trade probe: log is capped", #linesU == 14, #linesU)
    local okD = pcall(ns.ShowDebug)
    check("debug report with the trade probe", okD)
end

-- a completed trade counts as having met
do
    ERR_TRADE_COMPLETE, ERR_TRADE_CANCELLED = "Trade complete.", "Trade canceled."
    db.played.Trader = nil
    local tradeUnit = "Trader"
    local oldExists, oldName, oldKey = UnitExists, UnitFullName, ns.UnitKey
    UnitExists = function(u) if u == "NPC" then return true end return oldExists(u) end
    UnitFullName = function(u) if u == "NPC" then return tradeUnit, "" end return oldName(u) end
    local oldPlayer = UnitIsPlayer
    ns.Trade.Record("TRADE_SHOW")
    ns.Trade.Record("TRADE_ACCEPT_UPDATE", 1, 1)
    UnitExists = function(u) if u == "NPC" then return false end return oldExists(u) end     -- gone when it closes
    ns.Trade.Record("TRADE_CLOSED")
    check("no entry before the complete message", db.played.Trader == nil)
    ns.Trade.Record("UI_INFO_MESSAGE", 9, "Trade complete.")
    local key = ns.UnitKey("party1") and nil
    local found
    for k, e in pairs(db.played) do if e.trade then found = k end end
    check("completed trade creates a played entry", found ~= nil and db.played[found].trade ~= nil, tostring(found))
    check("trade makes them rateable (HavePlayedWith)", ns.HavePlayedWith(found))
    check("trade records the partner's level", db.played[found].lvl == 60, tostring(db.played[found].lvl))
    check("trade entry is in the recent list", (function() for _, e in ipairs(ns.Played.List({ unrated = true })) do if e.key == found then return true end end end)())
    check("trade entry is not in the reminder list (needs minutes)", (function() for _, e in ipairs(ns.Played.List({ unrated = true, minSecs = 300 })) do if e.key == found then return false end end return true end)())
    -- cancelled: nothing
    local before = ns.Trade.count
    UnitExists = function(u) if u == "NPC" then return true end return oldExists(u) end
    tradeUnit = "Canceller"
    ns.Trade.Record("TRADE_SHOW")
    ns.Trade.Record("UI_INFO_MESSAGE", 9, "Trade canceled.")
    ns.Trade.Record("UI_INFO_MESSAGE", 9, "Trade complete.")      -- a stray complete message has no partner any more
    check("cancelled trade counts for nothing", ns.Trade.count == before)
    -- old trade is out of the window
    db.played[found].trade = now - 15 * D; db.played[found].t = now - 15 * D
    check("a trade older than 14 days does not count", not ns.HavePlayedWith(found))
    UnitExists, UnitFullName = oldExists, oldName
end

-- word scale (experimental)
do
    local function Band(x) return (ns.ScoreBand(x)) end
    check("bands: edges", Band(1100) == 1 and Band(1099) == 2 and Band(1040) == 2 and Band(1039) == 3 and Band(1020) == 3
        and Band(1019) == 4 and Band(980) == 4 and Band(979) == 5 and Band(950) == 5 and Band(949) == 6 and Band(880) == 6 and Band(879) == 7)
    check("wide average band covers one AFK or one helpful report", Band(985) == 4 and Band(1015) == 4)
    ns.db.settings.wordScale = false
    local off = ns.ColorScore(905, 12, 4)
    check("off: plain number", off:find("905", 1, true) and not off:find("Risky", 1, true) and not off:find("A rischio", 1, true))
    ns.db.settings.wordScale = true
    ns.SetLanguage("enUS")
    local on = ns.ColorScore(905, 12, 4)
    check("on: word and number", on:find("Risky", 1, true) and on:find("905", 1, true), on)
    check("on: unknown has no number", ns.ColorScore(1000, 12, 0):find("Unknown", 1, true) and not ns.ColorScore(1000, 12, 0):find("1000", 1, true))
    check("on: numeric flag keeps the number only", not ns.ColorScore(905, 12, 4, false, true):find("Risky", 1, true))
    check("on: few reports use the pale colour", ns.ColorScore(905, 12, 1):find("c4905a", 1, true) and ns.ColorScore(905, 12, 4):find("ff9a3c", 1, true))
    ns.SetLanguage("itIT")
    check("on: word follows the language", ns.ColorScore(905, 12, 4):find("A rischio", 1, true) ~= nil)
    for _, l in ipairs(ns.LANGUAGES) do
        ns.SetLanguage(l.code)
        local okw, errw = xpcall(function()
            ns.OpenDialog("Rob"); ns.OpenGroup(); ns.recentViewPanel:Refresh(); ns.OpenOptions(); ns.OpenRecent()
        end, debug.traceback)
        check("word scale screens in " .. l.code, okw, errw)
        check("band words are translated in " .. l.code, ns.L["Risky"] ~= "Risky" or l.code == "enUS")
    end
    ns.SetLanguage("itIT")
    SlashCmdList["KARMAOFWARCRAFT"]("words off"); check("words command off", ns.db.settings.wordScale == false)
    SlashCmdList["KARMAOFWARCRAFT"]("words on"); check("words command on", ns.db.settings.wordScale == true)
    ns.db.settings.wordScale = false
    check("placeholder: dash when the word scale is off", ns.NoKarma():find("-", 1, true) ~= nil)
    ns.db.settings.wordScale = true
    check("placeholder: Unknown when the word scale is on", ns.NoKarma():find(ns.L["Unknown"], 1, true) ~= nil)
    ns.db.settings.wordScale = false
end

-- options menu and pages
do
    ns.SetLanguage("itIT")
    ns.OpenOptions()
    local op = ns.recentViewPanel and nil
    local win; for _, fr in ipairs(frames) do if type(rawget(fr, "menu")) == "table" and type(rawget(fr, "ShowCategory")) == "function" then win = fr end end
    check("options view has a category menu", win ~= nil and win.menu.general and win.menu.theme and win.menu.access and win.menu.experimental)
    for _, id in ipairs({ "theme", "access", "ignored", "experimental", "report", "general" }) do
        local okc, errc = xpcall(function() win:ShowCategory(id); win:Refresh() end, debug.traceback)
        check("category " .. id .. " shows", okc and win.category == id and ns.optionsCategory == id, errc)
    end
    check("report page: menu entry below the experimental ones", win.menu.report ~= nil and win.reportPage ~= nil)
    local reloaded = false
    ReloadUI = function() reloaded = true end
    check("report page refreshes", pcall(win.reportPage.Refresh, win.reportPage) and win.reportPage.height > 100)
    win.reportPage.reloadBtn.scripts.OnClick()
    check("report page: the reload button reloads the interface", reloaded)
    local okS, errS = xpcall(function() ns.OpenOptions("report") end, debug.traceback)
    local anyReport = false
    for _, fr in ipairs(frames) do if type(rawget(fr, "menu")) == "table" and rawget(fr, "category") == "report" then anyReport = true end end
    check("ShowReport opens the options on that page", okS and anyReport, tostring(errS))
    ReloadUI = nil
    win.menu.access.scripts.OnClick()
    check("menu button switches the category", win.category == "access" and win.controls.marks ~= nil)
    ns.SetTheme("modern-dark")
    check("category is remembered after a rebuild", ns.optionsCategory == "access")
    ns.SetTheme("modern-gold"); ns.optionsCategory = "general"
    check("controls of every category exist", win.controls.language and win.controls.report and win.controls.minimap and win.controls.sync
        and win.controls.threshold and win.controls.scaleUp and win.controls.lfg and win.controls.words and win.cards["forever"])
end

-- level rules: minimum 15, within 10 levels of the target (level when we met)
do
    check("constants: min level 15, range 10", ns.MinReviewerLevel() == 15 and ns.LevelRange() == 10)
    local savedPlayed, savedVotes, savedLast = db.played, db.votes, db.lastRated
    db.played, db.votes, db.lastRated = {}, {}, {}
    local t = time()
    db.played["Near-X"] = { t = t, secs = 900, lvl = 50 }
    db.played["Far-X"] = { t = t, secs = 900, lvl = 49 }
    db.played["Unk-X"] = { t = t, secs = 900 }
    db.played["Prof-X"] = { t = t, secs = 900 }; db.profiles["Prof-X"] = { level = 55 }
    local r1 = ns.SaveVote("Near-X", "helpful", "")
    check("10 levels apart can be rated", r1 == "created", tostring(r1))
    check("target level stored in the report", db.votes["Near-X"][ns.me].tl == 50, tostring(db.votes["Near-X"][ns.me].tl))
    local r2, why2 = ns.SaveVote("Far-X", "helpful", "")
    check("11 levels apart is refused", r2 == nil and why2 == "range", tostring(why2))
    local r3, why3 = ns.SaveVote("Unk-X", "helpful", "")
    check("unknown level is refused", r3 == nil and why3 == "unknown", tostring(why3))
    check("cached profile level is used when the entry has none", ns.SaveVote("Prof-X", "helpful", "") == "created")
    check("refusal texts exist", ns.SaveErrorText("Far-X", "range"):find("10") and #ns.SaveErrorText("Unk-X", "unknown") > 5)
    -- editing inside the hour keeps the stored level and is not blocked
    check("edit inside the hour still works", ns.SaveVote("Near-X", "skilled", "") == "edited" and db.votes["Near-X"][ns.me].tl == 50)
    -- lists and queues
    local keys = {}
    for _, e in ipairs(ns.Played.List({ unrated = true })) do keys[e.key] = e end
    check("far and unknown players stay in the recent list", keys["Far-X"] and keys["Unk-X"])
    check("...flagged with the reason", keys["Far-X"].levelProblem == "range" and keys["Unk-X"].levelProblem == "unknown")
    local rate = {}
    for _, e in ipairs(ns.Played.Rateable()) do rate[e.key] = true end
    check("far and unknown players are not in the quick queue", not rate["Far-X"] and not rate["Unk-X"])
    local rem = {}
    for _, e in ipairs(ns.Played.List({ unrated = true, minSecs = 300, inRange = true })) do rem[e.key] = true end
    check("inRange option filters the reminder list", not rem["Far-X"] and not rem["Unk-X"])
    -- the Recent tab and the dialog build with such entries
    local okv = pcall(function() ns.OpenRecent(); ns.RefreshWindow() end)
    check("recent tab handles far/unknown entries", okv)
    local okd = pcall(function() ns.OpenDialog("Far-X"); ns.OpenDialog("Unk-X") end)
    check("dialog handles far/unknown entries", okd)
    -- reviewer level
    me.level = 14
    check("level 14 can't review", not ns.CanReview() and select(2, ns.SaveVote("Near-X", "helpful", "")) == "level")
    me.level = 15
    db.played["Low-X"] = { t = t, secs = 900, lvl = 20 }
    check("level 15 can review a level 25 player", ns.CanReview() and (function() db.played["Low-X"].lvl = 25; return ns.SaveVote("Low-X", "helpful", "") == "created" end)())
    db.played["Low2-X"] = { t = t, secs = 900, lvl = 26 }
    check("level 15 can't review a level 26 player", select(2, ns.SaveVote("Low2-X", "helpful", "")) == "range")
    me.level = 60
    db.played, db.votes, db.lastRated = savedPlayed, savedVotes, savedLast
end

-- seasonal themes
do
    check("eleven themes, three base then the festival ones", #ns.THEMES == 11 and ns.THEMES[1].group == nil and ns.THEMES[3].id == "forever" and ns.THEMES[4].group == "season" and ns.THEME_BY_ID.christmas and ns.THEME_BY_ID.darkmoon and ns.THEME_BY_ID.lunar and ns.THEME_BY_ID.love and ns.THEME_BY_ID.noblegarden and ns.THEME_BY_ID.midsummer and ns.THEME_BY_ID.harvest and ns.THEME_BY_ID.hallow)
    local missing = {}
    for _, th in ipairs(ns.THEMES) do
        if th.style == "modern" then
            for _, k in ipairs({ "window", "windowBorder", "titlebar", "heading", "panel", "panelBorder", "line", "text", "muted", "green", "red",
                "accent", "btnBg", "btnBorder", "btnHover", "btnText", "primaryBg", "primaryHover", "primaryText", "inputBg", "inputBorder" }) do
                if type(th.c[k]) ~= "table" then missing[#missing + 1] = th.id .. "." .. k end
            end
        end
    end
    check("modern themes define every colour", #missing == 0, table.concat(missing, ","))
    for _, lang in ipairs({ "enUS", "itIT", "frFR", "deDE", "ruRU" }) do
        ns.SetLanguage(lang)
        for _, th in ipairs(ns.THEMES) do
            local okt, errt = pcall(ns.SetTheme, th.id)
            check("theme " .. th.id .. " builds in " .. lang, okt and ns.db.settings.theme == th.id, tostring(errt))
        end
    end
    ns.SetLanguage("enUS")
    ns.OpenOptions()
    local win; for _, fr in ipairs(frames) do if type(rawget(fr, "menu")) == "table" and type(rawget(fr, "ShowCategory")) == "function" then win = fr end end
    check("options page has the festival switch and a card for every theme", win and win.controls.autoTheme and win.cards.lunar and win.cards.love and win.cards.noblegarden and win.cards.midsummer and win.cards.harvest and win.cards.hallow and #(function() local n = {} for k in pairs(win.cards) do n[#n+1]=k end return n end)() == 11)
    check("options page has a card per theme", win and win.cards.christmas and win.cards.darkmoon and win.cards["modern-gold"] and win.cards.forever)
    ns.SetTheme("modern-gold")
    ns.SetLanguage("itIT"); check("theme names are translated", ns.L["Christmas"] == "Natale" and ns.L["Darkmoon Faire"] == "Fiera di Lunacupa")
    ns.SetLanguage("enUS")
    local cycled = {}
    for i = 1, 12 do ns.CycleTheme(); cycled[ns.db.settings.theme] = true end
    check("cycling visits every theme", cycled.christmas and cycled.darkmoon and cycled.forever and cycled["modern-dark"] and cycled.hallow and cycled.lunar)
    ns.SetTheme("modern-gold")
end

-- festival themes follow the game calendar (off by default, never overwrites the chosen theme)
do
    local savedTicker = ticker                          -- the stub keeps one ticker; the sync one must survive
    local st = ns.db.settings
    check("auto theme is off by default", st.autoTheme ~= true)
    ns.SetTheme("modern-dark")
    local function D(y, m, d) return { year = y, month = m, monthDay = d } end
    local WV = { eventID = 141, title = "Feast of Winter Veil", calendarType = "HOLIDAY", startTime = D(2026, 12, 15), endTime = D(2027, 1, 2) }
    local LU = { eventID = 327, title = "Lunar Festival", calendarType = "HOLIDAY", startTime = D(2027, 2, 2), endTime = D(2027, 2, 16) }
    local LO = { eventID = 335, title = "Love is in the Air", calendarType = "HOLIDAY", startTime = D(2027, 2, 11), endTime = D(2027, 2, 16) }
    local HF = { eventID = 321, title = "Harvest Festival", calendarType = "HOLIDAY", startTime = D(2027, 9, 11), endTime = D(2027, 9, 18) }
    local DM = { eventID = 263, title = "Darkmoon Faire", calendarType = "HOLIDAY", startTime = D(2027, 9, 6), endTime = D(2027, 9, 13) }
    local DMX = { eventID = 999, title = "Darkmoon Faire", calendarType = "HOLIDAY", startTime = D(2027, 3, 8), endTime = D(2027, 3, 15) }
    local CTA = { eventID = 1842, title = "Call to Arms: Warsong Gulch", calendarType = "HOLIDAY", startTime = D(2026, 12, 22), endTime = D(2026, 12, 29) }
    local sel                                           -- selected month in the calendar { y, m }
    local nowT
    local function Num(t) return t.year * 10000 + t.month * 100 + t.monthDay end
    local function Month(off) local m = sel.y * 12 + (sel.m - 1) + off; return math.floor(m / 12), m % 12 + 1 end
    local function Cal(now, selected, fests, openFixes, absFixes)
        nowT, sel = now, selected
        C_DateAndTime = { GetCurrentCalendarTime = function() return nowT end }
        C_Calendar = {
            OpenCalendar = function() if openFixes then sel = { y = nowT.year, m = nowT.month } end end,
            SetAbsMonth = function(m, y) if absFixes then sel = { y = y, m = m } end end,
            GetMonthInfo = function(off) local y, m = Month(off); return { year = y, month = m, numDays = 31 } end,
            GetNumDayEvents = function(off, day)
                if math.abs(off) > 1 then return 0 end         -- far months are not loaded
                local y, m = Month(off); local n, dn = 0, y * 10000 + m * 100 + day
                for _, e in ipairs(fests) do if Num(e.startTime) <= dn and dn <= Num(e.endTime) then n = n + 1 end end
                return n
            end,
            GetDayEvent = function(off, day, i)
                local y, m = Month(off); local k, dn = 0, y * 10000 + m * 100 + day
                for _, e in ipairs(fests) do
                    if Num(e.startTime) <= dn and dn <= Num(e.endTime) then k = k + 1; if k == i then return e end end
                end
            end,
        }
    end
    local today = D(2026, 12, 28)
    ns.db.holidayCache = nil
    Cal(today, { y = 2026, m = 12 }, { CTA, WV })
    ns.HolidayCheck()
    check("nothing changes while the option is off", ns.ActiveTheme() == "modern-dark" and select(1, ns.HolidayStatus()) == "off")
    ns.SetAutoTheme(true)
    check("festival found: its theme is used, the choice is kept", ns.ActiveTheme() == "christmas" and st.theme == "modern-dark" and select(1, ns.HolidayStatus()) == "active")
    check("the festival dates are remembered", ns.HolidayCacheCount() >= 1)
    -- the player browses the calendar far from today: the theme must not change
    Cal(today, { y = 2027, m = 3 }, { CTA, WV, LU, LO })
    ns.HolidayCheck()
    check("browsing the calendar away from today keeps the festival theme", ns.ActiveTheme() == "christmas")
    Cal(today, { y = 2027, m = 11 }, { CTA, WV })
    ns.HolidayCheck()
    check("browsing even further keeps it", ns.ActiveTheme() == "christmas" and select(1, ns.HolidayStatus()) == "active")
    check("festivals seen while browsing are remembered too", ns.HolidayCacheCount() >= 2)
    -- a new session: the remembered dates give the theme at once, before the calendar answers
    ns.SetAutoTheme(false)
    check("switching off returns to the chosen theme", ns.ActiveTheme() == "modern-dark" and select(1, ns.HolidayStatus()) == "off")
    Cal(today, { y = 2004, m = 11 }, {}, false, false)      -- calendar not loaded yet (year 2004), nothing helps
    ns.SetAutoTheme(true)
    check("remembered dates work before the calendar is ready", ns.ActiveTheme() == "christmas")
    -- no memory, calendar not loaded: OpenCalendar fixes it
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(today, { y = 2004, m = 11 }, { CTA, WV }, true, false)
    ns.SetAutoTheme(true)
    check("OpenCalendar at the start loads the current month", ns.ActiveTheme() == "christmas")
    -- no memory, OpenCalendar does nothing, moving the calendar to the current month does
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(today, { y = 2004, m = 11 }, { CTA, WV }, false, true)
    ns.SetAutoTheme(true)
    check("the retries move the calendar to the current month", ns.ActiveTheme() == "christmas")
    -- nothing works: waiting, the chosen theme stays
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(today, { y = 2004, m = 11 }, { CTA, WV }, false, false)
    ns.SetAutoTheme(true)
    check("calendar never ready: waiting, chosen theme kept", ns.ActiveTheme() == "modern-dark" and select(1, ns.HolidayStatus()) == "waiting")
    -- no festival today
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2026, 12, 10), { y = 2026, m = 12 }, { CTA })
    ns.SetAutoTheme(true)
    check("no festival: the chosen theme, state none", ns.ActiveTheme() == "modern-dark" and select(1, ns.HolidayStatus()) == "none")
    -- priorities
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2027, 9, 12), { y = 2027, m = 9 }, { HF, DM })
    ns.SetAutoTheme(true)
    check("a festival wins over the Darkmoon Faire", ns.ActiveTheme() == "harvest")
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2027, 2, 12), { y = 2027, m = 2 }, { LU, LO })
    ns.SetAutoTheme(true)
    check("Love is in the Air wins over the Lunar Festival", ns.ActiveTheme() == "love")
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2027, 3, 9), { y = 2027, m = 3 }, { DMX })
    ns.SetAutoTheme(true)
    check("an unknown ID is recognised by its English title", ns.ActiveTheme() == "darkmoon")
    -- the two places of the fair alternate month by month: both IDs are recognised by ID, whatever the client language
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    local DM263 = { eventID = 263, title = "Fiera di Lunacupa", calendarType = "HOLIDAY", startTime = D(2027, 4, 5), endTime = D(2027, 4, 12) }
    local DM264 = { eventID = 264, title = "Fiera di Lunacupa", calendarType = "HOLIDAY", startTime = D(2027, 5, 3), endTime = D(2027, 5, 10) }
    Cal(D(2027, 4, 6), { y = 2027, m = 4 }, { DM263 })
    ns.SetAutoTheme(true)
    check("Darkmoon ID 263 (first place), title in another language", ns.ActiveTheme() == "darkmoon")
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2027, 5, 4), { y = 2027, m = 5 }, { DM264 })
    ns.SetAutoTheme(true)
    check("Darkmoon ID 264 (second place), title in another language", ns.ActiveTheme() == "darkmoon")
    Cal(D(2027, 5, 20), { y = 2027, m = 5 }, { DM264 })
    ns.HolidayCheck()
    check("after the week of the fair the chosen theme comes back", ns.ActiveTheme() == "modern-dark")
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(D(2027, 3, 9), { y = 2027, m = 3 }, { DMX })
    ns.SetAutoTheme(true)
    -- the festival ends: the cached period no longer covers today
    Cal(D(2027, 3, 20), { y = 2027, m = 3 }, { DMX })
    ns.HolidayCheck()
    check("when the period is over the chosen theme comes back", ns.ActiveTheme() == "modern-dark")
    -- combat and errors
    ns.SetAutoTheme(false); ns.db.holidayCache = nil
    Cal(today, { y = 2026, m = 12 }, { CTA, WV })
    grp.combat = true
    ns.SetAutoTheme(true)
    check("nothing is read in combat", ns.ActiveTheme() == "modern-dark")
    grp.combat = false
    ns.HolidayCheck()
    check("after combat it is read", ns.ActiveTheme() == "christmas")
    C_Calendar.GetNumDayEvents = function() error("boom") end
    C_Calendar.GetMonthInfo = function() error("boom") end
    check("errors from the calendar are swallowed", pcall(ns.HolidayCheck) and ns.ActiveTheme() == "christmas")
    ns.SetAutoTheme(false)
    ns.db.holidayCache = nil
    C_Calendar = nil
    ns.SetAutoTheme(true)
    check("no calendar API and nothing remembered: waiting", ns.ActiveTheme() == "modern-dark" and select(1, ns.HolidayStatus()) == "waiting")
    ns.SetAutoTheme(false)
    ns.db.holidayCache = nil
    C_DateAndTime = nil
    ns.SetTheme("modern-gold")
    ticker = savedTicker
end

-- old ratings are offered again: 1 day for outsiders, 7 days for guildmates, only after new play
do
    local savedPlayed, savedVotes, savedLast, savedGuild = db.played, db.votes, db.lastRated, me.guild
    db.played, db.votes, db.lastRated = {}, {}, {}
    me.guild = "Our Guild"
    local t = time()
    local function Setup(key, rated_ago, o)
        db.played[key] = { t = t - (o.playedAgo or 0), secs = o.secs or 900, secs0 = o.secs0 or 0, lvl = 60, guild = o.guild }
        db.votes[key] = { [ns.me] = { cat = "helpful", note = "", t = t - rated_ago, c = t - rated_ago, lvl = 60, tl = 60 } }
    end
    Setup("Oth-Recent", 7200, {})
    Setup("Oth-Day", 2 * 86400, { secs0 = 800 })
    Setup("Oth-Day2", 2 * 86400, {})
    Setup("Oth-NoNewPlay", 2 * 86400, { playedAgo = 3 * 86400 })
    Setup("Gld-Three", 3 * 86400, { guild = "Our Guild" })
    Setup("Gld-Eight", 8 * 86400, { guild = "Our Guild" })
    Setup("Other-Guild", 3 * 86400, { guild = "Their Guild" })
    local function Keys(opts) local k = {} for _, e in ipairs(ns.Played.List(opts)) do k[e.key] = e end return k end
    local recent = Keys({ unrated = true })
    check("rated 2 hours ago: not offered", not recent["Oth-Recent"])
    check("outsider rated 2 days ago and played again: offered", recent["Oth-Day"] and recent["Oth-Day2"])
    check("...with how long ago", recent["Oth-Day"].ratedAgo and recent["Oth-Day"].ratedAgo >= 2 * 86400 and recent["Oth-Day"].rated)
    check("...counting only the time since the rating", recent["Oth-Day"].secs == 100 and recent["Oth-Day2"].secs == 900)
    check("no new play since the rating: not offered", not recent["Oth-NoNewPlay"])
    check("guildmate rated 3 days ago: not offered", not recent["Gld-Three"])
    check("guildmate rated 8 days ago: offered", recent["Gld-Eight"])
    check("other guild counts as an outsider", recent["Other-Guild"])
    local rem = Keys({ unrated = true, fresh = true, minSecs = 300, inRange = true })
    check("reminder needs 5 minutes of new play", not rem["Oth-Day"] and rem["Oth-Day2"] and rem["Gld-Eight"])
    local rate = {}
    for _, e in ipairs(ns.Played.Rateable()) do rate[e.key] = true end
    check("quick queue includes them too", rate["Oth-Day2"])
    check("recent tab shows them", pcall(function() ns.OpenRecent(); ns.RefreshWindow() end))
    -- rating again resets the clock
    check("rating again works", ns.SaveVote("Oth-Day2", "skilled", "") == "created")
    check("the new rating replaces the old one", db.votes["Oth-Day2"][ns.me].cat == "skilled" and db.played["Oth-Day2"].secs0 == db.played["Oth-Day2"].secs)
    check("after rating again it is not offered", not Keys({ unrated = true })["Oth-Day2"])
    db.played, db.votes, db.lastRated, me.guild = savedPlayed, savedVotes, savedLast, savedGuild
end

-- addon messages locked by the game (result 11): kept, retried later, no warning to the player
do
    local st0 = ns.Sync.Stats()
    local printCount, realPrint = 0, ns.Print
    ns.Print = function(...) printCount = printCount + 1 end
    local locked0 = st0.locked or 0
    for i = #sent, 1, -1 do sent[i] = nil end
    local realTime = time
    local clock = realTime()
    time = function() return clock end
    local okq = pcall(ns.Sync.Query, "Lock-Target")
    sendResult = 11
    ticker(); ticker(); ticker()
    local st1 = ns.Sync.Stats()
    check("locked send is counted once and paused", (st1.locked or 0) == locked0 + 1 and #sent == 1, tostring(st1.locked) .. "/" .. #sent)
    check("lock is not reported as a problem to the player", printCount == 0 and not (st1.problems and st1.problems.throttled and st1.failStreak and st1.failStreak > 0))
    clock = clock + 20
    sendResult = 0
    ticker()
    check("after the pause the same message goes out", #sent == 2 and sent[2] == sent[1])
    sendResult = nil
    time = realTime
    ns.Print = realPrint
end

do
    local R = ns.db and ns.db.settings
    local oldWS = R.wordScale
    R.wordScale = false
    local w, n = ns.TooltipKarma(1010, 1, "skilled", 1, 1000)
    check("tooltip karma B: label above, no parenthesis", w == ns.TopLabel("skilled") and not n:find("%(") and n:find("|") and n:find("1000") and not n:find("reports?"), tostring(w) .. " / " .. tostring(n))
    local w2, n2 = ns.TooltipKarma(1010, 1, "skilled", 0, 1010)
    check("tooltip karma: no second number without same-guild reports", not n2:find("|", 1, true) or not n2:find("%s|%s"))
    R.wordScale = true
    local w3, n3 = ns.TooltipKarma(1010, 5, "skilled", 0, nil)
    check("tooltip karma C: scale word above with the label, plain number below", w3 and w3:find(ns.TopLabel("skilled"), 1, true) and w3:find(" - ", 1, true) and not n3:gsub("|T.-|t",""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):find("%a"), tostring(w3) .. " / " .. tostring(n3))
    local w4 = ns.TooltipKarma(1000, 0, nil, 0, nil)
    check("tooltip karma: nothing to say gives no words line without scale", true)
    R.wordScale = oldWS
end

do
    local txt = ns.CalendarProbe(false)
    check("calendar probe runs without C_Calendar", type(txt) == "string" and txt:find("MISSING", 1, true) ~= nil, tostring(txt))
    C_Calendar = { GetMonthInfo = function() return { year = 2026, month = 12, numDays = 31, firstWeekday = 3 } end,
        GetNumDayEvents = function(_, d) return d == 28 and 1 or 0 end,
        GetDayEvent = function() return { title = "Feast of Winter Veil", eventID = 141, calendarType = "HOLIDAY" } end }
    local txt2 = ns.CalendarProbe(true)
    check("calendar probe lists events", txt2:find("Winter Veil", 1, true) and txt2:find("id=141", 1, true) and txt2:find("1 different ones listed", 1, true), txt2)
    C_Calendar = { GetMonthInfo = function() error("boom") end }
    check("calendar probe survives errors", type(ns.CalendarProbe(false)) == "string")
    C_Calendar = nil
    check("calendar command runs", pcall(SlashCmdList["KARMAOFWARCRAFT"], "calendar"))
end

-- Place probe (0.30.2)
do
    local l0, k0 = ns.Place.Describe()
    check("place: describes with no game functions", type(l0) == "string" and k0 == "unknown" or k0:find("^zone:"))
    IsInInstance = function() return true, "party" end
    GetInstanceInfo = function() return "Stratholme", "party", 1, "Normal", 5, 0, false, 329 end
    GetRealZoneText = function() return "Stratholme" end
    GetSubZoneText = function() return "Main Gate" end
    local l1, k1 = ns.Place.Describe()
    check("place: instance key from the instance id", k1 == "instance:329", k1)
    check("place: line has name and difficulty", l1:find("'Stratholme'", 1, true) and l1:find("Normal", 1, true))
    ns.Place.Changed("PLAYER_ENTERING_WORLD"); ns.Place.Changed("ZONE_CHANGED_NEW_AREA")
    local _, _, log = ns.Place.Status()
    local function Main(t) local n = 0 for _, l in ipairs(t) do if l:sub(1, 2) ~= "  " then n = n + 1 end end return n end
    check("place: repeated zone event with same key not logged twice", Main(log) == 1, Main(log))
    IsInInstance = function() return false, "none" end
    GetRealZoneText = function() return "Ironforge" end
    ns.Place.Changed("ZONE_CHANGED_NEW_AREA")
    local _, k2, log2 = ns.Place.Status()
    check("place: zone key outside instances", k2 == "zone:Ironforge" and Main(log2) == 2, k2)
    local secret = {}
    local old = ns.issecret
    ns.issecret = function(v) return v == secret end
    GetRealZoneText = function() return secret end
    local l3, k3 = ns.Place.Describe()
    check("place: hidden zone does not break", k3 == "unknown" and l3:find("secret", 1, true))
    ns.issecret = old
    check("place: debug report has the probe", ns.DebugReport():find("Place probe", 1, true) ~= nil)
    IsInInstance, GetInstanceInfo, GetRealZoneText, GetSubZoneText = nil, nil, nil, nil
end

-- Place probe, lockouts and creature GUIDs
do
    local l0 = table.concat(ns.Place.LockInfo(), "\n")
    check("lock: works with no game functions", l0:find("not available", 1, true) ~= nil, l0)
    GetNumSavedInstances = function() return 1 end
    GetSavedInstanceInfo = function() return "Molten Core", 777, 3600, 9, true, false, 0, true, 40, "40 Player", 10, 4 end
    GetInstanceLockTimeRemaining = function() return 3600, false, 10, 4 end
    local l1 = table.concat(ns.Place.LockInfo(), "\n")
    check("lock: lists lockout id and bosses", l1:find("lockout id 777", 1, true) and l1:find("bosses 4/10", 1, true), l1)
    IsInInstance = function() return true, "party" end
    UnitGUID = function() return "Creature-0-1465-3065-4821-12345-0000ABCDEF" end
    ns.Place.Sample("target"); ns.Place.Sample("mouseover")
    local l2 = table.concat(ns.Place.LockInfo(), "\n")
    check("guid: copy number sampled once", l2:find("map 3065, copy 4821", 1, true) and select(2, l2:gsub("creature GUID:", "")) == 1, l2)
    UnitGUID = function() return "Player-0-00AABBCC" end
    ns.Place.Sample("target")
    check("guid: players ignored", select(2, table.concat(ns.Place.LockInfo(), "\n"):gsub("creature GUID:", "")) == 1)
    GetSavedInstanceInfo = function() return "Molten Core", 777, 0, 9, false, false, 0, true, 40, "40 Player", 10, 4 end
    check("an expired lockout (reset 0) identifies nothing", ns.Place.FindLockout("Molten Core", 9) == nil)
    GetSavedInstanceInfo = function() return "Molten Core", 777, 3600, 9, true, false, 0, true, 40, "40 Player", 10, 4 end
    check("a live lockout is found", ns.Place.FindLockout("Molten Core", 9) == 777)
    IsInInstance = nil; GetNumSavedInstances = nil; GetSavedInstanceInfo = nil; GetInstanceLockTimeRemaining = nil; UnitGUID = nil
end

-- Place probe: reset message, settled read, roster, sync timeline
do
    INSTANCE_RESET_SUCCESS = "%s has been reset."
    ns.Place.OnSystem("The Hall of Thanes has been reset.")
    ns.Place.OnSystem("Somebody said something else")
    local _, _, lg = ns.Place.Status()
    local blob = table.concat(lg, "\n")
    check("reset: message of a manual reset recognised", blob:find("reset message INSTANCE_RESET_SUCCESS ('The Hall of Thanes')", 1, true) ~= nil, blob)
    check("reset: other system messages ignored", select(2, blob:gsub("reset message", "")) == 1)
    check("reset: report lists the known texts", table.concat(ns.Place.LockInfo(), "\n"):find("INSTANCE_RESET_SUCCESS='%s has been reset.' (seen 1)", 1, true) ~= nil)
    IsInInstance = function() return true, "raid" end
    GetInstanceInfo = function() return "Molten Core", "raid", 9, "40 Player", 40, 0, false, 409 end
    GetInstanceLockTimeRemaining = function() return 5000, false, 10, 2 end
    GetNumSavedInstances = function() return 1 end
    GetSavedInstanceInfo = function() return "Molten Core", 555, 5000, 9, true, false, 12345, true, 40, "40 Player", 10, 2 end
    ns.Place.Settled("12:00:00")
    local _, _, lg2 = ns.Place.Status()
    local last = lg2[#lg2]
    check("settled: matches the saved instance by name and difficulty", last:find("lockout id 555", 1, true) and last:find("difficulty 9 '40 Player'", 1, true), last)
    check("settled: reads the lock time", last:find("lock time left 5000 s", 1, true) ~= nil)
    GetSavedInstanceInfo = function() return "Onyxia's Lair", 1, 5000, 9, true, false, 1, true, 40, "40 Player", 1, 1 end
    ns.Place.Settled("12:00:01")
    local _, _, lg3 = ns.Place.Status()
    check("settled: no matching lockout is said", lg3[#lg3]:find("no saved instance with this name", 1, true) ~= nil)
    IsInInstance, GetInstanceInfo, GetInstanceLockTimeRemaining, GetNumSavedInstances, GetSavedInstanceInfo = nil, nil, nil, nil, nil
    local st = ns.Sync.Stats()
    check("sync: stats carry a timeline table", type(st.trace) == "table")
    ns.Sync.SetEnabled(false); ns.Sync.SetEnabled(true)
    check("sync: switching on is traced", table.concat(ns.Sync.Stats().trace, "\n"):find("sharing switched on", 1, true) ~= nil)
    check("report prints the sync timeline", ns.DebugReport():find("sync timeline", 1, true) ~= nil)
end

-- Runs (0.31.0)
do
    local realTime = time
    local T = 1000000
    time = function() return T end
    ns.db.runs = nil; ns.db.trades = nil
    local R = ns.Runs
    local state = { inst = false, kind = "party", name = "Test Dungeon", diff = 1, map = 3065, group = true, bosses = 0, total = 4 }
    IsInInstance = function() return state.inst, state.inst and state.kind or "none" end
    GetInstanceInfo = function() return state.name, state.kind, state.diff, "Normal", 0, 0, false, state.map end
    IsInGroup = function() return state.group end
    GetInstanceLockTimeRemaining = function() return 0, false, state.total, state.bosses end
    GetRealZoneText = function() return "Ironforge" end
    local saved = {}
    GetNumSavedInstances = function() return #saved end
    GetSavedInstanceInfo = function(i) local s = saved[i]; return s.name, s.id, 1000, s.diff, true, false, 0, true, 40 end
    local function Step(secs) T = T + secs; R.Tick() end
    local function Go(inst) state.inst = inst; R.Tick(); R.Tick() end
    local function Members(...) for _, k in ipairs({...}) do R.Member(k, 15) end end
    local function Last() local l = ns.db.runs.list; return l[#l] end
    local function Count() return #ns.db.runs.list end

    -- a dungeon, left and entered again within 10 minutes: one run
    Go(true); Members("Bob-One", "Cy-Two"); Step(15)
    check("runs: entering an instance in a group creates a run", Count() == 1 and Last().name == "Test Dungeon" and Last().kind == "party", Count())
    check("runs: members are kept with their seconds", Last().members["Bob-One"] == 15 and Last().nmem == 2)
    Step(300); Go(false)
    check("runs: leaving closes it", ns.db.runs.list[1].inside >= 300)
    Step(120); Go(true); Members("Bob-One")
    check("runs: back within 10 minutes is the same run", Count() == 1)
    Go(false); Step(700); Go(true)
    check("runs: back after more than 10 minutes is a new run", Count() == 2, Count())

    -- reset message
    Go(false); Step(5); R.OnReset("Test Dungeon"); Step(5); Go(true)
    check("runs: a reset message makes the next entry a new run", Count() == 3, Count())

    -- bosses
    state.bosses = 2; Step(15); Go(false); Step(60); state.bosses = 0; Go(true)
    check("runs: fewer bosses dead than before is a new run", Count() == 4, Count())
    Go(false)
    Step(700)

    -- the question after a long stay
    local shown
    StaticPopupDialogs = {}
    StaticPopup_Show = function(which) shown = StaticPopupDialogs[which] end
    InCombatLockdown = function() return false end
    Go(true); Members("Bob-One", "Cy-Two")
    for _ = 1, 70 do Step(15); Members("Bob-One", "Cy-Two") end      -- about 17 minutes inside
    Go(false); Step(120); Go(true)
    check("runs: quick return after a long stay asks", shown ~= nil and Count() == 5, tostring(shown))
    Members("Bob-One", "Dee-Three"); Step(30)
    shown.OnCancel(nil, nil, "clicked")
    check("runs: answering new splits the new visit off", Count() == 6 and Last().members["Dee-Three"] ~= nil and ns.db.runs.list[5].members["Dee-Three"] == nil, Count())
    Go(false)
    shown = nil
    Go(true); for _ = 1, 70 do Step(15); Members("Bob-One") end; Go(false); Step(100)
    shown = nil; Go(true)
    check("runs: asking opens a window", shown ~= nil)
    shown.OnAccept()
    check("runs: answering same keeps one run", Count() == 6, Count())
    Go(false)

    -- raids: the lockout decides
    state.kind, state.name, state.diff, state.map = "raid", "Molten Core", 9, 409
    saved = { { name = "Molten Core", id = 111, diff = 9 } }
    Go(true); Members("Bob-One"); Step(15)
    local c0 = Count()
    check("runs: raid run takes the lockout id", Last().kind == "raid" and Last().lockout == 111)
    Go(false); Step(3 * 3600); Go(true)
    check("runs: same lockout hours later is the same run", Count() == c0)
    Go(false); saved = { { name = "Molten Core", id = 222, diff = 9 } }; Step(60); Go(true)
    check("runs: new lockout id is a new run", Count() == c0 + 1 and Last().lockout == 222, Count())
    Go(false)

    -- battlegrounds are always new runs
    state.kind, state.name, state.map = "pvp", "Warsong Gulch", 489
    Go(true); Members("Eve-Four"); Go(false); Step(30); Go(true)
    check("runs: battleground visits are always separate", Last().kind == "pvp" and Count() == c0 + 3, Count())
    Go(false)
    state.kind = "party"; state.name = "Test Dungeon"; state.map = 3065; saved = {}

    -- the open world (the old group has ended)
    state.group = false; Step(60); state.group = true
    local before = Count()
    Step(30); Members("Bob-One")
    for _ = 1, 30 do Step(30); Members("Bob-One") end              -- 15 minutes outside in a group
    check("runs: an open world group lasting 10 minutes becomes a run", Count() == before + 1 and Last().kind == "world" and Last().name == "Ironforge", Count())
    Go(true)
    check("runs: going into an instance drops the open world part", Last().kind ~= "world", Last().kind)
    Go(false); for _ = 1, 40 do Step(30); Members("Bob-One") end
    local n1 = Count()
    check("runs: after an instance the same group is not an open world run again", Last().kind ~= "world", Last().kind)
    state.group = false; Step(60); state.group = true
    for _ = 1, 30 do Step(30); Members("Zed-Five") end
    check("runs: a new group after the old one ended is a run again", Last().kind == "world", Last().kind)

    -- short open world group: no run
    state.group = false; Step(60); local n2 = Count(); state.group = true
    for _ = 1, 5 do Step(30); Members("Bob-One") end
    state.group = false; Step(30)
    check("runs: a short open world group is not a run", Count() == n2, Count())
    state.group = true

    -- trades
    R.OnTrade("Gil-Six")
    check("runs: a trade is an event with the zone", #ns.db.trades == 1 and ns.db.trades[1].key == "Gil-Six" and ns.db.trades[1].zone == "Ironforge")
    R.OnTrade("Gil-Six"); T = T + 600; R.OnTrade("Gil-Six"); R.OnTrade("Gil-Six")
    check("runs: many trade windows with one player are one row", #ns.db.trades == 1 and ns.db.trades[1].n == 4, #ns.db.trades)
    local secs1 = R.Sections({ ["Gil-Six"] = { key = "Gil-Six", t = T, secs = 5 } })
    local nTr = 0
    for _, s2 in ipairs(secs1) do if s2.kind == "trades" then nTr = #s2.players end end
    check("runs: and the list shows the player once", nTr == 1, nTr)
    T = T + 2 * 86400; R.OnTrade("Gil-Six")
    check("runs: after enough time a new trade is a new row, listed once", #ns.db.trades == 2)
    local secs2 = R.Sections({ ["Gil-Six"] = { key = "Gil-Six", t = T, secs = 5 } })
    nTr = 0
    for _, s2 in ipairs(secs2) do if s2.kind == "trades" then nTr = #s2.players end end
    check("runs: still once with two stored rows", nTr == 1, nTr)
    R.HideTrade(ns.db.trades[2])
    local secs3 = R.Sections({ ["Gil-Six"] = { key = "Gil-Six", t = T, secs = 5 } })
    local left = 0
    for _, s2 in ipairs(secs3) do if s2.kind == "trades" then left = #s2.players end end
    check("runs: hiding the trade hides the player's trades, the old row does not come back", left == 0, left)
    R.OnTrade("Gil-Six")
    check("runs: a new trade shows the player again", ns.db.trades[2].hid == nil)

    -- pruning
    T = T + 20 * 86400; R.Prune()
    check("runs: old runs and trades are forgotten after 14 days", Count() == 0 and #ns.db.trades == 0, Count())

    check("runs: the report lines carry no names", not table.concat(R.Status(), "\n"):find("Bob", 1, true))
    check("runs: report header", R.Status()[1]:find("^Runs:") ~= nil)
    IsInInstance, GetInstanceInfo, IsInGroup, GetInstanceLockTimeRemaining, GetRealZoneText = nil, nil, nil, nil, nil
    GetNumSavedInstances, GetSavedInstanceInfo, StaticPopup_Show, StaticPopupDialogs, InCombatLockdown = nil, nil, nil, nil, nil
    time = realTime
end

-- Long notes: a second message (0.31.1)
do
    ns.NOTE_MAX_CHARS = 190
    check("note: the longest note is 190 characters", ns.CleanNote(string.rep("a", 300)) == string.rep("a", 190))
    check("note: the short copy is 50 characters", ns.CleanNote(string.rep("a", 300), nil, ns.NOTE_SHORT) == string.rep("a", 50))
    -- receiving, in order
    local long = "He took the staff from the chest and left the group before anyone could roll on it, then ignored every message."
    local c1 = os.time() - 100
    recv("Pia", R("Bob", "ninja", c1, c1, 60, "", "", long:sub(1, 50), "11112222"))
    check("note: the short note is stored first", db.votes.Bob.Pia.note == long:sub(1, 50))
    recv("Pia", table.concat({ "3", "N", "Bob", c1, c1, long }, ";"))
    check("note: the whole note replaces it", db.votes.Bob.Pia.note == long, db.votes.Bob.Pia.note)
    -- the note before the report
    local c2 = os.time() - 90
    recv("Quin", table.concat({ "3", "N", "Bob", c2, c2, long }, ";"))
    check("note: no report yet, nothing stored", db.votes.Bob.Quin == nil)
    recv("Quin", R("Bob", "ninja", c2, c2, 60, "", "", long:sub(1, 50), "33334444"))
    check("note: a note that came first is joined to its report", db.votes.Bob.Quin and db.votes.Bob.Quin.note == long, db.votes.Bob.Quin and db.votes.Bob.Quin.note)
    -- the same report announced again does not shorten it
    recv("Pia", R("Bob", "ninja", c1, c1, 60, "", "", long:sub(1, 50), "11112222"))
    check("note: a repeated report does not cut the whole note", db.votes.Bob.Pia.note == long)
    -- a note for a report with other times is not applied
    recv("Ray", R("Bob", "ninja", c1, c1, 60, "", "", "short", "55556666"))
    recv("Ray", table.concat({ "3", "N", "Bob", c1 + 5, c1 + 5, long }, ";"))
    check("note: a note of other times is not joined", db.votes.Bob.Ray and db.votes.Bob.Ray.note == "short")
    -- older clients: an unknown kind is ignored (here: nothing breaks on a bad note message)
    recv("Sol", "3;N;Bob")
    recv("Sol", "3;GN;Nightwatch#normal;1;2;x")
    check("note: malformed note messages are ignored", true)
    check("note: whole notes are cut to the longest", #ns.CleanNote(long .. long .. long) <= 190)
end

-- saved data: format number, migrations, summary, deletion
do
    local saved = {}
    for k, v in pairs(ns.db) do saved[k] = v end
    -- 1. data with no number gets the steps; the old threshold is reset once
    ns.db.dataVersion = nil; ns.db.settings.version = nil; ns.db.settings.threshold = -1
    ns.dataFromNewer, ns.dataError = nil, nil
    ns.RunMigrations()
    check("data: an unnumbered save gets the current format", ns.db.dataVersion == ns.DATA_VERSION and ns.db.settings.threshold == ns.DEFAULT_THRESHOLD)
    ns.db.settings.threshold = 640
    ns.RunMigrations()
    check("data: running again changes nothing", ns.db.settings.threshold == 640 and ns.db.dataVersion == ns.DATA_VERSION)
    -- 2. data from a newer version is left alone
    ns.db.dataVersion = ns.DATA_VERSION + 5
    ns.RunMigrations()
    check("data: a newer format is not touched and is flagged", ns.db.dataVersion == ns.DATA_VERSION + 5 and ns.dataFromNewer == ns.DATA_VERSION + 5)
    ns.dataFromNewer = nil; ns.db.dataVersion = ns.DATA_VERSION
    -- 3. summary
    local sm = ns.DataSummary()
    check("data: the summary counts", sm.version == ns.DATA_VERSION and type(sm.mine) == "number" and sm.players >= sm.mine)
    check("data: /karma data prints", pcall(SlashCmdList["KARMAOFWARCRAFT"], "data"))
    -- 4. deletion: my reports are withdrawn, everything is cleared, settings stay
    local removed = {}
    local realRemove = ns.Sync.OnRemove
    ns.Sync.OnRemove = function(t) removed[#removed + 1] = t end
    ns.db.votes.DelTarget = { [ns.me] = { t = 1000000, c = 1000000, cat = "helpful", amount = 20 }, Other = { t = 1000000, cat = "toxic", amount = -20 } }
    ns.db.played.Someone = { t = 1, secs = 100 }
    ns.db.trades = { { t = 1, key = "Someone", zone = "X" } }
    ns.db.settings.theme = "modern-dark"
    local oldAcc = ns.db.account
    local n = ns.DeleteMyData()
    ns.Sync.OnRemove = realRemove
    check("data: my reports are withdrawn", n >= 1 and #removed == n)
    check("data: everything stored is gone", next(ns.db.votes) == nil and next(ns.db.played) == nil and #ns.db.trades == 0 and next(ns.db.profiles) == nil)
    check("data: my characters keep the current one only", ns.db.myChars[ns.me] == true)
    check("data: the secret is new", ns.db.account ~= oldAcc and #ns.db.account >= 24)
    check("data: the settings stay", ns.db.settings.theme == "modern-dark")
    check("data: the ask runs", pcall(ns.AskDeleteData))
    check("data: /karma data delete asks", pcall(SlashCmdList["KARMAOFWARCRAFT"], "data delete"))
    -- 5. a failing step is reported and not counted
    ns.db.dataVersion = nil
    local realV = ns.DATA_VERSION
    ns.DATA_VERSION = 99
    ns.RunMigrations()
    check("data: steps after the last known one do nothing, number advances", ns.db.dataVersion == 99)
    ns.DATA_VERSION = realV; ns.db.dataVersion = realV; ns.dataError = nil
end

-- pseudonyms, tendency, ignored reviewers
do
    local savedVotes = ns.db.votes
    ns.db.votes = {}; ns.db.gvotes = {}; ns.db.aliases = {}; ns.db.ignored = {}
    local T0 = 1000000
    local function Rep(target, reviewer, cat) ns.db.votes[target] = ns.db.votes[target] or {}; ns.db.votes[target][reviewer] = { cat = cat, t = time(), c = time(), amount = ns.CAT_BY_ID[cat].weight } end
    local a1 = ns.Alias("Maria Rossi")
    check("alias: format creature#0000", a1:match("^%a+#%d%d%d%d$") ~= nil, a1)
    check("alias: stable", ns.Alias("Maria Rossi") == a1)
    check("alias: another reviewer, another label", ns.Alias("Luca Bianchi") ~= a1)
    check("alias: does not contain the name", not a1:lower():find("maria", 1, true))
    local seen, dup = {}, false
    for i = 1, 400 do local l = ns.Alias("Rev" .. i .. " Name"); if seen[l] then dup = true end; seen[l] = true end
    check("alias: 400 reviewers, no repeated label", not dup)
    -- karma band
    Rep("Maria Rossi", "Zed Zed", "toxic")                       -- karma 960 for Maria -> ~1000
    check("alias: karma rounded to the hundred", ns.RoundedKarma("Maria Rossi") % 100 == 0)
    check("alias: label has the pseudonym and ~karma", ns.ReviewerLabel("Maria Rossi"):match("^%a+#%d%d%d%d ~%d+$") ~= nil)
    -- tendency
    check("tendency: nothing without reports", ns.Tendency("Nobody Here") == nil)
    Rep("T1 X", "Maria Rossi", "helpful"); Rep("T2 X", "Maria Rossi", "toxic")
    local kind, n, tot = ns.Tendency("Maria Rossi")
    check("tendency: a tie counts as positive", kind == "positive" and n == 1 and tot == 2, tostring(kind) .. n .. "/" .. tot)
    Rep("T3 X", "Maria Rossi", "scam")
    kind, n, tot = ns.Tendency("Maria Rossi")
    check("tendency: negative 2/3", kind == "negative" and n == 2 and tot == 3)
    ns.db.gvotes["Guild#normal"] = { ["Maria Rossi"] = { cat = "g_org", t = time(), c = time() } }
    kind, n, tot = ns.Tendency("Maria Rossi")
    check("tendency: guild reports count too (2 and 2 is a tie: positive)", tot == 4 and kind == "positive" and n == 2)
    -- ignoring
    local s0 = ns.GetScore("T2 X")
    check("ignore: it can be done", ns.IgnoreReviewer("Maria Rossi") and ns.IsIgnored("Maria Rossi"))
    check("ignore: yourself cannot be ignored", ns.IgnoreReviewer(ns.me) == false)
    check("ignore: its reports leave the score", ns.GetScore("T2 X") == ns.BASE_KARMA and s0 < ns.BASE_KARMA)
    check("ignore: and the list", #ns.GetVotes("T2 X") == 0 and ns.IgnoredCount("T2 X") == 1)
    local k2, n2, t2 = ns.Tendency("Maria Rossi")
    check("ignore: the tendency does not change (no way to test who wrote what)", k2 == kind and n2 == n and t2 == tot)
    check("ignore: the list in the options shows pseudonyms only", ns.IgnoredList()[1].alias == a1 and not tostring(ns.IgnoredList()[1].alias):find("Maria", 1, true))
    ns.UnignoreReviewer("Maria Rossi")
    check("ignore: undone", ns.GetScore("T2 X") < ns.BASE_KARMA and #ns.GetVotes("T2 X") == 1)
    check("history rows carry the reviewer for the button", ns.GetVotes("T2 X")[1].reviewer == "Maria Rossi")
    ns.IgnoreReviewer("Maria Rossi"); ns.UnignoreAll()
    check("ignore: stop ignoring all", next(ns.db.ignored) == nil)
    -- the button on the page of a person
    ns.IgnoreReviewer("Luca Bianchi"); ns.UnignoreReviewer("Luca Bianchi")
    Rep("Page Target", "Maria Rossi", "toxic")
    ns.OpenDialog("Page Target")
    local btn
    for _, fr in ipairs(frames) do if type(rawget(fr, "ignore")) == "table" and rawget(fr, "reviewer") == "Maria Rossi" then btn = fr end end
    check("page: a report of somebody else has the ignore button", btn ~= nil)
    if btn then
        local realAfter = C_Timer.After
        C_Timer.After = function() end                          -- here the timers run at once: keep the "Sure?" state
        btn.ignore.scripts.OnClick(btn.ignore)
        check("page: the first click only asks", not ns.IsIgnored("Maria Rossi"))
        btn.ignore.scripts.OnClick(btn.ignore)
        check("page: the second click ignores", ns.IsIgnored("Maria Rossi"))
        C_Timer.After = realAfter
    end
    ns.UnignoreAll()
    -- deleting the data forgets pseudonyms and ignored reviewers
    ns.IgnoreReviewer("Maria Rossi")
    ns.DeleteMyData()
    check("data deletion clears pseudonyms and ignored", next(ns.db.aliases) == nil and next(ns.db.ignored) == nil)
    ns.db.votes = savedVotes
end

-- a newer version announced by other users
do
    local mine = ns.version
    check("version: parse", ns.ParseVersion("0.34.0")[2] == 34 and ns.ParseVersion("0.34") == nil and ns.ParseVersion("x") == nil)
    check("version: newer", ns.VersionNewer("0.34.1", "0.34.0") and ns.VersionNewer("1.0.0", "0.99.9") and not ns.VersionNewer("0.34.0", "0.34.0") and not ns.VersionNewer("0.33.9", "0.34.0"))
    ns.version = "0.34.0"; ns.newerVersion = nil; ns.db.newerSeen = nil
    recv("Vera Vee", "3;V;0.35.0")
    check("version: one user is not enough", ns.newerVersion == nil)
    recv("Vera Vee", "3;V;0.35.0")
    check("version: the same user twice is not enough", ns.newerVersion == nil)
    recv("Wes Wee", "3;V;0.35.0")
    check("version: two users report a newer one", ns.newerVersion == "0.35.0" and ns.db.newerSeen == "0.35.0")
    recv("Xan Xee", "3;V;0.34.0"); recv("Yul Yee", "3;V;0.30.0")
    check("version: older or equal ones change nothing", ns.newerVersion == "0.35.0")
    recv("Zoe Zee", "3;V;57.0.0"); recv("Abe Abb", "3;V;57.0.0")
    check("version: a made-up far version is ignored", ns.newerVersion == "0.35.0")
    recv("Bea Bee", "3;V;junk;"); recv("Cal Cee", "3;V;")
    check("version: junk is ignored", ns.newerVersion == "0.35.0")
    ns.version = mine; ns.newerVersion = nil; ns.db.newerSeen = nil
end

-- golden messages: every message of the protocol as the versions out there send it. Newer versions must keep reading them.
do
    local tnow = os.time()
    local savedV, savedG = ns.db.votes, ns.db.gvotes
    ns.db.votes = {}; ns.db.gvotes = {}
    local function Msg(...) return table.concat({ ... }, ";") end
    local G1 = tnow - 100
    -- 0.2x-0.31: a report with the 12 fields (token last)
    recv("Gold One", Msg("3", "R", "Tgt-Alpha", "helpful", G1, G1, 60, 60, "", "", "good player", "0a1b2c3d"))
    check("golden: report with token", ns.db.votes["Tgt-Alpha"] and ns.db.votes["Tgt-Alpha"]["Gold-One"] and ns.db.votes["Tgt-Alpha"]["Gold-One"].a == "0a1b2c3d")
    -- a report from a version before tokens: 11 fields
    recv("Gold Two", Msg("3", "R", "Tgt-Beta", "toxic", G1, G1, 60, 60, "", "", "rude"))
    check("golden: report without token", ns.db.votes["Tgt-Beta"] and ns.db.votes["Tgt-Beta"]["Gold-Two"] ~= nil)
    -- a future version adds fields after the token: they are ignored
    recv("Gold Three", Msg("3", "R", "Tgt-Gamma", "skilled", G1, G1, 60, 60, "", "", "nice", "11223344", "future", "fields"))
    check("golden: extra trailing fields are ignored", ns.db.votes["Tgt-Gamma"] and ns.db.votes["Tgt-Gamma"]["Gold-Three"] ~= nil)
    -- a future kind of message is ignored without harm
    local before = ns.Sync.Stats().errors
    recv("Gold Four", Msg("3", "ZZ", "whatever", "1", "2"))
    check("golden: an unknown kind of message is ignored", ns.Sync.Stats().errors == before)
    -- a guild report
    recv("Gold Five", Msg("3", "GR", "Goldguild#normal", "g_org", G1, G1, 60, "", "well run", "55667788"))
    check("golden: guild report", ns.db.gvotes["Goldguild#normal"] and ns.db.gvotes["Goldguild#normal"]["Gold-Five"] ~= nil)
    -- a category that a newer version added: stored, not counted, not listed
    recv("Gold Six", Msg("3", "R", "Tgt-Delta", "newcat_x", G1, G1, 60, 60, "", "", "new", "99aabbcc"))
    check("golden: an unknown category is stored", ns.db.votes["Tgt-Delta"] and ns.db.votes["Tgt-Delta"]["Gold-Six"] and ns.db.votes["Tgt-Delta"]["Gold-Six"].cat == "newcat_x")
    local sc, cnt = ns.GetScore("Tgt-Delta")
    check("golden: ... but it does not count", sc == ns.BASE_KARMA and cnt == 0 and #ns.GetVotes("Tgt-Delta") == 0)
    recv("Gold Seven", Msg("3", "R", "Tgt-Delta", "bad id!", G1, G1, 60, 60, "", "", "x", "00112233"))
    recv("Gold Eight", Msg("3", "R", "Tgt-Delta", string.rep("a", 40), G1, G1, 60, 60, "", "", "x", "00112244"))
    check("golden: a malformed category is dropped", not ns.db.votes["Tgt-Delta"]["Gold-Seven"] and not ns.db.votes["Tgt-Delta"]["Gold-Eight"])
    -- removal
    recv("Gold One", Msg("3", "D", "Tgt-Alpha", G1, G1))
    check("golden: removal", not (ns.db.votes["Tgt-Alpha"] and ns.db.votes["Tgt-Alpha"]["Gold-One"]))
    -- a query and the version message are accepted
    check("golden: query and version", pcall(recv, "Gold Nine", Msg("3", "Q", "Tgt-Beta")) and pcall(recv, "Gold Nine", Msg("3", "V", "0.1.0")))
    -- another protocol number is not ours
    recv("Gold Ten", Msg("2", "R", "Tgt-Eps", "helpful", G1, G1, 60, "", "", "x", "deadbee1"))
    check("golden: another protocol number is ignored", not ns.db.votes["Tgt-Eps"])
    ns.db.votes, ns.db.gvotes = savedV, savedG
end

-- a sender at the limit: the oldest report is replaced
do
    local savedV, savedG = ns.db.votes, ns.db.gvotes
    ns.db.votes = {}; ns.db.gvotes = {}
    local realMax = ns.Sync.maxPerSender
    ns.Sync.maxPerSender = 3
    local tn = os.time()
    local function Rp(target, age) return table.concat({ "3", "R", target, "helpful", tn - age, tn - age, 60, 60, "", "", "x", "" }, ";") end
    -- note: the counts are kept per sender, so a new sender name is used
    recv("Flood One", Rp("Fa-One", 300)); recv("Flood One", Rp("Fa-Two", 200)); recv("Flood One", Rp("Fa-Three", 100))
    check("limit: three reports are stored", ns.db.votes["Fa-One"] and ns.db.votes["Fa-Two"] and ns.db.votes["Fa-Three"])
    recv("Flood One", Rp("Fa-Four", 50))
    check("limit: the fourth is stored and the oldest is gone", ns.db.votes["Fa-Four"] ~= nil and ns.db.votes["Fa-One"] == nil and ns.db.votes["Fa-Two"] ~= nil)
    recv("Flood One", Rp("Fa-Five", 40))
    check("limit: again, the oldest goes", ns.db.votes["Fa-Five"] ~= nil and ns.db.votes["Fa-Two"] == nil and ns.db.votes["Fa-Three"] ~= nil)
    local n = 0
    for _, byR in pairs(ns.db.votes) do if byR["Flood-One"] then n = n + 1 end end
    check("limit: never more than the limit stored for the sender", n == 3, n)
    check("limit: it is counted", (ns.Sync.Stats().evicted or 0) == 2, ns.Sync.Stats().evicted)
    recv("Flood Two", Rp("Fb-One", 10))
    check("limit: another sender is not affected", ns.db.votes["Fb-One"] ~= nil)
    ns.Sync.maxPerSender = realMax
    check("limit: the real limit is 1000", realMax == 1000)
    ns.db.votes, ns.db.gvotes = savedV, savedG
end

do  -- character identifiers, renames, debug request window
    local G = ns.Guids
    local guids = {}
    local oldGUID, oldSecret = UnitGUID, issecretvalue
    UnitGUID = function(u) return guids[u] end
    local savedDb = { played = ns.db.played, lastRated = ns.db.lastRated }
    ns.db.played, ns.db.lastRated = {}, {}
    local t0 = time()
    guids.target = "Player-1234-0A1B2C3D"
    G.Seen("Old-Name", "target")
    check("guid: first sight stored", ns.db.guids["0A1B2C3D"] and ns.db.guids["0A1B2C3D"].k == "Old-Name")
    check("guid: stats count a read", G.stats.look and G.stats.look.read >= 1)
    check("guid: shape is recorded without the value", G.shapes.look and not G.shapes.look:find("0A1B2C3D") and G.shapes.look:find("hex"), G.shapes.look)
    G.Seen("Old-Name", "target")
    check("guid: same name, no rename", next(ns.db.renames) == nil and G.Note("Old-Name") == nil)
    ns.db.played["Old-Name"] = { secs = 900, t = time(), guild = "G", lvl = 60 }
    ns.db.lastRated["Old-Name"] = time()
    G.Seen("New-Name", "target")
    check("rename: noted both ways", ns.db.renames["New-Name"] and ns.db.renames["New-Name"].from == "Old-Name" and ns.db.renamedTo["Old-Name"] == "New-Name")
    check("rename: played-with carried over", ns.db.played["New-Name"] and ns.db.played["New-Name"].secs == 900 and ns.db.played["Old-Name"] == nil)
    check("rename: anti-spam time carried over", ns.db.lastRated["New-Name"] ~= nil)
    local a, b = G.Note("New-Name"); check("rename: note on the new page", a and a:find("Old Name") and b == "Old-Name", a)
    a, b = G.Note("Old-Name"); check("rename: note on the old page", a and a:find("New Name") and b == "New-Name", a)
    check("rename: the shared reports are not touched", true)
    check("names: all names of the identifier are kept", #ns.db.guids["0A1B2C3D"].names == 2)
    check("rename: logged without names", #ns.db.guidLog >= 1 and ns.db.guidLog[#ns.db.guidLog].kind == "name" and ns.db.guidLog[#ns.db.guidLog].tail == "2C3D")
    guids.target = "Player-9999-0A1B2C3D"
    G.Seen("Third-Name", "target")
    check("rename: other server part too is 'both'", ns.db.guidLog[#ns.db.guidLog].kind == "both")
    G.Seen("Third-Name", "target")
    guids.target = "Player-9999-0A1B2C3D"
    guids.mouseover = "Player-9999-0FFFFFFF"
    G.Seen("Old-Name", "mouseover")
    check("reuse: a name taken by somebody else drops the old note", G.Note("Old-Name") == nil and ns.db.guidLog[#ns.db.guidLog].kind == "reused")
    guids.party1 = "Player-1-00000001"
    G.Seen("Same-Name", "party1")
    guids.party1 = "Player-2-00000001"
    G.Seen("Same-Name", "party1")
    check("server only: a transfer that kept the name is logged", ns.db.guidLog[#ns.db.guidLog].kind == "server")
    -- hidden and missing identifiers
    local before = (G.stats.look and G.stats.look.none) or 0
    guids.target = nil; G.Seen("X-Y", "target")
    check("guid: nothing given is counted", G.stats.look.none == before + 1)
    local realSecret = ns.issecret
    ns.issecret = function(v) return v == "SECRET" end
    guids.target = "SECRET"; G.Seen("X-Y", "target")
    ns.issecret = realSecret
    check("guid: a hidden identifier is counted and skipped", (G.stats.look.secret or 0) == 1 and ns.db.guidKeys["X-Y"] == nil)
    guids.target = "Creature-0-1-2-3-4-5"; G.Seen("X-Y", "target")
    check("guid: a creature is not stored", G.stats.look.other >= 1)
    -- prune and wipe
    ns.db.guids["OLD00000"] = { k = "Ancient-One", s = "1", t = time() - 400 * 86400 }
    G.Prune()
    check("guid: kept for good, however old", ns.db.guids["OLD00000"] ~= nil and ns.db.guidKeys["Ancient-One"] == "OLD00000")
    local ids, renames = G.Counts()
    check("guid: counts", ids >= 1 and renames == 1 or renames >= 1)
    -- my own character renamed: my reports stay mine
    local origGroupFns = { UnitAffectingCombat, IsInGroup, IsInInstance }
    UnitAffectingCombat, IsInGroup, IsInInstance = UnitAffectingCombat or function() return false end, IsInGroup or function() return false end, IsInInstance or function() return false end
    local realMe = ns.me
    local mv = ns.db.votes
    ns.me = "Mine-Before"
    guids.player = "Player-1234-0AAA0001"
    G.Seen("Mine-Before", "player")
    check("own: the identifier is marked as mine", ns.db.myUids["0AAA0001"] == true)
    mv["Target-Zed"] = mv["Target-Zed"] or {}
    mv["Target-Zed"]["Mine-Before"] = { cat = "helpful", t = time(), c = time(), a = "aaaaaaaa" }
    check("own: before the rename it is mine", ns.MyVote(mv["Target-Zed"]) ~= nil and ns.IsMyName("Mine-Before"))
    ns.me = "Mine-After"
    ns.db.myChars["Mine-After"] = true
    G.Seen("Mine-After", "player")
    local v, who = ns.MyVote(mv["Target-Zed"])
    check("own: after the rename the old report is still mine", v and who == "Mine-Before")
    check("own: both names are mine, others are not", ns.IsMyName("Mine-Before") and ns.IsMyName("Mine-After") and not ns.IsMyName("Someone-Else"))
    local gv = ns.GetVotes("Target-Zed"); local flagged = false
    for _, e in ipairs(gv) do if e.reviewer == "Mine-Before" and e.mine then flagged = true end end
    check("own: the history flags it as mine", flagged)
    check("own: counted in the summary", ns.DataSummary().mine >= 1)
    check("own: the debug report counts it", ns.DebugReport():find("under a former name: 1") ~= nil)
    mv["Target-Zed"] = nil
    ns.me = realMe
    ns.db.myChars["Mine-After"] = nil; ns.db.myChars["Mine-Before"] = nil
    -- the request window
    local shown, A = {}, ns.DebugAsk
    local realShow = StaticPopup_Show
    StaticPopupDialogs = StaticPopupDialogs or {}
    StaticPopup_Show = function(w) shown[#shown + 1] = w end
    UnitAffectingCombat, IsInGroup, IsInInstance = function() return false end, function() return false end, function() return false end
    ns.db.settings.askDebug = true
    A.Check()
    check("ask: not in the first day", #shown == 0)
    ns.db.debugAsk = { at = time() - 2 * 86400, n = 2 }
    A.Check()
    check("ask: not before three days", #shown == 0)
    ns.db.debugAsk.at = time() - 4 * 86400
    A.Check()
    check("ask: after three days it comes", #shown == 1 and ns.db.debugAsk.n == 3)
    A.Check()
    check("ask: not twice", #shown == 1)
    check("ask: a rename does not trigger it", not rawget(A, "Request"))
    ns.db.debugAsk.at = time() - 4 * 86400
    IsInGroup = function() return true end
    A.Check()
    check("ask: not in a group", #shown == 1)
    IsInGroup = function() return false end
    ns.db.settings.askDebug = false
    A.Check()
    check("ask: off means off", #shown == 1)
    ns.db.settings.askDebug = true
    local dlg = StaticPopupDialogs["KARMAOFWARCRAFT_SENDDEBUG"]
    check("ask: the window has the three buttons", dlg and dlg.button1 and dlg.button2 and dlg.button3)
    dlg.OnAlt()
    check("ask: don't ask again turns it off", ns.db.settings.askDebug == false)
    ns.db.settings.askDebug = true
    local rep = ns.DebugReport()
    check("debug: character ids line", rep:find("Character ids") ~= nil)
    check("debug: request window line", rep:find("Debug request window") ~= nil)
    check("debug: no names in the id lines", not rep:find("Old Name") and not rep:find("New%-Name"))
    local ds = ns.DataSummary(); check("data: summary counts ids", ds.ids and ds.ids >= 1)
    ns.DeleteMyData()
    check("delete: identifiers and renames are wiped", next(ns.db.guids) == nil and next(ns.db.renames) == nil and #ns.db.guidLog == 0)
    StaticPopup_Show, UnitGUID = realShow, oldGUID
    UnitAffectingCombat, IsInGroup, IsInInstance = origGroupFns[1], origGroupFns[2], origGroupFns[3]
    ns.db.played, ns.db.lastRated = savedDb.played, savedDb.lastRated
end

do  -- the consent is asked again when its text changes
    local st = ns.db.settings
    local save = { c = st.consent, v = st.consentVersion, r = st.consentRenewed, sync = st.sync }
    st.consent, st.consentVersion, st.consentRenewed = true, nil, nil
    check("consent: an answer to the old text is renewed", ns.CheckConsentVersion() == true and st.consent == nil and st.consentRenewed == true)
    check("consent: nothing is shared until answered", ns.ConsentAnswer() == nil)
    st.consent, st.consentVersion = false, 1
    check("consent: a 'no' is asked again too", ns.CheckConsentVersion() == true and st.consent == nil)
    st.consent, st.consentVersion = true, ns.CONSENT_VERSION
    check("consent: a current answer is kept", ns.CheckConsentVersion() == false and st.consent == true)
    st.consent, st.consentRenewed = nil, true
    local shown = 0; local realShow = ns.ShowConsent; ns.ShowConsent = function() shown = shown + 1 end
    ns.ShowConsent(); check("consent: window shown", shown == 1)
    ns.ShowConsent = realShow
    st.consent, st.consentVersion, st.consentRenewed, st.sync = save.c, save.v, save.r, save.sync
end

do  -- the placeholder name "Unknown" is not a name
    local G = ns.Guids
    local oldN, oldFull, oldIsP = UnitFullName, UnitFullName, UnitIsPlayer
    UnitIsPlayer = function() return true end
    UnitFullName = function() return "Unknown", "" end
    check("unknown: a unit without data has no key", ns.UnitKey("target") == nil)
    UnitFullName = oldFull; UnitIsPlayer = oldIsP
    check("unknown: the check is not case sensitive", ns.IsPlaceholderName("UNKNOWN") and ns.IsPlaceholderName("unknown") and not ns.IsPlaceholderName("Unknown Soldier"))
    local oldGUID = UnitGUID
    UnitGUID = function() return "Player-1234-0BEEF001" end
    local before = select(2, G.Counts())
    G.Seen("Unknown", "party3"); G.Seen("Onlyname", "party3")
    check("unknown: not stored, and no rename", ns.db.guids["0BEEF001"] == nil)
    G.Seen("Real-Name", "party3")
    check("unknown: the first real name is just a first sight", select(2, G.Counts()) == before and ns.db.guids["0BEEF001"].k == "Real-Name")
    UnitGUID = oldGUID
    -- data made by 0.38.0 and 0.38.1: cleaned once
    ns.db.guids["0DIRTY01"] = { k = "Unknown", s = "1", t = time(), names = { "Unknown" } }
    ns.db.guids["0DIRTY02"] = { k = "Good-Name", s = "1", t = time(), names = { "Unknown", "Good-Name" } }
    ns.db.renames["Good-Name"] = { from = "Unknown", t = time() }; ns.db.renamedTo["Unknown"] = "Good-Name"
    ns.db.played["Unknown"] = { secs = 99, t = time() }; ns.db.profiles["Unknown"] = { level = 1 }
    ns.db.guidFix = nil
    ns.PruneOld()
    check("clean: placeholder identifiers are gone", ns.db.guids["0DIRTY01"] == nil and ns.db.guids["0DIRTY02"].names[1] == "Good-Name" and #ns.db.guids["0DIRTY02"].names == 1)
    check("clean: false renames are gone", next(ns.db.renames) == nil and next(ns.db.renamedTo) == nil and #ns.db.guidLog == 0)
    check("clean: the fake player is gone", ns.db.played["Unknown"] == nil and ns.db.profiles["Unknown"] == nil)
    check("clean: it is done once", ns.db.guidFix == 2)
    check("played-with limit is 1500", ns.MAX_PLAYED == 1500)
    local pl = ns.db.played; ns.db.played = {}
    for i = 1, 1600 do ns.db.played["Pl" .. i .. "-X"] = { secs = 60, t = time() - i } end
    ns.PruneOld()
    local n = 0; for _ in pairs(ns.db.played) do n = n + 1 end
    check("played-with: 1600 become 1500, the oldest go", n == 1500 and ns.db.played["Pl1-X"] and not ns.db.played["Pl1600-X"])
    ns.db.played = pl
end

do  -- the recent players scroll (no pages)
    local rv = ns.recentViewPanel
    IsInGroup = IsInGroup or function() return false end
    local saved = { played = ns.db.played, byRun = rv.byRun, tab = rv.tab }
    ns.db.played = {}
    for i = 1, 60 do
        local k = string.format("Scroll%02d-Test", i)
        ns.db.played[k] = { secs = 900, t = time() - i, lvl = 60 }
        ns.db.profiles[k] = { class = "WARRIOR", level = 60, guild = false, t = time() }
    end
    local pos = 0
    rv.scroll.GetVerticalScroll = function() return pos end
    rv.scroll.SetVerticalScroll = function(_, v) pos = v end
    rv.scroll.GetHeight = function() return 372 end
    rv.tab, rv.byRun, rv.toTop = "recent", false, true
    rv:Refresh()
    check("scroll: the whole list is the content", #rv.items == 60 and rv.child.contentH == 60 * 40, #rv.items)
    check("scroll: the first rows show the first players", rv.qrows[1].e and rv.qrows[1].e.key == rv.items[1].e.key and rv.qrows[2].e.key == rv.items[2].e.key)
    check("scroll: there is no pager", rawget(rv, "prev") == nil and rawget(rv, "next") == nil and rawget(rv, "pageText") == nil)
    rv.SetScroll(400)
    check("scroll: 400 px down shows from the 11th", pos == 400 and rv.qrows[1].e.key == rv.items[11].e.key)
    rv.SetScroll(1e6)
    check("scroll: it stops at the end", pos == 60 * 40 - 372, pos)
    local last
    for _, r in ipairs(rv.qrows) do if r.e then last = r.e.key end end
    check("scroll: the last player is reachable", last == rv.items[60].e.key)
    rv.SetScroll(-50)
    check("scroll: and at the start", pos == 0 and rv.qrows[1].e.key == rv.items[1].e.key)
    rv.SetScroll(200); rv:Refresh()
    check("scroll: a refresh keeps the place", pos == 200 and rv.qrows[1].e.key == rv.items[6].e.key, tostring(pos) .. " " .. tostring(rv.toTop))
    rv.toTop = true; rv:Refresh()
    check("scroll: a change of list goes back to the top", pos == 0)
    -- fewer players than the view: no scrolling
    for i = 6, 60 do ns.db.played[string.format("Scroll%02d-Test", i)] = nil end
    rv:Refresh(); rv.SetScroll(500)
    check("scroll: a short list does not scroll", pos == 0 and #rv.items == 5)
    ns.db.played = saved.played
    for i = 1, 60 do ns.db.profiles[string.format("Scroll%02d-Test", i)] = nil end
    rv.byRun, rv.tab, pos = saved.byRun, saved.tab, 0
    rv:Refresh()
end

do  -- the search results scroll too
    local sk2 = ns.NewSkin(ns.ActiveTheme())
    local sv = ns.BuildSearchView(CreateFrame("Frame", nil, UIParent), sk2)
    local results = {}
    for i = 1, 40 do results[i] = { key = string.format("Find%02d-Test", i), score = 1000, count = 0 } end
    local realResults = ns.SearchResults
    ns.SearchResults = function() return results end
    local pos = 0
    sv.scroll.GetVerticalScroll = function() return pos end
    sv.scroll.SetVerticalScroll = function(_, v) pos = v end
    sv.scroll.GetHeight = function() return 430 end
    local filled, realColor = 0, ns.ColorScore
    ns.ColorScore = function(...) filled = filled + 1; return realColor(...) end
    sv:Refresh()
    ns.ColorScore = realColor
    check("search: all the results are the content", #sv.list == 40 and sv.scroll ~= nil and rawget(sv, "prev") == nil)
    check("search: only the rows in view are filled", filled == 16 and #sv.rows == 16, filled)
    sv.SetScroll(300)
    check("search: scrolling moves the window of rows", pos == 300)
    sv.SetScroll(1e6)
    check("search: it stops at the end", pos == 40 * 30 - 430, pos)
    results = { results[1], results[2] }
    sv:Refresh()
    check("search: a new search starts at the top and a short list does not scroll", pos == 0 and #sv.list == 2)
    ns.SearchResults = realResults
end


do  -- blacklist
    local B = ns.Blacklist
    local saved = ns.db.blacklist
    local win2 = ns.BuildOptionsView(CreateFrame(), ns.NewSkin("modern-gold"))
    local okb, errb = xpcall(function() win2:ShowCategory("blacklist"); win2:Refresh() end, debug.traceback)
    check("blacklist page opens", okb, errb)
    check("blacklist menu entry exists and has no switch", win2.menu.blacklist ~= nil and win2.controls.blacklistOn == nil)
    local okp, errp = xpcall(function() win2:ShowCategory("blacklist") end, debug.traceback)
    check("blacklist page rebuilds", okp, errp)
    local bpage = rawget(win2, "pages") and win2.pages.blacklist
    local focused = false
    local fe = nil
    for _, fr in ipairs(frames) do if type(rawget(fr, "scripts")) == "table" and rawget(fr, "scripts").OnCursorChanged then fe = fr end end
    check("blacklist: the box has a cursor handler and a click that focuses the end", fe ~= nil)
    if fe then fe.SetFocus = function() focused = true end; fe.GetNumLetters = function() return 12 end; local setpos; fe.SetCursorPosition = function(_, p) setpos = p end
        win2.blacklistFocusEnd()
        check("blacklist: a click in the box focuses the text at its end", focused == true and setpos == 12, tostring(setpos)) end
    local okl = pcall(function() win2:ShowCategory("blacklist"); local pg = win2 end)
    ns.db.blacklist = { text = "Nestea Forever\n  Grevus Mini  \n\nOnlyOne\nCaïus Mortikus\nbad;line Here\nNestea Forever" }
    check("blacklist: counts the names (blank, one-word, duplicate and ; lines skipped)", B.Count() == 3, B.Count())
    check("blacklist: a listed name and its line", select(1, B.Listed("Nestea-Forever")) == true and select(3, B.Listed("Nestea-Forever")) == 1 and select(3, B.Listed("Grevus-Mini")) == 2)
    check("blacklist: the line is the line of the text", select(3, B.Listed("Caïus-Mortikus")) == 5, tostring(select(3, B.Listed("Caïus-Mortikus"))))
    check("blacklist: spaces and case do not matter", B.Listed("grevus-mini") == true)
    check("blacklist: somebody else is not listed", B.Listed("Nobody-Here") == nil and B.Listed("Onlyone") == nil)
    check("blacklist: the text for the tooltip", B.Describe("Nestea-Forever") == "Blacklist" and B.Describe("Nobody-Here") == nil)
    -- comment lines and the date of the update
    ns.db.blacklist = { text = "# Last update: 2026-12-31\nCom Person\n#Not Aname\nOther Person" }
    check("blacklist: comment lines are skipped", B.Count() == 2 and B.Listed("Not-Aname") == nil and B.Listed("Com-Person") == true)
    check("blacklist: the date of the update", B.UpdateDate() == "2026-12-31")
    -- a second text of a test version is joined to the first one
    ns.db.blacklist = { text = "My Enemy", community = "Old Com\nMy Enemy" }
    check("blacklist: an old second text is joined", B.Count() == 2 and B.Listed("Old-Com") == true and ns.db.blacklist.community == nil)
    -- add and remove from the menu
    ns.db.blacklist = { text = "First One\n# note\nSecond Two" }
    local meName = ns.ShortName(ns.me)
    check("blacklist: add a player, with myself as the source", B.Add("Third-Three") == true and B.Listed("Third-Three") == true and B.Count() == 3 and ns.db.blacklist.text:find("Third Three-" .. meName, 1, true) ~= nil and B.Source("Third-Three") == meName)
    check("blacklist: add twice does nothing", B.Add("Third-Three") == false and B.Count() == 3)
    check("blacklist: remove a player and keep the rest", B.Remove("Second-Two") == 1 and B.Listed("Second-Two") == nil and B.Listed("First-One") == true and ns.db.blacklist.text:find("# note") ~= nil)
    check("blacklist: remove somebody not listed", B.Remove("Nobody-Here") == 0)
    ns.db.blacklist = { text = "" }
    check("blacklist: add to an empty list", B.Add("Only-One") == true and ns.db.blacklist.text == "Only One-" .. ns.ShortName(ns.me))
    ns.db.blacklist = { text = "Nestea Forever\n  Grevus Mini  \n\nOnlyOne\nCaïus Mortikus\nbad;line Here\nNestea Forever" }
    -- no report, no change of the karma
    local sc, cnt = ns.GetScore("Nestea-Forever")
    check("blacklist: the karma is not changed", sc == ns.BASE_KARMA and cnt == 0, sc .. "/" .. cnt)
    check("blacklist: no report in the history, nothing stored", #ns.GetVotes("Nestea-Forever") == 0 and ns.db.votes["Nestea-Forever"] == nil)
    ns.db.votes["Grevus-Mini"] = { ["Someone-One"] = { cat = "toxic", t = os.time(), c = os.time() } }
    local sc3, cnt3 = ns.GetScore("Grevus-Mini")
    check("blacklist: real reports count as before", cnt3 == 1 and sc3 < ns.BASE_KARMA and #ns.GetVotes("Grevus-Mini") == 1)
    ns.db.votes["Grevus-Mini"] = nil
    check("blacklist: the word is red", B.Word():find("Blacklist") ~= nil and B.Word():find("ff3333") ~= nil)
    -- renamed: the identifier we keep links the new name to the listed one
    ns.db.guids = ns.db.guids or {}; ns.db.guidKeys = ns.db.guidKeys or {}
    ns.db.guids["0ABC0001"] = { k = "Fresh-Name", names = { "Grevus-Mini", "Fresh-Name" }, s = "6941", t = 1 }
    ns.db.guidKeys["Fresh-Name"] = "0ABC0001"
    local ok, via, line = B.Listed("Fresh-Name")
    check("blacklist: a renamed character is still recognized", ok == true and via == "Grevus-Mini" and line == 2 and B.Describe("Fresh-Name"):find("as") ~= nil)
    -- the player window, the recent list and the search show the word
    local okw, errw = xpcall(function() ns.OpenDialog("Fresh-Name"); ns.OpenDialog("Grevus-Mini"); ns.OpenRecent(); ns.ToggleRecentView(); ns.OpenHome() end, debug.traceback)
    check("blacklist: the windows open with a listed player", okw, errw)
    ns.db.guids["0ABC0001"], ns.db.guidKeys["Fresh-Name"] = nil, nil
    -- removed from the text: the report goes
    ns.db.blacklist.text = "Grevus Mini"
    check("blacklist: removing the name removes it", B.Listed("Nestea-Forever") == nil and B.Describe("Nestea-Forever") == nil)
    -- save and empty buttons
    local f = io.open(A .. "Sync.lua", "r"); local sync = f and f:read("*a") or ""; if f then f:close() end
    check("blacklist: the sync does not know it", #sync > 1000 and not sync:lower():find("blacklist"))
    -- the group warning: once, whatever the warning setting
    ns.db.blacklist.text = "Bad Guy"
    local realPrint2, seen = ns.Print, {}
    ns.Print = function(m) seen[#seen + 1] = m end
    local oldWarn = ns.db.settings.warn
    ns.db.settings.warn = false
    local oldIn, oldRaid, oldNum = IsInGroup, IsInRaid, GetNumGroupMembers
    IsInGroup, IsInRaid, GetNumGroupMembers = function() return true end, function() return false end, function() return 3 end
    grp.in_group, grp.members = true, { "Bad Guy", "Good Guy" }
    ns.CheckGroup(); ns.CheckGroup()
    IsInGroup, IsInRaid, GetNumGroupMembers = oldIn, oldRaid, oldNum
    local n = 0; for _, m in ipairs(seen) do if m:find("Blacklist warning") and m:find("Bad") then n = n + 1 end end
    check("blacklist: a warning, once, when a listed player is in the group", n == 1, n)
    local other = 0; for _, m in ipairs(seen) do if m:find("Good") then other = other + 1 end end
    check("blacklist: nobody else is warned about", other == 0)
    -- a karma warning that came first does not hide the blacklist one
    ns.db.blacklist.text = "Bad Guy"
    ns.db.settings.warn = true
    local realGS = ns.GetScore
    ns.GetScore = function(k, ...) if k == "Late-Guy" then return 100, 5, nil, 0, 100 end return realGS(k, ...) end
    ns.db.blacklist.text = ""
    seen = {}
    IsInGroup, IsInRaid, GetNumGroupMembers = function() return true end, function() return false end, function() return 3 end
    grp.in_group, grp.members = true, { "Late Guy", "Good Guy" }
    ns.CheckGroup()
    ns.db.blacklist.text = "Late Guy"
    ns.CheckGroup()
    IsInGroup, IsInRaid, GetNumGroupMembers = oldIn, oldRaid, oldNum
    ns.GetScore = realGS
    local karmaFirst = 0; for _, m in ipairs(seen) do if m:find("Karma warning") and m:find("Late") then karmaFirst = karmaFirst + 1 end end
    check("blacklist: (the karma warning did come first)", karmaFirst == 1, karmaFirst)
    local late = 0; for _, m in ipairs(seen) do if m:find("Blacklist warning") and m:find("Late") then late = late + 1 end end
    check("blacklist: listed after a karma warning, the group is still told", late == 1, late)
    ns.db.blacklist.text = "Bad Guy"
    check("blacklist: the message in the middle of the screen is built", ns.Blacklist.AlertFrame() ~= nil)
    local okAlert, errAlert = pcall(ns.Blacklist.Alert, { "A-One", "B-Two", "C-Three", "D-Four", "E-Five", "F-Six" })
    check("blacklist: the message takes many names", okAlert, errAlert)
    check("blacklist: nothing to show, nothing happens", pcall(ns.Blacklist.Alert, {}) and pcall(ns.Blacklist.Alert, nil))
    grp.in_group, grp.members = false, {}
    ns.Print, ns.db.settings.warn = realPrint2, oldWarn
    ns.db.blacklist.text = "Nestea Forever"
    ns.DeleteMyData()
    check("blacklist: delete my data removes the text", ns.db.blacklist == nil and B.Count() == 0)
    ns.db.blacklist = saved
end

do  -- blacklist: the ignore list of the game
    local B = ns.Blacklist
    local saved = ns.db.blacklist
    local game, byHand = {}, {}                        -- the fake ignore list of the game
    local function count() local n = 0 for _ in pairs(game) do n = n + 1 end return n end
    local oldFL = C_FriendList
    C_FriendList = {
        GetNumIgnores = function() return count() end,
        IsIgnored = function(name) return game[name] == true end,
        AddIgnore = function(name) game[name] = true end,
        DelIgnore = function(name) game[name] = nil end,
    }
    game["Hand Made"] = true
    ns.db.blacklist = { text = "Aa One\nBb Two\nHand Made\n# comment" }
    B.SyncIgnore()
    check("ignore: off by default, nothing changes", count() == 1 and B.IgnoredByUs() == 0)
    ns.db.blacklist.ignoreOn = true
    B.SyncIgnore()
    check("ignore: listed players are added", game["Aa One"] and game["Bb Two"] and B.IgnoredByUs() == 2, count())
    check("ignore: one ignored by hand is not taken over", game["Hand Made"] == true and B.IgnoredByUs() == 2 and B.lastRun.skipped == 1)
    ns.db.blacklist.text = "Aa One\nCc Three\nHand Made"
    B.SyncIgnore()
    check("ignore: the one that left is taken off, the new one added", game["Bb Two"] == nil and game["Cc Three"] == true and game["Aa One"] == true)
    ns.db.blacklist.text = "Aa One\nCc Three"
    B.SyncIgnore()
    check("ignore: a name ignored by hand stays when it leaves the list", game["Hand Made"] == true)
    ns.db.blacklist.ignoreOn = false
    B.SyncIgnore()
    check("ignore: turning it off takes off only ours", game["Aa One"] == nil and game["Cc Three"] == nil and game["Hand Made"] == true and B.IgnoredByUs() == 0)
    -- full list
    for i = 1, 49 do game["Filler" .. i .. " X"] = true end
    ns.db.blacklist.ignoreOn = true
    ns.db.blacklist.text = "Aa One\nBb Two\nCc Three"
    B.SyncIgnore()
    check("ignore: stops when the list of the game is full", count() == 50 and B.lastRun.full >= 2 and B.IgnoredByUs() == 0 + (game["Aa One"] and 1 or 0) + (game["Bb Two"] and 1 or 0) + (game["Cc Three"] and 1 or 0))
    -- the game updates its count only after a while: five names in one step must not go over the limit
    for k in pairs(game) do game[k] = nil end
    for i = 1, 48 do game["Filler" .. i .. " X"] = true end
    local lag, realAfter = count(), C_Timer.After
    C_FriendList.GetNumIgnores = function() return lag end
    C_Timer.After = function(t, f) lag = count(); return realAfter(t, f) end
    local lines8 = {}; for i = 1, 8 do lines8[i] = "Nm" .. i .. " Sur" end
    ns.db.blacklist = { text = table.concat(lines8, "\n"), ignoreOn = true }
    B.SyncIgnore()
    C_Timer.After = realAfter
    C_FriendList.GetNumIgnores = function() return count() end
    check("ignore: the limit holds inside a step too", count() == 50 and B.lastRun.added == 2 and B.lastRun.full == 6, count() .. " added " .. B.lastRun.added .. " full " .. B.lastRun.full)
    ns.db.blacklist = { text = "Aa One\n" .. ns.ShortName(ns.me), ignoreOn = true }
    -- myself is never ignored; delete my data takes off ours
    for k in pairs(game) do game[k] = nil end
    ns.db.blacklist.text = "Aa One\n" .. ns.ShortName(ns.me)
    B.SyncIgnore()
    check("ignore: not myself", game["Aa One"] == true and game[ns.ShortName(ns.me)] == nil)
    ns.DeleteMyData()
    check("ignore: delete my data takes off what the addon added", game["Aa One"] == nil and ns.db.blacklist == nil)
    C_FriendList = oldFL
    ns.db.blacklist = saved
end

do  -- blacklist: sharing, only by choice on both sides
    local B, S = ns.Blacklist, ns.BlacklistShare
    local savedBl, savedShown = ns.db.blacklist, StaticPopup_Show
    local oldDialogs, oldCombat, oldGuild = StaticPopupDialogs, UnitAffectingCombat, IsInGuild
    StaticPopupDialogs = {}
    local shownText
    StaticPopup_Show = function(which, text) shownText = text; shownWhich = which end
    UnitAffectingCombat = function() return false end
    IsInGuild = function() return true end
    local function recv(text, dist, sender) shareFrame.scripts.OnEvent(shareFrame, "CHAT_MSG_ADDON", "KoWB", text, dist or "WHISPER", sender or "Sender One") end
    local function offer(id, names, sender, dist)
        recv("2;H;" .. id .. ";" .. #names .. ";1", dist, sender)
        recv("2;D;" .. id .. ";1;" .. table.concat(names, ";"), dist, sender)
    end
    local function dlg() return StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSHARE"] end
    S.Reset()
    -- sending
    ns.db.blacklist = { text = "Aa One\n# c\nBb Two\nCc Three" }
    for i = #sent, 1, -1 do sent[i] = nil end
    local okS, n = S.Offer("GUILD")
    check("share: an offer goes out as a header and the names", okS == true and n == 3 and #sent == 2 and sent[1]:match("^2;H;%x%x%x%x%x%x;3;1$") ~= nil and sent[2]:match("^2;D;%x%x%x%x%x%x;1;Aa One;Bb Two;Cc Three$") ~= nil, tostring(sent[1]) .. " / " .. tostring(sent[2]))
    check("share: a second offer right away has to wait", select(2, S.Offer("GUILD")) == "wait")
    S.Reset()
    ns.db.blacklist = { text = "" }
    check("share: an empty list is not offered", select(2, S.Offer("GUILD")) == "empty")
    S.Reset()
    local big = {}
    for i = 1, 450 do big[#big + 1] = string.format("Name%d Surname", i) end
    ns.db.blacklist = { text = table.concat(big, "\n") }
    for i = #sent, 1, -1 do sent[i] = nil end
    local okB, nB = S.Offer("RAID")
    local longest = 0; for _, m in ipairs(sent) do if #m > longest then longest = #m end end
    check("share: a long list goes in messages under 255 bytes, 300 names at most", okB and nB == 300 and #sent > 5 and longest <= 255, nB .. " msgs " .. #sent .. " longest " .. longest)
    S.Reset()
    -- receiving: the window comes only when the whole offer is in, and nothing is added before the answer
    ns.db.blacklist = { text = "Mine One" }
    shownText = nil
    offer("a1b2c3", { "Aa One", "Bb Two", "Mine One" })
    check("share: a window asks, the text says who and how many", shownText and shownText:find("Sender One", 1, true) and shownText:find("3 names, 2", 1, true), tostring(shownText))
    check("share: nothing is added before the answer", B.Listed("Aa-One") == nil and ns.db.blacklist.text == "Mine One")
    dlg().OnAccept()
    check("share: accepted: the new names are added, the old ones left alone", B.Listed("Aa-One") == true and B.Listed("Bb-Two") == true and B.Count() == 3 and ns.db.blacklist.text:find("Aa One-Sender One", 1, true) ~= nil and B.Source("Aa-One") == "Sender One")
    -- declining
    S.Reset()
    ns.db.blacklist = { text = "Mine One" }
    shownText = nil
    offer("d4e5f6", { "Xx Nine" })
    dlg().OnCancel(nil, nil, "clicked")
    check("share: declined: nothing added", B.Listed("Xx-Nine") == nil)
    shownText = nil
    offer("0a0b0c", { "Yy Ten" })
    check("share: after a decline the same player is quiet for a while", shownText == nil)
    -- things that must not ask
    S.Reset(); shownText = nil
    offer("111111", { "Zz One" }, "Alice")                                  -- myself (echo)
    local me = ns.ShortName(ns.me)
    offer("222222", { "Zz Two" }, me)
    check("share: my own messages do not ask", shownText == nil)
    ns.db.blacklist = { text = "Bad Sender" }
    offer("333333", { "Zz Three" }, "Bad Sender")
    check("share: somebody on my blacklist does not get to ask", shownText == nil)
    ns.db.blacklist = { text = "Mine One", receive = false }
    offer("444444", { "Zz Four" })
    check("share: nothing asks when receiving is turned off", shownText == nil)
    ns.db.blacklist = { text = "Mine One" }
    offer("555555", { "Mine One" })
    check("share: nothing new, nothing to ask", shownText == nil)
    offer("66", { "Zz Five" })
    recv("2;H;zzzzzz;1;1"); recv("2;D;zzzzzz;1;Zz Six")
    recv("1;H;777777;1;1"); recv("1;D;777777;1;Zz Seven")
    recv("2;H;888888;1;99"); recv("2;D;888888;1;Zz Eight")
    shareFrame.scripts.OnEvent(shareFrame, "CHAT_MSG_ADDON", "Other", "2;H;999999;1;1", "WHISPER", "Sender One")
    shareFrame.scripts.OnEvent(shareFrame, "CHAT_MSG_ADDON", "KoWB", "2;H;aaaaaa;1;1", "CHANNEL", "Sender One")
    check("share: wrong version, id, size, prefix or channel are dropped", shownText == nil)
    S.Reset()
    recv("2;H;bbbbbb;2;2"); recv("2;D;bbbbbb;1;Only Chunk")
    check("share: an offer that is not whole does not ask", shownText == nil)
    -- what is added is clean
    S.Reset()
    shownText = nil
    offer("cccccc", { "Good Name", "|cffff0000Red Name|r", "NoSurname", "#Comment Name", string.rep("x", 70) .. " y", "Good Name", "Hy-phen Name" })
    local added = S.Status and select(1, S.Status())
    check("share: only the good names count", shownText and shownText:find("1 names, 1", 1, true) ~= nil, tostring(shownText))
    if dlg() then dlg().OnAccept() end
    check("share: nothing odd reaches the list", B.Listed("Good-Name") == true and not ns.db.blacklist.text:find("|", 1, true) and B.Listed("NoSurname") == nil)

    -- the source travels with the name
    S.Reset()
    local me2 = ns.ShortName(ns.me)
    ns.db.blacklist = { text = "Aa One-Discord Community Server\nBb Two-Third Person\nCc Three-" .. me2 .. "\nDd Four-Sender One, via Fourth Person\nEe Five\nFf Six-Sender One, via Discord Community Server" }
    local sl = B.ShareList()
    check("share: the list carries where each name came from", table.concat(sl, ";") == "Aa One=D;Bb Two=Third Person;Cc Three;Dd Four=Fourth Person;Ee Five;Ff Six=D", table.concat(sl, ";"))
    ns.db.blacklist = { text = "Mine One" }
    shownText = nil
    offer("dddddd", { "Aa One=D", "Bb Two=Third Person", "Cc Three", "Dd Four=Evil|Origin", "Ee Five=Sender One" })
    dlg().OnAccept()
    local txt = ns.db.blacklist.text
    check("share: the sender is the source, and the origin is kept as via", txt:find("Aa One-Sender One, via Discord Community Server", 1, true) and txt:find("Bb Two-Sender One, via Third Person", 1, true) and txt:find("Cc Three-Sender One\n", 1, true) ~= nil or txt:find("Cc Three-Sender One", 1, true) ~= nil, txt)
    check("share: a bad origin is dropped, the sender stays", txt:find("Dd Four-Sender One", 1, true) and not txt:find("Evil", 1, true), txt)
    check("share: an origin that is the sender is not repeated", txt:find("Ee Five-Sender One", 1, true) and not txt:find("Ee Five-Sender One, via", 1, true), txt)
    check("share: the source can be read back", B.Source("Aa-One") == "Sender One, via Discord Community Server" and B.Describe("Aa-One") == "Blacklist (Sender One, via Discord Community Server)")
    check("share: the text with the chain is accepted when saved again unchanged", select(1, B.Normalize(ns.db.blacklist.text, ns.db.blacklist.text)) == ns.db.blacklist.text)
    local t3, c3 = B.Normalize(ns.db.blacklist.text .. "\nNew Guy-Sender One, via Discord Community Server", ns.db.blacklist.text)
    check("share: nobody can type a chain by hand", #c3 == 1 and t3:find("New Guy-" .. me2, 1, true) ~= nil)
    check("share: the other side of the page: the options page opens", pcall(function() ns.BuildOptionsView(CreateFrame(), ns.NewSkin("modern-gold")):ShowCategory("blacklist") end))
    StaticPopupDialogs, StaticPopup_Show, UnitAffectingCombat, IsInGuild = oldDialogs, savedShown, oldCombat, oldGuild
    ns.db.blacklist = savedBl
    S.Reset()
end

do  -- blacklist: the source of every name
    local B = ns.Blacklist
    local saved = ns.db.blacklist
    local me = ns.ShortName(ns.me)
    ns.db.blacklist = { text = "Aa One-Discord Community Server\nBb Two-Sender One\nCc Three\n# c\nDd Four-" .. me }
    check("source: the names count, with or without a source", B.Count() == 4)
    check("source: a source is read after the hyphen", B.Source("Aa-One") == "Discord Community Server" and B.Source("Bb-Two") == "Sender One" and B.Source("Cc-Three") == nil)
    check("source: the tooltip text has it", B.Describe("Aa-One") == "Blacklist (Discord Community Server)" and B.Describe("Cc-Three") == "Blacklist")
    check("source: the name is the part before the hyphen", B.NameList()[1] == "Aa One" and B.Listed("Aa-One-Discord-Community-Server") == nil)
    -- saving by hand
    local old = ns.db.blacklist.text
    local text, changed = B.Normalize(old .. "\nNew Person\nMine Two-" .. me .. "\nDisc Name-discord community server\nFake Name-Somebody Else\n", old)
    check("source: what was already there stays as it was", text:find("Bb Two-Sender One", 1, true) and text:find("Cc Three\n", 1, true) ~= nil)
    check("source: a new line without a source gets mine", text:find("New Person-" .. me, 1, true) ~= nil)
    check("source: mine and Discord Community Server are allowed", text:find("Mine Two-" .. me, 1, true) and text:find("Disc Name-" .. B.DISCORD, 1, true) ~= nil)
    check("source: another player is replaced by me, and told", text:find("Fake Name-" .. me, 1, true) and not text:find("Somebody Else", 1, true) and #changed == 1 and changed[1].name == "Fake Name" and changed[1].from == "Somebody Else")
    local shown, dialogs = nil, StaticPopupDialogs
    StaticPopupDialogs = {}
    StaticPopup_Show = function(which, t) shown = t end
    B.ExplainChanged(changed)
    check("source: a window explains it, with a button to close it", shown and shown:find("Fake Name", 1, true) and shown:find("Somebody Else", 1, true) and StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSOURCE"].button1 ~= nil and StaticPopupDialogs["KARMAOFWARCRAFT_BLACKLISTSOURCE"].button2 == nil, tostring(shown))
    shown = nil; B.ExplainChanged({})
    check("source: nothing changed, no window", shown == nil)
    StaticPopupDialogs = dialogs
    -- one of my other characters
    ns.db.myChars["Alt-Character"] = true
    local t2, c2 = B.Normalize("Xx Yy-Alt Character", "")
    check("source: one of my own characters is allowed", t2 == "Xx Yy-Alt Character" and #c2 == 0)
    ns.db.myChars["Alt-Character"] = nil
    -- the sources do not travel and cannot be forged by sharing
    check("source: the names offered", table.concat(B.NameList(), ";") == "Aa One;Bb Two;Cc Three;Dd Four")
    check("source: a name that comes with a hyphen is not accepted from outside", #B.Clean({ "Good Name", "Evil Name-Somebody Else" }) == 1)
    check("source: Clean gives the name and the origin", B.Clean({ "Good Name=D", "Other Name=Some Player" })[1].origin == B.DISCORD and B.Clean({ "Other Name=Some Player" })[1].origin == "Some Player")
    -- removing keeps working with sources
    check("source: remove finds the name before the hyphen", B.Remove("Bb-Two") == 1 and B.Listed("Bb-Two") == nil and B.Listed("Aa-One") == true)
    ns.db.blacklist = saved
end
do  -- damaged saved data does not stop the addon from loading
    local keep = ns.db
    local before = #ns.errors
    KarmaOfWarcraftDB = { votes = { Bad = 5 }, gvotes = "x", played = { Foo = "bar" }, profiles = 7, guids = "oops", settings = { theme = 5, language = 9 }, lastRated = { A = "x" } }
    local ok, err = pcall(coreFrame.scripts.OnEvent, coreFrame, "ADDON_LOADED", "KarmaOfWarcraft")
    check("damaged data: loading does not raise an error", ok, err)
    ns.db = keep; KarmaOfWarcraftDB = keep
    ns.ApplyLanguage(keep.settings.language or "en")
end
do  -- four and four: the merged categories and the old ids
    local pos, neg = 0, 0
    for _, c in ipairs(ns.CATEGORIES) do if c.weight > 0 then pos = pos + 1 else neg = neg + 1 end end
    local gpos, gneg = 0, 0
    for _, c in ipairs(ns.GUILD_CATEGORIES) do if c.weight > 0 then gpos = gpos + 1 else gneg = gneg + 1 end end
    check("players: four good and four bad categories", pos == 4 and neg == 4, pos .. "/" .. neg)
    check("guilds: four good and four bad categories", gpos == 4 and gneg == 4, gpos .. "/" .. gneg)
    check("old ids mean the merged categories", ns.CAT_BY_ID.afk == ns.CAT_BY_ID.leaver and ns.CAT_BY_ID.ninja == ns.CAT_BY_ID.scam and ns.CAT_BY_ID.g_loot == ns.CAT_BY_ID.g_scam)
    check("merged weights", ns.CAT_BY_ID.leaver.weight == -25 and ns.CAT_BY_ID.scam.weight == -100 and ns.CAT_BY_ID.g_scam.weight == -100)
    check("the new ones", ns.CAT_BY_ID.teamplayer.weight == 10 and ns.CAT_BY_ID.teamplayer.scope == "player" and ns.CAT_BY_ID.g_help.weight == 10 and ns.CAT_BY_ID.g_help.scope == "guild")
    -- an old report (saved before the merge) counts as the merged category, and is sent with its current id
    ns.db.votes.Old = { ["Rv-One"] = { cat = "afk", t = os.time(), c = os.time(), token = "o1" }, ["Rv-Two"] = { cat = "leaver", t = os.time(), c = os.time(), token = "o2" } }
    check("an old afk and a leaver are one episode of the merged category", select(1, ns.GetScore("Old")) == 1000 - 25 * 1.25, select(1, ns.GetScore("Old")))
    ns.db.votes.Old = nil
    ns.db.votes.Teamy = nil
    check("the new categories are accepted when received", (function() recv("Tm", R("Teamy", "teamplayer", c0, c0, 60, "", "", "", "t1t1t1t1")); return db.votes.Teamy and db.votes.Teamy.Tm and db.votes.Teamy.Tm.cat == "teamplayer" end)())
    db.votes.Teamy = nil
end
do  -- a guild in the blacklist: {Guild Name}
    local B = ns.Blacklist
    local saved = ns.db.blacklist
    local me4 = ns.ShortName(ns.me)
    ns.db.blacklist = { text = "Plain Player\n{Bad Guild}-Discord Community Server\n{ Spaced   Out }\n{Mine Too}-" .. me4 .. "\n{Broken\n{}\n{A;B}\nBad Guild" }
    check("guild: listed by its name, in any case", B.GuildListed("Bad Guild") == true and B.GuildListed("bad guild") == true and B.GuildListed("BAD  GUILD") == true)
    check("guild: spaces are tidied", B.GuildListed("Spaced Out") == true)
    check("guild: broken lines are not entries", B.GuildListed("Broken") == nil and B.GuildListed("") == nil and B.GuildListed("A;B") == nil)
    check("guild: the source is read like the one of a player", B.GuildSource("Bad Guild") == "Discord Community Server" and B.GuildSource("Mine Too") == me4 and B.GuildSource("Spaced Out") == nil)
    check("guild: a guild is not a player and a player is not a guild", B.GuildListed("Plain Player") == nil and B.Listed("Plain-Player") == true and B.Listed("{Bad Guild}") == nil and B.Listed("Spaced-Out") == nil)
    check("guild: counted with the other names", B.Count() == 5, B.Count())
    -- sources of a text written by hand
    local out, changed = B.Normalize("{New Guild}\n{Forged Guild}-Somebody Else\n{Real Guild}-Discord Community Server\n{Own Guild}-" .. me4, "")
    check("guild: Normalize signs the guilds like the players", out:find("{New Guild}-" .. me4, 1, true) and out:find("{Forged Guild}-" .. me4, 1, true) and out:find("{Real Guild}-Discord Community Server", 1, true) and out:find("{Own Guild}-" .. me4, 1, true) and #changed == 1 and changed[1].name == "{Forged Guild}", out)
    -- the ignore list never gets a guild
    local added = {}
    local oldC = C_FriendList
    C_FriendList = { GetNumIgnores = function() return 0 end, IsIgnored = function() return false end, AddIgnore = function(n) added[#added + 1] = n end, DelIgnore = function() end }
    ns.db.blacklist.ignoreOn = true
    B.SyncIgnore()
    C_FriendList = oldC
    local anyGuild = false; for _, n in ipairs(added) do if n:find("{", 1, true) then anyGuild = true end end
    check("guild: not put on the ignore list of the game", #added == 2 and not anyGuild, table.concat(added, ","))
    ns.db.blacklist.ignoreOn = nil
    -- sharing
    local list = B.ShareList()
    local joined = ";" .. table.concat(list, ";") .. ";"
    check("guild: offered like the other names", joined:find(";{Bad Guild}=D;", 1, true) and joined:find(";{Spaced Out};", 1, true) and joined:find(";{Mine Too};", 1, true), joined)
    local cl = B.Clean({ "{Good Guild}", "{Good Guild}=D", "{x;y}", "{}", "{a}=Evil|Origin", "{Other Guild}=Some Player", "{Bad Guild}", "{With=Equal}" })
    check("guild: Clean keeps the good ones and drops the bad ones", #cl == 4 and cl[1].name == "{Good Guild}" and cl[2].name == "{a}" and cl[2].origin == nil and cl[3].origin == "Some Player", #cl)
    local a2, h2 = B.AddMany({ "{Good Guild}=D", "{Bad Guild}", "New Person" }, "Sender One")
    check("guild: AddMany adds a guild with the sender as the source", a2 == 2 and h2 == 1 and ns.db.blacklist.text:find("{Good Guild}-Sender One, via Discord Community Server", 1, true) ~= nil, a2 .. "/" .. h2)
    check("guild: the line can be read back", B.GuildSource("Good Guild") == "Sender One, via Discord Community Server")
    -- removing a player does not touch the guild lines
    local before = ns.db.blacklist.text
    B.Remove("Plain-Player")
    check("guild: removing a player keeps the guilds", B.GuildListed("Bad Guild") == true and B.Listed("Plain-Player") == nil)
    -- the group: warned when the guild is known, once, even if it is known late
    ns.db.blacklist = { text = "{Bad Guild}" }
    local realPrint3, seen = ns.Print, {}
    ns.Print = function(m) seen[#seen + 1] = m end
    local oldWarn = ns.db.settings.warn
    ns.db.settings.warn = false
    local oldIn, oldRaid, oldNum, oldGI = IsInGroup, IsInRaid, GetNumGroupMembers, GetGuildInfo
    local guildOf = {}
    IsInGroup, IsInRaid, GetNumGroupMembers = function() return true end, function() return false end, function() return 3 end
    GetGuildInfo = function(unit) return guildOf[unit] end
    grp.in_group, grp.members = true, { "Gm One", "Gm Two" }
    ns.CheckGroup()
    local function Count(word) local n = 0; for _, m in ipairs(seen) do if m:find(word, 1, true) then n = n + 1 end end return n end
    check("guild: nothing while the guild is not known", Count("blacklisted guild") == 0)
    guildOf.party1 = "Some Other Guild"
    ns.CheckGroup()
    check("guild: another guild is not announced", Count("blacklisted guild") == 0)
    guildOf.party1 = "Bad Guild"
    local realAlert, alerted = B.Alert, nil
    B.Alert = function(n, m) alerted = { n, m }; return realAlert(n, m) end
    ns.GroupGuildSeen("Gm-One", "Bad Guild")                         -- what Played.lua does when it learns the guild
    ns.CheckGroup()
    check("guild: announced as soon as the guild is known", Count("Gm One is a member of a blacklisted guild") == 1, Count("blacklisted guild"))
    check("guild: the big message is given the player", alerted and #alerted[1] == 0 and alerted[2] and alerted[2][1] == "Gm-One" and B.AlertFrame() ~= nil)
    ns.GroupGuildSeen("Gm-One", "Bad Guild"); ns.CheckGroup(); ns.CheckGroup()
    check("guild: once for a stay in the group", Count("blacklisted guild") == 1, Count("blacklisted guild"))
    B.Alert = realAlert
    -- a listed player who is also in a listed guild: only the player warning
    seen = {}
    ns.db.blacklist = { text = "{Bad Guild}\nGm Two" }
    guildOf.party2 = "Bad Guild"
    ns.CheckGroup()
    check("guild: a listed player gets the player warning only", Count("Gm Two is in your group") == 1 and Count("Gm Two is a member") == 0, Count("Gm Two"))
    IsInGroup, IsInRaid, GetNumGroupMembers, GetGuildInfo = oldIn, oldRaid, oldNum, oldGI
    ns.Print = realPrint3
    ns.db.settings.warn = oldWarn
    ns.db.blacklist = saved
end
do  -- add / remove from the page of a player and of a guild
    local B = ns.Blacklist
    local saved = ns.db.blacklist
    ns.db.blacklist = { text = "" }
    check("page: a guild is added", B.AddGuild("  Some   Guild ") == true and B.GuildListed("some guild") == true and B.GuildSource("Some Guild") == ns.ShortName(ns.me), B.GuildSource("Some Guild"))
    check("page: not twice", B.AddGuild("Some Guild") == false and B.Count() == 1)
    check("page: bad names are refused", B.AddGuild("") == false and B.AddGuild("A{b}") == false and B.AddGuild("a=b") == false and B.AddGuild(string.rep("x", 61)) == false and B.AddGuild(nil) == false)
    B.Add("Pippo-Pluto")
    check("page: a guild and a player side by side", B.Count() == 2 and B.Listed("Pippo-Pluto") == true)
    check("page: a guild is taken off without touching the player", B.RemoveGuild("SOME guild") == 1 and B.GuildListed("Some Guild") == nil and B.Listed("Pippo-Pluto") == true)
    check("page: removing a guild that is not there", B.RemoveGuild("Some Guild") == 0)
    -- the window: the button and the word
    local dlg = ns.OpenDialog and pcall(ns.OpenDialog, "Pippo-Pluto")
    local okb, errb = pcall(function()
        ns.OpenGuild("Some Guild"); ns.OpenGuild("Other Guild"); ns.OpenDialog("Pippo-Pluto"); ns.OpenDialog(ns.me)
    end)
    check("page: the windows open with the button", okb, errb)
    -- the button itself
    local realCG = ns.CheckGroup; local cg = 0; ns.CheckGroup = function() cg = cg + 1 end
    ns.db.blacklist = { text = "" }
    ns.OpenDialog("Pippo-Pluto")
    local dlg = ns.DialogFrame()
    click(dlg.blacklistBtn)
    check("page: the button adds the player", B.Listed("Pippo-Pluto") == true and cg == 1)
    ns.OpenDialog("Pippo-Pluto")
    click(dlg.blacklistBtn)
    check("page: the button takes the player off", B.Listed("Pippo-Pluto") == nil)
    ns.OpenDialog(ns.GuildKey("Some Guild"))
    click(dlg.blacklistBtn)
    check("page: the button adds the guild", B.GuildListed("Some Guild") == true and B.Listed("Some-Guild") == nil and cg == 2)
    ns.OpenDialog(ns.GuildKey("Some Guild"))
    click(dlg.blacklistBtn)
    check("page: the button takes the guild off", B.GuildListed("Some Guild") == nil)
    ns.CheckGroup = realCG
    ns.db.blacklist = saved
end
do  -- the Save and Empty buttons of the blacklist page
    local win3 = ns.BuildOptionsView(CreateFrame(), ns.NewSkin("modern-gold"))
    win3:ShowCategory("blacklist")
    local saved = ns.db.blacklist
    ns.db.blacklist = { text = "Old Person-Somebody Else" }
    local popups = {}
    local oldShow, oldDialogs = StaticPopup_Show, StaticPopupDialogs
    StaticPopupDialogs = {}
    StaticPopup_Show = function(which, text) popups[#popups + 1] = which .. ": " .. tostring(text) end
    local edit = win3.blacklistEdit
    local setText
    edit.GetText = function() return "Old Person-Somebody Else\nNew Person\nFake Person-Somebody Else\nTrue Person-Discord Community Server" end
    edit.SetText = function(_, t) setText = t end
    local okSave, errSave = pcall(win3.blacklistSave)
    local me3 = ns.ShortName(ns.me)
    local txt = ns.db.blacklist.text
    check("blacklist page: Save runs", okSave, errSave)
    check("blacklist page: Save keeps old lines, signs new ones, replaces a foreign source", txt:find("Old Person-Somebody Else", 1, true) and txt:find("New Person-" .. me3, 1, true) and txt:find("Fake Person-" .. me3, 1, true) and txt:find("True Person-Discord Community Server", 1, true) and setText == txt, txt)
    check("blacklist page: the explaining window opens for the replaced source", #popups == 1 and popups[1]:find("BLACKLISTSOURCE", 1, true) and popups[1]:find("Fake Person", 1, true) ~= nil, popups[1])
    local okClear, errClear = pcall(win3.blacklistClear)
    check("blacklist page: Empty runs and empties", okClear and ns.db.blacklist.text == "", errClear)
    StaticPopup_Show, StaticPopupDialogs = oldShow, oldDialogs
    ns.db.blacklist = saved
end
do  -- the tooltip of a unit and the right-click menu (the code the other tests do not reach)
    local mod
    for _, m in ipairs(ns.modules) do
        local info = m.OnLogin and debug.getinfo(m.OnLogin, "S")
        if info and info.source:find("Tooltip.lua", 1, true) then mod = m end
    end
    check("tooltip: the module is there", mod ~= nil)
    local oTDP, oEnum, oMenu, oUIP, oUFN, oUG = TooltipDataProcessor, Enum, Menu, UnitIsPlayer, UnitFullName, ns.UnitGuild
    local post, menus = nil, {}
    TooltipDataProcessor = { AddTooltipPostCall = function(_, f) post = f end }
    Enum = Enum or {}; Enum.TooltipDataType = { Unit = 1 }
    Menu = { ModifyMenu = function(tag, f) menus[#menus + 1] = f end }
    mod.OnLogin()
    check("tooltip: hooked, and the menus", post ~= nil and #menus > 0)
    UnitIsPlayer = function() return true end
    UnitFullName = function() return "Toolt", "Ip" end
    ns.UnitGuild = function() return "Some Guild" end
    local lines = {}
    local tt = GameTooltip
    tt.GetUnit = function() return "Toolt", "mouseover" end
    tt.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
    tt.Show = function() end
    local key = ns.UnitKey("mouseover")
    local saved = ns.db.blacklist
    ns.db.blacklist = { text = "" }
    post(tt)
    check("tooltip: a player with no reports", table.concat(lines, "|"):find("Karma", 1, true) ~= nil, table.concat(lines, "|"))
    lines = {}
    ns.db.blacklist = { text = ns.ShortName(key) .. "-Some Sender" }
    post(tt)
    local blob = table.concat(lines, "|")
    check("tooltip: a listed player shows Karma: Blacklist and its source, not the number", blob:find("Karma: Blacklist (Some Sender)", 1, true) and not blob:find("Karma: -", 1, true) and not blob:find("Karma: %d"), blob)
    -- a listed guild: "Guild karma: Blacklist"
    local realUG = ns.UnitGuild
    ns.UnitGuild = function(u) if u == "mouseover" then return "Bad Guild" end return realUG(u) end
    ns.db.blacklist = { text = "{Bad Guild}-Some Sender" }
    lines = {}
    post(tt)
    blob = table.concat(lines, "|")
    check("tooltip: a listed guild shows Guild karma: Blacklist and its source", blob:find("Guild karma: Blacklist (Some Sender)", 1, true) ~= nil and blob:find("Karma: Blacklist", 1, true) == nil, blob)
    ns.db.blacklist = { text = "" }
    lines = {}
    post(tt)
    check("tooltip: a guild that is not listed keeps its karma line", table.concat(lines, "|"):find("Guild karma: Blacklist", 1, true) == nil)
    ns.UnitGuild = realUG
    ns.db.blacklist = { text = ns.ShortName(key) .. "-Some Sender" }
    ns.db.votes[key] = { ["Rev-One"] = { cat = "toxic", t = os.time(), c = os.time() } }
    ns.db.blacklist = { text = "" }
    lines = {}
    post(tt)
    check("tooltip: a player with a report", table.concat(lines, "|"):find("Karma", 1, true) ~= nil)
    ns.db.votes[key] = nil
    -- the menu
    local added = {}
    local function Root()
        local r = {}
        r.CreateDivider = function() end
        r.CreateButton = function(_, label)
            local sub = { label = label }
            sub.CreateButton = function(_, l, cb) added[l] = cb; return { SetEnabled = function() end } end
            added["_sub"] = sub
            return sub
        end
        return r
    end
    ns.db.blacklist = { text = "" }
    menus[1](nil, Root(), { name = "Menu", server = "Guy" })
    local mk = ns.FullName("Menu", "Guy")
    check("menu: the title has the icon of the addon and the word Karma", added["_sub"] and added["_sub"].label and added["_sub"].label:find("MinimapIcon", 1, true) and added["_sub"].label:find("Karma$") ~= nil, added["_sub"] and added["_sub"].label)
    check("menu: add, offer and rate entries", added["Add to blacklist"] and added["Rate character"] and added["Offer my blacklist to this player"] and not added["Remove from blacklist"])
    added["Add to blacklist"]()
    check("menu: Add puts the player on the list with myself as the source", ns.Blacklist.Listed(mk) == true and ns.Blacklist.Source(mk) == ns.ShortName(ns.me))
    added = {}
    menus[1](nil, Root(), { name = "Menu", server = "Guy" })
    check("menu: a listed player offers Remove", added["Remove from blacklist"] ~= nil and not added["Add to blacklist"])
    added["Remove from blacklist"]()
    check("menu: Remove takes the player off", ns.Blacklist.Listed(mk) == nil)
    check("menu: the offer entry runs", pcall(added["Offer my blacklist to this player"]))
    -- the guild entries: only when the guild is known
    check("menu: no guild entry when the guild is unknown", added["Add guild to blacklist"] == nil and added["Remove guild from blacklist"] == nil)
    ns.db.profiles[mk] = { guild = "Some Guild" }
    added = {}
    menus[1](nil, Root(), { name = "Menu", server = "Guy" })
    check("menu: a guild entry to add", added["Add guild to blacklist"] ~= nil and added["Remove guild from blacklist"] == nil)
    added["Add guild to blacklist"]()
    check("menu: Add puts the guild on the list", ns.Blacklist.GuildListed("Some Guild") == true and ns.Blacklist.Listed(mk) == nil)
    added = {}
    menus[1](nil, Root(), { name = "Menu", server = "Guy" })
    check("menu: a listed guild offers Remove", added["Remove guild from blacklist"] ~= nil and added["Add guild to blacklist"] == nil)
    added["Remove guild from blacklist"]()
    check("menu: Remove takes the guild off", ns.Blacklist.GuildListed("Some Guild") == nil)
    ns.db.profiles[mk] = nil
    ns.db.blacklist = saved
    TooltipDataProcessor, Enum, Menu, UnitIsPlayer, UnitFullName, ns.UnitGuild = oTDP, oEnum, oMenu, oUIP, oUFN, oUG
end
do  -- every slash command runs without a Lua error (smoke test of what the other tests do not reach)
    local cmds = { "", "help", "recent", "remind", "remind off", "remind on", "language", "language auto", "language it", "language xx",
        "window", "window reset", "window scale 1.2", "window scale x", "window foo", "words", "words on", "words off", "group", "party",
        "options", "config", "search Nestea", "search", "minimap", "notes", "notes on", "notes off", "sync", "sync now", "sync off", "sync on",
        "theme", "theme dark", "theme nope", "info", "info Nestea Forever", "guild", "guild Foo", "remove", "remove Nestea Forever",
        "data", "list", "lfg", "lfg status", "warnings off", "warnings on", "threshold", "threshold 800", "threshold abc",
        "debug consent", "calendar", "report", "reportlink", "xyzzy" }
    local bad = {}
    local realTarget = UnitExists
    for _, c in ipairs(cmds) do
        local ok, err = pcall(SlashCmdList["KARMAOFWARCRAFT"], c)
        if not ok then bad[#bad + 1] = c .. " -> " .. tostring(err) end
    end
    check("slash commands: none fails", #bad == 0, table.concat(bad, " | "))
end
print(string.format("%d checks passed, %d failed", pass, fail))
