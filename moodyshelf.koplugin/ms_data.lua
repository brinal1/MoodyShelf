--[[ Collects books from the device, KOReader statistics and imported history. ]]
local Core = require("ms_core")
local Covers = require("ms_covers")
local Store = require("ms_store")
local DataStorage = require("datastorage")
local DocSettings = require("docsettings")
local DocumentRegistry = require("document/documentregistry")
local SQ3 = require("lua-ljsqlite3/init")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local Data = {}
local TBR = "To Be Read" -- the same collection Simple UI uses

local function dbPath() return DataStorage:getSettingsDir() .. "/statistics.sqlite3" end

local function withDB(fn)
    if lfs.attributes(dbPath(), "mode") ~= "file" then return nil end
    local ok_open, conn = pcall(SQ3.open, dbPath())
    if not ok_open then return nil end
    local ok, res = pcall(fn, conn)
    conn:close()
    if not ok then logger.warn("MoodyShelf: statistics:", res); return nil, res end
    return res
end

local function bookInfoManager()
    local ok, m = pcall(require, "bookinfomanager")
    if ok and type(m) == "table" and m.getBookInfo then return m end
end
Data.bookInfoManager = bookInfoManager
Data.withDB = withDB

-- ---- library folder
function Data.libraryDir()
    return Store.get("library_dir") or G_reader_settings:readSetting("home_dir") or require("apps/filemanager/filemanagerutil").getDefaultDir()
end

-- KOReader's own folders. Books may be next to them: on phones the library is often in koreader/.
local ITS_OWN = {}
for n in ("android assets cache clipboard common data defaults docsettings ev_replay ffi fonts frontend hashdocsettings help history hyphdict i18n icons jit l10n libs moodyshelf ota patches plugins resources rocks screenshots screensaver scripts settings spec styles tessdata tools"):gmatch("%S+") do ITS_OWN[n] = true end
-- Pictures, text notes and web pages open in KOReader but aren't books.
local NOT_BOOKS = { png=1, jpg=1, jpeg=1, gif=1, svg=1, webp=1, bmp=1, tif=1, tiff=1, txt=1, html=1, htm=1, css=1, log=1, md=1, json=1, lua=1, xml=1 }
function Data.isBook(path) return not NOT_BOOKS[(path:match("%.(%w+)$") or ""):lower()] and DocumentRegistry:hasProvider(path) end
function Data.listFiles()
    local files, skip = {}, {}
    for _, f in ipairs(Store.get("skip_dirs", {})) do skip[f] = true end
    local function walk(dir, depth)
        local inside = dir:match("[^/]*$") == "koreader"
        local ok, iter, obj = pcall(lfs.dir, dir)
        if not ok or depth > 8 then return end
        for name in iter, obj do
            if name:sub(1, 1) ~= "." and not name:find("%.sdr$") then
                local path = dir .. "/" .. name
                local mode = lfs.attributes(path, "mode")
                if mode == "directory" then
                    if not skip[path] and not (inside and ITS_OWN[name]) then walk(path, depth + 1) end
                elseif mode == "file" and Data.isBook(path) then files[#files + 1] = path end
            end
        end
    end
    walk((Data.libraryDir():gsub("(.)/$", "%1")), 1)
    return files
end

-- ---- statistics database
local function readStats()
    local st = { by_md5 = {}, list = {}, days = {}, pages = {}, hours = {}, by_day = {} }
    withDB(function(conn)
        local r = conn:exec("SELECT id, title, authors, pages, md5, last_open, total_read_time, total_read_pages, series FROM book;")
        if r then
            for i = 1, #r[1] do
                local b = { id = tonumber(r[1][i]), title = r[2][i], authors = r[3][i], pages = tonumber(r[4][i] or 0) or 0,
                    md5 = r[5][i], last = tonumber(r[6][i] or 0) or 0, time = tonumber(r[7][i] or 0) or 0, read = tonumber(r[8][i] or 0) or 0, series = r[9][i] }
                st.list[#st.list + 1] = b
                if b.md5 then st.by_md5[b.md5] = b end
            end
        end
        r = conn:exec([[SELECT strftime('%Y-%m-%d', start_time, 'unixepoch', 'localtime') AS d, id_book, sum(duration), count(DISTINCT page)
            FROM page_stat_data GROUP BY d, id_book;]])
        if r then
            for i = 1, #r[1] do
                local d, secs, n = r[1][i], tonumber(r[3][i]), tonumber(r[4][i])
                st.days[d] = (st.days[d] or 0) + secs
                st.pages[d] = (st.pages[d] or 0) + n
                st.by_day[d] = st.by_day[d] or {}
                table.insert(st.by_day[d], { id = tonumber(r[2][i]), secs = secs, pages = n })
            end
        end
        r = conn:exec([[SELECT CAST(strftime('%H', start_time, 'unixepoch', 'localtime') AS INTEGER) AS h, sum(duration) FROM page_stat_data GROUP BY h;]])
        if r then for i = 1, #r[1] do st.hours[tonumber(r[1][i])] = tonumber(r[2][i]) end end
    end)
    return st
end

-- ---- one file
-- Remembered while KOReader runs, so that small changes don't reread the whole library.
local seen = {}
local function stamp(path)
    local at = path and lfs.attributes(path)
    return at and (path .. at.modification .. ":" .. at.size) or ""
end
function Data.forget(file) seen[file] = nil end

-- Highlights of a good length for the quotes widget, the latest ones first.
local function quotesIn(list)
    if type(list) ~= "table" then return end
    local out = {}
    for i = #list, 1, -1 do
        local a = list[i]
        local text = type(a) == "table" and a.drawer and type(a.text) == "string" and a.text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
        text = text and text:gsub("^[\"“‘']+", ""):gsub("[\"”]+$", "")
        if text and #text >= 24 and #text <= 260 and text:find(" ") then out[#out + 1] = text end
        if #out == 40 then break end
    end
    return #out > 0 and out or nil
end
local function readProps(file)
    local sidecar_file = DocSettings:findSidecarFile(file)
    local custom = DocSettings:findCustomMetadataFile(file)
    local id = stamp(sidecar_file) .. "|" .. stamp(custom) .. "|" .. (lfs.attributes(file, "size") or 0)
    if seen[file] and seen[file].id == id then return seen[file].props, seen[file].sidecar end
    local props, sidecar = {}, nil
    if sidecar_file then
        local ds = DocSettings:open(file)
        for k, v in pairs(ds:readSetting("doc_props") or {}) do props[k] = v end
        sidecar = { md5 = ds:readSetting("partial_md5_checksum"), summary = ds:readSetting("summary") or {},
            percent = ds:readSetting("percent_finished"), pages = tonumber(ds:readSetting("doc_pages")), quotes = quotesIn(ds:readSetting("annotations")) }
    end
    local bim = bookInfoManager()
    if bim then
        local ok, info = pcall(bim.getBookInfo, bim, file, false)
        if ok and info then
            for _, k in ipairs({ "title", "authors", "keywords", "description" }) do
                if not props[k] or props[k] == "" then props[k] = info[k] end
            end
            if not props.series or props.series == "" then props.series, props.series_index = info.series, info.series_index end
            props.pages = info.pages
            props.cached = not Covers.unread(file, info)
            props.bare = not info.has_cover -- no cover that KOReader could find
        end
    end
    if custom then
        local own = DocSettings.openSettingsFile(custom)
        for k, v in pairs(own:readSetting("doc_props") or {}) do if props[k] == nil or props[k] == "" then props[k] = v end end
        for k, v in pairs(own:readSetting("custom_props") or {}) do props[k] = v end
    end
    if props.cached then seen[file] = { id = id, props = props, sidecar = sidecar } end
    return props, sidecar
end

local function titleFromFile(file)
    local name = file:gsub(".*/", ""):gsub("%.kepub%.epub$", ""):gsub("%.%w+$", ""):gsub("_", " ")
    local t, a = name:match("^(.-) %- ([^%-]+)$")
    return t or name, a
end

function Data.isUnread(file) return not readProps(file).cached end

-- Title and author of any file, as far as they are known without opening it.
function Data.quickLook(file)
    local props = readProps(file)
    if props.title and props.title ~= "" then return props.title, props.authors end
    local t, a = titleFromFile(file)
    return t, props.authors or a
end

-- From the book's own details, KOReader's statistics or the title, unless the reader said otherwise.
local function setSeries(b, name, n)
    if b.series or type(name) ~= "string" or name == "" then return end
    local s, m = Core.splitSeries(name)
    b.series, b.series_n = s or Core.trim(name), tonumber(n) or m
end
local function applyChoices(b)
    local c = Store.book(b.key)
    if c.edit and not b.file then -- details of a book that isn't on this device
        b.title = c.edit.title or b.title
        if c.edit.authors then b.author = c.edit.authors; b.authors = Core.splitAuthors(b.author) end
        b.description = c.edit.description or b.description
    end
    local t, s, n = Core.titleSeries(b.title)
    if s then b.title = t; setSeries(b, s, n) end
    if c.series == "" then b.series, b.series_n = nil, nil
    elseif c.series then b.series, b.series_n = c.series, c.series_n end
    b.genres = c.genres or Core.genresFromTags(b.tags)
    b.moods = c.moods or Core.moodsFor(b)
    if c.rating then b.rating = c.rating end
    if c.note then b.review = c.note ~= "" and c.note or nil end
    -- "not read yet" holds until the book is opened again
    if c.status and not (c.status == "unread" and c.unread_at and (b.last or 0) > c.unread_at) then b.status = c.status end
    if c.finished_on and b.status == "finished" then b.finished_on = c.finished_on end
    if c.tbr then b.tbr = true end
    local min = Store.get("favorite_stars", 5)
    if c.fav ~= nil then b.fav = c.fav
    else b.fav = b.status == "finished" and b.rating ~= nil and b.rating >= min end
end

-- ---- books with the same short key
-- One of them keeps the short key, and with it everything that was saved under it; the others get a longer one.
-- owners: { [short key] = { id, title } of the one that has it }
local function owners() return Store.books:readSetting("owners", {}) end
local function setOwner(short, id, title)
    local all = owners()
    if all[short] and all[short][1] == id then return end
    all[short] = { id, title }
    Store.books:saveSetting("owners", all)
    Store.books:flush()
end
local function idOf(title, n) return Core.fullTitle(title) .. "#" .. (n and tostring(n) or "") end
local function sameId(a, b)
    local t, n = a:match("^(.*)#(.-)$")
    local u, m = b:match("^(.*)#(.-)$")
    return t == u and (n == m or n == "" or m == "")
end
local function otherVolume(a, b) -- titles
    local x, y = Core.volumeOf(a), Core.volumeOf(b)
    return x ~= nil and y ~= nil and x ~= y
end
local function hasNotes(key) return next(Store.book(key)) ~= nil end
-- list: { short, id, title, opened } of every file, in order. Sets key.
local function giveKeys(list)
    local groups, order = {}, {}
    for _, e in ipairs(list) do
        local g = groups[e.short]
        if not g then g = {}; groups[e.short] = g; order[#order + 1] = e.short end
        local k
        for _, x in ipairs(g) do if sameId(x.id, e.id) then k = x break end end
        if not k then k = { id = e.id, title = e.title }; g[#g + 1] = k
        elseif k.id:sub(-1) == "#" then k.id = e.id end
        k.opened = k.opened or e.opened
        k[#k + 1] = e
    end
    for _, short in ipairs(order) do
        local g, own, first = groups[short], owners()[short], nil
        if own then for _, k in ipairs(g) do if sameId(k.id, own[1]) then first = k break end end end
        if not first then
            -- the one that was shown so far: opened before, else the first. Not when it belongs to a volume that isn't here now.
            local function free(k) return not hasNotes(Core.longKey(short, k.id)) and not (own and otherVolume(own[2], k.title)) end
            for _, k in ipairs(g) do if k.opened and free(k) then first = k break end end
            if not first then for _, k in ipairs(g) do if free(k) then first = k break end end end
        end
        if first and (#g > 1 or own or hasNotes(short)) then setOwner(short, first.id, first.title) end
        for _, k in ipairs(g) do
            local key = k == first and short or Core.longKey(short, k.id)
            for _, e in ipairs(k) do e.key, e.id = key, k.id end
        end
    end
end
-- The key of a book known by its title only, and the book itself when it is among them.
local function keyOf(by_key, by_short, short, id, title)
    for _, b in ipairs(by_short[short] or {}) do if b.id and sameId(b.id, id) then return b.key, b end end
    local long = Core.longKey(short, id)
    if by_key[long] or hasNotes(long) then return long, by_key[long] end
    local b = by_key[short]
    if b then
        if not otherVolume(b.title, title) then return short, b end
        if b.id and not owners()[short] then setOwner(short, b.id, b.title) end
        return long
    end
    local own = owners()[short]
    if own and not sameId(own[1], id) and #(by_short[short] or {}) > 0 then return long end
    return short
end
function Data.statKey(st)
    local _, n = Core.splitSeries(st.series)
    return Core.longKey(Core.makeKey(st.title, st.authors), idOf(st.title, tonumber(n)))
end
-- The key a book gets when its details change.
function Data.keyFor(b, title, author, n)
    local short = Core.makeKey(title, author)
    local id = idOf(title, tonumber(n) or b.file and Core.numberInName(b.file) or nil)
    local taken = b.key ~= Core.shortOf(b.key) -- it has a long one now
    if short ~= Core.shortOf(b.key) then
        taken = false
        for _, x in ipairs(Data.books or {}) do if x ~= b and x.key == short then taken = true end end
    end
    if taken then return Core.longKey(short, id) end
    setOwner(short, id, title)
    return short
end

-- ---- everything
function Data.load()
    local now = os.time()
    local stats = readStats()
    local ReadCollection = require("readcollection")
    local ReadHistory = require("readhistory")
    local tbr_coll = ReadCollection.coll[TBR] or {}
    local hist = {}
    for _, h in ipairs(ReadHistory.hist or {}) do hist[h.file] = h.time end
    local removed = Store.books:readSetting("removed", {})
    local by_key, books, used = {}, {}, {}
    local pending, bare = {}, {}

    local by_short = {}
    local function keep(b)
        by_key[b.key] = b
        local short = Core.shortOf(b.key)
        by_short[short] = by_short[short] or {}
        table.insert(by_short[short], b)
    end
    local here = {}
    for i, file in ipairs(Data.listFiles()) do
        local props, sidecar = readProps(file)
        if not props.cached then pending[#pending + 1] = file elseif props.bare then bare[#bare + 1] = file end
        local title, author = props.title, props.authors
        if not title or title == "" then
            local t, a = titleFromFile(file)
            title, author = t, (author and author ~= "") and author or a
        end
        here[i] = { file = file, props = props, sidecar = sidecar, title = title, author = author or "", opened = sidecar ~= nil,
            short = Core.makeKey(title, author or ""), id = idOf(title, tonumber(props.series_index) or Core.numberInName(file)) }
    end
    giveKeys(here)
    for _, e in ipairs(here) do
        local file, props, sidecar = e.file, e.props, e.sidecar
        local b = { file = file, title = e.title, author = e.author, tags = props.keywords, description = props.description, id = e.id,
            pages = tonumber(props.pages), source = "device", status = "unread", time = 0, pages_read = 0 }
        b.key = e.key
        b.authors = Core.splitAuthors(b.author)
        setSeries(b, props.series, props.series_index)
        local st
        if sidecar then
            b.quotes = sidecar.quotes
            st = sidecar.md5 and stats.by_md5[sidecar.md5]
            b.last = st and st.last or hist[file] or 0
            local gone = removed[b.key]
            if st then used[st.id] = true end
            if gone and b.last <= gone.at then
                st = nil
            else
                local sum = sidecar.summary
                b.percent = sidecar.percent
                b.status = sum.status == "complete" and "finished" or "reading"
                if sum.status == "abandoned" and Store.get("hold_is_dnf", true) then b.status = "dnf" end
                b.rating = tonumber(sum.rating)
                b.review = sum.note
                if b.rating == 0 then b.rating = nil end
                b.pages = sidecar.pages or b.pages
                if b.status == "finished" then
                    -- KOReader moves "modified" when a rating changes, so remember the first date we see.
                    local c = Store.book(b.key)
                    if not c.finished_on then
                        local d = sum.modified
                        if st and st.last > 0 then
                            local last = os.date("%Y-%m-%d", st.last)
                            if not d or last < d then d = last end
                        end
                        Store.setBook(b.key, "finished_on", d or os.date("%Y-%m-%d", now))
                    end
                    b.finished_on = Store.book(b.key).finished_on
                end
            end
        end
        if st then b.time, b.pages_read, b.stat_ids = st.time, st.read, { st.id }; setSeries(b, st.series) end
        if tbr_coll[file] then b.tbr = true end
        local old = by_key[b.key]
        if not old then
            keep(b); books[#books + 1] = b
        elseif b.status ~= "unread" and (old.status == "unread" or (b.last or 0) > (old.last or 0)) then -- same book twice: keep the one being read
            b.tbr = b.tbr or old.tbr
            for i, x in ipairs(books) do if x == old then books[i] = b end end
            for i, x in ipairs(by_short[e.short]) do if x == old then by_short[e.short][i] = b end end
            by_key[b.key] = b
        end
    end

    -- Read in KOReader, but the file has since been deleted (or was read under other metadata).
    for _, st in ipairs(stats.list) do
        if not used[st.id] and (st.time > 0 or st.read > 0) then
            local _, n = Core.splitSeries(st.series)
            local id = idOf(st.title, tonumber(n))
            local key, b = keyOf(by_key, by_short, Core.makeKey(st.title, st.authors), id, st.title or "")
            local gone = removed[key]
            if not (gone and st.last <= gone.at) then
                if b then
                    b.time = (b.time or 0) + st.time
                    b.pages_read = (b.pages_read or 0) + st.read
                    b.last = math.max(b.last or 0, st.last)
                    b.stat_ids = b.stat_ids or {}
                    table.insert(b.stat_ids, st.id)
                    if b.status == "unread" then b.status = "reading" end
                else
                    local done = st.pages > 0 and st.read >= 0.9 * st.pages
                    b = { key = key, id = id, title = st.title or "?", author = st.authors or "", authors = Core.splitAuthors(st.authors), source = "stats",
                        status = done and "finished" or "reading", finished_on = done and os.date("%Y-%m-%d", st.last) or nil,
                        time = st.time, pages_read = st.read, pages = st.pages, last = st.last, stat_ids = { st.id }, gone_file = true }
                    setSeries(b, st.series)
                    keep(b); books[#books + 1] = b
                end
            end
        end
    end

    if Store.get("use_imports", true) then
        for key, i in pairs(Store.imports:readSetting("books", {})) do
            local b = by_key[key]
            if key == Core.shortOf(key) then key, b = keyOf(by_key, by_short, key, idOf(i.title or ""), i.title or "") end
            if b then
                if b.status ~= "finished" and i.status == "finished" then b.status = "finished"; b.finished_on = i.finished_on end
                if b.status == "unread" and i.status == "dnf" then b.status = "dnf" end
                b.rating = b.rating or i.rating
                b.review = b.review or i.review
                b.pages = b.pages or i.pages
                b.tags = (b.tags or "") .. "\n" .. (i.tags or "")
                b.tbr = b.tbr or (i.tbr and b.status == "unread") or nil
                b.imported = true
                local _, s, n = Core.titleSeries(i.title)
                setSeries(b, s, n)
            else
                b = { key = key, imported = true, time = 0, pages_read = 0, authors = Core.splitAuthors(i.author) }
                for k, v in pairs(i) do b[k] = v end
                b.key = key
                keep(b); books[#books + 1] = b
            end
        end
    end

    for _, b in ipairs(books) do
        applyChoices(b)
        if b.status == "finished" or b.status == "dnf" then b.tbr = nil end
    end
    Data.books, Data.stats, Data.pending, Data.bare = books, stats, pending, bare
    -- date -> books read that day: finished ones first, then the longest read
    local by_id, day_books = {}, {}
    for _, b in ipairs(books) do for _, id in ipairs(b.stat_ids or {}) do by_id[id] = b end end
    for d, list in pairs(stats.by_day) do
        local merged = {}
        for _, e in ipairs(list) do
            local b = by_id[e.id]
            if b and e.secs >= 60 then
                if merged[b] then merged[b].secs, merged[b].pages = merged[b].secs + e.secs, merged[b].pages + e.pages
                else
                    merged[b] = { book = b, secs = e.secs, pages = e.pages }
                    day_books[d] = day_books[d] or {}
                    table.insert(day_books[d], merged[b])
                end
            end
        end
    end
    for _, b in ipairs(books) do
        local d = b.status == "finished" and b.finished_on
        if d then
            local found
            for _, e in ipairs(day_books[d] or {}) do if e.book == b then found = e end end
            if not found then
                found = { book = b, secs = 0, pages = 0 }
                day_books[d] = day_books[d] or {}
                table.insert(day_books[d], found)
            end
            found.finished = true
        end
    end
    for _, list in pairs(day_books) do
        table.sort(list, function(x, y)
            if (x.finished or false) ~= (y.finished or false) then return x.finished or false end
            if x.secs ~= y.secs then return x.secs > y.secs end
            return x.book.key < y.book.key
        end)
    end
    Data.day_books = day_books
    Data.dirty = false
    if Data.fingerprintNow then Data.fingerprint = Data.fingerprintNow() end
    Data.loads = (Data.loads or 0) + 1
    Data.resummarize()
    return Data
end

function Data.resummarize()
    Data.summary = Core.summarize(Data.books, Data.stats.days, Data.stats.pages, Data.stats.hours,
        { period = Store.get("period", "all"), goals = Store.get("goals"), year_goal = Store.get("year_goal"),
          day_goals = Store.get("day_goals"), week_need = Store.get("week_need", 5), week_start = Store.get("week_start", 2) })
    -- Remember who the reader was, to show how they change.
    local p = Data.summary.profile
    if not p.empty then
        local log = Store.get("profile_log", {})
        if #log == 0 or log[#log].title ~= p.title then
            local today = os.date("%Y-%m-%d")
            -- several changes on one day (setting up, fixing tags) count as one
            if #log > 0 and log[#log].on == today then table.remove(log) end
            if #log == 0 or log[#log].title ~= p.title then log[#log + 1] = { on = today, title = p.title } end
            while #log > 24 do table.remove(log, 1) end
            Store.set("profile_log", log)
        end
        p.before = log[#log - 1]
        p.since = log[#log].on
    end
end

function Data.month(offset)
    local key = (offset or 0) .. Store.get("week_start", 2)
    if not Data.months or Data.months.of ~= Data.day_books then Data.months = { of = Data.day_books } end
    if not Data.months[key] then
        Data.months[key] = Core.month(offset or 0, Data.day_books, Data.stats.days, Data.stats.pages, Store.get("week_start", 2), os.time())
    end
    return Data.months[key]
end

function Data.series()
    if not Data.series_list or Data.series_list.of ~= Data.day_books then
        Data.series_list = Core.allSeries(Data.books)
        Data.series_list.of = Data.day_books
    end
    return Data.series_list
end

function Data.year(y)
    if not Data.year_cache or Data.year_cache.of ~= Data.day_books then Data.year_cache = { of = Data.day_books } end
    if not Data.year_cache[y] then Data.year_cache[y] = Core.year(y, Data.books, Data.stats.days, Data.stats.pages) end
    return Data.year_cache[y]
end
-- The years with a finished book or any reading in them, oldest first.
function Data.years()
    if not Data.year_list or Data.year_list.of ~= Data.day_books then
        local seen_year, list, this = {}, { of = Data.day_books }, tonumber(os.date("%Y"))
        local function add(d)
            local y = d and tonumber(d:match("^(%d%d%d%d)%-"))
            if y and y >= 1950 and y <= this and not seen_year[y] then seen_year[y] = true; list[#list + 1] = y end
        end
        for _, b in ipairs(Data.books) do if b.status == "finished" then add(b.finished_on) end end
        for d, secs in pairs(Data.stats.days) do if secs >= 60 then add(d) end end
        table.sort(list)
        Data.year_list = list
    end
    return Data.year_list
end

-- The book being read: most recently opened first. A book just finished stays
-- until another one is opened, so that its ending can be enjoyed.
function Data.current()
    local best, done
    for _, b in ipairs(Data.books) do
        if b.status == "reading" and b.source ~= "import" and (not best or (b.last or 0) > (best.last or 0)) then best = b end
        if b.status == "finished" and (b.last or 0) > 0 and (not done or b.last > done.last) then done = b end
    end
    if done and Store.get("keep_finished", true) and (not best or done.last > (best.last or 0)) then return done end
    return best
end
-- How far along a book is, 0 to 1.
function Data.progress(b)
    if b.status == "finished" then return 1 end
    return math.max(0, math.min(1, b.percent or (b.pages and b.pages > 0 and (b.pages_read or 0) / b.pages) or 0))
end

function Data.ensure()
    if not Data.books or Data.dirty then Data.load() end
    return Data
end

-- ---- changes
local function ownSettings(file, ui)
    if ui and ui.document and ui.document.file == file and ui.doc_settings then return ui.doc_settings end
    return DocSettings:open(file)
end

-- Keep KOReader's own status and stars in step, so other plugins agree.
local function writeSummary(b, ui, status, rating, note)
    if not b.file then return end
    local ds = ownSettings(b.file, ui)
    local sum = ds:readSetting("summary") or {}
    if status then sum.status = status end
    if rating then sum.rating = rating > 0 and rating or nil end
    if note ~= nil then sum.note = note or nil end
    require("apps/filemanager/filemanagerutil").saveSummary(ds, sum)
    Data.forget(b.file)
    local ok, BookList = pcall(require, "ui/widget/booklist")
    if ok and BookList.resetBookInfoCache then BookList.resetBookInfoCache(b.file) end
end

Data.writeSummary = writeSummary

function Data.setTBR(b, on)
    if b.file then
        local RC = require("readcollection")
        if on then
            if not RC.coll[TBR] then RC:addCollection(TBR) end
            if not RC:isFileInCollection(b.file, TBR) then RC:addItem(b.file, TBR) end
            RC:write({ [TBR] = true })
        elseif RC.coll[TBR] then
            RC:removeItem(b.file, TBR)
        end
        Store.setBook(b.key, "tbr", nil)
    else
        Store.setBook(b.key, "tbr", on or nil)
    end
    if b.imported then
        local im = Store.imports:readSetting("books", {})
        if im[b.key] then im[b.key].tbr = on or nil; Store.imports:flush() end
    end
end

function Data.setStatus(b, status, ui)
    local ko = { finished = "complete", dnf = "abandoned", reading = "reading" }
    if b.file and ko[status] then
        writeSummary(b, ui, ko[status])
        -- needed when "On hold" isn't treated as DNF, or an import says otherwise
        Store.setBook(b.key, "status", (status == "dnf" or b.imported) and status or nil)
    else
        Store.setBook(b.key, "status", status)
    end
    Store.setBook(b.key, "unread_at", status == "unread" and os.time() or nil)
    Store.setBook(b.key, "finished_on", status == "finished" and os.date("%Y-%m-%d") or nil)
    -- Reading, finishing or giving up on a removed book brings it back.
    if status ~= "unread" then
        local removed = Store.books:readSetting("removed", {})
        if removed[b.key] then removed[b.key].at = 0; Store.books:flush() end
    end
    if status == "finished" or status == "dnf" then Data.setTBR(b, false) end
end

function Data.setRating(b, stars, ui)
    if b.file then writeSummary(b, ui, nil, stars); Store.setBook(b.key, "rating", nil)
        if b.imported then Store.setBook(b.key, "rating", stars) end
    else Store.setBook(b.key, "rating", stars) end
end

-- Take a book out of the reading history. The book file is never touched, and
-- everything deleted is kept in books.lua so it can be put back.
function Data.removeFromHistory(b, ui)
    if b.file and ui and ui.document and ui.document.file == b.file then
        return false, "Please close this book first."
    end
    local entry = { at = os.time(), title = b.title, author = b.author, choices = Store.book(b.key), stats = {} }
    if b.stat_ids and #b.stat_ids > 0 then
        local ok = withDB(function(conn)
            for _, id in ipairs(b.stat_ids) do
                id = math.floor(id)
                local r = conn:exec("SELECT title, authors, notes, last_open, highlights, pages, series, language, md5, total_read_time, total_read_pages FROM book WHERE id = " .. id .. ";")
                if r then
                    local row = { cols = {}, pages = {} }
                    for c = 1, 11 do
                        local v = r[c] and r[c][1]
                        if type(v) == "cdata" then v = tonumber(v) end
                        row.cols[c] = v == nil and false or v
                    end
                    local p = conn:exec("SELECT page, start_time, duration, total_pages FROM page_stat_data WHERE id_book = " .. id .. ";")
                    if p then
                        for i = 1, #p[1] do row.pages[i] = { tonumber(p[1][i]), tonumber(p[2][i]), tonumber(p[3][i]), tonumber(p[4][i]) } end
                    end
                    entry.stats[#entry.stats + 1] = row
                end
            end
            return true
        end)
        if not ok then return false, "The reading statistics could not be read, so nothing was removed." end
    end
    if b.imported then
        local im = Store.imports:readSetting("books", {})
        entry.import = im[b.key]
        im[b.key] = nil
    end
    if b.file then
        local RH = require("readhistory")
        for _, h in ipairs(RH.hist or {}) do if h.file == b.file then entry.hist = { file = h.file, time = h.time } end end
    end
    -- Save the way back before deleting anything.
    local removed = Store.books:readSetting("removed", {})
    removed[b.key] = entry
    Store.books:saveSetting("removed", removed)
    Store.books:flush()
    if #entry.stats > 0 then
        local ok = withDB(function(conn)
            conn:exec("BEGIN;")
            for _, id in ipairs(b.stat_ids) do
                id = math.floor(id)
                conn:exec("DELETE FROM page_stat_data WHERE id_book = " .. id .. ";")
                conn:exec("DELETE FROM book WHERE id = " .. id .. ";")
            end
            conn:exec("COMMIT;")
            return true
        end)
        if not ok then
            removed[b.key] = nil
            if entry.import then Store.imports:readSetting("books", {})[b.key] = entry.import end
            Store.books:flush()
            return false, "The reading statistics are busy. Please try again in a moment."
        end
    end
    Store.imports:flush()
    if entry.hist then require("readhistory"):removeItemByPath(b.file) end
    local all = Store.books:readSetting("books", {})
    all[b.key] = nil
    Store.books:flush()
    return true
end

function Data.removedBooks()
    local out = {}
    for key, e in pairs(Store.books:readSetting("removed", {})) do
        if (e.at or 0) > 0 then out[#out + 1] = { key = key, title = e.title, author = e.author, at = e.at } end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

function Data.restore(key)
    local removed = Store.books:readSetting("removed", {})
    local e = removed[key]
    if not e then return false end
    if #e.stats > 0 then
        local ok = withDB(function(conn)
            conn:exec("BEGIN;")
            for _, row in ipairs(e.stats) do
                local c = {}
                for i = 1, 11 do if row.cols[i] ~= false then c[i] = row.cols[i] end end
                -- reopening the book after removal creates a new row: merge into it
                local stmt = conn:prepare("INSERT OR IGNORE INTO book (title, authors, notes, last_open, highlights, pages, series, language, md5, total_read_time, total_read_pages) VALUES (?,?,?,?,?,?,?,?,?,?,?);")
                stmt:reset():bind(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11]):step()
                stmt:close()
                stmt = conn:prepare("SELECT id FROM book WHERE title IS ? AND authors IS ? AND md5 IS ?;")
                local found = stmt:reset():bind(c[1], c[2], c[9]):step()
                local id = found and tonumber(found[1])
                stmt:close()
                if not id then error("restore: no book row") end
                stmt = conn:prepare("INSERT OR IGNORE INTO page_stat_data (id_book, page, start_time, duration, total_pages) VALUES (?,?,?,?,?);")
                for _, p in ipairs(row.pages) do stmt:reset():bind(id, p[1], p[2], p[3], p[4]):step() end
                stmt:close()
                conn:exec("UPDATE book SET total_read_time = (SELECT sum(duration) FROM page_stat_data WHERE id_book = " .. id ..
                    "), total_read_pages = (SELECT count(DISTINCT page) FROM page_stat_data WHERE id_book = " .. id .. ") WHERE id = " .. id .. ";")
            end
            conn:exec("COMMIT;")
            return true
        end)
        if not ok then return false end
    end
    if e.import then
        local im = Store.imports:readSetting("books", {})
        im[key] = e.import
        Store.imports:saveSetting("books", im); Store.imports:flush()
    end
    if e.hist and lfs.attributes(e.hist.file, "mode") == "file" then
        local RH = require("readhistory")
        if RH.addItem then pcall(RH.addItem, RH, e.hist.file, e.hist.time) end
    end
    local all = Store.books:readSetting("books", {})
    all[key] = e.choices and next(e.choices) and e.choices or nil
    Store.books:saveSetting("books", all)
    removed[key] = nil
    Store.books:flush()
    return true
end

-- Opened, but barely read.
function Data.accidental(max_minutes)
    local out = {}
    for _, b in ipairs(Data.ensure().books) do
        if b.status == "reading" and not b.imported and (b.time or 0) < max_minutes * 60 then out[#out + 1] = b end
    end
    table.sort(out, function(x, y) return (x.last or 0) > (y.last or 0) end)
    return out
end

function Data.importFile(path)
    local f = io.open(path, "r")
    if not f then return nil, "Could not open that file." end
    local text = f:read("*a")
    f:close()
    local list, err = Core.importCSV(text)
    if not list then return nil, err end
    local im = Store.imports:readSetting("books", {})
    local n = 0
    for _, b in ipairs(list) do
        if not im[b.key] then n = n + 1 end
        im[b.key] = b
    end
    Store.imports:saveSetting("books", im)
    Store.imports:flush()
    return #list, n
end

function Data.addManual(title, author)
    local b = { title = title, author = author or "", status = "finished", finished_on = os.date("%Y-%m-%d"), source = "import" }
    b.key = Core.makeKey(title, b.author)
    local im = Store.imports:readSetting("books", {})
    im[b.key] = b
    Store.imports:saveSetting("books", im)
    Store.imports:flush()
    return b.key
end

-- The book a file belongs to, also when it is outside the library folder.
function Data.byFile(file)
    Data.ensure()
    for _, b in ipairs(Data.books) do if b.file == file then return b end end
    local props, sidecar = readProps(file)
    local title, author = props.title, props.authors
    if not title or title == "" then title = titleFromFile(file) end
    local b = { file = file, title = title, author = author or "", tags = props.keywords, description = props.description, pages = tonumber(props.pages),
        source = "device", status = "reading", time = 0, pages_read = 0 }
    local by_key, by_short = {}, {}
    for _, x in ipairs(Data.books) do
        local short = Core.shortOf(x.key)
        by_key[x.key] = x
        by_short[short] = by_short[short] or {}
        table.insert(by_short[short], x)
    end
    b.key = keyOf(by_key, by_short, Core.makeKey(b.title, b.author), idOf(b.title, tonumber(props.series_index) or Core.numberInName(file)), b.title)
    for _, x in ipairs(Data.books) do if x.key == b.key then b.time, b.pages_read, b.stat_ids, b.finished_on = x.time, x.pages_read, x.stat_ids, x.finished_on end end
    b.authors = Core.splitAuthors(b.author)
    setSeries(b, props.series, props.series_index)
    local sum = sidecar and sidecar.summary
    if sum then
        b.status = sum.status == "complete" and "finished" or sum.status == "abandoned" and "dnf" or "reading"
        b.rating, b.review, b.percent = tonumber(sum.rating), sum.note, sidecar.percent
        if b.rating == 0 then b.rating = nil end
    end
    applyChoices(b)
    return b
end

-- ---- covers
-- The cover, or nil and whether it may still come (the book wasn't read yet, or is being read now).
function Data.cover(b, w, h)
    if not b.file then return nil end
    local RenderImage = require("ui/renderimage")
    local later = false
    local ok, bb = pcall(function()
        local custom = DocSettings:findCustomCoverFile(b.file)
        local own = custom and RenderImage:renderImageFile(custom, false, w, h)
        if own then return own end
        local bim = bookInfoManager()
        local info = bim and bim:getBookInfo(b.file, true)
        if info and info.ignore_cover then if info.cover_bb then info.cover_bb:free() end return nil end
        if info and info.cover_bb then return RenderImage:scaleBlitBuffer(info.cover_bb, w, h, true) end
        local found = Covers.found(b.file)
        if found then return RenderImage:renderImageFile(found, false, w, h) end
        later = bim ~= nil and Covers.unread(b.file, info)
    end)
    if not ok then logger.warn("MoodyShelf: cover:", b.file, bb) return nil, true end
    return bb, later
end
-- Books on this device without any cover to show.
function Data.coverless()
    local out = {}
    for _, f in ipairs(Data.ensure().bare or {}) do if not Covers.found(f) and not DocSettings:findCustomCoverFile(f) then out[#out + 1] = f end end
    return out
end

return Data
