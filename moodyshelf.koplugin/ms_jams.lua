--[[ Slow Jams: a 90s bedroom. The book is the mixtape, today is Side A, the next read is on the pager.
Like ms_crafts.lua: the picture Home, the kit for the other tabs, and the shorter pages for
inside Simple UI. Places are on a 1264 x 1680 page. ]]
local datetime = require("datetime")
local Data = require("ms_data")
local Store = require("ms_store")
local M = { scenes = {}, kits = {}, compact = {} }
local INK, CREAM, RED, BLUE, GOLD, GREEN = "#1B1020", "#FFF0CC", "#D81E34", "#27409A", "#F7B32B", "#0F7A55"
local GLOW, LAMP, PLUM, PINK, NAVY = "#4BF0D8", "#FFDD1F", "#7A2B4A", "#FF3E8F", "#2F3A57"
local function hour() return tonumber(os.date("%H")) end
local function night() return hour() >= 17 or hour() < 5 end
local function plural(n, one, many) return n == 1 and one or many end

-- ---- what's written on the tapes
local CASSETTES = { "2Pages", "Aalityah", "Mary J. Books" }
function M.labels()
    local own, out = Store.get("tape_labels") or {}, {}
    for i, v in ipairs(CASSETTES) do out[i] = own[i] and own[i] ~= "" and own[i] or v end
    return out
end
function M.setLabels(v) Store.set("tape_labels", v) end
M.USUAL = CASSETTES
-- The first is in the VCR, the rest are stacked beside it. These never change.
local VIDEOS = { { "Poetic Just-Read", PINK, INK }, { "Love Tomes", RED, "#FFFFFF" }, { "The Five Hardbacks", GOLD, INK }, { "Menace II My TBR", BLUE, "#FFFFFF" } }

local function station()
    local h = hour()
    return (h >= 19 or h < 5) and "QUIET STORM" or h < 11 and "MORNING SHOW" or h < 16 and "MIDDAY MIX" or "DRIVE TIME"
end
-- The five tabs are the keys of a tape deck. y: the top of the keys
local function keys(p, on, tabs, zone, y)
    for i, tab in ipairs(tabs) do
        local x = 10 + (i - 1) * 250
        p:part("keys", x - 4, y - 4, 0, i == on and 100 or 0, 250, 100)
        p:put(tab[2], x + 120, y + 52 + (i == on and 10 or 0), 33, { title = true, color = INK, align = "center", w = 216 })
        zone(x - 4, y - 24, 250, 124, tab[1])
    end
end
local function disc(p, x, y, r, color) p:rect(x - r, y - r, 2 * r, 2 * r, color, r) end
local hand = function(color, w, align) return { face = "hand", bold = true, color = color, w = w, align = align } end

-- ================================================================ Home
M.scenes.jams = { art = true, chrome = { 588, 22 }, menu_at = { 632, 62 }, close_at = { 1200, 62 },
    lines = { "Slow it down. We’ve got all night.", "That’s my jam.", "Good girl.", "Run it back." },
    fonts = { main = { "ArchivoBlack-Regular.ttf", "Poppins-Medium.ttf" }, hand = { "Caveat-Medium.ttf", "Caveat-Medium.ttf" } },
    families = { { "accent", 353, 9, 0.6, RED }, { "accent2", 226, 9, 0.6, BLUE }, { "accent3", 40, 6, 0.7, GOLD }, { "bg", 271, 9, 0.6, "#6B2FA8" } },
    battery = { 290, 80, 30, "#FFFFFF", "left", plate = { INK, GOLD } }, more = { 650, 1420, RED, "#FFFFFF" }, clock_at = { 392, 368, 574, 92 } }
local S = M.scenes.jams
function S.clock(p)
    local t = datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock"))
    local main, half = t:match("^(%S+)%s+(%S+)$")
    local w = p:put(main or t, 404, 446, 84, { title = true, color = GLOW, w = half and 224 or 290 })
    if half then p:put(half, 404 + w + 10, 446, 30, { title = true, color = GLOW }) end
    p:put(station(), 714, 406, 29, { title = true, color = LAMP, w = 246 })
    p:put(os.date("%a, %b ") .. tonumber(os.date("%d")), 714, 446, 31, { bold = true, color = GLOW, w = 246 })
end
-- as one line, or two smaller ones
local function label(p, text, x, one, two, w, px, small, o)
    if p:width(text, px * 0.72, o) <= w then
        o.w = w; o.align = o.align or "left"
        p:put(text, x, one, px, o)
    else
        o.w = nil
        p:title(text, x, two, w, { small, small * 0.88 }, 2, o)
    end
end
local HEIGHTS = { 5, 7, 8, 6, 4, 7, 3 }
function S.draw(p, st)
    local g = st.goal
    -- today's goal fills the equalizer
    local q = g and math.min(1, st.got / g.n) or math.min(1, st.minutes / 30)
    for i, h in ipairs(HEIGHTS) do
        local lit = q > 0 and math.max(1, math.floor(h * q + 0.5)) or 0
        for j = 0, lit - 1 do p:rect(1009.5 + (i - 1) * 27.5, 483.5 - j * 15, 18, 7, j < 5 and "#12B5A6" or j < 7 and LAMP or PINK, 1) end
    end
    p:goalZone(980, 350, 240, 166)
    -- the Readman's keys: PLAY is down on a day with reading
    for i = 0, 3 do
        local play = i == 3
        local down = play and (st.minutes > 0 or st.today_pages > 0)
        local top = down and 161 or 152
        p:rect(462 + i * 36, top, 35, 168 - top, INK, 5); p:rect(467 + i * 36, top + 5, 25, math.max(2, 163 - top), play and GOLD or "#E3E8F2", 2)
    end
    if st.on.current then
        p:tilt(-5, 161, 627, -109, -162, 218, 324, { shadow = true }, function(c)
            if st.book then c:cover(st.book, -109, -162, 218, 324)
            else c:rect(-109, -162, 218, 324, RED); c:put("?", 0, 62, 190, { title = true, align = "center", color = "#FFFFFF" }) end
        end)
        -- the tape in the boombox
        label(p, st.book and st.title or "Blank tape", 679, 542, 521, 380, 60, 32, { face = "hand", bold = true, align = "center", color = INK })
        p:put(st.author and "by " .. st.author or st.book and "" or "pick a book and press play", 679, 583, 33, hand(PLUM, 372, "center"))
        p:part("reels", 537.5, 590, 0, math.floor(st.q * 20 + 0.5) * 86, 284, 86)
        p:bookZone(30, 450, 260, 350); p:bookZone(440, 470, 480, 280)
        -- and the same tape, reel to reel
        local y, left, right = 1182, 24 + 42 * (1 - st.q), 24 + 42 * st.q
        local pts = {}
        for i = 0, 30 do
            local u = i / 30
            local a, b = y - left, y - right
            pts[#pts + 1] = { 96 + 1072 * u, a + (b - a) * u + math.sin(u * math.pi) * (1172 - (a + b) / 2) * 0.62 + math.sin(u * math.pi * 2) * 7 }
        end
        p:line(pts, 16, INK); p:line(pts, 8, "#D98A4A")
        for _, r in ipairs({ { 96, left }, { 1168, right } }) do
            disc(p, r[1], y, r[2] + 3, INK); disc(p, r[1], y, r[2] - 3, "#8A4A22")
            if r[2] > 38 then disc(p, r[1], y, r[2] * 0.76, "#B5642E"); disc(p, r[1], y, r[2] * 0.76 - 3, "#8A4A22") end
            p:blit("hub", r[1] - 28, y - 28)
        end
        p:put(st.book and (st.duration and st.where .. ", about " .. st.duration .. " to go" or st.q >= 0.995 and st.where .. ". Flip the tape." or st.where) or "Nothing playing yet", 632, 1226, 36, { bold = true, color = CREAM, align = "center", w = 900 })
        p:bookZone(20, 1112, 1224, 136)
    end
    -- cassettes and videos
    for i, v in ipairs(M.labels()) do p:put(v, 978 + ({ 10, -6, 2 })[i] + 117, 644 + (i - 1) * 52 + 38, 37, hand(i == 1 and "#FFFFFF" or INK, 182, "center")) end
    local function video(i) return VIDEOS[i + 1] end -- the first is in the VCR, the rest are stacked: always in this order
    local v = video(0)
    p:rect(80, 923, 390, 36, v[2], 2); p:put(v[1], 275, 954, 42, hand(v[3], 374, "center"))
    for i = 1, 3 do
        local t, x, y = video(i), 650 + ({ 14, 0, 10 })[i] - 6, 884 + (i - 1) * 68.5
        p:rect(x + 14, y + 11, 542, 46, t[2], 2); p:put(t[1], x + 285, y + 48, 45, hand(t[3], 520, "center"))
    end
    local on = st.minutes > 0
    p:put(on and "PLAY" or "PAUSE", 70, 1043, 33, { title = true, color = GLOW, w = 118 })
    if on then for i = 0, 9 do p:rect(174 + i * 2, 1018 + i * 1.3, 2.4, 26 - i * 2.6, GLOW) end end
    p:put(string.format("%d:%02d:00", math.floor(st.minutes / 60), st.minutes % 60), 342, 1042, 28, { title = true, color = LAMP, align = "right", w = 130 })
    -- Side A: today
    if g or st.on.today_time or st.on.today_pages then
        p:tilt(-1.2, 42, 1258, -24, -24, 700, 412, { sprite = "card", scale = 0.88 }, function(c)
            c:put(night() and "SIDE A: TONIGHT" or "SIDE A: TODAY", 26, 52, 38, { title = true, color = "#FFFFFF", w = 580 })
            local rows = {}
            if st.on.today_time or g and st.unit == "minutes" then rows[1] = { st.minutes, plural(st.minutes, "minute", "minutes") } end
            if st.on.today_pages or g and st.unit == "pages" then rows[#rows + 1] = { st.today_pages, plural(st.today_pages, "page", "pages") } end
            rows[#rows + 1] = { st.streak, plural(st.streak, "day", "days") .. " in a row" }
            for i, r in ipairs(rows) do
                local y = 134 + (i - 1) * 62
                c:put(i .. ".", 28, y, 46, hand(p:col("accent", RED)))
                local w = c:put(r[1], 84, y, 46, { title = true, color = INK })
                c:put(r[2], 84 + w + 18, y, 50, hand(INK, 420))
            end
            local say = st.praise
            if not say and g then say = st.met and "Goal met. That’s the one." or st.got == 0 and "Press play. I’m listening." or math.max(1, math.ceil(g.n - st.got)) .. " more " .. st.unit .. ". Keep it playing." end
            c:put(say or "Keep it playing.", 26, 326, 44, hand(PLUM, 590))
        end)
        p:goalZone(40, 1250, 580, 320)
    end
    -- the pager, or the other side of the card with a line from a book
    p:flip(1200, 1272)
    if st.quote then
        p:tilt(1.4, 690, 1262, -24, -24, 700, 412, { sprite = "sideb", scale = 0.82 }, function(c)
            c:put("SIDE B", 26, 52, 38, { title = true, color = "#FFFFFF" })
            c:note{ x = 34, y = 84, w = 572, h = 252, max = 58, min = 36, small = 36, face = "hand", bold = true, from_face = "hand", color = INK, quiet = PLUM }
        end)
    end
    if st.on.next_read then
        local e = st.list[1]
        if #st.list > 1 then
            p:tilt(0, 690, 1262, -24, -24, 700, 412, { sprite = "sideb", scale = 0.82 }, function(c) c:put("COMING UP NEXT", 26, 52, 38, { title = true, color = "#FFFFFF", w = 560 }) end)
            p:covers(716, 1330, 470, 202)
            if st.more then p:zone(700, 1262, 480, 62, function() end); p:anotherZone(700, 1262, 440, 62) end
        else
            p:tilt(1.6, 694, 1262, -24, -24, 546, 346, { sprite = "pager", scale = 1.04 }, function(c)
                c:put(e and "UP NEXT" or "INBOX", 58, 90, 30, { title = true, color = INK, w = 230 })
                label(c, e and e.book.title or "No new messages", 58, 162, 128, 374, 60, 34, { title = true, color = INK })
                c:put(st.more and "skip it" or "page me", 404, 247, 36, hand(INK, 100, "center"))
            end)
            if e then p:nextZone(690, 1262, 520, 206) end
            if st.more then p:anotherZone(690, 1470, 520, 100) end
        end
    end
end
function S.tabs(p, tabs, zone, on) keys(p, on, tabs, zone, 1592) end
S.short = { h = 1404, below = 1756, strip = true, page = "spage", inner = "sinner", strip_at = 1240, home = { top = 8, bottom = 1580, area = 1290 },
    tabs = function(p, tabs, zone, on) keys(p, on, tabs, zone, 1312) end }

-- ================================================================ the other tabs
local TITLES = { today = "Today’s Rotation", month = "On Tour", year = "Greatest Hits", about = "Headliner Notes", shelf = "The Collection", home = "Bonus Tracks" }
M.kits.jams = { make = function(p)
    local HOT, SECOND, THIRD = p:col("accent", "#C2142B"), p:col("accent2", BLUE), p:col("accent3", GREEN)
    if THIRD == GOLD then THIRD = GREEN end
    local ink = p:col("text", INK)
    -- one poster for everything, so each widget gets its own color for its title and its squiggle
    local VIOLET, ROSE = "#5B2A9E", "#B8145F"
    local function tone(a, zig, b, c) return { hot = a, zig = zig, second = b, third = c } end
    local red, blue = tone(HOT, "#FF3E8F", SECOND, THIRD), tone(SECOND, "#12B5E6", HOT, THIRD)
    local green, violet, rose = tone(THIRD, "#FFC91F", VIOLET, HOT), tone(VIOLET, "#35C46A", ROSE, SECOND), tone(ROSE, "#7A3FD0", SECOND, THIRD)
    return { ink = ink, dim = p:col("muted", "#5B4A62"), hot = HOT, second = SECOND, third = THIRD, gold = "#B9760A", soft = "#E3D3AC", sheet = "#FFFBEF", lines = "#E0CFA4", wall = "#6B2FA8", zig = "#FF3E8F",
        today = "#FFE08A", big = 62, page_ink = "#FFFFFF", btn = "#FF8A1F", btn_ink = INK, pill = 10, pill_ink = INK, pill_line = INK, pill_fill = CREAM, seal_ink = INK, nouns = { "zigzag", "zigzags" }, band_edge = INK,
        head_bold = false, kind = "none", poster = { 250, 1330 }, shelf_region = { 30, 272, 1204, 1290 }, pads = { none = { 14, 6, 14, 6 } }, gap = 26, region = { 84, 344, 1096, 1142 },
        tones = { rewards = blue, badges = violet, streak = red, week = green, calendar = red, month_stats = violet, month_books = blue, genres = blue, authors = green, moods = rose, year_goal = blue, month_goals = violet, favorites = red, tbr = violet, next_read = violet, quotes = rose, profile = red, week_rewards = rose, year_months = blue, year_best = green, year_stats = violet, year_words = rose },
        meters = { style = "tube", h = 14, tip = 24, edge = INK }, chart = { width = 0.32, edge = INK, bands = true, base = INK }, cells = { fill = "#FFE9B8", future = "#F6EFDC", today = "#FFB3C8", round = 6 },
        profile_says = "This one goes out to",
        day = function(q, d, x, y, r) -- a zigzag in another color every day
            local s = r / 36
            q:blit("bar" .. (tonumber((d.date or "0"):match("%d+$")) or 0) % 5 + 1, x - 36 * s, y - 36 * s, s)
        end,
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 38, 31, { bold = true, align = "right", color = k.dim, w = w * 0.46 }) or 0
            q:put(title, 0, 40, o.small and 36 or 41, { title = true, color = k.hot, w = w - rw - 16 })
            local pts, dark = {}, {}
            for i = 0, 8 do pts[i + 1] = { 3 + i * 17, i % 2 == 0 and 67 or 55 }; dark[i + 1] = { 6 + i * 17, pts[i + 1][2] + 3 } end
            q:line(dark, 6, INK); q:line(pts, 6, k.zig)
            return 88
        end,
        header = function(_, q, tab)
            q:put(TITLES[tab], 74, 196, 56, { title = true, color = GLOW, w = 640 })
            q:put(os.date("%a, %b ") .. tonumber(os.date("%d")), 1030, 194, 36, { bold = true, color = LAMP, align = "right", w = 280 })
        end,
        plans = {
            today = { { 300, { "week_rewards", 1 } }, { 540, { "rewards", 0.62 }, { col = 0.38, { "streak", 0.44 }, { "week", 0.56 } } }, { 450, { "badges", 1 } } },
            month = { { 215, { "month_stats", 1 } }, { 790, { "calendar", 1 } }, { 300, { "month_books", 1 } } },
            about = { { 262, { "profile", 1 } }, { 345, { "genres", 1 }, { "authors", 1 } }, { 325, { "moods", 1 }, { "week", 1 } }, { 212, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 235, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }
function M.compact.jams(k)
    k.poster, k.region, k.shelf_region = { 126, 1182 }, { 84, 218, 1096, 996 }, { 20, 146, 1224, 1142 }
    k.header = function(_, q, tab)
        q:put(TITLES[tab], 74, 90, 52, { title = true, color = GLOW, w = 640 })
        q:put(os.date("%a, %b ") .. tonumber(os.date("%d")), 1030, 88, 35, { bold = true, color = LAMP, align = "right", w = 280 })
    end
    k.plans.about = { pages = {
        { { 280, { "profile", 1 } }, { 325, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 1 }, { "week", 1 } } },
        { { 270, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 330, { "favorites", 1 } }, { 290, { "tbr", 1 } } } } }
end
return M
