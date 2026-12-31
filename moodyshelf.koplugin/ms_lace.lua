--[[ Black Lace: a dressing table in blush, black lace and red lipstick.
Like ms_crafts.lua: the picture Home, the kit for the other tabs, and the shorter pages for
inside Simple UI. Places are on a 1264 x 1680 page. ]]
local datetime = require("datetime")
local Data = require("ms_data")
local M = { scenes = {}, kits = {}, compact = {} }
local BLACK, BLUSH, WINE, RED, GOLD, ROSE = "#1B1216", "#F6A2B7", "#A80334", "#CD013A", "#DB962B", "#CE184C"
local function time() return datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")) end
local function date() return os.date("%A, %B ") .. tonumber(os.date("%d")) end
local function plural(n, one, many) return n == 1 and one or many end
local function along(q, list) for _, e in ipairs(list) do if q <= e[1] then return e[2] end end return list[#list][2] end
local function hour() return tonumber(os.date("%H")) end
local function night() return hour() >= 17 or hour() < 5 end

-- The five tabs: words on black, the one that's open on a blush ribbon. y: where the black begins.
local function words(p, on, tabs, zone, y)
    for i, tab in ipairs(tabs) do
        local x = 126 + (i - 1) * 253
        if i == on then p:rect(x - 108, y + 18, 216, 60, BLUSH, 30) end
        p:put(tab[2], x, y + 61, 40, { align = "center", w = i == on and 188 or 230, title = true, color = i == on and BLACK or BLUSH })
        zone(x - 126, y - 14, 253, 112, tab[1])
    end
end

-- ---- things that fill up
-- A string of pearls, w wide, its middle on y. q: 0 to 1; the clasp is gold when the string is full.
local function pearls(p, x, y, w, q)
    local n = math.max(3, math.floor((w - 104) / 41))
    local step = (w - 104) / n
    local lit = q >= 1 and n or math.min(n - 1, math.floor(n * q + 0.0001))
    if q > 0 then lit = math.max(1, lit) end
    p:rect(x, y - 1, w - 92, 2.5, "#A95D5F")
    p:rect(x - 8, y - 8, 16, 16, "#98610E", 8); p:rect(x - 5, y - 5, 10, 10, "#F7CA75", 5)
    for i = 0, n - 1 do
        p:blit(i >= lit and "nopearl" or i % 7 == 3 and "pearl2" or "pearl", x + 8 + i * step + step / 2 - 20, y - 20)
    end
    p:blit(q >= 1 and "clasp" or "noclasp", x + w - 92, y - 40)
end
-- A corset: one more cross of ribbon for every day in a row, and a bow when there is no room for more.
local function lacing(p, x, y, w, days, ribbon, hole, faint)
    local n = math.max(3, math.floor((w - 40) / 46))
    local step, half = (w - 40) / n, 19
    local laced = math.min(n, days)
    for i = laced, n - 1 do
        local a, b = x + i * step, x + (i + 1) * step
        p:line({ { a, y - half }, { b, y + half } }, 2, faint); p:line({ { a, y + half }, { b, y - half } }, 2, faint)
    end
    for i = 0, laced - 1 do
        local a, b = x + i * step, x + (i + 1) * step
        p:line({ { a, y - half }, { b, y + half } }, 7, ribbon); p:line({ { a, y + half }, { b, y - half } }, 7, ribbon)
    end
    for i = 0, n do
        for _, s in ipairs({ -1, 1 }) do p:rect(x + i * step - 6, y + s * half - 6, 12, 12, hole, 6); p:rect(x + i * step - 2.5, y + s * half - 2.5, 5, 5, BLACK, 2.5) end
    end
    if days > 0 then -- tied off where it ends
        require("ms_emblem").draw(p.c, "bow", p.ox + (x + laced * step + 4) * p.k, p.oy + y * p.k, 24 * p.k, { color = ribbon, color2 = ribbon, detail = hole })
    end
end

-- ================================================================ Home
M.scenes.lace = { art = true, iback = "iback", chrome = { 588, 22 }, menu_at = { 632, 62 }, close_at = { 1200, 62 },
    lines = { "Well, well. Someone stayed up late.", "You’re trouble. I like it.", "Good girl.", "Same time tomorrow?" },
    fonts = { main = { "Elsie-Regular.ttf", "CormorantGaramond-SemiBoldItalic.ttf" }, script = { "Parisienne-Regular.ttf", "CormorantGaramond-SemiBoldItalic.ttf" } },
    families = { { "accent", 343, 14, 0.86, "#A80334" }, { "accent3", 37, 9, 0.4, "#DB962B" } },
    battery = { 32, 80, 36, "#FFF4EC", "left", plate = { BLACK, GOLD } }, more = { 1214, 1150, WINE, "#FFF4EC" }, clock_at = { 536, 296, 528, 244 } }
local S = M.scenes.lace
function S.clock(p)
    local h, HOT = hour(), p:col("accent", WINE)
    p:put(date(), 800, 346, 36, { color = HOT, align = "center", w = 400 })
    p:put(time(), 800, 460, 132, { title = true, face = "script", color = p:col("text", BLACK), align = "center", w = 480 })
    p:put(h < 5 and "way past bedtime" or h < 12 and "in the morning" or h < 17 and "in the afternoon" or "in the evening", 800, 524, 36, { color = HOT, align = "center", w = 440 })
end
function S.draw(p, st)
    local INK, DIM, HOT = p:col("text", BLACK), p:col("muted", "#553340"), p:col("accent", WINE)
    if st.on.current then
        p:tilt(-5, 291, 769, -150, -223, 300, 446, { shadow = true }, function(q)
            if st.book then q:cover(st.book, -150, -223, 300, 446)
            else q:rect(-150, -223, 300, 446, WINE); q:box(-134, -207, 268, 414, 3, "#F7CA75"); q:put("?", 0, 80, 240, { title = true, align = "center", color = "#F7CA75" }) end
        end)
        p:blit("candle", 440, 760)
        -- in the mirror
        local top = st.on.clock and 556 or 400
        if st.on.clock then
            p:rect(660, top, 104, 3, GOLD); p:rect(836, top, 104, 3, GOLD)
            local d = {}
            for i, v in ipairs({ { 0, -12 }, { 12, 0 }, { 0, 12 }, { -12, 0 } }) do d[i] = { p.ox + (800 + v[1]) * p.k, p.oy + (top + 1.5 + v[2]) * p.k } end
            p.c:poly(d, HOT)
        end
        local last, px = p:title(st.book and st.title or "Who’s it going to be?", 800, top + 76, 490, { 70, 62, 55, 49, 44, 39, 35 }, 2, { title = true, color = INK, align = "center", long = 3, long_at = 56 })
        if st.author then last = last + math.max(46, px * 0.72); p:put("by " .. st.author, 800, last, 40, { color = HOT, align = "center", w = 480 }) end
        local tease = along(st.book and st.q or -1, { { -0.5, "Pick one. I’ll wait." }, { 0.04, "Take it slow. We only just met." }, { 0.3, "Come closer. It’s only the beginning." }, { 0.55, "Now we’re getting somewhere." },
            { 0.8, "Don’t you dare stop now." }, { 0.97, "One more chapter. Then another." }, { 0.995, "You can’t leave me like this." }, { 1, "Worth staying up for, wasn’t it?" } })
        local at = math.max(last + 56, 772)
        if at < 850 then p:flow({ { "“" .. tease .. "”", INK } }, 800, at, at < 815 and 330 or 400, 37, 42, at < 815 and 2 or 1, { align = "center" }) end
        -- a line of lipstick, as far as the reader got; it ends in a kiss
        local x0, x1 = 92, 1094
        local done = st.book and st.q >= 0.995
        local tip = x0 + 22 + (x1 - 70 - x0 - 22) * (st.book and st.q or 0)
        for x = tip + 24, x1 - 74, 17 do p:rect(x, 1238, 5, 5, "#DD6E8A", 2.5) end
        p:blit(done and "kiss" or "nokiss", x1 - 78, 1180)
        if st.book then p:part("smear", x0 - 4, 1218, 0, 0, tip - x0 + 2, 44) end
        p:blit("lipstick", tip - 40, 1070)
        if st.book then p:put(st.duration and st.where .. ", about " .. st.duration .. " to go" or st.where .. (done and ", every last page" or ""), 632, 1322, 40, { color = INK, align = "center", w = 800 })
        else p:put("All dressed up and nothing to read", 632, 1322, 40, { color = INK, align = "center", w = 800 }) end
        p:bookZone(90, 520, 1050, 470); p:bookZone(50, 1070, 1160, 270)
    else
        p:blit("candle", 440, 760)
        p:put("Hello, gorgeous", 800, st.on.clock and 690 or 610, 84, { title = true, face = "script", color = HOT, align = "center", w = 480 })
    end
    -- tonight, in numbers
    local g = st.goal
    if g or st.on.today_time or st.on.today_pages then
        p:put(night() and "Tonight" or "Today", 84, 1404, 66, { title = true, face = "script", color = HOT, w = 400 })
        local x, f = 84, {}
        if st.on.today_time or g and st.unit == "minutes" then f[1] = { st.minutes, plural(st.minutes, "minute", "minutes") } end
        if st.on.today_pages or g and st.unit == "pages" then f[#f + 1] = { st.today_pages, plural(st.today_pages, "page", "pages") } end
        for _, e in ipairs(f) do
            x = x + p:put(e[1], x, 1490, 84, { title = true, color = INK, w = 200 }) + 16
            x = x + p:put(e[2], x, 1490, 42, { color = INK, w = 160 }) + 38
        end
        if g then
            local left = math.max(1, math.ceil(g.n - st.got))
            p:put(st.praise or st.met and "Goal met. Look at you." or st.got == 0 and g.n .. " " .. st.unit .. " and I’m all yours." or left .. " more, and don’t you dare stop.", 84, 1546, 38, { color = HOT, w = 548 })
            p:goalZone(60, 1346, 580, 226)
        end
    end
    -- a love letter from the next book, or a card with a line from one
    p:flip(1186, 1352)
    if st.quote then
        p:blit("card", 640, 1328)
        p:note{ x = 718, y = 1366, w = 416, h = 178, max = 38, min = 29, small = 28, align = "center", color = INK, quiet = DIM }
    end
    if st.on.next_read then
        local e = st.list[1]
        if #st.list > 1 then
            p:blit("card", 640, 1328); p:covers(724, 1376, 420, 160)
        elseif e then
            p:blit("letter", 640, 1328)
            p:put("Meet me after this one:", 926, 1500, 30, { color = HOT, align = "center", w = 470 })
            p:put(e.book.title, 926, 1542, 38, { title = true, color = INK, align = "center", w = 484 })
            p:nextZone(660, 1346, 530, 220)
        else p:blit("card", 640, 1328); p:flow({ { "No one’s waiting. There are no unread books in your library folder.", INK } }, 926, 1420, 400, 36, 44, 3, { align = "center" }) end
        if st.more then
            local x = st.flip and 1138 or 1188
            local w = p:put("someone else?", x, 1332, 32, { color = HOT, align = "right", w = 170 })
            p:rect(x - w, 1338, w, 2, HOT); p:anotherZone(x - w - 20, 1290, w + 26, 62)
        end
    end
end
function S.tabs(p, tabs, zone, on) words(p, on, tabs, zone, 1586) end
S.short = { h = 1404, below = 1756, strip = true, page = "spage", inner = "sinner", strip_at = 1240, home = { top = 0, bottom = 1572, area = 1296 },
    tabs = function(p, tabs, zone, on) words(p, on, tabs, zone, 1306) end }

-- ================================================================ the other tabs
local TITLES = { today = "Between the pages", month = "This month’s affairs", year = "A year of late nights", about = "All about you", shelf = "The private collection", home = "One more thing" }
-- The daily goal hangs under the title of Today as a string of pearls.
local function strand(k, q, x, y, w)
    local s = Data.summary
    local g = s.day_goal
    if not g then return end
    local got = g.unit == "pages" and s.today_pages or s.today_minutes
    local unit = g.unit == "pages" and "pages" or "minutes"
    pearls(q, x, y, w, math.min(1, got / g.n))
    return got >= g.n and "Today’s goal: every last pearl" or "Today’s goal: " .. got .. " of " .. g.n .. " " .. unit
end
M.kits.lace = { make = function(p)
    local INK, HOT, DIM = p:col("text", BLACK), p:col("accent", WINE), p:col("muted", "#553340")
    local third = p:col("accent3", "#CC8719")
    local dark = { ink = "#FBC3CF", dim = "#DD728F", hot = "#F56B92", sheet = BLACK, soft = "#4A323A", lines = "#5A3E47", second = "#F56B92", third = GOLD, gold = GOLD }
    local kit = { ink = INK, dim = DIM, hot = HOT, second = p:col("accent2", ROSE), third = third, gold = third, soft = "#F3A1B4", sheet = "#FFFAF5", lines = "#E99CAC", wall = "#FDC5CC",
        today = "#FBB4C6", big = 84, page_ink = INK, btn = BLACK, btn_ink = BLUSH, pill = 26, pill_ink = INK, pill_line = "#8E5A66", pill_fill = "#FFFAF5", seal_ink = "#FFF4EC", nouns = { "kiss", "kisses" }, band_edge = BLACK,
        kind = "box", kinds = { streak = "box2", month_stats = "box2", year_goal = "box2", month_goals = "box2" }, pads = { box = { 44, 36, 44, 32 }, box2 = { 44, 36, 44, 32 } }, gap = 26, region = { 46, 290, 1172, 1264 },
        on_paper = { box2 = dark },
        meters = { style = "tube", h = 12, tip = 24, shine = true }, chart = { width = 0.2, top = "bullet", lift = 2, color = BLACK, hot = WINE }, cells = { fill = "#FCC7D2", future = "#FFEDEB", today = "#F57E9E", round = 8 },
        profile_says = "The mirror never lies. You are",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 44, 34, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title, 0, 46, o.small and 50 or 58, { title = true, face = "script", color = k.hot, w = w - rw - 16 })
            q:rect(0, 63, w, 2, k.gold)
            return 80
        end,
        header = function(k, q, tab)
            local words = tab == "today" and strand(k, q, 80, 314, 1104)
            q:put(TITLES[tab], 632, 200, 86, { title = true, face = "script", color = HOT, align = "center", w = 900 })
            q:put(words or date(), 632, 260, 36, { color = DIM, align = "center", w = 800 })
            if words then k.region = { 46, 374, 1172, 1180 } end
        end,
        draws = {
            streak = function(q, k, w)
                local s = Data.summary
                local y = k:head(q, w, "Streak", nil, { small = true })
                local nw = k:num(q, s.streak, 0, y + 62, 80, { w = w * 0.45 })
                q:put(plural(s.streak, "day", "days") .. " in a row", nw + 16, y + 34, 34, { color = k.ink, w = w - nw - 14 })
                q:put("best " .. s.best_streak, nw + 16, y + 68, 32, { color = k.dim, w = w - nw - 14 })
                lacing(q, 12, y + 120, w - 12, s.streak, k.hot, k.gold, k.soft)
            end,
            day_goal = function(q, k, w, h, app)
                local y = k:head(q, w, "Today’s goal")
                local said = strand(k, q, 12, y + 44, w - 12)
                q:put(said, w, 44, 34, { align = "right", color = k.dim, w = w * 0.6 })
                q:zone(0, 0, w, h, function() app:editDayGoal() end)
            end },
        plans = {
            today = { { 290, { "week_rewards", 1 } }, { 520, { "rewards", 0.62 }, { col = 0.38, { "streak", 0.46, kind = "box2" }, { "week", 0.54 } } }, { 430, { "badges", 1 } } },
            month = { { 215, { "month_stats", 1, kind = "box2" } }, { 790, { "calendar", 1 } }, { 300, { "month_books", 1 } } },
            about = { { 300, { "profile", 1 } }, { 300, { "genres", 1 }, { "authors", 1 } }, { 270, { "moods", 1 }, { "week", 1 } }, { 240, { "streak", 1, kind = "box2" }, { "year_goal", 1, kind = "box2" }, { "month_goals", 1, kind = "box2" } }, { 255, { "favorites", 1.2 }, { "tbr", 1 } } } } }
    return kit
end }
function M.compact.lace(k)
    k.region = { 28, 194, 1208, 1086 }
    k.header = function(_, q, tab)
        local words = tab == "today" and strand(k, q, 60, 220, 1144)
        q:put(TITLES[tab], 632, 118, 74, { title = true, face = "script", color = k.hot, align = "center", w = 900 })
        q:put(words or date(), 632, 168, 33, { color = k.dim, align = "center", w = 800 })
        if words then k.region = { 28, 276, 1208, k.region[4] - 82 } end
    end
    k.plans.about = { pages = {
        { { 280, { "profile", 1 } }, { 325, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 1 }, { "week", 1 } } },
        { { 270, { "streak", 1, kind = "box2" }, { "year_goal", 1, kind = "box2" }, { "month_goals", 1, kind = "box2" } }, { 330, { "favorites", 1 } }, { 290, { "tbr", 1 } } } } }
end
return M
