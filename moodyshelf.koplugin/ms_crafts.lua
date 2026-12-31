--[[ Two more worlds: The Wizard's Tower (in color, or in black and white) and Knit & Crochet.
Like ms_papers.lua: the picture Home, the kit for the other tabs, and the shorter pages for
inside Simple UI. Places are on a 1264 x 1680 page. ]]
local datetime = require("datetime")
local M = { scenes = {}, kits = {}, compact = {} }
local S, KIT, COMPACT = M.scenes, M.kits, M.compact
local function time() return datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")) end
local function date() return os.date("%A, %B ") .. tonumber(os.date("%d")) end
local function plural(n, one, many) return n == 1 and one or many end
local function along(q, list) for _, e in ipairs(list) do if q <= e[1] then return e[2] end end return list[#list][2] end
local function short(o) o.h, o.below, o.strip, o.page, o.inner = 1404, 1756, true, "spage", "sinner"; o.strip_at = 1240; return o end
-- The five tabs as little pictures with their names below. The sheet has the quiet ones on top and
-- the lit ones under them, each 130 wide. y: top of the pictures.
local function charms(p, on, tabs, zone, y, tall, first, step, base, px, colors, bold)
    for i, tab in ipairs(tabs) do
        local x = first + (i - 1) * step
        p:part("charms", x - 65, y, (i - 1) * 130, i == on and tall or 0, 130, tall)
        p:put(tab[2], x, base, px, { align = "center", w = step - 16, title = true, bold = bold, color = i == on and colors[1] or colors[2] })
        zone(x - step / 2, y - 10, step, 144, tab[1])
    end
end
local function two(slip, panel)
    return { pages = {
        { { 280, { "profile", 1, kind = panel } }, { 325, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 1 }, { "week", 1 } } },
        { { 270, { "streak", 1, kind = slip }, { "year_goal", 1, kind = slip }, { "month_goals", 1, kind = slip } }, { 330, { "favorites", 1 } }, { 290, { "tbr", 1 } } } } }
end

-- ================================================================ The Wizard's Tower
local COLOR = { ink = "#2B1B3D", dim = "#6A5560", hot = "#6A3FA0", second = "#2F7D6B", third = "#B5791B", light = "#F6EACB", pale = "#CDBFF0", star = "#F6CF6B", dot = "#7C6DB8", back = "#1C1747",
    paper = "#F6EACB", soft = "#DCC99B", lines = "#CDB684", velvet = "#3A2A74", velvet2 = "#5B4A9A", tab = "#2B1B3D", tab2 = "#F6EACB", seal = "#F6EACB", today = "#E6D3F0", grid = "#B79C66" }
local INKY = { ink = "#111111", dim = "#555555", hot = "#111111", second = "#707070", third = "#A0A0A0", light = "#FFFFFF", pale = "#D8D8D8", star = "#FFFFFF", dot = "#8A8A8A", back = "#111111",
    paper = "#FFFFFF", soft = "#D2D2D2", lines = "#C4C4C4", velvet = "#444444", velvet2 = "#7A7A7A", tab = "#111111", tab2 = "#FFFFFF", seal = "#FFFFFF", today = "#D8D8D8", grid = "#8A8A8A" }
local TOWER = { today = "Today’s Lessons", month = "The Moon Calendar", year = "A Year of Magic", about = "The Apprentice", shelf = "The Tower Library", home = "More Magic" }
local function tower(id, C)
    local gray = C == INKY
    local s = { art = true, chrome = { 588, 22 }, menu_at = { 632, 62 }, close_at = { 1200, 62 },
        lines = { "Every candle lit!", "The spell worked.", "Top of the class.", "Pure magic." },
        fonts = { main = { "Metamorphous-Regular.ttf", "IMFePIrm28P.ttf" }, alt = { "Metamorphous-Regular.ttf", "IMFePIit28P.ttf" } },
        families = gray and {} or { { "accent", 263, 12, 0.35, "#6A47A8" }, { "accent2", 164, 16, 0.3, "#2F8A72" }, { "accent3", 38, 9, 0.5, "#D3A24A" }, { "bg", 246, 9, 0.4, "#1C1747" } },
        battery = { 1140, 74, 34, C.light, "right" }, more = { 1206, 1000, C.velvet, C.light }, clock_at = { 60, 26, 470, 146 } }
    S[id] = s
    function s.clock(p)
        p:put(time(), 70, 106, 84, { title = true, color = C.light, w = 440 })
        p:put(date(), 74, 156, 38, { color = C.pale, w = 440 })
    end
    function s.draw(p, st)
        local INK, DIM, HOT = p:col("text", C.ink), p:col("muted", C.dim), p:col("accent", C.hot)
        -- today's goal: candles in the air, lit one by one
        if st.goal then
            for i = 0, st.n - 1 do
                local x = 62 + i * 1092 / math.max(1, st.n - 1)
                p:blit(i < st.lit and "candle" or "nocandle", x, 182 + math.sin(i * 0.62) * 20 + i % 2 * 34)
            end
            local words = st.praise or st.exact and st.unit == "minutes" and st.lit .. " of " .. st.n .. " candles lit" or st.got .. " of " .. st.goal.n .. " " .. st.unit
            p:put(words, 632, 381, 39, { face = "alt", color = st.praise and C.star or C.light, align = "center", w = 900, edge = C.back, reach = 5 })
            p:goalZone(40, 180, 1184, 226)
        end
        if st.on.current then
            -- the spellbook
            p:tilt(-2.5, 346, 664, -150, -218, 300, 438, { shadow = true }, function(q)
                if st.book then q:cover(st.book, -150, -218, 300, 438, gray)
                else q:rect(-150, -218, 300, 438, C.velvet); q:put("?", 0, 80, 240, { title = true, align = "center", color = C.star }) end
            end)
            p:put(st.book and "the spell of" or "an empty page", 927, 512, 38, { face = "alt", color = DIM, align = "center" })
            local last = p:title(st.book and st.title or "Choose a book to begin", 927, 576, 430, { 66, 58, 51, 45, 40, 35 }, 3, { title = true, color = HOT, align = "center", long = 4, long_at = 42 })
            if st.author then last = last + 54; p:put("by " .. st.author, 927, last, 40, { color = INK, align = "center", w = 430 }) end
            if st.book then
                if last < 735 then
                    p:rect(847, last + 27, 160, 2, C.lines); if not gray then p:blit("lit", 927 - 17, last + 11, 0.7) end
                end
                p:put(st.where, 927, st.duration and 814 or 840, 40, { color = INK, align = "center", w = 430 })
                if st.duration then p:put("about " .. st.duration .. " of magic left", 927, 862, 35, { face = "alt", color = DIM, align = "center", w = 430 }) end
            end
            p:bookZone(50, 410, 1164, 540)
            -- the wand draws a line of stars as far as the reader got
            local function at(u) return 92 + u * 810, 1042 + math.sin(u * 7.4) * 26 end
            local steps = 26
            for i = 0, steps do
                local u = i / steps
                local x, y = at(u)
                if st.book and u < st.q - 0.012 then local z = ({ 1, 0.62, 0.8 })[i % 3 + 1]; p:blit("lit", x - 24 * z, y - 24 * z + (i % 2 * 10 - 5), z)
                elseif u > st.q + 0.02 or not st.book then p:rect(x - 5, y - 5, 10, 10, C.dot, 5) end
            end
            local x, y = at(st.q)
            p:blit("wand", x - 24 + 4, y - 24 + 4)
            p:blit("burst", x - 63, y - 63, 0.9)
            local early = st.q < 0.28 -- the words keep clear of the wand
            p:put(along(st.book and st.q or -1, { { -0.5, "The wand is waiting" }, { 0.03, "The first spark" }, { 0.3, "The spell takes shape" }, { 0.55, "Half the spell is cast" }, { 0.85, "The air begins to hum" }, { 0.99, "One last flick of the wand" }, { 1, "The spell is complete" } }),
                early and 1040 or 92, 1140, 42, { face = "alt", color = C.star, w = early and 390 or st.q * 740 + 200, align = early and "right" or "left", edge = C.back, reach = 4 })
            p:bookZone(50, 960, 1164, 190)
        end
        local p = p:inset(0, -30)
        -- the potions shelf
        local f = {}
        if st.on.today_time then f[1] = { st.minutes, plural(st.minutes, "minute", "minutes") } end
        if st.on.today_pages then f[#f + 1] = { st.today_pages, plural(st.today_pages, "page", "pages") } end
        f[#f + 1] = { st.streak, plural(st.streak, "day", "days") .. " in a row" }
        for i, e in ipairs(f) do
            local mid = 128 + (i - 1) * 196 + (3 - #f) * 98
            p:blit("flask" .. i, mid - 92, 1196)
            p:rect(mid - 48, 1342, 96, 54, C.paper, 6); p:box(mid - 44, 1346, 88, 46, 1.6, C.lines)
            p:put(e[1], mid, 1386, 44, { title = true, color = INK, align = "center", w = 82 })
            p:put(e[2], mid, 1468, 37, { color = C.light, align = "center", w = 190 })
        end
        local days = st.on.today_time or st.on.today_pages
        if days then p:put("brewed today", 226, 1512, 33, { face = "alt", color = C.pale, align = "center", w = 330 }) end
        -- a letter with the next read
        p:flip(658, 1204)
        if st.quote then
            p:blit("post", 1064, 1096, 0.92)
            p:note{ head = "By owl post:", hx = 700, hy = 1268, hpx = 42, htitle = true, hcolor = HOT, hw = 340, x = 700, y = 1282, w = 476, h = 214, max = 52, min = 32, face = "alt", color = INK, quiet = DIM }
        end
        if st.on.next_read then
            local e = st.list[1]
            p:blit("post", 1064, 1096, 0.92)
            if #st.list > 1 then
                p:put("By owl post:", 688, 1268, 42, { title = true, color = HOT, w = 360 })
                p:covers(688, 1284, 400, 190, 0, -30, gray)
            elseif e then
                p:cover(e.book, 684, 1240, 176, 262, gray)
                p:put("By owl post:", 886, 1286, 35, { face = "alt", color = DIM, w = 180 })
                local last = p:title(e.book.title, 886, 1334, 290, { 46, 41, 36, 32 }, 3, { title = true, color = HOT })
                if last < 1440 then p:flow({ { e.reason .. ".", INK } }, 886, last + 42, 290, 33, 38, last < 1370 and 2 or 1, { face = "alt" }) end
                p:nextZone(650, 1206, 560, 260)
            else p:flow({ { "No letters today. There are no unread books in your library folder.", INK } }, 700, 1330, 460, 38, 48, 4) end
            if st.more then local w = p:put("send another owl", 1184, 1506, 33, { face = "alt", color = HOT, align = "right", w = 290 }); p:rect(1184 - w, 1513, w, 2, HOT); p:anotherZone(880, 1466, 320, 70) end
        end
    end
    function s.tabs(p, tabs, zone, on) charms(p, on, tabs, zone, 1541, 80, 126, 253, 1662, 34, { C.star, C.pale }, false) end
    s.short = short{ home = { top = 24, bottom = 1520, area = 1254 },
        tabs = function(p, tabs, zone, on) charms(p, on, tabs, zone, 1271, 80, 126, 253, 1391, 35, { C.star, C.pale }, false) end }

    KIT[id] = { make = function(p)
        local INK, HOT = p:col("text", C.ink), p:col("accent", C.hot)
        return { ink = INK, dim = p:col("muted", C.dim), hot = HOT, second = p:col("accent2", C.second), third = p:col("accent3", C.third), gold = p:col("accent3", C.third), soft = C.soft, sheet = C.paper, lines = C.lines, wall = C.back, gray = gray,
            today = C.today, big = 60, page_ink = C.light, btn = gray and "#FFFFFF" or "#D3A24A", btn_ink = C.ink, pill = 6, pill_ink = C.light, pill_line = gray and "#FFFFFF" or "#A98A52", pill_fill = C.back, seal_ink = C.seal, nouns = { "potion", "potions" },
            band_edge = gray and "#FFFFFF" or "#D3A24A",
            kind = "box", kinds = { streak = "box2", month_stats = "box2", year_goal = "box2", month_goals = "box2" }, pads = { box = { 46, 38, 46, 34 }, box2 = { 46, 38, 46, 32 } }, gap = 22, region = { 40, 192, 1184, 1328 },
            on_paper = { box2 = { ink = C.light, dim = C.pale, hot = C.star, sheet = C.velvet, soft = C.velvet2, lines = C.velvet2, second = C.star, third = C.pale, gold = C.star } },
            meters = { style = "tube", h = 12, tip = 24 }, chart = { width = 0.24, top = true, lift = 1.2, base = INK }, cells = { grid = 1.6, line = C.grid, today = C.today },
            profile_says = "The stars have spoken. You are",
            heading = function(k, q, w, title, right, o)
                local rw = right and q:put(right, w, 40, 33, { face = "alt", align = "right", color = k.dim, w = w * 0.5 }) or 0
                q:blit("tip", 0, 8, 0.56)
                q:put(title, 50, 42, o.small and 37 or 43, { title = true, color = k.hot, w = w - rw - 66 })
                q:rect(0, 58, w, 2, k.lines)
                return 76
            end,
            header = function(_, q, tab)
                q:put(TOWER[tab], 66, 112, 54, { title = true, color = C.light, w = 500 }); q:put(date(), 70, 162, 37, { color = C.pale, w = 500 })
            end,
            plans = {
                today = { { 300, { "week_rewards", 1 } }, { 540, { "rewards", 0.62 }, { col = 0.38, { "streak", 0.44 }, { "week", 0.56 } } }, { 450, { "badges", 1 } } },
                month = { { 215, { "month_stats", 1 } }, { 790, { "calendar", 1 } }, { 300, { "month_books", 1 } } },
                about = { { 300, { "profile", 1 } }, { 300, { "genres", 1 }, { "authors", 1 } }, { 270, { "moods", 1 }, { "week", 1 } }, { 235, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 255, { "favorites", 1.2 }, { "tbr", 1 } } } } }
    end }
    COMPACT[id] = function(k)
        k.region = { 24, 148, 1216, 1104 }
        k.header = function(_, q, tab) q:put(TOWER[tab], 40, 78, 58, { title = true, color = C.light, w = 760 }); q:put(date(), 44, 128, 36, { color = C.pale, w = 620 }) end
        k.plans.about = two("box2")
    end
end
tower("wizard", COLOR)
tower("wizard_bw", INKY)

-- ================================================================ Knit & Crochet
local CREAM, WOOL = "#FBF3E2", "#2C4B4D"
S.yarn = { art = true, chrome = { 596, 22 }, menu_at = { 640, 62 }, close_at = { 1200, 62 },
    lines = { "Every stitch in place!", "Cozy work.", "Not a stitch dropped.", "Good girl." },
    fonts = { main = { "Delius-Regular.ttf", "Delius-Regular.ttf" }, hand = { "Caveat-Medium.ttf", "Caveat-Medium.ttf" } },
    families = { { "accent", 342, 13, 0.4, "#B23A5E" }, { "accent2", 183, 12, 0.18, "#3F696B" }, { "accent3", 39, 7, 0.7, "#DDA032" } },
    battery = { 1140, 74, 34, CREAM, "right", WOOL }, more = { 1206, 812, "#B23A5E", CREAM }, clock_at = { 70, 50, 396, 128 } }
function S.yarn.clock(p)
    p:put(time(), 267, 122, 76, { title = true, bold = true, color = p:col("text", "#3B2A2A"), align = "center", w = 380 })
    p:put(date(), 267, 168, 33, { color = p:col("muted", "#7A5F58"), align = "center", w = 384 })
end
function S.yarn.draw(p, st)
    local INK, DIM, HOT = p:col("text", "#3B2A2A"), p:col("muted", "#7A5F58"), p:col("accent", "#B23A5E")
    local on_wool = function(color, w, align) return { bold = true, color = color or CREAM, w = w, align = align, edge = WOOL, reach = 5 } end
    if st.on.current then
        p:tilt(-2, 268, 486, -150, -222, 300, 444, {}, function(q)
            if st.book then q:cover(st.book, -150, -222, 300, 444)
            else q:rect(-150, -222, 300, 444, "#EADBBD"); q:flow({ { "cast on a new book", HOT } }, 0, -20, 230, 56, 66, 3, { align = "center", bold = true }) end
        end)
        p:put(st.book and "On the needles:" or "Nothing on the needles", 552, 314, 60, { face = "hand", bold = true, color = HOT, w = 600 })
        local last = p:title(st.title, 552, 404, 604, { 82, 73, 65, 58, 52, 46 }, 2, { title = true, bold = true, color = INK, long = 3, long_at = 60 })
        if st.author then last = last + 60; p:put("by " .. st.author, 554, last, 42, { color = DIM, w = 600 }) end
        if st.book then
            p:put(st.where, 554, 640, 42, { bold = true, color = INK, w = 600 })
            p:put(st.duration and "about " .. st.duration .. " of cozy left" or st.q >= 1 and "bound off, all ends woven in" or "one more row, then bed", 554, 696, 38, { color = DIM, w = 600 })
        end
        p:bookZone(60, 205, 1150, 555)
        -- a scarf that gets longer with every page
        local left, wide, top = 56, 760, 872
        local edge = left + 34 + st.q * wide
        if st.q < 0.985 then
            for x = edge + 40, left + 34 + wide, 30 do p:rect(x, top + 14, 16, 4, "#8FB0AE", 2); p:rect(x, top + 162, 16, 4, "#8FB0AE", 2) end
        end
        if st.book then
            -- the yarn runs from the ball to the needles
            local pts, bx, by = {}, 1106, 1000
            for i = 0, 24 do
                local t = i / 24; local u = 1 - t
                pts[#pts + 1] = { u ^ 3 * (edge + 8) + 3 * u * u * t * (edge + 40) + 3 * u * t * t * (bx - 160) + t ^ 3 * bx, u ^ 3 * (top + 150) + 3 * u * u * t * (top + 246) + 3 * u * t * t * (by + 76) + t ^ 3 * (by + 30) }
            end
            p:line(pts, 9, "#3B2A2A"); p:line(pts, 5, CREAM)
            p:part("scarf", left, top, 0, 0, 34 + st.q * wide + 4, 186)
            p:blit("needles", edge - 54, top - 88)
        end
        p:blit("ball", 1040, 908, 0.92)
        local where = along(st.book and st.q or -1, { { -0.5, "One ball of yarn, no plans" }, { 0.04, "Casting on" }, { 0.3, "Finding the rhythm" }, { 0.55, "Halfway up the scarf" }, { 0.85, "Long enough to wrap twice" }, { 0.99, "Nearly time to bind off" }, { 1, "Bound off and cozy" } })
        p:put(where, 632, 802, 42, on_wool(nil, 1100, "center"))
        p:bookZone(50, 770, 1164, 310)
    end
    local whole = p
    p = whole:inset(0, -14)
    -- balls of yarn, with the numbers on their bands
    local f = {}
    if st.on.today_time then f[1] = { st.minutes, plural(st.minutes, "minute", "minutes"), "today" } end
    if st.on.today_pages then f[#f + 1] = { st.today_pages, plural(st.today_pages, "page", "pages"), "today" } end
    f[#f + 1] = { st.streak, plural(st.streak, "day", "days"), "in a row" }
    for i, e in ipairs(f) do
        local mid = 152 + (i - 1) * 198 + (3 - #f) * 99
        p:blit("skein" .. i, mid - 94, 1124)
        p:put(e[1], mid, 1246, 62, { title = true, bold = true, color = INK, align = "center", w = 140 })
        p:put(e[2], mid, 1358, 34, on_wool(nil, 180, "center")); p:put(e[3], mid, 1394, 34, on_wool(nil, 180, "center"))
    end
    p:flip(1196, 1128)
    if st.quote then p:note{ head = "A line to keep:", hx = 704, hy = 1190, hpx = 44, hface = "hand", hbold = true, hcolor = HOT, hw = 420, x = 704, y = 1200, w = 470, h = 164, max = 42, min = 29, small = 28, color = INK, quiet = INK } end
    if st.on.next_read then
        local e = st.list[1]
        if #st.list > 1 then p:covers(706, 1168, 462, 172, 0, -14)
        elseif e then
            p:cover(e.book, 700, 1156, 142, 210); p:box(700, 1156, 142, 210, 2, "#7F4F26")
            p:put("Cast on next:", 866, 1196, 44, { face = "hand", bold = true, color = HOT, w = 300 })
            local last = p:title(e.book.title, 866, 1242, 306, { 38, 34, 30, 27 }, 2, { title = true, bold = true, color = INK, long = 3, long_at = 32 })
            if last < 1300 then p:put(e.reason, 866, last + 40, 29, { color = INK, w = 306 }) end
            p:nextZone(676, 1120, 524, 204)
        else p:flow({ { "No unread books in your stash. Time for a trip to the yarn shop.", INK } }, 712, 1210, 450, 36, 48, 4) end
        if st.more then local w = p:put("or another", 1172, 1370, 31, { bold = true, color = HOT, align = "right", w = 300 }); p:rect(1172 - w, 1376, w, 2, HOT); p:anotherZone(940, 1326, 264, 66) end
    end
    p = whole:inset(0, -36)
    if st.goal then -- a crochet chain, one loop at a time
        p:put(st.praise or st.got .. " of " .. st.goal.n .. " " .. st.unit .. (st.unit == "minutes" and st.exact and " chained" or " today"), 1196, 1454, 40, on_wool(st.praise and "#F3CD62" or CREAM, 520, "right"))
        local step = 850 / st.n
        local z = math.min(1, step / 30)
        for i = st.n - 1, 0, -1 do if i >= st.lit then p:blit("nochain", 74 + i * step, 1486 + (1 - z) * 16, z) end end
        for i = 0, st.lit - 1 do p:blit("chain", 74 + i * step, 1486 + (1 - z) * 16, z) end
        p:blit("hook", 74 + st.lit * step + 2, 1470)
        p:goalZone(50, 1406, 1164, 146)
    end
end
function S.yarn.tabs(p, tabs, zone, on) charms(p, on, tabs, zone, 1546, 84, 126, 253, 1664, 35, { "#F3CD62", CREAM }, true) end
S.yarn.short = short{ home = { top = 24, bottom = 1514, area = 1244 },
    tabs = function(p, tabs, zone, on) charms(p, on, tabs, zone, 1274, 84, 126, 253, 1392, 36, { "#F3CD62", CREAM }, true) end }

local STASH = { today = "Today’s stitches", month = "This month’s rows", year = "A year of yarn", about = "The maker", shelf = "The stash", home = "More to make" }
KIT.yarn = { make = function(p)
    local INK, HOT = p:col("text", "#3B2A2A"), p:col("accent", "#B23A5E")
    return { ink = INK, dim = p:col("muted", "#7A5F58"), hot = HOT, second = p:col("accent2", "#3F7F80"), third = p:col("accent3", "#C98A1E"), gold = p:col("accent3", "#C98A1E"), soft = "#E8D8B8", sheet = CREAM, lines = "#DCC9A2", wall = "#3F696B",
        today = "#F6DCE0", big = 66, page_ink = CREAM, btn = HOT, btn_ink = CREAM, pill = 14, pill_ink = INK, pill_line = "#C98F55", pill_fill = CREAM, seal_ink = "#FFFFFF", nouns = { "ball of yarn", "balls of yarn" }, band_edge = "#7F4F26",
        num_bold = true, head_bold = true, kind = "box", kinds = { streak = "box2", month_stats = "box2", year_goal = "box2", month_goals = "box2" }, pads = { box = { 46, 40, 46, 34 }, box2 = { 48, 40, 48, 34 } }, gap = 20, region = { 36, 208, 1192, 1300 },
        on_paper = { box2 = { sheet = "#D8B78A", soft = "#BE986A", lines = "#B08A5A", dim = "#5E4238", hot = "#7E2140" } },
        meters = { style = "tube", h = 13, tip = 24, shine = true }, chart = { width = 0.26, round = 12, top = true, lift = 1.15 }, cells = { fill = "#F3E6CB", future = "#FAF2E0", today = "#F0B9C2", round = 12 },
        profile_says = "Made with love and too much yarn:",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 42, 32, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title, 0, 44, o.small and 41 or 47, { title = true, bold = true, color = k.hot, w = w - rw - 16 })
            for x = 0, w - 14, 25 do q:rect(x, 62, 15, 3.5, "#DDA032", 2) end -- running stitch
            return 80
        end,
        header = function(_, q, tab)
            q:put(STASH[tab], 304, 116, 58, { title = true, bold = true, color = INK, align = "center", w = 464 }); q:put(date(), 304, 165, 33, { color = p:col("muted", "#7A5F58"), align = "center", w = 440 })
        end,
        plans = {
            today = { { 300, { "week_rewards", 1 } }, { 540, { "rewards", 0.62 }, { col = 0.38, { "streak", 0.44 }, { "week", 0.56 } } }, { 450, { "badges", 1 } } },
            month = { { 215, { "month_stats", 1 } }, { 790, { "calendar", 1 } }, { 300, { "month_books", 1 } } },
            about = { { 300, { "profile", 1 } }, { 300, { "genres", 1 }, { "authors", 1 } }, { 270, { "moods", 1 }, { "week", 1 } }, { 235, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 255, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }
function COMPACT.yarn(k)
    k.region = { 20, 172, 1224, 1072 }
    k.header = function(_, q, tab) q:put(STASH[tab], 284, 90, 56, { title = true, bold = true, color = k.ink, align = "center", w = 464 }); q:put(date(), 284, 138, 33, { color = k.dim, align = "center", w = 440 }) end
    k.plans.about = two("box2")
end
return M
