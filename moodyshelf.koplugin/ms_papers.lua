--[[ Three black and white themes: The Receipt, Case File and The Brigand's Map.
Each has its picture Home (scenes, added to ms_scenes.lua) and its kit for the other
tabs (kits, added to ms_kits.lua). Places are on a 1264 x 1680 page. ]]
local datetime = require("datetime")
local M = { scenes = {}, kits = {}, compact = {} }
local S, KIT, COMPACT = M.scenes, M.kits, M.compact
local BLACK, GRAY = "#111111", "#555555"
local function time() return datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")) end
local function date() return os.date("%A, %B ") .. tonumber(os.date("%d")) end
local function upper(s) return (s:gsub("%a", string.upper)) end
local function plural(n, one, many) return n == 1 and one or many end
local function along(q, list) for _, e in ipairs(list) do if q <= e[1] then return e[2] end end return list[#list][2] end
local function pct(q) return math.floor(q * 100 + 0.5) .. "%" end
-- the five tabs in a row along the foot
local function row(p, on, tabs, zone, base, px, y, h, colors, o)
    for i, tab in ipairs(tabs) do
        local x = o.first + (i - 1) * o.step
        if i == on and o.mark then o.mark(x) end
        p:put(tab[2], x, base, px, { align = "center", w = o.step - 26, title = o.title, face = o.face, bold = o.bold, color = i == on and colors[1] or colors[2] })
        zone(x - o.step / 2, y, o.step, h, tab[1])
    end
end

-- ================================================================ The Receipt
S.receipt = { art = true, paper = true, chrome = { 16, 4 }, menu_at = { 58, 44 }, close_at = { 1206, 44 },
    lines = { "PAID IN FULL", "THANK YOU, COME AGAIN", "GOAL MET" },
    fonts = { main = { "CourierPrime-Regular.ttf", "CourierPrime-Regular.ttf" } },
    battery = { 1150, 56, 30, "#FFFFFF", "right" }, more = { 1206, 140, BLACK, "#FFFFFF" }, clock_at = { 900, 226, 230, 46 } }
local function dashes(p, x, y, w, color) -- - - - -
    for i = 0, math.floor(w / 24) - 1 do p:rect(x + i * 24 + 5, y, 14, 3, color) end
end
local function leader(p, x0, x1, y, color) for x = x0 + 16, x1 - 18, 15 do p:rect(x, y - 3, 4, 4, color) end end
local function item(p, name, value, x, x1, base, px, ink, o)
    o = o or {}
    local rw = p:put(value, x1, base, px, { align = "right", bold = true, color = ink, w = (x1 - x) * 0.6 })
    local lw = p:put(name, x, base, px, { bold = o.bold, color = ink, w = x1 - x - rw - 20 })
    leader(p, x + lw, x1 - rw, base, o.dots or GRAY)
end
-- a barcode from x to x + w, printed as far as q
local BARS = { 6, 3, 9, 3, 4, 12, 3, 6, 3, 10, 5, 3, 8, 3, 13, 4, 3, 7 }
local GAPS = { 5, 6, 4, 8, 5, 5, 7, 4, 9, 5, 4, 6 }
local function barcode(p, x, y, w, h, q, ink, soft)
    local at, i = 0, 0
    while at < w do
        i = i + 1
        local b = math.min(BARS[i % #BARS + 1], w - at)
        p:rect(x + at, y, b, h, at + b / 2 <= q * w and ink or soft)
        at = at + b + GAPS[i % #GAPS + 1]
    end
end
M.barcode = barcode
function S.receipt.clock(p) p:put(time(), 1124, 262, 36, { align = "right", bold = true, color = p:col("text", BLACK), w = 220 }) end
function S.receipt.draw(p, st)
    local K, GR, HOT = p:col("text", BLACK), p:col("muted", GRAY), p:col("accent", BLACK)
    local X, X1 = 140, 1124
    p:put("THE MOODY SHELF", 632, 172, 92, { title = true, bold = true, color = K, align = "center", w = 980 })
    p:put("Fine books and late nights", 632, 214, 34, { color = GR, align = "center" })
    if st.on.clock then p:put(date(), X, 262, 36, { color = K, w = 700 }) end
    dashes(p, X, 284, X1 - X, K)
    if st.on.current then
        if st.book then p:cover(st.book, X, 310, 256, 384, true); p:box(X, 310, 256, 384, 3, K)
        else p:box(X, 310, 256, 384, 3, K); p:flow({ { "NO ITEM SCANNED", GR } }, X + 128, 490, 200, 36, 46, 3, { align = "center" }) end
        p:put(st.book and "1 x NOVEL" or "0 x NOVEL", 428, 340, 34, { color = GR })
        local last = p:title(st.book and st.title or "Pick a book to ring up", 428, 402, 696, { 62, 54, 46, 40 }, 2, { title = true, bold = true, color = HOT })
        if st.author then p:put("by " .. st.author, 428, last + 50, 36, { color = K, w = 696 }) end
        if st.pages then
            item(p, "Pages read", st.page, 428, X1, 582, 38, K); item(p, "Pages in all", st.pages, 428, X1, 634, 38, K)
        else item(p, "Read so far", pct(st.q), 428, X1, 608, 38, K) end
        item(p, "Left to read", st.duration or (st.q >= 1 and "nothing" or "not known yet"), 428, X1, 686, 38, K)
        p:bookZone(X, 300, X1 - X, 400)
    end
    dashes(p, X, 716, X1 - X, K)
    local rows = {}
    if st.on.today_time then rows[#rows + 1] = { plural(st.minutes, "Minute read today", "Minutes read today"), st.minutes } end
    if st.on.today_pages then rows[#rows + 1] = { plural(st.today_pages, "Page turned today", "Pages turned today"), st.today_pages } end
    rows[#rows + 1] = { plural(st.streak, "Day in a row", "Days in a row"), st.streak }
    for i, r in ipairs(rows) do item(p, r[1], r[2], X, X1, 772 + (i - 1) * 56, 42, K) end
    p:rect(X, 908, X1 - X, 4, K); p:rect(X, 917, X1 - X, 4, K)
    p:put("TOTAL READ", X, 996, 62, { title = true, bold = true, color = K })
    p:put(pct(st.q), X1, 1002, 96, { title = true, bold = true, align = "right", color = HOT })
    dashes(p, X, 1030, X1 - X, K)
    if st.goal then -- a loyalty card with ten places
        p:put("LOYALTY CARD", X, 1078, 36, { bold = true, color = K })
        p:put(st.got .. " of " .. st.goal.n .. (st.unit == "pages" and " pages" or " minutes"), X1, 1078, 36, { align = "right", color = K, w = 560 })
        local lit = math.floor(10 * math.min(1, st.got / st.goal.n) + 0.0001)
        for i = 0, 9 do local s = 1.16; p:blit(i < lit and (st.met and "gold" or "on") or "off", X + 7 + i * 99, 1094, s) end
        p:goalZone(X, 1040, X1 - X, 150)
    end
    p:flip(X1 - 2, 1404)
    if st.quote then
        for x = X, X1 - 20, 28 do p:rect(x, 1204, 16, 3, K); p:rect(x, 1404, 16, 3, K) end
        for y = 1204, 1390, 28 do p:rect(X, y, 3, 16, K); p:rect(X1 - 3, y, 3, 16, K) end
        p:note{ head = "YOUR COMPLIMENTARY QUOTE", hx = X + 24, hy = 1250, hpx = 34, hbold = true, x = X + 24, y = 1260, w = X1 - X - 70, h = 136, max = 40, min = 28, small = 28, color = HOT, quiet = GR, lead = 1.1 }
    end
    if st.on.next_read then
        for x = X, X1 - 20, 28 do p:rect(x, 1204, 16, 3, K); p:rect(x, 1404, 16, 3, K) end
        for y = 1204, 1390, 28 do p:rect(X, y, 3, 16, K); p:rect(X1 - 3, y, 3, 16, K) end
        p:rect(1030, 1180, 80, 50, p.t.bg); p:blit("scissors", 1034, 1178)
        local e = st.list[1]
        p:put(#st.list > 1 and "PICK YOUR NEXT READ" or "GOOD FOR ONE NEXT READ", X + 24, 1250, 34, { bold = true, color = K, w = 840 })
        if #st.list > 1 then p:covers(X + 24, 1264, 700, 128, 0, 0, true)
        elseif e then
            p:cover(e.book, X + 24, 1266, 84, 126, true); p:box(X + 24, 1266, 84, 126, 2, K)
            p:put(e.book.title, X + 130, 1310, 44, { title = true, bold = true, color = HOT, w = 820 })
            p:put(e.reason .. ".", X + 130, 1364, 34, { color = GR, w = 540 }); p:nextZone(X, 1210, 700, 190)
        else p:put("No unread books in your library folder.", X + 24, 1330, 36, { color = GR, w = 900 }) end
        if st.more then
            local w = p:put("or swap it", X1 - 26, 1364, 34, { align = "right", color = K })
            p:rect(X1 - 26 - w, 1374, w, 2, K); p:anotherZone(X1 - 270, 1318, 270, 90)
        end
    end
    barcode(p, X, 1430, X1 - X, 84, st.q, K, "#D2D2D2")
    p:put(st.pages and "PAGE " .. st.page .. " OF " .. st.pages or pct(st.q) .. " READ", 632, 1554, 34, { align = "center", color = K })
    if st.praise and st.on.current then -- stamped across the cover
        p:tilt(-13, X + 122, 596, -146, -40, 292, 80, {}, function(q)
            q:rect(-144, -38, 288, 76, "#FFFFFF"); q:box(-144, -38, 288, 76, 6, HOT); q:box(-133, -27, 266, 54, 2, HOT)
            q:put(st.praise, 0, 12, 34, { title = true, bold = true, align = "center", color = HOT, w = 250 })
        end)
    end
end
local function receiptTabs(base, px, y, h, first, step, top, tall)
    return function(p, tabs, zone, on)
        row(p, on, tabs, zone, base, px, y, h, { p.t.btn_text or BLACK, "#FFFFFF" }, { first = first, step = step, bold = true,
            mark = function(x) p:rect(x - step / 2 + 8, top, step - 16, tall, p.t.btn or "#FFFFFF", 4) end })
    end
end
S.receipt.tabs = receiptTabs(1652, 40, 1590, 90, 128, 252, 1614, 58)

KIT.receipt = { make = function(p)
    local K, GR = p:col("text", BLACK), p:col("muted", GRAY)
    return { ink = K, dim = GR, hot = p:col("accent", BLACK), second = p:col("accent2", "#777777"), third = p:col("accent3", "#A0A0A0"), gold = K, soft = "#D2D2D2", sheet = p.t.bg, lines = "#C4C4C4", wall = p.t.bg, gray = true,
        big = 66, page_ink = K, btn = BLACK, btn_ink = "#FFFFFF", pill = 4, pill_ink = K, pill_line = K, pill_fill = p.t.bg, seal_ink = "#FFFFFF", nouns = { "punch", "punches" },
        num_bold = true, head_bold = true, kind = "none", pads = { box = { 36, 32, 36, 28 } }, gap = 30, region = { 76, 236, 1112, 1330 },
        meters = { style = "bars", h = 15 }, chart = { width = 0.3 , base = K }, cells = { grid = 1.6, line = "#8A8A8A", today = "#D8D8D8" },
        profile_says = "CUSTOMER TYPE",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 38, 32, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title:upper(), 0, 38, o.small and 38 or 42, { title = true, bold = true, color = k.ink, w = w - rw - 16 })
            dashes(q, -5, 54, w + 8, k.ink)
            return 74
        end,
        header = function(_, q, tab)
            q:put(({ today = "TODAY’S ORDER", month = "MONTHLY STATEMENT", year = "ANNUAL STATEMENT", about = "CUSTOMER PROFILE", shelf = "INVENTORY", home = "PLEASE TURN OVER" })[tab], 632, 162, 74, { title = true, bold = true, color = K, align = "center", w = 1060 })
            q:put("The Moody Shelf", 80, 208, 34, { color = GR }); q:put(date(), 1184, 208, 34, { align = "right", color = GR, w = 640 })
        end,
        plans = {
            today = { { 270, { "week_rewards", 1 } }, { 450, { "rewards", 0.64 }, { col = 0.36, { "streak", 0.44, kind = "box" }, { "week", 0.56 } } }, { 380, { "badges", 1 } } },
            month = { { 180, { "month_stats", 1 } }, { 760, { "calendar", 1 } }, { 250, { "month_books", 1 } } },
            about = { { 270, { "profile", 1, kind = "box" } }, { 260, { "genres", 1 }, { "authors", 1 } }, { 250, { "moods", 1 }, { "week", 1 } }, { 210, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 230, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Case File
S.casefile = { art = true, paper = true, chrome = { 16, 18 }, menu_at = { 640, 58 }, close_at = { 1206, 58 },
    lines = { "Case closed. Nice work.", "You cracked it, detective.", "Another one solved." },
    fonts = { main = { "SpecialElite-Regular.ttf", "SpecialElite-Regular.ttf" }, note = { "Caveat-Medium.ttf", "Caveat-Medium.ttf" } },
    battery = { 1150, 70, 30, "#FFFFFF", "right", "#4A4A4A" }, more = { 1206, 178, BLACK, "#FFFFFF" }, clock_at = { 330, 42, 200, 52 } }
local function stamp(p, words, x, y, angle, px, color)
    local w = p:width(words, px, { title = true }) + 44
    local h = px * 1.55
    p:tilt(angle, x, y, -w / 2, -h / 2, w, h, {}, function(q)
        q:rect(-w / 2, -h / 2, w, h, "#FFFFFF")
        q:box(-w / 2 + 1, -h / 2 + 1, w - 2, h - 2, 5, color); q:box(-w / 2 + 9, -h / 2 + 9, w - 18, h - 18, 1.6, color)
        q:put(words, 0, px * 0.36, px, { title = true, align = "center", color = color, w = w - 30 })
    end)
end
-- A statement whose words are blacked out until the reader gets there.
local function statement(p, text, x, base, w, px, lead, max, q, ink)
    local words = {}
    for word in text:gmatch("%S+") do words[#words + 1] = word end
    local open = math.floor(#words * q + 0.5)
    local space, cx, line, bar = px * 0.42, 0, 1, nil
    local function close() if bar then p:rect(x + bar[1], base + (bar[3] - 1) * lead - px * 0.72, bar[2] - bar[1], px * 0.92, ink); bar = nil end end
    for i, word in ipairs(words) do
        local ww = p:width(word, px)
        if cx > 0 and cx + ww > w then close(); cx, line = 0, line + 1; if line > max then return end end
        if i <= open then p:put(word, x + cx, base + (line - 1) * lead, px, { color = ink })
        else
            -- some ink runs over several words
            if bar and i % 4 ~= 0 then bar[2] = cx + ww else close(); bar = { cx, cx + ww, line } end
        end
        cx = cx + ww + space
    end
    close()
end
function S.casefile.clock(p) p:put(time(), 520, 82, 40, { align = "right", color = p:col("text", BLACK), w = 186 }) end
function S.casefile.draw(p, st)
    local K, GR, HOT = p:col("text", BLACK), p:col("muted", GRAY), p:col("accent", BLACK)
    if st.on.clock then p:put(os.date("%a, %b ") .. tonumber(os.date("%d")), 50, 82, 36, { color = K, w = 280 }) end
    p:put("CASE FILE", 96, 222, 88, { title = true, color = K })
    if st.on.current then
        -- every book has its own case number
        local n = 0
        for c in (st.title or ""):gmatch(".") do n = (n * 31 + c:byte()) % 9000 end
        p:put("No. " .. 1000 + n, 100, 268, 36, { color = GR })
        stamp(p, st.q >= 1 and "SOLVED" or "CONFIDENTIAL", 948, 212, 5, 54, HOT)
        p:tilt(-3, 276, 536, -174, -252, 348, 508, { shadow = true }, function(q)
            q:rect(-174, -252, 348, 508, "#FFFFFF"); q:box(-174, -252, 348, 508, 1.5, "#B5B5B5")
            if st.book then q:cover(st.book, -154, -232, 308, 446, true) else q:rect(-154, -232, 308, 446, "#D8D8D8"); q:put("?", 0, 70, 240, { title = true, align = "center", color = "#8A8A8A" }) end
        end)
        p:blit("clip", 326, 238)
        local function field(name, y) p:put(name, 510, y, 30, { color = GR }) end
        field("SUBJECT", 322)
        local last = p:title(st.book and st.title or "Unknown", 510, 390, 654, { 66, 58, 50, 42 }, 2, { title = true, color = HOT })
        if st.author then field("KNOWN ASSOCIATE", last + 58); p:put(st.author, 510, last + 104, 42, { color = K, w = 654 }) end
        field("LAST SEEN", last + 166); p:put(st.book and st.where or "nowhere near a book", 510, last + 212, 42, { color = K, w = 654 })
        field("STATUS", last + 274)
        p:put(not st.book and "No suspects" or st.duration and "Still open, about " .. st.duration .. " to go" or along(st.q, { { 0.1, "Case just opened" }, { 0.9, "Under investigation" }, { 0.99, "Nearly solved" }, { 1, "Closed" } }), 510, last + 320, 42, { color = K, w = 654 })
        p:bookZone(70, 280, 1130, 530)
        -- what the witness said
        p:put("WITNESS STATEMENT", 96, 864, 38, { title = true, color = K })
        p:put(pct(st.q) .. " declassified", 1168, 864, 34, { align = "right", color = GR })
        p:rect(96, 878, 1072, 3, K)
        statement(p, "I saw the reader sit down just after dark. They said it would only be one chapter. It was not one chapter. The lamp stayed on and the tea went cold. Around midnight I heard a gasp. They swear they knew it all along. They did not.",
            96, 926, 1072, 37, 43, 5, st.q, K)
    end
    -- evidence
    local f = {}
    if st.on.today_time then f[1] = { st.minutes, plural(st.minutes, "minute", "minutes"), "today" } end
    if st.on.today_pages then f[#f + 1] = { st.today_pages, plural(st.today_pages, "page", "pages"), "today" } end
    f[#f + 1] = { st.streak, plural(st.streak, "day", "days"), "in a row" }
    for i, e in ipairs(f) do
        local x = 92 + (i - 1) * 366
        p:blit("tag", x, 1138)
        p:put("EXHIBIT " .. ("ABC"):sub(i, i), x + 66, 1180, 28, { color = GR })
        local w = p:put(e[1], x + 66, 1276, 94, { title = true, color = K, w = 140 })
        p:put(e[2], x + 80 + w, 1240, 34, { color = K, w = 244 - w }); p:put(e[3], x + 80 + w, 1276, 34, { color = K, w = 244 - w })
    end
    if st.goal then -- tally marks
        p:put("LEADS FOLLOWED", 96, 1390, 34, { title = true, color = K })
        p:put(st.got .. "/" .. st.goal.n .. (st.unit == "pages" and " p" or " min"), 616, 1390, 34, { align = "right", color = GR, w = 180 })
        for i = 0, st.n - 1 do
            local g, j = math.floor(i / 5), i % 5
            local x, y = 104 + (g % 6) * 86, 1412 + math.floor(g / 6) * 60
            local col = i < st.lit and K or "#CFCFCF"
            if j < 4 then p:line({ { x + j * 14, y + 2 }, { x + j * 14 - 3, y + 48 } }, 5, col) else p:line({ { x - 12, y + 40 }, { x + 56, y + 8 } }, 5, col) end
        end
        if st.praise then p:put(st.praise, 96, st.n > 30 and 1556 or 1534, 58, { face = "note", bold = true, color = HOT, w = 526 }) end
        p:goalZone(70, 1345, 560, 215)
    end
    p:flip(1160, 1384)
    if st.quote then p:note{ head = "OVERHEARD", hx = 664, hy = 1390, hpx = 34, htitle = true, hw = 440, hcolor = K, x = 664, y = 1402, w = 510, h = 150, max = 40, min = 28, small = 28, color = HOT, quiet = GR, lead = 1.12 } end
    if st.on.next_read then
        p:put("PERSON OF INTEREST", 664, 1390, 34, { title = true, color = K, w = 500 })
        local e = st.list[1]
        if #st.list > 1 then p:covers(664, 1404, 330, 104, 0, 0, true)
        elseif e then
            p:cover(e.book, 664, 1408, 94, 141, true); p:box(664, 1408, 94, 141, 2, K)
            local last = p:title(e.book.title, 778, 1440, 392, { 40, 35, 30 }, 2, { title = true, color = HOT })
            if last < 1460 then p:put(e.reason .. ".", 778, last + 42, 30, { color = GR, w = 392 }) end
            p:nextZone(650, 1345, 540, 150)
        else p:flow({ { "No unread books in your library folder.", GR } }, 664, 1450, 480, 36, 46, 2) end
        if st.more then
            local w = p:put("question another", 1168, 1546, 32, { align = "right", color = K, w = 380 }); p:rect(1168 - w, 1552, w, 2, K); p:anotherZone(800, 1502, 400, 62)
        end
    end
end
function S.casefile.tabs(p, tabs, zone, on)
    row(p, on, tabs, zone, 1650, 38, 1586, 94, { p:col("accent", BLACK), "#333333" }, { first = 130, step = 250, title = true })
end

KIT.casefile = { make = function(p)
    local K, GR = p:col("text", BLACK), p:col("muted", GRAY)
    return { ink = K, dim = GR, hot = p:col("accent", BLACK), second = p:col("accent2", "#707070"), third = p:col("accent3", "#A0A0A0"), gold = K, soft = "#DADADA", sheet = "#FFFFFF", lines = "#CFCFCF", wall = "#CFCFCF", gray = true,
        big = 62, page_ink = K, btn = BLACK, btn_ink = "#FFFFFF", pill = 2, pill_ink = K, pill_line = "#555555", pill_fill = "#FFFFFF", seal_ink = K, nouns = { "clue", "clues" },
        kind = "box", kinds = { streak = "box2", year_goal = "box2", month_goals = "box2", today_time = "box2", today_pages = "box2" }, pads = { box = { 32, 28, 32, 22 }, box2 = { 34, 28, 34, 24 } }, gap = 24, region = { 44, 126, 1176, 1444 },
        on_paper = { box2 = { sheet = "#E6E6E6", soft = "#C4C4C4" } },
        meters = { style = "redact", h = 16, tip = 24 }, chart = { width = 0.27, base = K }, cells = { grid = 1.6, line = "#9A9A9A", today = "#D8D8D8" },
        profile_says = "The subject has been identified as",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 40, 32, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            local tw = q:put(title:upper(), 0, 40, o.small and 36 or 42, { title = true, color = k.ink, w = w - rw - 16 })
            q:rect(0, 52, tw, 3, k.ink)
            return 74
        end,
        tabon = function(i) return i > 1 and { "tabon", 10 + (i - 1) * 250, 1586 } end,
        header = function(_, q, tab)
            q:put(({ today = "Today’s Findings", month = "Surveillance Log", year = "Closed Cases", about = "Suspect Profile", shelf = "Evidence Room", home = "Further Notes" })[tab], 52, 82, 52, { title = true, color = K, w = 486 })
        end,
        plans = {
            today = { { 290, { "week_rewards", 1 } }, { 520, { "rewards", 0.64 }, { col = 0.36, { "streak", 0.44, kind = "box2", tilt = 1.4 }, { "week", 0.56 } } }, { 450, { "badges", 1 } } },
            month = { { 850, { "calendar", 0.76 }, { "month_stats", 0.24, kind = "box2" } }, { 330, { "month_books", 1 } } },
            about = { { 330, { "profile", 1 } }, { 300, { "genres", 1 }, { "authors", 1 } }, { 280, { "moods", 1 }, { "week", 1 } }, { 235, { "streak", 1, kind = "box2" }, { "year_goal", 1, kind = "box2" }, { "month_goals", 1, kind = "box2" } }, { 260, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ The Brigand's Map
S.brigand = { art = true, paper = true, chrome = { 16, 22 }, menu_at = { 632, 62 }, close_at = { 1160, 62 },
    lines = { "A clean getaway.", "The sheriff wept.", "The loot is yours." },
    fonts = { main = { "Almendra-Regular.ttf", "IMFePIrm28P.ttf" }, alt = { "Almendra-Regular.ttf", "IMFePIit28P.ttf" } },
    battery = { 1112, 90, 32, BLACK, "right", "#FFFFFF" }, more = { 1160, 1120, BLACK, "#FFFFFF" }, clock_at = { 80, 74, 300, 84 } }
-- The way from the hideout to the vault: a curve through these places.
local WAY = { { 156, 392 }, { 236, 414 }, { 280, 470 }, { 395, 512 }, { 490, 506 }, { 560, 440 }, { 640, 474 }, { 690, 550 }, { 640, 640 }, { 530, 680 }, { 470, 750 }, { 480, 870 }, { 590, 924 }, { 700, 884 }, { 800, 850 }, { 856, 920 }, { 910, 1000 }, { 1040, 1004 } }
local road
local function way()
    if road then return road end
    local pts, long = {}, 0
    for i = 1, #WAY - 1 do
        local a, b, c, d = WAY[math.max(1, i - 1)], WAY[i], WAY[i + 1], WAY[math.min(#WAY, i + 2)]
        for s = 0, 11 do
            local t = s / 12
            local function at(n) return 0.5 * (2 * b[n] + (c[n] - a[n]) * t + (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t + (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t * t * t) end
            pts[#pts + 1] = { at(1), at(2) }
        end
    end
    pts[#pts + 1] = WAY[#WAY]
    for i, p in ipairs(pts) do
        if i > 1 then long = long + math.sqrt((p[1] - pts[i - 1][1]) ^ 2 + (p[2] - pts[i - 1][2]) ^ 2) end
        p.at = long
    end
    road = { pts = pts, long = long }
    return road
end
local function spot(q) -- where someone is after that much of the way
    local r = way()
    local want = q * r.long
    for i = 2, #r.pts do
        local a, b = r.pts[i - 1], r.pts[i]
        if b.at >= want then local t = b.at > a.at and (want - a.at) / (b.at - a.at) or 0; return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t end
    end
    return WAY[#WAY][1], WAY[#WAY][2]
end
function S.brigand.clock(p) p:put(time(), 86, 142, 78, { title = true, bold = true, color = p:col("text", BLACK), w = 290 }) end
function S.brigand.draw(p, st)
    local K, GR, HOT = p:col("text", BLACK), p:col("muted", GRAY), p:col("accent", BLACK)
    local it = function(color, w, align) return { face = "alt", color = color or K, w = w, align = align } end
    if st.on.clock then p:put(date(), 88, 192, 38, it(GR, 420)) end
    if st.on.current then
        -- the trail: ridden so far, and still to ride
        local steps = math.floor(way().long / 26)
        for i = 0, steps - 1 do
            local x0, y0 = spot(i / steps); local x1, y1 = spot((i + 0.56) / steps)
            if (i + 0.5) / steps <= st.q then p:line({ { x0, y0 }, { x1, y1 } }, 17, "#FFFFFF"); p:line({ { x0, y0 }, { x1, y1 } }, 10, HOT)
            else local x, y = (x0 + x1) / 2, (y0 + y1) / 2; p:rect(x - 6, y - 6, 12, 12, "#FFFFFF", 6); p:rect(x - 4, y - 4, 8, 8, "#8A8A8A", 4) end
        end
        p:blit("tip", 1040 - 40, 1004 - 40, 1.12)
        local function place(name, x, y, align) p:put(name, x, y, 31, { face = "alt", color = K, align = align or "center", edge = "#FFFFFF", reach = 4 }) end
        place("The Hideout", 150, 268); place("Whispering Wood", 650, 342); place("Toll Bridge (unpaid)", 340, 610, "right"); place("Sheriff’s Watch", 640, 818, "left")
        place("The King’s Vault", 1050, 1082); place("Here be sequels", 236, 1096)
        -- the culprit
        p:tilt(2.5, 984, 440, -196, -318, 392, 640, {}, function(q)
            q:rect(-186, -306, 380, 628, "#8A8A8A"); q:rect(-194, -316, 382, 630, K); q:rect(-190, -312, 374, 622, "#FFFFFF"); q:box(-180, -302, 354, 602, 2, K)
            q:put("WANTED", -3, -226, 92, { title = true, bold = true, align = "center", color = K, w = 336 })
            q:put(st.book and "dead tired or alive" or "one good book", -3, -188, 33, { face = "alt", align = "center", color = K })
            if st.book then q:cover(st.book, -105, -172, 204, 300, true) else q:rect(-105, -172, 204, 300, "#D8D8D8"); q:put("?", -3, 50, 200, { title = true, bold = true, align = "center", color = "#8A8A8A" }) end
            q:box(-108, -175, 210, 306, 3, K)
            local last = q:title(st.book and st.title or "Face unknown", -3, 184, 336, { 50, 44, 38, 33 }, 2, { title = true, bold = true, align = "center", color = HOT })
            if st.author then q:put("in league with " .. st.author, -3, last + 42, 31, { face = "alt", align = "center", color = K, w = 332 }) end
        end)
        p:rect(976, 122, 18, 18, K, 9); p:rect(980, 126, 5, 5, "#FFFFFF", 2)
        local x, y = spot(st.q)
        p:blit("rogue", x - 64 * 0.86, y - 152 * 0.86, 0.86)
        local where = not st.book and "Lying low until a book turns up" or along(st.q, { { 0.02, "Still in the hideout" }, { 0.12, "Eyeing the toll bridge" }, { 0.2, "Over the bridge, toll unpaid" }, { 0.38, "Slipping through the wood" }, { 0.5, "Lost, and not admitting it" }, { 0.68, "Sneaking past the sheriff" }, { 0.88, "Riding hard for the vault" }, { 0.99, "Close enough to smell the gold" }, { 1, "Vault emptied. Not a soul saw." } })
        p:put(where, 632, 1152, 44, { title = true, bold = true, color = HOT, align = "center", w = 1080, edge = "#FFFFFF", reach = 4 })
        if st.book then -- how far, where the map is empty
            p:put(st.where, 560, 1066, 36, { color = K, align = "left", w = 300, edge = "#FFFFFF", reach = 3 })
            if st.duration then p:put(st.duration .. " to ride", 560, 1106, 33, { face = "alt", color = GR, w = 300, edge = "#FFFFFF", reach = 3 }) end
        end
        p:bookZone(784, 110, 400, 660); p:bookZone(70, 270, 710, 880); p:bookZone(780, 770, 410, 300)
    end
    -- today's goal, in stolen coins
    if st.goal then
        p:put("TODAY’S HAUL", 88, 1232, 42, { title = true, bold = true, color = K })
        p:put(st.got .. " of " .. st.goal.n .. (st.unit == "pages" and " pages" or " minutes"), 88, 1274, 35, { color = K, w = 420 })
        local piles = math.ceil(st.n / 5)
        for i = 0, st.n - 1 do
            local pile, up = math.floor(i / 5), i % 5
            p:blit(i < st.lit and "coin" or "nocoin", 84 + pile * math.min(78, 460 / piles), 1444 - up * 27)
        end
        if st.praise then p:put(st.praise, 88, 1532, 44, it(HOT, 440)) end
        p:goalZone(76, 1190, 470, 350)
    end
    local f = {}
    if st.on.today_time then f[1] = { st.minutes, plural(st.minutes, "minute", "minutes"), "on the run" } end
    if st.on.today_pages then f[#f + 1] = { st.today_pages, plural(st.today_pages, "page", "pages"), "pilfered" } end
    f[#f + 1] = { st.streak, plural(st.streak, "day", "days"), "at large" }
    for i, e in ipairs(f) do
        local by = 1266 + (i - 1) * 108
        local w = p:put(e[1], 566, by, 88, { title = true, bold = true, color = K, w = 126 })
        p:put(e[2], 580 + w, by - 34, 35, { color = K, w = 198 - w }); p:put(e[3], 580 + w, by + 2, 35, { color = K, w = 198 - w })
    end
    p:flip(1198, 1194)
    if st.quote then
        p:slice("box", 780, 1186, 424, 366)
        p:note{ head = "STOLEN WORDS", hx = 992, hy = 1258, hpx = 40, htitle = true, hbold = true, halign = "center", hw = 330, hcolor = K, x = 820, y = 1272, w = 344, h = 252, max = 50, min = 32, face = "alt", align = "center", color = HOT, quiet = GR }
    end
    if st.on.next_read then
        p:slice("box", 780, 1186, 424, 366)
        local e = st.list[1]
        p:put("THE NEXT MARK", 992, 1258, 40, { title = true, bold = true, color = K, align = "center", w = 330 })
        if #st.list > 1 then p:covers(822, 1274, 340, 200, 0, 0, true)
        elseif e then
            p:cover(e.book, 824, 1278, 132, 198, true); p:box(824, 1278, 132, 198, 3, K)
            local last = p:title(e.book.title, 972, 1312, 194, { 40, 36, 32, 28 }, 4, { title = true, bold = true, color = HOT })
            if last < 1430 then p:flow({ { e.reason .. ".", GR } }, 972, last + 40, 194, 31, 36, 2, { face = "alt" }) end
            p:nextZone(790, 1200, 400, 280)
        else p:flow({ { "Nothing left to steal. No unread books in your library folder.", GR } }, 992, 1330, 320, 38, 46, 4, { align = "center" }) end
        if st.more then local w = p:put("or rob another", 992, 1516, 37, it(K, 330, "center")); p:rect(992 - w / 2, 1523, w, 2, K); p:anotherZone(800, 1482, 384, 66) end
    end
end
local function mapTabs(base, px, y, h, first, step, top, tall)
    return function(p, tabs, zone, on)
        row(p, on, tabs, zone, base, px, y, h, { p.t.btn_text or BLACK, "#FFFFFF" }, { first = first, step = step, title = true, bold = true,
            mark = function(x) p:rect(x - step / 2 + 8, top, step - 16, tall, p.t.btn or "#FFFFFF", 8) end })
    end
end
S.brigand.tabs = mapTabs(1653, 46, 1590, 90, 128, 252, 1608, 62)

local MAP_TITLES = { today = "Today’s Haul", month = "A Month at Large", year = "A Year of Plunder", about = "The Usual Suspect", shelf = "The Hoard", home = "More Plunder" }
KIT.brigand = { make = function(p)
    local K, GR = p:col("text", BLACK), p:col("muted", GRAY)
    return { ink = K, dim = GR, hot = p:col("accent", BLACK), second = p:col("accent2", "#6E6E6E"), third = p:col("accent3", "#A0A0A0"), gold = K, soft = "#B4B4B4", sheet = p.t.bg, lines = "#C9C9C9", wall = p.t.bg, gray = true,
        big = 70, page_ink = K, btn = BLACK, btn_ink = "#FFFFFF", pill = 6, pill_ink = K, pill_line = K, pill_fill = p.t.bg, seal_ink = "#FFFFFF", nouns = { "coin", "coins" },
        num_bold = true, head_bold = true, kind = "none", pads = { box = { 44, 36, 44, 30 } }, gap = 32, region = { 76, 234, 1112, 1300 },
        meters = { style = "dots", h = 10, tip = 20 }, chart = { style = "line" }, cells = { grid = 1.6, line = "#8A8A8A", today = "#D8D8D8" },
        profile_says = "Wanted in nine kingdoms. Answers to",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 44, 35, { face = "alt", align = "right", color = k.dim, w = w * 0.5 }) or 0
            local tw = q:put(title, 0, 44, o.small and 48 or 56, { title = true, bold = true, color = k.hot, w = w - rw - 16 })
            -- a trail to a small x
            local x1 = w - rw - (right and 40 or 26)
            if x1 - tw > 70 then for x = tw + 18, x1 - 14, 24 do q:rect(x, 29, 13, 4, k.ink, 2) end; q:blit("tip", x1 - 4, 19, 0.34) end
            return 74
        end,
        header = function(_, q, tab) q:put(MAP_TITLES[tab], 632, 190, 92, { title = true, bold = true, color = K, align = "center", w = 760 }) end,
        plans = {
            today = { { 260, { "week_rewards", 0.68 }, { "streak", 0.32, kind = "box" } }, { 480, { "rewards", 0.62 }, { "week", 0.38 } }, { 420, { "badges", 1 } } },
            month = { { 190, { "month_stats", 1 } }, { 780, { "calendar", 1 } }, { 250, { "month_books", 1 } } },
            about = { { 300, { "profile", 1, kind = "box" } }, { 260, { "genres", 1 }, { "authors", 1 } }, { 250, { "moods", 1 }, { "week", 1 } }, { 205, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 230, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ inside Simple UI
local function short(o) o.h, o.below, o.strip, o.page, o.inner = 1404, 1756, true, "spage", "sinner"; return o end
S.receipt.short = short{ stretch = { nil, 420 }, home = { top = 66, bottom = 1594, area = 1300 }, tabs = receiptTabs(1370, 40, 1290, 114, 126, 253, 1322, 70) }
S.casefile.short = short{ home = { top = 16, bottom = 1574, area = 1298 },
    tabs = function(p, tabs, zone, on)
        p:blit("stab", (on - 1) * 253, 1300)
        row(p, on, tabs, zone, 1372, 40, 1290, 114, { p:col("accent", BLACK), "#333333" }, { first = 126, step = 253, title = true })
    end }
S.brigand.short = short{ stretch = { nil, 420 }, home = { top = 24, bottom = 1576, area = 1300 }, tabs = mapTabs(1373, 48, 1290, 114, 126, 253, 1320, 74) }
local function two(slip, panel)
    return { pages = {
        { { 270, { "profile", 1, kind = panel } }, { 325, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 1 }, { "week", 1 } } },
        { { 270, { "streak", 1, kind = slip }, { "year_goal", 1, kind = slip }, { "month_goals", 1, kind = slip } }, { 330, { "favorites", 1 } }, { 290, { "tbr", 1 } } } } }
end
function COMPACT.receipt(k)
    k.region = { 52, 134, 1160, 1128 }
    k.header = function(_, q, tab)
        q:put(({ today = "TODAY’S ORDER", month = "MONTHLY STATEMENT", year = "ANNUAL STATEMENT", about = "CUSTOMER PROFILE", shelf = "INVENTORY", home = "PLEASE TURN OVER" })[tab], 632, 72, 66, { title = true, bold = true, color = k.ink, align = "center", w = 1150 })
        q:put("The Moody Shelf", 56, 114, 32, { color = k.dim }); q:put(date(), 1208, 114, 32, { align = "right", color = k.dim, w = 640 })
    end
    k.plans.about = two("none", "box")
end
function COMPACT.casefile(k)
    k.region = { 36, 98, 1192, 1186 }
    k.header = function(_, q, tab)
        q:put(({ today = "Today’s Findings", month = "Surveillance Log", year = "Closed Cases", about = "Suspect Profile", shelf = "Evidence Room", home = "Further Notes" })[tab], 52, 60, 52, { title = true, color = k.ink, w = 486 })
    end
    k.plans.about = two("box2")
end
function COMPACT.brigand(k)
    k.region = { 46, 140, 1172, 1126 }
    k.header = function(_, q, tab) q:put(MAP_TITLES[tab], 632, 110, 84, { title = true, bold = true, color = k.ink, align = "center", w = 760 }) end
    k.plans.about = two("none", "box")
end
return M
