-- Karma of Warcraft - localization
-- English is the default language: the English text IS the key.
-- Any string without a translation automatically falls back to English.
--
-- Translation files (itIT.lua, ...) only register their table in ns.Locales. The active language is
-- chosen in the options ("Automatic" = the game client's language) and applied by ns.ApplyLanguage.
--
-- To add a language: copy itIT.lua to <locale>.lua (e.g. deDE.lua), change the locale code at the top and
-- translate the values on the right, add the file to the .toc after Locales.lua, and add an entry
-- to ns.LANGUAGES below. Keep the format specifiers (%s, %d) in place.

local _, ns = ...

ns.Locales = ns.Locales or {}
-- Names are written in their own language, so they are readable whatever language is active
ns.LANGUAGES = {
    { code = "enUS", name = "English" },
    { code = "itIT", name = "Italiano" },
    { code = "frFR", name = "Français" },
    { code = "deDE", name = "Deutsch" },
    { code = "ruRU", name = "Русский" },
}

local L = setmetatable({}, {
    __index = function(_, key) return key end,
})
ns.L = L

-- choice: "auto" (or nil) = client language, or a code from ns.LANGUAGES. Unknown codes fall back to English.
function ns.ApplyLanguage(choice)
    local code = choice
    if not code or code == "auto" then code = GetLocale and GetLocale() or "enUS" end
    local t = ns.Locales[code]
    for k in pairs(L) do L[k] = nil end
    if t then
        for k, v in pairs(t) do L[k] = v end
        ns.activeLanguage = code
    else
        ns.activeLanguage = "enUS"
    end
end

-- Font for the addon's own texts. The Russian texts need Cyrillic letters: Russian clients have a font with them,
-- others do not in their standard font, so the one that ships with every client is used then.
function ns.TextFont()
    if ns.activeLanguage == "ruRU" and GetLocale and GetLocale() ~= "ruRU" then return "Fonts\\ARIALN.TTF" end
    return STANDARD_TEXT_FONT
end

function ns.LanguageName(code)
    for _, l in ipairs(ns.LANGUAGES) do if l.code == code then return l.name end end
    return code
end

-- until the saved settings are read, the client language is used
ns.ApplyLanguage("auto")
