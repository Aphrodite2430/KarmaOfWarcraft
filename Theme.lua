-- Karma of Warcraft - window themes
--   modern-gold : flat dark panels with gold accents (the original look)
--   modern-dark : the same layout in neutral dark greys ("dark mode")
--   forever     : native Warcraft frames, buttons and text colours
--   christmas   : the modern layout in pine green, cranberry red and gold
--   darkmoon    : the modern layout in night-sky violet and fairground orange (Darkmoon Faire)
--   lunar, love, noblegarden, midsummer, harvest, hallow : more festival themes (see Holiday.lua)
-- A "skin" is a set of widget factories bound to one theme. The window is built
-- once per theme (see Dialog.lua); switching themes swaps windows.
local _, ns = ...

local FLAT = "Interface\\Buttons\\WHITE8X8"
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil

ns.THEMES = {
    {
        id = "modern-gold", style = "modern",
        c = {
            window = { 0.09, 0.075, 0.05, 0.98 }, windowBorder = { 0.54, 0.43, 0.18, 1 },
            titlebar = { 0.165, 0.125, 0.08, 1 }, heading = { 0.95, 0.82, 0.48 },
            panel = { 0.13, 0.10, 0.07, 0.92 }, panelBorder = { 0.29, 0.23, 0.12, 1 },
            line = { 0.29, 0.23, 0.12, 1 },
            text = { 0.92, 0.87, 0.77 }, muted = { 0.70, 0.65, 0.52 },
            green = { 0.48, 0.85, 0.56 }, red = { 1.00, 0.48, 0.42 }, accent = { 0.88, 0.72, 0.29 },
            btnBg = { 0.12, 0.09, 0.06, 1 }, btnBorder = { 0.54, 0.43, 0.18, 1 }, btnHover = { 0.22, 0.17, 0.09, 1 },
            btnText = { 0.92, 0.87, 0.77 },
            primaryBg = { 0.88, 0.72, 0.29, 1 }, primaryHover = { 0.95, 0.80, 0.38, 1 }, primaryText = { 0.10, 0.07, 0.03 },
            inputBg = { 0.06, 0.045, 0.03, 1 }, inputBorder = { 0.54, 0.43, 0.18, 1 },
        },
    },
    {
        id = "modern-dark", style = "modern",
        c = {
            window = { 0.05, 0.05, 0.06, 0.98 }, windowBorder = { 0.24, 0.24, 0.28, 1 },
            titlebar = { 0.085, 0.085, 0.10, 1 }, heading = { 0.88, 0.80, 0.55 },
            panel = { 0.09, 0.09, 0.105, 0.96 }, panelBorder = { 0.19, 0.19, 0.22, 1 },
            line = { 0.19, 0.19, 0.22, 1 },
            text = { 0.88, 0.88, 0.91 }, muted = { 0.60, 0.60, 0.67 },
            green = { 0.42, 0.80, 0.52 }, red = { 0.95, 0.45, 0.42 }, accent = { 0.85, 0.70, 0.35 },
            btnBg = { 0.11, 0.11, 0.13, 1 }, btnBorder = { 0.30, 0.30, 0.35, 1 }, btnHover = { 0.17, 0.17, 0.20, 1 },
            btnText = { 0.88, 0.88, 0.91 },
            primaryBg = { 0.85, 0.70, 0.35, 1 }, primaryHover = { 0.93, 0.78, 0.42, 1 }, primaryText = { 0.08, 0.07, 0.04 },
            inputBg = { 0.04, 0.04, 0.05, 1 }, inputBorder = { 0.30, 0.30, 0.35, 1 },
        },
    },
    {
        id = "forever", style = "forever",
        c = {
            -- window / titlebar are only used by the preview: the real window uses native frames
            window = { 0.14, 0.12, 0.10, 1 }, windowBorder = { 0.62, 0.52, 0.28, 1 }, titlebar = { 0.24, 0.19, 0.10, 1 },
            panel = { 0.10, 0.10, 0.10, 0.92 }, panelBorder = { 0.80, 0.80, 0.80, 1 },
            line = { 0.50, 0.50, 0.50, 0.6 },
            heading = { 1, 0.82, 0 },
            text = { 1, 1, 1 }, muted = { 0.68, 0.68, 0.68 },
            green = { 0.10, 1, 0.10 }, red = { 1, 0.25, 0.25 }, accent = { 1, 0.82, 0 },
        },
    },
}

-- Seasonal and festive themes (group = "season"): shown after the three base themes in the options.
-- Compact palettes: window, border, bar (titlebar), heading, panel, panelBorder, text, muted, accent, primary
-- (primary button), primaryText; the rest is derived.
local function Mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 1 } end
local function Alpha(c, a) return { c[1], c[2], c[3], a } end
local function Seasonal(id, p)
    return {
        id = id, style = "modern", group = "season",
        c = {
            window = Alpha(p.window, 0.98), windowBorder = p.border, titlebar = p.bar, heading = p.heading,
            panel = Alpha(p.panel, 0.94), panelBorder = p.panelBorder, line = p.panelBorder,
            text = p.text, muted = p.muted, green = p.green or { 0.48, 0.86, 0.56 }, red = p.red or { 1.00, 0.50, 0.45 },
            accent = p.accent,
            btnBg = Mix(p.window, p.panel, 0.6), btnBorder = p.btnBorder or p.border, btnHover = Mix(p.panel, p.panelBorder, 0.55),
            btnText = p.text,
            primaryBg = p.primary, primaryHover = Mix(p.primary, { 1, 1, 1 }, 0.15), primaryText = p.primaryText,
            inputBg = Mix(p.window, { 0, 0, 0 }, 0.45), inputBorder = Mix(p.panelBorder, p.text, 0.25),
        },
    }
end

-- Lunar Festival: deep red and gold
table.insert(ns.THEMES, Seasonal("lunar", {
    window = { 0.10, 0.04, 0.05 }, border = { 0.85, 0.62, 0.20 }, bar = { 0.32, 0.06, 0.08 }, heading = { 1.00, 0.85, 0.45 },
    panel = { 0.14, 0.06, 0.07 }, panelBorder = { 0.42, 0.16, 0.16 }, text = { 0.96, 0.91, 0.86 }, muted = { 0.78, 0.66, 0.62 },
    accent = { 0.95, 0.75, 0.28 }, primary = { 0.82, 0.14, 0.14 }, primaryText = { 1.00, 0.96, 0.88 },
}))
-- Love is in the Air: pink
table.insert(ns.THEMES, Seasonal("love", {
    window = { 0.12, 0.05, 0.09 }, border = { 0.90, 0.38, 0.60 }, bar = { 0.34, 0.09, 0.22 }, heading = { 1.00, 0.80, 0.88 },
    panel = { 0.16, 0.07, 0.12 }, panelBorder = { 0.45, 0.17, 0.31 }, text = { 0.97, 0.91, 0.94 }, muted = { 0.80, 0.66, 0.74 },
    accent = { 1.00, 0.55, 0.75 }, primary = { 0.92, 0.32, 0.55 }, primaryText = { 1.00, 0.97, 0.98 },
}))
-- Noblegarden: spring pastels (soft green, pink, lavender)
table.insert(ns.THEMES, Seasonal("noblegarden", {
    window = { 0.08, 0.12, 0.11 }, border = { 0.72, 0.85, 0.62 }, bar = { 0.17, 0.27, 0.22 }, heading = { 0.98, 0.93, 0.70 },
    panel = { 0.11, 0.17, 0.15 }, panelBorder = { 0.30, 0.45, 0.37 }, text = { 0.95, 0.97, 0.93 }, muted = { 0.72, 0.80, 0.74 },
    accent = { 0.98, 0.78, 0.85 }, btnBorder = { 0.80, 0.72, 0.92 }, primary = { 0.78, 0.90, 0.62 }, primaryText = { 0.08, 0.12, 0.06 },
}))
-- Midsummer Fire Festival: fire orange
table.insert(ns.THEMES, Seasonal("midsummer", {
    window = { 0.10, 0.06, 0.04 }, border = { 0.95, 0.50, 0.12 }, bar = { 0.35, 0.14, 0.04 }, heading = { 1.00, 0.80, 0.40 },
    panel = { 0.15, 0.09, 0.06 }, panelBorder = { 0.48, 0.25, 0.10 }, text = { 0.97, 0.92, 0.84 }, muted = { 0.80, 0.68, 0.55 },
    accent = { 1.00, 0.62, 0.18 }, primary = { 0.95, 0.45, 0.10 }, primaryText = { 0.12, 0.05, 0.02 },
}))
-- Harvest Festival: autumn gold and brown
table.insert(ns.THEMES, Seasonal("harvest", {
    window = { 0.11, 0.07, 0.035 }, border = { 0.80, 0.55, 0.15 }, bar = { 0.30, 0.15, 0.05 }, heading = { 0.98, 0.85, 0.45 },
    panel = { 0.16, 0.10, 0.05 }, panelBorder = { 0.42, 0.26, 0.10 }, text = { 0.95, 0.90, 0.78 }, muted = { 0.76, 0.66, 0.48 },
    accent = { 0.90, 0.68, 0.20 }, primary = { 0.78, 0.46, 0.12 }, primaryText = { 0.12, 0.06, 0.02 },
}))
-- Hallow's End: near-black with pumpkin orange, purple and slime green
table.insert(ns.THEMES, Seasonal("hallow", {
    window = { 0.04, 0.04, 0.05 }, border = { 0.95, 0.47, 0.08 }, bar = { 0.20, 0.08, 0.24 }, heading = { 1.00, 0.72, 0.28 },
    panel = { 0.09, 0.06, 0.11 }, panelBorder = { 0.38, 0.18, 0.45 }, text = { 0.95, 0.90, 0.88 }, muted = { 0.74, 0.64, 0.78 },
    accent = { 0.60, 0.90, 0.25 }, primary = { 0.95, 0.45, 0.08 }, primaryText = { 0.10, 0.04, 0.02 },
}))
table.insert(ns.THEMES, {
    id = "christmas", style = "modern", group = "season",                    -- pine green, cranberry red and gold
    c = {
        window = { 0.045, 0.10, 0.075, 0.98 }, windowBorder = { 0.72, 0.16, 0.18, 1 },
        titlebar = { 0.30, 0.07, 0.09, 1 }, heading = { 0.98, 0.90, 0.62 },
        panel = { 0.065, 0.13, 0.10, 0.94 }, panelBorder = { 0.17, 0.32, 0.23, 1 },
        line = { 0.17, 0.32, 0.23, 1 },
        text = { 0.94, 0.96, 0.93 }, muted = { 0.68, 0.77, 0.70 },
        green = { 0.45, 0.88, 0.55 }, red = { 1.00, 0.50, 0.45 }, accent = { 0.95, 0.78, 0.30 },
        btnBg = { 0.085, 0.16, 0.12, 1 }, btnBorder = { 0.80, 0.62, 0.26, 1 }, btnHover = { 0.15, 0.27, 0.19, 1 },
        btnText = { 0.94, 0.96, 0.93 },
        primaryBg = { 0.78, 0.16, 0.18, 1 }, primaryHover = { 0.88, 0.24, 0.26, 1 }, primaryText = { 1.00, 0.97, 0.92 },
        inputBg = { 0.03, 0.07, 0.05, 1 }, inputBorder = { 0.40, 0.60, 0.45, 1 },
    },
})
table.insert(ns.THEMES, {
    id = "darkmoon", style = "modern", group = "season",                     -- night-sky violet with fairground orange
    c = {
        window = { 0.07, 0.05, 0.11, 0.98 }, windowBorder = { 0.82, 0.46, 0.15, 1 },
        titlebar = { 0.18, 0.09, 0.21, 1 }, heading = { 1.00, 0.74, 0.38 },
        panel = { 0.11, 0.08, 0.16, 0.94 }, panelBorder = { 0.37, 0.21, 0.41, 1 },
        line = { 0.37, 0.21, 0.41, 1 },
        text = { 0.95, 0.90, 0.89 }, muted = { 0.73, 0.65, 0.75 },
        green = { 0.50, 0.90, 0.62 }, red = { 1.00, 0.50, 0.46 }, accent = { 0.98, 0.64, 0.22 },
        btnBg = { 0.13, 0.08, 0.17, 1 }, btnBorder = { 0.82, 0.46, 0.15, 1 }, btnHover = { 0.25, 0.14, 0.28, 1 },
        btnText = { 0.95, 0.90, 0.89 },
        primaryBg = { 0.95, 0.55, 0.15, 1 }, primaryHover = { 1.00, 0.66, 0.26, 1 }, primaryText = { 0.12, 0.05, 0.02 },
        inputBg = { 0.05, 0.03, 0.08, 1 }, inputBorder = { 0.47, 0.29, 0.52, 1 },
    },
})

ns.THEME_BY_ID = {}
for _, t in ipairs(ns.THEMES) do ns.THEME_BY_ID[t.id] = t end

-- The theme the windows use: the one the player picked, or, with "change theme with the festivals" on, the theme of
-- the festival that is on today (found by Holiday.lua). The player's own choice is never overwritten.
function ns.ActiveTheme()
    local st = ns.db and ns.db.settings
    if st and st.autoTheme and ns.holidayTheme and ns.THEME_BY_ID[ns.holidayTheme] then return ns.holidayTheme end
    return (st and st.theme) or "modern-gold"
end

local function Hex(col)
    return string.format("|cff%02x%02x%02x",
        math.floor(col[1] * 255 + 0.5), math.floor(col[2] * 255 + 0.5), math.floor(col[3] * 255 + 0.5))
end

local function Flat(frame, bg, border)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

function ns.NewSkin(id)
    local th = ns.THEME_BY_ID[id] or ns.THEME_BY_ID["modern-gold"]
    local c = th.c
    local forever = (th.style == "forever")
    local sk = { id = th.id, c = c, forever = forever, inputInset = forever and 4 or 8 }

    function sk.hex(key) return Hex(c[key]) end

    function sk:Paint(fs, key)
        local col = c[key]
        fs:SetTextColor(col[1], col[2], col[3])
    end

    function sk:Text(parent, size, key, flags)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFont(ns.TextFont(), size, flags or "")
        self:Paint(fs, key or "text")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end

    function sk:Line(parent)
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(c.line[1], c.line[2], c.line[3], c.line[4] or 1)
        t:SetHeight(1)
        return t
    end

    function sk:Panel(parent)
        local p = CreateFrame("Frame", nil, parent, BACKDROP)
        if p.SetBackdrop then
            if forever then
                p:SetBackdrop({
                    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                    tile = true, tileSize = 16, edgeSize = 16,
                    insets = { left = 4, right = 4, top = 4, bottom = 4 },
                })
                p:SetBackdropColor(c.panel[1], c.panel[2], c.panel[3], c.panel[4])
                p:SetBackdropBorderColor(c.panelBorder[1], c.panelBorder[2], c.panelBorder[3], 1)
            else
                Flat(p, c.panel, c.panelBorder)
            end
        else
            local bg = p:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(c.panel[1], c.panel[2], c.panel[3], c.panel[4])
        end
        return p
    end

    -- opts: primary = filled accent button, align = "LEFT" for left-aligned text
    function sk:Button(parent, w, h, text, opts)
        opts = opts or {}
        if forever then
            local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
            b:SetSize(w, h)
            b:SetText(text or "")
            return b
        end
        local primary = opts.primary
        local bg = primary and c.primaryBg or c.btnBg
        local hover = primary and c.primaryHover or c.btnHover
        local border = primary and c.primaryBg or c.btnBorder
        local txt = primary and c.primaryText or c.btnText

        local b = CreateFrame("Button", nil, parent, BACKDROP)
        b:SetSize(w, h)
        Flat(b, bg, border)
        b.label = b:CreateFontString(nil, "OVERLAY")
        b.label:SetFont(ns.TextFont(), 13, "")
        b.label:SetTextColor(txt[1], txt[2], txt[3])
        b.label:SetWordWrap(false)
        if opts.align == "LEFT" then
            b.label:SetPoint("LEFT", 10, 0)
            b.label:SetPoint("RIGHT", -8, 0)
            b.label:SetJustifyH("LEFT")
        else
            b.label:SetPoint("CENTER")
        end
        b.SetText = function(self, t) self.label:SetText(t) end
        b.GetText = function(self) return self.label:GetText() end
        b:SetText(text or "")
        b:SetScript("OnEnter", function(self)
            if self:IsEnabled() and self.SetBackdropColor then
                self:SetBackdropColor(hover[1], hover[2], hover[3], hover[4] or 1)
            end
        end)
        b:SetScript("OnLeave", function(self)
            if self.SetBackdropColor then self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1) end
        end)
        b:SetScript("OnDisable", function(self)
            self.label:SetTextColor(c.muted[1], c.muted[2], c.muted[3])
            self:SetAlpha(0.6)
        end)
        b:SetScript("OnEnable", function(self)
            self.label:SetTextColor(txt[1], txt[2], txt[3])
            self:SetAlpha(1)
        end)
        return b
    end

    function sk:EditBox(parent, w, h)
        if forever then
            local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
            e:SetSize(w, h)
            e:SetAutoFocus(false)
            return e
        end
        local e = CreateFrame("EditBox", nil, parent, BACKDROP)
        e:SetSize(w, h)
        Flat(e, c.inputBg, c.inputBorder)
        e:SetFont(ns.TextFont(), 13, "")
        e:SetTextColor(c.text[1], c.text[2], c.text[3])
        e:SetTextInsets(8, 8, 0, 0)
        e:SetAutoFocus(false)
        e:HookScript("OnEditFocusGained", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1) end
        end)
        e:HookScript("OnEditFocusLost", function(self)
            if self.SetBackdropBorderColor then
                self:SetBackdropBorderColor(c.inputBorder[1], c.inputBorder[2], c.inputBorder[3], 1)
            end
        end)
        return e
    end

    -- Check box (the label is the caller's business)
    function sk:CheckBox(parent)
        if forever then
            local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
            cb:SetSize(26, 26)
            return cb
        end
        local cb = CreateFrame("CheckButton", nil, parent, BACKDROP)
        cb:SetSize(20, 20)
        Flat(cb, c.inputBg, c.inputBorder)
        cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
        local t = cb:GetCheckedTexture()
        if t then
            t:SetVertexColor(c.accent[1], c.accent[2], c.accent[3])
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", -4, 4)
            t:SetPoint("BOTTOMRIGHT", 4, -4)
        end
        cb:SetScript("OnEnter", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1) end
        end)
        cb:SetScript("OnLeave", function(self)
            if self.SetBackdropBorderColor then
                self:SetBackdropBorderColor(c.inputBorder[1], c.inputBorder[2], c.inputBorder[3], 1)
            end
        end)
        return cb
    end

    -- Top-level window. Provides f:SetKarmaTitle(text).
    function sk:Window(name)
        local f
        if forever then
            f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
            f.titleFS = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
            if not f.titleFS then
                f.titleFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                f.titleFS:SetPoint("TOP", 0, -6)
            end
        else
            f = CreateFrame("Frame", name, UIParent, BACKDROP)
            Flat(f, c.window, c.windowBorder)
            local tb = f:CreateTexture(nil, "ARTWORK")
            tb:SetColorTexture(c.titlebar[1], c.titlebar[2], c.titlebar[3], c.titlebar[4])
            tb:SetPoint("TOPLEFT", 1, -1)
            tb:SetPoint("TOPRIGHT", -1, -1)
            tb:SetHeight(26)
            local tl = self:Line(f)
            tl:SetPoint("TOPLEFT", 1, -27)
            tl:SetPoint("TOPRIGHT", -1, -27)
            f.titleFS = self:Text(f, 14, "heading")
            f.titleFS:SetPoint("LEFT", f, "TOPLEFT", 12, -14)
            local close = self:Button(f, 26, 26, "X")
            close:SetPoint("TOPRIGHT", -1, -1)
            close:SetScript("OnClick", function() f:Hide() end)
        end
        function f:SetKarmaTitle(t) self.titleFS:SetText(t) end
        f:SetClampedToScreen(true)
        return f
    end

    return sk
end

-- Miniature of the karma window in a theme's colours (for the theme picker).
-- Returns a Button of size w x h; the caller anchors it and sets OnClick.
function ns.BuildThemePreview(parent, id, w, h)
    local th = ns.THEME_BY_ID[id] or ns.THEME_BY_ID["modern-gold"]
    local c = th.c
    local card = CreateFrame("Button", nil, parent, BACKDROP)
    card:SetSize(w, h)
    Flat(card, c.window, c.windowBorder)

    local function Rect(x, y, rw, rh, col, layer)
        local t = card:CreateTexture(nil, layer or "ARTWORK")
        t:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
        t:SetPoint("TOPLEFT", x, -y)
        t:SetSize(rw, rh)
        return t
    end
    local function Panel(x, y, pw, ph)
        Rect(x - 1, y - 1, pw + 2, ph + 2, c.panelBorder, "BORDER")
        Rect(x, y, pw, ph, c.panel, "ARTWORK")
    end
    local function Tiny(x, y, text, col, size)
        local fs = card:CreateFontString(nil, "OVERLAY")
        fs:SetFont(ns.TextFont(), size or 8, "")
        fs:SetTextColor(col[1], col[2], col[3])
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetText(text)
        return fs
    end

    local input = c.inputBg or { 0, 0, 0, 0.6 }
    local btn = c.btnBg or { 0.42, 0.08, 0.08, 1 }
    local primary = c.primaryBg or c.accent

    Rect(1, 1, w - 2, 12, c.titlebar)                          -- title bar
    Tiny(6, 3, "Karma of Warcraft", c.heading, 7)
    Rect(6, 17, math.floor(w * 0.46), 9, input)                -- search bar
    Rect(math.floor(w * 0.46) + 10, 17, math.floor(w * 0.12), 9, primary)
    Rect(w - math.floor(w * 0.2) - 6, 17, math.floor(w * 0.2), 9, btn)

    local lw = math.floor(w * 0.27)
    local top, ph = 31, h - 31 - 6
    Panel(6, top, lw, ph)                                      -- left summary
    Tiny(11, top + 4, "Name", c.text, 8)
    Tiny(11, top + 16, "KARMA", c.muted, 6)
    Tiny(11, top + 24, "1000", c.text, 14)

    local rx = 6 + lw + 5
    local rw = w - rx - 6
    local hh = math.floor(ph * 0.58)
    Panel(rx, top, rw, hh)                                     -- history
    for i = 1, 3 do
        local y = top + 5 + (i - 1) * math.floor((hh - 8) / 3)
        Rect(rx + 5, y, 10, 4, i == 2 and c.red or c.green)
        Rect(rx + 19, y, math.floor(rw * (0.65 - i * 0.1)), 4, c.muted)
    end
    local fy = top + hh + 5
    local fh = ph - hh - 5
    Panel(rx, fy, rw, fh)                                      -- new report
    Rect(rx + 5, fy + 5, math.floor(rw * 0.5), 8, btn)
    Rect(rx + rw - math.floor(rw * 0.28) - 5, fy + fh - 13, math.floor(rw * 0.28), 8, primary)
    return card
end
