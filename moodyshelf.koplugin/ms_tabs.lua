--[[ Today, Month, About you and Bookshelf as pages of the theme's own world.
What a widget says is in E below; how a theme says it (paper, headings, marks, meters,
where things go) is in ms_kits.lua. ]]
local Emblem = require("ms_emblem")
local logger = require("logger")

local Core = require("ms_core")
local Data = require("ms_data")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")
local W = require("ms_widgets")
local Year = require("ms_year")
local Draw = require("ms_scene_draw")
local Scene = require("ms_scene")
local datetime = require("datetime")

local Tabs = {}
local function kits() return require("ms_kits") end
local function count(n, one, many) return n .. " " .. (n == 1 and one or many) end
local duration = W.duration

-- ---------------------------------------------------------------- the kit's tools
local K = {}
K.__index = K
function K:col(p, field, default) return p:col(field, default) end

-- Paper under a widget. Returns the room left for its words: x, y, w, h.
function K:paper(p, kind, x, y, w, h)
    local t, own = p.t, self.own
    local pad = self.pads[kind] or { 0, 0, 0, 0 }
    if t.frame ~= own.frame or t.card_style ~= own.card_style or t.radius ~= own.radius then
        -- the reader chose another widget look: use exactly that
        if kind ~= "none" or self.poster or t.card_style ~= own.card_style then
            local q = p.k
            local c = p.c
            local theme = c.theme
            c.theme = Theme.copy(t)
            if t.card == own.card then c.theme.card = self.on_paper and self.on_paper[kind] and self.on_paper[kind].sheet or self.sheet end
            W.frame(c, p.ox + x * q, p.oy + y * q, w * q, h * q)
            c.theme = theme
            if kind == "none" then pad = { 24, 22, 24, 18 } end
        end
    elseif kind ~= "none" then
        p:slice(kind, x - 18, y - 18, w + 36, h + 36)
        if t.card ~= own.card then p:rect(x + 14, y + 16, w - 28, h - 32, t.card) end
    end
    return x + pad[1], y + pad[2], w - pad[1] - pad[3], h - pad[2] - pad[4]
end

-- Everything on one big sheet: k.poster = { y, h }. The picture is 1310 tall; a shorter one
-- leaves out its middle, a taller one repeats it.
function K:sheetUp(p)
    local y, h = self.poster[1], self.poster[2]
    if p.short and p.extra and p.extra > 0 then h = h + p.extra end
    local half = math.floor(math.min(h, 1310) / 2)
    p:part("poster", 0, y, 0, 0, 1264, half)
    for at = half, h - half - 1, 40 do p:part("poster", 0, y + at, 0, 640, 1264, math.min(40, h - half - at)) end
    p:part("poster", 0, y + h - half, 0, 1310 - half, 1264, half)
    if p.t.card ~= self.own.card then p:rect(62, y + 104, 1140, h - 210, p.t.card); p:rect(130, y + 44, 1000, 62, p.t.card); p:rect(130, y + h - 108, 990, 56, p.t.card) end
    self.page_ink, self.wall = self.ink, self.sheet
end

-- One day, by the theme's symbol: "on", "gold" or "off".
function K:mark(p, kind, x, y, r)
    local t = p.t
    if t.emblem == self.own.emblem then
        local s = r / 36
        p:blit(kind, x - 36 * s, y - 36 * s, s)
        return
    end
    local col = kind == "gold" and t.gold or t.earned
    p.c:emblem(p.ox + x * p.k, p.oy + y * p.k, r * p.k * 0.9, kind == "off" and { filled = false, bg = self.sheet, line = Theme.mix(self.sheet, t.earned, 0.5) } or { color = col })
end

-- How far along something is.
function K:meter(p, x, y, w, frac, color, tip, r)
    frac = math.max(0, math.min(1, frac))
    local t, m = p.t, self.meters
    local bar = t.bar
    if bar == "symbols" then
        r = r or 17
        local n = math.max(5, math.min(10, math.floor(w / r / 2.4)))
        for i = 0, n - 1 do self:mark(p, frac * n >= i + 0.5 and "on" or "off", x + r + i * (w - 2 * r) / (n - 1), y, r) end
        return
    end
    local h = m.h
    if m.style == "dots" then
        local n = math.floor(w / 20)
        for i = 0, n do
            local on = i / n <= frac and frac > 0
            local r = on and 5 or 3
            p:rect(x + i * w / n - r, y - r, 2 * r, 2 * r, on and color or self.soft, r)
        end
    elseif m.style == "hatch" then
        p:rect(x, y - h / 2, w, h, self.sheet); p:part("hatch", x, y - h / 2, 0, 0, w, h); p:box(x, y - h / 2, w, h, 2.5, self.ink)
        if frac > 0 then p:rect(x, y - h / 2, w * frac, h, self.ink) end
    elseif m.style == "bars" then
        require("ms_papers").barcode(p, x, y - h / 2, w, h, frac, color, self.soft)
    elseif m.style == "redact" then -- blacked out, word by word
        p:rect(x, y + h / 2 - 2, w, 2, self.ink)
        local at, i = 0, 0
        while at < w * frac do
            i = i + 1
            local n = math.min(({ 64, 28, 90, 44, 72, 36 })[i % 6 + 1], w * frac - at)
            p:rect(x + at, y - h / 2, n, h - 4, color); at = at + n + 6
        end
    elseif m.style == "ticks" then
        p:rect(x, y - h / 2, w, h, self.soft)
        if frac > 0 then p:rect(x, y - h / 2, w * frac, h, color) end
        for i = 0, 10 do p:rect(x + i * (w - 2) / 10, y - h / 2 - (i % 5 == 0 and 5 or 0), 2, h + (i % 5 == 0 and 5 or 0), self.ink) end
    else
        if m.edge then p:rect(x - 2, y - h / 2 - 2, w + 4, h + 4, m.edge, h) end
        p:rect(x, y - h / 2, w, h, self.soft, h)
        if frac > 0 then
            p:rect(x, y - h / 2, math.max(h, w * frac), h, color, h)
            if m.shine then p:rect(x + 6, y - h / 2 + 3, math.max(1, w * frac - 12), 2.5, Theme.mix(color, "#FFFFFF", 0.45)) end
        end
    end
    if tip ~= false and bar ~= "plain" and m.tip then
        local r = m.tip
        local tx = x + r * 0.7 + (w - r * 1.4) * frac
        if t.emblem == self.own.emblem then p:blit("tip", tx - r, y - r, r / 36) else self:mark(p, "on", tx, y, r * 0.8) end
    end
end

-- Title of a widget. Returns how far down the words can start.
function K:head(p, w, title, right, o) return self.heading(self, p, w, title, right, o or {}) end
function K:say(p, text, x, base, w, lines, px, color, o) -- a few lines of plain words
    o = o or {}
    return p:flow({ { text, color or self.dim } }, x, base, w, px or 34, (px or 34) * 1.28, lines, { align = o.align })
end
function K:num(p, v, x, base, px, o)
    local q = Theme.copy(o or {})
    q.title, q.bold = not self.plain_numbers, self.num_bold or self.plain_numbers
    q.color = q.color or self.ink
    return p:put(v, x, base, px, q) + (self.plain_numbers and 10 or 0) -- slanted digits lean over
end
local function rankColors(k) return { k.hot, k.second, k.third, Theme.mix(k.hot, k.sheet, 0.42), Theme.mix(k.second, k.sheet, 0.42) } end

-- ---------------------------------------------------------------- the widgets
-- h: natural height at a natural width. min: the least width that reads well.
-- draw(p, k, w, h, app): p's 0,0 is the corner of the free paper.
local E = {}
Tabs.E = E

local function dayMark(k, p, d, x, y, r)
    if k.day and d.read and not d.gold and p.t.emblem == k.own.emblem then return k.day(p, d, x, y, r) end
    k:mark(p, d.read and (d.gold and "gold" or "on") or "off", x, y, r)
end

E.week_rewards = { h = 300, min = 640, draw = function(p, k, w, h, app)
    local week = Data.summary.rewards.weeks[1]
    local y = k:head(p, w, "This week", count(week.pages, "page", "pages") .. ", " .. duration(week.minutes * 60))
    local cw, r = w / 7, math.min(48, w / 7 * 0.34)
    for i, d in ipairs(week.days) do
        local x = (i - 0.5) * cw
        if d.today and k.today then p:rect(x - r - 20, y + 2, 2 * r + 40, 2 * r + 66, k.today, 22) end
        p:put(d.label, x, y + 38, 34, { align = "center", bold = d.today, color = d.today and k.hot or k.dim })
        dayMark(k, p, d, x, y + 56 + r, r)
    end
    local n = math.max(1, week.elapsed)
    p:runs({ { tostring(math.floor(week.pages / n + 0.5)) .. " pages", k.hot }, { " and ", k.ink }, { duration(week.minutes / n * 60), k.hot }, { " a day, on average", k.ink } },
        w / 2, y + 56 + 2 * r + 60, 35, { align = "center", w = w })
    p:zone(0, 0, w, h, function() app:editDayGoal() end)
end }

E.rewards = { h = 520, min = 640, draw = function(p, k, w, h, app)
    local R = Data.summary.rewards
    local y = k:head(p, w, "Rewards", w > 760 and "Weekly prize: read " .. count(R.need, "day", "days") or nil)
    local rows = math.min(5, #R.weeks)
    local left, right = 158, 92
    local cw = (w - left - right) / 7
    local rh = math.max(50, math.min(86, (h - y - 96) / rows))
    for i, d in ipairs(R.weeks[1].days) do p:put(d.label, left + (i - 0.5) * cw, y + 28, 30, { align = "center", color = k.dim }) end
    p:put("Prize", w - right / 2, y + 28, 30, { align = "center", color = k.dim, w = right })
    y = y + 40
    for i = 1, rows do
        local week = R.weeks[i]
        local cy = y + (i - 0.5) * rh
        if i == 1 and k.today then p:rect(-8, y + 2, w + 16, rh - 4, k.today, 14)
        elseif k.lines then p:rect(0, y + (i - 1) * rh, w, 1.6, k.lines) end
        local yy, mm, dd = week.days[1].date:match("(%d+)-(%d+)-(%d+)")
        p:put(i == 1 and "This week" or os.date("%b ", os.time{ year = yy, month = mm, day = dd, hour = 12 }) .. tonumber(dd), 0, cy + 11, 32, { color = i == 1 and k.hot or k.ink, w = left - 8 })
        local r = math.min(rh * 0.40, cw * 0.4)
        for j, d in ipairs(week.days) do dayMark(k, p, d, left + (j - 0.5) * cw, cy, r) end
        if week.prize then local s = math.min(rh * 0.92, 74) / 80; p:blit("prize", w - right / 2 - 40 * s, cy - 40 * s, s)
        else p:put(week.read .. "/" .. R.need, w - right / 2, cy + 11, 32, { align = "center", color = k.dim }) end
    end
    local t = p.t
    local noun = t.emblem == k.own.emblem and k.nouns or { Emblem.noun(t.emblem, 1), Emblem.noun(t.emblem, 2) }
    p:put(count(R.earned, noun[1], noun[2]) .. " earned, " .. count(R.gold, "goal", "goals") .. " met, " .. count(R.prizes, "prize", "prizes") .. " won",
        w / 2, y + rows * rh + 42, 33, { align = "center", color = k.hot, w = w })
    p:zone(0, 0, w, h, function() app:editDayGoal() end)
end }

E.badges = { h = function(w) return w >= 600 and 440 or 880 end, min = 460, draw = function(p, k, w, h, app)
    local list, n = Data.summary.badges, 0
    for _, b in ipairs(list) do if b.got > 0 then n = n + 1 end end
    local y = k:head(p, w, "Badges", n .. " of " .. #list)
    local cols = w >= 600 and 4 or 2
    local cw, rh = w / cols, (h - y) / math.ceil(#list / cols)
    local s = math.min(1, (rh - 74) / 120, cw / 150)
    for i, b in ipairs(list) do
        local x, by = ((i - 1) % cols + 0.5) * cw, y + math.floor((i - 1) / cols) * rh
        local on = b.got > 0
        p:blit(on and "seal" or "sealoff", x - 60 * s, by + 2, s)
        if on then
            local txt = tostring(b.got)
            local px = (#txt > 2 and 34 or 46) * s
            k:num(p, txt, x + (k.seal_dx or 0) * s, by + 2 + 60 * s + px * 0.35 + (k.seal_dy or 0) * s, px, { align = "center", color = k.seal_ink })
        end
        p:put(b.name, x, by + 120 * s + 36, 32, { align = "center", color = on and k.ink or k.dim, bold = on, w = cw - 10 })
        local unit = cw < 240 and b.unit:gsub(" in a day", ""):gsub(" by one author", " books") or b.unit
        p:put(b.next and (b.value .. " / " .. b.next .. " " .. unit) or (b.value .. " " .. unit), x, by + 120 * s + 68, 26, { align = "center", color = k.dim, w = cw - 10 })
    end
end }

E.streak = { h = 218, min = 260, draw = function(p, k, w, h)
    local s = Data.summary
    local y = k:head(p, w, "Streak", nil, { small = true })
    local nw = k:num(p, s.streak, 0, y + 96, 118, { w = w * 0.5 })
    p:put(s.streak == 1 and "day" or "days", nw + 14, y + 60, 38, { color = k.ink, w = w - nw - 14 })
    p:put("in a row", nw + 14, y + 98, 32, { color = k.dim, w = w - nw - 14 })
    p:put("Best " .. s.best_streak .. ", today " .. s.today_minutes .. "m", 0, y + 146, 31, { color = k.dim, w = w })
    if w > 380 then k:mark(p, "gold", w - 50, y + 62, 46) end
end }

-- One bar for each of list = { { label=, n= } }, in the theme's own way. hot: the one that stands out.
local function bars(p, k, w, h, y, list, hot)
    local count, max = #list, 1
    for _, d in ipairs(list) do max = math.max(max, d.n) end
    local base, bw = h - 40, w / count
    local clear = k.chart.top and math.min(26, bw * 0.42) * ((k.chart.lift or 1.2) + 0.6) + 2 or 9 -- what stands on top of a bar
    if type(k.chart.top) == "string" then clear = 2 * math.min(bw, 105) * (k.chart.width or 0.3) + 6 end
    local tall = base - y - 28 - clear
    local pts = {}
    for i, d in ipairs(list) do
        local x, bh = (i - 0.5) * bw, d.n > 0 and math.max(5, tall * d.n / max) or 2
        pts[i] = { x, base - bh }
        local col = i == hot and (k.chart.hot or k.hot) or k.chart.color or k.second
        if k.chart.style == "line" then -- drawn below
        elseif k.chart.style == "hatch" then
            local half = math.min(bw * 0.32, 38)
            if i == hot then p:rect(x - half, base - bh, 2 * half, bh, k.ink) else p:part("hatch", x - half, base - bh, i * 20, 0, 2 * half, math.min(200, bh)); p:box(x - half, base - bh, 2 * half, bh, 2.5, k.ink) end
        else
            local half = math.min(bw, 105) * (k.chart.width or 0.3)
            p:rect(x - half, base - bh, 2 * half, bh, col, k.chart.round or 0)
            if k.chart.bands then for yy = base - 14, base - bh + 6, -14 do p:rect(x - half, yy, 2 * half, 3.5, k.sheet) end end
            if k.chart.edge then p:box(x - half, base - bh, 2 * half, bh, 2, k.chart.edge) end
            if k.chart.top and d.n > 0 then local own = type(k.chart.top) == "string"; local r = own and math.min(bw, 105) * (k.chart.width or 0.3) or math.min(26, bw * 0.42); p:blit(own and k.chart.top or "tip", x - r, base - bh - r * (k.chart.lift or 1.2), r / 36) end
        end
        p:put(d.label, x, h - 6, 30, { align = "center", color = i == hot and k.hot or k.dim, bold = i == hot, w = bw })
    end
    if k.chart.style == "line" then
        p:line(pts, 2.5, k.dim)
        for i, d in ipairs(list) do k:mark(p, d.n > 0 and (i == hot and "gold" or "on") or "off", pts[i][1], pts[i][2], 14 + 14 * d.n / max) end
    elseif k.chart.base then p:rect(0, base, w, 2.5, k.chart.base) end
    for i, d in ipairs(list) do
        if d.n > 0 then p:put(d.n, pts[i][1], pts[i][2] - (k.chart.style == "line" and 34 or clear), 25, { align = "center", color = k.ink, w = bw }) end
    end
end
E.week = { h = 260, min = 380, draw = function(p, k, w, h)
    local list, total = {}, 0
    for i, d in ipairs(Data.summary.week) do total = total + d.minutes; list[i] = { label = d.label, n = d.minutes } end
    local y = k:head(p, w, k.short_names and w < 500 and "Minutes" or "Minutes this week", duration(total * 60), { small = true })
    bars(p, k, w, h, y, list, 7)
end }

-- ---- the month
local function theMonth(app) return Data.month(app.month or 0) end
local function monthName(m) return m.title .. (m.year ~= tonumber(os.date("%Y")) and " " .. m.year or "") end
E.month_stats = { h = function(w) return w >= 560 and 200 or 620 end, min = 250, draw = function(p, k, w, h, app)
    local m = theMonth(app)
    local wide = w >= 560
    for _, s in ipairs({ -1, 1 }) do
        local x = s < 0 and 30 or w - 30
        if not wide then p = p:inset(0, s < 0 and 74 or 0) end
        local live = s < 0 or m.offset < 0
        local col = live and k.hot or k.soft
        p:rect(x - 29, 9, 58, 58, col, 29); p:rect(x - 25, 13, 50, 50, k.sheet, 25)
        p:line({ { x - s * 6, 26 }, { x + s * 7, 38 }, { x - s * 6, 50 } }, 5, col)
        if live then p:zone(x - 50, -12, 100, 100, function() app:turnMonth(s) end) end
    end
    if not wide then p = p:inset(0, -74) end
    p:put(monthName(m), w / 2, 60, k.big, { title = true, bold = k.head_bold, align = "center", color = k.hot, w = wide and w - 150 or w })
    local facts = { { m.finished, "finished" }, { m.read, m.read == 1 and "book read" or "books read" }, { m.pages, "pages" }, { duration(m.secs), "of reading" } }
    if wide then
        for i, f in ipairs(facts) do
            local x = (i - 0.5) * w / 4
            k:num(p, f[1], x, 142, 58, { align = "center", w = w / 4 - 16 })
            p:put(f[2], x, 180, 32, { align = "center", color = k.dim, w = w / 4 - 10 })
            if i > 1 and k.lines then p:rect((i - 1) * w / 4, 96, 1.6, 84, k.lines) end
        end
    else
        local rh = (h - 150) / 4
        for i, f in ipairs(facts) do
            k:num(p, f[1], w / 2, 150 + (i - 1) * rh + rh * 0.52, 64, { align = "center", w = w })
            p:put(f[2], w / 2, 150 + (i - 1) * rh + rh * 0.52 + 38, 32, { align = "center", color = k.dim, w = w })
        end
    end
end }

E.calendar = { h = function(_, app) return 118 + #theMonth(app).weeks * 128 end, min = 640, stretch = true, draw = function(p, k, w, h, app)
    local m = theMonth(app)
    local y = k:head(p, w, "Reading calendar", count(m.days_read, "day", "days") .. " of reading")
    local cw = w / 7
    for i, l in ipairs(m.labels) do p:put(l, (i - 0.5) * cw, y + 26, 30, { align = "center", color = k.dim, bold = true }) end
    y = y + 38
    local rh = (h - y) / #m.weeks
    local style = k.cells
    if style.grid then
        for r = 0, #m.weeks do p:rect(0, y + r * rh, w, style.grid, style.line) end
        for i = 0, 7 do p:rect(i * cw - (i == 7 and style.grid or 0), y, style.grid, rh * #m.weeks, style.line) end
    end
    for r, week in ipairs(m.weeks) do
        for i, d in ipairs(week) do if d.n then
            local g = style.grid and 2 or 4
            local x, cy, bw, bh = (i - 1) * cw + g, y + (r - 1) * rh + g, cw - 2 * g, rh - 2 * g
            if d.today then p:rect(x, cy, bw, bh, style.today, style.round)
            elseif not style.grid then p:rect(x, cy, bw, bh, d.future and style.future or style.fill, style.round) end
            local n = #d.books
            if n > 0 then
                local ch = bh - 10
                local cwid = math.min(ch * 0.66, bw - (n > 1 and 34 or 12))
                ch = math.min(ch, cwid * 1.52)
                local cx, top = x + (bw - cwid) / 2, cy + (bh - ch) / 2
                if n > 1 then p:cover(d.books[2].book, cx + 13, top, cwid, ch, k.gray); cx = cx - 10 end
                p:cover(d.books[1].book, cx, top, cwid, ch, k.gray)
                if n > 2 then p:rect(x + bw - 44, cy, 44, 32, k.hot, 10); p:put("+" .. n - 2, x + bw - 22, cy + 24, 24, { align = "center", bold = true, color = Theme.on(k.hot) }) end
                if d.finished then k:mark(p, "gold", x + bw - 20, cy + bh - 20, 22) end
                p:zone(x, cy, bw, bh, function() app:showDay(d) end)
                local nw = p:width(tostring(d.n), 26, { bold = true })
                p:rect(x, cy, nw + 14, 32, k.sheet, 6)
            end
            p:put(d.n, x + 7, cy + 25, 26, { bold = true, color = d.today and k.hot or d.future and Theme.mix(k.sheet, k.dim, 0.6) or k.ink })
        end end
    end
end }

E.month_books = { h = function(w) return w >= 420 and 330 or 1000 end, min = 200, stretch = true, draw = function(p, k, w, h, app)
    local m = theMonth(app)
    local list = m.books
    local wide = w >= 420
    local y = k:head(p, w, wide and "Books in " .. m.title or "Books", #list > 0 and wide and count(#list, "book", "books") or nil)
    if #list == 0 then k:say(p, "Nothing read this month yet.", 0, y + 40, w, 4, 36) return end
    local cols, cw, ch, rh
    if wide then ch = h - y - 48; cw = ch / 1.5; cols = math.floor((w + 14) / (cw + 14)); rh = h - y
    else cols = w > 300 and 2 or 1; cw = math.min(170, (w - 14 * (cols - 1)) / cols); ch = cw * 1.5; rh = ch + 58 end
    local rows = wide and 1 or math.max(1, math.floor((h - y) / rh))
    local left = wide and 0 or (w - cols * cw - (cols - 1) * 14) / 2
    for i = 1, math.min(#list, cols * rows) do
        local e = list[i]
        local x, cy = left + (i - 1) % cols * (cw + 14), y + math.floor((i - 1) / cols) * rh
        p:cover(e.book, x, cy, cw, ch, k.gray)
        p:put(e.finished and "Finished" or e.secs >= 60 and duration(e.secs) or "Read", x + cw / 2, cy + ch + 34, 28, { align = "center", color = e.finished and k.hot or k.dim, w = cw + 10 })
        p:zone(x, cy, cw, ch, function() app:openBook(e.book) end, function() app:bookOptions(e.book) end)
    end
end }

-- ---- the reader
E.profile = { h = function(w) return w < 800 and 312 or 262 end, min = 620, draw = function(p, k, w, h, app)
    local pr = Data.summary.profile
    local x, a = w / 2, "center"
    p:put(k.profile_says, x, 34, 34, { align = a, color = k.dim, w = w })
    local tw = p:width(pr.title, 88, { title = true, bold = k.head_bold })
    p:put(pr.title, x, 114, math.max(40, 88 * math.min(1, (w - 165) / tw)), { title = true, bold = k.head_bold, align = a, color = k.hot, w = w - 150 })
    for _, sx in ipairs({ 36, w - 36 }) do k:mark(p, "gold", sx, 86, 34) end
    local change = W.changeLine()
    local last = p:flow({ { table.concat(pr.lines, " "), k.ink } }, x, 172, w, 36, 45, change and 3 or 4, { align = a })
    if change and last + 50 < h + 8 then p:flow({ { change, k.dim } }, x, last + 50, w, 31, 36, 1, { align = a }) end
    p:zone(0, 0, w, h, function() app:showProfile() end)
end }
E.month_goals = { h = 230, min = 270, draw = function(p, k, w, h, app)
    local s = Data.summary
    local y = k:head(p, w, os.date(w < 340 and "%b" or "%B") .. " goals", nil, { small = true })
    local rows, g = {}, s.goal
    if g.books then rows[#rows + 1] = { "Books", s.finished_month, g.books } end
    if g.pages then rows[#rows + 1] = { "Pages", s.month_pages, g.pages } end
    if g.minutes then rows[#rows + 1] = { "Minutes", s.month_minutes, g.minutes } end
    p:zone(0, 0, w, h, function() app:editGoals() end)
    if #rows == 0 then k:say(p, "Tap to set a goal for books, pages or minutes.", 0, y + 36, w, 4, 33) return end
    local rh = math.min(74, (h - y) / #rows)
    for i, r in ipairs(rows) do
        local by = y + (i - 1) * rh
        local rw = p:put(r[2] .. " / " .. r[3], w, by + 28, 30, { align = "right", color = r[2] >= r[3] and k.hot or k.dim, w = w * 0.6 })
        p:put(r[1], 0, by + 28, 30, { color = k.ink, w = w - rw - 10 })
        k:meter(p, 0, by + 48, w, r[2] / r[3], rankColors(k)[i])
    end
end }
E.year_goal = { h = 230, min = 270, draw = function(p, k, w, h, app)
    local s = Data.summary
    local y = k:head(p, w, os.date("%Y") .. " goal", nil, { small = true })
    local goal = s.year_goal
    p:zone(0, 0, w, h, function() app:editGoals() end)
    local nw = k:num(p, s.finished_year, 0, y + 82, 100, { w = w * 0.45 })
    if not goal then
        p:put(s.finished_year == 1 and "book so far" or "books so far", nw + 14, y + 50, 32, { color = k.ink, w = w - nw - 14 })
        p:put("Tap to set a goal", nw + 14, y + 86, 30, { color = k.dim, w = w - nw - 14 })
        return
    end
    p:put("of " .. goal .. " books", nw + 14, y + 50, 34, { color = k.ink, w = w - nw - 14 })
    p:put(s.finished_year >= goal and "You did it!" or goal - s.finished_year .. " to go", nw + 14, y + 86, 30, { color = k.dim, w = w - nw - 14 })
    k:meter(p, 0, y + 126, w, s.finished_year / goal, k.hot)
end }
E.totals = { h = 290, min = 330, draw = function(p, k, w, h, app)
    local s = Data.summary
    local y = k:head(p, w, "Totals", W.PERIOD[s.period], { small = true })
    local rh = (h - y) / 4
    for i, r in ipairs({ { "Books read", s.finished }, { "Pages", s.total_pages }, { "Time", duration(s.total_time) }, { "Average rating", s.avg_rating and string.format("%.1f", s.avg_rating) or "–" } }) do
        local b = y + (i - 0.5) * rh + 10
        local rw = p:put(r[2], w, b, 38, { align = "right", bold = true, color = k.hot, w = w * 0.5 })
        local lw = p:put(r[1], 0, b, 34, { color = k.ink, w = w - rw - 20 })
        for x = lw + 12, w - rw - 14, 12 do p:rect(x, b - 3, 3, 3, k.dim, 1) end
    end
    p:zone(0, 0, w, h, function() app:cyclePeriod() end)
end }
local function rankNote() return Data.summary.from_reading and "Reading now" or W.PERIOD[Data.summary.period] end
E.genres = { h = function(w) return w > 560 and 285 or 345 end, min = 400, draw = function(p, k, w, h, app)
    local y = k:head(p, w, "Most-read genres", w > 620 and rankNote() or nil, { small = true })
    local list, total = Data.summary.genres, 0
    p:zone(0, 0, w, h, function() app:showGenres() end)
    if #list == 0 then k:say(p, "Your genres appear once you finish a book with genre tags.", 0, y + 36, w, 4, 34) return end
    local n = math.min(5, #list)
    for i = 1, n do total = total + list[i].n end
    -- one band, shared out
    local cols, x = rankColors(k), 0
    p:rect(-2, y + 4, w + 4, 48, k.band_edge or k.ink, k.meters.style == "hatch" and 0 or 10)
    for i = 1, n do local bw = list[i].n / total * w; p:rect(x, y + 6, bw - (i < n and 3 or 0), 44, cols[i], i == 1 and 0 or 0); x = x + bw end
    y = y + 66
    local rows, two = n, w > 560
    if two then rows = math.ceil(n / 2) end
    local rh = math.min(56, (h - y) / rows)
    for i = 1, n do
        local c, r = two and math.floor((i - 1) / rows) or 0, (i - 1) % rows
        local lx, lw = c * w / 2 + (c > 0 and 20 or 0), two and w / 2 - 20 or w
        local b = y + r * rh + rh * 0.5 + 11
        p:rect(lx, b - 23, 24, 24, cols[i], 6)
        local rw = p:put(list[i].n, lx + lw, b, 34, { align = "right", bold = true, color = k.ink })
        p:put(list[i].name, lx + 36, b, 34, { color = k.ink, w = lw - 46 - rw })
    end
end }
-- of: whose list, when it is not the summary's
local function ranking(title, key, empty, pct, of)
    return { h = 285, min = 400, draw = function(p, k, w, h, app)
        local y = k:head(p, w, title, not of and w > 620 and rankNote() or nil, { small = true })
        local list, sum, cols = (of and of(app) or Data.summary)[key], 0, rankColors(k)
        if not of then p:zone(0, 0, w, h, function() app:cyclePeriod() end) end
        if #list == 0 then k:say(p, empty, 0, y + 36, w, 4, 34) return end
        for _, e in ipairs(list) do sum = sum + e.n end
        local n = math.min(4, #list)
        local rh = (h - y) / n
        for i = 1, n do
            local b = y + (i - 1) * rh + math.min(32, rh * 0.5)
            local rw = p:put(pct and math.floor(100 * list[i].n / sum + 0.5) .. "%" or list[i].n, w, b, 33, { align = "right", bold = true, color = k.ink })
            local marks = p.t.bar == "symbols"
            p:put(list[i].name, 0, b, 33, { color = k.ink, w = marks and w * 0.46 or w - rw - 14 })
            if marks then k:meter(p, w * 0.49, b - 11, w * 0.51 - 74, list[i].n / list[1].n, cols[i], false, 14)
            else k:meter(p, 0, b + math.min(20, math.max(rh * 0.28, 7 + k.meters.h / 2)), w, list[i].n / list[1].n, cols[i], false) end
        end
    end }
end
E.authors = ranking("Top authors", "authors", "Your most-read authors will appear here.")
E.moods = ranking("Reading style", "moods", "Dark, cozy, whimsical? Finish a book to find out.", true)

Year.widgets(E, { bars = bars, ranking = ranking })

local function coverRow(title, filter, empty, stars)
    return { h = 262, min = 340, draw = function(p, k, w, h, app)
        local list = Shelf.select(Data.books, filter, "recent")
        local y = k:head(p, w, title, #list > 0 and w > 300 and count(#list, "book", "books") or nil, { small = true })
        p:zone(0, 0, w, h, function() app:openShelf(filter) end)
        if #list == 0 then k:say(p, empty, 0, y + 36, w, 4, 33) return end
        local ch = h - y - (stars and 34 or 4)
        local cw = ch / 1.5
        local n = math.max(1, math.floor((w + 12) / (cw + 12)))
        for i = 1, math.min(n, #list) do
            local x, b = (i - 1) * (cw + 12), list[i]
            p:cover(b, x, y, cw, ch, k.gray)
            p:zone(x, y, cw, ch, function() app:openBook(b) end, function() app:bookOptions(b) end)
            for s = 1, stars and b.rating or 0 do
                local r = math.min(12, cw / 11)
                p.c:star(p.ox + (x + cw / 2 + (s - (b.rating + 1) / 2) * r * 2.1) * p.k, p.oy + (y + ch + 20) * p.k, r * p.k, k.gold)
            end
        end
    end }
end
E.reading = coverRow("Reading now", "reading", "Nothing open right now.")
E.tbr = coverRow("To be read", "tbr", "Long-press any book on the shelf to add it to your TBR.")
E.favorites = coverRow("Favorites", "fav", "Books you rate highly land here. Long-press any book to add it yourself.", true)
-- One board of the reader's own shelf, books only.
E.shelf = { h = 390, min = 560, draw = function(p, k, w, h, app)
    local list, from = Shelf.mini()
    local y = k:head(p, w, "My shelf", #list > 0 and count(#list, "book", "books") or nil)
    local function menu() app.actions.miniShelf(app) end
    p:zone(0, 0, w, h, function() if #list > 0 then app:openShelf(from) else menu() end end, menu)
    if #list == 0 then return k:say(p, Shelf.miniEmpty(from), 0, y + 44, w, 4, 36) end
    local tall = math.floor((h - y - 52) * p.k)
    local wide = math.floor((w - 36) * p.k)
    local pages = Shelf.pack(list, wide, tall, 1, true)
    Shelf.drawRow(app.canvas, pages[1] and pages[1][1], p.ox + 18 * p.k, p.oy + y * p.k, wide, tall, function() p:part("plank", 0, y + tall / p.k - 5, 0, 0, w, 60) end)
end }
E.dnf = coverRow("Did not finish", "dnf", "No abandoned books. No judgment if that changes.")

-- ---- what usually lives on Home
E.clock = { h = 170, min = 420, draw = function(p, k, w)
    k:num(p, datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")), w / 2, 96, 104, { align = "center", color = k.hot, w = w })
    p:put(os.date("%A, %B ") .. tonumber(os.date("%d")), w / 2, 148, 38, { align = "center", color = k.dim, w = w })
end }
E.current = { h = 300, min = 520, draw = function(p, k, w, h, app)
    local b = Data.current()
    if not b then local y = k:head(p, w, "Reading now"); k:say(p, "No book on the go. Pick one from your next reads.", 0, y + 40, w, 3, 36) return end
    local ch = h
    p:cover(b, 0, 0, ch / 1.5, ch, k.gray)
    local x = ch / 1.5 + 30
    local q = Data.progress(b)
    p:put(b.status == "finished" and "Finished" or "Reading now", x, 30, 32, { color = k.dim })
    local last = p:title(b.title, x, 86, w - x, { 58, 50, 44, 38 }, 2, { title = true, bold = k.head_bold, color = k.hot })
    if b.authors[1] then p:put(b.authors[1], x, last + 44, 34, { color = k.ink, w = w - x }) end
    k:meter(p, x, h - 64, w - x, q, k.hot)
    p:put(math.floor(q * 100 + 0.5) .. "%" .. (b.pages and b.pages > 0 and ", page " .. math.max(1, math.floor(q * b.pages + 0.5)) .. " of " .. b.pages or ""), x, h - 8, 32, { color = k.dim, w = w - x })
    p:zone(0, 0, w, h, function() app:openBook(b) end, function() app:bookOptions(b) end)
end }
local function big(title, value, one, many)
    return { h = 180, min = 260, draw = function(p, k, w)
        local y = k:head(p, w, title, nil, { small = true })
        local v = Data.summary[value]
        local nw = k:num(p, v, 0, y + 90, 108, { w = w * 0.6 })
        p:put(v == 1 and one or many, nw + 16, y + 86, 38, { color = k.dim, w = w - nw - 16 })
    end }
end
E.today_time = big("Read today", "today_minutes", "minute", "minutes")
E.today_pages = big("Pages today", "today_pages", "page", "pages")
E.day_goal = { h = 170, min = 420, draw = function(p, k, w, h, app)
    local s = Data.summary
    local g = s.day_goal
    local got = g.unit == "pages" and s.today_pages or s.today_minutes
    local y = k:head(p, w, got >= g.n and "Goal met!" or "Today's goal", got .. " of " .. g.n .. (g.unit == "pages" and " pages" or " minutes"))
    k:meter(p, 0, y + 40, w, got / g.n, k.hot)
    p:zone(0, 0, w, h, function() app:editDayGoal() end)
end }
E.next_read = { h = function(w) return w > 700 and (Store.get("next_count", 1) > 1 and 310 or 226) or 236 end, min = 440, draw = function(p, k, w, h, app)
    local n = w > 700 and Store.get("next_count", 1) or 1
    local list, total = Core.recommend(Data.books, Store.get("next_offset", 0), n)
    local y = k:head(p, w, "Next read", total > n and "another" or nil)
    if total == 0 then k:say(p, "No unread books found in your library folder.", 0, y + 40, w, 3, 36) return end
    local ch, col = h - y, w / #list
    for i, r in ipairs(list) do
        local x, cw = (i - 1) * col, ch / 1.5
        p:cover(r.book, x, y, cw, ch, k.gray)
        local tx, tw = x + cw + 22, col - cw - 34
        local last = p:title(r.book.title, tx, y + 44, tw, { 46, 40, 34, 30 }, n > 1 and 3 or 2, { title = true, bold = k.head_bold, color = k.ink })
        p:flow({ { r.reason .. ".", k.dim } }, tx, last + 46, tw, 32, 38, n > 1 and 3 or last > y + 60 and 1 or 2)
        p:zone(x, y, col, ch, function() app:openBook(r.book) end, function() app:bookOptions(r.book) end)
    end
    if total > n then p:zone(w - 200, -20, 220, 90, function() app:another(n) end) end
end }

-- Plain words in the middle of a box, as large as fits.
local function centered(p, text, x, y, w, h, px, least, o)
    local count
    while true do
        local cur, gap = 0, p:width("a a", px, o) - 2 * p:width("a", px, o)
        count = 1
        for word in text:gmatch("%S+") do
            local ww = p:width(word, px, o)
            if cur > 0 and cur + gap + ww > w then cur, count = 0, count + 1 end
            cur = cur + (cur > 0 and gap or 0) + ww
        end
        if px <= least or count * px * 1.24 <= h then break end
        px = px - 2
    end
    p:flow({ { text, o.color } }, x + w / 2, y + h / 2 - (count - 1) * px * 0.62 + px * 0.33, w + 4, px, px * 1.24, count + 1, { align = "center", title = o.title })
end
E.quotes = { h = function(w) return w > 700 and 290 or 400 end, min = 420, draw = function(p, k, w, h, app)
    local Critter = require("ms_critter")
    local q = Critter.quote()
    local y = k:head(p, w, "Quote", "another")
    centered(p, "“" .. q[1] .. "”", 20, y, w - 40, h - y - 56, 52, 26, { title = true, color = k.ink })
    p:put(q[2], w / 2, h - 14, 32, { align = "center", color = k.dim, w = w - 20 })
    p:zone(-10, -10, w + 20, h + 20, function() Critter.nextQuote(app) end)
end }
E.critter = { h = 280, min = 520, draw = function(p, k, w, h, app)
    local Critter = require("ms_critter")
    local line = Critter.now()
    local size = math.min(h, 290, w * 0.36)
    Critter.draw(p.c, line.mood, p.ox - 6 * p.k, p.oy + (h - size) / 2 * p.k, size * p.k)
    local bx, by, bw, bh = size + 36, 14, w - size - 40, h - 28
    local edge, fill = k.hot, Theme.mix(k.sheet, k.hot, 0.1)
    local function tail(dx, color)
        local pts = { { bx + 6, by + bh * 0.42 + dx }, { bx - 26 + dx * 1.6, by + bh * 0.58 }, { bx + 6, by + bh * 0.68 - dx } }
        for i, q in ipairs(pts) do pts[i] = { p.ox + q[1] * p.k, p.oy + q[2] * p.k } end
        p.c:poly(pts, color)
    end
    p:rect(bx, by, bw, bh, edge, 30); tail(0, edge)
    p:rect(bx + 4, by + 4, bw - 8, bh - 8, fill, 27); tail(6, fill)
    centered(p, line.text, bx + 28, by + 14, bw - 56, bh - 28, 48, 26, { color = k.ink })
    local function menu() require("ms_actions").friend(app) end
    p:zone(-10, 0, size + 30, h, function() Critter.chat(app) end, menu)
    p:zone(bx, 0, bw, bh + 14, function() Critter.again(app) end, menu)
end }
E.plant = { h = 320, min = 420, draw = function(p, k, w, h, app)
    local Care = require("ms_care")
    local s = Care.plant()
    local size = math.min(h, 330, w * 0.46)
    Care.draw(p.c, s, p.ox - 4 * p.k, p.oy + (h - size) / 2 * p.k, size * p.k)
    local x = size + 14
    local tw = w - x - 6
    local title, how = "A little plant", "Water it every day and watch it grow."
    if s then title, how = Care.words(s) end
    local label, act = Care.button(s)
    local foot = label and 84 or 0
    centered(p, title, x, 6, tw, 76, w > 700 and 50 or 40, 28, { title = true, color = k.hot })
    centered(p, how, x, 84, tw, h - 92 - foot, w > 700 and 40 or 34, 24, { color = k.ink })
    local function menu() Care.about(app) end
    p:zone(-10, 0, w + 20, h, menu, menu)
    if label then
        local bw = math.min(tw, w > 700 and 360 or 300)
        local bx = x + (tw - bw) / 2
        p:rect(bx, h - 74, bw, 64, k.hot, 32)
        p:put(label, bx + bw / 2, h - 30, 34, { align = "center", bold = true, color = Theme.on(k.hot), w = bw - 30 })
        p:zone(bx, h - 82, bw, 80, function() act(app) end, menu)
    end
end }

-- ---------------------------------------------------------------- where things go
local function natural(id, w, app) local e = E[id]; local h = e.h; return type(h) == "function" and h(w, app) or h end
local function padOf(k, kind) local q = k.pads[kind] or { 0, 0, 0, 0 }; return q[1] + q[3], q[2] + q[4] end

-- A theme's own arrangement: rows of { weight, item, item }, an item being
-- { id, share, kind=, tilt= } or { col = share, item, item }. What's switched off closes up.
local function byPlan(k, plan, on, region)
    local boxes, gap = {}, k.gap
    local function keep(item)
        if item.col then
            local out = { col = item.col }
            for _, i in ipairs(item) do if on[i[1]] then out[#out + 1] = i end end
            return #out > 0 and out or nil
        end
        return on[item[1]] and item or nil
    end
    local rows, total = {}, 0
    for _, r in ipairs(plan) do
        local out = { r[1] }
        for i = 2, #r do out[#out + 1] = keep(r[i]) end
        if #out > 1 then rows[#rows + 1] = out; total = total + r[1] end
    end
    local room = region[4] - gap * (#rows - 1)
    -- with few widgets left they needn't fill the page
    local full = 0
    for _, r in ipairs(plan) do full = full + r[1] end
    local unit = room / math.max(total, full * 0.72)
    local y = region[2]
    for _, r in ipairs(rows) do
        local h, share, x = r[1] * unit, 0, region[1]
        for i = 2, #r do share = share + (r[i].col or r[i][2]) end
        local wide = region[3] - gap * (#r - 2)
        for i = 2, #r do
            local it = r[i]
            local w = wide * (it.col or it[2]) / share
            if it.col then
                local sum, cy = 0, y
                for _, q in ipairs(it) do sum = sum + q[2] end
                for _, q in ipairs(it) do
                    local ch = (h - gap * (#it - 1)) * q[2] / sum
                    boxes[#boxes + 1] = { id = q[1], x = x, y = cy, w = w, h = ch, kind = q.kind or k.kind, tilt = q.tilt }
                    cy = cy + ch + gap
                end
            else boxes[#boxes + 1] = { id = it[1], x = x, y = y, w = w, h = h, kind = it.kind or k.kind, tilt = it.tilt } end
            x = x + w + gap
        end
        y = y + h + gap
    end
    return { boxes }
end
-- The reader's own choice and order: rows top to bottom, as many pages as it takes.
local function inOrder(k, rows, region, app)
    local gap = k.gap
    local function measure(row)
        local w = (region[3] - gap * (#row - 1)) / #row
        local h = 0
        for _, id in ipairs(row) do
            local px, py = padOf(k, k.kinds and k.kinds[id] or k.kind)
            local iw = w - px
            local s = math.min(1, iw / E[id].min)
            h = math.max(h, natural(id, iw / s, app) * s + py)
        end
        return w, h
    end
    local function pack(least)
        local pages, cur, used = {}, {}, 0
        for _, row in ipairs(rows) do
            local w, h = measure(row)
            if #cur > 0 and used + h * least > region[4] then pages[#pages + 1] = cur; cur, used = {}, 0 end
            cur[#cur + 1] = { ids = row, w = w, h = h }
            used = used + h * least + gap
        end
        if #cur > 0 then pages[#pages + 1] = cur end
        return pages
    end
    local pages = pack(Store.get("one_screen", true) and 0.74 or 0.95)
    local out = {}
    for _, pg in ipairs(pages) do
        local sum, boxes, y = 0, {}, region[2]
        for _, r in ipairs(pg) do sum = sum + r.h end
        local s = math.min(1.15, (region[4] - gap * (#pg - 1)) / sum)
        for _, r in ipairs(pg) do
            for i, id in ipairs(r.ids) do boxes[#boxes + 1] = { id = id, x = region[1] + (i - 1) * (r.w + gap), y = y, w = r.w, h = r.h * s, kind = k.kinds and k.kinds[id] or k.kind } end
            y = y + r.h * s + gap
        end
        out[#out + 1] = boxes
    end
    return out
end

local function drawBox(p, k, b, app)
    -- step aside for the flowers in the page's corner
    if k.corner and b.kind == "none" and b.x <= k.region[1] and b.y + b.h > k.region[2] + k.region[4] - 60 then b.x, b.w = b.x + k.corner, b.w - k.corner end
    local function inside(q, x, y, w, h)
        local ix, iy, iw, ih = k:paper(q, b.kind, x, y, w, h)
        local e = E[b.id]
        local ink = k
        if k.on_paper and k.on_paper[b.kind] then ink = setmetatable(Theme.copy(k.on_paper[b.kind]), { __index = k }); ink.on_paper = nil end
        if k.tones and k.tones[b.id] then ink = setmetatable(Theme.copy(k.tones[b.id]), { __index = k }) end
        local t, own = p.t, k.own
        if t.card ~= own.card and (b.kind ~= "none" or k.poster or t.card_style ~= own.card_style) then -- the reader's own card color: keep the words readable on it
            local lum, on = Theme.lum(t.card), Theme.on(t.card)
            local function clear(c, instead) return math.abs(Theme.lum(c) - lum) > 70 and c or instead end
            ink = setmetatable({ sheet = t.card, ink = clear(ink.ink, on), hot = clear(ink.hot, on), dim = clear(ink.dim, Theme.mix(t.card, on, 0.75)), soft = Theme.mix(t.card, on, 0.2), lines = Theme.mix(t.card, on, 0.3), today = Theme.mix(t.card, on, 0.12) }, { __index = ink })
        end
        -- as large as it can be; some widgets change shape with their width
        local s = k.max_size or 1.2
        while s > 0.3 and (iw / s < e.min or natural(b.id, iw / s, app) * s > ih) do s = s - 0.02 end
        local nh = natural(b.id, iw / s, app)
        local h2 = e.stretch and ih / s or math.min(ih / s, nh * 1.25)
        local top = b.kind == "none" and 0 or math.min(8, (ih - h2 * s) / 2)
        local draw = k.draws and k.draws[b.id] or e.draw -- a theme can have its own way of saying it
        draw(q:inset(ix, iy + top, s), ink, iw / s, h2, app)
    end
    if b.tilt then
        if b.w > 640 then b.tilt = b.tilt > 0 and 0.6 or -0.6 end
        p:tilt(b.tilt, b.x, b.y, -30, -30, b.w + 60, b.h + 60, {}, function(q) inside(q, 0, 0, b.w, b.h) end)
        if k.tape then p:blit("tape", b.x + b.w / 2 - 80, b.y - 30) end
    else inside(p, b.x, b.y, b.w, b.h) end
end

-- ---------------------------------------------------------------- the bookshelf
local function pager(p, k, app, x, y)
    if app.pages < 2 then return end
    local tw = p:put("page " .. app.page .. " of " .. app.pages, x, y + 11, 34, { align = "center", color = k.page_ink })
    for _, s in ipairs({ -1, 1 }) do
        local live = s < 0 and app.page > 1 or s > 0 and app.page < app.pages
        local cx = x + s * math.max(150, tw / 2 + 54)
        local fill = live and (p.t.btn or k.btn) or Theme.mix(k.btn, k.wall, 0.7)
        p:rect(cx - 32, y - 32, 64, 64, fill, 32)
        p:line({ { cx - s * 6, y - 14 }, { cx + s * 8, y }, { cx - s * 6, y + 14 } }, 6, live and (p.t.btn_text or k.btn_ink) or k.wall)
        p:zone(cx - 70, y - 54, 140, 108, function() if s < 0 then app:onPrevPage() else app:onNextPage() end end)
    end
end
local function pill(p, k, label, x, y, on, tap)
    local w = p:width(label, 33) + 34
    if on then p:rect(x, y - 36, w, 52, p.t.btn or k.btn, k.pill)
    elseif k.pill_line then p:rect(x, y - 36, w, 52, k.pill_line, k.pill); p:rect(x + 2.5, y - 33.5, w - 5, 47, k.pill_fill, math.max(0, k.pill - 2)) end
    p:put(label, x + 17, y, 33, { color = on and (p.t.btn_text or k.btn_ink) or k.pill_ink })
    p:zone(x - 3, y - 48, w + 6, 76, tap)
    return w
end
local function bookshelf(p, k, app, c)
    local x0, y0, w, h = k.region[1], k.region[2], k.region[3], k.region[4]
    local x, y = x0, y0 + 42
    local top_y = y
    for _, f in ipairs(Shelf.FILTERS) do
        local label = f.name .. " " .. Shelf.count(f.id)
        local lw = p:width(label, 33) + 34
        if x + lw > x0 + w then x, y = x0, y + 62 end
        pill(p, k, label, x, y, not app.query and app.filter == f.id, function() app:setFilter(f.id) end)
        x = x + lw + 10
    end
    if y > top_y then x = x + 26 else x, y = x0, y + 62 end -- share the second line when the filters needed one
    local series = app.filter == "series" and not app.query
    local list = app.query and Core.search(Data.books, app.query) or series and Shelf.allSeries() or Shelf.select(Data.books, app.filter)
    local style = Store.get("shelf_style", "random")
    local styles, sorts = Shelf.STYLES, { recent = "Newest", title = "Title", author = "Author" }
    local function control(label, on, tap)
        local lw = p:width(label, 33) + 34
        if x > x0 and x + lw > x0 + w then x, y = x0, y + 62 end
        x = x + pill(p, k, label, x, y, on, tap) + 10
    end
    if app.picked then
        control(app.picked.n .. " selected", true, function() app.actions.picked(app) end)
        control("What to do…", false, function() app.actions.picked(app) end)
        control("Select all", false, function() app:pickAll(list) end)
        control("Cancel", false, function() app:endPick() end)
    elseif app.query then
        control(Shelf.queryLabel(app.query) .. ": " .. #list .. " found", true, function() app.actions.search(app) end)
        control("Clear", false, function() app:search(nil) end)
    else control("Search", false, function() app.actions.search(app) end) end
    if not app.picked then -- while selecting, nothing else to press
        if not series then control("View: " .. styles[style], false, function() app.actions.shelfStyle(app) end) end
        if not app.query then control("Sort: " .. sorts[Store.get("shelf_sort", "recent")], false, function() app.actions.shelfSort(app) end) end
        if style == "random" and not series and not app.query then control("Shuffle", false, function() Store.set("shelf_seed", Store.get("shelf_seed", 1) + 1); app:refresh() end) end
    end
    y = y + 44
    app.pages = 1
    if #list == 0 then
        app.page = 1
        local bx, by, bw = k:paper(p, k.kind, x0 + 40, y + 60, w - 80, 260)
        if k.kind == "none" then bx, by, bw = x0 + 60, y + 90, w - 120 end
        k:say(p, app.query and "Nothing found. Try part of a title, an author, a series or a genre." or Shelf.EMPTY[app.filter] or "No books here yet.", bx + bw / 2, by + 90, bw - 40, 4, 42, k.poster and k.page_ink or k.ink, { align = "center" })
        return
    end
    local n = Store.get("shelf_rows", 3)
    local bottom = y0 + h
    local function fit(room) local rh = (room - y) / n; return rh, math.floor((rh - 62) * p.k) end
    if series then
        n = math.min(n, 4)
        app.pages = math.ceil(#list / n)
        app.page = math.min(app.page, app.pages)
        local rh = ((app.pages > 1 and bottom - 78 or bottom) - y) / n
        for i = 1, n do
            local s = list[(app.page - 1) * n + i]
            local top = y + (i - 1) * rh
            local tall = math.floor((rh - 112) * p.k)
            local function plank() p:part("plank", x0 - 6, top + 62 + tall / p.k - 5, 0, 0, w + 12, 60) end
            if s then
                local note = Shelf.seriesNote(s)
                local nw = p:put(note, x0 + w - 12, top + 42, 32, { align = "right", color = k.page_ink })
                p:put(s.name, x0 + 12, top + 42, 42, { title = true, bold = k.head_bold, color = k.page_ink, w = w - 60 - (nw or 200) })
                p:zone(x0, top - 6, w, 62, function() app.actions.series(app, s.key) end)
                Shelf.seriesRow(c, s, p.ox + (x0 + 12) * p.k, p.oy + (top + 62) * p.k, math.floor((w - 24) * p.k), tall, plank, i)
            else plank() end
        end
        pager(p, k, app, x0 + w / 2, bottom - 34)
        return
    end
    local rh, px = fit(bottom)
    local wide = math.floor((w - 24) * p.k)
    local pages = Shelf.pack(list, wide, px, n)
    if #pages > 1 then rh, px = fit(bottom - 78); pages = Shelf.pack(list, wide, px, n) end
    app.pages = #pages
    app.page = math.min(app.page, app.pages)
    for i = 1, n do
        local row, top = pages[app.page][i], y + (i - 1) * rh
        Shelf.drawRow(c, row, p.ox + (x0 + 12) * p.k, p.oy + (top + 12) * p.k, wide, px, function() p:part("plank", x0 - 6, top + 12 + px / p.k - 5, 0, 0, w + 12, 60) end)
    end
    pager(p, k, app, x0 + w / 2, bottom - 34)
end

-- ---------------------------------------------------------------- one page
function Tabs.on(app)
    local t = Store.theme()
    if Tabs.broken or not Scene.wanted() or not Scene.has(t) or not kits()[t.style] then return false end
    local w, h = app.body.dimen.w, app.body.dimen.h
    local dh = h / (w / 1264)
    return dh >= (Draw.short(app) and 1200 or 1345) and dh <= Scene.TALLEST
end

function Tabs.draw(app, c)
    local t = c.theme
    local kit = kits()[t.style]
    local gothic = t.style == "gothic"
    local p, _, def = Draw.begin(app, c, Scene, "inner", (gothic and "iback" or require("ms_scenes")[t.style].iback or "back"), t.style ~= "plain" and "inner")
    local k = kit.make(p, Theme)
    if p.short then
        kits().compact(t.style, k)
        if p.extra and p.extra > 0 then local g = k.region; k.region = { g[1], g[2], g[3], g[4] + p.extra } end
    end
    if app.tab == "shelf" and k.shelf_region then local g = k.shelf_region; k.region = { g[1], g[2], g[3], g[4] + (p.short and p.extra and p.extra > 0 and p.extra or 0) } end
    local month = k.plans.month
    month[#month + 1] = { p.short and 108 or 84, { "year_link", 1, kind = "none" } }
    setmetatable(k, K)
    k.own = Theme.byStyle(t.style)
    local base = app.tab == "home" and 1 or 0
    local index = 1
    for i, tab in ipairs(Store.TABS) do if tab[1] == app.tab then index = i end end
    if index > 1 or base > 0 then
        local at = not (p.short and p.short.strip) and k.tabon and k.tabon(index) -- a strip brings its own
        if at then p:blit(at[1], at[2], at[3] + (p.short and p.short.grow and p.extra or 0)) end
    end
    if k.strong or k.grow then p.strong, p.grow = k.strong, k.grow end
    do
    end
    local year = app.tab == "month" and app.year
    k.header(k, p, year and "year" or app.tab, index)
    if app.tab == "shelf" then bookshelf(p, k, app, c)
    else
        if k.poster then k:sheetUp(p) end
        W.skip = base > 0 and Scene.TELLS or nil
        local rows = {}
        for _, r in ipairs(year and { Year.IDS } or W.rows(app.tab)) do
            local out = {}
            for _, id in ipairs(r) do if E[id] then out[#out + 1] = id end end
            if #out > 0 then rows[#rows + 1] = out end
        end
        W.skip = nil
        local pages
        if #rows == 0 then pages = {}
        elseif year or base == 0 and Store.usual(app.tab) then
            local on = {}
            for _, r in ipairs(rows) do for _, id in ipairs(r) do on[id] = true end end
            local plan = year and Year.plan(k, p.short) or k.plans[app.tab]
            if plan.pages then -- more room for each widget, on two pages
                pages = {}
                local g = k.region
                for _, part in ipairs(plan.pages) do
                    local boxes = byPlan(k, part, on, { g[1], g[2], g[3], g[4] - 84 })[1]
                    if #boxes > 0 then pages[#pages + 1] = boxes end
                end
            else pages = byPlan(k, plan, on, k.region) end
        else
            pages = inOrder(k, rows, k.region, app)
            if #pages + base > 1 then
                local g = k.region
                pages = inOrder(k, rows, { g[1], g[2], g[3], g[4] - 84 }, app)
            end
        end
        app.pages = base + math.max(1, #pages)
        app.page = math.max(base + 1, math.min(app.page, app.pages))
        if #pages == 0 then
            local g = k.region
            k:say(p, "This page has no widgets yet. Long-press the screen and choose Widgets to add some.", g[1] + g[3] / 2, g[2] + 200, g[3] - 160, 4, 44, k.page_ink, { align = "center" })
        else
            for _, b in ipairs(pages[app.page - base]) do drawBox(p, k, b, app) end
        end
        pager(p, k, app, k.region[1] + k.region[3] / 2, k.region[2] + k.region[4] - 34)
    end
    Draw.around(p, app, def, index)
end

function Tabs.render(app, c)
    local ok, err = xpcall(function() Tabs.draw(app, c) end, debug.traceback)
    if ok then return true end
    logger.err("MoodyShelf: themed page:", err)
    W.skip = nil
    Tabs.broken = true
    Scene.free(app, "inner")
    c.zones, c.pen = {}, nil
    return false
end

return Tabs
