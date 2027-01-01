--[[ MoodyShelf core: pure logic, no KOReader dependencies.
A "book" is a plain table:
  key, title, author, authors{}, tags, description, genres{}, moods{},
  status = "unread" | "reading" | "finished" | "dnf",
  tbr, fav, rating, finished_on ("YYYY-MM-DD"), time (s), pages_read,
  pages, last (epoch), file, source = "device" | "stats" | "import" ]]
local Core = {}

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
Core.trim = trim

-- Works on ASCII and leaves UTF-8 bytes alone, so accented titles still match themselves.
function Core.norm(s)
    s = (s or ""):lower():gsub("&amp;", "and"):gsub("&", "and")
    s = s:gsub("[%p%c]", " "):gsub("%s+", " ")
    return trim(s)
end

function Core.splitAuthors(s)
    local out = {}
    s = (s or ""):gsub("%s+&%s+", "\n"):gsub(";", "\n")
    for a in s:gmatch("[^\n]+") do
        a = trim(a)
        -- "Last, First" -> "First Last"
        local last, first = a:match("^([^,]+),%s*([^,]+)$")
        if last then a = trim(first) .. " " .. trim(last) end
        if a ~= "" then out[#out + 1] = a end
    end
    return out
end

function Core.makeKey(title, author)
    -- Drop a trailing "(Series, #1)" and a subtitle, so the same book matches across sources.
    local t = (title or ""):gsub("%s*%b()%s*$", "")
    local short = t:match("^(.-):%s")
    if short and #short >= 4 then t = short end
    local a = Core.splitAuthors(author)[1] or ""
    return Core.norm(t) .. "|" .. Core.norm(a):gsub(" ", "")
end

-- makeKey leaves out what comes after a colon or in brackets, so "Saga: Book 1" and "Saga: Book 2" get the
-- same key. These tell such books apart: each one's full title, and its number (nil when it has none).
function Core.fullTitle(title)
    return (Core.norm(title):gsub(" a novel$", ""))
end
local NUMBER = { one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12,
    i = 1, ii = 2, iii = 3, iv = 4, v = 5, vi = 6, vii = 7, viii = 8, ix = 9, x = 10 }
local COUNTED = { book = true, volume = true, vol = true, part = true, episode = true, season = true, issue = true, no = true }
function Core.volumeOf(title)
    title = title or ""
    local extra = title:match("%b()%s*$") or title:match(":%s+(.*)$")
    if not extra then return end
    local before
    for w in Core.norm(extra):gmatch("%S+") do
        if before and COUNTED[before] and (tonumber(w) or NUMBER[w]) then return tonumber(w) or NUMBER[w] end
        before = w
    end
    return tonumber(extra:match("#%s*(%d+%.?%d*)") or extra:match("(%d+%.?%d*)%s*%)?%s*$"))
end
-- "01" in "Saga 01.epub". Not a year, an ISBN, or the "(1)" of a second download.
function Core.numberInName(name)
    local stem = name:gsub(".*/", ""):gsub("%.%w+$", ""):gsub("%.kepub$", ""):gsub("%s*%(%d+%)$", "")
    local found
    for n in stem:gmatch("%d+") do if #n <= 3 then found = tonumber(n) end end
    return found
end
function Core.longKey(short, id) return short .. "|" .. id end
function Core.shortOf(key) return key:match("^([^|]*|[^|]*)") or key end

-- ---------------------------------------------------------------- series
-- "Name #2", "Name, Book 2", "Name Vol. 2" -> name, 2. Nothing when there is no number.
function Core.splitSeries(s)
    s = trim((s or ""):gsub(";.*$", ""))
    local name, n = s:match("^(.-),?%s*#%s*(%d+%.?%d*)")
    if not name then name, n = s:match("^(.-),?%s+[Bb]ook%s+(%d+%.?%d*)") end
    if not name then name, n = s:match("^(.-),?%s+[Vv]ol%a*%.?%s+(%d+%.?%d*)") end
    name = name and trim(name)
    if name and name ~= "" then return name, tonumber(n) end
end
-- Goodreads writes "Title (Series, #2)": the title alone, the series, the number.
function Core.titleSeries(title)
    local t, inside = (title or ""):match("^(.-)%s*%((.-)%)%s*$")
    if not t or t == "" then return title end
    local name, n = Core.splitSeries(inside)
    if name then return t, name, n end
    return title
end
function Core.seriesKey(name)
    local k = Core.norm(name):gsub("^the ", "")
    for _, w in ipairs({ " series", " trilogy", " saga", " duology", " duet", " quartet", " cycle", " chronicles" }) do
        if #k > #w + 2 and k:sub(-#w) == w then k = k:sub(1, -#w - 1) break end
    end
    return k
end
-- Every series, its books in reading order. at: the last time one of them was read.
function Core.allSeries(books)
    local by, out = {}, {}
    for _, b in ipairs(books) do
        if b.series then
            local key = Core.seriesKey(b.series)
            local s = by[key]
            if not s then s = { key = key, name = b.series, books = {}, read = 0, at = "" }; by[key] = s; out[#out + 1] = s end
            s.books[#s.books + 1] = b
            if b.status == "finished" then s.read = s.read + 1 end
            local at = b.finished_on or (b.last and b.last > 0 and os.date("%Y-%m-%d", b.last)) or ""
            if at > s.at then s.at = at end
        end
    end
    for _, s in ipairs(out) do
        table.sort(s.books, function(x, y)
            local a, b = x.series_n or 1e6, y.series_n or 1e6
            if a ~= b then return a < b end
            return x.key < y.key
        end)
        s.author = s.books[1].authors and s.books[1].authors[1]
        local have, top = {}, 0
        for i, b in ipairs(s.books) do
            if not s.next and b.status ~= "finished" and b.status ~= "dnf" then s.next, s.next_i = b, i end
            local n = b.series_n
            if n then have[math.floor(n)] = true; top = math.max(top, math.floor(n)) end
        end
        s.missing = {}
        if top <= 60 then for i = 1, top do if not have[i] then s.missing[#s.missing + 1] = i end end end
    end
    return out
end

-- ---------------------------------------------------------------- search
local PLAIN = {}
for to, from in pairs({ a = "àáâãäåāÀÁÂÃÄÅĀ", c = "çćčÇĆČ", e = "èéêëēėęÈÉÊËĒ", i = "ìíîïīÌÍÎÏ", n = "ñńÑŃ", o = "òóôõöøōÒÓÔÕÖØŌ", s = "śšŠŚ", u = "ùúûüūÙÚÛÜ", y = "ýÿÝ", z = "žźżŽŹŻ", l = "łŁ" }) do
    for ch in from:gmatch("[\194-\244][\128-\191]*") do PLAIN[ch] = to end
end
function Core.fold(s)
    s = (s or ""):gsub("’", ""):gsub("‘", ""):gsub("'", ""):gsub("[\194-\244][\128-\191]*", PLAIN)
    return Core.norm(s)
end
-- Books with every word of the query in the title, author, series or genres; titles first.
function Core.search(books, query)
    local words, whole, out = {}, Core.fold(query), {}
    for w in whole:gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then return out end
    for _, b in ipairs(books) do
        local title = Core.fold(b.title)
        local hay = title .. " " .. Core.fold(table.concat(b.authors or {}, " ")) .. " " .. Core.fold(b.series) .. " " .. Core.fold(table.concat(b.genres or {}, " "))
        local ok = true
        for _, w in ipairs(words) do if not hay:find(w, 1, true) then ok = false break end end
        if ok then
            local at = title:find(whole, 1, true)
            out[#out + 1] = { b = b, rank = at == 1 and 1 or at and 2 or 3, series = b.series and Core.seriesKey(b.series) or "", n = b.series_n or 0, title = title }
        end
    end
    table.sort(out, function(x, y)
        if x.rank ~= y.rank then return x.rank < y.rank end
        if x.series ~= y.series then return x.series > y.series end -- a series stays together
        if x.n ~= y.n then return x.n < y.n end
        if x.title ~= y.title then return x.title < y.title end
        return x.b.key < y.b.key
    end)
    for i, r in ipairs(out) do out[i] = r.b end
    return out
end

function Core.hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    -- final mix so that similar keys spread out
    h = (h * 1103515 + 12345) % 4294967296
    return math.floor(h / 7)
end

-- ---------------------------------------------------------------- genres
-- Ordered: the first match for a tag wins.
local GENRES = {
    { "Romantasy", { "romantasy", "fantasy romance", "romantic fantasy", "fae romance" } },
    { "Paranormal", { "paranormal", "vampire", "werewol", "shifter", "supernatural" } },
    { "Historical", { "historical", "regency", "victorian" } },
    { "Thriller", { "thriller", "suspense", "espionage", "spy " } },
    { "Mystery", { "mystery", "mysteries", "detective", "crime", "whodunit", "sleuth" } },
    { "Horror", { "horror", "ghost stor", "gothic" } },
    { "Sci-Fi", { "science fiction", "sci fi", "scifi", "dystopia", "cyberpunk", "space opera", "time travel" } },
    { "Fantasy", { "fantasy", "magic", "dragons", "fairy tale", "mytholog", "fae" } },
    { "Romance", { "romance", "love stor", "romcom", "rom com", "chick lit" } },
    { "Memoir", { "memoir", "biograph", "autobiograph" } },
    { "Self-Help", { "self help", "personal development", "self improvement", "productivity" } },
    { "True Crime", {} },
    { "Poetry", { "poetry", "poems" } },
    { "Classics", { "classic" } },
    { "Graphic Novels", { "graphic novel", "comic", "manga" } },
    { "Humor", { "humor", "humour", "comedy", "satire" } },
    { "Cooking", { "cooking", "cookbook", "recipes" } },
    { "History", { "history", "world war" } },
    { "Science", { "science", "nature", "physics", "biology" } },
    { "Business", { "business", "economics", "finance" } },
    { "Religion", { "religio", "spiritual", "christian", "faith" } },
    { "Young Adult", { "young adult", "juvenile", "teen" } },
    { "Children's", { "children", "middle grade", "picture book" } },
    { "Women's Fiction", { "women s fiction", "family life", "domestic fiction" } },
    { "Literary", { "literary", "literature", "contemporary fiction" } },
    { "Nonfiction", { "nonfiction", "non fiction" } },
}
Core.GENRE_NAMES = {}
for _, g in ipairs(GENRES) do Core.GENRE_NAMES[#Core.GENRE_NAMES + 1] = g[1] end
table.sort(Core.GENRE_NAMES)
local BROAD = { ["Young Adult"] = true, ["Children's"] = true, Literary = true, Nonfiction = true,
                ["Women's Fiction"] = true, Classics = true }

local function hasStem(text, stem)
    -- match at the start of a word only ("magic" but not "tragic")
    return (" " .. text .. " "):find(" " .. stem, 1, true) ~= nil
end

function Core.splitTags(s)
    local out = {}
    s = (s or ""):gsub("%-%-", "\n"):gsub("[;,/>|]", "\n"):gsub("&amp;", "&"):gsub("%s&%s", "\n")
    for t in s:gmatch("[^\n]+") do
        t = trim(t)
        if t ~= "" then out[#out + 1] = t end
    end
    return out
end

function Core.genresFromTags(tags)
    local found, order = {}, {}
    local function add(g) if not found[g] then found[g] = true; order[#order + 1] = g end end
    for _, tag in ipairs(Core.splitTags(tags)) do
        local t = Core.norm(tag)
        if t == "true crime" then
            add("True Crime")
        elseif t == "romantic suspense" then
            add("Romance"); add("Thriller")
        elseif t == "historical romance" then
            add("Romance"); add("Historical")
        elseif t == "paranormal romance" then
            add("Paranormal"); add("Romance")
        else
            for _, g in ipairs(GENRES) do
                local hit
                for _, stem in ipairs(g[2]) do
                    if hasStem(t, stem) then hit = true; break end
                end
                if hit then add(g[1]); break end
            end
        end
    end
    -- Romance + Fantasy, however it was tagged, is the same shelf as "romantasy".
    if (found.Romance and found.Fantasy) or found.Romantasy then
        local rest = { "Romantasy" }
        for _, g in ipairs(order) do
            if g ~= "Romance" and g ~= "Fantasy" and g ~= "Romantasy" then rest[#rest + 1] = g end
        end
        order = rest
    end
    -- Specific genres first, broad ones ("Young Adult") after.
    local out = {}
    for _, g in ipairs(order) do if not BROAD[g] then out[#out + 1] = g end end
    for _, g in ipairs(order) do if BROAD[g] then out[#out + 1] = g end end
    while #out > 3 do table.remove(out) end
    return out
end

-- ---------------------------------------------------------------- moods
Core.MOODS = { "Dark", "Whimsical", "Cozy", "Swoony", "Spicy", "Tense", "Mysterious",
               "Adventurous", "Emotional", "Funny", "Hopeful", "Thoughtful" }
local MOOD_WORDS = {
    Dark = { "dark", "grim", "brutal", "blood", "murder", "death", "deadly", "violent", "violence", "evil", "sinister", "haunted", "cruel", "ruthless", "captive", "revenge", "vengeance", "nightmare", "demon", "monster" },
    Whimsical = { "whimsical", "whimsy", "enchanted", "enchanting", "fairy", "fairies", "magical", "charming", "quirky", "curious", "witch", "dragon", "wonder", "spell", "tale", "delightful" },
    Cozy = { "cozy", "cosy", "comfort", "bakery", "cafe", "bookshop", "bookstore", "tea", "village", "small town", "cottage", "gentle", "heartwarming", "warm", "lighthearted", "relaxing" },
    Swoony = { "romance", "romantic", "love", "kiss", "heart", "marriage", "wedding", "soulmate", "soulmates", "swoon", "duke", "attraction", "falling", "boyfriend", "husband" },
    Spicy = { "spicy", "steamy", "erotic", "erotica", "sexy", "seduction", "seductive", "desire", "passion", "forbidden", "sinful", "smut" },
    Tense = { "tense", "suspense", "thriller", "gripping", "pulse", "chase", "danger", "dangerous", "killer", "twist", "twists", "kidnapped", "missing", "threat", "fast paced" },
    Mysterious = { "mysterious", "mystery", "secret", "secrets", "detective", "clue", "clues", "disappearance", "disappeared", "riddle", "investigation", "unsolved", "hidden" },
    Adventurous = { "adventurous", "adventure", "quest", "journey", "epic", "battle", "war", "kingdom", "warrior", "voyage", "rebellion", "sword", "explore", "throne", "army" },
    Emotional = { "emotional", "grief", "loss", "heartbreaking", "heartbreak", "sad", "tragedy", "tragic", "trauma", "tears", "family", "poignant", "moving", "devastating" },
    Funny = { "funny", "hilarious", "humor", "humorous", "humour", "comedy", "comic", "laugh", "laugh out loud", "witty", "satire", "banter", "rom com" },
    Hopeful = { "hopeful", "hope", "uplifting", "inspiring", "inspirational", "healing", "second chance", "new beginning", "courage", "joy", "dreams" },
    Thoughtful = { "thoughtful", "reflective", "philosophy", "philosophical", "meditation", "literary", "essays", "challenging", "society", "identity", "informative", "thought provoking", "memory" },
}
local GENRE_MOOD = {
    Horror = { Dark = 3 }, Thriller = { Tense = 3 }, Mystery = { Mysterious = 3 },
    ["True Crime"] = { Dark = 2, Tense = 1 }, Paranormal = { Dark = 1 }, Humor = { Funny = 3 },
    Romance = { Swoony = 2 }, Romantasy = { Swoony = 2, Adventurous = 2 }, Fantasy = { Adventurous = 2 },
    ["Sci-Fi"] = { Adventurous = 2 }, Literary = { Thoughtful = 2 }, Poetry = { Thoughtful = 2 },
    Memoir = { Thoughtful = 1, Emotional = 1 }, ["Self-Help"] = { Hopeful = 2 },
    ["Children's"] = { Whimsical = 2 }, Classics = { Thoughtful = 1 },
}

local function countWord(text, word)
    local n, pos = 0, 1
    local needle = " " .. word .. " "
    while n < 3 do
        local s, e = text:find(needle, pos, true)
        if not s then break end
        n = n + 1
        pos = e
    end
    return n
end

function Core.moodScores(book)
    local tags = " " .. Core.norm(book.tags) .. " "
    local text = " " .. Core.norm((book.title or "") .. " " ..
        (book.description or ""):gsub("<[^>]*>", " "):gsub("&%w+;", " ")) .. " "
    local scores = {}
    for mood, words in pairs(MOOD_WORDS) do
        local s = 0
        for _, w in ipairs(words) do
            s = s + 3 * math.min(1, countWord(tags, w)) + countWord(text, w)
        end
        scores[mood] = s
    end
    for _, g in ipairs(book.genres or {}) do
        for mood, v in pairs(GENRE_MOOD[g] or {}) do scores[mood] = scores[mood] + v end
    end
    return scores
end

function Core.moodsFor(book)
    local scores = Core.moodScores(book)
    local list = {}
    for i, m in ipairs(Core.MOODS) do
        if scores[m] >= 2 then list[#list + 1] = { m, scores[m], i } end
    end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[3] < b[3] end)
    local out = {}
    for i = 1, math.min(3, #list) do
        -- a weak third mood is noise
        if list[i][2] * 3 >= list[1][2] then out[#out + 1] = list[i][1] end
    end
    return out
end

-- ---------------------------------------------------------------- dates and goals
function Core.month(t) return os.date("%Y-%m", t) end
function Core.inPeriod(date, period, now)
    if period == "all" then return true end
    if not date then return false end
    local len = period == "year" and 4 or 7
    return date:sub(1, len) == os.date("%Y-%m-%d", now):sub(1, len)
end

-- A goal set in one month carries on until it is changed, and past months keep theirs.
function Core.goalFor(goals, month)
    local best
    for m in pairs(goals or {}) do
        if m <= month and (not best or m > best) then best = m end
    end
    return best and goals[best] or {}
end

local function dayNumber(date)
    local y, m, d = date:match("(%d+)-(%d+)-(%d+)")
    return math.floor(os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 } / 86400 + 0.5)
end

-- days: { ["YYYY-MM-DD"] = seconds }
function Core.streaks(days, now)
    local list = {}
    for d, secs in pairs(days) do if secs >= 60 then list[#list + 1] = dayNumber(d) end end
    table.sort(list)
    local best, run, prev = 0, 0, nil
    for _, n in ipairs(list) do
        run = (prev and n == prev + 1) and run + 1 or 1
        if run > best then best = run end
        prev = n
    end
    local today = dayNumber(os.date("%Y-%m-%d", now))
    -- today not read yet does not break the streak
    local current = (prev and prev >= today - 1) and run or 0
    return current, best
end

-- ---------------------------------------------------------------- daily goal and rewards
Core.DEFAULT_DAY_GOAL = { unit = "minutes", n = 30 }
-- Goals carry on from the day they were set, so old rewards never change.
function Core.dayGoal(goals, date)
    local best
    for d in pairs(goals or {}) do if d <= date and (not best or d > best) then best = d end end
    return best and goals[best] or Core.DEFAULT_DAY_GOAL
end

-- Every day read earns the style's symbol; reaching the daily goal changes its color.
-- Reading on enough days in a week earns the weekly prize.
function Core.rewards(days, pages, opts, now)
    local need = opts.week_need or 5
    local start = opts.week_start or 2 -- 1 = Sunday, 2 = Monday
    local t = os.date("*t", now)
    local today = os.date("%Y-%m-%d", now)
    local back = (t.wday - start) % 7
    local first
    for d, secs in pairs(days) do if secs >= 60 and (not first or d < first) then first = d end end
    local r = { need = need, weeks = {}, earned = 0, gold = 0, prizes = 0 }
    local w = 0
    while true do
        local week = { days = {}, read = 0, minutes = 0, pages = 0 }
        for i = 0, 6 do
            local dt = os.time{ year = t.year, month = t.month, day = t.day - back - 7 * w + i, hour = 12 }
            local d = os.date("%Y-%m-%d", dt)
            local secs, pg = days[d] or 0, pages[d] or 0
            local goal = Core.dayGoal(opts.day_goals, d)
            local got = goal.unit == "pages" and pg or secs / 60
            local day = { date = d, label = os.date("%a", dt):sub(1, 1), today = d == today, future = d > today,
                read = secs >= 60, gold = secs >= 60 and got >= goal.n, minutes = math.floor(secs / 60), pages = pg }
            if day.read then week.read = week.read + 1 end
            if day.gold then r.gold = r.gold + 1 end
            week.minutes, week.pages = week.minutes + secs / 60, week.pages + pg
            week.days[#week.days + 1] = day
        end
        week.minutes = math.floor(week.minutes + 0.5)
        week.elapsed = w == 0 and back + 1 or 7
        week.prize = week.read >= need
        r.earned = r.earned + week.read
        if week.prize then r.prizes = r.prizes + 1 end
        if w < 5 then r.weeks[#r.weeks + 1] = week end
        w = w + 1
        if (not first or week.days[1].date <= first) and w >= 5 or w > 1500 then break end
    end
    return r
end

-- One calendar month. offset 0 is this month, -1 the one before.
function Core.month(offset, day_books, days, pages, week_start, now)
    local t = os.date("*t", now)
    local first = os.time{ year = t.year, month = t.month + offset, day = 1, hour = 12 }
    local f = os.date("*t", first)
    local count = os.date("*t", os.time{ year = f.year, month = f.month + 1, day = 0, hour = 12 }).day
    local today = os.date("%Y-%m-%d", now)
    local m = { title = os.date("%B", first), year = f.year, offset = offset, weeks = {}, labels = {}, books = {},
        finished = 0, read = 0, secs = 0, pages = 0, days_read = 0 }
    for i = 0, 6 do m.labels[i + 1] = ({ "S", "M", "T", "W", "T", "F", "S" })[(week_start - 1 + i) % 7 + 1] end
    local lead = (f.wday - week_start) % 7
    local seen = {}
    for n = 1 - lead, count + (7 - (lead + count) % 7) % 7 do
        if (n + lead - 1) % 7 == 0 then m.weeks[#m.weeks + 1] = {} end
        local cell = {}
        if n >= 1 and n <= count then
            local d = string.format("%04d-%02d-%02d", f.year, f.month, n)
            cell = { n = n, date = d, today = d == today, future = d > today, books = day_books[d] or {} }
            m.secs, m.pages = m.secs + (days[d] or 0), m.pages + (pages[d] or 0)
            if (days[d] or 0) >= 60 then m.days_read = m.days_read + 1 end
            for _, e in ipairs(cell.books) do
                local s = seen[e.book]
                if not s then
                    s = { book = e.book, secs = 0, pages = 0 }
                    seen[e.book] = s
                    m.books[#m.books + 1] = s
                end
                s.secs, s.pages, s.finished = s.secs + e.secs, s.pages + e.pages, s.finished or e.finished
                if e.finished then cell.finished = true end
            end
        end
        table.insert(m.weeks[#m.weeks], cell)
    end
    for _, b in ipairs(m.books) do if b.finished then m.finished = m.finished + 1 end end
    m.read = #m.books
    table.sort(m.books, function(x, y)
        if (x.finished or false) ~= (y.finished or false) then return x.finished or false end
        if x.secs ~= y.secs then return x.secs > y.secs end
        return x.book.key < y.book.key
    end)
    return m
end

local function ranked(counts, weights)
    local out = {}
    for name, n in pairs(counts) do out[#out + 1] = { name = name, n = n, w = weights and weights[name] or 0 } end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        if a.w ~= b.w then return a.w > b.w end
        return a.name < b.name
    end)
    return out
end

-- One calendar year. Pages and time come from KOReader's own statistics; books read
-- elsewhere (imported, or added by hand) count with their full number of pages.
function Core.year(year, books, days, pages)
    local pre = string.format("%04d-", year)
    local y = { year = year, n = 0, books = {}, months = {}, secs = 0, pages = 0, days = 0, streak = 0, fives = 0 }
    for i = 1, 12 do y.months[i] = { books = 0, secs = 0, pages = 0 } end
    local g, gt, a, at, rsum, rn = {}, {}, {}, {}, 0, 0
    for _, b in ipairs(books) do
        local d = b.status == "finished" and b.finished_on
        local m = d and d:sub(1, 5) == pre and y.months[tonumber(d:sub(6, 7)) or 0]
        if m and d:match("^%d%d%d%d%-%d%d%-%d%d$") then
            y.books[#y.books + 1] = b
            m.books = m.books + 1
            local n = tonumber(b.pages) or 0
            if not b.stat_ids then y.pages, m.pages = y.pages + n, m.pages + n end
            if n > 0 then
                if not y.longest or n > y.longest.pages then y.longest = b end
                if not y.shortest or n < y.shortest.pages then y.shortest = b end
            end
            if b.rating and b.rating > 0 then rsum, rn = rsum + b.rating, rn + 1; if b.rating == 5 then y.fives = y.fives + 1 end end
            for _, x in ipairs(b.genres or {}) do g[x] = (g[x] or 0) + 1; gt[x] = (gt[x] or 0) + (b.time or 0) end
            for _, x in ipairs(b.authors or {}) do a[x] = (a[x] or 0) + 1; at[x] = (at[x] or 0) + (b.time or 0) end
        end
    end
    y.n = #y.books
    if y.longest == y.shortest then y.shortest = nil end
    y.rating = rn > 0 and rsum / rn or nil
    y.genres, y.authors = ranked(g, gt), ranked(a, at)
    table.sort(y.books, function(p, q)
        if p.finished_on ~= q.finished_on then return p.finished_on < q.finished_on end
        return p.key < q.key
    end)
    local run = 0
    for i = 1, 366 do
        local t = os.date("*t", os.time{ year = year, month = 1, day = i, hour = 12 })
        if t.year ~= year then break end
        local d = string.format("%04d-%02d-%02d", year, t.month, t.day)
        local secs, n, m = days[d] or 0, pages[d] or 0, y.months[t.month]
        y.secs, y.pages, m.secs, m.pages = y.secs + secs, y.pages + n, m.secs + secs, m.pages + n
        if secs >= 60 then
            run, y.days = run + 1, y.days + 1
            y.streak = math.max(y.streak, run)
            if not y.big_day or secs > y.big_day.secs then y.big_day = { date = d, secs = secs } end
        else run = 0 end
    end
    for i, m in ipairs(y.months) do
        local b = y.months[y.best_month or 0]
        if (m.books > 0 or m.pages > 0) and (not b or m.books > b.books or m.books == b.books and m.pages > b.pages) then y.best_month = i end
    end
    return y
end

function Core.badges(books, days, pages, s)
    local best_pages, best_minutes, genres, per_author, loyal = 0, 0, {}, {}, 0
    for _, n in pairs(pages) do best_pages = math.max(best_pages, n) end
    for _, secs in pairs(days) do best_minutes = math.max(best_minutes, secs / 60) end
    local ng = 0
    for _, b in ipairs(books) do
        if b.status == "finished" then
            for _, g in ipairs(b.genres or {}) do if not genres[g] then genres[g] = true; ng = ng + 1 end end
            for _, a in ipairs(b.authors or {}) do per_author[a] = (per_author[a] or 0) + 1; loyal = math.max(loyal, per_author[a]) end
        end
    end
    local function tier(name, value, steps, unit)
        local got, nxt = 0, nil
        for _, v in ipairs(steps) do if value >= v then got = v elseif not nxt then nxt = v end end
        return { name = name, got = got, next = nxt, value = math.floor(value), unit = unit }
    end
    return {
        tier("Bookworm", s.counts.finished, { 1, 5, 10, 25, 50, 100, 200 }, "books"),
        tier("Streak", s.best_streak, { 3, 7, 14, 30, 60, 100, 365 }, "days"),
        tier("Page-turner", best_pages, { 25, 50, 100, 200, 400 }, "pages in a day"),
        tier("Lost in a book", best_minutes, { 30, 60, 120, 240 }, "min in a day"),
        tier("Explorer", ng, { 3, 5, 8, 12 }, "genres"),
        tier("Loyal fan", loyal, { 2, 3, 5, 10 }, "by one author"),
        tier("Goal-getter", s.rewards.gold, { 1, 7, 30, 100, 365 }, "goal days"),
        tier("Prize winner", s.rewards.prizes, { 1, 4, 12, 26, 52 }, "weekly prizes"),
    }
end

-- ---------------------------------------------------------------- aggregates

-- The books behind one line of the genre chart, newest first.
function Core.genreBooks(books, genre, period, from_reading, now)
    local out = {}
    for _, b in ipairs(books) do
        local counts
        if from_reading then counts = b.status == "reading"
        else counts = b.status == "finished" and Core.inPeriod(b.finished_on, period, now or os.time()) end
        if counts then
            for _, x in ipairs(b.genres or {}) do if x == genre then out[#out + 1] = b; break end end
        end
    end
    table.sort(out, function(a, b)
        local x, y = a.finished_on or "", b.finished_on or ""
        if x ~= y then return x > y end
        return a.title < b.title
    end)
    return out
end

-- pages: { ["YYYY-MM-DD"] = distinct pages }, days as above, hours[0..23] = seconds
function Core.summarize(books, days, pages, hours, opts, now)
    now = now or os.time()
    local period = opts.period or "all"
    local today = os.date("%Y-%m-%d", now)
    local s = { period = period, finished = 0, finished_year = 0, finished_month = 0,
                month_minutes = 0, month_pages = 0, total_time = 0, total_pages = 0,
                counts = { unread = 0, reading = 0, finished = 0, dnf = 0, tbr = 0, fav = 0 } }
    local g, gt, a, at, m = {}, {}, {}, {}, {}
    local rsum, rn, psum, pn = 0, 0, 0, 0
    local function tally(b, strict)
        if strict then
            if b.status ~= "finished" or not Core.inPeriod(b.finished_on, period, now) then return end
        elseif b.status ~= "reading" then return end
        for _, x in ipairs(b.genres or {}) do g[x] = (g[x] or 0) + 1; gt[x] = (gt[x] or 0) + (b.time or 0) end
        for _, x in ipairs(b.authors or {}) do a[x] = (a[x] or 0) + 1; at[x] = (at[x] or 0) + (b.time or 0) end
        for _, x in ipairs(b.moods or {}) do m[x] = (m[x] or 0) + 1 end
    end
    for _, b in ipairs(books) do
        s.counts[b.status] = s.counts[b.status] + 1
        if b.tbr then s.counts.tbr = s.counts.tbr + 1 end
        if b.fav then s.counts.fav = s.counts.fav + 1 end
        if b.status == "finished" then
            if Core.inPeriod(b.finished_on, "year", now) then s.finished_year = s.finished_year + 1 end
            if Core.inPeriod(b.finished_on, "month", now) then s.finished_month = s.finished_month + 1 end
            if Core.inPeriod(b.finished_on, period, now) then
                s.finished = s.finished + 1
                if b.rating and b.rating > 0 then rsum = rsum + b.rating; rn = rn + 1 end
                if b.pages and b.pages > 0 then psum = psum + b.pages; pn = pn + 1 end
            end
        end
        tally(b, true)
    end
    if not next(g) and not next(a) then -- nothing finished yet: use what is being read
        for _, b in ipairs(books) do tally(b, false) end
        s.from_reading = true
    end
    s.genres, s.authors, s.moods = ranked(g, gt), ranked(a, at), ranked(m)
    s.avg_rating = rn > 0 and rsum / rn or nil
    s.avg_pages = pn > 0 and psum / pn or nil
    for d, secs in pairs(days) do
        if Core.inPeriod(d, period, now) then s.total_time = s.total_time + secs end
        if d:sub(1, 7) == today:sub(1, 7) then s.month_minutes = s.month_minutes + secs / 60 end
    end
    for d, n in pairs(pages) do
        if Core.inPeriod(d, period, now) then s.total_pages = s.total_pages + n end
        if d:sub(1, 7) == today:sub(1, 7) then s.month_pages = s.month_pages + n end
    end
    s.month_minutes = math.floor(s.month_minutes)
    s.today_minutes = math.floor((days[today] or 0) / 60)
    s.today_pages = pages[today] or 0
    s.day_goal = Core.dayGoal(opts.day_goals, today)
    s.rewards = Core.rewards(days, pages, opts, now)
    s.streak, s.best_streak = Core.streaks(days, now)
    s.week = {}
    local noon = os.date("*t", now)
    for i = 6, 0, -1 do
        local t = os.time{ year = noon.year, month = noon.month, day = noon.day - i, hour = 12 }
        s.week[#s.week + 1] = { label = os.date("%a", t):sub(1, 1), minutes = math.floor((days[os.date("%Y-%m-%d", t)] or 0) / 60) }
    end
    s.hours = hours or {}
    s.goal = Core.goalFor(opts.goals, today:sub(1, 7))
    s.year_goal = opts.year_goal
    -- The reader type follows recent reading, whatever period the charts show.
    local taste = Core.tasteNow(books, now)
    s.taste = taste
    s.profile = Core.profile({ genres = #taste.genres > 0 and taste.genres or s.genres, moods = #taste.moods > 0 and taste.moods or s.moods,
        hours = s.hours, avg_pages = s.avg_pages })
    s.profile.shift = taste.shift
    s.badges = Core.badges(books, days, pages, s)
    return s
end

-- ---------------------------------------------------------------- taste right now
-- A finished book counts half as much every six months, so the type of reader
-- you are moves along with what you actually read.
function Core.tasteNow(books, now)
    local g, m = {}, {}
    local recent, before, nr, nb = {}, {}, 0, 0
    local today = dayNumber(os.date("%Y-%m-%d", now))
    for _, b in ipairs(books) do
        local w
        if b.status == "finished" then
            local ago = b.finished_on and b.finished_on:match("^%d+%-%d+%-%d+$") and math.max(0, today - dayNumber(b.finished_on))
            w = ago and 0.5 ^ (ago / 180) or 0.15
            if b.fav then w = w * 1.3 end
            local top = b.genres and b.genres[1]
            if top and ago then
                if ago <= 90 then recent[top] = (recent[top] or 0) + 1; nr = nr + 1
                else before[top] = (before[top] or 0) + 1; nb = nb + 1 end
            end
        elseif b.status == "reading" and (b.time or 0) >= 1800 then w = 0.5 end
        if w then
            for i, x in ipairs(b.genres or {}) do g[x] = (g[x] or 0) + w / i end
            for i, x in ipairs(b.moods or {}) do m[x] = (m[x] or 0) + w / i end
        end
    end
    local out = { genres = ranked(g), moods = ranked(m) }
    if nr >= 3 and nb >= 3 then
        local r, b = ranked(recent)[1], ranked(before)[1]
        if r.name ~= b.name and r.n >= 2 then out.shift = { from = b.name, to = r.name } end
    end
    return out
end

-- ---------------------------------------------------------------- reader profile
local MOOD_ADJ = { Dark = "Midnight", Whimsical = "Whimsical", Cozy = "Cozy", Swoony = "Starry-Eyed", Spicy = "Velvet",
    Tense = "Edge-of-Seat", Mysterious = "Moonlit", Adventurous = "Wandering", Emotional = "Tender-Hearted",
    Funny = "Laughing", Hopeful = "Golden", Thoughtful = "Quiet" }
local GENRE_NOUN = { Romantasy = "Romantic", Romance = "Romantic", Fantasy = "Spellkeeper", ["Sci-Fi"] = "Stargazer",
    Thriller = "Thrill-Seeker", Mystery = "Sleuth", Horror = "Ghost-Chaser", Historical = "Time Traveler",
    Paranormal = "Night Owl", Memoir = "Story-Gatherer", ["Self-Help"] = "Dreamer", Poetry = "Poet", Classics = "Classicist",
    Literary = "Page-Dweller", ["Young Adult"] = "Heart", ["True Crime"] = "Investigator", History = "Historian",
    Humor = "Jester", ["Graphic Novels"] = "Panel-Hopper" }
local MOOD_LINE = {
    Dark = "You like stories with shadows in the corners.", Whimsical = "You follow the odd little doors in a story.",
    Cozy = "You read for warmth, tea and soft landings.", Swoony = "You are here for the longing looks.",
    Spicy = "You like your pages turned up a few degrees.", Tense = "You read with your shoulders up by your ears.",
    Mysterious = "You collect clues before anyone asks.", Adventurous = "You pack a bag by chapter two.",
    Emotional = "You let a book break your heart on purpose.", Funny = "You trust a book that makes you laugh.",
    Hopeful = "You look for the light at the end of the chapter.", Thoughtful = "You put the book down just to think." }

function Core.profile(s)
    if #s.genres == 0 and #s.moods == 0 then
        return { title = "A Story Unwritten", lines = { "Finish a book or two and your reader profile will appear here." }, empty = true }
    end
    local mood = s.moods[1] and s.moods[1].name
    local genre = s.genres[1] and s.genres[1].name
    local lines = {}
    if mood then lines[#lines + 1] = MOOD_LINE[mood] end
    if genre then
        local l = genre .. " is your home shelf"
        if s.genres[2] then l = l .. ", with " .. s.genres[2].name .. " close behind" end
        lines[#lines + 1] = l .. "."
    end
    local total, night, morning = 0, 0, 0
    for h, secs in pairs(s.hours) do
        total = total + secs
        if h >= 21 or h < 4 then night = night + secs end
        if h >= 5 and h < 11 then morning = morning + secs end
    end
    if total > 3600 then
        if night / total >= 0.4 then lines[#lines + 1] = "Most of your reading happens after dark."
        elseif morning / total >= 0.4 then lines[#lines + 1] = "You read best in the morning." end
    end
    if s.avg_pages and s.avg_pages >= 450 then lines[#lines + 1] = "Long books don't scare you."
    elseif s.avg_pages and s.avg_pages <= 250 then lines[#lines + 1] = "You love a short book that gets to the point." end
    return { title = "The " .. (mood and MOOD_ADJ[mood] or "Curious") .. " " .. (genre and GENRE_NOUN[genre] or "Reader"),
             lines = lines, mood = mood, genre = genre }
end

-- ---------------------------------------------------------------- recommendations
-- Taste comes from finished, favorite and DNF books, over all time.
function Core.taste(books)
    local t = { genre = {}, mood = {}, author = {}, loved = {} }
    for _, b in ipairs(books) do
        local w
        if b.status == "dnf" then w = -1
        elseif b.status == "finished" then
            w = 1
            if b.rating and b.rating > 0 then w = ({ -0.75, -0.25, 0.75, 1.5, 2 })[b.rating] or 1 end
            if b.fav then w = math.max(w, 2) + 0.5 end
        elseif b.status == "reading" then w = 0.5 end
        if w then
            for _, x in ipairs(b.genres or {}) do t.genre[x] = (t.genre[x] or 0) + w end
            for _, x in ipairs(b.moods or {}) do t.mood[x] = (t.mood[x] or 0) + w end
            for _, x in ipairs(b.authors or {}) do t.author[Core.norm(x)] = (t.author[Core.norm(x)] or 0) + w end
            if w >= 1.5 then t.loved[#t.loved + 1] = b end
        end
    end
    local function scale(m)
        local max = 0
        for _, v in pairs(m) do max = math.max(max, math.abs(v)) end
        if max > 0 then for k, v in pairs(m) do m[k] = v / max end end
    end
    scale(t.genre); scale(t.mood)
    return t
end

local function overlap(a, b)
    local set, n, first = {}, 0, nil
    for _, x in ipairs(a or {}) do set[x] = true end
    for _, x in ipairs(b or {}) do if set[x] then n = n + 1; first = first or x end end
    return n, first
end

function Core.recommend(books, offset, count)
    local t = Core.taste(books)
    local list = {}
    for _, b in ipairs(books) do
        if b.status == "unread" and b.file then
            local score = 0
            local gs = 0
            for i, x in ipairs(b.genres or {}) do gs = gs + (t.genre[x] or 0) / i end
            score = score + 3 * gs
            for i, x in ipairs(b.moods or {}) do score = score + 1.5 * (t.mood[x] or 0) / i end
            local by_author
            for _, x in ipairs(b.authors or {}) do
                local v = t.author[Core.norm(x)] or 0
                if v > 0 then by_author = x end
                score = score + math.max(-1.5, math.min(1.5, v))
            end
            if b.tbr then score = score + 0.5 end
            local reason
            if by_author and score > 0 then reason = "More from " .. by_author
            elseif score > 0 then
                local best, best_n = nil, 0
                for _, l in ipairs(t.loved) do
                    local n = 2 * overlap(l.genres, b.genres) + overlap(l.moods, b.moods)
                    -- rotate ties so one favorite doesn't explain every pick
                    if n > best_n or (n == best_n and n > 0 and Core.hash(l.key .. b.key) > Core.hash(best.key .. b.key)) then best, best_n = l, n end
                end
                if best and best_n >= 2 then reason = "Because you loved " .. best.title
                elseif b.genres and b.genres[1] and (t.genre[b.genres[1]] or 0) > 0 then reason = "For your " .. b.genres[1] .. " side" end
            end
            list[#list + 1] = { book = b, score = score, reason = reason or (b.tbr and "Waiting on your TBR" or "Something different") }
        end
    end
    table.sort(list, function(x, y) if x.score ~= y.score then return x.score > y.score end return x.book.key < y.book.key end)
    if #list == 0 then -- nothing unread: the books that were opened and left, the least read ones first
        local now
        for _, b in ipairs(books) do if b.status == "reading" and (b.last or 0) > (now and now.last or 0) then now = b end end
        for _, b in ipairs(books) do
            if b.status == "reading" and b.file and b ~= now then
                local p = b.percent or 0
                list[#list + 1] = { book = b, score = -p, reason = p < 0.05 and "You've only opened this one" or "You're " .. math.floor(p * 100 + 0.5) .. "% in. Pick it back up?" }
            end
        end
        table.sort(list, function(x, y) if x.score ~= y.score then return x.score > y.score end return x.book.key < y.book.key end)
    end
    if #list == 0 then return {}, 0 end
    local out = {}
    for i = 0, math.min(count, #list) - 1 do out[#out + 1] = list[(offset + i) % #list + 1] end
    return out, #list
end

-- ---------------------------------------------------------------- history import
function Core.parseCSV(text)
    text = text:gsub("^\239\187\191", ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    local rows, row, pos, len = {}, {}, 1, #text
    while pos <= len do
        local field
        if text:sub(pos, pos) == '"' then
            local buf = {}
            pos = pos + 1
            while true do
                local q = text:find('"', pos, true)
                if not q then buf[#buf + 1] = text:sub(pos); pos = len + 1; break end
                buf[#buf + 1] = text:sub(pos, q - 1)
                if text:sub(q + 1, q + 1) == '"' then buf[#buf + 1] = '"'; pos = q + 2
                else pos = q + 1; break end
            end
            field = table.concat(buf)
            -- skip anything up to the separator (Goodreads writes ISBNs as ="123")
            pos = text:find("[,\n]", pos) or len + 1
        else
            local e = text:find("[,\n]", pos) or len + 1
            field = text:sub(pos, e - 1)
            pos = e
        end
        row[#row + 1] = field
        local sep = text:sub(pos, pos)
        pos = pos + 1
        if sep ~= "," then rows[#rows + 1] = row; row = {} end
        if sep == "," and pos > len then row[#row + 1] = ""; rows[#rows + 1] = row; row = {} end
    end
    return rows
end

local function isoDate(s)
    local y, m, d = (s or ""):match("(%d%d%d%d)[/-](%d%d?)[/-](%d%d?)")
    if y then return string.format("%s-%02d-%02d", y, tonumber(m), tonumber(d)) end
end

-- Goodreads and StoryGraph exports. Returns books, or nil and a message.
function Core.importCSV(text)
    local rows = Core.parseCSV(text)
    if #rows < 2 then return nil, "That file has no books in it." end
    local col = {}
    for i, name in ipairs(rows[1]) do col[Core.norm(name)] = i end
    if not col.title or not (col["exclusive shelf"] or col["read status"]) then
        return nil, "This doesn't look like a Goodreads or StoryGraph export."
    end
    local out = {}
    for r = 2, #rows do
        local function get(n) local i = col[n]; local v = i and rows[r][i]; return v and v ~= "" and v or nil end
        local title = get("title")
        if title then
            local shelf = Core.norm(get("exclusive shelf") or get("read status"))
            local b = { title = title, author = get("author") or get("authors") or "", source = "import" }
            if not get("author") then b.author = b.author:gsub(", ", "\n") end
            if shelf == "read" then b.status = "finished"
            elseif shelf == "currently reading" then b.status = "reading"
            elseif shelf:find("did not finish") or shelf:find("dnf") or shelf:find("abandon") then b.status = "dnf"
            else b.status = "unread"; b.tbr = shelf == "to read" or nil end
            local rating = tonumber(get("my rating") or get("star rating") or "")
            if rating and rating > 0 then b.rating = math.max(1, math.min(5, math.floor(rating + 0.5))) end
            b.finished_on = b.status == "finished" and isoDate(get("date read") or get("last date read")) or nil
            b.pages = tonumber(get("number of pages") or "")
            local review = get("my review") or get("review")
            if review then b.review = trim((review:gsub("<br%s*/?>", "\n"):gsub("<[^>]+>", ""):gsub("&quot;", '"'):gsub("&#39;", "'"):gsub("&amp;", "&"))) end
            b.tags = table.concat({ get("bookshelves") or "", get("moods") or "", get("tags") or "" }, "\n")
            b.key = Core.makeKey(b.title, b.author)
            out[#out + 1] = b
        end
    end
    return out
end

return Core
