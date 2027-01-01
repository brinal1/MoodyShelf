--[[ Covers and bookshelf rows (spines, covers, or a mix). ]]
local Core = require("ms_core")
local Data = require("ms_data")
local Store = require("ms_store")
local Theme = require("ms_theme")
local Canvas = require("ms_canvas")
local Deco = require("ms_deco")
local S = Canvas.S

local Shelf = {}
local cache, order = {}, {}

function Shelf.freeCovers()
    for _, e in pairs(cache) do if e.bb then e.bb:free() end end
    cache, order = {}, {}
    Deco.free()
    require("ms_art").free()
end
local function coverImage(b, w, h)
    local id = b.key .. ":" .. (b.file or "") .. ":" .. w .. "x" .. h
    local e = cache[id]
    if not e then
        local bb, later = Data.cover(b, w, h)
        if not bb and later then return end -- not remembered: it may be there the next time
        e = { bb = bb }
        cache[id] = e
        order[#order + 1] = id
        if #order > 80 then -- keep memory in check on e-readers
            local old = table.remove(order, 1)
            if cache[old] and cache[old].bb then cache[old].bb:free() end
            cache[old] = nil
        end
    end
    return e.bb
end

function Shelf.spineColor(c, b)
    local list = c.theme.spines
    return list[Core.hash(b.key) % #list + 1]
end

local function badge(c, b, x, y, w)
    if b.fav then
        local r = S(8)
        c:rrect(x + w - 2 * r - S(3), y + S(3), 2 * r, 2 * r, r, "#FFFFFF")
        c:emblem(x + w - r - S(3), y + r + S(3), S(5.5), { color = Theme.lum(c.theme.accent) > 190 and "#2A1E1E" or c.theme.accent })
    end
end

-- A book's place on the screen: open it, its menu, or tick it while several are being selected.
function Shelf.zone(c, b, x, y, w, h)
    local app = c.app
    if app.picked then
        if app.picked.keys[b.key] then
            local col = Theme.resolve(c.theme, "btn")
            c:border(x, y, w, h, S(3), 0, col)
            local d = math.min(S(26), math.max(S(16), math.min(w, h) - S(4)))
            local cx, cy = x + w / 2, y + math.min(h / 2, S(22))
            c:rrect(cx - d / 2, cy - d / 2, d, d, d / 2, Theme.resolve(c.theme, "btn_text"))
            c:rrect(cx - d / 2 + S(1.5), cy - d / 2 + S(1.5), d - S(3), d - S(3), d / 2, col)
            local q = d / 26
            c:stroke({ { cx - 6 * q, cy }, { cx - 1.5 * q, cy + 5 * q }, { cx + 7 * q, cy - 5 * q } }, false, math.max(2, 3 * q), Theme.resolve(c.theme, "btn_text"))
        end
        local function tick() app:togglePick(b) end
        return c:zone(x, y, w, h, tick, tick)
    end
    c:zone(x, y, w, h, function() app:openBook(b) end, function() app:bookOptions(b) end)
end

function Shelf.cover(c, b, x, y, w, h, o)
    o = o or {}
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    local img = coverImage(b, w, h)
    if img then
        c:image(img, x, y)
    else
        local bg = Shelf.spineColor(c, b)
        local on = Theme.on(bg)
        c:rect(x, y, w, h, bg)
        local pad = S(4)
        c:border(x + pad, y + pad, w - 2 * pad, h - 2 * pad, 1, 0, Theme.mix(bg, on, 0.5))
        if w < S(46) then
            c:emblem(x + w / 2, y + h / 2, w * 0.24, { color = on, color2 = on, detail = bg })
        else
            local size = math.max(7, math.min(13, math.floor(w / S(1) / 8)))
            local used = c:paragraph(b.title, x + 2 * pad, y + math.floor(h * 0.16), w - 4 * pad, 4, { size = size, color = on, title = true, align = "center", bold = true })
            if h > S(70) and b.authors and b.authors[1] and used < h * 0.6 then
                c:text(b.authors[1], x + 2 * pad, y + h - S(12) - 2 * pad, { size = math.max(6, size - 3), color = on, align = "center", w = w - 4 * pad })
            end
        end
    end
    c:border(x, y, w, h, 1, 0, Theme.mix(c.theme.text, c.theme.card, 0.4))
    if o.badge ~= false then badge(c, b, x, y, w) end
    if b.status == "reading" and b.percent and o.progress ~= false then
        c:rect(x, y + h - S(4), w, S(4), c.theme.card)
        c:rect(x, y + h - S(4), w * math.min(1, b.percent), S(4), c.theme.accent)
    end
    if o.tap ~= false then
        Shelf.zone(c, b, x, y, w, h)
    end
end

-- "covers" | "spines" | "random" | "custom"
function Shelf.viewFor(b)
    local style = Store.get("shelf_style", "random")
    if style == "covers" then return "cover" elseif style == "spines" then return "spine" elseif style == "flat" then return "flat" end
    if style == "custom" then return Store.book(b.key).view or "spine" end
    return Core.hash(b.key .. ":" .. Store.get("shelf_seed", 1)) % 100 < 35 and "cover" or "spine"
end

local function thickness(b)
    local pages = b.pages and b.pages > 0 and b.pages or 300
    return S(18 + math.min(18, pages / 38)) -- thicker books get thicker spines
end
local function itemWidth(b, h, view)
    if view == "cover" then return math.floor(h * 0.92 * 0.66) end
    return thickness(b)
end

local function drawSpine(c, b, x, base, w, h)
    local hs = Core.hash(b.key .. "h")
    local bh = math.floor(h * (0.80 + (hs % 17) / 100))
    local y = base - bh
    local bg = Shelf.spineColor(c, b)
    local on = Theme.on(bg)
    local line = Theme.lum(bg) > 140 and c.theme.accent3 or Theme.mix(bg, "#FFFFFF", 0.55)
    c:rrect(x, y, w, bh, S(2), bg)
    c:rect(x, y + S(2), 1, bh - S(2), Theme.mix(bg, "#000000", 0.35))
    c:rect(x + w - 1, y + S(2), 1, bh - S(2), Theme.mix(bg, "#000000", 0.35))
    local kind = hs % 4
    local top, bottom = S(12), S(12)
    if kind == 0 then
        for _, d in ipairs({ S(7), S(10) }) do c:rect(x, y + d, w, S(1), line); c:rect(x, base - d - S(1), w, S(1), line) end
    elseif kind == 1 then
        c:rect(x, y + S(9), w, S(3), line); c:rect(x, base - S(12), w, S(3), line); top, bottom = S(16), S(16)
    elseif kind == 2 then
        local cx, cy, r = x + w / 2, base - S(13), S(4)
        c:poly({ { cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy } }, line)
        bottom = S(21)
    end
    if b.fav then
        local accent_shows = math.abs(Theme.lum(bg) - Theme.lum(c.theme.accent)) > 60
        local col = Theme.lum(bg) > 140 and accent_shows and c.theme.accent or on
        c:emblem(x + w / 2, y + top + S(4), S(6), { color = col, color2 = col, detail = bg })
        top = top + S(13)
    end
    local size, room = w > S(24) and 11 or 10, bh - top - bottom
    while size > 7 and c:measure(b.title, size, { title = true, bold = true }) > room do size = size - 1 end
    c:vtext(b.title, x, y + top, w, room, { size = size, color = on, title = true, bold = true })
    Shelf.zone(c, b, x, y, w, bh)
end

-- The same spine, lying on its side.
local function drawFlat(c, b, x, y, w, h)
    local bg = Shelf.spineColor(c, b)
    local on = Theme.on(bg)
    local line = Theme.lum(bg) > 140 and c.theme.accent3 or Theme.mix(bg, "#FFFFFF", 0.55)
    c:rrect(x, y, w, h, S(2), bg)
    local dark = Theme.mix(bg, "#000000", 0.35)
    c:rect(x + S(2), y, w - S(2), 1, Theme.mix(bg, "#FFFFFF", 0.35))
    c:rect(x + S(2), y + h - 1, w - S(2), 1, dark)
    local kind = Core.hash(b.key .. "h") % 4
    local left, right = S(10), S(10)
    if kind == 0 then
        for _, d in ipairs({ S(7), S(10) }) do c:rect(x + d, y, S(1), h, line); c:rect(x + w - d - S(1), y, S(1), h, line) end
        left, right = S(15), S(15)
    elseif kind == 1 then
        c:rect(x + S(8), y, S(3), h, line); c:rect(x + w - S(11), y, S(3), h, line); left, right = S(16), S(16)
    elseif kind == 2 then
        local cx, cy, r = x + w - S(12), y + h / 2, S(4)
        c:poly({ { cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy } }, line)
        right = S(20)
    end
    if b.fav then
        local accent_shows = math.abs(Theme.lum(bg) - Theme.lum(c.theme.accent)) > 60
        local col = Theme.lum(bg) > 140 and accent_shows and c.theme.accent or on
        c:emblem(x + left + S(6), y + h / 2, S(5.5), { color = col, color2 = col, detail = bg })
        left = left + S(15)
    end
    local size, room = h > S(24) and 11 or 10, w - left - right
    while size > 7 and (c:measure(b.title, size, { title = true, bold = true }) > room or select(2, c:measure(b.title, size, { title = true, bold = true })) > h) do size = size - 1 end
    local _, th = c:measure(b.title, size, { title = true, bold = true })
    c:text(b.title, x + left, y + (h - th) / 2, { size = size, color = on, title = true, bold = true, align = "center", w = room })
    Shelf.zone(c, b, x, y, w, h)
end

-- How many of the books from number i on lie on one pile (0: this one stands).
local FLAT = { none = 0, some = 9, many = 24 }
local function pile(books, i, h)
    local style, most, b = Store.get("shelf_style", "random"), Store.get("flat_most", 3), books[i]
    local n = 0
    if style == "flat" then n = most
    elseif style == "custom" then
        while n < most and books[i + n] and Shelf.viewFor(books[i + n]) == "flat" do n = n + 1 end
    elseif style ~= "covers" then
        local seed = Core.hash(b.key .. ":f" .. Store.get("shelf_seed", 1))
        if seed % 100 < FLAT[Store.get("flat_amount", "some")] then n = most > 2 and 2 + math.floor(seed / 100) % (most - 1) or most end
    end
    local tall, fit = 0, 0
    for k = 0, n - 1 do
        local x = books[i + k]
        if not x then break end
        tall = tall + math.floor(thickness(x) * 0.92)
        if tall > h * 0.86 and k > 0 then break end
        fit = k + 1
    end
    return fit
end

-- Pack books into rows. Returns pages of rows of { view, w, book | books | deco }.
-- plain: only books, for the small shelf on the other tabs.
function Shelf.pack(books, w, row_h, rows_per_page, plain)
    local pages, rows, row, used = {}, {}, {}, 0
    local gap, seed = S(3), Store.get("shelf_seed", 1)
    local decos = plain and {} or Deco.active(Store.theme().style)
    local count = Store.get("deco_count", 1)
    local turn = seed + 2
    local function nextDeco(top)
        for _ = 1, #decos do
            turn = turn + 1
            local d = decos[turn % #decos + 1]
            if not top or d.top or d.own then return d end
        end
    end
    -- something standing on the shelf, if there is room for it. n: its place on this shelf
    local function spot(n) return (#pages * rows_per_page + #rows + 1) .. ":" .. n end
    local function stand(room, n)
        local d, mine = nextDeco(), Deco.at(spot(n))
        if mine == false then return false end -- kept empty
        d = mine or d
        if not d then return end
        local dw, dh = Deco.size(d, row_h, nil, mine and room or nil)
        if dw > room or mine and dw < math.min(room, S(20)) then return end
        return { view = "deco", deco = d, w = dw, h = dh, spot = spot(n) }
    end
    local i, since, placed, wait = 1, 0, 0, 0
    local function left() return #decos > 0 and Deco.on(#rows + 1) and count - placed or 0 end
    local function newRow() -- not at the same spot on every shelf
        since, placed = 0, 0
        wait = math.max(1, (count == 1 and 2 or 1) + (Core.hash((books[i] and books[i].key or "") .. "d" .. seed) % (count == 1 and 4 or 2)))
    end
    newRow()
    local function endRow(last)
        if #row == 0 then return end
        if last and left() > 0 then -- the end of the last shelf that has books
            local it = w - used > S(40) and stand(w - used - S(16), placed + 1)
            if it then it.x = w - it.w - S(6); row[#row + 1] = it end
        end
        rows[#rows + 1] = row
        row, used = {}, 0
        if #rows == rows_per_page then pages[#pages + 1] = rows; rows = {} end
        newRow()
    end
    while books[i] do
        local n = plain and 0 or pile(books, i, row_h)
        local it
        if n > 0 then
            it = { view = "flat", w = 0, h = 0, books = {} }
            for k = i, i + n - 1 do
                local b, hs = books[k], Core.hash(books[k].key .. "h")
                local len, th = math.min(w, math.floor(row_h * (0.80 + (hs % 17) / 100))), math.floor(thickness(books[k]) * 0.92)
                it.books[#it.books + 1] = { book = b, w = len, h = th }
                it.w, it.h = math.max(it.w, len), it.h + th
            end
            local free = row_h * 0.97 - it.h
            if left() > 0 and free > S(44) and used + it.w <= w then
                local d, mine = nextDeco(true), Deco.at(spot(placed + 1))
                if mine == false then placed = placed + 1; since = -n
                elseif mine or d then
                    d = mine or d
                    local dw, dh = Deco.size(d, row_h * 0.8, free, it.w * 0.6)
                    if dh > S(30) then it.top = { deco = d, w = dw, h = dh, spot = spot(placed + 1) }; placed = placed + 1; since = -n end
                end
            end
            i, since = i + n, since + n
        else
            local view = Shelf.viewFor(books[i])
            if view == "flat" then view = "spine" end
            it = { book = books[i], w = itemWidth(books[i], row_h, view), view = view }
            i, since = i + 1, since + 1
        end
        if used + it.w > w then endRow() end
        row[#row + 1] = it
        used = used + it.w + gap
        if left() > 0 and since >= wait and books[i] then
            local d = w - used > S(24) and stand(w - used - S(8), placed + 1)
            if d == false and Deco.at(spot(placed + 1)) == false then since, placed = 0, placed + 1
            elseif d then
                d.pad = S(4)
                row[#row + 1] = d
                used = used + d.w + 2 * d.pad + gap
                since, placed = 0, placed + 1
                wait = 2 + Core.hash(books[i].key .. "d" .. seed) % 2
            end
        end
    end
    endRow(true)
    if #rows > 0 then
        if #decos > 0 then -- shelves without books
            while #rows < rows_per_page do
                local r, places = {}, {}
                if Deco.on(#rows + 1) then places = ({ { #rows % 4 == 0 and 0.2 or 0.78 }, { 0.2, 0.8 }, { 0.12, 0.5, 0.86 }, { 0.1, 0.36, 0.63, 0.9 } })[count] or {} end
                for n, p in ipairs(places) do
                    local it = stand(w, n)
                    if it then it.x = math.max(0, math.min(w - it.w, math.floor(w * p - it.w / 2))); r[#r + 1] = it end
                end
                rows[#rows + 1] = r
            end
        end
        pages[#pages + 1] = rows
    end
    return pages
end

-- Hold one to change it. While two are trading places, a tap picks the second.
local function decoZone(c, x, y, w, h, spot, d)
    local app = c.app
    if not app.actions or not app.actions.decoration then return end
    local first = Deco.trading
    if first and first.spot == spot then c:border(x - S(3), y - S(3), w + S(6), h + S(3), S(2), S(4), Theme.resolve(c.theme, "btn")) end
    c:zone(x, y, w, h, first and function() app.actions.tradeDeco(app, spot, d) end or nil, function() app.actions.decoration(app, spot, d) end)
end
-- plank: draws the board itself; otherwise a plain one in the theme's border color.
function Shelf.drawRow(c, row, x, y, w, h, plank)
    local base = y + h
    local cx = x
    for _, it in ipairs(row or {}) do
        if it.view == "cover" then
            local ch = math.floor(h * 0.92)
            Shelf.cover(c, it.book, cx, base - ch, it.w, ch)
        elseif it.view == "deco" then
            local dx = it.x and x + it.x or cx + it.pad
            Deco.draw(c, it.deco, dx, base, it.w, it.h)
            decoZone(c, dx, base - it.h, it.w, it.h, it.spot, it.deco)
            cx = cx + 2 * (it.pad or 0)
        elseif it.view == "flat" then
            local at = base
            for k = #it.books, 1, -1 do -- the first one ends up on top
                local f = it.books[k]
                at = at - f.h
                local slack = it.w - f.w
                drawFlat(c, f.book, cx + math.floor(slack * (Core.hash(f.book.key .. "s") % 5) / 4), at, f.w, f.h)
            end
            if it.top then
                local dx = cx + (it.w - it.top.w) / 2
                Deco.draw(c, it.top.deco, dx, at, it.top.w, it.top.h)
                decoZone(c, dx, at - it.top.h, it.top.w, it.top.h, it.top.spot, it.top.deco)
            end
        else
            drawSpine(c, it.book, cx, base, it.w, h)
        end
        cx = cx + it.w + S(3)
    end
    if plank then return plank() end
    local wood = c.theme.border
    c:rect(x - S(6), base, w + S(12), S(7), wood)
    c:rect(x - S(6), base, w + S(12), S(1), Theme.mix(wood, "#FFFFFF", 0.45))
    c:rect(x - S(6), base + S(7), w + S(12), S(2), Theme.mix(wood, "#000000", 0.35))
end
Shelf.PLANK = 9
Shelf.STYLES = { covers = "Covers", spines = "Spines", random = "Mixed", flat = "Piles", custom = "My mix" }

Shelf.FILTERS = {
    { id = "finished", name = "Read" }, { id = "reading", name = "Reading" }, { id = "tbr", name = "TBR" },
    { id = "fav", name = "Favorites" }, { id = "dnf", name = "DNF" }, { id = "unread", name = "Unread" }, { id = "series", name = "Series" },
}
function Shelf.count(id) if id == "series" then return #Data.series() end return Data.summary.counts[id] end
local function plainName(s) return (Core.norm(s):gsub("^the ", ""):gsub("^an? ", "")) end
local function surname(a) return Core.norm(a:match("(%S+)$") or a) end
function Shelf.allSeries(sort)
    sort = sort or Store.get("shelf_sort", "recent")
    local out = {}
    for i, s in ipairs(Data.series()) do out[i] = s end
    table.sort(out, function(x, y)
        if sort == "recent" and x.at ~= y.at then return x.at > y.at end
        if sort == "author" then
            local a, b = surname(x.author or "~"), surname(y.author or "~")
            if a ~= b then return a < b end
        end
        return plainName(x.name) .. x.key < plainName(y.name) .. y.key
    end)
    return out
end
function Shelf.seriesNote(s)
    if s.read == #s.books then return #s.books == 1 and "read" or "all " .. #s.books .. " read" end
    return s.read .. " of " .. #s.books .. " read"
end
-- One series, its covers in reading order on a board; the number is filled in once it is read.
function Shelf.seriesRow(c, s, x, y, w, h, plank, shelf)
    local t, base = c.theme, y + h
    local ch = math.floor(h * 0.96)
    local cw, gap = math.floor(ch * 0.66), S(8)
    local fit = math.max(1, math.floor((w + gap) / (cw + gap)))
    local n, from = #s.books, 1
    if n > fit and s.next_i then from = math.max(1, math.min(s.next_i - 1, n - fit + 1)) end -- the next one to read is in view
    local btn, on = Theme.resolve(t, "btn"), Theme.resolve(t, "btn_text")
    for i = 0, math.min(fit, n) - 1 do
        local at = from + i
        local cx, cy = x + i * (cw + gap), base - ch
        local hidden = i == 0 and from > 1 and from or i == fit - 1 and at < n and n - at + 1
        if hidden then
            c:rect(cx, cy, cw, ch, Theme.mix(t.card, t.border, 0.35))
            c:text("+" .. hidden, cx, cy + ch / 2 - S(12), { size = 16, bold = true, align = "center", w = cw, color = Theme.on(Theme.mix(t.card, t.border, 0.35)) })
            c:zone(cx, cy, cw, ch, function() c.app.actions.series(c.app, s.key) end)
        else
            local b = s.books[at]
            Shelf.cover(c, b, cx, cy, cw, ch, { badge = false })
            if b.series_n then
                local label, read = tostring(b.series_n):gsub("%.0$", ""), b.status == "finished"
                local tw, th = c:measure(label, 12, { bold = true })
                local bh = th + S(2)
                local bw = math.max(bh, tw + S(10))
                local fill, ink = read and btn or t.card, read and on or t.text
                local by = cy + ch - bh - S(9) -- clear of the title and of the progress bar
                c:rrect(cx + S(3), by, bw, bh, math.floor(bh / 2), fill)
                c:border(cx + S(3), by, bw, bh, S(1), math.floor(bh / 2), read and on or t.text)
                c:text(label, cx + S(3), by + S(1), { size = 12, bold = true, color = ink, align = "center", w = bw })
            end
        end
    end
    local decos = Deco.on(shelf or 1) and Deco.active(Store.theme().style) or {}
    local end_x = math.min(fit, n) * (cw + gap)
    if #decos > 0 then
        local d = decos[(Core.hash(s.key) + Store.get("shelf_seed", 1)) % #decos + 1]
        local spot = "series:" .. s.key
        local mine = Deco.at(spot)
        d = mine or d
        local dw, dh = Deco.size(d, h, nil, mine and math.max(1, w - end_x - S(10)) or nil)
        if mine ~= false and dw + S(10) <= w - end_x and dw > S(16) then
            Deco.draw(c, d, x + w - dw - S(4), base, dw, dh)
            decoZone(c, x + w - dw - S(4), base - dh, dw, dh, spot, d)
        end
    end
    if plank then return plank() end
    c:rect(x - S(6), base, w + S(12), S(7), t.border)
    c:rect(x - S(6), base + S(7), w + S(12), S(2), Theme.mix(t.border, "#000000", 0.35))
end
Shelf.EMPTY = { tbr = "Your TBR is empty. Long-press a book in Unread to add it.", dnf = "Nothing here. Long-press a book to mark it as did not finish.",
    fav = "No favorites yet. Long-press a book to rate it or make it a favorite.",
    series = "No series yet. They come from your books’ details and Goodreads titles. You can also long-press a book and choose Series." }
function Shelf.queryLabel(q)
    if #q > 18 then q = q:sub(1, 18):gsub("[\194-\244][\128-\191]*$", "") .. "…" end
    return "“" .. q .. "”"
end
function Shelf.select(books, filter, sort)
    local out = {}
    for _, b in ipairs(books) do
        local ok
        if filter == "tbr" then ok = b.tbr elseif filter == "fav" then ok = b.fav else ok = b.status == filter end
        if ok then out[#out + 1] = b end
    end
    sort = sort or Store.get("shelf_sort", "recent")
    local function name(b) return Core.norm(b.title):gsub("^the ", ""):gsub("^an? ", "") .. b.key end
    local function k(b)
        if sort == "title" then return name(b) end
        local a = b.authors and b.authors[1] or "~"
        return Core.norm(a:match("(%S+)$") or a) .. "|" .. name(b)
    end
    table.sort(out, function(x, y)
        if sort == "recent" then
            local a = x.finished_on or (x.last and x.last > 0 and os.date("%Y-%m-%d", x.last)) or ""
            local b = y.finished_on or (y.last and y.last > 0 and os.date("%Y-%m-%d", y.last)) or ""
            if a ~= b then return a > b end
            return x.key < y.key
        end
        return k(x) < k(y)
    end)
    return out
end

-- What stands on the mini bookshelf. Unless the reader picks something: the finished books, and before
-- there are any, whatever is here, so that it is never empty while there are books.
Shelf.MINI = { { "auto", "My finished books, or any until I finish one" }, { "finished", "Books I've read" }, { "reading", "Books I'm reading" }, { "tbr", "My TBR" }, { "fav", "My favorites" }, { "unread", "Books I haven't started" } }
function Shelf.mini() -- the books, and the shelf they are from
    local pick = Store.get("mini_shelf", "auto")
    if pick ~= "auto" then return Shelf.select(Data.books, pick), pick end
    local list = Shelf.select(Data.books, "finished")
    if #list > 0 then return list, "finished" end
    local from
    for _, f in ipairs({ "reading", "unread" }) do
        local more = Shelf.select(Data.books, f)
        if #more > 0 then from = from or f end
        for _, b in ipairs(more) do list[#list + 1] = b end
    end
    return list, from or "unread"
end
function Shelf.miniEmpty(from)
    if #Data.books == 0 then return "No books found yet. Check Tools > MoodyShelf > Library folder." end
    return Shelf.EMPTY[from] or from == "finished" and "The books you finish will stand here." or from == "reading" and "Nothing open right now." or "Nothing here yet."
end

return Shelf
