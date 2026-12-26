--[[ Covers and bookshelf rows (spines, covers, or a mix). ]]
local Core = require("ms_core")
local Data = require("ms_data")
local Store = require("ms_store")
local Theme = require("ms_theme")
local Canvas = require("ms_canvas")
local S = Canvas.S

local Shelf = {}
local cache, order = {}, {}

function Shelf.freeCovers()
    for _, e in pairs(cache) do if e.bb then e.bb:free() end end
    cache, order = {}, {}
end
local function coverImage(b, w, h)
    local id = b.key .. ":" .. w .. "x" .. h
    local e = cache[id]
    if not e then
        e = { bb = Data.cover(b, w, h) }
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
        c:zone(x, y, w, h, function() c.app:openBook(b) end, function() c.app:bookOptions(b) end)
    end
end

-- "covers" | "spines" | "random" | "custom"
function Shelf.viewFor(b)
    local style = Store.get("shelf_style", "random")
    if style == "covers" then return "cover" elseif style == "spines" then return "spine" end
    if style == "custom" then return Store.book(b.key).view or "spine" end
    return Core.hash(b.key .. ":" .. Store.get("shelf_seed", 1)) % 100 < 35 and "cover" or "spine"
end

local function itemWidth(b, h)
    if Shelf.viewFor(b) == "cover" then return math.floor(h * 0.92 * 0.66), "cover" end
    local pages = b.pages and b.pages > 0 and b.pages or 300
    -- thicker books get thicker spines
    return S(18 + math.min(18, pages / 38)), "spine"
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
    c:zone(x, y, w, bh, function() c.app:openBook(b) end, function() c.app:bookOptions(b) end)
end

-- Pack books into rows. Returns pages of rows of { book, width, view }.
function Shelf.pack(books, w, row_h, rows_per_page)
    local pages, rows, row, used = {}, {}, {}, 0
    local gap = S(3)
    local function endRow()
        if #row == 0 then return end
        rows[#rows + 1] = row
        row, used = {}, 0
        if #rows == rows_per_page then pages[#pages + 1] = rows; rows = {} end
    end
    for _, b in ipairs(books) do
        local iw, view = itemWidth(b, row_h)
        if used + iw > w then endRow() end
        row[#row + 1] = { book = b, w = iw, view = view }
        used = used + iw + gap
    end
    endRow()
    if #rows > 0 then pages[#pages + 1] = rows end
    return pages
end

-- plank: draws the board itself; otherwise a plain one in the theme's border color.
function Shelf.drawRow(c, row, x, y, w, h, plank)
    local base = y + h
    local cx = x
    for _, it in ipairs(row or {}) do
        if it.view == "cover" then
            local ch = math.floor(h * 0.92)
            Shelf.cover(c, it.book, cx, base - ch, it.w, ch)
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

Shelf.FILTERS = {
    { id = "finished", name = "Read" }, { id = "reading", name = "Reading" }, { id = "tbr", name = "TBR" },
    { id = "fav", name = "Favorites" }, { id = "dnf", name = "DNF" }, { id = "unread", name = "Unread" },
}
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

return Shelf
