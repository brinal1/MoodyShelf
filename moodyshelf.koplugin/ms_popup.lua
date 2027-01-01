--[[ Pop-ups in the theme's own look: menus, choices, questions, messages, numbers.
Text entry still uses KOReader's keyboard, in the theme's font and colors. ]]
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Screen = Device.screen

local Canvas = require("ms_canvas")
local Night = require("ms_night")
local Store = require("ms_store")
local Refresh = require("ms_store").Refresh
local Theme = require("ms_theme")
local S = Canvas.S

-- buttons: rows of { text, callback, enabled, star = true/false }. A text that starts with "✓ " is shown as chosen.
local Popup = InputContainer:extend{ name = "moodyshelf_popup", title = nil, text = nil, facts = nil, synopsis = nil, buttons = nil,
    dismissable = true, covers_footer = true, on_dismiss = nil, narrow = false, modal = nil }

-- Menus wear the menu colors.
function Popup.colors()
    local t = Theme.copy(Store.theme())
    local bg, ink = Theme.resolve(t, "menu"), Theme.resolve(t, "menu_text")
    if ink ~= t.text or bg ~= t.card then t.muted = Theme.mix(ink, bg, 0.3) end
    t.heading = t.heading or math.abs(Theme.lum(t.accent) - Theme.lum(bg)) > 50 and t.accent or ink
    t.card, t.text = bg, ink
    t.card_style = "filled"
    if t.frame == "none" then t.frame = "single" end
    return t
end

function Popup:init()
    self.theme = Popup.colors()
    self.sw, self.sh = Screen:getWidth(), Screen:getHeight()
    self.dithered = true
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    for name, ges in pairs({ Tap = "tap", Hold = "hold", Swipe = "swipe" }) do
        self.ges_events[name] = { GestureRange:new{ ges = ges, range = Geom:new{ x = 0, y = 0, w = self.sw, h = self.sh } } }
    end
    self:layout()
end

local StencilBox = Canvas.stencil(TextBoxWidget)
local function textbox(c, str, size, w, h, align)
    local face = c:face(size)
    return StencilBox:new{ text = str, face = face, width = math.floor(w), height = h, alignment = align or "left" }
end
local function paintBox(c, box, x, y, color)
    local sz = box:getSize()
    local mask = BB.new(sz.w, sz.h)
    mask:fill(BB.COLOR_BLACK)
    box:paintTo(mask, 0, 0)
    c.bb:colorblitFromRGB32(mask, math.floor(x), math.floor(y), 0, 0, sz.w, sz.h, Canvas.rgb(color))
    mask:free()
end

-- Sizes first: everything has to fit on the screen.
function Popup:layout()
    self:freeBoxes()
    local w = math.min(self.sw - 2 * S(18), S(self.narrow and 400 or 560))
    local pad = S(self.picture and 32 or 20) -- some backgrounds have a stripe along the edge
    local c = Canvas.new(BB.new(1, 1), self.theme)
    local inner = w - 2 * pad
    local y = S(self.theme.emblem and 30 or 18)
    if self.emote then self.emote_y = y + S(2); y = y + S(126) end
    -- a cover stands on the left, title, facts and synopsis beside it
    local col_x, col_w = 0, inner
    if self.picture then
        self.cover_w, self.cover_h, self.cover_y = S(158), S(237), y + S(4)
        col_x = self.cover_w + S(18)
        col_w = inner - col_x
    end
    self.col_x, self.col_w = col_x, col_w
    self.title_lines = self.title and c:wrap(self.title, 21, col_w, 3, { title = true, bold = true }) or {}
    local _, title_h = c:measure("Ag", 21, { title = true, bold = true })
    self.title_h, self.title_y = title_h, y
    y = y + #self.title_lines * title_h
    if self.facts then
        self.fact_lines = {}
        for _, f in ipairs(self.facts) do for _, l in ipairs(c:wrap(f, 13, col_w, 2)) do self.fact_lines[#self.fact_lines + 1] = l end end
        self.fact_h = select(2, c:measure("Ag", 13))
        self.fact_y = y + S(2)
        y = self.fact_y + #self.fact_lines * self.fact_h
    end
    if self.text then
        if #self.title_lines > 0 then y = y + S(6) end
        self.text_box = textbox(c, self.text, 16, inner, nil, "center")
        local most = math.floor(self.sh * 0.6)
        if self.text_box:getSize().h > most then self.text_box:free(); self.text_box = textbox(c, self.text, 16, inner - S(14), most, "left"); self.scrolls = self.text_box end
        self.text_y = y
        y = y + self.text_box:getSize().h
    end
    local rows = self.buttons or {}
    local gap = S(7)
    local row_h = S(39)
    if self.synopsis then
        self.syn_y = y + S(10)
        local face_h = select(2, c:measure("Ag", 14))
        local lines = self.short_synopsis and 3 or 7
        if self.picture then lines = math.max(5, math.floor((self.cover_y + self.cover_h - self.syn_y - S(16)) / (face_h * 1.3))) end
        local taken = self.syn_y + S(16) + S(12) + #rows * (row_h + gap) + S(18)
        while lines > 3 and taken + lines * face_h * 1.3 > self.sh * 0.96 do lines = lines - 1 end
        self.syn_box = textbox(c, self.synopsis, 14, col_w - S(16) - S(14), math.floor(lines * face_h * 1.3))
        self.scrolls = self.syn_box:getVisLineCount() < self.syn_box:getAllLineCount() and self.syn_box or nil
        self.syn_h = self.syn_box:getSize().h + S(16)
        if self.picture then self.syn_h = math.max(self.syn_h, self.cover_y + self.cover_h + S(2) - self.syn_y) end
        y = self.syn_y + self.syn_h
    end
    if self.picture then y = math.max(y, self.cover_y + self.cover_h + S(4)) end
    if self.progress then self.bar_y = y + S(12); y = self.bar_y + S(26) end
    -- tags, in at most two rows
    self.chip_list = {}
    if self.chips and #self.chips > 0 then
        local x, row, h = 0, 0, S(25)
        y = y + S(9)
        for _, name in ipairs(self.chips) do
            local tw = math.min(inner, c:measure(name, 12, { bold = true }) + S(20))
            if x > 0 and x + tw > inner then x, row = 0, row + 1 end
            if row > 1 then break end
            self.chip_list[#self.chip_list + 1] = { text = name, x = x, y = y + row * (h + S(5)), w = tw, h = h }
            x = x + tw + S(6)
        end
        y = y + (math.min(row, 1) + 1) * (h + S(5)) - S(5)
    end
    self.value_y = y
    if self.value then y = y + S(64) end
    y = y + S(12)
    -- a long list of choices gets pages
    local room = self.sh * 0.97 - y - S(16)
    row_h = math.max(S(33), math.min(row_h, math.floor(room / math.max(1, #rows)) - gap))
    local fit = math.max(1, math.floor(room / (row_h + gap)))
    self.per_page = #rows > fit and fit - 1 or #rows
    self.pages = self.per_page > 0 and math.ceil(#rows / self.per_page) or 1
    self.page = math.max(1, math.min(self.page or 1, self.pages))
    self.rows_y, self.row_h, self.gap = y, row_h, gap
    y = y + (self.per_page + (self.pages > 1 and 1 or 0)) * (row_h + gap) + (#rows > 0 and S(12) or S(6))
    c.bb:free()
    self.m = S(12) -- lace and corners reach past the frame
    self.pw, self.ph, self.pad = w, math.floor(y), pad
    local x, py = math.floor((self.sw - w) / 2), math.max(S(4), math.floor((self.sh - y) / 2))
    self.dimen = Geom:new{ x = x - self.m, y = math.max(0, py - self.m), w = w + 2 * self.m, h = math.min(self.sh, self.ph + 2 * self.m) }
end
function Popup:getSize() return self.dimen end
function Popup:freeBoxes()
    for _, k in ipairs({ "text_box", "syn_box" }) do if self[k] then self[k]:free(); self[k] = nil end end
    self.scrolls = nil
end
function Popup:drop() if self.cache then self.cache:free(); self.cache = nil end end

local function scrollbar(c, box, x, y, h, t)
    local low, high = box:getVisibleHeightRatios()
    c:rrect(x, y, S(6), h, S(3), Theme.mix(t.card, t.border, 0.3))
    local bh = math.max(S(14), h * (high - low))
    c:rrect(x, math.min(y + h - bh, y + h * low), S(6), bh, S(3), Theme.resolve(t, "btn"))
end

local function heart(c, cx, cy, r, color)
    local pts = {}
    for i = 0, 47 do
        local a = i / 48 * 2 * math.pi
        pts[i + 1] = { cx + r / 17 * 16 * math.sin(a) ^ 3, cy - r / 17 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a) + 1.5) }
    end
    c:poly(pts, color)
end
function Popup:button(c, b, x, y, w, h)
    local t = c.theme
    local btn, on_btn = Theme.resolve(t, "btn"), Theme.resolve(t, "btn_text")
    local live = b.enabled ~= false
    if b.heart ~= nil then
        local r = math.min(h * 0.5, w * 0.42)
        local k = self.ink
        heart(c, x + w / 2, y + h / 2, r, k and (b.heart and k.fill or k.head) or b.heart and Theme.resolve(t, "btn") or t.border)
        if not b.heart then heart(c, x + w / 2, y + h / 2, r - S(2.5), k and k.track or t.card) end
    elseif b.star ~= nil then
        local r = math.min(h * 0.46, w * 0.42)
        local k = self.ink
        local gold = t.gold
        if k and math.abs(Theme.lum(gold) - Theme.lum(k.track)) < 60 then gold = k.fill end
        c:star(x + w / 2, y + h / 2, r, b.star and gold or k and k.head or t.border)
        if not b.star then c:star(x + w / 2, y + h / 2, r - S(2.5), k and k.track or t.card) end
    else
        local label, on = b.text or "", b.on
        if label:sub(1, #"✓ ") == "✓ " then label, on = label:sub(#"✓ " + 1), true end
        local ink = require("ms_art").button(c, x, y, w, h, on, live)
        local size, room = b.size or 15, w - S(w > S(90) and 30 or 14)
        while size > 10 and c:measure(label, size, { bold = on }) > room do size = size - 1 end
        local _, th = c:measure(label, size, { bold = on })
        c:text(label, x + (w - room) / 2, y + (h - th) / 2, { size = size, bold = on, align = "center", w = room, color = ink })
    end
    if live and b.callback then c:zone(x, y - self.gap / 2, w, h + self.gap, b.callback, b.hold_callback) end
end

-- ---- the page about a book: the theme's own background, cover and progress
function Popup:scenery(c, ox, oy, w)
    local t, style = c.theme, Store.theme().style
    local Art = require("ms_art")
    local k = Art.PANEL[style]
    local own = Store.theme()
    if not k or own.menu or own.menu_text or own.btn or own.btn_text then self.ink = nil return t.heading, t.muted end
    local m = S(9)
    local iw, ih = w - 2 * m, self.ph - 2 * m
    local tile = math.floor(iw * 1200 / 1264)
    for top = 0, ih - 1, tile do Art.draw(c, style, "p_panel", ox + m, oy + m + top, iw, tile, ih - top) end
    self.ink = k
    return k.head, k.text
end
function Popup:drawCover(c, x, y, line)
    local w, h = self.cover_w, self.cover_h
    c:rect(x - S(2), y - S(2), w + S(4), h + S(4), line)
    if self.cover_bb == nil then self.cover_bb = self.picture(w, h) or false end
    if self.cover_bb then return c:image(self.cover_bb, x, y) end
    local t = Store.theme()
    local bg = t.spines[#(self.title or "") % #t.spines + 1]
    c:rect(x, y, w, h, bg)
    c:paragraph(self.title or "", x + S(12), y + S(44), w - S(24), 5, { size = 17, title = true, bold = true, align = "center", color = Theme.on(bg) })
end
function Popup:drawProgress(c, x, y, w, head, small)
    local p, k, t = self.progress, self.ink, c.theme
    local fill, track = k and k.fill or Theme.resolve(t, "btn"), k and k.track or Theme.mix(t.card, t.border, 0.35)
    local lw = c:measure(p.text, 13, { bold = true }) + S(12)
    local bw, bh = w - lw, S(10)
    c:rrect(x - S(1), y + S(4), bw + S(2), bh + S(2), S(6), fill)
    c:rrect(x, y + S(5), bw, bh, S(5), track)
    if p.q > 0 then c:rrect(x, y + S(5), math.max(bh, bw * p.q), bh, S(5), fill) end
    local q = S(25)
    require("ms_art").draw(c, Store.theme().style, "gold", math.max(x, math.min(x + bw - q, x + bw * p.q - q / 2)), y + S(10) - q / 2, q, q)
    local _, th = c:measure(p.text, 13, { bold = true })
    c:text(p.text, x + w - lw, y + S(10) - th / 2, { size = 13, bold = true, align = "right", w = lw, color = head })
end

function Popup:render(bb)
    local d = self.dimen
    if not self.behind then
        self.behind = BB.new(d.w, d.h, bb:getType())
        self.behind:blitFrom(bb, 0, 0, d.x, d.y, d.w, d.h)
    end
    self:drop()
    self.cache = BB.new(d.w, d.h, bb:getType())
    self.cache:blitFrom(self.behind, 0, 0, 0, 0, d.w, d.h)
    local t = self.theme
    local c = Canvas.new(self.cache, t)
    self.canvas = c
    local ox, oy, w, pad = self.m, self.m, self.pw, self.pad
    if t.frame ~= "tacks" then c:rrect(ox - S(2), oy - S(2), w + S(4), self.ph + S(4), S(t.radius) + S(2), Theme.mix(t.text, t.card, 0.25)) end -- stands out from the page
    require("ms_widgets").frame(c, ox, oy, w, self.ph)
    if t.emblem then
        local cy = oy + S(18)
        c:emblem(ox + w / 2, cy, S(9), { detail = t.card })
        for _, s in ipairs({ -1, 1 }) do c:rect(ox + w / 2 + (s < 0 and -S(74) or S(16)), cy, S(58), S(1), t.border) end
    end
    local tx, align = ox + pad + self.col_x, self.picture and "left" or "center"
    local head, small = t.heading, t.muted
    if self.emote then self.emote(c, ox + w / 2 - S(60), oy + self.emote_y, S(120)) end
    if self.picture then
        head, small = self:scenery(c, ox, oy, w)
        self:drawCover(c, ox + pad, oy + self.cover_y, head)
    end
    for i, l in ipairs(self.title_lines) do c:text(l, tx, oy + self.title_y + (i - 1) * self.title_h, { size = 21, title = true, bold = true, align = align, w = self.col_w, color = head }) end
    for i, l in ipairs(self.fact_lines or {}) do c:text(l, tx, oy + self.fact_y + (i - 1) * self.fact_h, { size = 13, align = align, w = self.col_w, color = small }) end
    if self.progress then self:drawProgress(c, ox + pad, oy + self.bar_y, w - 2 * pad, head, small) end
    for _, k in ipairs(self.chip_list) do
        local x, cy = ox + pad + k.x, oy + k.y
        c:rrect(x, cy, k.w, k.h, k.h / 2, t.border)
        c:rrect(x + S(1.5), cy + S(1.5), k.w - S(3), k.h - S(3), k.h / 2, Theme.mix(t.card, t.accent, 0.12))
        local _, th = c:measure(k.text, 12, { bold = true })
        c:text(k.text, x + S(8), cy + (k.h - th) / 2, { size = 12, bold = true, align = "center", w = k.w - S(16), color = t.text })
    end
    if self.text_box then
        paintBox(c, self.text_box, ox + pad, oy + self.text_y, t.text)
        if self.scrolls == self.text_box then scrollbar(c, self.text_box, ox + w - pad - S(6), oy + self.text_y, self.text_box:getSize().h, t) end
    end
    if self.syn_box then
        local x, y, sw = tx, oy + self.syn_y, self.col_w
        local r = math.min(S(t.radius), S(12))
        c:rrect(x, y, sw, self.syn_h, r, self.picture and t.card or Theme.mix(t.card, t.border, 0.08))
        c:border(x, y, sw, self.syn_h, S(1), r, t.border)
        paintBox(c, self.syn_box, x + S(8), y + S(8), t.text)
        if self.scrolls == self.syn_box then scrollbar(c, self.syn_box, x + sw - S(13), y + S(8), self.syn_h - S(16), t) end
    end
    if self.value then
        c:text(tostring(self.value) .. (self.unit and " " .. self.unit or ""), ox + pad, oy + self.value_y + S(8), { size = 32, title = true, bold = true, align = "center", w = w - 2 * pad, color = t.text })
    end
    local y = oy + self.rows_y
    for i = (self.page - 1) * self.per_page + 1, math.min(#(self.buttons or {}), self.page * self.per_page) do
        local row = self.buttons[i]
        local total = 0
        for _, b in ipairs(row) do total = total + (b.width or 1) end
        local x, room = ox + pad, w - 2 * pad - (#row - 1) * self.gap
        for _, b in ipairs(row) do
            local bw = room * (b.width or 1) / total
            self:button(c, b, x, y, bw, self.row_h)
            x = x + bw + self.gap
        end
        y = y + self.row_h + self.gap
    end
    if self.pages > 1 then
        y = oy + self.rows_y + self.per_page * (self.row_h + self.gap)
        local bw = S(70)
        self:button(c, { text = "‹", size = 20, enabled = self.page > 1, callback = function() self:turn(-1) end }, ox + pad, y, bw, self.row_h)
        self:button(c, { text = "›", size = 20, enabled = self.page < self.pages, callback = function() self:turn(1) end }, ox + w - pad - bw, y, bw, self.row_h)
        local label = "Page " .. self.page .. " of " .. self.pages
        local _, th = c:measure(label, 13)
        c:text(label, ox + pad, y + (self.row_h - th) / 2, { size = 13, align = "center", w = w - 2 * pad, color = t.muted })
    end
end
function Popup:paintTo(bb)
    if not self.cache then self:render(bb) end
    bb:blitFrom(self.cache, self.dimen.x, self.dimen.y, 0, 0, self.dimen.w, self.dimen.h)
end
Night.wrap(Popup)
function Popup:update()
    self:drop()
    UIManager:setDirty(self, function() return Refresh.touch(), self.dimen, true end)
end
function Popup:turn(n) self.page = self.page + n; self:update() end

function Popup:scroll(n)
    if not self.scrolls then return end
    if n > 0 then self.scrolls:scrollDown() else self.scrolls:scrollUp() end
    self:update()
end
function Popup:inside(ges) -- the frame itself; around it is a way out
    local d, p = self.dimen, ges.pos
    return p.x >= d.x + self.m and p.x < d.x + d.w - self.m and p.y >= d.y + self.m and p.y < d.y + self.m + self.ph
end
function Popup:overText(ges)
    local y = ges.pos.y - self.dimen.y - self.m
    if self.scrolls == nil then return end
    local top = self.scrolls == self.syn_box and self.syn_y or self.text_y
    local h = self.scrolls == self.syn_box and self.syn_h or self.text_box and self.text_box:getSize().h or 0
    if y >= top and y < top + h then return y > top + h / 2 and 1 or -1 end
end
function Popup:onTap(_, ges)
    if not self:inside(ges) then if self.dismissable then self:onClose() end return true end
    local f = self.canvas and self.canvas:hit(ges.pos.x - self.dimen.x, ges.pos.y - self.dimen.y, "tap")
    if f then f() return true end
    local over = self:overText(ges)
    if over then self:scroll(over) elseif self.tap_anywhere then self:onClose() end
    return true
end
function Popup:onHold(_, ges)
    local f = self:inside(ges) and self.canvas and self.canvas:hit(ges.pos.x - self.dimen.x, ges.pos.y - self.dimen.y, "hold")
    if f then f() end
    return true
end
function Popup:onSwipe(_, ges)
    if self:inside(ges) then
        if self.scrolls and (ges.direction == "north" or ges.direction == "south") then self:scroll(ges.direction == "north" and 1 or -1)
        elseif self.pages > 1 and ges.direction == "west" and self.page < self.pages then self:turn(1)
        elseif self.pages > 1 and ges.direction == "east" and self.page > 1 then self:turn(-1) end
    elseif self.dismissable then self:onClose() end
    return true
end
function Popup:onShow() UIManager:setDirty(self, function() return Refresh.change(), self.dimen, true end) return true end
function Popup:onClose()
    if not self.dismissable then return true end
    UIManager:close(self)
    if self.on_dismiss then self.on_dismiss() end
    return true
end
function Popup:onCloseWidget()
    self:drop()
    if self.behind then self.behind:free(); self.behind = nil end
    if self.cover_bb then self.cover_bb:free(); self.cover_bb = nil end
    self:freeBoxes()
    UIManager:setDirty(nil, function() return Refresh.change(), self.dimen, true end)
end
function Popup:onScreenResize() UIManager:close(self) end
Popup.onSetDimensions = Popup.onScreenResize

-- ---------------------------------------------------------------- the usual ones
function Popup.menu(o) local p = Popup:new(o); UIManager:show(p) return p end
-- options: { { value, text }, ... }
function Popup.choose(title, options, current, cb)
    local p
    local rows = {}
    for _, o in ipairs(options) do rows[#rows + 1] = { { text = o[2], on = o[1] == current, callback = function() UIManager:close(p); cb(o[1]) end } } end
    p = Popup.menu{ title = title, buttons = rows }
    return p
end
function Popup.confirm(text, ok_text, ok, cancel_text, cancel)
    local p
    p = Popup.menu{ text = text, on_dismiss = cancel, buttons = { {
        { text = cancel_text or "Cancel", callback = function() UIManager:close(p); if cancel then cancel() end end },
        { text = ok_text or "OK", on = true, callback = function() UIManager:close(p); ok() end } } } }
    return p
end
function Popup.ask(o) return Popup.confirm(o.text, o.ok_text, o.ok_callback, o.cancel_text, o.cancel_callback) end
function Popup.info(text)
    local p
    p = Popup.menu{ text = text, tap_anywhere = true, buttons = { { { text = "OK", on = true, callback = function() UIManager:close(p) end } } } }
    return p
end
-- Shown while something takes a moment. Close it with UIManager:close.
function Popup.wait(text) return Popup.menu{ text = text, dismissable = false, narrow = true } end
function Popup.number(title, value, min, max, step, unit, cb)
    local p
    local function by(n) return function() p.value = math.max(min, math.min(max, p.value + n)); p:update() end end
    local row = { { text = "–", size = 22, callback = by(-step) }, { text = "+", size = 22, callback = by(step) } }
    if (max - min) / step > 20 then table.insert(row, 1, { text = "–" .. 5 * step, callback = by(-5 * step) }); row[4] = { text = "+" .. 5 * step, callback = by(5 * step) } end
    p = Popup.menu{ title = title, value = value, unit = unit, buttons = { row, {
        { text = "Cancel", callback = function() UIManager:close(p) end },
        { text = "Set", on = true, callback = function() UIManager:close(p); cb(p.value) end } } } }
    return p
end

-- KOReader's question when a cable is plugged in. It still asks and does the rest itself: only the
-- window is ours, and is closed by KOReader when the cable is pulled out.
local usb
function Popup.dressUSB()
    if usb then return end
    usb = true
    local Storage = require("ui/elements/mass_storage")
    local start = Storage.start
    local Box = {}
    function Box:new(o)
        local p
        p = Popup:new{ title = o.text, modal = true, narrow = true, on_dismiss = o.cancel_callback, buttons = { {
            { text = o.cancel_text or require("gettext")("Cancel"), callback = function() UIManager:close(p); if o.cancel_callback then o.cancel_callback() end end },
            { text = o.ok_text, on = true, callback = function() UIManager:close(p); o.ok_callback() end } } } }
        return p
    end
    Storage.start = function(self, ...)
        if not Store.get("menu_match", true) then return start(self, ...) end
        local name = "ui/widget/confirmbox"
        local real = require(name)
        package.loaded[name] = setmetatable({ new = function(_, o)
            local ok, p = pcall(Box.new, Box, o)
            if ok then return p end
            logger.warn("MoodyShelf: USB question:", p)
            return real:new(o)
        end }, { __index = real })
        local res = { pcall(start, self, ...) }
        package.loaded[name] = real
        if not res[1] then error(res[2], 0) end
        return res[2]
    end
end

-- A few words at the bottom that leave by themselves.
local Toast = InputContainer:extend{ name = "moodyshelf_toast", toast = true, text = "" }
function Toast:init()
    self.theme = Popup.colors()
    local c = Canvas.new(BB.new(1, 1), self.theme)
    local tw, th = c:measure(self.text, 15)
    c.bb:free()
    local w, h = math.min(Screen:getWidth() - S(30), tw + S(40)), th + S(20)
    self.dimen = Geom:new{ x = math.floor((Screen:getWidth() - w) / 2), y = math.floor(Screen:getHeight() * 0.86 - h), w = w, h = h }
    self.leave = function() UIManager:close(self) end
end
function Toast:getSize() return self.dimen end
function Toast:paintTo(bb)
    local d, t = self.dimen, self.theme
    local c = Canvas.new(bb, t)
    local r = math.min(d.h / 2, S(math.max(4, t.radius)))
    c:rrect(d.x, d.y, d.w, d.h, r, t.border)
    c:rrect(d.x + S(2), d.y + S(2), d.w - S(4), d.h - S(4), math.max(0, r - S(2)), t.card)
    local _, th = c:measure(self.text, 15)
    c:text(self.text, d.x + S(10), d.y + (d.h - th) / 2, { size = 15, align = "center", w = d.w - S(20), color = t.text })
end
Night.wrap(Toast)
function Toast:onShow()
    UIManager:setDirty(self, function() return Refresh.touch(), self.dimen, true end)
    UIManager:scheduleIn(2.5, self.leave)
    return true
end
function Toast:onCloseWidget()
    UIManager:unschedule(self.leave)
    UIManager:setDirty(nil, function() return Refresh.touch(), self.dimen, true end)
end
function Toast:onAnyKeyPressed() UIManager:close(self) end
Toast.onGesture = function(self) UIManager:close(self) return true end
-- Not called "toast": KOReader takes a window with that field for a passing message and hands its taps on to what is behind it.
function Popup.note(text) UIManager:show(Toast:new{ text = text }) end

-- ---------------------------------------------------------------- text entry
local BODY = { "cfont", "ffont", "smallffont", "infofont", "smallinfofont", "x_smallinfofont", "xx_smallinfofont" }
local HEAD = { "tfont", "smalltfont", "x_smalltfont", "smallinfofontbold" }
-- KOReader's own window, built while its fonts are the theme's.
local function dressed(fn, ...)
    local t = Store.theme()
    local map, old = Font.fontmap, {}
    local body, head = Theme.fontFor(t, false), Theme.fontFor(t, true)
    -- never a font that can't be read: KOReader's windows don't check
    if body and not Font:getFace(body, 18) then body = nil end
    if head and not Font:getFace(head, 18) then head = nil end
    for _, k in ipairs(BODY) do old[k] = map[k]; map[k] = body or map[k] end
    for _, k in ipairs(HEAD) do old[k] = map[k]; map[k] = head or map[k] end
    local ok, TitleBar = pcall(require, "ui/widget/titlebar")
    local face = ok and TitleBar.title_face_not_fullscreen
    if ok and head then
        local fine, f = pcall(Font.getFace, Font, "x_smalltfont")
        if fine and f then TitleBar.title_face_not_fullscreen = f end
    end
    local res = { xpcall(fn, debug.traceback, ...) }
    if ok then TitleBar.title_face_not_fullscreen = face end
    for k, v in pairs(old) do map[k] = v end
    if not res[1] then error(res[2], 0) end
    return res[2]
end
function Popup.input(o, class)
    class = class or require("ui/widget/inputdialog")
    -- it builds itself again when the keyboard comes and goes
    o.init = function(self, ...) return dressed(class.init, self, ...) end
    local body = Theme.fontFor(Store.theme(), false)
    if body and not o.input_face then
        local ok, f = pcall(Font.getFace, Font, body, 18)
        if ok then o.input_face = f end
    end
    local plain = {}
    for k, v in pairs(o) do plain[k] = v end
    local ok, res = pcall(function() return require("ms_tint").dress(class:new(o)) end)
    if ok then return res end
    logger.warn("MoodyShelf: typing window:", res) -- then KOReader's own look
    plain.init, plain.input_face = nil, nil
    return class:new(plain)
end

return Popup
