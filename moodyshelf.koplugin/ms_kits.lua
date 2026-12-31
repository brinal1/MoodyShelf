--[[ How each theme draws the Today, Month, About you and Bookshelf pages.
make(p, Theme) returns the kit: inks, papers, headings, meters and where things go.
region is the free part of the page: x, y, w, h. Plans are explained in ms_tabs.lua. ]]
local function day() return tonumber(os.date("%d")) end
local function ordinal(n)
    local x = n % 100
    return n .. ((x > 10 and x < 14) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th")
end
local M = {}

-- ================================================================ Medieval Dragon: a chronicle
M.dragon = { make = function(p)
    local INK, RED, BLUE, GOLD = p:col("text", "#2E1C12"), p:col("accent", "#A3231B"), "#274A73", p:col("accent3", "#B98524")
    return { ink = INK, dim = p:col("muted", "#6B4A31"), hot = RED, second = p:col("accent2", "#4F6B3A"), third = GOLD, gold = GOLD, soft = "#D9BD88", sheet = "#EFDDB4", lines = "#C7A273", wall = "#EFDDB4",
        big = 84, page_ink = INK, btn = RED, btn_ink = "#F6E3B4", pill = 6, pill_ink = INK, seal_ink = "#F6E3B4", seal_dy = -6,
        kind = "none", pads = { box = { 36, 30, 36, 26 } }, gap = 34, region = { 200, 262, 890, 1320 },
        meters = { style = "tube", h = 12, tip = 22 }, chart = { width = 0.24, top = true, lift = 1.35, base = INK }, cells = { grid = 1.6, line = "#B4896A", today = "#E9B98A" },
        profile_says = "Of the reader, it is written:",
        heading = function(k, q, w, title, right, o)
            -- a red letter to begin with, the rest in ink
            local first, rest = title:sub(1, 1), title:sub(2)
            local px = o.small and 52 or 60
            local fw = q:put(first, 0, 46, px + 14, { title = true, color = k.hot })
            local rw = right and q:put(right, w, 44, 33, { face = "alt", align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(rest, fw + 2, 44, px, { title = true, color = k.ink, w = w - fw - rw - 20 })
            q:rect(0, 60, w, 2, k.hot); q:rect(0, 65, w, 1, k.hot)
            return 82
        end,
        tabon = function(i) return { "tabon", 1136, 247 + (i - 1) * 244 } end,
        header = function(_, q, tab)
            q:put(({ today = "The Chronicle of this Day", month = "The Chronicle of the Month", year = "The Chronicle of the Year", about = "Of the Reader", shelf = "The Castle Library", home = "Also of Note" })[tab], 632, 218, 84, { title = true, color = INK, align = "center", w = 860 })
            q:put(os.date("%A, the ") .. ordinal(day()) .. os.date(" of %B"), 160, 112, 36, { face = "alt", color = p:col("muted", "#6B4A31"), w = 400 })
        end,
        plans = {
            today = { { 260, { "week_rewards", 1 } }, { 440, { "rewards", 1, kind = "box" } }, { 370, { "badges", 1 } }, { 250, { "streak", 0.8 }, { "week", 1.2 } } },
            month = { { 170, { "month_stats", 1 } }, { 800, { "calendar", 1 } }, { 270, { "month_books", 1 } } },
            about = { { 290, { "profile", 1, kind = "box" } }, { 270, { "genres", 1 }, { "authors", 1 } }, { 260, { "moods", 1 }, { "week", 1 } },
                { 200, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 230, { "favorites", 1.25 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Coquette: a scrapbook page
M.coquette = { make = function(p)
    local INK, DEEP, PINK = p:col("text", "#4A1A2C"), p:col("accent", "#B92B56"), p:col("accent", "#E77C98")
    local kit = { ink = INK, dim = p:col("muted", "#6E3B4D"), strong = true, grow = 1.12, plain_numbers = true, hot = DEEP, second = PINK, third = p:col("accent3", "#C9983A"), gold = p:col("accent3", "#C9983A"), soft = "#F9DCE3", sheet = "#FFF3F5", lines = "#F3C3CF", wall = "#FFF8F1",
        today = "#FCDDE5", big = 92, page_ink = INK, btn = DEEP, btn_ink = "#FFFFFF", pill = 26, pill_ink = INK, pill_line = "#EFA9BB", pill_fill = "#FFFFFF", seal_ink = "#FFFFFF",
        kind = "none", pads = { box = { 38, 34, 38, 30 } }, gap = 34, region = { 104, 292, 1040, 1068 }, corner = 74, tape = true,
        meters = { style = "tube", h = 20, tip = 26, shine = true }, chart = { width = 0.26, round = 14, top = true, lift = 1.1 }, cells = { fill = "#FCE6EC", future = "#FFF5F7", today = "#F6A9BC", round = 14 },
        profile_says = "Dear diary, I think I am",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 46, 36, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            local tw = q:put(title, 0, 48, o.small and 54 or 62, { title = true, color = k.hot, w = w - rw - 16 })
            if tw + rw < w - 110 then q:rect(tw + 18, 34, w - tw - rw - 36, 2.5, "#F3B1C0") end
            return 70
        end,
        tabon = function(i) return i > 1 and { "tabon" .. i - 1, 126 + (i - 1) * 253 - 60, 1490 } end,
        header = function(_, q, tab)
            q:put(({ today = "Today, darling", month = "This lovely month", year = "My year, with love", about = "All about you", shelf = "My pretty shelf", home = "And one more thing" })[tab], 632, 250, 96, { title = true, color = INK, align = "center", w = 800 })
        end,
        plans = {
            today = { { 260, { "week_rewards", 0.68 }, { "streak", 0.32, kind = "box", tilt = 3 } }, { 420, { "rewards", 1 } }, { 360, { "week", 0.42, kind = "box", tilt = -2 }, { "badges", 0.58 } } },
            month = { { 165, { "month_stats", 1 } }, { 660, { "calendar", 1, kind = "box" } }, { 215, { "month_books", 1 } } },
            about = { { 205, { "profile", 1 } }, { 255, { "genres", 1 }, { "authors", 1 } }, { 235, { "month_goals", 0.9, kind = "box", tilt = -2 }, { "streak", 0.85, kind = "box", tilt = 2 }, { "year_goal", 1, kind = "box", tilt = -1.5 } },
                { 215, { "moods", 1 }, { "week", 1 } }, { 210, { "favorites", 1.2 }, { "tbr", 1 } } } } }
    if p.short then
        -- the wider page inside Simple UI
        kit.big, kit.region, kit.corner, kit.grow, kit.max_size = 84, { 56, 140, 1150, 1106 }, nil, 1.16, 1.5
        kit.tabon = function(i) return i > 1 and { "stab" .. i - 1, 126 + (i - 1) * 253 - 50, 1270 } end
        kit.header = function(_, q, tab)
            q:put(({ today = "Today, darling", month = "This lovely month", year = "My year, with love", about = "All about you", shelf = "My pretty shelf", home = "And one more thing" })[tab], 632, 94, 84, { title = true, color = INK, align = "center", w = 860 })
        end
        kit.plans.month = { { 150, { "month_stats", 1 } }, { 720, { "calendar", 1, kind = "box" } }, { 215, { "month_books", 1 } } }
        kit.plans.about = { pages = {
            { { 255, { "profile", 1 } }, { 330, { "genres", 1 }, { "authors", 1 } }, { 295, { "moods", 1 }, { "week", 1 } } },
            { { 300, { "month_goals", 1, kind = "box", tilt = -1.5 }, { "streak", 0.9, kind = "box", tilt = 1.5 }, { "year_goal", 1, kind = "box", tilt = -1 } }, { 300, { "favorites", 1 } }, { 270, { "tbr", 1 } } } } }
    end
    return kit
end }

-- ================================================================ Night Owl: the observatory log
M.owl = { make = function(p)
    local LT, GOLD, LAV = p:col("text", "#F3EBD3"), p:col("accent", "#F0C56B"), p:col("muted", "#B9A5DE")
    return { ink = LT, dim = LAV, hot = GOLD, second = p:col("accent2", "#9D86D6"), third = "#6FA5B8", gold = GOLD, soft = "#3E3A70", sheet = "#211F42", lines = "#4A4580", wall = "#211F42",
        big = 72, page_ink = LT, btn = GOLD, btn_ink = "#1D1B2A", pill = 26, pill_ink = LT, pill_line = "#7C6BB0", pill_fill = "#211F42", seal_ink = "#3B2A12", band_edge = "#7C6BB0",
        num_bold = true, head_bold = true, kind = "none", pads = { box = { 38, 32, 38, 28 } }, gap = 38, region = { 62, 230, 1140, 1182 },
        nouns = { "star", "stars" }, meters = { style = "dots", h = 10, tip = 20 }, chart = { style = "line" }, cells = { fill = "#2B2858", future = "#1E1C3E", today = "#5A4C94", round = 10 },
        profile_says = "Tonight's sky belongs to",
        heading = function(k, q, w, title, right, o)
            q:blit("tip", 0, 12, 0.5)
            local rw = right and q:put(right, w, 42, 34, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            local tw = q:put(title, 48, 44, o.small and 42 or 48, { title = true, bold = true, color = k.hot, w = w - rw - 66 })
            for x = 48 + tw + 22, w - rw - 20, 26 do q:rect(x, 29, 4, 4, "#7C6BB0", 2) end
            return 72
        end,
        tabon = function(i) return i > 1 and { "tabon" .. i - 1, 126 + (i - 1) * 253 - 40, 1534 } end,
        header = function(_, q, tab)
            q:put(({ today = "Tonight", month = "This Moon", year = "Around the Sun", about = "The Stargazer", shelf = "The Night Shelf", home = "More Stars" })[tab], 64, 134, 84, { title = true, bold = true, color = LT, w = 800 })
            q:put(os.date("%A, %B ") .. day(), 68, 190, 38, { color = LAV })
        end,
        plans = {
            today = { { 225, { "week", 1 } }, { 250, { "week_rewards", 0.68 }, { "streak", 0.32, kind = "box" } }, { 350, { "rewards", 1 } }, { 330, { "badges", 1, kind = "box" } } },
            month = { { 170, { "month_stats", 1 } }, { 740, { "calendar", 1 } }, { 230, { "month_books", 1 } } },
            about = { { 280, { "profile", 1, kind = "box" } }, { 250, { "genres", 1.1 }, { "week", 0.9 } }, { 250, { "authors", 1 }, { "moods", 1 } },
                { 190, { "streak", 1 }, { "year_goal", 1 }, { "month_goals", 1 } }, { 220, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Academic: index cards on a desk
M.academic = { make = function(p)
    local INK, RED, BLUE = p:col("text", "#26201A"), p:col("accent3", "#A32A22"), p:col("accent2", "#2F4A6B")
    return { ink = INK, dim = p:col("muted", "#6A5C48"), hot = RED, second = BLUE, third = "#B58430", gold = "#B58430", soft = "#DCCBA2", sheet = "#F6EBD0", lines = "#B9CBD3", wall = "#8A6A4A",
        big = 58, page_ink = "#F0D9A0", btn = p:col("accent", "#C79A45"), btn_ink = "#26201A", pill = 4, pill_ink = "#26201A", pill_line = "#7A571B", pill_fill = "#F6EBD0", seal_ink = BLUE,
        kind = "box", kinds = { streak = "box2", today_time = "box2", today_pages = "box2", year_goal = "box2", month_goals = "box2" }, pads = { box = { 32, 26, 32, 24 }, box2 = { 30, 24, 30, 22 } }, gap = 24, region = { 38, 192, 1188, 1206 },
        on_paper = { box2 = { sheet = "#D9C79C", soft = "#C2AE80" } },
        nouns = { "stamp", "stamps" }, meters = { style = "ticks", h = 14, tip = 24 }, chart = { width = 0.27, base = INK, edge = INK }, cells = { grid = 1.6, line = "#8FB0C4", today = "#EBC9A8" },
        profile_says = "Reader's card, filed under:",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 38, 32, { face = "alt", align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title:upper(), 0, 40, o.small and 34 or 40, { color = k.ink, w = w - rw - 16 })
            q:rect(0, 54, w, 3, k.hot)
            return 72
        end,
        tabon = function(i) return i > 1 and { "tabon" .. i - 1, 7 + (i - 1) * 249, 1430 } end,
        header = function(_, q, tab)
            q:put(({ today = "Attendance", month = "Monthly Ledger", year = "Annual Report", about = "Reader's File", shelf = "The Stacks", home = "Appendix" })[tab], 320, 104, 58, { face = "caps", title = true, color = "#3B270B", align = "center", w = 440 })
            q:put(os.date("%A, %B ") .. day(), 320, 142, 32, { face = "alt", color = "#3B270B", align = "center", w = 420 })
        end,
        plans = {
            today = { { 590, { "rewards", 0.66 }, { col = 0.34, { "streak", 0.44, kind = "box2", tilt = 1.6 }, { "week", 0.56, tilt = -1.2 } } }, { 260, { "week_rewards", 1 } }, { 330, { "badges", 1 } } },
            month = { { 850, { "calendar", 0.76 }, { "month_stats", 0.24, kind = "box2" } }, { 330, { "month_books", 1 } } },
            about = { { 290, { "profile", 0.72 }, { "year_goal", 0.28, kind = "box2", tilt = 2 } }, { 310, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 0.4 }, { "week", 0.34 }, { "streak", 0.26, kind = "box2", tilt = -1.5 } },
                { 270, { "favorites", 0.42 }, { "tbr", 0.32 }, { "month_goals", 0.26, kind = "box2" } } } } }
end }

-- ================================================================ Cottagecore: seed papers in the garden
M.cottage = { make = function(p)
    local INK, RED, GREEN = p:col("text", "#34301F"), p:col("accent", "#B2452E"), p:col("accent2", "#6F8F55")
    local CREAM = "#FFF7E2"
    return { ink = INK, dim = p:col("muted", "#6A664C"), hot = RED, second = GREEN, third = p:col("accent3", "#D19A35"), gold = "#D19A35", soft = "#E6DDBB", sheet = "#FFF8E4", lines = "#DDD3AE", wall = "#A3BE79",
        today = "#F6E3C8", big = 74, page_ink = INK, btn = RED, btn_ink = CREAM, pill = 14, pill_ink = INK, pill_line = "#B98654", pill_fill = CREAM, seal_ink = CREAM, seal_dy = -16,
        kind = "box", kinds = { streak = "box2", today_time = "box2", today_pages = "box2", month_stats = "box2", clock = "box2" }, pads = { box = { 34, 36, 34, 24 }, box2 = { 40, 26, 40, 22 } }, gap = 26, region = { 38, 262, 1188, 1222 },
        on_paper = { box2 = { ink = CREAM, dim = "#FBE8C4", hot = CREAM, sheet = "#B98654", soft = "#9C6E42", lines = "#8E6238", second = CREAM } },
        meters = { style = "tube", h = 12, tip = 24 }, chart = { width = 0.05, top = true, lift = 1 }, cells = { fill = "#F3EBCB", future = "#FBF4DC", today = "#F2B8A8", round = 12 },
        profile_says = "In this cottage lives",
        heading = function(k, q, w, title, right, o)
            local rw = right and q:put(right, w, 42, 32, { align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title, 0, 44, o.small and 48 or 54, { title = true, color = k.hot, w = w - rw - 16 })
            return 66
        end,
        tabon = function(i) return i > 1 and { "tabon" .. i - 1, 126 + (i - 1) * 253 - 126, 1540 } end,
        header = function(_, q, tab)
            q:put(({ today = "Today's garden", month = "The harvest", year = "The year's harvest", about = "The gardener", shelf = "The bookshed", home = "By the gate" })[tab], 276, 140, 64, { title = true, color = CREAM, align = "center", w = 360 })
            q:put(os.date("%A, %B ") .. day(), 276, 182, 32, { color = CREAM, align = "center", w = 340 })
        end,
        plans = {
            today = { { 300, { "week_rewards", 0.7 }, { "streak", 0.3, kind = "box2" } }, { 470, { "rewards", 0.62 }, { "week", 0.38 } }, { 390, { "badges", 1 } } },
            month = { { 180, { "month_stats", 1, kind = "box2" } }, { 740, { "calendar", 1 } }, { 280, { "month_books", 1 } } },
            about = { { 290, { "profile", 1 } }, { 290, { "genres", 1 }, { "authors", 1 } }, { 225, { "streak", 1, kind = "box2" }, { "year_goal", 1 }, { "month_goals", 1 } }, { 260, { "moods", 1 }, { "week", 1 } }, { 235, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Dark Romance: gilt frames in a velvet room
M.gothic = { make = function(p)
    local IV, ROSE, GO = p:col("text", "#F8ECE2"), p:col("accent", "#E0465F"), p:col("accent3", "#E3B95F")
    return { ink = IV, dim = p:col("muted", "#D3B4B4"), hot = GO, second = ROSE, third = "#8E5A86", gold = GO, soft = "#55294A", sheet = "#34122A", lines = "#6B3A55", wall = "#34122A",
        today = "#5E1428", big = 64, page_ink = IV, btn = p:col("accent", "#8E1428"), btn_ink = IV, pill = 4, pill_ink = IV, pill_line = "#9A6B45", pill_fill = "#2A0F24", seal_ink = IV, band_edge = GO,
        num_bold = true, head_bold = true, kind = "box", kinds = { streak = "box2", month_stats = "box2", profile = "box2" }, pads = { box = { 44, 34, 44, 30 }, box2 = { 44, 32, 44, 28 } }, gap = 26, region = { 92, 190, 1080, 1362 },
        on_paper = { box2 = { sheet = "#5E1428", soft = "#7E2A3E", lines = "#8E3A4E", second = GO } },
        meters = { style = "tube", h = 12, tip = 22, edge = "#9A6B45" }, chart = { width = 0.2, top = true, lift = 1.75, edge = "#5C0F1F" }, cells = { fill = "#45203A", future = "#371630", today = "#8E1428", round = 4 },
        profile_says = "They whisper that you are",
        heading = function(k, q, w, title, right, o)
            -- centered, between two gold lines
            local px = o.small and 36 or 42
            if right then
                local rw = q:put(right, w, 36, 32, { align = "right", color = k.dim, w = w * 0.46 })
                q:put(title, 0, 38, px, { title = true, bold = true, color = k.hot, w = w - rw - 16 })
                q:rect(0, 54, w, 2, "#9A6B45")
            else
                local tw = math.min(w, (q:width(title, px, { title = true, bold = true })))
                q:put(title, w / 2, 38, px, { title = true, bold = true, color = k.hot, align = "center", w = w })
                if (w - tw) / 2 > 40 then q:rect(0, 26, (w - tw) / 2 - 18, 2, "#9A6B45"); q:rect((w + tw) / 2 + 18, 26, (w - tw) / 2 - 18, 2, "#9A6B45") end
            end
            return 68
        end,
        header = function(_, q, tab)
            q:put(({ today = "Tonight’s Devotion", month = "The Month’s Conquests", year = "A Year of Surrender", about = "Your Dark Heart", shelf = "The Forbidden Shelf", home = "One More Secret" })[tab], 632, 146, 62, { title = true, bold = true, color = IV, align = "center", w = 820, edge = "#1B0A14", reach = 4 })
        end,
        plans = {
            today = { { 290, { "week_rewards", 1 } }, { 520, { "rewards", 0.6 }, { col = 0.4, { "streak", 0.44, kind = "box2" }, { "week", 0.56 } } }, { 480, { "badges", 1 } } },
            month = { { 215, { "month_stats", 1, kind = "box2" } }, { 800, { "calendar", 1 } }, { 300, { "month_books", 1 } } },
            about = { { 320, { "profile", 1, kind = "box2" } }, { 290, { "genres", 1 }, { "authors", 1 } }, { 235, { "streak", 1, kind = "box2" }, { "year_goal", 1 }, { "month_goals", 1 } }, { 270, { "moods", 1 }, { "week", 1 } }, { 260, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Antique Rose: calling cards on the drawing room wall
M.rose = { make = function(p)
    local INK, ROSE, GD = p:col("text", "#3E2430"), p:col("accent", "#A83A58"), p:col("accent3", "#94691C")
    return { ink = INK, dim = p:col("muted", "#7D5F66"), hot = ROSE, second = p:col("bg", "#6E9DB8") == p.t.bg and p:col("accent2", "#7E9A66") or "#6E9DB8", third = p:col("accent2", "#7E9A66"), gold = "#C39A46", soft = "#EFE3D3", sheet = "#FFFAF0", lines = "#E8D9BE", wall = "#A9C8DA",
        today = "#FBE9EA", big = 88, page_ink = INK, btn = ROSE, btn_ink = "#FFFAF0", pill = 26, pill_ink = INK, pill_line = "#C39A46", pill_fill = "#FFFAF0", seal_ink = "#FFFAF0",
        num_bold = true, kind = "box", pads = { box = { 40, 28, 40, 22 }, box2 = { 56, 46, 56, 40 } }, gap = 26, region = { 62, 208, 1140, 1344 },
        meters = { style = "tube", h = 10, tip = 26 }, chart = { width = 0.22, round = 10, top = true, lift = 1.2, base = GD }, cells = { fill = "#F5EADB", future = "#FBF4EA", today = "#F0B9C3", round = 6 },
        profile_says = "This author is reliably informed that you are",
        heading = function(k, q, w, title, right, o)
            local px = o.small and 52 or 60
            if right then
                local rw = q:put(right, w, 44, 32, { align = "right", color = k.dim, w = w * 0.46 })
                q:put(title, 0, 46, px, { title = true, color = k.hot, w = w - rw - 16 })
            else q:put(title, w / 2, 46, px, { title = true, color = k.hot, align = "center", w = w }) end
            q:rect(0, 62, w, 2, "#D9BC7C")
            return 80
        end,
        header = function(_, q, tab)
            q:put(({ today = "The Day’s Particulars", month = "The Social Calendar", year = "The Season in Review", about = "A Portrait of Our Reader", shelf = "The Private Library", home = "A Postscript" })[tab], 632, 174, 92, { title = true, color = INK, align = "center", w = 860 })
        end,
        tabon = function(i) return nil end,
        plans = {
            today = { { 300, { "week_rewards", 1 } }, { 480, { "rewards", 1 } }, { 520, { col = 0.36, { "streak", 0.44 }, { "week", 0.56 } }, { "badges", 0.64 } } },
            month = { { 200, { "month_stats", 1 } }, { 1110, { "month_books", 0.24 }, { "calendar", 0.76 } } },
            about = { { 370, { "profile", 1, kind = "box2" } }, { 270, { "genres", 1 }, { "authors", 1 } }, { 225, { "month_goals", 1 }, { "streak", 1 }, { "year_goal", 1 } }, { 260, { "moods", 1 }, { "week", 1 } }, { 240, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ Plain Paper: the inside pages
M.plain = { make = function(p)
    local INK, GR = p:col("text", "#111111"), p:col("muted", "#555555")
    local BG = p.t.bg
    return { ink = INK, dim = GR, hot = p:col("accent", INK), second = p:col("accent2", "#777777"), third = p:col("accent3", "#AAAAAA"), gold = INK, soft = "#DDDDDD", sheet = BG, lines = "#999999", wall = BG, gray = true,
        big = 62, page_ink = INK, btn = INK, btn_ink = BG, pill = 0, pill_ink = INK, pill_line = INK, pill_fill = BG, seal_ink = "#FFFFFF",
        num_bold = true, head_bold = true, kind = "none", pads = {}, gap = 40, region = { 48, 232, 1168, 1298 },
        meters = { style = "hatch", h = 16 }, chart = { style = "hatch", base = INK }, cells = { grid = 2, line = INK, today = "#CFCFCF" },
        profile_says = "PERSON OF THE DAY",
        heading = function(k, q, w, title, right, o)
            q:rect(0, 0, w, 5, k.ink); q:rect(0, 9, w, 1.5, k.ink)
            local rw = right and q:put(right, w, 48, 32, { face = "alt", align = "right", color = k.dim, w = w * 0.5 }) or 0
            q:put(title:upper(), 0, 50, o.small and 34 or 38, { title = true, bold = true, color = k.ink, w = w - rw - 16 })
            return 72
        end,
        header = function(_, q, tab, i)
            q:put("The Moody Shelf", 632, 112, 84, { face = "mast", title = true, color = INK, align = "center", w = 700 })
            q:rect(48, 136, 1168, 6, INK); q:rect(48, 147, 1168, 2, INK); q:rect(48, 196, 1168, 2, INK)
            q:put("Section " .. ("ABCDE"):sub(i, i), 52, 184, 32, { title = true, bold = true, color = INK })
            q:put(({ today = "Today", month = "The Month in Review", year = "The Year in Review", about = "People", shelf = "Books", home = "Continued from page one" })[tab], 632, 184, 34, { title = true, bold = true, color = INK, align = "center", w = 560 })
            q:put(os.date("%A, %B ") .. day(), 1212, 184, 32, { face = "alt", align = "right", color = INK, w = 330 })
        end,
        plans = {
            today = { { 520, { "rewards", 0.64 }, { col = 0.36, { "streak", 0.42 }, { "week", 0.58 } } }, { 290, { "week_rewards", 1 } }, { 400, { "badges", 1 } } },
            month = { { 180, { "month_stats", 1 } }, { 1020, { "calendar", 0.74 }, { "month_books", 0.26 } } },
            about = { { 270, { "profile", 1 } }, { 250, { "genres", 1 }, { "authors", 1 }, { "moods", 1 } }, { 250, { "week", 1.1 }, { "streak", 0.8 }, { "year_goal", 0.9 }, { "month_goals", 0.9 } }, { 280, { "favorites", 1.2 }, { "tbr", 1 } } } } }
end }

-- ================================================================ inside Simple UI
-- Full width, larger words, and About you on two pages. See short in ms_scenes.lua.
local function title(names, x, base, px, o)
    return function(_, q, tab)
        local p = {}
        for k, v in pairs(o) do p[k] = v end
        q:put(names[tab], x, base, px, p)
    end
end
local function dated(before, x, base, px, o)
    return function(k, q, tab)
        before(k, q, tab)
        q:put(os.date("%A, %B ") .. day(), x, base, px, o)
    end
end
local function two(slip, panel, tilt)
    return { pages = {
        { { 262, { "profile", 1, kind = panel } }, { 325, { "genres", 1 }, { "authors", 1 } }, { 300, { "moods", 1 }, { "week", 1 } } },
        { { 270, { "streak", 1, kind = slip, tilt = tilt }, { "year_goal", 1 }, { "month_goals", 1 } }, { 330, { "favorites", 1 } }, { 290, { "tbr", 1 } } } } }
end
local COMPACT = {
    dragon = function(k)
        k.region, k.grow, k.corner = { 164, 150, 940, 1210 }, 1.04, nil
        k.tabon = function(i) return { "stab", 1136, 37 + (i - 1) * 268 } end
        k.header = title({ today = "The Chronicle of this Day", month = "The Chronicle of the Month", year = "The Chronicle of the Year", about = "Of the Reader", shelf = "The Castle Library", home = "Also of Note" }, 634, 112, 80, { title = true, color = k.ink, align = "center", w = 900 })
        k.plans.about = two("none", "box")
    end,
    owl = function(k)
        k.region, k.short_names = { 46, 172, 1172, 1104 }, true
        k.plans.today = { { 250, { "week_rewards", 0.68 }, { "streak", 0.32, kind = "box" } }, { 430, { "rewards", 0.62 }, { "week", 0.38 } }, { 400, { "badges", 1, kind = "box" } } }
        k.header = dated(title({ today = "Tonight", month = "This Moon", year = "Around the Sun", about = "The Stargazer", shelf = "The Night Shelf", home = "More Stars" }, 46, 92, 80, { title = true, bold = true, color = k.ink, w = 980 }), 50, 142, 38, { color = k.dim })
        k.plans.about = two("box", "box")
    end,
    academic = function(k)
        k.region = { 26, 152, 1212, 1136 }
        k.header = dated(title({ today = "Attendance", month = "Monthly Ledger", year = "Annual Report", about = "Reader's File", shelf = "The Stacks", home = "Appendix" }, 300, 76, 58, { face = "caps", title = true, color = "#3B270B", align = "center", w = 440 }), 300, 114, 32, { face = "alt", color = "#3B270B", align = "center", w = 420 })
        k.plans.about = two("box2", nil, -1)
    end,
    cottage = function(k)
        k.region = { 28, 196, 1208, 1094 }
        k.header = dated(title({ today = "Today's garden", month = "The harvest", year = "The year's harvest", about = "The gardener", shelf = "The bookshed", home = "By the gate" }, 252, 94, 64, { title = true, color = "#FFF7E2", align = "center", w = 360 }), 252, 136, 32, { color = "#FFF7E2", align = "center", w = 340 })
        k.plans.about = two("box2")
    end,
    gothic = function(k)
        k.region, k.grow = { 58, 164, 1148, 1112 }, 1.08
        k.header = title({ today = "Tonight’s Devotion", month = "The Month’s Conquests", year = "A Year of Surrender", about = "Your Dark Heart", shelf = "The Forbidden Shelf", home = "One More Secret" }, 632, 134, 56, { title = true, bold = true, color = k.ink, align = "center", w = 900, edge = "#1B0A14", reach = 4 })
        k.plans.about = two("box2", "box2")
    end,
    rose = function(k)
        k.region, k.grow = { 44, 180, 1176, 1100 }, 1.08
        k.header = title({ today = "The Day’s Particulars", month = "The Social Calendar", year = "The Season in Review", about = "A Portrait of Our Reader", shelf = "The Private Library", home = "A Postscript" }, 632, 150, 84, { title = true, color = k.ink, align = "center", w = 900 })
        k.plans.about = two(nil, "box2")
        k.plans.about.pages[1][1][1] = 340
    end,
    plain = function(k)
        k.region = { 40, 152, 1184, 1130 }
        local names = { today = "Today", month = "The Month in Review", year = "The Year in Review", about = "People", shelf = "Books", home = "Continued" }
        k.header = function(_, q, tab)
            q:put("The Moody Shelf", 632, 74, 72, { face = "mast", title = true, color = k.ink, align = "center", w = 600 })
            q:rect(40, 88, 1184, 5, k.ink); q:rect(40, 97, 1184, 2, k.ink); q:rect(40, 134, 1184, 2, k.ink)
            q:put(names[tab], 44, 126, 32, { title = true, bold = true, color = k.ink, w = 560 })
            q:put(os.date("%A, %B ") .. day(), 1220, 126, 32, { face = "alt", align = "right", color = k.ink, w = 420 })
        end
        k.plans.about = two()
        k.plans.month = { { 175, { "month_stats", 1 } }, { 720, { "calendar", 1 } }, { 230, { "month_books", 1 } } }
    end,
}
function M.compact(style, k)
    if not COMPACT[style] then return end
    k.max_size = 1.5
    COMPACT[style](k)
end

for _, more in ipairs({ "ms_papers", "ms_crafts", "ms_lace", "ms_jams" }) do
    for id, kit in pairs(require(more).kits) do M[id] = kit end
    for id, f in pairs(require(more).compact) do COMPACT[id] = f end
end

return M
