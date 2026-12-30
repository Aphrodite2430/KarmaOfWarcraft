-- Karma of Warcraft - trades: a completed trade counts as having met the other player (see ns.HasRecentTrade).
-- It also keeps a small log of the trade events for /karma report.
-- Everything is protected with pcall (an unknown event or field must never raise an error).
local _, ns = ...

local Trade = {}
ns.Trade = Trade

local MAX = 14
local log = {}
local EVENTS = { "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "TRADE_REQUEST_CANCEL", "UI_INFO_MESSAGE" }
local registered, failed = {}, {}

local function S(v)
    if v == nil then return "nil" end
    return tostring(v)
end

local function Safe(fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    return "error: " .. S(a)
end

-- What can be known about the other player right now
local function Partner()
    local parts = {}
    if UnitExists then parts[#parts + 1] = "exists=" .. S(Safe(UnitExists, "NPC")) end
    if UnitName then
        local n, r = Safe(UnitName, "NPC")
        parts[#parts + 1] = "name=" .. S(n) .. (r and r ~= "" and ("/" .. S(r)) or "")
    end
    if UnitFullName then
        local n, r = Safe(UnitFullName, "NPC")
        parts[#parts + 1] = "full=" .. S(n) .. (r and r ~= "" and ("/" .. S(r)) or "")
    end
    if UnitIsPlayer then parts[#parts + 1] = "player=" .. S(Safe(UnitIsPlayer, "NPC")) end
    if ns.UnitKey then parts[#parts + 1] = "key=" .. S(Safe(ns.UnitKey, "NPC")) end
    local fs = _G.TradeFrameRecipientNameText
    if type(fs) == "table" and fs.GetText then parts[#parts + 1] = "frameText=" .. S(Safe(fs.GetText, fs)) end
    return table.concat(parts, " ")
end

---------------------------------------------------------------- a completed trade counts as having met
-- Confirmed on Forever (0.24.2 debug): while the window is open the other player is the unit "NPC", the sequence of a
-- good trade ends with both accepts, TRADE_CLOSED and then the message ERR_TRADE_COMPLETE; the unit is already gone
-- at that moment, so the partner is remembered when the window opens.
local partner, partnerGuild, partnerLevel
Trade.count = 0

local function Remember()
    if not (UnitExists and UnitExists("NPC") and UnitIsPlayer and UnitIsPlayer("NPC")) then return end
    local ok, key = pcall(ns.UnitKey, "NPC")
    if ok and key then
        partner = key
        local okG, g = pcall(ns.UnitGuild, "NPC")
        partnerGuild = okG and type(g) == "string" and g or nil
        local okL, lvl = pcall(UnitLevel, "NPC")
        partnerLevel = (okL and type(lvl) == "number" and lvl > 0 and not ns.issecret(lvl)) and lvl or nil
        pcall(ns.CacheProfile, key, "NPC")
    end
end

function Trade.Complete()
    local key, guild, level = partner, partnerGuild, partnerLevel
    partner, partnerGuild, partnerLevel = nil, nil, nil
    if not key or key == ns.me or (ns.db.myChars and ns.db.myChars[key]) then return end
    local now = time()
    local e = ns.db.played[key] or { secs = 0 }
    ns.db.played[key] = e
    e.t, e.trade = now, now
    if guild then e.guild = guild end
    if level then e.lvl = level end
    if ns.Runs then pcall(ns.Runs.OnTrade, key) end
    Trade.count = Trade.count + 1
    Trade.lastKey = key
    if ns.UpdateMinimapBadge then ns.UpdateMinimapBadge() end
end

function Trade.Record(event, a1, a2)
    if event == "TRADE_SHOW" then partner, partnerGuild, partnerLevel = nil, nil, nil; Remember()
    elseif event == "TRADE_ACCEPT_UPDATE" and not partner then Remember() end
    if event == "UI_INFO_MESSAGE" then
        local msg = type(a2) == "string" and a2 or (type(a1) == "string" and a1 or nil)
        if msg and _G.ERR_TRADE_COMPLETE and msg == _G.ERR_TRADE_COMPLETE then
            pcall(Trade.Complete)
        elseif msg and _G.ERR_TRADE_CANCELLED and msg == _G.ERR_TRADE_CANCELLED then
            partner, partnerGuild, partnerLevel = nil, nil, nil
        end
    end
    Trade.Log(event, a1, a2)
end

function Trade.Log(event, a1, a2)
    local line
    if event == "UI_INFO_MESSAGE" then
        local msg = type(a2) == "string" and a2 or (type(a1) == "string" and a1 or nil)
        local isTrade = msg and ((_G.ERR_TRADE_COMPLETE and msg == _G.ERR_TRADE_COMPLETE)
            or (_G.ERR_TRADE_CANCELLED and msg == _G.ERR_TRADE_CANCELLED))
        if not isTrade then return end                         -- only the two trade messages are interesting
        line = "info: " .. S(msg) .. (msg == _G.ERR_TRADE_COMPLETE and " [COMPLETE]" or " [CANCELLED]")
    elseif event == "TRADE_ACCEPT_UPDATE" then
        line = "accept player=" .. S(a1) .. " other=" .. S(a2)
    else
        line = event:lower() .. (a1 ~= nil and (" " .. S(a1)) or "")
    end
    log[#log + 1] = string.format("%s  %s | %s", date and date("%H:%M:%S") or "?", line, Partner())
    while #log > MAX do table.remove(log, 1) end
end

function Trade.Status()
    local ok, bad = {}, {}
    for _, e in ipairs(EVENTS) do
        if registered[e] then ok[#ok + 1] = e else bad[#bad + 1] = e end
    end
    return ok, bad, log, S(_G.ERR_TRADE_COMPLETE), S(_G.ERR_TRADE_CANCELLED), Trade.count, Trade.lastKey
end

local frame = CreateFrame("Frame")
for _, e in ipairs(EVENTS) do
    local ok = pcall(frame.RegisterEvent, frame, e)
    registered[e] = ok
end
frame:SetScript("OnEvent", function(_, event, a1, a2)
    pcall(Trade.Record, event, a1, a2)
end)
