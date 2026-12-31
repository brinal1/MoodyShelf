--[[ Dashboard cards. Each has height(c, w) and draw(c, x, y, w, h). ]]
local Core = require("ms_core")
local Data = require("ms_data")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")
local Emblem = require("ms_emblem")
local datetime = require("datetime")
local Canvas = require("ms_canvas")
local S = Canvas.S

local W = {}
local PAD = 12
local WIDE = S(330) -- cards narrower than this use their compact form
W.slim = false      -- shorter lists, for the same reason
W.dense = false     -- smaller covers, when a tab has to fit on one screen

local function lh(c, size, o) return select(2, c:measure("Ag", size, o)) end
local function titleH(c) return lh(c, 15, { title = true }) + S(6) end

local function dot(c, x, y, r, hex) c:rrect(x - r, y - r, 2 * r, 2 * r, r, hex) end
-- Paper held by a thumbtack in each corner, its corners curling up under them.
W.TACKS = { "#FF3E8F", "#FFDD1F", "#35C46A", "#12B5E6" }
function W.tack(c, x, y, r, color)
    dot(c, x + r * 0.35, y + r * 0.45, r, Theme.mix(c.theme.card, "#000000", 0.3))
    dot(c, x, y, r, "#1B1020"); dot(c, x, y, r * 0.8, Theme.mix(color, "#000000", 0.3))
    dot(c, x - r * 0.06, y - r * 0.1, r * 0.58, color); dot(c, x - r * 0.24, y - r * 0.3, r * 0.18, "#FFFFFF")
end
function W.tacked(c, x, y, w, h, filled)
    local t = c.theme
    local small = h < S(230) and not t.roomy -- a card is packed closer than a menu
    local f = small and S(8) or S(13)
    local folds = { { x, y, 1, 1, f * 0.8 }, { x + w, y, -1, 1, f }, { x, y + h, 1, -1, f }, { x + w, y + h, -1, -1, f * 1.2 } }
    local function sheet(d) -- the paper without its corners
        local a, b, e, g = folds[1][5], folds[2][5], folds[3][5], folds[4][5]
        return { { x + a, y + d }, { x + w - b, y + d }, { x + w - d, y + b }, { x + w - d, y + h - g }, { x + w - g, y + h - d }, { x + e, y + h - d }, { x + d, y + h - e }, { x + d, y + a } }
    end
    if filled then c:poly(sheet(0), t.card) end
    c:stroke(sheet(S(0.75)), true, S(1.5), t.border)
    local back = Theme.mix(t.card, t.border, 0.16)
    for i, q in ipairs(folds) do
        local px, py, sx, sy, n = q[1], q[2], q[3], q[4], q[5]
        local flap = { { px, py + sy * n }, { px + sx * n * 0.5, py + sy * n * 1.02 }, { px + sx * n * 0.98, py + sy * n * 0.94 }, { px + sx * n * 1.02, py + sy * n * 0.5 }, { px + sx * n, py } }
        if filled then c:poly(flap, back) end
        c:stroke(flap, true, S(1.3), t.border)
        W.tack(c, px + sx * n * (small and 0.62 or 1.12), py + sy * n * (small and 0.62 or 1.12), S(small and 3.4 or 5), W.TACKS[i])
    end
end
function W.frame(c, x, y, w, h)
    local t = c.theme
    local r, f = S(t.radius), t.frame
    local filled, lined = t.card_style == "filled", t.card_style ~= "clear" and f ~= "none"
    if f == "scallop" and lined and filled then -- lace edge
        local rr = S(5)
        for pass = 1, 2 do
            local q, col = pass == 1 and rr or rr - S(1), pass == 1 and t.border or t.card
            local nx, ny = math.floor((w - 2 * r) / (2 * rr)), math.floor((h - 2 * r) / (2 * rr))
            for i = 0, nx do local px = x + r + (w - 2 * r) * i / nx; dot(c, px, y + S(1), q, col); dot(c, px, y + h - S(1), q, col) end
            for i = 0, ny do local py = y + r + (h - 2 * r) * i / ny; dot(c, x + S(1), py, q, col); dot(c, x + w - S(1), py, q, col) end
        end
        c:rrect(x, y, w, h, r, t.card)
        c:border(x + S(3), y + S(3), w - S(6), h - S(6), S(1), math.max(0, r - S(3)), Theme.mix(t.card, t.border, 0.6))
        return
    end
    if f == "tacks" and lined then return W.tacked(c, x, y, w, h, filled) end
    if filled then c:rrect(x, y, w, h, r, t.card) end
    if not lined then return end
    if f == "scallop" then f = "single" end
    c:border(x, y, w, h, S((f == "double" or f == "studs") and 2 or 1), r, t.border)
    if f == "double" or f == "studs" then c:border(x + S(4), y + S(4), w - S(8), h - S(8), 1, math.max(0, r - S(4)), t.border) end
    if f == "studs" then
        for _, px in ipairs({ x + S(4), x + w - S(4) }) do
            for _, py in ipairs({ y + S(4), y + h - S(4) }) do
                for _, z in ipairs({ { S(7), t.border }, { S(4), t.accent3 } }) do
                    c:poly({ { px, py - z[1] }, { px + z[1], py }, { px, py + z[1] }, { px - z[1], py } }, z[2])
                end
            end
        end
    elseif f == "stitched" then
        local d, i = S(6), S(4)
        for px = x + r, x + w - r - d, 2 * d do c:rect(px, y + i, d, S(1), t.border); c:rect(px, y + h - i - S(1), d, S(1), t.border) end
        for py = y + r, y + h - r - d, 2 * d do c:rect(x + i, py, S(1), d, t.border); c:rect(x + w - i - S(1), py, S(1), d, t.border) end
    elseif f == "corners" then
        local i, L = S(4), S(13)
        c:border(x + i, y + i, w - 2 * i, h - 2 * i, 1, 0, Theme.mix(t.card, t.border, 0.6))
        for _, sx in ipairs({ 1, -1 }) do
            for _, sy in ipairs({ 1, -1 }) do
                local px, py = sx > 0 and x or x + w, sy > 0 and y or y + h
                local p = {}
                for k = 0, 8 do local a = k / 8 * math.pi / 2; p[#p + 1] = { px + sx * L * math.cos(a), py + sy * L * math.sin(a) } end
                c:stroke(p, false, S(1.5), t.border)
                dot(c, px + sx * L * 0.42, py + sy * L * 0.42, S(2), t.accent)
            end
        end
    end
end
local function card(c, x, y, w, h, title, right, tap)
    W.frame(c, x, y, w, h)
    local p = S(PAD)
    if tap then c:zone(x, y, w, h, tap) end
    local rw = 0
    if right then rw = c:text(right, x + p, y + p + S(3), { size = 11, color = c.theme.muted, align = "right", w = w - 2 * p }) + S(6) end
    c:text(title, x + p, y + p, { size = 15, title = true, bold = true, color = Theme.resolve(c.theme, "heading"), w = w - 2 * p - rw })
    return x + p, y + p + titleH(c), w - 2 * p
end
local function shell(c, body) return 2 * S(PAD) + titleH(c) + body end

local function bar(c, x, y, w, h, frac, color)
    local r = math.floor(h / 2)
    c:rrect(x, y, w, h, r, Theme.mix(c.theme.card, c.theme.border, 0.28))
    if frac > 0 then c:rrect(x, y, math.max(h, w * math.min(1, frac)), h, r, color) end
end
local function duration(secs)
    local h = math.floor(secs / 3600)
    if h >= 1 then return h .. "h " .. math.floor(secs % 3600 / 60) .. "m" end
    return math.floor(secs / 60) .. "m"
end
W.duration = duration

-- The styles' own progress bars. Each draws the whole bar twice: faint, then in color up to the mark.
local function rnd(i, n) return Core.hash("f" .. i) % n end
local FILL = {}
function FILL.flames(c, x, y, w, h, on)
    local t = c.theme
    local by, bh = y + h - S(9), S(9)
    c:rrect(x, by, w, bh, math.floor(bh / 2), on and "#D9531E" or Theme.mix(t.card, t.border, 0.3))
    if not on then return end
    local step = S(9)
    for pass = 1, 3 do
        local col, k = ({ t.accent, "#E8741F", "#F9C74A" })[pass], ({ 1, 0.68, 0.36 })[pass]
        for i = 0, math.floor(w / step) do
            local fx, fh = x + i * step, (S(9) + S(rnd(i, 10))) * k
            local lean = (rnd(i + 50, 7) - 3) * S(1)
            c:poly({ { fx - step * 0.62, by + S(3) }, { fx - step * 0.3, by - fh * 0.45 }, { fx + lean, by - fh }, { fx + step * 0.35, by - fh * 0.4 }, { fx + step * 0.62, by + S(3) } }, col)
        end
    end
    c:rect(x + S(3), by + S(3), w - S(6), S(3), "#F9C74A")
end
function FILL.lace(c, x, y, w, h, on)
    local t = c.theme
    local by, bh, step = y + h / 2 - S(4), S(6), S(7)
    local col = on and t.accent or Theme.mix(t.card, t.border, 0.35)
    for px = x + step / 2, x + w - step / 2 + 1, step do
        dot(c, px, by + bh, S(3.5), col)
        dot(c, px, by + bh + S(1), S(1.5), t.card)
    end
    c:rrect(x, by, w, bh, S(3), col)
    for px = x + step, x + w - step, step do dot(c, px, by + bh / 2, S(1), on and "#FFFFFF" or t.card) end
end
function FILL.stars(c, x, y, w, h, on)
    local t = c.theme
    local by, bh = y + h / 2 - S(6), S(12)
    c:rrect(x, by, w, bh, S(6), on and t.accent2 or Theme.mix(t.card, t.border, 0.3))
    local i = 0
    for px = x + S(10), x + w - S(8), S(15) do
        i = i + 1
        c:star(px, by + S(3) + rnd(i, 4) * S(2), i % 3 == 0 and S(5) or S(3.5), on and "#FBE9B8" or Theme.mix(t.card, t.border, 0.55))
    end
end
function FILL.books(c, x, y, w, h, on)
    local t = c.theme
    local base, px, i = y + h - S(3), x, 0
    while px < x + w - S(4) do
        i = i + 1
        local bw = math.min(S(7) + S(rnd(i, 6)), x + w - px)
        local bh = h - S(5) - S(rnd(i + 90, 8))
        if on then
            local col = t.spines[rnd(i + 7, #t.spines) + 1]
            c:rect(px, base - bh, bw, bh, col)
            local band = Theme.lum(col) > 140 and Theme.mix(col, "#000000", 0.4) or t.accent
            c:rect(px, base - bh + S(3), bw, S(1), band); c:rect(px, base - S(5), bw, S(1), band)
        else c:border(px, base - bh, bw, bh, S(1), 0, Theme.mix(t.card, t.border, 0.5)) end
        px = px + bw + S(1)
    end
    c:rect(x, base, w, S(3), t.border)
end
local function stem(c, x, y, w, h, on, thorns)
    local t = c.theme
    local col = on and t.accent2 or Theme.mix(t.card, t.border, 0.45)
    local p, cy = {}, y + h / 2
    local function at(px) return cy + S(3) * math.sin((px - x) / S(17)) end
    for px = x, x + w, S(5) do p[#p + 1] = { px, at(px) } end
    c:stroke(p, false, S(on and 3 or 2), col)
    local i = 0
    for px = x + S(8), x + w - S(6), S(12) do
        i = i + 1
        local s, py = i % 2 == 0 and 1 or -1, at(px)
        if thorns and i % 3 ~= 0 then
            c:poly({ { px - S(3), py }, { px + S(4), py + s * S(8) }, { px + S(3), py } }, col)
        else
            c:poly({ { px, py }, { px + S(3), py + s * S(8) }, { px + S(11), py + s * S(10) }, { px + S(9), py + s * S(4) } }, col)
        end
        if on and i % 4 == 2 then
            if thorns then dot(c, px + S(1), py - s * S(5), S(4), t.accent); dot(c, px + S(1), py - s * S(5), S(1.5), Theme.mix(t.accent, "#000000", 0.4))
            else
                for a = 0, 4 do dot(c, px + S(3.4) * math.cos(a * 1.257), py - s * S(6) + S(3.4) * math.sin(a * 1.257), S(2.6), ({ t.accent3, "#E9A0A0", "#B79AD0" })[i % 3 + 1]) end
                dot(c, px, py - s * S(6), S(2), t.card)
            end
        end
    end
end
function FILL.vine(c, x, y, w, h, on) stem(c, x, y, w, h, on, false) end
function FILL.thorns(c, x, y, w, h, on) stem(c, x, y, w, h, on, true) end
function FILL.gilded(c, x, y, w, h, on)
    local t = c.theme
    local cy, i = y + h / 2, 0
    local line, bead = on and t.accent3 or Theme.mix(t.card, t.border, 0.4), on and t.accent or Theme.mix(t.card, t.border, 0.4)
    c:rrect(x, cy - S(3), w, S(6), S(3), Theme.mix(t.card, on and t.accent3 or t.border, on and 0.55 or 0.18))
    c:border(x, cy - S(3), w, S(6), S(1), S(3), line)
    for px = x + S(6), x + w - S(4), S(8) do
        i = i + 1
        local r = S(i % 2 == 0 and 1.5 or 3)
        c:poly({ { px, cy - r }, { px + r, cy }, { px, cy + r }, { px - r, cy } }, bead)
    end
end

-- Progress in the style's own look: "style" (flames, vines, books...), "ribbon" (symbol rides the bar), "symbols" (a row fills up) or "plain".
function W.trackerH(c) return S(({ style = c.tight and 25 or 28, ribbon = 22, symbols = 24, plain = 12 })[c.theme.bar]) end
function W.tracker(c, x, y, w, frac, color)
    local t, h = c.theme, W.trackerH(c)
    frac = math.max(0, math.min(1, frac))
    local cy = y + h / 2
    local track = Theme.mix(t.card, t.border, 0.28)
    if t.bar == "style" then
        local draw = FILL[t.filler]
        local rider = t.filler ~= "books"
        local r = S(13)
        local edge = rider and x + r + (w - 2 * r) * frac or x + w * frac
        draw(c, x, y, w, h, false)
        if frac > 0 then
            c.clip = { x, edge }
            draw(c, x, y, w, h, true)
            c.clip = nil
        end
        if rider then
            local own = t.filler == "flames"
            if not own then dot(c, edge, cy, r, t.card) end
            c:emblem(edge, own and cy - S(3) or cy, own and S(17) or r * 0.88, { mascot = t.filler ~= "stars", color = own and t.text or color, light = own and "#F9C74A" or nil, detail = t.card })
        end
        return h
    end
    if t.bar == "symbols" then
        local r = S(9.5)
        local n = math.max(5, math.min(10, math.floor(w / S(25))))
        local step = (w - 2 * r) / (n - 1)
        for i = 0, n - 1 do
            local cx = x + r + i * step
            local part = math.max(0, math.min(1, frac * n - i))
            if part < 1 then c:emblem(cx, cy, r, { filled = false, bg = t.card, line = Theme.mix(t.card, color, 0.6) }) end
            if part > 0 then
                c.clip = { cx - r * 1.1, cx - r * 1.1 + 2.2 * r * part }
                c:emblem(cx, cy, r, { color = color, detail = t.card })
                c.clip = nil
            end
        end
        return h
    end
    local bh = S(9)
    if t.bar == "plain" then bar(c, x, cy - bh / 2, w, bh, frac, color); return h end
    c:rrect(x, cy - bh / 2, w, bh, math.floor(bh / 2), track)
    local r = S(11)
    local tip = x + r + (w - 2 * r) * frac
    c:rrect(x, cy - bh / 2, math.max(bh, tip - x), bh, math.floor(bh / 2), color)
    c:rrect(tip - r, cy - r, 2 * r, 2 * r, r, t.card)
    c:emblem(tip, cy, r * 0.86, { color = color, detail = t.card })
    return h
end
local PERIOD
PERIOD = { all = "All time", year = "This year", month = "This month" }
W.PERIOD = PERIOD

-- ---------------------------------------------------------------- home
local function flourish(c, cx, y, half, color) -- line, dot, line
    local gap = S(8)
    c:rect(cx - half, y, half - gap, S(1), color)
    c:rect(cx + gap, y, half - gap, S(1), color)
    local r = S(3)
    c:poly({ { cx, y - r }, { cx + r, y }, { cx, y + r }, { cx - r, y } }, color)
end
local CLOCK = 38
W.clock = {
    height = function(c) return lh(c, CLOCK, { title = true }) + lh(c, 14, { title = true }) + S(c.tight and 14 or 20) end,
    draw = function(c, x, y, w, h)
        local t = c.theme
        W.frame(c, x, y, w, h)
        local now = os.time()
        local time = datetime.secondsToHour(now, G_reader_settings:isTrue("twelve_hour_clock"))
        local date = os.date("%A, %B ", now) .. tonumber(os.date("%d", now))
        local cx, cy = x + w / 2, y + S(5)
        local wide = w > WIDE
        local size = wide and CLOCK or 28
        local tw, th = c:measure(time, size, { title = true, bold = true })
        c:text(time, x, cy, { size = size, title = true, bold = true, align = "center", w = w })
        local r, ey = S(wide and 14 or 9), cy + th / 2
        for _, side in ipairs({ -1, 1 }) do
            local ex = cx + side * (tw / 2 + S(16) + r)
            c:emblem(ex, ey, t.mascot == t.emblem and r or r * 1.25, { mascot = true, flip = side > 0, color = t.accent, detail = t.card })
            if wide then
                c:emblem(ex + side * (r + S(15)), ey, S(7), { color = t.accent3, detail = t.card })
                local x1, x2 = ex + side * (r + S(28)), side < 0 and x + S(24) or x + w - S(24)
                if (x2 - x1) * side > S(10) then c:rect(math.min(x1, x2), ey, math.abs(x2 - x1), S(1), t.border) end
            end
        end
        cy = cy + lh(c, CLOCK, { title = true })
        c:text(date, x, cy, { size = wide and 14 or 12, title = true, color = t.muted, align = "center", w = w })
        flourish(c, cx, y + h - S(10), math.min(w / 3, S(110)), t.border)
        c.clock = { x = x, y = y, w = w, h = h }
    end,
}
W.current = {
    height = function(c, w) return 2 * S(PAD) + (Data.current() and S(c.tight and 104 or 124) or 3 * lh(c, 14)) end,
    draw = function(c, x, y, w, h)
        local t, b = c.theme, Data.current()
        W.frame(c, x, y, w, h)
        local ix, iy, iw = x + S(PAD), y + S(PAD), w - 2 * S(PAD)
        c:text(b and b.status == "finished" and "Finished" or "Reading now", b and ix + math.floor((h - 2 * S(PAD)) * 0.66) + S(10) or ix, iy, { size = 11, color = t.accent, bold = true, w = iw - S(94) })
        if not b then
            c:paragraph("No book on the go. Pick one from your next reads.", ix, iy + lh(c, 13), iw, 2, { size = 14, color = t.muted })
            return
        end
        local ch = h - 2 * S(PAD)
        local cw = math.floor(ch * 0.66)
        c:zone(x, y, w, h, function() c.app:openBook(b) end, function() c.app:bookOptions(b) end)
        Shelf.cover(c, b, ix, iy, cw, ch, { progress = false })
        local tx = ix + cw + S(10)
        local tw = ix + iw - tx
        local cy = iy + lh(c, 11) + S(1)
        cy = cy + c:paragraph(b.title, tx, cy, tw, w > WIDE and 1 or 2, { size = 17, title = true, bold = true })
        if b.authors[1] and w > WIDE then c:text(b.authors[1], tx, cy, { size = 12, color = t.muted, w = tw }) end
        local pct = Data.progress(b)
        local by = y + h - S(PAD) - W.trackerH(c) - lh(c, 12) - S(1)
        W.tracker(c, tx, by, tw, pct, t.accent)
        by = by + W.trackerH(c) + S(1)
        local pw = c:text(math.floor(pct * 100 + 0.5) .. "%", tx, by, { size = 12, bold = true })
        local note
        if b.pages and b.pages > 0 then
            note = "page " .. math.max(1, math.floor(pct * b.pages + 0.5)) .. " of " .. b.pages
            if pct < 1 and (b.pages_read or 0) >= 10 and b.time > 0 and w > WIDE then
                note = note .. "  ·  about " .. duration(b.time / b.pages_read * (1 - pct) * b.pages) .. " left"
            end
            c:text(note, tx, by, { size = 12, color = t.muted, align = "right", w = tw })
        end
    end,
}
local function bigNumber(title, value, unit, note)
    return {
        height = function(c) return 2 * S(PAD) - S(4) + lh(c, 12) + lh(c, 24, { title = true }) end,
        draw = function(c, x, y, w, h)
            local t, ix, iy, iw = c.theme, x + S(PAD), y + S(PAD) - S(2), w - 2 * S(PAD)
            W.frame(c, x, y, w, h)
            c:text(title, ix, iy, { size = 12, color = t.accent, bold = true, w = iw })
            iy = iy + lh(c, 12)
            local v = value()
            local nw = c:text(v, ix, iy, { size = 24, title = true, bold = true })
            local u = unit(v)
            c:text(u, ix + nw + S(5), iy + lh(c, 24, { title = true }) - lh(c, 13) - S(4), { size = 13, color = t.muted, w = iw - nw - S(5) - S(26) })
            c:emblem(x + w - S(PAD) - S(12), y + h / 2, S(12), { color = Theme.mix(t.card, t.accent, 0.45), color2 = Theme.mix(t.card, t.accent2, 0.45), detail = t.card })
        end,
    }
end
W.today_time = bigNumber("Read today", function()
    local m = Data.summary.today_minutes
    return m < 60 and tostring(m) or duration(m * 60)
end, function(v) return v:find("h") and "" or v == "1" and "minute" or "minutes" end)
W.today_pages = bigNumber("Pages today", function() return tostring(Data.summary.today_pages) end, function(v) return v == "1" and "page" or "pages" end)

W.day_goal = {
    height = function(c) return 2 * S(PAD) + lh(c, 13) + S(4) + W.trackerH(c) end,
    draw = function(c, x, y, w, h)
        local s, t = Data.summary, c.theme
        W.frame(c, x, y, w, h)
        local ix, iy, iw = x + S(PAD), y + S(PAD), w - 2 * S(PAD)
        local g = s.day_goal
        local got = g.unit == "pages" and s.today_pages or s.today_minutes
        local done = got >= g.n
        local rw = c:text(got .. " / " .. g.n .. (g.unit == "pages" and " pages" or " min"), ix, iy, { size = 12, align = "right", w = iw, color = t.muted })
        c:text(done and ("Goal met! You earned today's " .. Emblem.noun(t.emblem, 1)) or "Today's goal", ix, iy, { size = 13, bold = true, color = t.accent, w = iw - rw - S(8) })
        W.tracker(c, ix, iy + lh(c, 13) + S(4), iw, got / g.n, done and t.gold or t.accent)
        c:zone(x, y, w, h, function() c.app:editDayGoal() end)
    end,
}

-- ---------------------------------------------------------------- rewards
-- A day's symbol: outline (not read), one color (read), another (goal met).
local function daySymbol(c, d, cx, cy, r, bg)
    local t = c.theme
    if d.read then
        local col = d.gold and t.gold or t.earned
        c:emblem(cx, cy, r, { color = col, line = Theme.mix(col, Theme.lum(t.card) > 128 and "#000000" or t.card, 0.45) })
    else c:emblem(cx, cy, r, { filled = false, bg = bg or t.card, line = Theme.mix(t.card, t.earned, d.future and 0.42 or 0.7) }) end
end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
W.week_rewards = {
    height = function(c, w) return shell(c, lh(c, 13) + S(w > WIDE and 62 or 36) + lh(c, 17) + lh(c, 11)) end,
    draw = function(c, x, y, w, h)
        local t, week = c.theme, Data.summary.rewards.weeks[1]
        local ix, iy, iw = card(c, x, y, w, h, "This week", plural(week.pages, "page", "pages") .. "  ·  " .. duration(week.minutes * 60), function() c.app:editDayGoal() end)
        local cw = iw / 7
        local rh = S(w > WIDE and 62 or 36)
        local r = math.min(cw * 0.36, rh * 0.36)
        local sy = iy + lh(c, 13) + rh / 2
        for i, d in ipairs(week.days) do
            local cx = ix + (i - 0.5) * cw
            c:text(d.label, ix + (i - 1) * cw, iy, { size = 13, bold = d.today, color = d.today and t.accent or t.muted, align = "center", w = cw })
            if d.today then
                local R = r * 1.32
                c:rrect(cx - R, sy - R, 2 * R, 2 * R, R, Theme.mix(t.card, t.accent, 0.2))
            end
            daySymbol(c, d, cx, sy, r, d.today and Theme.mix(t.card, t.accent, 0.2))
        end
        local by = iy + lh(c, 13) + rh
        local n = math.max(1, week.elapsed)
        for i, v in ipairs({ plural(math.floor(week.pages / n + 0.5), "page", "pages"), duration(week.minutes / n * 60) }) do
            local bx = ix + (i - 1) * iw / 2
            c:text(v, bx, by, { size = 17, title = true, bold = true, color = t.accent, w = iw / 2 })
            c:text("a day on average", bx, by + lh(c, 17), { size = 11, color = t.muted, w = iw / 2 })
        end
    end,
}
local ROW = 31
local function weeksShown() return W.slim and 3 or 5 end
W.rewards = {
    height = function(c) return shell(c, lh(c, 11) + weeksShown() * S(ROW) + S(4) + lh(c, 12)) end,
    draw = function(c, x, y, w, h)
        local t, R = c.theme, Data.summary.rewards
        local wide = w > WIDE
        local ix, iy, iw = card(c, x, y, w, h, "Rewards", wide and ("Weekly prize: read " .. R.need .. (R.need == 1 and " day" or " days")) or nil, function() c.app:editDayGoal() end)
        local left, right = S(wide and 74 or 0), S(wide and 64 or 34)
        local cw = (iw - left - right) / 7
        for i, d in ipairs(R.weeks[1].days) do
            c:text(d.label, ix + left + (i - 1) * cw, iy, { size = 11, color = t.muted, align = "center", w = cw })
        end
        c:text("Prize", ix + iw - right, iy, { size = 11, color = t.muted, align = "center", w = right })
        iy = iy + lh(c, 11)
        for k = 1, math.min(weeksShown(), #R.weeks) do
            local week = R.weeks[k]
            local cy = iy + (k - 0.5) * S(ROW)
            local bg = k == 1 and Theme.mix(t.card, t.accent, 0.1) or t.card
            if k == 1 then c:rrect(ix - S(4), iy, iw + S(8), S(ROW), S(6), bg) end
            if wide then
                local dy, dm, dd = week.days[1].date:match("(%d+)-(%d+)-(%d+)")
                local label = k == 1 and "This week" or os.date("%b ", os.time{ year = dy, month = dm, day = dd, hour = 12 }) .. tonumber(dd)
                c:text(label, ix, cy - lh(c, 12) / 2, { size = 12, bold = k == 1, w = left - S(4) })
            end
            for i, d in ipairs(week.days) do daySymbol(c, d, ix + left + (i - 0.5) * cw, cy, S(10), bg) end
            local px = ix + iw - right / 2
            if week.prize then
                local r = S(13)
                c:rrect(px - r, cy - r, 2 * r, 2 * r, r, t.gold)
                c:border(px - r + S(2), cy - r + S(2), 2 * r - S(4), 2 * r - S(4), 1, r, t.card)
                c:emblem(px, cy, S(8), { mascot = true, color = t.card, color2 = Theme.mix(t.card, t.gold, 0.35), light = t.gold, detail = t.gold })
            else
                c:text(week.read .. "/" .. R.need, px - right / 2, cy - lh(c, 12) / 2, { size = 12, color = t.muted, align = "center", w = right })
            end
        end
        iy = iy + weeksShown() * S(ROW) + S(4)
        c:text(plural(R.earned, Emblem.noun(t.emblem, 1), Emblem.noun(t.emblem, 2)) .. " earned  ·  " .. plural(R.gold, "goal met", "goals met") .. "  ·  " .. plural(R.prizes, "prize", "prizes"),
            ix, iy, { size = 12, bold = true, color = t.accent, align = "center", w = iw })
    end,
}
W.badges = {
    height = function(c, w) return shell(c, (w > WIDE and 2 or 4) * (S(50) + lh(c, 11) + lh(c, 10) + S(6))) end,
    draw = function(c, x, y, w, h)
        local t, list = c.theme, Data.summary.badges
        local n = 0
        for _, b in ipairs(list) do if b.got > 0 then n = n + 1 end end
        local ix, iy, iw = card(c, x, y, w, h, "Badges", n .. " of " .. #list)
        local cols = w > WIDE and 4 or 2
        local cw, rh = iw / cols, S(50) + lh(c, 11) + lh(c, 10) + S(6)
        for i, b in ipairs(list) do
            local bx, by = ix + (i - 1) % cols * cw, iy + math.floor((i - 1) / cols) * rh
            local cx, cy, r = bx + cw / 2, by + S(24), S(23)
            local on = b.got > 0
            if on then
                c:rrect(cx - r, cy - r, 2 * r, 2 * r, r, t.accent)
                c:border(cx - r + S(3), cy - r + S(3), 2 * r - S(6), 2 * r - S(6), S(1), r, Theme.on(t.accent))
                local txt = tostring(b.got)
                c:text(txt, cx - r, cy - lh(c, #txt > 2 and 13 or 17, { title = true }) / 2, { size = #txt > 2 and 13 or 17, title = true, bold = true, color = Theme.on(t.accent), align = "center", w = 2 * r })
                c:emblem(cx + r * 0.78, cy + r * 0.72, S(8), { color = t.gold, line = t.card })
            else
                c:border(cx - r, cy - r, 2 * r, 2 * r, S(1), r, Theme.mix(t.card, t.border, 0.6))
                c:emblem(cx, cy, S(11), { filled = false, line = Theme.mix(t.card, t.border, 0.6) })
            end
            c:text(b.name, bx, by + S(50), { size = 11, bold = on, align = "center", w = cw - S(4) })
            c:text(b.next and (b.value .. " / " .. b.next .. " " .. b.unit) or (b.value .. " " .. b.unit), bx, by + S(50) + lh(c, 11), { size = 10, color = t.muted, align = "center", w = cw - S(4) })
        end
    end,
}

-- ---------------------------------------------------------------- the month
local function theMonth(c) return Data.month(c.app and c.app.month or 0) end
local function monthArrows(c, x, y, w, h)
    if not (c.app and c.app.turnMonth) then return end
    local m, t = theMonth(c), c.theme
    local r = S(12)
    for _, s in ipairs({ -1, 1 }) do
        local cx, cy = s < 0 and x + S(PAD) + r or x + w - S(PAD) - r, y + S(PAD) + r - S(2)
        local live = s < 0 or m.offset < 0
        c:border(cx - r, cy - r, 2 * r, 2 * r, S(1), r, live and t.accent or Theme.mix(t.card, t.border, 0.35))
        c:stroke({ { cx - s * S(3), cy - S(5) }, { cx + s * S(3), cy }, { cx - s * S(3), cy + S(5) } }, false, S(2), live and t.accent or Theme.mix(t.card, t.border, 0.35))
        if live then c:zone(cx - 2 * r, cy - r - S(8), 4 * r, 2 * r + S(16), function() c.app:turnMonth(s) end) end
    end
end
local function monthTitle(m, now) return m.title .. (m.year ~= tonumber(os.date("%Y")) and " " .. m.year or "") end
W.month_stats = {
    height = function(c, w) return 2 * S(PAD) + lh(c, 18, { title = true }) + S(4) + (w > WIDE and 1 or 2) * (lh(c, 20, { title = true }) + lh(c, 11)) end,
    draw = function(c, x, y, w, h)
        local t, m = c.theme, theMonth(c)
        W.frame(c, x, y, w, h)
        local ix, iy, iw = x + S(PAD), y + S(PAD), w - 2 * S(PAD)
        c:text(monthTitle(m), ix + S(30), iy, { size = 18, title = true, bold = true, color = Theme.resolve(t, "heading"), align = "center", w = iw - S(60) })
        monthArrows(c, x, y, w, h)
        iy = iy + lh(c, 18, { title = true }) + S(4)
        local cols = w > WIDE and 4 or 2
        local cw, rh = iw / cols, lh(c, 20, { title = true }) + lh(c, 11)
        for i, v in ipairs({ { m.finished, "finished" }, { m.read, m.read == 1 and "book read" or "books read" }, { m.pages, "pages" }, { duration(m.secs), "reading" } }) do
            local cx, cy = ix + (i - 1) % cols * cw, iy + math.floor((i - 1) / cols) * rh
            c:text(v[1], cx, cy, { size = 20, title = true, bold = true, align = "center", w = cw })
            c:text(v[2], cx, cy + lh(c, 20, { title = true }), { size = 11, color = t.muted, align = "center", w = cw })
            if i > 1 and (i - 1) % cols > 0 then c:rect(cx, cy + S(6), 1, rh - S(12), t.border) end
        end
    end,
}
-- How tall a week can be so that the whole month fits under the numbers.
local function weekH(c, w, n)
    if c.cal_room then -- share the screen with the tab's other cards
        local room = c.cal_room - shell(c, lh(c, 11))
        return math.floor(math.max(S(50), math.min(S(98), room / n, (w - 2 * S(PAD)) / 7 * 1.4)))
    end
    local room = (c.room or S(620)) - W.month_stats.height(c, w) - S(8) - shell(c, lh(c, 11)) - S(4)
    return math.floor(math.max(S(40), math.min(S(98), room / n, (w - 2 * S(PAD)) / 7 * 1.4)))
end
W.calendar = {
    height = function(c, w) local n = #theMonth(c).weeks; return shell(c, lh(c, 11) + n * weekH(c, w, n)) end,
    draw = function(c, x, y, w, h)
        local t, m = c.theme, theMonth(c)
        local ix, iy, iw = card(c, x, y, w, h, "Reading calendar", m.days_read .. (m.days_read == 1 and " day" or " days") .. " of reading")
        local cw, rh = iw / 7, weekH(c, w, #m.weeks)
        for i, l in ipairs(m.labels) do c:text(l, ix + (i - 1) * cw, iy, { size = 11, bold = true, color = t.muted, align = "center", w = cw }) end
        iy = iy + lh(c, 11)
        local g = S(2)
        for r, week in ipairs(m.weeks) do
            for i, d in ipairs(week) do
                if d.n then
                    local bx, by = math.floor(ix + (i - 1) * cw + g), math.floor(iy + (r - 1) * rh + g)
                    local bw, bh = math.floor(cw - 2 * g), rh - 2 * g
                    local n = #d.books
                    c:rrect(bx, by, bw, bh, S(4), d.today and Theme.mix(t.card, t.accent, 0.22) or Theme.mix(t.card, t.border, d.future and 0.05 or 0.13))
                    if n > 0 then
                        local ch = bh - S(4)
                        local cwid = math.floor(math.min(ch * 0.66, bw - S(n > 1 and 10 or 4)))
                        ch = math.floor(math.min(ch, cwid * 1.52))
                        local cx, cy = bx + math.floor((bw - cwid) / 2), by + math.floor((bh - ch) / 2)
                        if n > 1 then -- a second book peeks out behind
                            Shelf.cover(c, d.books[2].book, cx + S(5), cy, cwid, ch, { tap = false, progress = false, badge = false })
                            cx = cx - S(4)
                        end
                        Shelf.cover(c, d.books[1].book, cx, cy, cwid, ch, { tap = false, progress = false, badge = false })
                        if n > 2 then
                            local tw = c:measure("+" .. n - 2, 9, { bold = true }) + S(6)
                            c:rrect(bx + bw - tw, by, tw, S(14), S(5), t.accent)
                            c:text("+" .. n - 2, bx + bw - tw, by, { size = 9, bold = true, color = Theme.on(t.accent), align = "center", w = tw })
                        end
                        if d.finished then
                            local q = S(9)
                            dot(c, bx + bw - q, by + bh - q, q, t.card)
                            dot(c, bx + bw - q, by + bh - q, q - S(1), t.gold)
                            c:emblem(bx + bw - q, by + bh - q, S(6), { color = t.card, color2 = t.card, detail = t.gold })
                        end
                        if c.app and c.app.showDay then c:zone(bx, by, bw, bh, function() c.app:showDay(d) end) end
                    end
                    local num = tostring(d.n)
                    local nw, nh = c:measure(num, 10, { bold = true })
                    if n > 0 then c:rrect(bx, by, nw + S(7), nh + S(1), S(4), t.card) end
                    c:text(num, bx + S(3), by, { size = 10, bold = true, color = d.today and t.accent or d.future and Theme.mix(t.card, t.muted, 0.7) or t.text })
                end
            end
        end
    end,
}
W.month_books = {
    height = function(c, w)
        local _, ch, gap, n = W.coverSize(w)
        local rows = math.max(1, math.min(W.dense and 2 or 3, math.ceil(#theMonth(c).books / n)))
        return shell(c, #theMonth(c).books == 0 and lh(c, 13) or rows * (ch + lh(c, 11) + gap) - gap)
    end,
    draw = function(c, x, y, w, h)
        local t, list = c.theme, theMonth(c).books
        local max = (W.dense and 2 or 3) * select(4, W.coverSize(w))
        local ix, iy, iw = card(c, x, y, w, h, "Books in " .. theMonth(c).title, #list > 0 and (#list > max and max .. " of " or "") .. #list .. (#list == 1 and " book" or " books") or nil)
        if #list == 0 then c:text("Nothing read this month yet.", ix, iy, { size = 13, color = t.muted, w = iw }); return end
        local cw, ch, gap, n = W.coverSize(w)
        for i = 1, math.min(#list, max) do
            local e = list[i]
            local cx, cy = ix + (i - 1) % n * (cw + gap), iy + math.floor((i - 1) / n) * (ch + lh(c, 11) + gap)
            Shelf.cover(c, e.book, cx, cy, cw, ch)
            c:text(e.finished and "Finished" or e.secs >= 60 and duration(e.secs) or "Read", cx, cy + ch, { size = 11, bold = e.finished, color = e.finished and t.accent or t.muted, align = "center", w = cw })
        end
    end,
}

-- ---------------------------------------------------------------- profile
local function nice(date)
    local y, m, d = date:match("(%d+)-(%d+)-(%d+)")
    return os.date("%b ", os.time{ year = y, month = m, day = d, hour = 12 }) .. tonumber(d)
end
-- How the reader has changed, if they have.
local function change()
    local p = Data.summary.profile
    if p.before then return "Since " .. nice(p.since) .. ". Before that, you were " .. p.before.title .. "." end
    if p.shift then return "Lately you've moved from " .. p.shift.from .. " toward " .. p.shift.to .. "." end
end
W.changeLine = change
W.profile = {
    height = function(c, w)
        local p, iw = Data.summary.profile, w - 2 * S(PAD) - S(8)
        local n = #c:wrap(table.concat(p.lines, " "), 13, iw, 5)
        return 2 * S(PAD) + S(4) + lh(c, 11) + lh(c, 25, { title = true }) + S(4) + n * lh(c, 13) + S(4) + (change() and S(6) + #c:wrap(change(), 11, iw, 2) * lh(c, 11) or 0)
    end,
    draw = function(c, x, y, w, h)
        local p, t = Data.summary.profile, c.theme
        W.frame(c, x, y, w, h)
        local px, iw = x + S(PAD) + S(4), w - 2 * S(PAD) - S(8)
        local cy = y + S(PAD) + S(2)
        c:text("Your reader profile", px, cy, { size = 11, color = t.muted, align = "center", w = iw })
        cy = cy + lh(c, 11)
        local size = 25
        while size > 15 and c:measure(p.title, size, { title = true, bold = true }) > iw do size = size - 1 end
        c:text(p.title, px, cy, { size = size, title = true, bold = true, color = Theme.resolve(t, "heading"), align = "center", w = iw })
        cy = cy + lh(c, 25, { title = true }) + S(4)
        for _, side in ipairs({ x + S(30), x + w - S(30) }) do c:emblem(side, y + S(32), S(15), { mascot = true, flip = side > x + w / 2, detail = t.card }) end
        cy = cy + c:paragraph(table.concat(p.lines, " "), px, cy, iw, 5, { size = 13, align = "center" })
        if change() then c:paragraph(change(), px, cy + S(6), iw, 2, { size = 11, color = t.muted, align = "center" }) end
        c:zone(x, y, w, h, function() c.app:showProfile() end)
    end,
}

-- ---------------------------------------------------------------- goals
local function goalRows()
    local s, rows = Data.summary, {}
    local g = s.goal
    if g.books then rows[#rows + 1] = { "Books", s.finished_month, g.books } end
    if g.pages then rows[#rows + 1] = { "Pages", s.month_pages, g.pages } end
    if g.minutes then rows[#rows + 1] = { "Minutes", s.month_minutes, g.minutes } end
    return rows
end
W.month_goals = {
    height = function(c) return shell(c, math.max(2, #goalRows()) * (lh(c, 12) + S(17))) end,
    draw = function(c, x, y, w, h)
        local ix, iy, iw = card(c, x, y, w, h, os.date("%B") .. " goals", nil, function() c.app:editGoals() end)
        local rows = goalRows()
        if #rows == 0 then
            c:paragraph("Tap to set a goal for books, pages or minutes.", ix, iy, iw, 3, { size = 13, color = c.theme.muted })
            return
        end
        local colors = { c.theme.accent, c.theme.accent2, c.theme.accent3 }
        for i, r in ipairs(rows) do
            local done = r[2] >= r[3]
            c:text(r[1], ix, iy, { size = 12 })
            c:text(r[2] .. " / " .. r[3] .. (done and " done!" or ""), ix, iy, { size = 12, align = "right", w = iw, bold = done })
            bar(c, ix, iy + lh(c, 12) + S(2), iw, S(8), r[2] / r[3], colors[i])
            iy = iy + lh(c, 12) + S(17)
        end
    end,
}
W.year_goal = {
    height = function(c) return shell(c, S(74)) end,
    draw = function(c, x, y, w, h)
        local s, t = Data.summary, c.theme
        local ix, iy, iw = card(c, x, y, w, h, os.date("%Y") .. " goal", nil, function() c.app:editGoals() end)
        local r = S(35)
        local cx, cy = ix + r, iy + r + S(1)
        c:arc(cx, cy, r, S(9), 0, 1, Theme.mix(t.card, t.border, 0.28))
        local goal = s.year_goal
        if goal then c:arc(cx, cy, r, S(9), 0, math.min(1, s.finished_year / goal), t.accent) end
        c:text(s.finished_year, cx - r, cy - lh(c, 20, { title = true }) / 2, { size = 20, title = true, bold = true, align = "center", w = 2 * r })
        local tx = ix + 2 * r + S(10)
        c:paragraph(goal and ("of " .. goal .. " books" .. (s.finished_year >= goal and ". You did it!" or "")) or "Tap to set a yearly goal.",
            tx, cy - lh(c, 13), ix + iw - tx, 3, { size = 13 })
    end,
}
W.streak = {
    height = function(c) return shell(c, lh(c, 32, { title = true }) + lh(c, 12) + S(4)) end,
    draw = function(c, x, y, w, h)
        local s = Data.summary
        local ix, iy, iw = card(c, x, y, w, h, "Streak")
        local tw = c:text(s.streak, ix, iy, { size = 32, title = true, bold = true })
        c:text(s.streak == 1 and "day" or "days", ix + tw + S(6), iy + lh(c, 32, { title = true }) * 0.52, { size = 13, color = c.theme.muted, w = iw - tw - S(6) })
        c:text("Best " .. s.best_streak .. "  ·  Today " .. s.today_minutes .. "m", ix, iy + lh(c, 32, { title = true }), { size = 12, color = c.theme.muted, w = iw })
    end,
}
W.totals = {
    height = function(c) return shell(c, 4 * (lh(c, 13) + S(3))) end,
    draw = function(c, x, y, w, h)
        local s = Data.summary
        local ix, iy, iw = card(c, x, y, w, h, "Totals", PERIOD[s.period], function() c.app:cyclePeriod() end)
        for _, r in ipairs({ { "Books read", s.finished }, { "Pages", s.total_pages }, { "Time", duration(s.total_time) },
            { "Average rating", s.avg_rating and string.format("%.1f", s.avg_rating) or "–" } }) do
            local vw = c:text(r[2], ix, iy, { size = 13, bold = true, align = "right", w = iw })
            c:text(r[1], ix, iy, { size = 13, color = c.theme.muted, w = iw - vw - S(6) })
            iy = iy + lh(c, 13) + S(3)
        end
    end,
}

-- ---------------------------------------------------------------- rankings
local function rankColors(c)
    local t = c.theme or c
    return { t.accent, t.accent2, t.accent3, Theme.mix(t.accent, t.card, 0.45), Theme.mix(t.accent2, t.card, 0.45) }
end
W.rankColors = rankColors
local function rankNote() return Data.summary.from_reading and "Reading now" or PERIOD[Data.summary.period] end
W.genres = {
    height = function(c) return shell(c, math.max(S(W.slim and 70 or 100), (W.slim and 4 or 5) * (lh(c, 13) + S(3)))) end,
    draw = function(c, x, y, w, h)
        local ix, iy, iw = card(c, x, y, w, h, "Most-read genres", w > WIDE and rankNote() or nil, function() c.app:showGenres() end)
        local list, total = Data.summary.genres, 0
        if #list == 0 then c:paragraph("Your genres appear once you finish a book with genre tags.", ix, iy, iw, 4, { size = 13, color = c.theme.muted }); return end
        for i = 1, math.min(W.slim and 4 or 5, #list) do total = total + list[i].n end
        local r = w > WIDE and S(48) or S(34)
        local colors, a = rankColors(c), 0
        for i = 1, math.min(W.slim and 4 or 5, #list) do
            local f = list[i].n / total
            c:arc(ix + r, iy + r, r, r * 0.42, a, a + f, colors[i])
            a = a + f
        end
        local lx = ix + 2 * r + S(12)
        for i = 1, math.min(W.slim and 4 or 5, #list) do
            c:rrect(lx, iy + S(4), S(9), S(9), S(2), colors[i])
            local n = c:text(list[i].n, lx, iy, { size = 13, bold = true, align = "right", w = ix + iw - lx })
            c:text(list[i].name, lx + S(14), iy, { size = 13, w = ix + iw - lx - S(18) - n })
            iy = iy + lh(c, 13) + S(3)
        end
    end,
}
local function ranking(title, key, count, empty, pct)
    return {
        height = function(c) return shell(c, (W.slim and count - 1 or count) * (lh(c, 12) + S(11))) end,
        draw = function(c, x, y, w, h)
            local ix, iy, iw = card(c, x, y, w, h, title, w > WIDE and rankNote() or nil, function() c.app:cyclePeriod() end)
            local list = Data.summary[key]
            if #list == 0 then c:paragraph(empty, ix, iy, iw, 5, { size = 13, color = c.theme.muted }); return end
            local colors, sum = rankColors(c), 0
            for _, e in ipairs(list) do sum = sum + e.n end
            for i = 1, math.min(W.slim and count - 1 or count, #list) do
                local v = pct and (math.floor(100 * list[i].n / sum + 0.5) .. "%") or list[i].n
                local n = c:text(v, ix, iy, { size = 12, bold = true, align = "right", w = iw })
                c:text(list[i].name, ix, iy, { size = 12, w = iw - n - S(6) })
                bar(c, ix, iy + lh(c, 12) + S(1), iw, S(5), list[i].n / list[1].n, colors[i])
                iy = iy + lh(c, 12) + S(11)
            end
        end,
    }
end
W.authors = ranking("Top authors", "authors", 4, "Your most-read authors will appear here.")
W.moods = ranking("Reading style", "moods", 4, "Dark, cozy, whimsical? Finish a book to find out.", true)

W.week = {
    height = function(c) return shell(c, S(72) + lh(c, 11)) end,
    draw = function(c, x, y, w, h)
        local s = Data.summary
        local total, max = 0, 1
        for _, d in ipairs(s.week) do total = total + d.minutes; max = math.max(max, d.minutes) end
        local ix, iy, iw = card(c, x, y, w, h, "This week", duration(total * 60))
        local bw = iw / 7
        for i, d in ipairs(s.week) do
            local bh = d.minutes > 0 and math.max(S(3), S(66) * d.minutes / max) or S(1)
            c:rrect(ix + (i - 1) * bw + bw * 0.2, iy + S(68) - bh, bw * 0.6, bh, S(3), i == 7 and c.theme.accent or c.theme.accent2)
            c:text(d.label, ix + (i - 1) * bw, iy + S(70), { size = 11, color = c.theme.muted, align = "center", w = bw })
        end
    end,
}

-- ---------------------------------------------------------------- books
local function perRow(w)
    if W.dense then return w > WIDE and 9 or w > WIDE * 0.75 and 5 or 3 end
    return w > WIDE and 5 or 3
end
local function coverSize(w)
    local n, gap = perRow(w), S(9)
    local cw = math.floor((w - 2 * S(PAD) - gap * (n - 1)) / n)
    return cw, math.floor(cw * 1.5), gap, n
end
W.coverSize = coverSize
local function coverRow(title, filter, empty, stars)
    return {
        height = function(c, w)
            local _, ch = coverSize(w)
            if #Shelf.select(Data.books, filter, "recent") == 0 then return shell(c, 2 * lh(c, 13)) end
            return shell(c, ch + (stars and S(16) or 0))
        end,
        draw = function(c, x, y, w, h)
            local list = Shelf.select(Data.books, filter, "recent")
            local ix, iy, iw = card(c, x, y, w, h, title, #list > 0 and (#list .. (#list == 1 and " book" or " books")) or nil, function() c.app:openShelf(filter) end)
            if #list == 0 then c:paragraph(empty, ix, iy, iw, 2, { size = 13, color = c.theme.muted }); return end
            local cw, ch, gap, n = coverSize(w)
            for i = 1, math.min(n, #list) do
                local cx = ix + (i - 1) * (cw + gap)
                Shelf.cover(c, list[i], cx, iy, cw, ch)
                for k = 1, stars and list[i].rating or 0 do local step = math.min(S(12), cw / 5); c:star(cx + step * (k - 0.5), iy + ch + S(9), math.min(S(5), step * 0.45), c.theme.accent3) end
            end
        end,
    }
end
W.reading = coverRow("Reading now", "reading", "Nothing open right now.")
W.tbr = coverRow("To be read", "tbr", "Long-press any book on the shelf to add it to your TBR.")
W.favorites = coverRow("Favorites", "fav", "Books you rate highly land here. Long-press any book to add it yourself.", true)
W.dnf = coverRow("Did not finish", "dnf", "No abandoned books. No judgment if that changes.")

W.next_read = {
    height = function(c, w)
        return shell(c, S(w > WIDE and Store.get("next_count", 1) == 1 and (c.tight and 88 or 104) or w > WIDE and 126 or 96))
    end,
    draw = function(c, x, y, w, h)
        local wide = w > WIDE
        local n = wide and Store.get("next_count", 1) or 1
        local offset = Store.get("next_offset", 0)
        local list, total = Core.recommend(Data.books, offset, n)
        local ix, iy, iw = card(c, x, y, w, h, "Next read")
        if total > n then
            local bw = c:measure("Another", 12, { bold = true }) + S(20)
            local bh = lh(c, 12) + S(6)
            local bx, by = x + w - S(PAD) - bw, y + S(PAD) - S(2)
            c:rrect(bx, by, bw, bh, math.floor(bh / 2), Theme.resolve(c.theme, "btn"))
            c:text("Another", bx, by + S(3), { size = 12, bold = true, color = Theme.resolve(c.theme, "btn_text"), align = "center", w = bw })
            c:zone(bx - S(8), by - S(8), bw + S(16), bh + S(16), function() c.app:another(n) end)
        end
        if total == 0 then
            c:paragraph("No unread books found in your library folder.", ix, iy, iw, 3, { size = 13, color = c.theme.muted })
            return
        end
        local gap = S(10)
        local colw = (iw - gap * (n - 1)) / n
        local ch = h - shell(c, 0)
        local cw = math.floor(ch * 0.66)
        for i, r in ipairs(list) do
            local cx = ix + (i - 1) * (colw + gap)
            Shelf.cover(c, r.book, cx, iy, cw, ch)
            local tx, tw = cx + cw + S(7), colw - cw - S(7)
            if wide and n == 1 then -- one pick, with room to sell it
                local b, cy = r.book, iy
                cy = cy + c:paragraph(b.title, tx, cy, tw, 1, { size = 16, title = true, bold = true })
                if b.authors[1] then cy = cy + select(2, c:text(b.authors[1], tx, cy, { size = 12, color = c.theme.muted, w = tw })) end
                cy = cy + select(2, c:text(r.reason, tx, cy + S(2), { size = 12, color = c.theme.accent, bold = true, w = tw })) + S(4)
                local about = {}
                for _, g in ipairs(b.genres) do about[#about + 1] = g end
                for _, m in ipairs(b.moods) do if #about < 5 then about[#about + 1] = m:lower() end end
                if b.pages then about[#about + 1] = b.pages .. " pages" end
                c:text(table.concat(about, "  ·  "), tx, cy, { size = 11, color = c.theme.muted, w = tw })
                return
            end
            local used = c:paragraph(r.book.title, tx, iy, tw, 3, { size = 12, bold = true })
            c:paragraph(r.reason, tx, iy + used + S(3), tw, wide and 4 or 3, { size = 10, color = c.theme.muted })
        end
    end,
}
W.shelf = {
    height = function(c) return shell(c, S(110) + S(Shelf.PLANK)) end,
    draw = function(c, x, y, w, h)
        local list, from = Shelf.mini()
        local function menu() c.app.actions.miniShelf(c.app) end
        local ix, iy, iw = card(c, x, y, w, h, "My shelf", nil, function() if #list > 0 then c.app:openShelf(from) else menu() end end)
        c:zone(x, y, w, h, nil, menu)
        if #list == 0 then c:paragraph(Shelf.miniEmpty(from), ix, iy + S(20), iw, 3, { size = 14, color = c.theme.muted, align = "center" }) return end
        local pages = Shelf.pack(list, iw - S(12), S(108), 1, true)
        Shelf.drawRow(c, pages[1] and pages[1][1], ix + S(6), iy, iw - S(12), S(110))
    end,
}

-- Both wait for a tap: another quote, another word, or a little talk.
W.quotes = {
    height = function(c, w) return shell(c, S(w > WIDE and 74 or 112)) end,
    draw = function(c, x, y, w, h)
        local Critter = require("ms_critter")
        local q = Critter.quote()
        local ix, iy, iw = card(c, x, y, w, h, "Quote", "another", function() Critter.nextQuote(c.app) end)
        local room = h - shell(c, 0) - lh(c, 12) - S(3)
        local size = 17
        while size > 10 and #c:wrap("“" .. q[1] .. "”", size, iw, 20, { title = true }) * lh(c, size, { title = true }) > room do size = size - 1 end
        c:paragraph("“" .. q[1] .. "”", ix, iy, iw, math.max(1, math.floor(room / lh(c, size, { title = true }))), { size = size, title = true, align = "center" })
        c:text(q[2], ix, y + h - S(PAD) - lh(c, 12), { size = 12, color = c.theme.muted, align = "center", w = iw })
    end,
}
W.critter = {
    height = function(c) return 2 * S(PAD) + S(c.tight and 88 or 104) end,
    draw = function(c, x, y, w, h)
        local Critter = require("ms_critter")
        W.frame(c, x, y, w, h)
        local line, t = Critter.now(), c.theme
        local size = math.min(h - S(12), w * 0.34)
        Critter.draw(c, line.mood, x + S(8), y + (h - size) / 2, size)
        local bx, by = x + size + S(20), y + S(12)
        local bw, bh = w - size - S(32), h - S(24)
        local fill, edge = Theme.mix(t.card, t.accent, 0.1), t.accent
        c:rrect(bx, by, bw, bh, S(12), edge)
        c:poly({ { bx + S(3), by + bh * 0.42 }, { bx - S(10), by + bh * 0.58 }, { bx + S(3), by + bh * 0.66 } }, edge)
        c:rrect(bx + S(2), by + S(2), bw - S(4), bh - S(4), S(10), fill)
        c:poly({ { bx + S(4), by + bh * 0.46 }, { bx - S(5.5), by + bh * 0.575 }, { bx + S(4), by + bh * 0.62 } }, fill)
        local iw, size2 = bw - S(24), 17
        while size2 > 10 and #c:wrap(line.text, size2, iw, 20, {}) * lh(c, size2) > bh - S(12) do size2 = size2 - 1 end
        local rows = #c:wrap(line.text, size2, iw, 20, {})
        c:paragraph(line.text, bx + S(12), by + (bh - rows * lh(c, size2)) / 2, iw, rows, { size = size2, align = "center" })
        local function menu() require("ms_actions").friend(c.app) end
        c:zone(x, y, size + S(12), h, function() Critter.chat(c.app) end, menu)
        c:zone(bx, y, w - size - S(20), h, function() Critter.again(c.app) end, menu)
    end,
}
W.plant = {
    height = function(c) return 2 * S(PAD) + S(c.tight and 104 or 120) end,
    draw = function(c, x, y, w, h)
        local Care = require("ms_care")
        W.frame(c, x, y, w, h)
        local s, t = Care.plant(), c.theme
        local size = math.min(h - S(10), w * 0.44)
        Care.draw(c, s, x + S(6), y + (h - size) / 2, size)
        local tx = x + size + S(10)
        local tw = x + w - S(10) - tx
        local title, how = "A little plant", "Water it every day and watch it grow."
        if s then title, how = Care.words(s) end
        local label, act = Care.button(s)
        c:text(title, tx, y + S(12), { size = 17, title = true, bold = true, color = t.accent, align = "center", w = tw })
        local top = y + S(16) + lh(c, 17, { title = true })
        local room = y + h - S(label and 46 or 10) - top
        local px = 15
        while px > 9 and #c:wrap(how, px, tw, 20, {}) * lh(c, px) > room do px = px - 1 end
        c:paragraph(how, tx, top, tw, math.max(1, math.floor(room / lh(c, px))), { size = px, align = "center" })
        local function menu() Care.about(c.app) end
        c:zone(x, y, w, h, menu, menu)
        if label then
            local bw = math.min(tw, S(150))
            local bx, by = tx + (tw - bw) / 2, y + h - S(40)
            c:rrect(bx, by, bw, S(30), S(15), t.accent)
            c:text(label, bx, by + S(5), { size = 14, bold = true, color = Theme.on(t.accent), align = "center", w = bw })
            c:zone(bx, by - S(4), bw, S(40), function() act(c.app) end, menu)
        end
    end,
}

require("ms_year").cards(W, { S = S, lh = lh, shell = shell, card = card, PAD = PAD })

-- Rows of cards: neighbours marked "half" share a row.
function W.rows(tab)
    if tab == "year" then return require("ms_year").ROWS end
    local rows, pending = {}, nil
    for _, l in ipairs(Store.layout(tab)) do
        if l.on and W[l.id] and not (W.skip and W.skip[l.id]) then
            if l.size == "half" then
                if pending then rows[#rows + 1] = { pending, l.id }; pending = nil else pending = l.id end
            else
                if pending then rows[#rows + 1] = { pending }; pending = nil end
                rows[#rows + 1] = { l.id }
            end
        end
    end
    if pending then rows[#rows + 1] = { pending } end
    return rows
end

-- Draws one card again in its place, at the size the tab was fitted to.
function W.redraw(c, id, a)
    Canvas.k = c.k or 1
    local ok, err = pcall(W[id].draw, c, a.x, a.y, a.w, a.h)
    Canvas.k = 1
    if not ok then error(err, 0) end
end

-- The same cards side by side wherever they still read well in less width.
local THIRD = { streak = true, year_goal = true, month_goals = true, today_time = true, today_pages = true }
local HALVES = { genres = true, authors = true, moods = true, favorites = true, tbr = true, dnf = true, reading = true, week = true, totals = true }
function W.packed(tab)
    local ids = {}
    for _, r in ipairs(W.rows(tab)) do for _, id in ipairs(r) do ids[#ids + 1] = id end end
    local third = {}
    for _, id in ipairs(ids) do if THIRD[id] then third[#third + 1] = id end end
    local size = {}
    for i, id in ipairs(third) do size[id] = i <= #third - #third % 3 and 3 or 2 end
    local rows, open = {}, {}
    for _, id in ipairs(ids) do
        local n = size[id] or HALVES[id] and 2 or 1
        local r = open[n]
        if n > 1 and r then
            r[#r + 1] = id
            if #r == n then open[n] = nil end
        else
            r = { id }
            rows[#rows + 1] = r
            if n > 1 then open[n] = r end
        end
    end
    return rows
end

return W
