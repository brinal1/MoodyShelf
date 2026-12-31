--[[ Your year in books: opened from the Month tab, for any year with reading in it.
E holds the widgets for the themes' own pages, card() those for simple cards. ]]
local Core = require("ms_core")
local Data = require("ms_data")
local Shelf = require("ms_shelf")
local Theme = require("ms_theme")

local Year = {}
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local function count(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function big(n) return tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") .. "" end -- 4,697
local function hours(secs)
    local h = secs / 3600
    if h < 1 then return math.floor(secs / 60), "minutes" end
    return math.floor(h + 0.5), math.floor(h + 0.5) == 1 and "hour" or "hours"
end
local function nice(d, long)
    local y, m, n = d:match("(%d+)-(%d+)-(%d+)")
    local t = os.time{ year = y, month = m, day = n, hour = 12 }
    return os.date(long and "%B " or "%b ", t) .. tonumber(n)
end

-- ---------------------------------------------------------------- which year
function Year.this() return tonumber(os.date("%Y")) end
-- The one to offer: in January, last year's, until something is finished in the new one.
function Year.current()
    local y = Year.this()
    if os.date("%m") == "01" and Data.year(y).n == 0 and Data.year(y - 1).n > 0 then return y - 1 end
    return y
end
function Year.name(y) return "Your " .. y .. " in books" end
-- The nearest year with something in it, before (-1) or after (1) this one.
function Year.beside(y, by)
    local found
    for _, v in ipairs(Data.years()) do
        if by < 0 and v < y then found = v elseif by > 0 and v > y and not found then found = v end
    end
    if by > 0 and y < Year.this() and not found then found = Year.this() end
    return found
end

-- What stands out in a year: { label, value, note, book }
function Year.best(d)
    local out = {}
    if d.best_month then
        local m = d.months[d.best_month]
        out[#out + 1] = { "Best month", MONTHS[d.best_month], m.books > 0 and count(m.books, "book", "books") or count(m.pages, "page", "pages") }
    end
    if d.streak > 0 then out[#out + 1] = { "Longest streak", count(d.streak, "day", "days"), "in a row" } end
    if d.big_day then
        local n, unit = math.floor(d.big_day.secs / 3600), math.floor(d.big_day.secs % 3600 / 60)
        out[#out + 1] = { "Biggest day", (n > 0 and n .. "h " or "") .. unit .. "m", nice(d.big_day.date, true) }
    end
    if d.longest then out[#out + 1] = { "Longest book", d.longest.title, count(d.longest.pages, "page", "pages"), d.longest } end
    if d.shortest then out[#out + 1] = { "Shortest book", d.shortest.title, count(d.shortest.pages, "page", "pages"), d.shortest } end
    if d.rating then out[#out + 1] = { "Average rating", string.format("%.1f", d.rating) .. " stars", d.fives > 0 and count(d.fives, "book got", "books got") .. " all five" or "out of five" } end
    return out
end

-- ---------------------------------------------------------------- each theme's own words
-- n: books, w: "this year" or "in 2025", a: the author read most, if there is one, of: how many by them
local SAYS = {
    dragon = function(n, w, a) return "The reader hath finished " .. n .. " " .. w .. ". " .. (a and "Of all the scribes, " .. a .. " was honored most." or "No scribe was honored above the rest.") end,
    coquette = function(n, w, a) return "Dear diary, I fell for " .. n .. " " .. w .. ". " .. (a and "I may have a little crush on " .. a .. "." or "Please don’t make me pick a favorite.") end,
    owl = function(n, w, a) return "One trip around the sun, and " .. n .. " finished " .. w .. ". " .. (a and a .. " shone brightest." or "Every author shone about the same.") end,
    academic = function(n, w, a) return "The committee notes " .. n .. " completed " .. w .. ". " .. (a and "The reader is now an authority on " .. a .. "." or "Further reading is recommended.") end,
    cottage = function(n, w, a) return "A good harvest: " .. n .. " " .. w .. ". " .. (a and a .. " came up best of all." or "A little of everything came up.") end,
    gothic = function(n, w, a) return "You took " .. n .. " to bed " .. w .. ". " .. (a and "You kept going back to " .. a .. "." or "You were faithful to no one.") end,
    rose = function(n, w, a) return "Dearest reader, you finished " .. n .. " " .. w .. ". " .. (a and "Your attachment to " .. a .. " is the talk of the town." or "No single author may claim your hand.") end,
    plain = function(n, w, a) return "A local reader finished " .. n .. " " .. w .. ", neighbors confirmed. " .. (a and "Sources point to a soft spot for " .. a .. "." or "No favorite author could be named at press time.") end,
    receipt = function(n, w, a) return "Thank you for " .. n .. " " .. w .. ". " .. (a and a .. ", again? " or "") .. "No refunds on lost sleep." end,
    casefile = function(n, w, a, of) return "The subject finished " .. n .. " " .. w .. ". " .. (a and a .. " turns up in " .. of .. " of them. That is no coincidence." or "There is no pattern. That is suspicious.") end,
    wizard = function(n, w, a) return "The apprentice has mastered " .. n .. " " .. w .. ". " .. (a and "The strongest magic came from " .. a .. "." or "No two spells were alike.") end,
    jams = function(n, w, a) return "You had " .. n .. " in heavy rotation " .. w .. ". " .. (a and a .. " stayed at number one." or "No artist held the top spot.") end,
    lace = function(n, w, a) return "You stayed up late with " .. n .. " " .. w .. ". " .. (a and "And you keep going home with " .. a .. "." or "You never kissed and told.") end,
    yarn = function(n, w, a) return "You bound off " .. n .. " " .. w .. ". " .. (a and "You keep casting on " .. a .. "." or "No two were from the same pattern.") end,
    brigand = function(n, w, a) return "The brigand made off with " .. n .. " " .. w .. " and returned none. " .. (a and a .. " has hired extra guards." or "No author was spared.") end,
}
local TITLES = { dragon = "The Chronicle of the Year", coquette = "My year, with love", owl = "Around the Sun", academic = "Annual Report", cottage = "The year's harvest",
    gothic = "A Year of Surrender", rose = "The Season in Review", plain = "The Year in Review", receipt = "ANNUAL STATEMENT", casefile = "Closed Cases", brigand = "A Year of Plunder",
    wizard = "A Year of Magic", wizard_bw = "A Year of Magic", yarn = "A year of yarn", lace = "A year of late nights", jams = "Greatest Hits" }
SAYS.wizard_bw = SAYS.wizard
Year.TITLES = TITLES
function Year.says(style, d)
    local past = d.year < Year.this()
    if d.n == 0 then return past and "No finished books on record for " .. d.year .. "." or "Nothing finished yet this year. There is still time." end
    local top = d.authors[1]
    local clear = top and top.n > 1 and (not d.authors[2] or d.authors[2].n < top.n)
    return (SAYS[style] or SAYS.plain)(count(d.n, "book", "books"), past and "in " .. d.year or "this year", clear and top.name or nil, clear and top.n or nil)
end

-- ---------------------------------------------------------------- on the themes' pages
-- T: tools of ms_tabs: bars(), ranking()
function Year.widgets(E, T)
    local function data(app) return Data.year(app.year or Year.current()) end
    -- on the Month tab: the way in
    E.year_link = { h = 84, min = 520, draw = function(p, k, w, h, app)
        local y = Year.current()
        local label = Year.name(y)
        local tw = math.min(w - 150, (p:width(label, 38, { bold = true })))
        local bw = tw + 130
        local x, fill, ink = (w - bw) / 2, p.t.btn or k.btn, p.t.btn_text or k.btn_ink
        p:rect(x, 6, bw, 72, fill, k.pill > 0 and 36 or 0)
        p:put(label, x + 46, 55, 38, { bold = true, color = ink, w = tw + 4 })
        p:line({ { x + bw - 48, 30 }, { x + bw - 36, 42 }, { x + bw - 48, 54 } }, 5, ink)
        p:zone(x - 20, -10, bw + 40, 104, function() app:showYear(y) end)
    end }
    E.year_stats = { h = 200, min = 560, draw = function(p, k, w, h, app)
        local d = data(app)
        for _, s in ipairs({ -1, 1 }) do
            local x, to = s < 0 and 30 or w - 30, Year.beside(d.year, s)
            local col = to and k.hot or k.soft
            p:rect(x - 29, 9, 58, 58, col, 29); p:rect(x - 25, 13, 50, 50, k.sheet, 25)
            p:line({ { x - s * 6, 26 }, { x + s * 7, 38 }, { x - s * 6, 50 } }, 5, col)
            if to then p:zone(x - 50, -12, 100, 100, function() app:showYear(to) end) end
        end
        p:put(tostring(d.year), w / 2, 62, k.big, { title = true, bold = k.head_bold, align = "center", color = k.hot, w = w - 150 })
        local n, unit = hours(d.secs)
        for i, f in ipairs({ { d.n, d.n == 1 and "book finished" or "books finished" }, { big(d.pages), "pages" }, { n, unit .. " of reading" }, { d.days, d.days == 1 and "day with a book" or "days with a book" } }) do
            local x = (i - 0.5) * w / 4
            k:num(p, f[1], x, 142, 62, { align = "center", w = w / 4 - 16 })
            p:put(f[2], x, 182, 31, { align = "center", color = k.dim, w = w / 4 - 12 })
            if i > 1 and k.lines then p:rect((i - 1) * w / 4, 96, 1.6, 84, k.lines) end
        end
    end }
    E.year_words = { h = 112, min = 700, draw = function(p, k, w, h, app)
        -- one sentence a line where they fit, evenly sized
        local says, px = Year.says(p.t.style, data(app)), 40
        local a, b = says:match("^(.-%.) (%u.*)$")
        local wide = math.max((p:width(a or says, px)), b and (p:width(b, px)) or 0)
        if p:width(says, px) > (w - 20) * 1.68 then p:flow({ { says, k.ink } }, w / 2, 30, w - 20, 34, 37, 3, { align = "center" }) return end
        if wide > (w - 20) * 1.06 then p:flow({ { says, k.ink } }, w / 2, 42, w - 20, px, 50, 2, { align = "center" }) return end
        px = px * math.min(1, (w - 20) / wide)
        p:put(a or says, w / 2, b and 42 or 66, px, { align = "center", color = k.ink, w = w - 10 })
        if b then p:put(b, w / 2, 92, px, { align = "center", color = k.ink, w = w - 10 }) end
    end }
    E.year_months = { h = 300, min = 640, draw = function(p, k, w, h, app)
        local d = data(app)
        local books = d.n > 0
        local y = k:head(p, w, books and "Books by month" or "Hours by month", d.best_month and MONTHS[d.best_month] .. " was best" or nil, { small = true })
        local list = {}
        for i, m in ipairs(d.months) do list[i] = { label = MONTHS[i]:sub(1, w > 900 and 3 or 1), n = books and m.books or math.floor(m.secs / 3600 + 0.5) } end
        T.bars(p, k, w, h, y, list, d.best_month)
    end }
    E.year_best = { h = 350, min = 880, draw = function(p, k, w, h, app)
        local list = Year.best(data(app))
        local y = k:head(p, w, "What stood out", nil, { small = true })
        if #list == 0 then k:say(p, "Your best month, longest streak and biggest day will show up here.", 0, y + 40, w, 3, 34) return end
        local cols = 3
        local cw, rh = w / cols, (h - y) / math.ceil(#list / cols)
        for i, r in ipairs(list) do
            local c, x, top = (i - 1) % cols, (i - 1) % cols * cw, y + math.floor((i - 1) / cols) * rh + (rh - 118) / 2
            local tw = cw - (c < cols - 1 and 30 or 0)
            if c > 0 then x, tw = x + 14, tw - 14 end
            p:put(r[1], x, top + 26, 29, { color = k.dim, w = tw })
            local o, last = { title = true, bold = k.head_bold, color = k.hot, w = tw }, top + 72
            if r[4] and p:width(r[2], 34, o) > tw then -- a long title takes two lines
                o.w = nil
                last = p:title(r[2], x, top + 60, tw, { 32, 29, 26, 23 }, 2, o)
            else p:put(r[2], x, top + 72, 42, o) end
            p:put(r[3], x, last + 36, 29, { color = k.ink, w = tw })
            if r[4] then p:zone(x, top, tw, 118, function() app:bookOptions(r[4]) end) end
        end
    end }
    E.year_genres = T.ranking("Top genres", "genres", "Genres appear here once your finished books have genre tags.", false, data)
    E.year_authors = T.ranking("Top authors", "authors", "Your most-read authors will appear here.", false, data)
    E.year_books = { h = 700, min = 640, stretch = true, draw = function(p, k, w, h, app)
        local d = data(app)
        local y = k:head(p, w, d.year == Year.this() and "Every book so far" or "Every book of " .. d.year, d.n > 0 and count(d.n, "book", "books") or nil)
        if d.n == 0 then k:say(p, "Finish a book and its cover goes up here.", 0, y + 40, w, 3, 36) return end
        local gap, best = 14, nil
        -- the largest covers that still all fit
        for cols = 4, 24 do
            gap = cols > 10 and 8 or 14
            local cw = (w - gap * (cols - 1)) / cols
            if best and cw < 42 then break end
            local cap = cw >= 100 and 34 or 0
            local rows = math.floor((h - y + gap) / (cw * 1.5 + cap + gap))
            best = { gap = gap, cols = cols, cw = cw, cap = cap, rows = rows }
            if rows * cols >= d.n then break end
        end
        gap = best.gap
        local cols, cw, room = best.cols, best.cw, best.cols * best.rows
        for i = 1, math.min(d.n, room) do
            local b, r = d.books[i], math.floor((i - 1) / cols)
            local inrow = math.min(cols, math.min(d.n, room) - r * cols)
            local x = (i - 1) % cols * (cw + gap) + (w - inrow * (cw + gap) + gap) / 2
            local cy = y + 4 + r * (cw * 1.5 + best.cap + gap)
            if i == room and d.n > room then
                p:rect(x, cy, cw, cw * 1.5, k.soft); p:put("+" .. d.n - room + 1, x + cw / 2, cy + cw * 0.85, 34, { align = "center", bold = true, color = k.ink, w = cw - 8 })
            else
                p:cover(b, x, cy, cw, cw * 1.5, k.gray)
                if b.rating == 5 then -- five stars
                    local q = math.max(13, math.min(20, cw * 0.14))
                    p:rect(x + cw - q * 1.7, cy + cw * 1.5 - q * 1.7, q * 2, q * 2, k.sheet, q)
                    p.c:star(p.ox + (x + cw - q * 0.7) * p.k, p.oy + (cy + cw * 1.5 - q * 0.7) * p.k, q * 0.8 * p.k, k.gold)
                end
                if best.cap > 0 then p:put(nice(b.finished_on), x + cw / 2, cy + cw * 1.5 + 30, 26, { align = "center", color = k.dim, w = cw + 8 }) end
                p:zone(x, cy, cw, cw * 1.5, function() app:openBook(b) end, function() app:bookOptions(b) end)
            end
        end
    end }
end

Year.IDS = { "year_stats", "year_words", "year_months", "year_best", "year_genres", "year_authors", "year_books" }
-- Where they go, for a kit k.
function Year.plan(k, short)
    local panel = k.pads.box and "box" or "none"
    local top = k.kinds and k.kinds.month_stats or k.kind
    if short then -- inside Simple UI: larger, over three pages
        return { pages = {
            { { k.kind == "box" and 235 or 200, { "year_stats", 1, kind = top } }, { panel == "box" and 178 or 140, { "year_words", 1, kind = panel } }, { 330, { "year_months", 1 } } },
            { { 400, { "year_best", 1 } }, { 330, { "year_genres", 1 }, { "year_authors", 1 } } },
            { { 760, { "year_books", 1 } } } } }
    end
    return { pages = {
        { { k.kind == "box" and 235 or 200, { "year_stats", 1, kind = top } }, { panel == "box" and 178 or 140, { "year_words", 1, kind = panel } }, { 320, { "year_months", 1 } }, { 340, { "year_best", 1 } } },
        { { 290, { "year_genres", 1 }, { "year_authors", 1 } }, { 760, { "year_books", 1 } } } } }
end

-- ---------------------------------------------------------------- as simple cards
Year.ROWS = { { "year_stats" }, { "year_months" }, { "year_best" }, { "year_books" } }
function Year.cards(W, T)
    local S, lh, shell, card, PAD = T.S, T.lh, T.shell, T.card, T.PAD
    local function data(c) return Data.year(c.app and c.app.year or Year.current()) end
    W.year_link = {
        height = function(c) return lh(c, 15, { bold = true }) + S(16) end,
        draw = function(c, x, y, w, h)
            local t, year = c.theme, Year.current()
            local label = Year.name(year)
            local bw = math.min(w, c:measure(label, 15, { bold = true }) + S(56))
            local bx, ink = x + math.floor((w - bw) / 2), Theme.resolve(t, "btn_text")
            c:rrect(bx, y, bw, h, math.floor(h / 2), Theme.resolve(t, "btn"))
            c:text(label, bx + S(16), y + S(8), { size = 15, bold = true, color = ink, w = bw - S(46) })
            local cx, cy = bx + bw - S(20), y + h / 2
            c:stroke({ { cx - S(3), cy - S(6) }, { cx + S(3), cy }, { cx - S(3), cy + S(6) } }, false, S(2.5), ink)
            c:zone(bx, y - S(4), bw, h + S(8), function() c.app:showYear(year) end)
        end }
    W.year_stats = {
        height = function(c) return 2 * S(PAD) + lh(c, 20, { title = true }) + S(4) + lh(c, 20, { title = true }) + lh(c, 11) end,
        draw = function(c, x, y, w, h)
            local t, d = c.theme, data(c)
            W.frame(c, x, y, w, h)
            local ix, iy, iw = x + S(PAD), y + S(PAD), w - 2 * S(PAD)
            c:text(Year.name(d.year), ix + S(30), iy, { size = 20, title = true, bold = true, color = Theme.resolve(t, "heading"), align = "center", w = iw - S(60) })
            local r = S(12)
            for _, s in ipairs({ -1, 1 }) do
                local to = Year.beside(d.year, s)
                local cx, cy = s < 0 and ix + r or ix + iw - r, iy + r
                local col = to and t.accent or Theme.mix(t.card, t.border, 0.35)
                c:border(cx - r, cy - r, 2 * r, 2 * r, S(1), r, col)
                c:stroke({ { cx - s * S(3), cy - S(5) }, { cx + s * S(3), cy }, { cx - s * S(3), cy + S(5) } }, false, S(2), col)
                if to then c:zone(cx - 2 * r, cy - r - S(8), 4 * r, 2 * r + S(16), function() c.app:showYear(to) end) end
            end
            iy = iy + lh(c, 20, { title = true }) + S(4)
            local n, unit = hours(d.secs)
            local cw = iw / 4
            for i, v in ipairs({ { d.n, "finished" }, { big(d.pages), "pages" }, { n, unit }, { d.days, d.days == 1 and "day read" or "days read" } }) do
                c:text(tostring(v[1]), ix + (i - 1) * cw, iy, { size = 20, title = true, bold = true, align = "center", w = cw })
                c:text(v[2], ix + (i - 1) * cw, iy + lh(c, 20, { title = true }), { size = 11, color = t.muted, align = "center", w = cw })
            end
        end }
    W.year_months = {
        height = function(c) return shell(c, S(92)) end,
        draw = function(c, x, y, w, h)
            local t, d = c.theme, data(c)
            local books = d.n > 0
            local ix, iy, iw = card(c, x, y, w, h, books and "Books by month" or "Hours by month", d.best_month and MONTHS[d.best_month] .. " was best" or nil)
            local base, bw, max = y + h - S(PAD) - lh(c, 10), iw / 12, 1
            local v = {}
            for i, m in ipairs(d.months) do v[i] = books and m.books or math.floor(m.secs / 3600 + 0.5); max = math.max(max, v[i]) end
            local tall = base - iy - lh(c, 10)
            for i = 1, 12 do
                local bh = v[i] > 0 and math.max(S(3), tall * v[i] / max) or S(1)
                local bx = ix + (i - 1) * bw
                c:rect(bx + bw * 0.2, base - bh, bw * 0.6, bh, i == d.best_month and t.accent or t.accent2)
                if v[i] > 0 then c:text(tostring(v[i]), bx, base - bh - lh(c, 10), { size = 10, align = "center", w = bw }) end
                c:text(MONTHS[i]:sub(1, 1), bx, base, { size = 10, color = t.muted, align = "center", w = bw })
            end
        end }
    W.year_best = {
        height = function(c) return shell(c, math.max(1, math.ceil(#Year.best(data(c)) / 3)) * (lh(c, 10) * 2 + lh(c, 14, { title = true }) + S(6))) end,
        draw = function(c, x, y, w, h)
            local t, list = c.theme, Year.best(data(c))
            local ix, iy, iw = card(c, x, y, w, h, "What stood out")
            if #list == 0 then c:paragraph("Your best month, longest streak and biggest day will show up here.", ix, iy, iw, 2, { size = 12, color = t.muted }) return end
            local cw, rh = iw / 3, lh(c, 10) * 2 + lh(c, 14, { title = true }) + S(6)
            for i, r in ipairs(list) do
                local cx, cy = ix + (i - 1) % 3 * cw, iy + math.floor((i - 1) / 3) * rh
                c:text(r[1], cx, cy, { size = 10, color = t.muted, w = cw - S(8) })
                c:text(r[2], cx, cy + lh(c, 10), { size = 14, title = true, bold = true, color = t.accent, w = cw - S(8) })
                c:text(r[3], cx, cy + lh(c, 10) + lh(c, 14, { title = true }), { size = 10, w = cw - S(8) })
            end
        end }
    local function wall(c, w, n)
        local cols = math.max(8, math.min(16, math.ceil(math.sqrt(n * 2.6))))
        local cw = math.floor((w - 2 * S(PAD) - S(6) * (cols - 1)) / cols)
        return cols, cw, math.floor(cw * 1.5), math.min(W.slim and 2 or W.dense and 4 or 6, math.ceil(n / cols))
    end
    W.year_books = {
        height = function(c, w)
            local n = data(c).n
            if n == 0 then return shell(c, lh(c, 13)) end
            local _, _, ch, rows = wall(c, w, n)
            return shell(c, rows * (ch + S(6)) - S(6))
        end,
        draw = function(c, x, y, w, h)
            local d = data(c)
            local ix, iy, iw = card(c, x, y, w, h, d.year == Year.this() and "Every book so far" or "Every book of " .. d.year, d.n > 0 and count(d.n, "book", "books") or nil)
            if d.n == 0 then c:paragraph("Finish a book and its cover goes up here.", ix, iy, iw, 1, { size = 13, color = c.theme.muted }) return end
            local cols, cw, ch, rows = wall(c, w, d.n)
            for i = 1, math.min(d.n, cols * rows) do
                Shelf.cover(c, d.books[i], ix + (i - 1) % cols * (cw + S(6)), iy + math.floor((i - 1) / cols) * (ch + S(6)), cw, ch)
            end
        end }
end

return Year
