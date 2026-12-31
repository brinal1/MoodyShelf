--[[ The picture homes: where everything goes, theme by theme. Places are on a 1264 x 1680 page.
p is the pen from ms_scene_draw.lua, st what there is to tell. ]]
local datetime = require("datetime")

local function time() return datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")) end
local function day() return tonumber(os.date("%d")) end
local function date() return os.date("%A, %B ") .. day() end
local ONES = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen" }
local TENS = { [2] = "twenty", [3] = "thirty", [4] = "forty", [5] = "fifty", [6] = "sixty", [7] = "seventy", [8] = "eighty", [9] = "ninety" }
local function words(n)
    if n == 0 then return "no" end
    if n < 20 then return ONES[n] end
    if n < 100 then return TENS[math.floor(n / 10)] .. (n % 10 > 0 and "-" .. ONES[n % 10] or "") end
    return tostring(n)
end
local function upper(s) return (s:gsub("^%l", string.upper)) end
local function ordinal(n)
    local x = n % 100
    return n .. ((x > 10 and x < 14) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th")
end
local function some(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function said(n, one, many) return words(n) .. " " .. (n == 1 and one or many) end
local function longTime(secs)
    local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
    if h == 0 then return said(math.max(1, m), "minute", "minutes") end
    return said(h, "hour", "hours") .. (m > 0 and " and " .. said(m, "minute", "minutes") or "")
end
-- picks the word for how far along something is
local function along(q, list)
    for _, e in ipairs(list) do if q <= e[1] then return e[2] end end
    return list[#list][2]
end
local function row(p, on, tabs, zone, first, step, base, px, y, h, colors, o)
    for i, tab in ipairs(tabs) do
        local x = first + (i - 1) * step
        local q = { align = "center", w = step - 26, color = i == on and colors[1] or colors[2], title = o.title, face = o.face, bold = o.bold or i == on and o.bold_on }
        p:put(tab[2], x, base, px, q)
        zone(x - step / 2, y, step, h, tab[1])
    end
end

local S = {}

-- ================================================================ Medieval Dragon
S.dragon = { art = true, chrome = { 580, 30 }, menu_at = { 626, 62 }, close_at = { 1184, 118 },
    lines = { "The castle burneth!", "Well fought, brave reader.", "The realm is thine.", "Good girl." },
    fonts = { main = { "PirataOne-Regular.ttf", "IMFePIrm28P.ttf" }, alt = { "PirataOne-Regular.ttf", "IMFePIit28P.ttf" }, cap = { "Cinzel-Medium.ttf", "Cinzel-Medium.ttf" } },
    families = { { "accent", 3, 13, 0.55, "#A3231B" }, { "accent2", 108, 34, 0.25, "#6F8A4B" }, { "accent3", 41, 9, 0.6, "#E2B85E" }, { "bg", 16, 8, 0.35, "#2A1710" } },
    battery = { 1186, 226, 30, "#E2B85E", "center" }, more = { 1186, 1530, "#A3231B", "#F6E3B4" }, clock_at = { 140, 40, 430, 92 } }
function S.dragon.clock(p) p:put(time(), 150, 112, 76, { title = true, color = p:col("text", "#2E1C12"), w = 410 }) end
function S.dragon.draw(p, st)
    local INK, RED, DIM, BLUE = p:col("text", "#2E1C12"), p:col("accent", "#A3231B"), p:col("muted", "#6B4A31"), "#274A73"
    local it = function(color, w, align) return { face = "alt", color = color, w = w, align = align } end
    if st.on.clock then p:put(os.date("%A, the ") .. ordinal(day()) .. os.date(" of %B"), 1080, 108, 36, it(DIM, 400, "right")) end
    if st.on.current then
        -- the title's first letter goes in the painted box
        local str = st.title:gsub("^%s+", "")
        local first = str:match("^[%z\1-\127\194-\244][\128-\191]*") or "B"
        local rest = str:sub(#first + 1)
        p:put(first:upper(), 360, 540, 420, { face = "cap", title = true, bold = true, color = "#F0CB63", edge = "#2E1C12", reach = 6, align = "center", w = 350 })
        p:blit("beast", 190, 240)
        local x = rest:match("^%s") and 612 or 596
        rest = rest:gsub("^%s+", "")
        if rest == "" then rest = "—" end
        local last, px = p:title(rest, x, 296, 1096 - x, { 150, 132, 116, 102, 90, 80, 72, 64, 57 }, 2, { title = true, color = INK, long = 3, long_at = 85, lead = 0.94 })
        local y = last + 50 + px * 0.16
        if st.author then p:put("written by " .. st.author, 600, y, 46, it(RED, 490)) end
        if y < 540 then
            p:put("¶", 600, y + 72, 54, { color = BLUE })
            p:put(st.book and (st.q >= 1 and "being the book thou hast conquered" or "being the book thou readest now") or "choose thou a tale from below", 640, y + 68, 34, it(DIM, 450))
        end
        if st.book then
            local part = along(st.q, { { 0.03, "the very beginning" }, { 0.2, "a small part of the tale" }, { 0.29, "a quarter of the tale" }, { 0.4, "a third of the tale" },
                { 0.6, "half the tale" }, { 0.71, "two thirds of the tale" }, { 0.85, "three quarters of the tale" }, { 0.99, "nigh the whole tale" }, { 1, "the whole tale" } })
            local l = { { "Here hath the reader come to ", INK } }
            if st.page then l[2] = { "page " .. st.page, RED }; l[3] = { " of " .. st.pages .. ", which is ", INK }
            else l[2] = { math.floor(st.q * 100 + 0.5) .. " parts in a hundred", RED }; l[3] = { ", which is ", INK } end
            l[4] = { part, RED }
            if st.left then l[5] = { ", and there remain some ", INK }; l[6] = { longTime(st.left), RED } end
            l[#l + 1] = { ".", INK }
            p:flow(l, 196, 700, 900, 55, 74, 3)
        end
        p:bookZone(150, 180, 950, 700)
    end
    if st.on.today_time or st.on.today_pages then
        p:put("This day", 196, 972, 68, { title = true, color = RED })
        local y = 1080
        for _, e in ipairs({ { st.on.today_time, st.minutes, "minute at the page", "minutes at the page" }, { st.on.today_pages, st.today_pages, "leaf turned", "leaves turned" } }) do
            if e[1] then
                local w = p:put(e[2], 196, y, 92, { title = true, color = INK })
                p:put(e[2] == 1 and e[3] or e[4], 196 + math.max(96, w + 18), y - 4, 42, { color = INK, w = 660 - 196 - math.max(96, w + 18) })
                y = y + 104
            end
        end
    end
    p:flip(1078, 960)
    if st.quote then p:note{ head = "A wise word", hx = 704, hy = 980, hpx = 68, htitle = true, hcolor = BLUE, hw = 330, x = 704, y = 1000, w = 384, h = 210, max = 48, min = 32, face = "alt", color = INK, quiet = DIM } end
    if st.on.next_read then
        p:put("Read next", 704, 980, 68, { title = true, color = BLUE })
        local e = st.list[1]
        if not e then p:flow({ { "No unread tales lie in thy library.", INK } }, 704, 1050, 380, 40, 48, 3)
        elseif #st.list > 1 then
            p:covers(706, 1006, 380, 150)
            if st.more then p:put("or others", 706, 1204, 34, it(RED)); p:rect(706, 1212, 118, 2, RED); p:anotherZone(690, 1164, 240, 70) end
        else
            p:shade(713, 1020, 132, 192); p:cover(e.book, 706, 1010, 132, 192)
            p:nextZone(690, 1000, 410, 210)
            local last = p:title(e.book.title, 860, 1046, 232, { 46, 43, 40, 37, 34, 31 }, 2, { color = INK, long = 3, long_at = 36 })
            if last < 1110 then p:put(e.reason, 860, last + 42, 34, it(DIM, 232)) end
            if st.more then local w = p:put("or another", 860, 1192, 34, it(RED)); p:rect(860, 1200, w, 2, RED); p:anotherZone(846, 1156, 250, 70) end
        end
    end
    if st.goal then
        local share = math.min(1, st.got / st.goal.n)
        local x0, x1, y = 384, 900, 1396
        local fx = x0 + (x1 - x0) * share
        if share < 1 then for x = fx + 30, x1 - 4, 16 do p:rect(x, y - 1, 3, 3, INK, 1) end end
        if share > 0.02 then
            local s = math.max(0.16, share)
            p:blit("flame", x0, y - 72 * s ^ 0.5, s, s ^ 0.5)
        end
        if st.met then p:blit("burn", 880, 1230) end
        p:put(st.got .. " of " .. some(st.goal.n, st.unit == "pages" and "page" or "minute", st.unit), 640, 1314, 50, { title = true, color = INK, align = "center", w = 480 })
        p:put(st.praise or st.met and "the castle burneth" or "at " .. words(st.goal.n) .. ", the castle burns", 690, 1502, st.praise and 46 or 36, { face = "alt", color = st.praise and RED or "#4B3322", align = "center", w = 440 })
        p:goalZone(60, 1262, 1070, 370)
    end
end
function S.dragon.tabs(p, tabs, zone, on)
    for i, tab in ipairs(tabs) do
        local y = 250 + (i - 1) * 244
        p:down(tab[2], i == on and 1186 or 1180, y + 118, 200, 40, { title = true, color = "#F6E3B4" })
        zone(1130, y, 134, 240, tab[1])
    end
end

-- ================================================================ Coquette
S.coquette = { art = true, chrome = { 570, 0 }, menu_at = { 632, 76 }, close_at = { 1206, 62 },
    lines = { "Pretty and well-read!", "All strung up, darling.", "Good girl.", "You’re a doll." },
    fonts = { main = { "Parisienne-Regular.ttf", "Caveat-Medium.ttf" } },
    families = { { "accent", 343, 24, 0.07, "#D95F82" }, { "accent3", 38, 12, 0.4, "#B9852A" }, { "accent2", 90, 30, 0.2, "#8BA673" } },
    battery = { 40, 78, 42, "#8E1F43", "left", "#FFF8F1" }, more = { 1206, 178, "#B92B56", "#FFFFFF" }, clock_at = { 806, 214, 280, 236 },
    short = { h = 1404, below = 1756, page = "spage", inner = "sinner", shift = -140, grow = true, lead = 0.4, stretch = { { 1244, 900 }, 420 } } }
function S.coquette.clock(p)
    local INK, DEEP = p:col("text", "#4A1A2C"), p:col("accent", "#B92B56")
    local now, h = time(), tonumber(os.date("%H"))
    p:put((now:gsub("%s*[AP]M$", "")), 946, 336, 116, { title = true, color = INK, align = "center", w = 262 })
    p:put(h < 5 and "past bedtime" or h < 12 and "in the morning" or h < 17 and "in the afternoon" or h < 21 and "in the evening" or "at night", 946, 392, 36, { color = DEEP, align = "center", w = 250 })
    p:put(os.date("%a, %b ") .. day(), 946, 434, 40, { color = INK, align = "center", w = 220 })
end
function S.coquette.draw(p, st)
    local INK, DEEP = p:col("text", "#4A1A2C"), p:col("accent", "#B92B56")
    if st.on.current then
        p:tilt(-5, 120, 210, -16, -16, 378, 560, { fill = "#FFFFFF", shadow = true }, function(q)
            if st.book then q:cover(st.book, 0, 0, 346, 508) else q:rect(0, 0, 346, 508, "#FBE3EA"); q:flow({ { "pick your next love story", DEEP } }, 173, 210, 280, 64, 66, 4, { align = "center" }) end
        end)
        p:blit("front", 20, 100)
        local last = p:title(st.title, 552, 604, 420, { 94, 84, 74, 66, 59, 52, 46 }, 2, { title = true, color = INK, lead = 0.96, long = 3, long_at = 70 })
        if st.author then p:put("by " .. st.author, 558, last + 58, 46, { color = DEEP, w = 560 }) end
        p:bookZone(90, 170, 690, 620)
        -- the ribbon is tied at the page you're on
        local function wave(u) return 876 + math.sin(u * 6.2 + 0.5) * 26 end
        local bx = 150 + st.q * 964
        p:blit("ribbonoff", -160, 820)
        p:part("ribbonon", -160, 820, 0, 0, bx + 160, 112)
        p:blit("bow", bx - 115, wave((bx + 20) / 1304) - 108)
        if st.book then
            local l, r = bx - 92 - 130, 1140 - (bx + 92)
            local togo = st.duration and "about " .. st.duration .. " to go" or st.q >= 1 and "the end!" or ""
            if l >= 300 and r >= 300 then
                p:put(st.where, 130 + l / 2, 968, 50, { color = INK, align = "center", w = l - 10 })
                p:put(togo, bx + 92 + r / 2, 968, 50, { color = INK, align = "center", w = r - 10 })
            else
                local left = l > r
                p:put(st.where .. (togo ~= "" and ", " .. togo or ""), left and 130 + l / 2 or bx + 92 + r / 2, 968, 50, { color = INK, align = "center", w = math.max(l, r) - 10 })
            end
            p:bookZone(100, 810, 1060, 170)
        end
    end
    local tags = {}
    if st.on.today_time then tags[1] = { st.minutes, st.minutes == 1 and "minute today" or "minutes today" } end
    if st.on.today_pages then tags[#tags + 1] = { st.today_pages, st.today_pages == 1 and "page today" or "pages today" } end
    for i, g in ipairs(tags) do
        p:tilt(i == 1 and -6 or 5, i == 1 and 230 or 476, i == 1 and 1028 or 1034, -104, -30, 208, 262, { sprite = "tag", shadow = false }, function(q)
            q:put(g[1], 0, 140, 104, { title = true, color = DEEP, align = "center", w = 170 })
            q:put(g[2], 0, 194, 36, { color = INK, align = "center", w = 180 })
        end)
    end
    p:flip(1112, 1012)
    if st.quote then
        p:tilt(2.5, 690, 1004, 0, 0, 430, 300, { fill = "#FFFDF8", shadow = true }, function(q)
            q:box(9, 9, 412, 282, 3, "#F0A9BD")
            q:note{ head = "A little love note:", hx = 30, hy = 56, hpx = 40, hcolor = DEEP, hw = 340, x = 30, y = 70, w = 370, h = 210, max = 50, min = 32, color = INK, quiet = DEEP }
        end)
    end
    if st.on.next_read then
        local e = st.list[1]
        p:tilt(4, 706, 1010, -10, -40, 480, 400, { sprite = "envback", scale = 0.86 }, function(q)
            if #st.list > 1 then
                q:rect(30, -24, 400, 280, "#FFFDF8")
                q:put("Next, my dear:", 48, 22, 42, { color = DEEP, w = 360 })
                local n = #st.list
                for i, x in ipairs(st.list) do q:cover(x.book, 48 + (i - 1) * 124, 38, 112, 165) end
            elseif e then
                q:rect(196, -14, 240, 250, "#FFFDF8")
                q:cover(e.book, 34, -8, 150, 220)
                q:put("Next, my dear:", 212, 38, 40, { color = DEEP, w = 210 })
                q:title(e.book.title, 212, 86, 212, { 40, 37, 34, 31, 28 }, 2, { title = true, color = INK, long = 3, long_at = 33 })
            else
                q:rect(60, -14, 340, 250, "#FFFDF8")
                q:flow({ { "No unread books to love yet", INK } }, 230, 50, 300, 48, 52, 3, { align = "center" })
            end
            q:blit("envfront", -10, -40)
            if st.more then q:put("another", 230, 264, 32, { color = "#FFE9EE", align = "center", w = 104 }) end
        end)
        if #st.list > 1 then for i in ipairs(st.list) do p:nextZone(746 + (i - 1) * 107, 1036, 100, 140, i) end else p:nextZone(690, 980, 420, 340) end
        if st.more then p:anotherZone(810, 1180, 170, 130) end
    end
    if st.goal then
        local n = st.n
        for i = 0, n - 1 do
            local u = i / math.max(1, n - 1)
            p:blit(i < st.lit and "pearlon" or "pearloff", 120 + (34 + u * 956) - 18, 1346 + math.sin(u * math.pi) * 26 - 18)
        end
        p:blit("ends", 80, 1300)
        p:put(st.praise or st.exact and st.unit == "minutes" and st.got .. " of " .. st.n .. " pearls strung today" or st.got .. " of " .. st.goal.n .. " " .. st.unit .. " strung today",
            196, 1322, st.praise and 52 or 44, { color = st.praise and DEEP or INK, w = 510 })
        p:goalZone(80, 1284, 640, 130); p:goalZone(720, 1326, 460, 90)
    end
end
function S.coquette.tabs(p, tabs, zone, on)
    if p.short then
        return row(p, on, tabs, zone, 126, 253, 1387, 50, 1262, 142, { p:col("accent", "#B92B56"), p:col("text", "#4A1A2C") }, { bold = true })
    end
    row(p, on, tabs, zone, 126, 253, 1650, 48, 1470, 210, { p:col("accent", "#B92B56"), p:col("text", "#4A1A2C") }, { bold_on = true })
end

-- ================================================================ Night Owl
S.owl = { art = true, chrome = { 590, 20 }, menu_at = { 632, 50 }, close_at = { 1201, 61 },
    lines = { "Every window is lit.", "Sleep well, night owl.", "Good girl.", "One more chapter?" },
    fonts = { main = { "CinzelDecorative-Regular.ttf", "Philosopher-Regular.ttf" } },
    families = { { "accent", 42, 13, 0.3, "#F0C56B" }, { "accent2", 256, 9, 0.28, "#7C67B5" }, { "bg", 242, 14, 0.3, "#27234F" } },
    battery = { 1130, 72, 36, "#B9A5DE", "right" }, more = { 1204, 160, "#7C67B5", "#F3EBD3" }, clock_at = { 60, 30, 500, 190 } }
function S.owl.clock(p)
    local now = time()
    p:put((now:gsub("%s*[AP]M$", "")), 70, 150, 150, { title = true, bold = true, color = p:col("text", "#F3EBD3"), w = 480 })
    p:put(date(), 76, 204, 42, { color = p:col("muted", "#B9A5DE"), w = 470 })
end
function S.owl.draw(p, st)
    local LT, GOLD, LAV = p:col("text", "#F3EBD3"), p:col("accent", "#F0C56B"), p:col("muted", "#B9A5DE")
    if st.on.current then
        -- the moon fills as the book does
        local cx, cy, r, q = 850, 480, 300, st.q
        p:blit("moonoff", 450, 80)
        if q > 0 then
            local step = 1 / p.k
            for y = 0, 600, step do
                local v = (y - r) / r
                local half = math.sqrt(math.max(0, 1 - v * v)) * r
                local edge = half * (1 - 2 * q)
                if half - edge > 0.5 then p:part("moonon", cx + edge, cy - r + y, r + edge, y, half - edge, step) end
            end
        end
        local name = along(q, { { 0.02, "new moon" }, { 0.35, "crescent moon" }, { 0.65, "half moon" }, { 0.95, "gibbous moon" }, { 1, "full moon" } })
        local lines = st.page and { "page " .. st.page, "of " .. st.pages } or { math.floor(q * 100 + 0.5) .. "%", "read" }
        local dark = "#3B2A12"
        if not st.book then p:put("moonless", 850, 496, 62, { bold = true, color = LT, align = "center", w = 480 })
        elseif q > 0.35 and q <= 0.65 then
            local tx = cx + r * (1 - 2 * q)
            p:put(name:match("^%S+"), (cx - r + tx) / 2 + 12, 480, 62, { bold = true, color = LT, align = "center", w = tx - cx + r - 60 })
            p:put("moon", (cx - r + tx) / 2 + 12, 536, 62, { bold = true, color = LT, align = "center", w = tx - cx + r - 60 })
            for i, l in ipairs(lines) do p:put(l, (cx + r + tx) / 2 - 10, 442 + i * 46, 40, { bold = true, color = dark, align = "center", w = cx + r - tx - 50 }) end
        else
            local lit = q > 0.65
            local x = lit and cx + r * (1 - q) or cx - r * q
            local col, w = lit and dark or LT, 2 * r * (lit and q or 1 - q) - 90
            p:put(name, x, 466, 62, { bold = true, color = col, align = "center", w = w })
            p:put(table.concat(lines, " "), x, 526, 42, { bold = true, color = col, align = "center", w = w })
        end
        if st.book then p:tilt(-3, 90, 300, 0, 0, 300, 440, { shadow = true }, function(s) s:cover(st.book, 0, 0, 300, 440) end) end
        local o = { title = true, bold = true, color = LT }
        if p:width(st.title, 56, o) <= 1110 then p:title(st.title, 76, 868, 1110, { 84, 76, 68, 62, 56 }, 1, o)
        else p:title(st.title, 76, 822, 1110, { 50, 45, 40, 35 }, 2, o) end
        local aw = st.author and p:put(st.author, 80, 922, 46, { color = LAV, w = 420 }) or p:put("the owl has a few ideas", 80, 922, 46, { color = LAV })
        if st.duration then p:put("about " .. st.duration .. " until the full moon", 80 + math.max(aw + 44, 390), 922, 42, { color = GOLD, w = 1190 - 80 - math.max(aw + 44, 390) }) end
        p:bookZone(60, 230, 1100, 710)
    end
    if st.on.today_time then
        -- the week as a constellation: brighter and higher means more minutes
        local max = 60
        for _, d in ipairs(st.week) do max = math.max(max, d.minutes) end
        local pts = {}
        for i, d in ipairs(st.week) do pts[i] = { 110 + (i - 1) * 118, 1206 - d.minutes / max * 146 } end
        p:line(pts, 2.5, "#8D7DBB")
        local now = os.date("*t")
        for i, d in ipairs(st.week) do
            local x, y, m = pts[i][1], pts[i][2], d.minutes / max
            if d.minutes == 0 then p:rect(x - 9, y - 9, 18, 18, LAV, 9); p:rect(x - 6, y - 6, 12, 12, "#1B1938", 6)
            else local s = math.floor((0.36 + m * 0.64) * 10 + 0.5) / 10; p:blit("star", x - 70 * s, y - 70 * s, s) end
            local name = os.date("%a", os.time{ year = now.year, month = now.month, day = now.day - 7 + i, hour = 12 })
            p:put(name, x, 1262, 36, { bold = i == 7, color = i == 7 and GOLD or LAV, align = "center" })
            if d.minutes > 0 then p:put(d.minutes .. "m", x, y - 34 - m * 32, 32, { color = LT, align = "center" }) end
        end
    end
    p:flip(1206, 1248)
    if st.quote then p:note{ x = 600, y = 1290, w = 636, h = 130, max = 42, min = 31, small = 28, lead = 1.06, align = "right", color = LT, quiet = LAV } end
    if st.on.next_read then
        local e = st.list[1]
        if #st.list > 1 then
            for i, x in ipairs(st.list) do local cx = 1098 - i * 84; p:cover(x.book, cx, 1122, 78, 116); p:nextZone(cx, 1100, 84, 150, i) end
        elseif e then
            p:tilt(4, 956, 1000, 0, 0, 136, 200, { shadow = true }, function(s) s:cover(e.book, 0, 0, 136, 200) end)
            p:blit("string", 1000, 1190); p:nextZone(930, 990, 330, 260)
        end
        p:put(e and "The owl suggests" or "The owl is out of ideas", 1236, 1318, 36, { color = LAV, align = "right", w = 480 })
        if e then p:put(#st.list > 1 and "any of these three" and "one of these" or e.book.title, 1236, 1362, 42, { bold = true, color = LT, align = "right", w = 620 }) end
        if st.more then local w = p:put("ask again", 1236, 1408, 34, { color = GOLD, align = "right" }); p:rect(1236 - w, 1415, w, 2, GOLD); p:anotherZone(1000, 1376, 264, 60) end
    end
    if st.goal then
        for i = 0, st.lit - 1 do
            local n = i * 30 / st.n
            p:blit("window", 104 + (math.floor(n) % 10) * 37, 1396 + math.floor(n / 10) * 42)
            if st.n < 30 then for j = math.floor(n) + 1, math.ceil((i + 1) * 30 / st.n) - 1 do p:blit("window", 104 + (j % 10) * 37, 1396 + math.floor(j / 10) * 42) end end
        end
        p:put(st.praise or st.goal.n == 30 and st.got .. " of 30 windows lit" or st.got .. " of " .. st.goal.n .. " " .. st.unit .. ": lights on", 524, 1452, 44, { bold = true, color = st.praise and GOLD or LT, w = 700 })
        p:goalZone(60, 1320, 450, 205); p:goalZone(510, 1416, 754, 100)
    end
    local f = {}
    if st.on.today_time then f[1] = some(st.minutes, "minute", "minutes") end
    if st.on.today_pages then f[#f + 1] = some(st.today_pages, "page", "pages") end
    if #f > 0 then p:put(table.concat(f, " and ") .. " today", 524, 1498, 38, { color = LAV, w = 700 }) end
end
function S.owl.tabs(p, tabs, zone, on)
    row(p, on, tabs, zone, 126, 253, 1648, 40, 1532, 148, { p:col("accent", "#F0C56B"), p:col("muted", "#C9BEE6") }, { bold_on = true })
end

-- ================================================================ Academic
S.academic = { art = true, chrome = { 830, 50 }, menu_at = { 876, 96 }, close_at = { 1186, 100 },
    lines = { "Top marks.", "With honors.", "See me after class.", "Good girl." },
    fonts = { main = { "SpecialElite-Regular.ttf", "SpecialElite-Regular.ttf" }, alt = { "IMFePIit28P.ttf", "IMFePIit28P.ttf" }, caps = { "IMFeENsc28P.ttf", "IMFeENsc28P.ttf" } },
    families = { { "accent", 39, 7, 0.5, "#C79A45" }, { "accent3", 4, 9, 0.6, "#A32A22" }, { "bg", 24, 7, 0.42, "#5B3820" } },
    battery = { 690, 116, 36, "#F0D9A0", "center" }, more = { 1070, 100, "#C79A45", "#3B270B" }, clock_at = { 100, 52, 440, 98 } }
function S.academic.clock(p)
    p:put(time(), 320, 104, 56, { face = "caps", title = true, color = "#3B270B", align = "center", w = 420 })
    p:put(date(), 320, 142, 32, { face = "alt", color = "#3B270B", align = "center", w = 420 })
end
function S.academic.draw(p, st)
    local INK, RED, BLUE = p:col("text", "#26201A"), p:col("accent3", "#A32A22"), p:col("accent2", "#2F4A6B")
    if st.on.current then
        local x, y, b = 62, 258, st.book
        if b then
            local a = st.author or "Anonymous"
            local last = a:match("(%S+)%s*$") or a
            local first = a:sub(1, #a - #last):gsub("%s+$", "")
            local sum = 0
            for i = 1, #a do sum = (sum * 7 + a:byte(i)) % 900 end
            p:put("FIC", x + 20, y + 66, 44, { color = INK }); p:put(last:sub(1, 1):upper() .. sum + 100, x + 20, y + 140, 40, { color = INK, w = 144 }); p:put(os.date("%Y"), x + 20, y + 194, 40, { color = INK })
            p:put(last .. (first ~= "" and ", " .. first or ""), x + 196, y + 72, 50, { color = INK, w = 900 })
            local end_y, px = p:title(st.title .. ".", x + 236, y + 146, 566, { 58, 50, 44, 38 }, 2, { color = INK, lead = 1.2 })
            local ly = end_y + 54
            if st.page then p:put(st.pages .. " p.  " .. (st.q >= 1 and "Read to the last page." or "Now reading at p. " .. st.page), x + 196, ly, 36, { color = INK, w = 600 }); ly = ly + 54 end
            if st.duration then p:put(st.duration .. " of reading remain.", x + 196, ly, 36, { color = INK, w = 600 }); ly = ly + 54 end
            if #b.genres > 0 and ly < y + 340 then
                local g = {}
                for i = 1, math.min(2, #b.genres) do g[i] = i .. ". " .. b.genres[i] .. "." end
                p:put(table.concat(g, "  "), x + 196, ly + 10, 36, { color = INK, w = 600 })
            end
            p:tilt(3, 874, 464, -10, -10, 280, 395, { fill = "#FFFFFF", shadow = true }, function(q) q:cover(b, 0, 0, 260, 375) end)
            p:blit("clip", 950, 380)
            local n = st.pages or 100
            for i = 0, 5 do
                p:put(st.pages and math.floor(n * i / 5 + 0.5) or i * 20, 96 + 20 + i * 132, 860, 30, { color = "#26201A", align = i == 0 and "left" or i == 5 and "right" or "center" })
            end
            p:blit("pencil", 96 + 20 + st.q * 660 - 30, 606)
        else
            p:put("FIC", x + 20, y + 66, 44, { color = INK }); p:put("On loan: nothing.", x + 196, y + 72, 50, { color = INK, w = 900 })
            p:flow({ { "No book is open. Borrow one from the card marked SEE ALSO and this record fills itself in.", INK } }, x + 196, y + 150, 860, 40, 54, 4)
        end
        p:bookZone(62, 258, 1136, 640)
    end
    if st.on.today_time or st.on.today_pages then
        p:tilt(-1.4, 74, 936, 0, 0, 560, 452, { fill = "#FBF4E0", shadow = true }, function(q)
            q:put("DATE DUE", 280, 54, 46, { face = "caps", color = "#26201A", align = "center" })
            q:rect(20, 71, 520, 2.5, "#26201A"); q:rect(279, 72, 2.5, 368, "#26201A")
            for i = 1, 6 do q:rect(20, 72 + 61 * i, 520, 1.6, "#B9A985") end
            -- one stamp for each of the last ten days with reading
            local days = {}
            for d, secs in pairs(st.days) do if secs >= 60 then days[#days + 1] = d end end
            table.sort(days, function(m, n) return m > n end)
            local n = math.min(10, #days)
            for i = 1, n do
                local d = days[n + 1 - i]
                local yy, mm, dd = d:match("(%d+)-(%d+)-(%d+)")
                local today = d == os.date("%Y-%m-%d")
                q:put(os.date("%b ", os.time{ year = yy, month = mm, day = dd, hour = 12 }):upper() .. tonumber(dd), 150 + (i - 1) % 2 * 262 + ({ 0, 6, -8, 4, -4 })[i % 5 + 1], 118 + math.floor((i - 1) / 2) * 61, 42,
                    { color = today and "#A32A22" or ({ "#4B4377", "#7A7398", "#5D558A" })[i % 3 + 1], align = "center" })
            end
            if st.on.today_time then q:put(st.minutes .. " min" .. (st.on.today_pages and "" or " today"), 24, 430, 34, { color = "#26201A", w = 245 }) end
            if st.on.today_pages then q:put(st.today_pages .. " pp. today", 300, 430, 34, { color = "#26201A", w = 240 }) end
        end)
    end
    if st.goal then
        p:tilt(3, 668, 956, 0, 0, 520, 176, { fill = "#D9C79C", shadow = true }, function(q)
            q:put(st.praise or "Daily goal", 24, 50, st.praise and 42 or 34, { face = "alt", color = st.praise and "#A32A22" or "#26201A", w = 340 })
            q:put(st.got .. " of " .. st.goal.n .. " " .. st.unit, 24, 98, 36, { color = "#26201A", w = 345 })
            for i = 0, st.n - 1 do
                local x, y = 26 + (i % 15) * 31, 118 + math.floor(i / 15) * 24
                if i < st.lit then q:rect(x, y, 23, 17, RED) else q:box(x, y, 23, 17, 2, RED) end
            end
            q:blit("stamp", 384, 0, 0.82)
            q:put(st.met and "GOAL" or tostring(st.goal.n - st.got), 441, 54, 28, { color = BLUE, align = "center", w = 78 })
            q:put(st.met and "MET" or "TO GO", 441, 80, 22, { color = BLUE, align = "center", w = 74 })
        end)
        p:goalZone(660, 940, 560, 200)
    end
    p:flip(1200, 1394)
    if st.quote then
        p:tilt(-1.5, 690, 1160, 0, 0, 506, 236, { fill = "#F6EBD0", shadow = true }, function(q)
            q:rect(0, 61, 506, 3, RED)
            q:note{ head = "NOTED IN THE MARGIN", hx = 24, hy = 46, hpx = 36, hcolor = RED, hw = 460, x = 24, y = 72, w = 458, h = 156, max = 46, min = 30, face = "alt", color = "#26201A", quiet = BLUE, from_face = "alt", lead = 1.05 }
        end)
    end
    if st.on.next_read then
        local e = st.list[1]
        p:tilt(-1.5, 690, 1160, 0, 0, 506, 236, { fill = "#F6EBD0", shadow = true }, function(q)
            q:rect(0, 61, 506, 3, RED)
            q:put("SEE ALSO", #st.list > 1 and 24 or 172, 46, 40, { color = RED })
            if st.more then local w = q:put("another", 484, 46, 34, { face = "alt", color = BLUE, align = "right" }); q:rect(484 - w, 53, w, 2, BLUE) end
            if #st.list > 1 then for i, x in ipairs(st.list) do q:cover(x.book, 30 + (i - 1) * 160, 74, 102, 150) end
            elseif e then
                q:cover(e.book, 24, 34, 126, 184)
                local last = q:title(e.book.title .. ".", 172, 112, 320, { 38, 34, 30 }, 2, { color = "#26201A", lead = 1.12 })
                q:put(e.reason .. ".", 172, math.max(206, last + 40), 32, { face = "alt", color = "#26201A", w = 320 })
            else q:flow({ { "No unread books are shelved here yet.", "#26201A" } }, 24, 112, 460, 38, 46, 3) end
        end)
        if #st.list > 1 then for i in ipairs(st.list) do p:nextZone(710 + (i - 1) * 160, 1226, 130, 170, i) end else p:nextZone(690, 1200, 510, 200) end
        if st.more then p:anotherZone(1010, 1140, 200, 80) end
    end
end
function S.academic.tabs(p, tabs, zone, on)
    for i, tab in ipairs(tabs) do
        p:put(tab[2], 132 + (i - 1) * 249, i == on and 1530 or 1518, 31, { color = i == on and "#A32A22" or "#26201A", align = "center", w = 166 })
        zone(12 + (i - 1) * 249, 1430, 249, 250, tab[1])
    end
end

-- ================================================================ Cottagecore
S.cottage = { art = true, chrome = { 620, 24 }, menu_at = { 664, 66 }, close_at = { 1196, 72 },
    lines = { "The whole bed’s in bloom!", "Home in time for tea.", "Good girl.", "Look what you grew." },
    fonts = { main = { "Fondamento-Regular.ttf", "AveriaSerifLibre-Regular.ttf" } },
    families = { { "accent", 9, 10, 0.55, "#B2452E" }, { "accent2", 88, 26, 0.22, "#A3BE79" }, { "accent3", 33, 7, 0.45, "#B98654" } },
    battery = { 1130, 86, 36, "#34301F", "right" }, more = { 1196, 176, "#B2452E", "#FFF7E2" }, clock_at = { 90, 68, 380, 130 } }
function S.cottage.clock(p)
    p:put(time(), 276, 140, 72, { title = true, color = "#FFF7E2", align = "center", w = 350 })
    p:put(date(), 276, 184, 32, { color = "#FFF7E2", align = "center", w = 350 })
end
function S.cottage.draw(p, st)
    local INK, RED = p:col("text", "#34301F"), p:col("accent", "#B2452E")
    if st.on.current then
        if st.book then p:tilt(-3, 74, 316, 0, 0, 312, 458, { shadow = true }, function(q) q:cover(st.book, 0, 0, 312, 458) end) end
        local last = p:title(st.title, 500, 436, 660, { 112, 100, 88, 78, 70, 62, 55 }, 2, { title = true, color = INK, lead = 1.0, long = 3, long_at = 80 })
        local y = last + 62
        if st.author then p:put("by " .. st.author, 504, y, 46, { color = RED, w = 640 }); y = y + 62 end
        if st.duration then p:put("about " .. st.duration .. " to the cottage door", 504, math.min(y, 690), 38, { color = INK, w = 480 })
        elseif not st.book then p:put("plant one from the packet below", 504, y, 38, { color = INK, w = 480 }) end
        -- flowers open behind you on the garden path
        local function at(u) return 40 + u * 1010, 948 + math.sin(u * 7.2) * 34 end
        for i = 0, 22 do
            local u = i / 23
            local x, y0 = at(u)
            for s = -1, 1, 2 do
                local xx, yy = x + ((i * 7 + s * 3) % 11 - 5), y0 + s * 50 + (i * 5 % 7 - 3)
                if xx < 1000 then p:blit(st.book and u <= st.q and "bloom" .. (i + s) % 5 or "sprout", xx - 22, yy - 22) end
            end
        end
        if st.book then
            local x, y0 = at(math.max(0.06, math.min(0.94, st.q)))
            p:blit("snail", x - 80, y0 - 80)
            p:put(st.where, 60, 1094, 46, { title = true, color = INK, w = 420 })
            p:put(along(st.q, { { 0.05, "the garden gate is open" }, { 0.35, "most of the garden to go" }, { 0.6, "half the garden to go" }, { 0.85, "you can smell the chimney" }, { 0.99, "nearly at the door" }, { 1, "home at last" } }),
                1200, 1094, 42, { color = INK, align = "right", w = 640 })
        end
        p:bookZone(40, 290, 1220, 820)
    end
    p:blit("front", 0, 740)
    local jars = {}
    if st.on.today_time then jars[1] = { "jar1", st.minutes, st.minutes == 1 and "minute" or "minutes" } end
    if st.on.today_pages then jars[#jars + 1] = { "jar2", st.today_pages, st.today_pages == 1 and "page" or "pages" } end
    for i, j in ipairs(jars) do
        local x = i == 1 and 66 or 316
        p:blit(j[1], x - 6, 1108)
        p:put(j[2], x + 110, 1312, 76, { title = true, color = INK, align = "center", w = 130 })
        p:put(j[3], x + 110, 1350, 32, { color = INK, align = "center", w = 132 })
    end
    p:flip(1186, 1388)
    if st.quote then
        p:tilt(2, 610, 1124, 0, 0, 580, 268, { sprite = "packet", shadow = 16 }, function(q)
            q:note{ head = "Words to plant", hx = 24, hy = 66, hpx = 46, htitle = true, hcolor = "#FFF7E2", x = 26, y = 94, w = 528, h = 164, max = 44, min = 30, color = "#34301F", quiet = RED, align = "center" }
        end)
    end
    if st.on.next_read then
        local e = st.list[1]
        p:tilt(2, 610, 1124, 0, 0, 580, 268, { sprite = "packet", shadow = 16 }, function(q)
            q:put("Plant next", 24, 66, 46, { title = true, color = "#FFF7E2" })
            if st.more then local w = q:put("or another", 556, 64, 34, { color = "#FFF7E2", align = "right" }); q:rect(556 - w, 71, w, 2, "#FFF7E2") end
            if #st.list > 1 then for i, x in ipairs(st.list) do q:cover(x.book, 40 + (i - 1) * 180, 96, 108, 160) end
            elseif e then
                q:cover(e.book, 24, 98, 108, 158)
                local last = q:title(e.book.title, 156, 138, 406, { 38, 36, 34, 31, 28 }, 1, { title = true, color = "#34301F", long = 2, long_at = 32 })
                q:put(e.reason, 156, last + 44, 31, { color = "#34301F", w = 406 })
                local about = {}
                if e.book.genres[1] then about[1] = e.book.genres[1] end
                if e.book.moods[1] then about[#about + 1] = e.book.moods[1]:lower() end
                if e.book.pages and #about < 3 then about[#about + 1] = e.book.pages .. " pages" end
                if last < 160 then q:put(table.concat(about, ", "), 156, last + 88, 31, { color = RED, w = 406 }) end
            else q:flow({ { "No seeds left: every book here has been read.", "#34301F" } }, 24, 140, 530, 38, 48, 2) end
        end)
        if #st.list > 1 then for i in ipairs(st.list) do p:nextZone(630 + (i - 1) * 180, 1216, 150, 190, i) end else p:nextZone(600, 1200, 600, 200) end
        if st.more then p:anotherZone(960, 1126, 240, 90) end
    end
    if st.goal then
        for i = 0, st.n - 1 do
            local x = 44 + i * 1177 / math.max(1, st.n - 1)
            if i < st.lit then p:blit("bloom" .. i % 5, x - 22, 1450) else p:blit("sproutdark", x - 22, 1452) end
        end
        p:put(st.praise or st.got .. " of " .. st.goal.n .. " " .. st.unit .. " in bloom", 1200, 1444, 34, { title = true, color = st.praise and RED or INK, align = "right", w = 580 })
        p:goalZone(0, 1410, 1264, 110)
    end
end
function S.cottage.tabs(p, tabs, zone, on)
    row(p, on, tabs, zone, 126, 253, 1606, 40, 1540, 140, { p:col("accent", "#B2452E"), "#FFF7E2" }, { title = true })
end

-- ================================================================ Antique Rose
local WREATH = { { 564, 771 }, { 436, 737 }, { 327, 674 }, { 247, 587 }, { 205, 484 }, { 205, 376 }, { 247, 273 }, { 327, 186 }, { 436, 123 }, { 564, 89 },
    { 700, 89 }, { 828, 123 }, { 937, 186 }, { 1017, 273 }, { 1059, 376 }, { 1059, 484 }, { 1017, 587 }, { 937, 674 }, { 828, 737 }, { 700, 771 } }
S.rose = { art = true, chrome = { 10, 10 }, menu_at = { 58, 58 }, close_at = { 1206, 58 },
    lines = { "A diamond of the first water!", "The incomparable of the season!", "Good girl.", "The ton is speechless." },
    fonts = { main = { "PinyonScript-Regular.ttf", "CormorantGaramond-SemiBoldItalic.ttf" }, caps = { "Cinzel-Medium.ttf", "Cinzel-Medium.ttf" } },
    families = { { "accent", 346, 20, 0.12, "#D66F86" }, { "accent2", 95, 22, 0.22, "#7E9A66" }, { "accent3", 42, 11, 0.35, "#E3B95F" }, { "bg", 202, 16, 0.12, "#C9DCE8" } },
    battery = { 112, 72, 36, "#3E2430", "left", "#FFFAF0" }, more = { 1206, 176, "#94691C", "#FFFAF0" }, clock_at = { 392, 362, 480, 36 } }
function S.rose.clock(p)
    local h = tonumber(os.date("%H"))
    local now = time():gsub("%s*[AP]M$", "")
    p:put(date() .. ", at " .. now .. (h < 12 and " in the morning" or h < 17 and " in the afternoon" or " in the evening"), 632, 390, 30, { color = p:col("text", "#3E2430"), align = "center", w = 470 })
end
function S.rose.draw(p, st)
    local INK, ROSE, GD = p:col("text", "#3E2430"), p:col("accent", "#A83A58"), p:col("accent3", "#94691C")
    -- the wreath: a rose opens with every twentieth of the book
    local open = st.book and math.floor(st.q * 20 + 0.0001) or 0
    for i, a in ipairs(WREATH) do p:part(st.on.current and i <= open and "open" or "closed", a[1] - 100, a[2] - 100, (i - 1) % 5 * 200, math.floor((i - 1) / 5) * 200, 200, 200) end
    p:blit("sash", 560, 730)
    p:put("Lady Marginalia’s", 632, 284, 68, { title = true, color = INK, align = "center", w = 470 })
    p:put("SOCIETY  PAPERS", 632, 338, 28, { face = "caps", title = true, bold = true, color = GD, align = "center" })
    p:rect(406, 353, 452, 2, GD); p:rect(406, 358, 452, 2, GD)
    if st.praise then
        local last, px = p:title("“" .. st.praise .. "”", 632, 462, 510, { 72, 66, 60, 54, 48 }, 2, { title = true, color = ROSE, align = "center", lead = 0.96 })
        p:flow({ { upper(said(st.goal.n, st.unit == "pages" and "page" or "minute", st.unit)) .. " read and three cups poured. This author approves.", INK } }, 632, last + 48, 460, 32, 36, 3, { align = "center" })
    elseif st.on.current then
        local l
        if st.book then
            l = { { "My dear readers, a certain lady has been seen at ", INK }, { st.page and st.where or st.where:gsub(" read", ""), ROSE }, { " of ", INK }, { st.title, ROSE } }
            l[#l + 1] = { (st.author and ", by " .. st.author or "") .. ". ", INK }
            if open >= 20 then l[#l + 1] = { "Every rose is in bloom, and the scandal is complete.", INK }
            else
                l[#l + 1] = { upper(said(open, "rose is", "roses are")) .. " in bloom. " .. upper(said(20 - open, "remains", "remain")), INK }
                if st.left then l[#l + 1] = { ", and ", INK }; l[#l + 1] = { st.left >= 3600 and said(math.floor(st.left / 3600), "hour", "hours") or said(math.max(1, math.floor(st.left / 60)), "minute", "minutes"), ROSE }; l[#l + 1] = { " of scandal with them.", INK }
                else l[#l + 1] = { ".", INK } end
            end
        else l = { { "My dear readers, a certain lady is without a book. This author trusts the matter will be mended before supper.", INK } } end
        p:flow(l, 632, 440, 530, 36, 42, 5, { align = "center", bold = true })
    else p:flow({ { "My dear readers, there is nothing to report today, and this author is most displeased.", INK } }, 632, 450, 500, 37, 44, 4, { align = "center", bold = true }) end
    p:bookZone(290, 180, 690, 500)
    if st.book then
        p:tilt(-3, 112, 838, 0, 0, 280, 411, { shadow = true }, function(q) q:cover(st.book, 0, 0, 280, 411) end)
        p:bookZone(90, 820, 330, 440)
    end
    p:blit("quill", 380, 930)
    if st.goal then
        local share = math.min(1, st.got / st.goal.n)
        local at, full = { { 706, 1272, 1 }, { 872, 1186, 0.92 }, { 1108, 1216, 0.92 } }, {}
        -- each cup is a third of the goal: first the front one
        for i = 1, 3 do local f = share * 3 - (i - 1); full[i] = f >= 0.999 and 2 or f > 0.05 and 1 or 0 end
        for _, i in ipairs({ 3, 2, 1 }) do local c = at[i]; p:blit("cup" .. full[i], c[1] - 130 * c[3], c[2] - 120 * c[3], c[3]) end
        p:goalZone(560, 1100, 700, 270)
    end
    p:blit("front", -40, 1140)
    local y, room = 1456, (st.on.next_read or st.quote) and 650 or 1100
    if st.goal then
        local cups = math.min(1, st.got / st.goal.n) * 3
        p:put(st.met and "All three cups poured" or cups < 0.15 and "The tea is waiting" or cups < 1 and "The first cup is poured" or cups < 2 and "The second cup is cooling" or "One last cup", 60, y, 66, { title = true, color = INK, w = room })
        p:goalZone(40, 1400, room, 160)
    end
    local f = {}
    if st.goal then f[1] = st.got .. " of " .. st.goal.n .. " " .. st.unit end
    if st.on.today_time and st.unit ~= "minutes" then f[#f + 1] = some(st.minutes, "minute", "minutes") end
    if st.on.today_pages and st.unit ~= "pages" then f[#f + 1] = some(st.today_pages, "page", "pages") end
    if #f > 0 then p:put(table.concat(f, ", and ") .. " today", 64, y + 50, 38, { bold = true, color = ROSE, w = room }) end
    p:flip(1206, 1392)
    if st.quote then
        local x, y0 = 738, 1390
        p:shade(x + 6, y0 + 9, 470, 150); p:rect(x, y0, 470, 150, "#FFFDF7"); p:box(x + 8, y0 + 8, 454, 134, 3, p:col("accent3", "#E3B95F"))
        p:note{ x = x + 24, y = y0 + 13, w = 422, h = 126, max = 42, min = 29, small = 28, lead = 1, bold = true, align = "center", color = INK, quiet = ROSE }
    end
    if st.on.next_read then
        local x, y0, e = 738, 1390, st.list[1]
        p:shade(x + 6, y0 + 9, 470, 150); p:rect(x, y0, 470, 150, "#FFFDF7"); p:box(x + 8, y0 + 8, 454, 134, 3, p:col("accent3", "#E3B95F"))
        if #st.list > 1 then
            p:covers(x + 20, y0 + 17, 270, 116)
            p:put("You are invited", x + 290, y0 + 62, 30, { bold = true, color = GD, w = 164 })
            if st.more then local w = p:put("ask for others", x + 290, y0 + 110, 28, { bold = true, color = ROSE, w = 160 }); p:rect(x + 290, y0 + 116, w, 2, ROSE); p:anotherZone(x + 284, y0 + 70, 186, 80) end
        elseif e then
            p:cover(e.book, x + 20, y0 + 17, 79, 116); p:nextZone(x, y0, 470, 150)
            p:put("You are invited to read", x + 116, y0 + 48, 32, { bold = true, color = GD, w = 336 })
            p:put(e.book.title, x + 116, y0 + 88, 38, { title = true, color = INK, w = 336 })
            if st.more then local w = p:put("decline, and ask for another", x + 116, y0 + 124, 29, { bold = true, color = ROSE, w = 336 }); p:rect(x + 116, y0 + 130, w, 2, ROSE); p:anotherZone(x + 104, y0 + 98, 366, 62) end
        else p:put("No new books to introduce", x + 28, y0 + 88, 34, { color = INK, w = 410 }) end
    end
end
function S.rose.tabs(p, tabs, zone, on)
    local r, g, b = p.t.bg:match("#(%x%x)(%x%x)(%x%x)")
    local dark = tonumber(r, 16) * 0.3 + tonumber(g, 16) * 0.6 + tonumber(b, 16) * 0.1 < 120 -- the bar follows the wall
    row(p, on, tabs, zone, 128, 252, 1642, 33, 1580, 100, { p:col("accent", "#A83A58"), dark and "#FFFAF0" or p:col("text", "#3E2430") }, { title = true, face = "caps", bold = true })
end

-- ================================================================ Plain Paper
S.plain = { menu_at = { 88, 54 }, close_at = { 1194, 54 },
    lines = { "EXTRA! GOAL MET!", "READER TRIUMPHS AGAIN", "GOOD GIRL." },
    fonts = { main = { "Spectral-Medium.ttf", "IMFePIrm28P.ttf" }, alt = { "Spectral-Medium.ttf", "IMFePIit28P.ttf" }, mast = { "PirataOne-Regular.ttf", "PirataOne-Regular.ttf" } },
    battery = { 1152, 66, 28, "#111111", "right" }, more = { 1194, 134, "#111111", "#FFFFFF" }, clock_at = { 48, 206, 330, 42 } }
function S.plain.controls(p, arrow, close)
    local K = p:col("text", "#111111")
    if arrow then p:line({ { 60, 44 }, { 88, 64 }, { 116, 44 } }, 7, K) end
    if close then p:line({ { 1178, 38 }, { 1210, 70 } }, 7, K); p:line({ { 1210, 38 }, { 1178, 70 } }, 7, K) end
end
function S.plain.clock(p) p:put(time() .. " edition", 52, 238, 32, { title = true, bold = true, color = p:col("text", "#111111"), w = 320 }) end
function S.plain.draw(p, st)
    local K, GR = p:col("text", "#111111"), p:col("muted", "#555555")
    local PAPER = p.t.bg
    local bold = function(o) o.title, o.bold, o.color = true, true, o.color or K; return o end
    local med = function(o) o.title, o.color = true, o.color or K; return o end
    local it = function(o) o.face, o.color = "alt", o.color or K; return o end
    p:put("The Moody Shelf", 632, 164, 150, { face = "mast", title = true, color = K, align = "center", w = 860 })
    p:rect(48, 189, 1168, 6, K); p:rect(48, 200, 1168, 2, K); p:rect(48, 251, 1168, 2, K)
    if st.on.clock then p:put(date() .. os.date(", %Y"), 632, 238, 32, med{ align = "center", w = 480 }) end
    p:put("Price: one more chapter", 1212, 238, 32, it{ align = "right", w = 330 })
    -- headline
    if st.on.current then
        local name = st.title:gsub("^[Tt]he ", ""):gsub("^[Aa]n? ", "")
        if #name > 30 then -- headlines are short
            local cut = ""
            for word in name:gmatch("%S+") do if #cut + #word < 28 then cut = cut == "" and word or cut .. " " .. word else break end end
            name = (cut ~= "" and cut or name:sub(1, 26)):gsub("%s+[%a]?[%a]?[%a]?$", "")
        end
        local one, two
        if st.praise then one, two = st.praise, "‘" .. name:upper() .. "’ READER REJOICES"
        elseif not st.book then one, two = "READER SEEN", "WITHOUT A BOOK"
        else
            one = along(st.q, { { 0.05, "READER BEGINS" }, { 0.3, "READER HOOKED" }, { 0.45, "READER PRESSES ON" }, { 0.58, "READER HALFWAY" }, { 0.85, "READER RACES" }, { 0.99, "READER NEARS END" }, { 1, "READER FINISHES" } })
            two = along(st.q, { { 0.05, "" }, { 0.3, "BY " }, { 0.45, "WITH " }, { 0.58, "THROUGH " }, { 0.85, "THROUGH " }, { 0.99, "OF " }, { 1, "" } }) .. "‘" .. name:upper() .. "’"
        end
        local function banner(s, base, max) -- as wide as the page allows
            local px = math.min(max, max * 1160 / p:width(s, max, { title = true, bold = true }))
            p:put(s, 632, base, px, bold{ align = "center", w = 1168 })
        end
        banner(one, 358, 122); banner(two, 468, 100)
        p:put(st.duration and "About " .. st.duration .. " remain, says source close to the bookmark" or st.book and st.q >= 1 and "Bookmark now looking for new work" or st.book and "Bookmark declines to say how long remains" or "Neighbors express concern; see classifieds below", 632, 532, 42, it{ align = "center", w = 1160 })
        p:rect(48, 559, 1168, 2, K)
        if st.book then
            p:cover(st.book, 48, 584, 368, 540, true); p:box(48, 584, 368, 540, 3, K)
            p:put("The novel" .. (st.author and ", by " .. st.author or "") .. ".", 48, 1160, 29, it{ w = 368 })
            -- lead story, with its big first letter
            local story = {}
            if st.page then story[1] = "age " .. st.page .. " of " .. st.pages .. " was turned today in " .. (st.author and st.author .. "’s novel" or "the novel") else story[1] = "eople report the novel is " .. st.where end
            story[1] = story[1] .. ", putting the reader " .. along(st.q, { { 0.08, "at the very start." }, { 0.45, "well on the way." }, { 0.56, "at the exact middle." }, { 0.9, "past the point of no return." }, { 0.995, "within sight of the end." }, { 1, "at the very end." } })
            if st.minutes > 0 then story[2] = upper(said(st.today_pages, "page", "pages")) .. " went by in " .. some(st.minutes, "minute", "minutes") .. "." else story[2] = "No pages were turned today, so far." end
            if st.streak > 1 then story[2] = story[2] .. " It is the " .. ordinal(st.streak) .. " day of reading in a row." end
            p:rect(446, 590, 118, 122, K); p:put("P", 505, 694, 118, bold{ color = PAPER, align = "center" })
            local last = p:flow({ { story[1], K } }, 582, 626, 634, 40, 48, 3)
            p:flow({ { story[2], K } }, 446, 778, 770, 40, 48, 2)
        else
            p:box(48, 584, 368, 540, 3, K); p:flow({ { "Artist’s impression of a book, pending", GR } }, 232, 820, 280, 38, 46, 4, { face = "alt", align = "center" })
            p:flow({ { "The reader was last seen near a shelf, looking undecided. Anyone with a good recommendation is asked to come forward. A list of suspects appears below.", K } }, 446, 640, 770, 46, 58, 5) end
        p:rect(446, 861, 770, 2, K); p:put("THE STORY SO FAR", 446, 906, 34, bold{}); p:put(math.floor(st.q * 100 + 0.5) .. "%", 1216, 906, 44, bold{ align = "right" })
        p:part("hatch", 446, 926, 0, 0, 770, 54); p:box(446, 926, 770, 54, 3, K)
        local x = 446 + 770 * st.q
        p:rect(446, 926, math.max(2, 770 * st.q), 54, K); p:rect(x - 2, 916, 4, 96, K)
        if st.pages then
            if st.q > 0.05 then p:put("1", 446, 1018, 30, med{}) end
            local here, right = (st.q >= 1 and "the end, p. " or "you are here, p. ") .. st.page, st.q > 0.55
            p:put(here, right and x - 12 or x + 12, 1018, 32, it{ align = right and "right" or "left" })
            if st.q < 0.95 then p:put(st.pages, 1216, 1018, 30, med{ align = "right" }) end
        end
        p:rect(446, 1043, 770, 2, K)
        p:bookZone(48, 270, 1168, 770)
    end
    local f = {}
    if st.on.today_time then f[1] = { st.minutes, st.minutes == 1 and "minute" or "minutes", "today" } end
    if st.on.today_pages then f[#f + 1] = { st.today_pages, st.today_pages == 1 and "page" or "pages", "today" } end
    f[#f + 1] = { st.streak, st.streak == 1 and "day" or "days in", st.streak == 1 and "so far" or "a row" }
    for i, e in ipairs(f) do
        local x = 446 + (i - 1) * 260
        local w = p:put(e[1], x, 1118, 84, bold{ w = 140 })
        p:put(e[2], x + w + 12, 1088, 32, med{ w = 240 - w }); p:put(e[3], x + w + 12, 1122, 32, med{ w = 240 - w })
    end
    p:rect(48, 1179, 1168, 6, K); p:rect(48, 1190, 1168, 2, K); p:rect(429, 1210, 2, 322, K); p:rect(805, 1210, 2, 322, K)
    -- puzzle: today's goal
    if st.goal then
        p:put("DAILY PUZZLE", 48, 1240, 34, bold{})
        local rows = math.ceil(st.n / 6)
        local rh = math.min(44, 220 / rows)
        for i = 0, st.n - 1 do
            local x, y = 48 + (i % 6) * 59, 1258 + math.floor(i / 6) * rh
            if i < st.lit then p:rect(x, y, 59, rh, K); p:box(x, y, 59, rh, 1, GR) else p:box(x, y, 60, rh + 1, 2.5, K); p:put(i + 1, x + 6, y + 20, 18, med{ color = GR }) end
        end
        p:put(st.met and "solved! " .. st.got .. " of " .. st.goal.n .. (st.unit == "pages" and " pages" or " min.") or st.got .. " of " .. st.goal.n .. (st.unit == "pages" and " pages" or " min.") .. " solved", 48, 1520, 34, it{ w = 370 })
        p:goalZone(40, 1200, 385, 340)
    end
    -- classified: the next read
    p:flip(452, 1472, 780, 1500)
    if st.quote then p:note{ head = "QUOTE OF THE DAY", hx = 618, hy = 1240, hpx = 30, hbold = true, halign = "center", hw = 360, x = 446, y = 1262, w = 344, h = 250, max = 46, min = 30, small = 27, face = "alt", align = "center", color = K, quiet = K } end
    if st.on.next_read then
        p:put("WANTED: NEXT READ", 618, 1240, 30, bold{ align = "center", w = 360 })
        local e = st.list[1]
        if #st.list > 1 then p:covers(450, 1262, 340, 208, 0, 0, true)
        elseif e then
            p:cover(e.book, 450, 1262, 142, 208, true); p:box(450, 1262, 142, 208, 3, K); p:nextZone(440, 1250, 360, 230)
            local last = p:title(e.book.title .. ".", 604, 1290, 196, { 31, 28, 25 }, 3, bold{ lead = 1.3 })
            p:flow({ { e.reason .. (e.book.moods[1] and ", " .. e.book.moods[1]:lower() or "") .. ".", K } }, 604, last + 42, 196, 31, 40, math.max(1, math.floor((1466 - last) / 42)))
        else p:flow({ { "Unread books. Apply at the library folder.", K } }, 450, 1300, 340, 36, 46, 4) end
        if st.more then local w = p:put("or answer another ad", 618, 1520, 34, it{ align = "center", w = 350 }); p:rect(618 - w / 2, 1527, w, 2, K); p:anotherZone(440, 1482, 360, 60) end
    end
    -- the week
    p:put("THIS WEEK", 830, 1240, 34, bold{}); p:put("minutes", 1216, 1240, 32, it{ align = "right" })
    local max = 30
    for _, d in ipairs(st.week) do max = math.max(max, d.minutes) end
    for i, d in ipairs(st.week) do
        local x, h = 830 + (i - 1) * 56, math.max(3, d.minutes / max * 180)
        if i == 7 then p:rect(x, 1480 - h, 42, h, K) else p:part("hatch", x, 1480 - h, i * 30, 0, 42, h); p:box(x, 1480 - h, 42, h, 2.5, K) end
        p:put(d.label, x + 21, 1520, 32, i == 7 and bold{ align = "center" } or med{ align = "center" })
        if d.minutes > 0 then p:put(d.minutes, x + 21, 1470 - h, 25, med{ align = "center", w = 54 }) end
    end
    p:rect(48, 1551, 1168, 6, K)
end
function S.plain.tabs(p, tabs, zone, on)
    local K = p:col("text", "#111111")
    for i, tab in ipairs(tabs) do
        local x = 48 + (i - 1) * 234
        if i == on then p:rect(x, 1572, 232, 84, p.t.btn or K) elseif i > 1 and i ~= on + 1 then p:rect(x, 1580, 2, 68, K) end
        p:put(("ABCDE"):sub(i, i) .. "  " .. tab[2], x + 116, 1628, 36, { title = true, bold = i == on, color = i == on and (p.t.btn_text or p.t.bg) or K, align = "center", w = 222 })
        zone(x, 1562, 234, 110, tab[1])
    end
end

-- ================================================================ Dark Romance
-- Its Home has a layout of its own in ms_scene.lua; this is for the other pages.
S.gothic = { art = true, chrome = { 16, 16 }, menu_at = { 58, 58 }, close_at = { 1206, 58 }, inner_only = true,
    fonts = { main = { "Cinzel-Medium.ttf", "CormorantGaramond-SemiBoldItalic.ttf" } },
    battery = { 112, 70, 34, "#F2E4DC", "left", "#1B0A14" }, more = { 1206, 176, "#1B0A14", "#F2E4DC" } }
function S.gothic.tabs(p, tabs, zone, on)
    local x = 128 + (on - 1) * 252
    p:rect(x - 112, 1594, 224, 72, p:col("accent3", "#E3B95F"), 36)
    p:rect(x - 108, 1598, 216, 64, p.t.btn or "#1B0A14", 32)
    row(p, on, tabs, zone, 128, 252, 1642, 33, 1576, 104, { p:col("text", "#F8ECE2"), p:col("text", "#F8ECE2") }, { title = true, bold = true })
end

-- ---------------------------------------------------------------- inside Simple UI
-- Between its bars there is room for 1264 x 1404. The tabs become one low strip at the foot,
-- so that the page above can be as large as possible.
local BELOW = 1756 -- every height the pictures fit
local function strip(px, base, colors, o, before)
    return function(p, tabs, zone, on)
        if before then before(p, on) end
        row(p, on, tabs, zone, 126, 253, base, px, 1286, 118, colors(p), o)
    end
end
S.owl.short = { h = 1404, below = BELOW, strip = true, page = "spage", inner = "sinner", home = { top = 24, bottom = 1530, area = 1300 },
    tabs = strip(44, 1386, function(p) return { p:col("accent", "#F0C56B"), p:col("muted", "#D3C9EE") } end, { bold_on = true },
        function(p, on) p:blit("stab" .. on - 1, 126 + (on - 1) * 253 - 24, 1302) end) }
S.academic.short = { h = 1404, below = BELOW, strip = true, page = "spage", inner = "sinner", home = { top = 24, bottom = 1408, area = 1294 },
    tabs = function(p, tabs, zone, on)
        p:blit("stab", (on - 1) * 250, 1300)
        for i, tab in ipairs(tabs) do
            p:put(tab[2], 130 + (i - 1) * 250, 1369, 36, { color = i == on and "#A32A22" or "#26201A", align = "center", w = 186 })
            zone(5 + (i - 1) * 250, 1286, 250, 118, tab[1])
        end
    end }
S.cottage.short = { h = 1404, below = BELOW, strip = true, page = "spage", inner = "sinner", home = { top = 44, bottom = 1500, area = 1302 },
    tabs = strip(46, 1372, function(p) return { p:col("accent", "#B2452E"), "#FFF7E2" } end, { title = true }, function(p, on) p:blit("stab", -1 + (on - 1) * 253, 1312) end) }
S.rose.short = { h = 1404, below = BELOW, strip = true, page = "spage", inner = "sinner", home = { top = 34, bottom = 1572, area = 1300 },
    tabs = function(p, tabs, zone, on)
        local x = 126 + (on - 1) * 253
        p:rect(x - 122, 1316, 244, 78, "#E3B95F", 39); p:rect(x - 118, 1320, 236, 70, "#FFFAF0", 35)
        local r, g, b = p.t.bg:match("#(%x%x)(%x%x)(%x%x)")
        local dark = tonumber(r, 16) * 0.3 + tonumber(g, 16) * 0.6 + tonumber(b, 16) * 0.1 < 120
        row(p, on, tabs, zone, 126, 253, 1368, 35, 1290, 114, { p:col("accent", "#A83A58"), dark and "#FFFAF0" or p:col("text", "#3E2430") }, { title = true, face = "caps", bold = true })
    end }
S.gothic.short = { h = 1404, below = BELOW, strip = true, inner = "sinner",
    tabs = function(p, tabs, zone, on)
        local x = 126 + (on - 1) * 253
        p:rect(x - 122, 1316, 244, 78, p:col("accent3", "#E3B95F"), 39)
        p:rect(x - 118, 1320, 236, 70, p.t.btn or "#1B0A14", 35)
        row(p, on, tabs, zone, 126, 253, 1368, 36, 1290, 114, { p:col("text", "#F8ECE2"), p:col("text", "#F8ECE2") }, { title = true, bold = true })
    end }
S.plain.short = { h = 1404, below = BELOW, strip = true, home = { top = 40, bottom = 1562, area = 1304 },
    tabs = function(p, tabs, zone, on)
        local K = p:col("text", "#111111")
        p:rect(-160, 1300, 1584, 4, K)
        for i, tab in ipairs(tabs) do
            local x = (i - 1) * 253
            if i == on then p:rect(x, 1304, 252, 106, p.t.btn or K) elseif i > 1 and i ~= on + 1 then p:rect(x, 1322, 2, 66, K) end
            p:put(tab[2], x + 126, 1370, 42, { title = true, bold = i == on, color = i == on and (p.t.btn_text or p.t.bg) or K, align = "center", w = 236 })
            zone(x, 1290, 253, 114, tab[1])
        end
    end }
S.dragon.short = { h = 1404, below = BELOW, home_below = 1540, inner = "sinner", home = { top = 26, bottom = 1660, area = 1404, own_tabs = true },
    tabs = function(p, tabs, zone, on)
        for i, tab in ipairs(tabs) do
            local y = 40 + (i - 1) * 268
            p:down(tab[2], i == on and 1190 or 1184, y + 124, 226, 48, { title = true, color = "#F6E3B4" })
            zone(1130, y, 134, 262, tab[1])
        end
    end }

for _, more in ipairs({ "ms_papers", "ms_crafts", "ms_lace", "ms_jams" }) do for id, scene in pairs(require(more).scenes) do S[id] = scene end end

return S
