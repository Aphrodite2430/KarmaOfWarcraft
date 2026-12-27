-- Karma of Warcraft - note filter: replaces offensive words with asterisks.
--
-- Entries are matched against WHOLE words only (so "class" or "Scunthorpe" are
-- never touched):  "word"  = exact word,  "stem*" = a word that starts with the
-- stem and has at most MAX_SUFFIX more letters ("fuck*" -> fucking, fucker...).
-- Common tricks are handled: upper case, leetspeak (sh1t, f@ck) and stretched
-- letters (fuuuck). Spaced-out letters (f u c k) are NOT caught.
--
-- Russian is not covered: the matching works on ASCII letters only.
-- To extend: add words to a list below, or add a new list and Add() it.

local _, ns = ...

local MAX_SUFFIX = 4
local MIN_COLLAPSED = 3

local EN = {
    "fuck*", "motherfuck*", "fck*", "fack*", "fuk", "fuks", "fukin", "fuking", "fuker", "fuq*", "phuck*", "shit*", "bullshit*", "bitch*", "cunt*",
    "asshole*", "arsehole*", "dumbass*", "jackass*", "bastard*", "dickhead*",
    "cocksuck*", "pussy", "whore*", "slut*", "twat*", "wank*", "douche*",
    "nigg*", "fagg*", "kike", "tranny", "retard*", "kys",
}

local FR = {
    "merd*", "putain*", "pute", "putes", "connard*", "connasse*", "salop*", "encul*", "nique*", "batard*",
    "fdp", "ntm", "bordel", "couillon*", "petasse*", "trouduc",
}

local DE = {
    "scheiss*", "arschloch*", "arsch", "fotze*", "hurensohn*", "hure", "huren", "wichser*", "schlampe*", "fick*",
    "spast*", "missgeburt*", "drecksau*", "scheisse",
}

local IT = {
    "cazz*", "merd*", "stronz*", "vaffancul*", "affancul*", "fancul*", "puttan*",
    "troia", "troie", "coglion*", "minchi*", "culo", "culi", "zoccol*", "mignott*",
    "porcodio", "porcamadonna", "madonnaputtana", "frocio", "froci", "frocia",
    "ricchion*", "terron*", "mongoloid*", "sborr*", "pompino", "pompini",
    "rompicoglion*", "rompicazz*", "bastard*",
}

-- Legitimate words that start like a stem above.
local EXCEPTIONS = {
    niggle = true, niggled = true, niggles = true, shiitake = true, shitake = true,
    fickle = true, fickler = true, ficklest = true, fickleness = true, wankel = true, retardant = true, retardants = true, cazzuola = true, cazzuole = true,
}

local LEET = { ["0"] = "o", ["1"] = "i", ["3"] = "e", ["4"] = "a", ["5"] = "s", ["7"] = "t", ["@"] = "a", ["$"] = "s" }

local function Collapse(s) return (s:gsub("(.)%1+", "%1")) end
local function Normalize(tok) return (tok:lower():gsub("[013457@$]", LEET)) end

local exact, collapsed, stems, cstems = {}, {}, {}, {}
local function Add(list)
    for _, w in ipairs(list) do
        if w:sub(-1) == "*" then
            local st = w:sub(1, -2)
            stems[#stems + 1] = st
            cstems[#cstems + 1] = Collapse(st)
        else
            exact[w] = true
            local cw = Collapse(w)
            if #cw >= MIN_COLLAPSED then collapsed[cw] = true end
        end
    end
end
Add(EN)
Add(IT)
Add(FR)
Add(DE)

local function IsOffensive(tok)
    local n = Normalize(tok)
    if EXCEPTIONS[n] or EXCEPTIONS[Collapse(n)] then return false end
    if exact[n] then return true end
    local c = Collapse(n)
    if collapsed[c] then return true end
    for i = 1, #stems do
        local st = stems[i]
        if n:sub(1, #st) == st and #n - #st <= MAX_SUFFIX then return true end
        local cs = cstems[i]
        if c:sub(1, #cs) == cs and #c - #cs <= MAX_SUFFIX then return true end
    end
    return false
end

-- Returns the text with offensive words replaced by the same number of "*".
function ns.FilterNote(text)
    if type(text) ~= "string" or text == "" then return "" end
    return (text:gsub("[%w@$\128-\255]+", function(tok)
        if IsOffensive(tok) then
            local _, chars = tok:gsub("[^\128-\191]", "")
            return string.rep("*", chars)
        end
    end))
end
