-- Karma of Warcraft - one scrolling area for the lists and the options: mouse wheel, a thin bar on the right that can
-- be dragged, and the clamping of the position.
--   local s = ns.NewScroll(parent, sk, { left, top, right, bottom, width, step, fallbackH, onScroll })
--   s.frame (the ScrollFrame), s.child (put the content in it), s.bar
--   s:SetContentH(h)  the height of the content: sets the size of the child, keeps the position inside, draws the bar
--   s:Set(v)          scrolls to v (clamped), calls onScroll;  s:Offset(), s:Max(), s:ViewH(), s:Update()
-- left/top/right/bottom: distance in pixels from the borders of the parent. The bar is 10 pixels from the right border.
local _, ns = ...

local function Num(v, fallback) v = tonumber(v); return (v and v > 0) and v or fallback end

function ns.NewScroll(parent, sk, o)
    local s = {}
    local fallbackH = o.fallbackH or 400
    local sf = CreateFrame("ScrollFrame", nil, parent)
    sf:SetPoint("TOPLEFT", o.left, -o.top)
    sf:SetPoint("BOTTOMRIGHT", -o.right, o.bottom)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(o.width, 1)
    sf:SetScrollChild(child)
    sf:EnableMouseWheel(true)
    child.contentH = 0
    s.frame, s.child = sf, child

    local bar = CreateFrame("Frame", nil, parent)
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT", -10, -o.top)
    bar:SetPoint("BOTTOMRIGHT", -10, o.bottom)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(sk.c.line[1], sk.c.line[2], sk.c.line[3], 0.5)
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(6)
    local thumbTex = thumb:CreateTexture(nil, "OVERLAY")
    thumbTex:SetAllPoints()
    thumbTex:SetColorTexture(sk.c.accent[1], sk.c.accent[2], sk.c.accent[3], 0.9)
    s.bar = bar

    function s:ViewH() return Num(sf:GetHeight(), fallbackH) end
    function s:Max() return math.max(0, (child.contentH or 0) - self:ViewH()) end
    function s:Offset() return math.max(0, math.min(self:Max(), tonumber(sf:GetVerticalScroll()) or 0)) end
    function s:Update()
        local max = self:Max()
        if max <= 0 then bar:Hide(); return end
        bar:Show()
        local trackH = Num(bar:GetHeight(), self:ViewH())
        local thumbH = math.max(24, trackH * self:ViewH() / (child.contentH or 1))
        thumb:SetHeight(thumbH)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -(self:Offset() / max) * (trackH - thumbH))
    end
    function s:SetContentH(h)
        child.contentH = h or 0
        child:SetHeight(math.max(child.contentH, self:ViewH()))
        local off = self:Offset()
        local cur = tonumber(sf:GetVerticalScroll())
        if cur and cur ~= off then sf:SetVerticalScroll(off) end     -- the content got shorter
        self:Update()
    end
    function s:Set(v)
        sf:SetVerticalScroll(math.max(0, math.min(self:Max(), v)))
        self:Update()
        if o.onScroll then o.onScroll() end
    end

    sf:SetScript("OnMouseWheel", function(_, delta) s:Set(s:Offset() - delta * (o.step or 40)) end)
    thumb:SetScript("OnMouseDown", function(self)
        self.dragging = true
        self.startY = select(2, GetCursorPosition())
        self.startScroll = s:Offset()
    end)
    thumb:SetScript("OnMouseUp", function(self) self.dragging = false end)
    thumb:SetScript("OnUpdate", function(self)
        if not self.dragging then return end
        local cy = select(2, GetCursorPosition())
        if type(cy) ~= "number" or type(self.startY) ~= "number" then return end
        local trackH = Num(bar:GetHeight(), s:ViewH())
        local range = trackH - (tonumber(self:GetHeight()) or 24)
        if range <= 0 then return end
        local dy = (self.startY - cy) / Num(sf:GetEffectiveScale(), 1)
        s:Set(self.startScroll + dy * s:Max() / range)
    end)
    return s
end
