--[[ Home as a picture instead of a list of widgets. The same facts, told by things
in a room: the wine is what's left of the book, the candles are today's goal.
All places are those of a 1264 px wide page. What stands on the sill hangs from the
bottom of the screen, the moon and the clock from its top. ]]
local BB = require("ffi/blitbuffer")
local ffi = require("ffi")
local datetime = require("datetime")
local logger = require("logger")
local Screen = require("device").screen

local Canvas = require("ms_canvas")
local Core = require("ms_core")
local Data = require("ms_data")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")

local Scene = {}
Scene.TALLEST = 2060 -- phones that unfold and 10:16 tablets; a longer page than that keeps the cards
local ART_W, ART_UP, PAGE_H = 1264, 240, 1680
local MIN_H, MAX_H = 1360, PAGE_H + ART_UP

-- Widgets the picture tells itself; others chosen for Home follow on the next page.
Scene.TELLS = { clock = true, current = true, today_time = true, today_pages = true, day_goal = true, next_read = true, quotes = true }
local function others() return require("ms_scenes") end
local GOTHIC_LINES = { "Good girl.", "Good boy.", "Good reader.", "You were made for this.", "Again tomorrow, darling." }

function Scene.has(t) return others()[t.style] ~= nil end
-- What each theme can say when the goal is met; the first one is its own.
function Scene.lines()
    local d = others()[Store.theme().style]
    return d and d.lines or GOTHIC_LINES
end
local function lineKey()
    local id = Store.theme().style
    return id == "gothic" and "goal_line" or "goal_line_" .. tostring(id)
end
function Scene.setLine(v) Store.set(lineKey(), v) end
function Scene.wanted() return Store.get("home_scene", true) end
function Scene.fits(w, h)
    local dh = h / (w / ART_W)
    if Store.theme().style ~= "gothic" then return dh >= (others()[Store.theme().style].short and 1200 or 1345) and dh <= Scene.TALLEST end
    return dh >= MIN_H and dh <= Scene.TALLEST
end
function Scene.on(app)
    return app.tab == "home" and Scene.has(Store.theme()) and Scene.wanted() and not Scene.broken
        and Scene.fits(app.body.dimen.w, app.body.dimen.h)
end
function Scene.line()
    local l = Store.get(lineKey(), Scene.lines()[1])
    return l ~= "" and l or nil
end
local function shown()
    local on, extra = {}, false
    for _, l in ipairs(Store.layout("home")) do
        if l.on then on[l.id] = true; if not Scene.TELLS[l.id] then extra = true end end
    end
    -- the quote and the next read share a spot; a small button there turns from one to the other
    local quote, flip = on.quotes, on.quotes and on.next_read
    if flip and Store.get("home_spot", "quote") ~= "quote" then quote = nil end
    if quote then on.next_read = nil end
    return on, extra, quote, flip
end
function Scene.hasMore() return select(2, shown()) end

-- ---------------------------------------------------------------- recoloring
-- The art is drawn in the theme's own colors. When the reader picks others, reds follow
-- Main color, golds Third color, greens Second color and the night the page background.
local function hsv(r, g, b)
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local d, h = mx - mn, 0
    if d > 0 then
        if mx == r then h = (g - b) / d % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
    end
    return h * 60, mx > 0 and d / mx or 0, mx / 255
end
local function rgb(h, s, v)
    local c = v * s
    local x, m = c * (1 - math.abs(h / 60 % 2 - 1)), v - c
    local r, g, b
    if h < 60 then r, g, b = c, x, 0 elseif h < 120 then r, g, b = x, c, 0 elseif h < 180 then r, g, b = 0, c, x
    elseif h < 240 then r, g, b = 0, x, c elseif h < 300 then r, g, b = x, 0, c else r, g, b = c, 0, x end
    return (r + m) * 255, (g + m) * 255, (b + m) * 255
end
local GOTHIC_FAMILIES = { -- field, center of its hues, half width, least saturation
    { "accent", 352, 24, 0.28 }, { "accent3", 40, 18, 0.28 }, { "accent2", 140, 45, 0.15 }, { "bg", 305, 30, 0.12 } }
local function recolorer(t)
    local own, list = Theme.byStyle(t.style), {}
    for _, f in ipairs(others()[t.style] and others()[t.style].families or GOTHIC_FAMILIES) do
        if own and t[f[1]] ~= own[f[1]] then
            local h, s, v = hsv(Theme.rgb(t[f[1]]))
            local _, s0, v0 = hsv(Theme.rgb(f[5] or own[f[1]]))
            list[#list + 1] = { f = f, h = h, ks = math.min(1.6, s / math.max(0.05, s0)), dv = (v - v0) * (f[1] == "bg" and 0.7 or 0.55) }
        end
    end
    if #list == 0 then return nil end
    local memo = {}
    return function(r, g, b)
        local key = r * 65536 + g * 256 + b
        local m = memo[key]
        if not m then
            local h, s, v = hsv(r, g, b)
            local nr, ng, nb = r, g, b
            for _, e in ipairs(list) do
                local far = math.abs((h - e.f[2] + 180) % 360 - 180)
                local w = math.min(1, math.max(0, (e.f[3] - far) / 6)) * math.min(1, math.max(0, (s - e.f[4]) / 0.08))
                if w > 0 then
                    local r2, g2, b2 = rgb(e.h, math.min(1, s * e.ks), math.max(0, math.min(1, v + e.dv)))
                    nr, ng, nb = nr + (r2 - r) * w, ng + (g2 - g) * w, nb + (b2 - b) * w
                end
            end
            local function q(x) return math.max(0, math.min(255, math.floor(x + 0.5))) end
            m = { q(nr), q(ng), q(nb) }
            memo[key] = m
        end
        return m
    end
end
-- mupdf hands out red and blue the other way round on some screens
local function swapped()
    local ok, M = pcall(require, "ffi/mupdf")
    return ok and type(M) == "table" and rawget(M, "bgr") == true
end
local function recolor(bb, map)
    local n = bb:getType() == BB.TYPE_BBRGB32 and 4 or bb:getType() == BB.TYPE_BBRGB24 and 3 or nil
    if not n then return end -- gray screens have no colors to change
    local w, h, sw = bb:getWidth(), bb:getHeight(), swapped()
    local data = ffi.cast("uint8_t*", bb.data)
    local ir, ib = sw and 2 or 0, sw and 0 or 2
    local lr, lg, lb, m = -1, -1, -1, nil
    for y = 0, h - 1 do
        local p = data + y * tonumber(bb.stride)
        for _ = 1, w do
            local a = n == 4 and p[3] or 255
            if a > 0 then
                local r, g, b = p[ir], p[1], p[ib]
                if a < 255 then
                    r, g, b = math.min(255, math.floor(r * 255 / a)), math.min(255, math.floor(g * 255 / a)), math.min(255, math.floor(b * 255 / a))
                end
                if r ~= lr or g ~= lg or b ~= lb then m = map(r, g, b); lr, lg, lb = r, g, b end
                if a < 255 then p[ir], p[1], p[ib] = m[1] * a / 255, m[2] * a / 255, m[3] * a / 255
                else p[ir], p[1], p[ib] = m[1], m[2], m[3] end
            end
            p = p + n
        end
    end
end

-- ---------------------------------------------------------------- the art
-- One layer at the page's size. Blitting it needs premultiplied alpha, which is what mupdf gives.
local function layer(name, k, map, style)
    local RenderImage = require("ui/renderimage")
    local img = RenderImage:renderImageFile(Theme.root(style or "gothic") .. "/scenes/" .. (style or "gothic") .. "/" .. name .. ".png", false)
    if not img then error("missing picture " .. name) end
    if k ~= 1 then
        img = RenderImage:scaleBlitBuffer(img, math.max(1, math.floor(img:getWidth() * k + 0.5)), math.max(1, math.floor(img:getHeight() * k + 0.5)), true)
    end
    if map then recolor(img, map) end
    return img
end
local CANDLES = { { 948, 962 }, { 1068, 990 }, { 1172, 948 } }

-- What the picture has to show right now.
local function state()
    local s, b = Data.summary, Data.current()
    local on, extra, quote, flip = shown()
    local st = { on = on, extra = extra, quote = quote, flip = flip, book = on.current and b or nil }
    if st.book then
        st.read = Data.progress(b)
        local left = 1 - st.read
        st.wine = left <= 0 and 0 or math.max(1, math.floor(left * 20 + 0.5))
    elseif on.current then st.wine = 0 end
    if on.day_goal then
        local g = s.day_goal
        st.goal, st.got = g, g.unit == "pages" and s.today_pages or s.today_minutes
        st.met = st.got >= g.n
        st.candles = {}
        for i = 1, 3 do
            local f = math.max(0, math.min(1, st.got / g.n * 3 - (i - 1)))
            st.candles[i] = f <= 0 and "off" or string.format("%02d", math.floor(f * 10 + 0.0001))
        end
    end
    return st
end

local function art(app, c, st)
    local w, h = app.body.dimen.w, app.body.dimen.h
    local t, k = c.theme, w / ART_W
    local key = { w, h, c.bb:getType(), t.accent, t.accent2, t.accent3, t.bg, t.wallpaper or "", t.wallpaper_fade, st.wine or "-", st.met and "met" or "", st.candles and table.concat(st.candles, ",") or "-" }
    for i, v in ipairs(key) do key[i] = tostring(v) end
    key = table.concat(key, "|")
    local a = app.scene
    if a and a.key == key then return a end
    Scene.free(app, "scene")
    a = { key = key }
    app.scene = a
    local map = recolorer(t)
    local low = h - PAGE_H * k -- the sill's own zero
    local function put(name, x, y)
        local img = layer(name, k, map)
        x, y = math.floor(x * k + 0.5), math.floor(y + 0.5)
        local ox, oy = math.max(0, -x), math.max(0, -y)
        local iw, ih = math.min(img:getWidth() - ox, w - x - ox), math.min(img:getHeight() - oy, h - y - oy)
        if iw > 0 and ih > 0 then
            if name == "back" then c.bb:blitFrom(img, x + ox, y + oy, ox, oy, iw, ih)
            else c.bb:pmulalphablitFrom(img, x + ox, y + oy, ox, oy, iw, ih) end
        end
        img:free()
    end
    -- behind the window: the night, or the reader's own wallpaper
    if t.wallpaper then require("ms_screen").wallpaper(app, c)
    else
        c:rect(0, 0, w, h, t.bg)
        put("back", 0, low - ART_UP * k)
        put("moon", 700, 80 * k)
        put("castle", 0, low - ART_UP * k)
        if t.wallpaper_fade > 0 then
            if Theme.lum(t.bg) > 128 then c.bb:lightenRect(0, 0, w, h, t.wallpaper_fade / 100)
            else c.bb:darkenRect(0, 0, w, h, t.wallpaper_fade / 100) end
        end
    end
    if st.met then put("magic", 180, math.max(low + 110 * k, 145 * k)) end
    put("front", 0, low - ART_UP * k)
    if st.wine then put(string.format("glass%02d", st.wine), 600, low + 680 * k) end
    for i, stage in ipairs(st.candles or {}) do
        local at = CANDLES[i]
        put("candle" .. stage, at[1] - 125, low + (at[2] - 465) * k)
    end
    a.bb = BB.new(w, h, c.bb:getType())
    a.bb:blitFrom(c.bb, 0, 0, 0, 0, w, h)
    a.roses = layer("roses", k, map)
    a.fresh = true
    return a
end
function Scene.free(app, slot)
    if not slot then Scene.free(app, "scene"); Scene.free(app, "inner") return end
    local a = app[slot]
    if a then
        if a.bb then a.bb:free() end
        if a.roses then a.roses:free() end
        for _, s in pairs(a.sprites or {}) do s:free() end
    end
    app[slot] = nil
end

-- ---------------------------------------------------------------- words
local function voice(t) -- the scene's own lettering, unless the reader chose a font
    local o = Theme.copy(t)
    o.title_font = o.title_font or "bundled:Cinzel-Medium.ttf"
    o.font = o.font or "bundled:CormorantGaramond-SemiBoldItalic.ttf"
    o.font_scale = math.min(115, o.font_scale) -- the words have fixed places here
    return o
end
local Pen = { ox = 0, oy = 0 }
Pen.__index = Pen
-- px: letter size on the 1264 page. Text is set on a baseline and shrinks to fit w.
-- c.fix takes back the size factor of the scene's own fonts, so that px means the same for all.
function Pen:size(px, o)
    local fix = self.c.fix and self.c.fix[o and o.title and "title" or "text"] or 1
    return px * fix * self.k / Screen:scaleBySize(1000) * 1000
end
function Pen:put(str, x, base, px, o)
    o = o or {}
    local c, k = self.c, self.k
    local size = self:size(px, o)
    local w = o.w and o.w * k
    if w and not o.keep then
        for _ = 1, 8 do
            local tw = c:measure(str, size, o)
            if tw <= w or size <= self:size(px * 0.6, o) then break end
            size = math.max(self:size(px * 0.6, o), size * math.max(0.8, w / tw * 0.99))
        end
    end
    local d = { size = size, bold = o.bold, title = o.title, color = o.color, w = w }
    local tw, th = c:measure(str, size, d)
    if w then tw = math.min(tw, math.floor(w)) end
    x = self.ox + x * k
    if o.align == "center" then x = x - tw / 2 elseif o.align == "right" then x = x - tw end
    local y = self.oy + base * k - c:ascent(size, d)
    if o.edge then
        d.color = o.edge
        local e = math.max(1, (o.reach or 6) * k)
        for i = 0, 15 do
            local a = i / 16 * 2 * math.pi
            c:text(str, x + e * math.cos(a), y + e * math.sin(a), d)
        end
        d.color = o.color
    end
    c:text(str, x, y, d)
    return tw / k, th / k
end
-- Biggest size at which a title breaks into few enough whole lines.
function Pen:title(str, x, base, w, sizes, max_lines, o)
    local c, lines, px = self.c, nil, nil
    for _, p in ipairs(sizes) do
        px = p
        local size, cur, whole = self:size(p, o), "", true
        lines = {}
        for word in str:gmatch("%S+") do
            if c:measure(word, size, o) > w * self.k then whole = false end
            local try = cur == "" and word or cur .. " " .. word
            if cur == "" or c:measure(try, size, o) <= w * self.k then cur = try else lines[#lines + 1] = cur; cur = word end
        end
        if cur ~= "" then lines[#lines + 1] = cur end
        if p < (o.long_at or 60) and o.long then max_lines = o.long end
        if whole and #lines <= max_lines then o.keep = true; break end
    end
    if #lines > max_lines then o.keep = true; lines = c:wrap(str, self:size(px, o), w * self.k, max_lines, o) end
    for i, l in ipairs(lines) do
        local q = Theme.copy(o)
        q.w = w
        self:put(l, x, base + (i - 1) * px * (o.lead or 1.08), px, q)
    end
    return base + (#lines - 1) * px * (o.lead or 1.08), px
end

local WORDS = { [5] = "Five", [10] = "Ten", [15] = "Fifteen", [20] = "Twenty", [25] = "Twenty-five", [30] = "Thirty", [40] = "Forty", [45] = "Forty-five", [50] = "Fifty", [60] = "Sixty", [90] = "Ninety", [100] = "One hundred" }
local function glass(read, about)
    if about <= 0 then return "The last drop" end
    if read <= 0.08 then return "A full glass" end
    if read < 0.4 then return "Plenty left to pour" end
    if read <= 0.6 then return "Half a glass left" end
    if read < 0.88 then return "A few sips left" end
    return "Down to the last sip"
end
local function units(n, unit) return n .. (unit == "pages" and (n == 1 and " page" or " pages") or n == 1 and " minute" or " minutes") end

function Scene.clock(app, c)
    if c.redraw_clock then return c.redraw_clock() end
    local p = setmetatable({ c = c.pen, k = app.body.dimen.w / ART_W }, Pen)
    local now, t = os.time(), c.theme
    local edge = t.wallpaper and "#1B0A14" or nil -- readable over any picture
    p:put(datetime.secondsToHour(now, G_reader_settings:isTrue("twelve_hour_clock")), 632, 92, 58, { title = true, bold = true, color = t.text, align = "center", w = 330, edge = edge, reach = 4 })
    p:put(os.date("%A, %B ", now) .. tonumber(os.date("%d", now)), 632, 132, 33, { bold = true, color = t.gold, align = "center", w = 330, edge = edge, reach = 3 })
end

Scene.kit = { Pen = Pen, WORDS = WORDS, layer = layer, recolorer = recolorer, state = state }
function Scene.draw(app, c)
    local st = state()
    if c.theme.style ~= "gothic" then return require("ms_scene_draw").draw(app, c, st, Scene) end
    local own = Theme.byStyle(c.theme.style)
    local t = c.theme
    local a = art(app, c, st)
    local w, h = app.body.dimen.w, app.body.dimen.h
    local k = w / ART_W
    if not a.fresh then c.bb:blitFrom(a.bb, 0, 0, 0, 0, w, h) end
    a.fresh = nil
    c.pen = Canvas.new(c.bb, voice(t))
    local p = setmetatable({ c = c.pen, k = k }, Pen)
    local low = h / k - PAGE_H -- add to a sill coordinate to get a page coordinate
    local ink, gold, night = t.text, t.gold, "#1B0A14"
    if t.bg ~= own.bg then night = Theme.mix(t.bg, Theme.lum(t.bg) > 128 and "#FFFFFF" or "#000000", 0.25) end
    local soft = Theme.mix(t.accent, Theme.lum(t.text) > 128 and "#FFFFFF" or "#000000", 0.35)
    local function px(v) return math.floor(v * k + 0.5) end
    local function zone(x, y, zw, zh, tap, hold) c:zone(x * k, y * k, zw * k, zh * k, tap, hold) end

    -- the book, with the roses in front of it
    if st.book then
        local b = st.book
        local bx, by, bw, bh = 150, 726 + low, 320, 476
        c.bb:darkenRect(px(bx + 10), px(by + 12), px(bw + 4), px(bh), 0.45)
        Shelf.cover(c, b, px(bx), px(by), px(bw), px(bh), { tap = false, progress = false, badge = false })
        c:border(px(bx), px(by), px(bw), px(bh), math.max(1, px(3)), 0, night)
        zone(100, 700 + low, 750, 640, function() app:openBook(b) end, function() app:bookOptions(b) end)
    end
    c.bb:pmulalphablitFrom(a.roses, 0, px(1030 + low), 0, 0, math.min(w, a.roses:getWidth()), math.min(a.roses:getHeight(), h - px(1030 + low)))

    -- the clock keeps a clean copy of what's behind it
    if st.on.clock then
        app:keepClock(px(462), px(30), px(340), px(118))
        Scene.clock(app, c)
    end

    -- the title, or praise once today's goal is met
    local top = 726 + low
    local edge = { edge = night, title = true, bold = true, color = ink }
    if st.met and Scene.line() then
        local base = math.min(430, top - 128)
        local said = "“" .. Scene.line() .. "”"
        local o = Theme.copy(edge)
        o.align, o.reach = "center", 7
        local one = c.pen:measure(said, p:size(92), o) <= 900 * k
        p:title(said, 632, one and base or base - 84, 900, one and { 128, 116, 104, 92 } or { 92, 82, 72, 62 }, one and 1 or 2, o)
        p:put((WORDS[st.goal.n] or tostring(st.goal.n)) .. (st.goal.unit == "pages" and " pages" or " minutes") .. ". All three candles burned.", 632, base + 70, 44,
            { bold = true, color = Theme.mix(gold, "#FFFFFF", 0.35), edge = night, reach = 5, align = "center", w = 860 })
        zone(180, base - 200, 900, 290, function() app:editDayGoal() end)
    elseif st.on.current then
        local b = st.book
        local o = Theme.copy(edge)
        o.reach, o.long = 4, 3
        if b then
            local last = p:title(b.title, 322, 268, 440, { 80, 74, 68, 62, 56, 50, 45 }, 2, o)
            if b.authors[1] then
                p:put(b.authors[1], 326, last + 56, 45, { bold = true, color = gold, edge = night, reach = 3, w = 430 })
            end
            zone(310, 180, 450, last - 100, function() app:openBook(b) end, function() app:bookOptions(b) end)
        else
            local last = p:title("Which one tonight?", 322, 268, 440, { 74, 68, 62 }, 2, o)
            p:put("No book open yet", 326, last + 56, 45, { bold = true, color = gold, edge = night, reach = 3, w = 430 })
        end
    end

    -- under the sill
    local y, lines = 1432 + low, {}
    local room = (st.on.next_read or st.quote) and 690 or 1140
    if st.book then
        local b = st.book
        lines[1] = { glass(st.read, 1 - st.read), 48, true, ink }
        if b.pages and b.pages > 0 then
            local s = "page " .. math.max(1, math.floor(st.read * b.pages + 0.5)) .. " of " .. b.pages
            if (b.pages_read or 0) >= 10 and b.time > 0 and st.read < 1 then
                s = s .. ", about " .. require("ms_widgets").duration(b.time / b.pages_read * (1 - st.read) * b.pages) .. " to savor"
            end
            lines[2] = { s, 36, false, ink }
        else lines[2] = { math.floor(st.read * 100 + 0.5) .. "% read", 36, false, ink } end
    elseif st.on.current then
        lines[1] = { "An empty glass", 48, true, ink }
        lines[2] = { "Open a book to have it filled", 36, false, ink }
    end
    local sum, facts = Data.summary, {}
    local g = st.goal
    if g then facts[1] = st.got .. " of " .. units(g.n, g.unit) end
    if st.on.today_time and not (g and g.unit ~= "pages") then facts[#facts + 1] = units(sum.today_minutes, "minutes") end
    if st.on.today_pages and not (g and g.unit == "pages") then facts[#facts + 1] = units(sum.today_pages, "pages") end
    if #facts > 0 then lines[#lines + 1] = { table.concat(facts, ", ") .. " today", 36, false, gold, true } end
    if g and not st.met then lines[#lines + 1] = { st.got == 0 and "The candles are waiting to be lit." or "Don’t keep me waiting.", 36, false, soft, true } end
    if #lines == 4 then y = y - 8 end
    for i, l in ipairs(lines) do
        p:put(l[1], l[3] and 60 or 62, y, l[2], { title = l[3], bold = l[3] or l[5], color = l[4], w = room })
        y = y + (i == 1 and l[3] and 43 or 42)
    end
    if g then zone(850, 540 + low, 414, 740, function() app:editDayGoal() end); zone(40, 1380 + low, room, 190, function() app:editDayGoal() end) end

    if st.on.next_read then Scene.nextRead(app, c, p, low, soft, night, own) elseif st.quote then Scene.quote(app, c, p, low, soft, night, own) end
    if st.flip then Scene.flip(app, c, p, st, 1206, 1380 + low, t.accent3, night) end
    Scene.controls(app, c, p, st, night)
    Scene.tabs(app, c, p, low, night, own)
end

-- The curtains' own cloth, unless the reader picked a widget color.
function Scene.velvet(t, own, cloth)
    if t.card ~= own.card then return t.card end
    if t.accent == own.accent then return cloth end
    return Theme.mix(t.accent, Theme.lum(t.text) > 128 and "#000000" or "#FFFFFF", 0.6)
end

-- A line from a book, as large as its place allows. o: x, y (top), w, h, max and min size, color,
-- quiet (the source), title/face/bold, align = "center" or "right", small (size of the source).
function Scene.note(pen, app, o)
    local Critter = require("ms_critter")
    local style = { title = o.title, face = o.face, bold = o.bold }
    local small = o.small or 29
    local room = o.h - small * 1.35
    local function wide(str, px) return pen:width(str, px, style) end
    local function wrap(str, px)
        local lines, cur = {}, ""
        for word in str:gmatch("%S+") do
            local try = cur == "" and word or cur .. " " .. word
            if cur ~= "" and wide(try, px) > o.w then lines[#lines + 1] = cur; cur = word else cur = try end
        end
        lines[#lines + 1] = cur
        for _, l in ipairs(lines) do if wide(l, px) > o.w then return end end
        return lines
    end
    local lead = o.lead or 1.14
    local q, lines, px, ahead
    -- the first quote from here on that has room
    for i = 0, 40 do
        q, ahead = Critter.quote(i), i
        px = o.max
        repeat
            local l = wrap("“" .. q[1] .. "”", px)
            if l and #l * px * lead <= room then lines = l else px = px - 2 end
        until lines or px < o.min
        if lines then break end
    end
    if not lines then -- only long ones: as much as fits
        q, ahead, px = Critter.quote(), 0, o.min
        local all = wrap("“" .. q[1] .. "”", px) or { "“" .. q[1] }
        lines = {}
        for i = 1, math.max(1, math.floor(room / (px * lead))) do lines[i] = all[i] end
        if all[#lines + 1] then lines[#lines] = lines[#lines]:gsub("[%p%s]*%S*$", "") .. "…”" end
    end
    local x = o.align == "center" and o.x + o.w / 2 or o.align == "right" and o.x + o.w or o.x
    local tall = #lines * px * lead + small * 1.35
    local y = o.y + (o.h - tall) / 2 + px * 0.86
    for i, l in ipairs(lines) do pen:put(l, x, y + (i - 1) * px * lead, px, { title = o.title, face = o.face, bold = o.bold, color = o.color, align = o.align, w = o.w + 4 }) end
    local from = q[2]
    if pen:width(from, small, { face = o.from_face }) > o.w then from = from:gsub("^.-, ", "") end -- the book alone
    pen:put(from, x, y + #lines * px * lead - px * 0.86 + small * 1.1, small, { face = o.from_face, color = o.quiet, align = o.align, w = o.w })
    return function() Critter.nextQuote(app, ahead + 1) end
end

-- The round button between the quote and the next read. pen draws in page coordinates.
function Scene.flip(app, c, pen, st, x, y, fill, ink)
    local function at(px, py) return (pen.ox or 0) + px * pen.k, (pen.oy or 0) + py * pen.k end
    local k = pen.k
    local function dot(px, py, r, color) local dx, dy = at(px - r, py - r); c:rrect(dx, dy, 2 * r * k, 2 * r * k, r * k, color) end
    local function line(pts, lw) local o = {}; for i, v in ipairs(pts) do o[i] = { at(x + v[1], y + v[2]) } end; c:stroke(o, false, math.max(2, lw * k), ink) end
    dot(x, y, 33, ink); dot(x, y, 30, fill)
    if st.quote then -- to the book
        line({ { -16, -10 }, { 0, -5 }, { 16, -10 }, { 16, 9 }, { 0, 14 }, { -16, 9 }, { -16, -10 } }, 4); line({ { 0, -5 }, { 0, 14 } }, 4)
    else -- to the quote
        for _, dx in ipairs({ -9, 9 }) do dot(x + dx, y + 5, 6.5, ink); line({ { dx - 5, 4 }, { dx - 3, -7 }, { dx + 5, -13 } }, 4.5) end
    end
    local zx, zy = at(x - 46, y - 46)
    c:zone(zx, zy, 92 * k, 92 * k, function() Store.set("home_spot", st.quote and "next" or "quote"); app:refresh() end)
end

-- Dark Romance: a line on a card like the invitation's.
function Scene.quote(app, c, p, low, soft, night, own)
    local t, k = c.theme, p.k
    local x, y, w, h = 776, 1376 + low, 432, 168
    local function px(v) return math.floor(v * k + 0.5) end
    local r = px(math.min(24, t.radius))
    if t.card_style ~= "clear" then
        if t.card_style == "filled" then c:rrect(px(x), px(y), px(w), px(h), r, Scene.velvet(t, own, "#5E1428")) end
        if t.frame ~= "none" then c:border(px(x + 8), px(y + 8), px(w - 16), px(h - 16), math.max(1, px(3)), math.max(0, r - px(8)), t.accent3) end
    end
    local tap = Scene.note({ width = function(_, str, size, o) return (c.pen:measure(str, p:size(size, o), o)) / k end, put = function(_, ...) return p:put(...) end }, app,
        { x = x + 24, y = y + 14, w = w - 48, h = h - 26, max = 40, min = 28, small = 26, lead = 1.02, align = "center", bold = true, color = t.text, quiet = soft })
    c:zone(x * k, y * k, w * k, h * k, tap)
end

-- An invitation to the next book, or up to three of them.
function Scene.nextRead(app, c, p, low, soft, night, own)
    local t, k = c.theme, p.k
    local n = Store.get("next_count", 1)
    local list, total = Core.recommend(Data.books, Store.get("next_offset", 0), n)
    local x, y, w, h = 776, 1376 + low, 432, 168
    local function px(v) return math.floor(v * k + 0.5) end
    local fill = Scene.velvet(t, own, "#5E1428")
    local r = px(math.min(24, t.radius))
    if t.card_style ~= "clear" then
        if t.card_style == "filled" then c:rrect(px(x), px(y), px(w), px(h), r, fill) end
        if t.frame ~= "none" then c:border(px(x + 8), px(y + 8), px(w - 16), px(h - 16), math.max(1, px(3)), math.max(0, r - px(8)), t.accent3) end
    end
    local function zone(zx, zy, zw, zh, tap, hold) c:zone(zx * k, zy * k, zw * k, zh * k, tap, hold) end
    if total == 0 then
        p:put("Your next obsession", x + 24, y + 60, 33, { bold = true, color = soft, w = 384 })
        p:put("No unread books here yet", x + 24, y + 108, 33, { color = t.text, w = 384 })
        return
    end
    local more = total > n
    if #list == 1 then
        local b = list[1].book
        local cw, ch, tx = 89, 130, x + 130
        Shelf.cover(c, b, px(x + 22), px(y + 19), px(cw), px(ch), { tap = false })
        zone(x, y, w, h, function() app:openBook(b) end, function() app:bookOptions(b) end)
        p:put("Your next obsession", tx, y + 46, 33, { bold = true, color = soft, w = 284 })
        local last = p:title(b.title, tx, y + 82, 284, { 31, 28, 25 }, 2, { title = true, bold = true, color = t.text })
        if last < y + 90 then p:put(list[1].reason, tx, y + 113, 28, { color = t.text, w = 284 }) end
        if more then
            local tw = p:put("tempt me again", tx, y + 147, 30, { bold = true, color = t.gold, w = 284 })
            c:rect(px(tx), px(y + 152), tw * k, math.max(1, px(2)), t.gold)
            zone(tx - 6, y + 118, 306, 60, function() app:another(n) end)
        end
        return
    end
    p:put("Your next obsessions", x + 24, y + 44, 33, { bold = true, color = soft, w = 384 })
    for i, e in ipairs(list) do
        local cx = x + 24 + (i - 1) * 78
        Shelf.cover(c, e.book, px(cx), px(y + 54), px(66), px(98), { tap = false })
        zone(cx - 4, y + 50, 76, 110, function() app:openBook(e.book) end, function() app:bookOptions(e.book) end)
    end
    if more then
        local tx = x + 24 + #list * 78 + 4
        local tw = p:put("tempt me again", tx, y + 112, 30, { bold = true, color = t.gold, w = x + w - 18 - tx })
        c:rect(px(tx), px(y + 118), tw * k, math.max(1, px(2)), t.gold)
        zone(tx - 6, y + 60, x + w - tx, 100, function() app:another(n) end)
    end
end

function Scene.controls(app, c, p, st, night)
    local t, k = c.theme, p.k
    local fill, ink = t.btn or night, t.btn and Theme.resolve(t, "btn_text") or t.btn_text or t.text
    local function round(x, y, r, pts, tap)
        c:rrect((x - r) * k, (y - r) * k, 2 * r * k, 2 * r * k, r * k, t.accent3)
        local q = r - 4
        c:rrect((x - q) * k, (y - q) * k, 2 * q * k, 2 * q * k, q * k, fill)
        for _, s in ipairs(pts) do
            local o = {}
            for i, v in ipairs(s) do o[i] = { (x + v[1]) * k, (y + v[2]) * k } end
            c:stroke(o, false, 5.5 * k, ink)
        end
        c:zone((x - r - 24) * k, (y - r - 24) * k, (2 * r + 48) * k, (2 * r + 48) * k, tap)
    end
    if not app.embedded then
        local arrow = Store.get("menu_arrow", true)
        if arrow then round(58, 58, 38, { { { -16, -6 }, { 0, 7 }, { 16, -6 } } }, function() app:showMenu() end) end
        if not app.home then round(1206, 58, 38, { { { -11, -11 }, { 11, 11 } }, { { 11, -11 }, { -11, 11 } } }, function() app:onAskClose() end) end
        local ok, battery = pcall(function() return require("device"):getPowerDevice():getCapacity() end)
        if ok and tonumber(battery) then
            p:put(battery .. "%", arrow and 112 or 40, 70, 34, { bold = true, color = t.text, edge = night, reach = 3, w = 110 })
        end
    end
    if st.extra then
        round(1206, 170, 38, { { { -5, -13 }, { 8, 0 }, { -5, 13 } } }, function() app:onNextPage() end)
    end
end

function Scene.tabs(app, c, p, low, night, own)
    local t, k = c.theme, p.k
    local y, h = 1576 + low, 104
    local fill = Scene.velvet(t, own, "#6E1428")
    c:rect(0, y * k, app.body.dimen.w, h * k + 2, fill)
    c:rect(0, (y - 3) * k, app.body.dimen.w, 6 * k, t.accent3)
    local tw = ART_W / #Store.TABS
    for i, tab in ipairs(Store.TABS) do
        local cx, on = (i - 0.5) * tw, app.tab == tab[1]
        if on then
            c:rrect((cx - 112) * k, (y + 18) * k, 224 * k, 72 * k, 36 * k, t.accent3)
            c:rrect((cx - 108) * k, (y + 22) * k, 216 * k, 64 * k, 32 * k, t.btn or night)
        end
        p:put(tab[2], cx, y + 66, 33, { title = true, bold = true, color = on and t.btn and Theme.resolve(t, "btn_text") or t.text, align = "center", w = on and 196 or 236 })
        c:zone((i - 1) * tw * k, y * k, tw * k, h * k, function() app:go(tab[1]) end)
    end
end

-- Draws the picture, or reports that the page should show widgets instead.
function Scene.render(app, c)
    local ok, err = xpcall(function() Scene.draw(app, c) end, debug.traceback)
    if ok then return true end
    logger.err("MoodyShelf: picture home:", err)
    Scene.broken = true
    Scene.free(app, "scene")
    c.zones = {}
    return false
end

return Scene
