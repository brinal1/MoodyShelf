--[[ Tools for the picture homes laid out in ms_scenes.lua. Their page is 1264 x 1680 and always
shown whole: on shorter or taller screens it is scaled to fit and its background runs on. ]]
local BB = require("ffi/blitbuffer")
local ffi = require("ffi")

local Canvas = require("ms_canvas")
local Core = require("ms_core")
local Data = require("ms_data")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")

local M = {}

-- ---------------------------------------------------------------- tilting
-- A turned copy of a 32-bit picture with smooth edges, and where its own zero point ended up.
local function turned(src, angle, ax, ay)
    local ca, sa = math.cos(angle), math.sin(angle)
    local w, h = src:getWidth(), src:getHeight()
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs({ { 0, 0 }, { w, 0 }, { 0, h }, { w, h } }) do
        local dx, dy = p[1] - ax, p[2] - ay
        local x, y = dx * ca - dy * sa, dx * sa + dy * ca
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
    end
    x0, y0 = math.floor(x0) - 1, math.floor(y0) - 1
    local dw, dh = math.ceil(x1) + 1 - x0, math.ceil(y1) + 1 - y0
    local dst = BB.new(dw, dh, BB.TYPE_BBRGB32)
    local s, d = ffi.cast("uint8_t*", src.data), ffi.cast("uint8_t*", dst.data)
    local ss, ds = tonumber(src.stride), tonumber(dst.stride)
    local floor = math.floor
    for y = 0, dh - 1 do
        local py = y + y0 + 0.5
        for x = 0, dw - 1 do
            local px = x + x0 + 0.5
            local u, v = px * ca + py * sa + ax - 0.5, -px * sa + py * ca + ay - 0.5
            local iu, iv = floor(u), floor(v)
            if iu >= -1 and iv >= -1 and iu < w and iv < h then
                local fu, fv = u - iu, v - iv
                local r, g, b, a = 0, 0, 0, 0
                for j = 0, 1 do
                    local yy = iv + j
                    if yy >= 0 and yy < h then
                        local wy = j == 0 and 1 - fv or fv
                        for i = 0, 1 do
                            local xx = iu + i
                            if xx >= 0 and xx < w then
                                local f = wy * (i == 0 and 1 - fu or fu)
                                local p = s + yy * ss + xx * 4
                                r, g, b, a = r + p[0] * f, g + p[1] * f, b + p[2] * f, a + p[3] * f
                            end
                        end
                    end
                end
                if a > 0 then
                    local q = d + y * ds + x * 4
                    a = math.min(255, a + 0.5) -- a color may never be stronger than its cover
                    q[0], q[1], q[2], q[3] = math.min(a, r + 0.5), math.min(a, g + 0.5), math.min(a, b + 0.5), a
                end
            end
        end
    end
    return dst, x0, y0
end

-- from, to: only these rows of the picture
local function pmul(bb, img, x, y, from, to)
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    local ox, oy = math.max(0, -x), math.max(from or 0, -y)
    local w, h = math.min(img:getWidth() - ox, bb:getWidth() - x - ox), math.min((to or img:getHeight()) - oy, bb:getHeight() - y - oy)
    if w > 0 and h > 0 then bb:pmulalphablitFrom(img, x + ox, y + oy, ox, oy, w, h) end
end

function M.short(app)
    local def = require("ms_scenes")[Store.theme().style]
    local s = def and def.short
    local below = s and (app.tab == "home" and s.home_below or s.below)
    return s and app.embedded and app.body.dimen.h / app.body.dimen.w * 1264 < below and s or nil
end
-- Lays the page's still art and returns a pen for it. slot: where the app keeps that art.
function M.begin(app, c, Scene, slot, back, page)
    local kit = Scene.kit
    local t = c.theme
    local own, def = Theme.byStyle(t.style), require("ms_scenes")[t.style]
    local W, H = app.body.dimen.w, app.body.dimen.h
    -- between Simple UI's bars there is less height: some themes have a shorter page for that
    local short = M.short(app)
    -- room to spare goes to what's above the strip of tabs
    local extra = short and (short.strip or short.grow) and math.max(0, H / W * 1264 - short.h) or 0
    local PH = short and short.h + extra or 1680
    if short and page then page = slot == "inner" and short.inner or short.page or page end
    local k = math.min(W / 1264, H / PH)
    local ox, oy = (W - 1264 * k) / 2, (H - PH * k) / 2
    local tall = not short and H - PH * k > 2 -- a screen longer than the picture: what's left goes above and below it
    if tall then oy = (H - PH * k) * 0.5 end
    -- a little of it above a picture that has no strip of its own
    if short and short.grow and slot ~= "inner" then local up = extra * (short.lead or 0); extra = extra - up; oy = oy + up * k end
    local base = { k, ox, oy }
    local home = short and slot ~= "inner" and short.home
    if home then -- the picture as large as fits above the strip
        local cs = math.min(1, (home.area + extra) / (home.bottom - home.top))
        ox, oy, k = ox + 632 * (1 - cs) * k, oy - home.top * cs * k, k * cs
    end

    -- ---- lettering: the scene's own fonts, unless the reader chose others
    local function lettering(bb)
        local set = {}
        for name, f in pairs(def.fonts) do
            local o = Theme.copy(t)
            local fix = {}
            local title, text = f[1] and "bundled:" .. f[1], "bundled:" .. (f[2] or f[1])
            if t.title_font then title = t.title_font else fix.title = 1 / Theme.FONTS[f[1]].k end
            if t.font then text = t.font else fix.text = 1 / Theme.FONTS[f[2] or f[1]].k end
            o.title_font, o.font = title, text
            o.font_scale = math.min(def.max_scale or 110, o.font_scale)
            local cv = Canvas.new(bb, o)
            cv.fix = fix
            set[name] = cv
        end
        return set
    end

    -- ---- the still parts, kept until something in them changes
    local key = table.concat({ t.style, tostring(short ~= nil), W, H, tostring(c.bb:getType()), t.accent, t.accent2, t.accent3, t.bg, t.wallpaper or "", t.wallpaper_fade }, "|")
    local a = app[slot]
    if not a or a.key ~= key then
        Scene.free(app, slot)
        a = { key = key, sprites = {} }
        app[slot] = a
        local map = kit.recolorer(t)
        a.map = map
        if page then
            if t.wallpaper then require("ms_screen").wallpaper(app, c)
            elseif def.paper then c:rect(0, 0, W, H, t.bg)
            else
                local img = kit.layer(back, k, map, t.style)
                local x, y = math.floor(ox - 160 * k + 0.5), math.min(0, math.floor(oy - 40 * k + 0.5))
                local sx, sy = math.max(0, -x), math.max(0, -y)
                c:rect(0, 0, W, H, t.bg)
                c.bb:blitFrom(img, math.max(0, x), math.max(0, y), sx, sy, math.min(W, img:getWidth() - sx), math.min(H, img:getHeight() - sy))
                if tall then -- the background once more, upside down, so that its pattern goes on
                    local from = math.max(0, y) + img:getHeight() - sy - 2
                    for row = from, H - 1 do c.bb:blitFrom(img, math.max(0, x), row, sx, math.max(0, img:getHeight() - 3 - (row - from)), math.min(W, img:getWidth() - sx), 1) end
                end
                img:free()
                if t.wallpaper_fade > 0 then
                    if Theme.lum(t.bg) > 128 then c.bb:lightenRect(0, 0, W, H, t.wallpaper_fade / 100)
                    else c.bb:darkenRect(0, 0, W, H, t.wallpaper_fade / 100) end
                end
            end
            local img = kit.layer(page, k, map, t.style)
            local cut = short and extra > 0 and short.stretch and short.stretch[slot == "inner" and 2 or 1]
            if cut then -- a plain stretch of the paper once more, so that its foot is where the page ends
                local band = cut
                if type(cut) == "table" then cut, band = cut[1], cut[2] end
                local function px(v) return math.floor(v * k + 0.5) end
                local at, from, more = px(cut + 40), px(band + 40), px(extra)
                local x, y = ox - 160 * k, math.floor(oy - 40 * k + 0.5)
                pmul(c.bb, img, x, y, 0, at)
                pmul(c.bb, img, x, y + at - from, from, from + more)
                pmul(c.bb, img, x, y + more, at)
            else
                pmul(c.bb, img, ox - 160 * k, oy - 40 * k)
                if tall then -- its first line up to the edge, its last one down
                    local y, last = math.floor(oy - 40 * k + 0.5), img:getHeight() - 3
                    for row = 0, y + 1 do pmul(c.bb, img, ox - 160 * k, row - 2, 2, 3) end
                    for row = y + last + 1, H - 1 do pmul(c.bb, img, ox - 160 * k, row - last, last, last + 1) end
                end
            end
            img:free()
        else require("ms_screen").wallpaper(app, c) end
        a.bb = BB.new(W, H, c.bb:getType())
        a.bb:blitFrom(c.bb, 0, 0, 0, 0, W, H)
    else c.bb:blitFrom(a.bb, 0, 0, 0, 0, W, H) end

    local function sprite(name, scale)
        local id = name .. "@" .. scale
        if not a.sprites[id] then a.sprites[id] = kit.layer(name, scale, a.map, t.style) end
        return a.sprites[id]
    end

    -- ---- the pen
    local P = setmetatable({}, { __index = kit.Pen })
    P.__index = P
    local function newPen(bb, kk, x, y)
        local fonts = lettering(bb)
        return setmetatable({ bb = bb, k = kk, ox = x, oy = y, fonts = fonts, c = fonts.main, t = t }, P)
    end
    -- colors: the scene's own, until the reader picks another for that part
    function P:col(field, default) return t[field] ~= own[field] and t[field] or default end
    local function with(self, o, fn)
        local before = self.c
        self.c = o and o.face and self.fonts[o.face] or before
        local r1, r2 = fn()
        self.c = before
        return r1, r2
    end
    -- strong: heavier plain words, grow: larger ones, for thin handwriting
    local function tune(self, o)
        if not self.strong or o and o.title then return o end
        o = Theme.copy(o or {})
        o.bold = true
        return o
    end
    function P:size(px, o) return kit.Pen.size(self, (o and o.title) and px or px * (self.grow or 1), o) end
    function P:put(str, x, base, px, o) o = tune(self, o); return with(self, o, function() return kit.Pen.put(self, str, x, base, px, o) end) end
    function P:title(str, x, base, w, sizes, max, o) return with(self, o, function() return kit.Pen.title(self, str, x, base, w, sizes, max, o) end) end
    function P:width(str, px, o) o = tune(self, o); return with(self, o, function() return (self.c:measure(str, self:size(px, o), o) / self.k) end) end
    -- words in several colors on one line: { { text, color }, ... }
    function P:runs(list, x, base, px, o)
        o = Theme.copy(o or {})
        local total = 0
        for _, r in ipairs(list) do total = total + self:width(r[1], px, o) end
        if o.w and total > o.w then px = px * o.w / total * 0.99; total = o.w * 0.99 end
        if o.align == "center" then x = x - total / 2 elseif o.align == "right" then x = x - total end
        o.w, o.align = nil, nil
        for _, r in ipairs(list) do
            o.color = r[2]
            self:put(r[1], x, base, px, o)
            x = x + self:width(r[1], px, o)
        end
        return total
    end
    -- the same, wrapped over a few lines; shrinks until it fits
    function P:flow(list, x, base, w, px, lead, max, o)
        o = o or {}
        local lines
        for try = 1, 9 do
            local cur, cw = {}, 0
            local space = self:width("a a", px, o) - 2 * self:width("a", px, o)
            local loose = false -- the run before ended in a space
            lines = {}
            for _, r in ipairs(list) do
                for glue, word in r[1]:gmatch("(%s*)(%S+)") do
                    if loose then glue, loose = " ", false end
                    local ww = self:width(word, px, o)
                    local gap = glue ~= "" and #cur > 0 and space or 0
                    if #cur > 0 and glue ~= "" and cw + gap + ww > w then lines[#lines + 1] = cur; cur, cw, gap = {}, 0, 0 end
                    cur[#cur + 1] = { word, r[2], cw + gap, ww }
                    cw = cw + gap + ww
                    cur.w = cw
                end
                if r[1]:find("%s$") then loose = true end
            end
            if #cur > 0 then lines[#lines + 1] = cur end
            if #lines <= max or try == 9 then break end
            px = px * 0.94
        end
        for i, l in ipairs(lines) do
            if i > max then break end
            local lx = o.align == "center" and x - l.w / 2 or x
            for _, q in ipairs(l) do
                local d = Theme.copy(o)
                d.align, d.color, d.w = nil, q[2], nil
                self:put(q[1], lx + q[3], base + (i - 1) * lead, px, d)
            end
        end
        return base + (math.min(#lines, max) - 1) * lead, px
    end
    -- text turned a quarter, for tabs down a side
    function P:down(str, cx, cy, h, px, o)
        with(self, o, function()
            local size = self:size(px, o)
            local tw = self.c:measure(str, size, o)
            if tw > h * self.k then size = size * h * self.k / tw end
            self.c:vtext(str, self.ox + (cx - 40) * self.k, self.oy + (cy - h / 2) * self.k, 80 * self.k, h * self.k, { size = size, title = o.title, bold = o.bold, color = o.color })
        end)
    end
    function P:blit(name, x, y, scale, tall)
        local img, own_size
        if not tall then img = sprite(name, self.k * (scale or 1)) else -- another height than width
            own_size = sprite(name, self.k)
            img = require("ui/renderimage"):scaleBlitBuffer(own_size, math.max(1, math.floor(own_size:getWidth() * scale)), math.max(1, math.floor(own_size:getHeight() * tall)), false)
        end
        pmul(self.bb, img, self.ox + x * self.k, self.oy + y * self.k)
        if own_size and img ~= own_size then img:free() end
    end
    -- part of a sprite: its own pixels sx..sx+sw, sy..sy+sh
    function P:part(name, x, y, sx, sy, sw, sh)
        local img = sprite(name, self.k)
        local function q(v) return math.floor(v * self.k + 0.5) end
        local dx, dy = math.floor(self.ox + x * self.k + 0.5), math.floor(self.oy + y * self.k + 0.5)
        local px, py, pw, ph = q(sx), q(sy), q(sx + sw) - q(sx), q(sy + sh) - q(sy)
        if dx < 0 then px, pw, dx = px - dx, pw + dx, 0 end
        pw, ph = math.min(pw, img:getWidth() - px, self.bb:getWidth() - dx), math.min(ph, img:getHeight() - py, self.bb:getHeight() - dy)
        if pw > 0 and ph > 0 then self.bb:pmulalphablitFrom(img, dx, dy, px, py, pw, ph) end
    end
    function P:rect(x, y, w, h, hex, r)
        local x0, y0 = math.floor(self.ox + x * self.k + 0.5), math.floor(self.oy + y * self.k + 0.5)
        local x1, y1 = math.floor(self.ox + (x + w) * self.k + 0.5), math.floor(self.oy + (y + h) * self.k + 0.5)
        self.c:rrect(x0, y0, math.max(1, x1 - x0), math.max(1, y1 - y0), (r or 0) * self.k, hex)
    end
    function P:box(x, y, w, h, bw, hex)
        local x0, y0 = math.floor(self.ox + x * self.k + 0.5), math.floor(self.oy + y * self.k + 0.5)
        local x1, y1 = math.floor(self.ox + (x + w) * self.k + 0.5), math.floor(self.oy + (y + h) * self.k + 0.5)
        self.c:border(x0, y0, x1 - x0, y1 - y0, math.max(1, math.floor(bw * self.k + 0.5)), 0, hex)
    end
    function P:line(pts, lw, hex)
        local o = {}
        for i, p in ipairs(pts) do o[i] = { self.ox + p[1] * self.k, self.oy + p[2] * self.k } end
        self.c:stroke(o, false, lw * self.k, hex)
    end
    function P:shade(x, y, w, h)
        self.bb:darkenRect(math.floor(self.ox + x * self.k), math.floor(self.oy + y * self.k), math.floor(w * self.k), math.floor(h * self.k), 0.35)
    end
    function P:cover(b, x, y, w, h, gray)
        local function q(v) return math.floor(v * self.k + 0.5) end
        local px, py, pw, ph = math.floor(self.ox + x * self.k + 0.5), math.floor(self.oy + y * self.k + 0.5), q(w), q(h)
        local cv = self.c
        if gray then
            local tmp = BB.new(pw, ph, BB.TYPE_BB8)
            local g = Canvas.new(tmp, cv.theme)
            g.app = app
            Shelf.cover(g, b, 0, 0, pw, ph, { tap = false, progress = false, badge = false })
            self.bb:blitFrom(tmp, px, py, 0, 0, pw, ph)
            tmp:free()
        else Shelf.cover(cv, b, px, py, pw, ph, { tap = false, progress = false, badge = false }) end
    end
    -- Something tilted: drawn straight on a sheet of its own first. lx, ly, w, h is the part of
    -- the sheet's own coordinates to keep; its 0,0 lands on x, y.
    function P:tilt(degrees, x, y, lx, ly, w, h, o, fn)
        o = o or {}
        local kk = self.k * (o.scale or 1)
        local bw, bh = math.max(1, math.floor(w * kk + 0.5)), math.max(1, math.floor(h * kk + 0.5))
        local sheet = BB.new(bw, bh, BB.TYPE_BBRGB32)
        if o.sprite then
            local s = sprite(o.sprite, kk)
            if s:getType() == BB.TYPE_BBRGB32 then sheet:blitFrom(s, 0, 0, 0, 0, math.min(bw, s:getWidth()), math.min(bh, s:getHeight())) else pmul(sheet, s, 0, 0) end
        end
        local pen = newPen(sheet, kk, -lx * kk, -ly * kk)
        pen.strong, pen.grow = self.strong, self.grow
        pen.zx, pen.zy, pen.zk = (self.zx or self.ox) + x * (self.zk or self.k), (self.zy or self.oy) + y * (self.zk or self.k), (self.zk or self.k) * (o.scale or 1)
        if o.fill then pen:rect(lx, ly, w, h, o.fill) end
        fn(pen)
        local img, x0, y0 = turned(sheet, degrees * math.pi / 180, -lx * kk, -ly * kk)
        sheet:free()
        local px, py = self.ox + x * self.k + x0, self.oy + y * self.k + y0
        if o.shadow then
            local dark = BB.new(bw, bh, BB.TYPE_BBRGB32)
            local d = ffi.cast("uint8_t*", dark.data)
            -- a number leaves that much off the top, for a torn edge
            local top = o.shadow == true and 0 or math.floor(o.shadow * kk)
            for i = top * tonumber(dark.stride) + 3, tonumber(dark.stride) * bh - 1, 4 do d[i] = 38 end
            local s = turned(dark, degrees * math.pi / 180, -lx * kk, -ly * kk)
            pmul(self.bb, s, px + 4 * self.k, py + 6 * self.k)
            pmul(self.bb, s, px + 8 * self.k, py + 11 * self.k)
            dark:free(); s:free()
        end
        pmul(self.bb, img, px, py)
        img:free()
    end
    -- on a tilted sheet, taps still count on the page itself
    function P:zone(x, y, w, h, tap, hold)
        local q = self.zk or self.k
        c:zone((self.zx or self.ox) + x * q, (self.zy or self.oy) + y * q, w * q, h * q, tap, hold)
    end
    -- the same page from another corner, at another size
    function P:inset(x, y, s)
        s = s or 1
        local q = setmetatable({ bb = self.bb, k = self.k * s, ox = self.ox + x * self.k, oy = self.oy + y * self.k, fonts = self.fonts, c = self.c, t = t, strong = self.strong, grow = self.grow, short = self.short }, P)
        if self.zk then q.zx, q.zy, q.zk = self.zx + x * self.zk, self.zy + y * self.zk, self.zk * s end
        return q
    end
    -- a frame of any size from one 240 x 240 picture: corners stay, edges and middle repeat
    function P:slice(name, x, y, w, h)
        local C, M = 70, 100
        local function cuts(size)
            local out, at = { { 0, 0, C } }, C
            while at < size - C - 0.01 do
                local n = math.min(M, size - C - at)
                out[#out + 1] = { at, C, n }
                at = at + n
            end
            out[#out + 1] = { size - C, 240 - C, C }
            return out
        end
        local xs, ys = cuts(w), cuts(h)
        local img, kk = sprite(name, self.k), self.k
        local iw, ih = img:getWidth(), img:getHeight()
        local function place(from, cut, full) -- whole pixels that meet exactly
            local d0, d1 = math.floor(from + cut[1] * kk + 0.5), math.floor(from + (cut[1] + cut[3]) * kk + 0.5)
            local n = d1 - d0
            local s0 = cut[2] > 140 and full - n or math.floor(cut[2] * kk + 0.5)
            return d0, math.max(0, math.min(s0, full - n)), n
        end
        for _, b in ipairs(ys) do
            local dy, sy, sh = place(self.oy + y * kk, b, ih)
            for _, a in ipairs(xs) do
                local dx, sx, sw = place(self.ox + x * kk, a, iw)
                if dx < 0 then sx, sw, dx = sx - dx, sw + dx, 0 end
                sw = math.min(sw, self.bb:getWidth() - dx)
                if sw > 0 and sh > 0 and dy >= 0 and dy + sh <= self.bb:getHeight() then self.bb:pmulalphablitFrom(img, dx, dy, sx, sy, sw, sh) end
            end
        end
    end
    local p = newPen(c.bb, k, ox, oy)
    c.pen = p.c
    local whole = p
    if home and not home.own_tabs then whole = newPen(c.bb, base[1], base[2], base[3]) end
    if not (home and home.own_tabs) then whole.short, whole.extra = short, extra end
    return p, P, def, { ox = ox, oy = oy, k = k, W = W, H = H, own = own, whole = whole }
end

-- Tabs, menu arrow, close and battery.
function M.around(p, app, def, active)
    local tabs = def.tabs
    if p.short and p.short.grow then p = p:inset(0, p.extra) end
    if p.short and p.short.tabs then
        p = p:inset(0, p.extra)
        tabs = p.short.tabs
        if def.art and p.short.strip then p:blit("strip", -160, p.short.strip_at or 1280) end
    end
    tabs(p, Store.TABS, function(x, y, w, h, id) p:zone(x, y, w, h, function() app:go(id) end) end, active)
    if app.embedded then return end
    local moved = not p.short and p.oy > 1
    if moved then p = p:inset(0, -p.oy / p.k) end -- on a longer screen these stay at its top
    local m, x, arrow = def.menu_at, def.close_at, Store.get("menu_arrow", true)
    if moved and arrow and Store.theme().style == "dragon" then p:rect(m[1] - 34, m[2] - 34, 68, 68, p:col("card", "#EFD9A8"), 34) end -- its red arrow lay on the parchment
    if not def.art then def.controls(p, arrow, not app.home)
    elseif app.home then -- nothing to close
        if arrow then p:part("chrome", def.chrome[1], def.chrome[2], 0, 0, x[1] - 90 - def.chrome[1], 400) end
    elseif arrow then p:blit("chrome", def.chrome[1], def.chrome[2])
    else local from = x[1] - 80; p:part("chrome", from, def.chrome[2], from - def.chrome[1], 0, 400, 400) end -- only the way out
    if arrow then p:zone(m[1] - 70, m[2] - 60, 140, 120, function() app:showMenu() end) end
    if not app.home then p:zone(x[1] - 66, x[2] - 66, 132, 132, function() app:onAskClose() end) end
    local ok, battery = pcall(function() return require("device"):getPowerDevice():getCapacity() end)
    if ok and tonumber(battery) then
        local z = def.battery
        if z.plate then -- where the picture behind it is too busy
            local w = p:width(battery .. "%", z[3])
            p:rect(z[1] - 16, z[2] - 37, w + 32, 50, z.plate[2], 25); p:rect(z[1] - 13, z[2] - 34, w + 26, 44, z.plate[1], 22)
        end
        p:put(battery .. "%", z[1], z[2], z[3], { color = p:col("text", z[4]), align = z[5], edge = z[6], reach = 3 })
    end
end

function M.draw(app, c, st, Scene)
    local style = require("ms_scenes")[c.theme.style]
    local p, P, def, at = M.begin(app, c, Scene, "scene", "back", style.art and "page")
    local ox, oy, k = at.ox, at.oy, at.k
    local whole = at.whole
    if p.short and p.short.shift then p.strong = true; p = p:inset(0, p.short.shift); oy = oy + p.short.shift * k end
    -- ---- the facts, ready to tell
    local s, on = Data.summary, st.on
    local b = st.book
    st.q = st.read or 0
    st.title = b and b.title or "No book open yet"
    st.author = b and b.authors[1] or nil
    if b and b.pages and b.pages > 0 then
        st.pages, st.page = b.pages, math.max(1, math.floor(st.q * b.pages + 0.5))
        if (b.pages_read or 0) >= 10 and b.time > 0 and st.q < 1 then st.left = b.time / b.pages_read * (1 - st.q) * b.pages end
    end
    st.duration = st.left and require("ms_widgets").duration(st.left):gsub("(%d)([hm])", "%1 %2") or nil
    st.where = st.page and "page " .. st.page .. " of " .. st.pages or math.floor(st.q * 100 + 0.5) .. "% read"
    st.minutes, st.today_pages, st.week, st.streak = s.today_minutes, s.today_pages, s.week, s.streak
    local g = st.goal
    if g then
        -- thirty things to fill, or as many as the goal has when it is a small one
        st.n = g.n >= 5 and g.n <= 30 and g.n or 30
        st.exact = st.n == g.n
        st.lit = math.min(st.n, math.floor(math.min(1, st.got / g.n) * st.n + 0.0001))
        st.unit = g.unit == "pages" and "pages" or "minutes"
    end
    st.praise = st.met and Scene.line() or nil
    st.list, st.total = {}, 0
    if on.next_read then st.list, st.total = Core.recommend(Data.books, Store.get("next_offset", 0), Store.get("next_count", 1)) end
    st.more = st.total > #st.list
    st.days = Data.stats.days

    function P:bookZone(x, y, w, h) if b then self:zone(x, y, w, h, function() app:openBook(b) end, function() app:bookOptions(b) end) end end
    function P:goalZone(x, y, w, h) if g then self:zone(x, y, w, h, function() app:editDayGoal() end) end end
    function P:nextZone(x, y, w, h, i)
        local e = st.list[i or 1]
        if e then self:zone(x, y, w, h, function() app:openBook(e.book) end, function() app:bookOptions(e.book) end) end
    end
    function P:anotherZone(x, y, w, h) self:zone(x, y, w, h, function() app:another(#st.list) end) end
    -- a quote in the place of the next read, and the button that turns from one to the other
    function P:note(o)
        if o.head then self:put(o.head, o.hx or o.x, o.hy, o.hpx or 40, { title = o.htitle, face = o.hface, bold = o.hbold, color = o.hcolor or o.color, align = o.halign, w = o.hw or o.w }) end
        self:zone(o.x - 10, o.y - 10, o.w + 20, o.h + 20, Scene.note(self, app, o))
    end
    function P:flip(x, y, qx, qy) if st.flip then st.button = { self, st.quote and qx or x, st.quote and qy or y } end end
    -- several suggestions: covers in a row, as tall as there is room for
    function P:covers(x, y, w, h, page_x, page_y, gray)
        local n = #st.list
        local cw = math.min((w - 12 * (n - 1)) / n, h * 0.68)
        local ch = cw / 0.68
        for i, e in ipairs(st.list) do
            local cx = x + (i - 1) * (cw + 12)
            self:cover(e.book, cx, y + (h - ch) / 2, cw, ch, gray)
            P.nextZone(p, (page_x or 0) + cx, (page_y or 0) + y, cw, h, i)
        end
        return n * (cw + 12)
    end

    def.draw(p, st, app)
    if st.button then Scene.flip(app, c, st.button[1], st, st.button[2], st.button[3], p:col("accent", def.more[3]), def.more[4]) end

    -- the clock keeps a clean copy of what's behind it
    if on.clock then
        local z = def.clock_at
        app:keepClock(ox + z[1] * k, oy + z[2] * k, math.floor(z[3] * k), math.floor(z[4] * k))
        c.redraw_clock = function() def.clock(p, st) end
        def.clock(p, st)
    end
    M.around(whole, app, def, 1)
    if st.extra then
        local z = def.more
        p:rect(z[1] - 36, z[2] - 36, 72, 72, p:col("accent", z[3]), 36)
        p:line({ { z[1] - 5, z[2] - 13 }, { z[1] + 8, z[2] }, { z[1] - 5, z[2] + 13 } }, 6, z[4])
        p:zone(z[1] - 56, z[2] - 56, 112, 112, function() app:onNextPage() end)
    end
end

return M
