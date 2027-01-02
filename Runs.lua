-- Karma of Warcraft - runs: who you played with, divided by activity
--
-- A "run" is one activity with a place and a time: a dungeon, a raid, a battleground or arena match, or a group
-- that formed and ended in the open world. The members of the run are the other players of your group while it
-- lasted. Trades are kept as events of their own. Nothing here is sent to anybody; it stays in the saved variables
-- for the same number of days as the played-with list, and it is only used to show the recent players divided by
-- activity (see docs/DESIGN-RUNS.md for the rules and for what was tested on this client).
--
--   ns.db.runs   = { seq = n, list = { run, ... } }
--   run          = { id, kind, name, diff, map, t0, t1, inside (seconds), members = { key = seconds }, nmem,
--                    bosses, total, lockout }
--   ns.db.trades = { { t = time, key = player, zone = name }, ... }
--
-- When the same instance is entered again, the new visit is the same run as the last one if:
--   * it is a raid and the game's saved instance (lockout id) is the same (the reset gives a new id), or
--   * you came back within SAME_GAP seconds, no reset message was seen, and no fewer bosses are dead than before.
-- A battleground or arena is always a new run. If the visit before lasted more than ASK_AFTER seconds, a small
-- window asks whether it is the same run (an instance can be reset in a few seconds by leaving it); no answer = same.
-- A group of the open world is a run only if it lasts WORLD_MIN seconds and never went into an instance: the part
-- outside an instance of a group that then goes inside is not kept.
local _, ns = ...
local L = ns.L

local Runs = {}
ns.Runs = Runs

local SAME_GAP = 600          -- seconds: coming back within this time is the same run
local ASK_AFTER = 900         -- seconds inside before a quick return is asked about
local WORLD_MIN = 600         -- seconds a group of the open world must last to count as a run
local MAX_RUNS, MAX_MEMBERS, MAX_TRADES = 60, 45, 100
local KEEP = 14 * 86400       -- like the played-with list (ns.PlayRules)

local cur                     -- run of the instance you are in (a table of ns.db.runs.list), or nil
local world                   -- run of the open world group (stored once it lasts WORLD_MIN seconds)
local inside, settled = false, false
local enteredAt, lastT = 0, 0
local groupHadInstance = false
local resetAt = {}            -- instance name -> time of the last reset message
local quietUntil = 0          -- after a /reload or a login nothing is asked: it is the same visit
local pending                 -- the question about a quick return: { run, snap, since, gap, mins }
local stats = { created = 0, resumed = 0, asked = 0, same = 0, new = 0, worldKept = 0, worldDropped = 0, trades = 0 }

local function Store()
    if type(ns.db.runs) ~= "table" then ns.db.runs = { seq = 0, list = {} } end
    ns.db.runs.list = ns.db.runs.list or {}
    ns.db.runs.seq = ns.db.runs.seq or 0
    return ns.db.runs
end

local function Num(v) return type(v) == "number" and not ns.issecret(v) and v or nil end
local function Str(v) return type(v) == "string" and not ns.issecret(v) and v ~= "" and v or nil end

-- Where we are: inInstance, type ("party", "raid", "pvp", "arena", "scenario"), name, difficultyId, difficultyName, map id
local function Where()
    local okI, inInst, itype = pcall(IsInInstance)
    if not okI or ns.issecret(inInst) then return nil end
    if not inInst then return false end
    local ok, name, t2, diffId, diffName, _, _, _, map = pcall(GetInstanceInfo)
    if not ok then return true, Str(itype) end
    return true, Str(itype) or Str(t2), Str(name), Num(diffId), Str(diffName), Num(map)
end

local function Zone()
    local ok, z = pcall(GetRealZoneText)
    return ok and Str(z) or nil
end

-- Bosses dead in this instance and how many it has (nil when the game does not say)
local function Bosses()
    local ok, _, _, total, done = pcall(function() return GetInstanceLockTimeRemaining() end)
    if not ok then return nil, nil end
    return Num(done), Num(total)
end

---------------------------------------------------------------- storage
local function Prune()
    local st = Store()
    local now = time()
    local keep = {}
    for _, r in ipairs(st.list) do
        if r == cur or r == world or (r.t1 or 0) >= now - KEEP then keep[#keep + 1] = r end
    end
    table.sort(keep, function(a, b) return (a.t1 or 0) > (b.t1 or 0) end)
    while #keep > MAX_RUNS do table.remove(keep) end
    table.sort(keep, function(a, b) return (a.id or 0) < (b.id or 0) end)
    st.list = keep
    local tr, out = ns.db.trades or {}, {}
    for _, t in ipairs(tr) do
        if (t.t or 0) >= now - KEEP then out[#out + 1] = t end
    end
    while #out > MAX_TRADES do table.remove(out, 1) end
    ns.db.trades = out
end
Runs.Prune = Prune

local function Add(r)
    local st = Store()
    st.seq = st.seq + 1
    r.id = st.seq
    st.list[#st.list + 1] = r
    r.stored = nil
    Prune()
end

local function Remove(r)
    local list = Store().list
    for i = #list, 1, -1 do if list[i] == r then table.remove(list, i) end end
end

local function Fresh(kind, name, diff, map)
    local now = time()
    return { kind = kind, name = name, diff = diff, map = map, t0 = now, t1 = now, inside = 0, members = {}, nmem = 0 }
end

---------------------------------------------------------------- members
function Runs.Member(key, dt)
    local r = (inside and cur) or world
    if not r or not key then return end
    if r.members[key] == nil then
        if (r.nmem or 0) >= MAX_MEMBERS then return end
        r.nmem = (r.nmem or 0) + 1
        r.members[key] = 0
    end
    r.members[key] = r.members[key] + (dt or 0)
    r.t1 = time()
end

---------------------------------------------------------------- the question about a quick return
local function Resolve(sameRun)
    local p = pending
    pending = nil
    if not p then return end
    if sameRun then stats.same = stats.same + 1; return end
    stats.new = stats.new + 1
    local r = p.run
    if cur ~= r then return end                                  -- already left: nothing to split
    local now = time()
    local nr = Fresh(r.kind, r.name, r.diff, r.map)
    nr.t0 = p.since
    nr.inside = math.max(0, now - p.since)
    nr.bosses, nr.total = r.bosses, r.total
    for k, v in pairs(r.members) do
        local d = v - (p.snap[k] or 0)
        if p.snap[k] == nil or d > 0 then nr.members[k] = math.max(d, 0); nr.nmem = nr.nmem + 1 end
    end
    r.members, r.nmem = p.snap, 0
    for _ in pairs(r.members) do r.nmem = r.nmem + 1 end
    r.t1 = p.since
    r.inside = math.max(0, (r.inside or 0) - nr.inside)
    Add(nr)
    cur = nr
    nr.lockout = nil
end

local function Ask(tries)
    local p = pending
    if not p or p.shown then return end
    if InCombatLockdown and InCombatLockdown() and (tries or 0) < 24 then
        C_Timer.After(5, function() Ask((tries or 0) + 1) end)
        return
    end
    if not (StaticPopupDialogs and StaticPopup_Show) then Resolve(true); return end
    local text = string.format(L["%s: you were inside for %d minutes and came back after %d minutes. Is it the same run, or did you reset the instance?"],
        p.run.name or "?", p.mins, p.gap):gsub("%%", "%%%%")
    StaticPopupDialogs["KARMAOFWARCRAFT_SAMERUN"] = {
        text = text, button1 = L["Same run"], button2 = L["New run"],
        OnAccept = function() Resolve(true) end,
        OnCancel = function(_, _, reason) if reason == "clicked" or reason == nil then Resolve(false) else Resolve(true) end end,
        timeout = 120, whileDead = false, hideOnEscape = false, preferredIndex = 3,
    }
    p.shown = true
    stats.asked = stats.asked + 1
    local ok = pcall(StaticPopup_Show, "KARMAOFWARCRAFT_SAMERUN")
    if not ok then Resolve(true) end
end
Runs.Ask = Ask
Runs.Resolve = Resolve

---------------------------------------------------------------- instances
-- The last run of this instance (the highest id of the same map and name)
local function FindLast(map, name)
    local best
    for _, r in ipairs(Store().list) do
        if r.kind ~= "world" and r.name == name and (map == nil or r.map == nil or r.map == map) then
            if not best or (r.t1 or 0) >= (best.t1 or 0) then best = r end
        end
    end
    return best
end

-- Is this visit the same run as the last one? Returns same, ask
local function SameAsLast(prev, kind, name, diffId, now)
    if kind == "pvp" or kind == "arena" or not prev then return false end
    if (resetAt[name] or 0) > (prev.t1 or 0) then return false end              -- the instance was reset
    local done = Bosses()
    if done and prev.bosses and done < prev.bosses then return false end       -- fewer bosses dead: it was reset
    local gap = now - (prev.t1 or 0)
    local lock = (kind == "raid") and ns.Place and ns.Place.FindLockout and ns.Place.FindLockout(name, diffId) or nil
    if lock and prev.lockout then return lock == prev.lockout, false end        -- the lockout decides, whatever the time
    if gap > SAME_GAP then return false end
    return true, (prev.inside or 0) > ASK_AFTER and not lock
end

function Runs.Begin(kind, name, diffId, diffName, map)
    if cur then return end
    local now = time()
    if world then
        if world.stored then Remove(world); stats.worldDropped = stats.worldDropped + 1 end
        world = nil
    end
    groupHadInstance = true
    local prev = FindLast(map, name)
    local same, ask = SameAsLast(prev, kind, name, diffId, now)
    if same then
        stats.resumed = stats.resumed + 1
        local gap = now - (prev.t1 or now)
        cur = prev
        if ask and time() >= quietUntil then
            local snap = {}
            for k, v in pairs(prev.members) do snap[k] = v end
            pending = { run = prev, snap = snap, since = now, gap = math.floor(gap / 60 + 0.5), mins = math.floor((prev.inside or 0) / 60 + 0.5) }
            C_Timer.After(5, function() Ask(0) end)
        end
    else
        stats.created = stats.created + 1
        cur = Fresh(kind, name, diffName, map)
        Add(cur)
    end
    cur.kind, cur.diff, cur.map = kind, diffName or cur.diff, map or cur.map
    local lock = (kind == "raid") and ns.Place and ns.Place.FindLockout and ns.Place.FindLockout(name, diffId) or nil
    if lock then cur.lockout = lock end
    cur.bosses, cur.total = select(1, Bosses()), select(2, Bosses())
end

function Runs.Settle()
    if not inside or settled then return end
    local inInst, kind, name, diffId, diffName, map = Where()
    if not inInst or not name then return end                                  -- not readable yet: try again later
    settled = true
    if IsInGroup and IsInGroup() then Runs.Begin(kind or "party", name, diffId, diffName, map) end
end

local function Enter()
    inside, settled, enteredAt, lastT = true, false, time(), time()
    C_Timer.After(3, function() pcall(Runs.Settle) end)
end

local function Leave()
    local now = time()
    if cur then cur.inside = (cur.inside or 0) + math.max(0, now - lastT); cur.t1 = now end
    inside, settled, cur = false, false, nil
    if pending then pending = nil end
end

---------------------------------------------------------------- the heartbeat (every few seconds, from Played.Tick, and on zone events)
function Runs.Tick()
    local now = time()
    local inInst = Where()
    if inInst == nil then return end
    if inInst and not inside then Enter() elseif not inInst and inside then Leave() end
    if inside then
        if not settled and now - enteredAt >= 3 then Runs.Settle() end
        if settled and not cur and IsInGroup and IsInGroup() then
            local _, kind, name, diffId, diffName, map = Where()
            if name then Runs.Begin(kind or "party", name, diffId, diffName, map) end
        end
        if cur then
            cur.inside = (cur.inside or 0) + math.max(0, now - lastT)
            cur.t1 = now
            local done, total = Bosses()
            if done and (cur.bosses == nil or done > cur.bosses) then cur.bosses = done end
            if total then cur.total = total end
            if cur.kind == "raid" and not cur.lockout and ns.Place and ns.Place.FindLockout then
                local _, _, name, diffId = Where()
                cur.lockout = name and ns.Place.FindLockout(name, diffId) or nil
            end
        end
        lastT = now
    else
        if IsInGroup and IsInGroup() then
            if not groupHadInstance then
                if not world then
                    world = Fresh("world", Zone() or "?", nil, nil)
                end
                world.t1 = now
                if not world.stored and now - world.t0 >= WORLD_MIN then
                    Add(world)
                    world.stored = true
                    stats.worldKept = stats.worldKept + 1
                end
            end
        else
            groupHadInstance = false
            world = nil
        end
        lastT = now
    end
end

---------------------------------------------------------------- the recent players divided by activity (used by RecentView)
local MEMBER_CAP = 8          -- players shown in a section before "N more players"

function Runs.HideRun(run) if run then run.hid = time() end end
function Runs.HideMember(run, key) if run and key then run.hidden = run.hidden or {}; run.hidden[key] = true end end
-- hides the trades with that player (there is one row per player)
function Runs.HideTrade(t)
    if not t then return end
    t.hid = true
    for _, o in ipairs(ns.db.trades or {}) do if o.key == t.key then o.hid = true end end
end

-- "Clear the list" in the view by activity: hide every activity and trade that is listed now
function Runs.ClearShown()
    for _, r in ipairs(Store().list) do
        if r ~= cur and r ~= world and not r.hid then r.hid = time() end
    end
    for _, t in ipairs(ns.db.trades or {}) do t.hid = true end
end

-- The "x" of a section heading: hides the activity, the trades or the other players that it lists
function Runs.HideSection(sec)
    if not sec then return end
    if sec.kind == "run" then Runs.HideRun(sec.run)
    elseif sec.kind == "trades" then
        for _, p in ipairs(sec.players) do if p.trade then Runs.HideTrade(p.trade) end end
    else
        for _, p in ipairs(sec.players) do if ns.Played and ns.Played.Hide then ns.Played.Hide(p.key) end end
    end
end

-- The sections of the list: byKey is { player key = entry of Played.List }. Players appear in every activity they
-- were in (at least MinSharedSecs there); the rating is one per player, so an entry says whether it is rated.
-- Returns { { id, kind = "run" | "trades" | "other", run, players = { { key, e, secs, trade } } } }
function Runs.Sections(byKey)
    local out, seen = {}, {}
    local minSecs = ns.MinSharedSecs and ns.MinSharedSecs() or 30
    local runs = {}
    for _, r in ipairs(Store().list) do if not r.hid then runs[#runs + 1] = r end end
    table.sort(runs, function(a, b) return (a.t1 or 0) > (b.t1 or 0) end)
    for _, r in ipairs(runs) do
        local players = {}
        for key, secs in pairs(r.members or {}) do
            local e = byKey[key]
            if e and secs >= minSecs and not (r.hidden and r.hidden[key]) then
                players[#players + 1] = { key = key, e = e, secs = secs }
            end
        end
        if #players > 0 then
            table.sort(players, function(a, b) if a.secs ~= b.secs then return a.secs > b.secs end return a.key < b.key end)
            for _, pl in ipairs(players) do seen[pl.key] = true end
            out[#out + 1] = { id = "r" .. tostring(r.id), kind = "run", run = r, players = players }
        end
    end
    local trades = {}
    -- one row per player, whatever the number of trade windows: the newest trade decides
    local newest = {}
    for _, t in ipairs(ns.db.trades or {}) do
        if not newest[t.key] or (t.t or 0) > (newest[t.key].t or 0) then newest[t.key] = t end
    end
    for key, t in pairs(newest) do
        local e = byKey[key]
        if e and not t.hid then trades[#trades + 1] = { key = key, e = e, secs = 0, trade = t } end
    end
    if #trades > 0 then
        table.sort(trades, function(a, b) return (a.trade.t or 0) > (b.trade.t or 0) end)
        for _, pl in ipairs(trades) do seen[pl.key] = true end
        out[#out + 1] = { id = "trades", kind = "trades", players = trades }
    end
    local other = {}
    for key, e in pairs(byKey) do
        if not seen[key] then other[#other + 1] = { key = key, e = e, secs = e.secs or 0 } end
    end
    if #other > 0 then
        table.sort(other, function(a, b) local ta, tb = a.e.t or 0, b.e.t or 0 if ta ~= tb then return ta > tb end return a.key < b.key end)
        out[#out + 1] = { id = "other", kind = "other", players = other }
    end
    -- Dungeons and raids stay in the list while somebody of them is still to be rated: the rated ones show what the group was
    -- like. When all of them are rated (and the rating is not old enough to be asked again) the whole section goes.
    -- Everything else (trades, battlegrounds, arenas, the open world, the other players) is about single people: a player
    -- leaves it as soon as he is rated.
    local function Done(pl) return pl.e and pl.e.rated and not pl.e.ratedAgo end
    local kept = {}
    for _, sec in ipairs(out) do
        local remembers = sec.kind == "run" and sec.run and (sec.run.kind == "party" or sec.run.kind == "raid")
        if not remembers then
            local todo = {}
            for _, pl in ipairs(sec.players) do if not Done(pl) then todo[#todo + 1] = pl end end
            sec.players = todo
        end
        local open = false
        for _, pl in ipairs(sec.players) do if not Done(pl) then open = true; break end end
        if open then kept[#kept + 1] = sec end
    end
    return kept
end

-- The rows of the list: { kind = "head", sec } | { kind = "player", sec, p } | { kind = "more", sec, n }.
-- state.collapsed[id] hides the players of a section, state.expanded[id] shows all of them.
function Runs.Items(sections, state)
    local items = {}
    for _, sec in ipairs(sections) do
        items[#items + 1] = { kind = "head", sec = sec }
        if not (state.collapsed and state.collapsed[sec.id]) then
            local shown = #sec.players
            if sec.kind ~= "other" and not (state.expanded and state.expanded[sec.id]) and shown > MEMBER_CAP then shown = MEMBER_CAP end
            for i = 1, shown do items[#items + 1] = { kind = "player", sec = sec, p = sec.players[i] } end
            if shown < #sec.players then items[#items + 1] = { kind = "more", sec = sec, n = #sec.players - shown } end
        end
    end
    return items
end

-- "Today 21:10-22:05", "Yesterday 20:00-23:10", "28/12 19:30-20:10"
function Runs.When(t0, t1)
    local day = function(t) return date("%Y%m%d", t) end
    local now = time()
    local label
    if day(t0) == day(now) then label = L["Today"]
    elseif day(t0) == day(now - 86400) then label = L["Yesterday"]
    else label = date("%d/%m", t0) end
    local out = label .. " " .. date("%H:%M", t0)
    if t1 and t1 - t0 >= 60 then out = out .. "-" .. date("%H:%M", t1) end
    return out
end

---------------------------------------------------------------- events from other modules
function Runs.OnReset(name)
    if name then resetAt[name] = time() end
end

function Runs.OnTrade(key)
    if not key then return end
    ns.db.trades = ns.db.trades or {}
    local now = time()
    -- one row per player: more trades with the same player only refresh it, until enough time has passed (the same
    -- time as for offering a rated player again)
    local last
    for _, t in ipairs(ns.db.trades) do
        if t.key == key and (not last or (t.t or 0) > (last.t or 0)) then last = t end
    end
    local gap = (ns.Played and ns.Played.ReaskGap and ns.Played.ReaskGap(key)) or 86400
    if last and now - (last.t or 0) < gap then
        last.t, last.zone, last.n, last.hid = now, Zone(), (last.n or 1) + 1, nil
    else
        table.insert(ns.db.trades, { t = now, key = key, zone = Zone(), n = 1 })
    end
    stats.trades = stats.trades + 1
    Prune()
end

---------------------------------------------------------------- for /karma report: only counts and places, no names
function Runs.Status()
    local out = {}
    local st = Store()
    out[1] = string.format("Runs: %d stored, %d trades | now: %s | created %d, resumed %d, asked %d (same %d, new %d), open world kept %d, dropped %d",
        #st.list, #(ns.db.trades or {}), inside and (cur and ("in '" .. tostring(cur.name) .. "'") or "in an instance, no run") or (world and "open world group" or "nothing"),
        stats.created, stats.resumed, stats.asked, stats.same, stats.new, stats.worldKept, stats.worldDropped)
    local list = {}
    for _, r in ipairs(st.list) do list[#list + 1] = r end
    table.sort(list, function(a, b) return (a.t1 or 0) > (b.t1 or 0) end)
    for i = 1, math.min(#list, 12) do
        local r = list[i]
        out[#out + 1] = string.format("#%d %s '%s' %s | %s to %s | inside %d min | members %d | bosses %s/%s | lockout %s",
            r.id or 0, tostring(r.kind), tostring(r.name), tostring(r.diff or "-"), date("%d/%m %H:%M", r.t0 or 0), date("%H:%M", r.t1 or 0),
            math.floor((r.inside or 0) / 60), r.nmem or 0, tostring(r.bosses or "?"), tostring(r.total or "?"), tostring(r.lockout or "-"))
    end
    return out
end

ns.RegisterModule({
    OnLogin = function()
        pcall(Prune)
    end,
})

local frame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event, isLogin, isReload)
    if event == "PLAYER_ENTERING_WORLD" and (isLogin or isReload) then quietUntil = time() + 20 end
    pcall(Runs.Tick)
end)
