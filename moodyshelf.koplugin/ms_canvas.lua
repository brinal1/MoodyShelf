--[[ Small drawing layer over a blitbuffer: colors, text, shapes, tap areas. ]]
local BB = require("ffi/blitbuffer")
local Font = require("ui/font")
local Screen = require("device").screen
local TextWidget = require("ui/widget/textwidget")
local Theme = require("ms_theme")
local Emblem = require("ms_emblem")
--[[ KOReader 2026.07 and earlier look for every interface font in KOReader's own fonts folder, so a
font with a full path, like the ones in this plugin, is not found. Newer versions take the path as it is.
Here a full path works in all of them; other fonts are looked up as always. ]]
local FontList = require("fontlist")
if not Font.moodyshelf_paths then
    Font.moodyshelf_paths = true
    local getFace = Font.getFace
    Font.getFace = function(self, font, size, faceindex)
        local name = font and (self.fontmap[font] or font)
        if type(name) ~= "string" or name:sub(1, 1) ~= "/" then return getFace(self, font, size, faceindex) end
        local dir = FontList.fontdir
        FontList.fontdir = "" -- "" .. "/" .. "/full/path"
        local ok, face = pcall(getFace, self, font, size, faceindex)
        FontList.fontdir = dir
        return ok and face or nil
    end
end


local Canvas = {}
Canvas.__index = Canvas

function Canvas.new(bb, theme)
    return setmetatable({ bb = bb, theme = theme, zones = {}, color = Screen:isColorEnabled() }, Canvas)
end

-- Canvas.k shrinks sizes and text together, so that a tab's cards fit on one screen.
Canvas.k = 1
local function S(n) return math.floor(Screen:scaleBySize(n) * Canvas.k + 0.5) end
Canvas.S = S

local rgb_cache = {}
local function rgb(hex)
    local c = rgb_cache[hex]
    if not c then
        local r, g, b = Theme.rgb(hex)
        c = BB.ColorRGB32(r, g, b, 0xFF)
        rgb_cache[hex] = c
    end
    return c
end
Canvas.rgb = rgb

function Canvas:rect(x, y, w, h, hex)
    if self.clip then -- { left, right }
        local l, r = math.max(x, self.clip[1]), math.min(x + w, self.clip[2])
        if r <= l then return end
        x, w = l, r - l
    end
    self.bb:paintRectRGB32(math.floor(x), math.floor(y), math.floor(w), math.floor(h), rgb(hex))
end

local function corner(i, r) -- inset of row i (0-based) inside a corner of radius r
    local d = r - i - 0.5
    return math.floor(r - math.sqrt(math.max(0, r * r - d * d)) + 0.5)
end
function Canvas:rrect(x, y, w, h, r, hex)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    r = math.floor(math.min(r or 0, w / 2, h / 2))
    for i = 0, r - 1 do
        local d = corner(i, r)
        self:rect(x + d, y + i, w - 2 * d, 1, hex)
        self:rect(x + d, y + h - 1 - i, w - 2 * d, 1, hex)
    end
    self:rect(x, y + r, w, h - 2 * r, hex)
end
function Canvas:border(x, y, w, h, bw, r, hex)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    r = math.floor(math.min(r or 0, w / 2, h / 2))
    local ri = math.max(0, r - bw)
    for i = 0, math.max(r, bw) - 1 do
        local d = i < r and corner(i, r) or 0
        if i < bw then
            self:rect(x + d, y + i, w - 2 * d, 1, hex)
            self:rect(x + d, y + h - 1 - i, w - 2 * d, 1, hex)
        else
            local inner = bw + (i - bw < ri and corner(i - bw, ri) or 0)
            for _, yy in ipairs({ y + i, y + h - 1 - i }) do
                self:rect(x + d, yy, inner - d, 1, hex)
                self:rect(x + w - inner, yy, inner - d, 1, hex)
            end
        end
    end
    local m = math.max(r, bw)
    self:rect(x, y + m, bw, h - 2 * m, hex)
    self:rect(x + w - bw, y + m, bw, h - 2 * m, hex)
end

-- Filled polygon by scanline (even-odd).
function Canvas:poly(pts, hex)
    local ymin, ymax = math.huge, -math.huge
    for _, p in ipairs(pts) do ymin = math.min(ymin, p[2]); ymax = math.max(ymax, p[2]) end
    for y = math.floor(ymin), math.ceil(ymax) do
        local yc, xs = y + 0.5, {}
        for i = 1, #pts do
            local a, b = pts[i], pts[i % #pts + 1]
            if (a[2] <= yc and b[2] > yc) or (b[2] <= yc and a[2] > yc) then
                xs[#xs + 1] = a[1] + (yc - a[2]) / (b[2] - a[2]) * (b[1] - a[1])
            end
        end
        table.sort(xs)
        for i = 1, #xs - 1, 2 do
            local x1, x2 = math.floor(xs[i] + 0.5), math.floor(xs[i + 1] + 0.5)
            if x2 > x1 then self:rect(x1, y, x2 - x1, 1, hex) end
        end
    end
end
-- Line through points, lw pixels thick.
function Canvas:stroke(pts, closed, lw, hex)
    local half = math.max(0.75, lw / 2)
    for i = 1, closed and #pts or #pts - 1 do
        local a, b = pts[i], pts[i % #pts + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 0.01 then
            -- overshoot a little so that joints close
            local ux, uy = dx / len * half, dy / len * half
            local e = 0.5
            local ax, ay, bx, by = a[1] - ux * e, a[2] - uy * e, b[1] + ux * e, b[2] + uy * e
            self:poly({ { ax - uy, ay + ux }, { bx - uy, by + ux }, { bx + uy, by - ux }, { ax + uy, ay - ux } }, hex)
        end
    end
end
function Canvas:star(cx, cy, r, hex) Emblem.draw(self, "star", cx, cy, r, { color = hex }) end
-- The style's own symbol, or its larger mascot with o.mascot. Other options as in ms_emblem.
function Canvas:emblem(cx, cy, r, o)
    o = o or {}
    local t = self.theme
    local id = o.mascot and t.mascot or t.emblem
    o.color = o.color or t.accent
    if not o.color2 then
        if id == "flame" then o.color2 = Theme.mix(o.color, "#FFD45E", 0.65)
        elseif id == "mushroom" then o.color2 = "#EBD9B4"
        elseif id == "owl" then o.color2 = Theme.mix(o.color, "#FFFFFF", 0.55)
        else o.color2 = t.accent2 end
    end
    Emblem.draw(self, id, cx, cy, r, o)
end
-- Ring slice, a0..a1 in turns, clockwise from the top.
function Canvas:arc(cx, cy, r, thick, a0, a1, hex)
    if a1 - a0 <= 0.001 then return end
    if a1 - a0 > 0.5 then -- keep the polygon simple
        local m = (a0 + a1) / 2
        self:arc(cx, cy, r, thick, a0, m, hex); self:arc(cx, cy, r, thick, m, a1, hex)
        return
    end
    local p, n = {}, math.max(4, math.ceil((a1 - a0) * 72))
    for i = 0, n do local a = (a0 + (a1 - a0) * i / n) * 2 * math.pi; p[#p + 1] = { cx + r * math.sin(a), cy - r * math.cos(a) } end
    for i = n, 0, -1 do local a = (a0 + (a1 - a0) * i / n) * 2 * math.pi; p[#p + 1] = { cx + (r - thick) * math.sin(a), cy - (r - thick) * math.cos(a) } end
    self:poly(p, hex)
end

-- ---- text
-- Returns the font and whether KOReader should thicken it.
function Canvas:face(size, title, bold)
    local path, k, heavy = Theme.fontFor(self.theme, title)
    local fit = math.max(math.min(size, 10), size * Canvas.k) -- small labels stay readable
    size = math.max(6, math.floor(fit * k * (self.theme.font_scale or 100) / 100 + 0.5))
    local synth = bold and true or false
    if bold and type(heavy) == "string" then path, synth = heavy, false elseif bold and not heavy then synth = false end
    local f
    if path then
        local ok, res = pcall(Font.getFace, Font, path, size)
        f = ok and res
        if not f then synth = bold and true or false end
    end
    return f or Font:getFace(title and "NotoSerif-Regular.ttf" or "cfont", size) or Font:getFace("cfont", size), synth
end

function Canvas:measure(str, size, o)
    o = o or {}
    local face, bold = self:face(size, o.title, o.bold)
    local t = TextWidget:new{ text = str, face = face, bold = bold, padding = 0 }
    local sz = t:getSize()
    t:free()
    return sz.w, sz.h
end

-- From the top of a line of text down to its baseline.
function Canvas:ascent(size, o)
    local face, bold = self:face(size, o and o.title, o and o.bold)
    local t = TextWidget:new{ text = "Ag", face = face, bold = bold, padding = 0 }
    local b = t:getBaseline()
    t:free()
    return b
end

-- TextWidget can only blend gray, so draw it into a mask and color the mask.
-- The mask only works in black and white. Plugins like Appearance give every text in KOReader a color of
-- their own while it is painted; these texts keep theirs, whatever anyone tries to set.
function Canvas.stencil(class)
    local own = class:extend{ fgcolor = BB.COLOR_WHITE, bgcolor = BB.COLOR_BLACK }
    own.__newindex = function(t, k, v) if k ~= "fgcolor" and k ~= "bgcolor" then rawset(t, k, v) end end
    return own
end
local StencilText = Canvas.stencil(TextWidget)
local function textMask(self, str, size, o, max_w)
    local face, bold = self:face(size, o.title, o.bold)
    local t = StencilText:new{ text = str, face = face, bold = bold, padding = 0, max_width = max_w and math.floor(max_w) }
    local sz = t:getSize()
    if sz.w <= 0 or sz.h <= 0 then t:free(); return nil, 0, 0 end
    local pad = math.ceil(sz.h * 0.22) -- slanted letters reach past their own width
    local mask = BB.new(sz.w + 2 * pad, sz.h) -- 8-bit gray
    mask:fill(BB.COLOR_BLACK)
    t:paintTo(mask, pad, 0)
    t:free()
    return mask, sz.w, sz.h, pad
end

-- o: size, color, bold, title, align ("left"|"center"|"right"), w (max width)
function Canvas:text(str, x, y, o)
    str = tostring(str or "")
    if str == "" then return 0, 0 end
    local mask, w, h, pad = textMask(self, str, o.size, o, o.w)
    if not mask then return 0, 0 end
    if o.align == "center" then x = x + ((o.w or w) - w) / 2 elseif o.align == "right" then x = x + (o.w or w) - w end
    x, y = math.floor(x) - pad, math.floor(y)
    local skip = math.max(0, -x)
    self.bb:colorblitFromRGB32(mask, x + skip, y, skip, 0, w + 2 * pad - skip, h, rgb(o.color or self.theme.text))
    mask:free()
    return w, h
end

-- Word wrap; returns lines, the last one cut with an ellipsis if needed.
function Canvas:wrap(str, size, w, max_lines, o)
    local words, lines, cur = {}, {}, ""
    for word in (str or ""):gmatch("%S+") do words[#words + 1] = word end
    for i, word in ipairs(words) do
        local try = cur == "" and word or cur .. " " .. word
        if cur == "" or self:measure(try, size, o) <= w then cur = try
        else
            lines[#lines + 1] = cur
            cur = word
            if #lines == max_lines - 1 then
                cur = table.concat(words, " ", i)
                break
            end
        end
    end
    if cur ~= "" then lines[#lines + 1] = cur end
    return lines
end
function Canvas:paragraph(str, x, y, w, max_lines, o)
    local lh = math.floor(select(2, self:measure("Ag", o.size, o)) * (o.leading or 1))
    local lines = self:wrap(str, o.size, w, max_lines, o)
    for i, l in ipairs(lines) do
        self:text(l, x, y + (i - 1) * lh, { size = o.size, color = o.color, bold = o.bold, title = o.title, align = o.align, w = w })
    end
    return #lines * lh
end
-- Text running down a spine, centered in the box.
function Canvas:vtext(str, x, y, w, h, o)
    local mask, tw, th, pad = textMask(self, str, o.size, o, h)
    if not mask then return end
    local rot = mask:rotatedCopy(270)
    mask:free()
    local dx, dy = math.floor(x + (w - th) / 2), math.floor(o.top and y or y + (h - tw) / 2) - pad
    local off = math.max(0, math.floor((th - w) / 2))
    self.bb:colorblitFromRGB32(rot, math.max(math.floor(x), dx), dy, off, 0, math.min(th, math.floor(w)), tw + 2 * pad, rgb(o.color))
    rot:free()
end

function Canvas:image(img, x, y) self.bb:blitFrom(img, math.floor(x), math.floor(y), 0, 0, img:getWidth(), img:getHeight()) end

function Canvas:zone(x, y, w, h, tap, hold) self.zones[#self.zones + 1] = { x = x, y = y, w = w, h = h, tap = tap, hold = hold } end
function Canvas:hit(px, py, kind)
    for i = #self.zones, 1, -1 do -- topmost first
        local z = self.zones[i]
        if z[kind] and px >= z.x and px < z.x + z.w and py >= z.y and py < z.y + z.h then return z[kind] end
    end
end

return Canvas
