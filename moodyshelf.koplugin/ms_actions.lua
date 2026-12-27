--[[ Dialogs and settings. "app" is the dashboard. ]]
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local Notification = require("ui/widget/notification")
local SpinWidget = require("ui/widget/spinwidget")
local UIManager = require("ui/uimanager")
local Screen = require("device").screen

local Core = require("ms_core")
local Data = require("ms_data")
local Store = require("ms_store")
local Theme = require("ms_theme")
local Emblem = require("ms_emblem")
local S = require("ms_canvas").S

local A = {}

local Page = require("ms_page")
local Tint = require("ms_tint")
local function show(w) UIManager:show(Tint.dress(w)) end

local function info(text) show(InfoMessage:new{ text = text }) end
local function toast(text) UIManager:show(Notification:new{ text = text }) end

-- build(update) returns the rows; update() draws them again after a change.
local function list(title, build, on_close)
    local page
    local function update() page:update() end
    page = Page:new{ title = title, rows = function() return build(update) end, on_close = on_close }
    UIManager:show(page)
    return page
end
local function choose(title, options, current, cb)
    local d
    local rows = {}
    for _, o in ipairs(options) do
        rows[#rows + 1] = { { text = (o[1] == current and "✓ " or "") .. o[2], callback = function() UIManager:close(d); cb(o[1]) end } }
    end
    d = ButtonDialog:new{ title = title, title_align = "center", buttons = rows }
    show(d)
end
local function ask(title, text, hint, cb, desc)
    local d
    d = InputDialog:new{ title = title, input = text or "", input_hint = hint, description = desc, buttons = { {
        { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
        { text = "Save", is_enter_default = true, callback = function()
            local v = d:getInputText()
            if cb(Core.trim(v)) ~= false then UIManager:close(d) end
        end } } } }
    UIManager:show(d)
    d:onShowKeyboard()
end
local function pickFile(title, exts, cb)
    local PathChooser = require("ui/widget/pathchooser")
    UIManager:show(PathChooser:new{ title = title, select_directory = false, path = Data.libraryDir(),
        file_filter = function(f) return exts[(f:match("%.(%w+)$") or ""):lower()] ~= nil end,
        onConfirm = cb })
end

function A.open(ui, file)
    local lfs = require("libs/libkoreader-lfs")
    if lfs.attributes(file, "mode") ~= "file" then return info("That book file is no longer on your device.") end
    if ui and (ui.document or ui.openFile) then
        require("apps/filemanager/filemanagerutil").openFile(ui, file, nil, true)
    else
        require("apps/reader/readerui"):showReader(file)
    end
end

-- ---------------------------------------------------------------- one book
local function multiPick(app, title, names, current, max, cb)
    local on = {}
    for _, n in ipairs(current or {}) do on[n] = true end
    list(title, function(update)
        local items = {}
        items[1] = { text = "Automatic (from the book's tags)", callback = function() cb(nil); toast("Set to automatic") end }
        for _, n in ipairs(names) do
            items[#items + 1] = { text = (on[n] and "✓  " or "     ") .. n, callback = function()
                local count = 0
                for _ in pairs(on) do count = count + 1 end
                if on[n] then on[n] = nil elseif count < max then on[n] = true else return toast("Up to " .. max) end
                local out = {}
                for _, c in ipairs(current or {}) do if on[c] then out[#out + 1] = c end end
                for _, c in ipairs(names) do
                    local dup
                    for _, o in ipairs(out) do if o == c then dup = true end end
                    if on[c] and not dup then out[#out + 1] = c end
                end
                current = out
                cb(#out > 0 and out or nil)
                update()
            end }
        end
        return items
    end, function() app:reload() end)
end

function A.confirmRemove(app, b)
    show(ConfirmBox:new{
        text = "Remove \"" .. b.title .. "\" from your reading history?\n\nIts reading time, status and place in your history will be removed. The book itself stays on your device, and you can undo this under Tools > MoodyShelf > Reading history.",
        ok_text = "Remove",
        ok_callback = function()
            local ok, err = Data.removeFromHistory(b, app.ui)
            if not ok then return info(err) end
            toast("Removed from history")
            app:reload()
        end })
end

function A.book(app, b)
    local d
    local function act(fn) return function() UIManager:close(d); fn(); app:reload() end end
    local function later(fn) return function() UIManager:close(d); fn() end end
    local stars = {}
    for i = 1, 5 do
        stars[i] = { text = (b.rating or 0) >= i and "★" or "☆", callback = act(function() Data.setRating(b, b.rating == i and 0 or i, app.ui) end) }
    end
    local rows = { stars }
    if b.file then rows[#rows + 1] = { { text = "Open book", callback = later(function() app:openBook(b) end) } } end
    rows[#rows + 1] = {
        { text = b.status == "finished" and "✓ Finished" or "Finished", callback = act(function() Data.setStatus(b, "finished", app.ui) end) },
        { text = b.status == "dnf" and "✓ Did not finish" or "Did not finish", callback = act(function() Data.setStatus(b, "dnf", app.ui) end) } }
    local tbr_ok = b.status ~= "finished" and b.status ~= "dnf"
    rows[#rows + 1] = {
        { text = b.tbr and "✓ On TBR" or "Add to TBR", enabled = tbr_ok, callback = act(function() Data.setTBR(b, not b.tbr) end) },
        { text = b.fav and "✓ Favorite" or "Favorite", callback = act(function() Store.setBook(b.key, "fav", not b.fav) end) } }
    rows[#rows + 1] = {
        { text = "Genres…", callback = later(function() multiPick(app, "Genres", Core.GENRE_NAMES, b.genres, 3, function(v) Store.setBook(b.key, "genres", v) end) end) },
        { text = "Moods…", callback = later(function() multiPick(app, "Moods", Core.MOODS, b.moods, 3, function(v) Store.setBook(b.key, "moods", v) end) end) } }
    local view = Store.book(b.key).view or "spine"
    rows[#rows + 1] = { { text = "On my shelf: " .. (view == "cover" and "cover ⇄ spine" or "spine ⇄ cover"), callback = act(function()
        Store.setBook(b.key, "view", view == "cover" and "spine" or "cover")
        Store.set("shelf_style", "custom") end) } }
    if b.status == "finished" then
        rows[#rows + 1] = { { text = "Finished on " .. (b.finished_on or "…"), callback = later(function()
            ask("Date finished", b.finished_on, "2026-12-25", function(v)
                if not v:match("^%d%d%d%d%-%d%d%-%d%d$") then toast("Use the form 2026-12-25"); return false end
                Store.setBook(b.key, "finished_on", v); app:reload()
            end) end) } }
    end
    if b.status ~= "unread" or b.imported then
        rows[#rows + 1] = { { text = "Remove from reading history…", callback = later(function() A.confirmRemove(app, b) end) } }
    end
    local about = b.title .. (b.author ~= "" and "\n" .. table.concat(b.authors, ", ") or "")
    local facts = {}
    if #b.genres > 0 then facts[#facts + 1] = table.concat(b.genres, ", ") end
    if #b.moods > 0 then facts[#facts + 1] = table.concat(b.moods, ", ") end
    if (b.time or 0) >= 60 then facts[#facts + 1] = require("ms_widgets").duration(b.time) .. " read" end
    if #facts > 0 then about = about .. "\n" .. table.concat(facts, "  ·  ") end
    d = ButtonDialog:new{ title = about, title_align = "center", buttons = rows }
    show(d)
end

function A.day(app, day)
    local d
    local rows, y, m = {}, day.date:match("(%d+)-(%d+)")
    for i, e in ipairs(day.books) do
        if i > 8 then break end
        local note = e.finished and "finished" or nil
        if e.secs >= 60 then note = (note and note .. ", " or "") .. require("ms_widgets").duration(e.secs) .. ", " .. e.pages .. (e.pages == 1 and " page" or " pages") end
        rows[i] = { { text = e.book.title .. (note and "  (" .. note .. ")" or ""), callback = function() UIManager:close(d); A.book(app, e.book) end } }
    end
    d = ButtonDialog:new{ title = os.date("%A, %B ", os.time{ year = y, month = m, day = day.n, hour = 12 }) .. day.n, title_align = "center", buttons = rows }
    show(d)
end

function A.confirmClose(app)
    show(ConfirmBox:new{ text = "Exit MoodyShelf?", ok_text = "Yes", cancel_text = "No", ok_callback = function() app:onClose() end })
end

function A.profile(app)
    local s = Data.summary
    local t = { s.profile.title, "", table.concat(s.profile.lines, "\n") }
    local function top(label, l)
        local n = {}
        for i = 1, math.min(3, #l) do n[i] = l[i].name end
        if #n > 0 then t[#t + 1] = label .. ": " .. table.concat(n, ", ") end
    end
    t[#t + 1] = ""
    top("Genres", s.genres); top("Authors", s.authors); top("Reading style", s.moods)
    if s.avg_rating then t[#t + 1] = string.format("Average rating: %.1f stars", s.avg_rating) end
    if s.avg_pages then t[#t + 1] = string.format("Average length: %d pages", s.avg_pages) end
    info(table.concat(t, "\n"))
end

-- Which books are behind each genre.
function A.genres(app)
    local W = require("ms_widgets")
    local page
    -- the book dialog reloads the dashboard; this page has to follow
    local through = setmetatable({
        reload = function() app:reload(); page:update() end,
        refresh = function() app:refresh(); page:update() end,
        openBook = function(_, b) UIManager:close(page); app:openBook(b) end,
    }, { __index = app })
    page = list("Most-read genres", function(update)
        local s = Data.summary
        local rows = { { text = "Showing", mandatory = s.from_reading and "Books you're reading now" or W.PERIOD[s.period], more = true,
            callback = function() app:cyclePeriod(); page.page = 1; update() end } }
        if #s.genres == 0 then
            rows[2] = { text = "No genres here yet. They appear once you finish a book with genre tags.", note = true }
            return rows
        end
        rows[2] = { text = "A book can count for more than one genre. Tap a book to change its genres.", note = true }
        local colors = W.rankColors(Store.theme())
        for i, g in ipairs(s.genres) do
            local books = Core.genreBooks(Data.books, g.name, s.period, s.from_reading)
            rows[#rows + 1] = { head = true, text = g.name, mandatory = #books .. (#books == 1 and " book" or " books"), swatch = colors[i] or colors[5] }
            for _, b in ipairs(books) do
                local sub = table.concat(b.authors or {}, ", ")
                if b.finished_on then
                    local y, m, d = b.finished_on:match("(%d+)-(%d+)-(%d+)")
                    if y then sub = sub .. (sub ~= "" and "  ·  " or "") .. "finished " .. os.date("%b ", os.time{ year = y, month = m, day = d, hour = 12 }) .. tonumber(d) .. ", " .. y end
                end
                rows[#rows + 1] = { cover = b, text = b.title, sub = sub, callback = function() A.book(through, b) end }
            end
        end
        return rows
    end)
end

-- ---------------------------------------------------------------- goals
function A.goals(app)
    local g = Data.summary.goal
    local d
    local function field(label, v) return { description = label, input_type = "number", text = v and tostring(v) or "", hint = "No goal" } end
    d = MultiInputDialog:new{ title = "Reading goals", fields = {
            field("Books this month", g.books), field("Pages this month", g.pages),
            field("Minutes this month", g.minutes), field("Books this year", Data.summary.year_goal) },
        buttons = { {
            { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
            { text = "Save", callback = function()
                local v = {}
                for i, f in ipairs(d.input_fields) do
                    local n = tonumber(f:getText())
                    v[i] = n and n >= 1 and math.floor(n) or nil
                end
                local goals = Store.get("goals", {})
                goals[os.date("%Y-%m")] = { books = v[1], pages = v[2], minutes = v[3] }
                Store.set("goals", goals)
                Store.set("year_goal", v[4])
                UIManager:close(d)
                Data.resummarize()
                app:refresh()
            end } } } }
    UIManager:show(d)
    d:onShowKeyboard()
end

local function spin(title, value, min, max, step, unit, cb)
    show(SpinWidget:new{ title_text = title, value = value, value_min = min, value_max = max, value_step = step, unit = unit, ok_text = "Set",
        callback = function(s) cb(s.value) end })
end
function A.dayGoal(app, done)
    local g = Core.dayGoal(Store.get("day_goals"), os.date("%Y-%m-%d"))
    local function save(unit)
        spin("Daily goal", unit == g.unit and g.n or (unit == "pages" and 20 or 30), 1, unit == "pages" and 500 or 600, unit == "pages" and 1 or 5, unit == "pages" and "pages" or "min", function(n)
            local all = Store.get("day_goals", {})
            -- the days before this one keep the goal they had
            if not next(all) then all["2000-01-01"] = Theme.copy(Core.DEFAULT_DAY_GOAL) end
            all[os.date("%Y-%m-%d")] = { unit = unit, n = n }
            Store.set("day_goals", all)
            Data.resummarize()
            app:refresh()
            if done then done() end
        end)
    end
    choose("Set today's goal in", { { "minutes", "Minutes" }, { "pages", "Pages" } }, g.unit, save)
end

-- ---------------------------------------------------------------- shelf
function A.shelfStyle(app)
    choose("Bookshelf view", { { "covers", "Covers" }, { "spines", "Spines" }, { "random", "Mixed at random" }, { "custom", "My mix (long-press a book to switch it)" } },
        Store.get("shelf_style", "random"), function(v) Store.set("shelf_style", v); app.page = 1; app:refresh() end)
end
function A.shelfSort(app)
    choose("Sort by", { { "recent", "Newest first" }, { "title", "Title" }, { "author", "Author" } },
        Store.get("shelf_sort", "recent"), function(v) Store.set("shelf_sort", v); app.page = 1; app:refresh() end)
end

-- ---------------------------------------------------------------- customize
local function arrange(app, tab, name, done)
    local SortWidget = require("ui/widget/sortwidget")
    local items = {}
    for _, l in ipairs(Store.layout(tab)) do
        local item = { id = l.id, on = l.on }
        item.text = Store.widgetName(l.id)
        item.checked_func = function() return item.on end
        item.callback = function() item.on = not item.on end
        items[#items + 1] = item
    end
    UIManager:show(SortWidget:new{ title = name .. ": tick widgets to show, tap to move", item_table = items, callback = function()
        local size, out = {}, {}
        for _, l in ipairs(Store.layout(tab)) do size[l.id] = l.size end
        for _, it in ipairs(items) do out[#out + 1] = { id = it.id, on = it.on, size = size[it.id] } end
        Store.setLayout(tab, out)
        app:refresh(true)
        done()
    end })
end
local function sizes(app, tab, name)
    list(name .. ": widget sizes", function(update)
        local items = {}
        for i, l in ipairs(Store.layout(tab)) do
            if l.on then
                items[#items + 1] = { text = Store.widgetName(l.id), mandatory = l.size == "half" and "Half width" or "Full width", callback = function()
                    local all = Store.layout(tab)
                    all[i].size = all[i].size == "half" and "full" or "half"
                    Store.setLayout(tab, all)
                    app:refresh()
                    update()
                end }
            end
        end
        return items
    end)
end

local function themes(app)
    list("Themes", function(update)
        local items = {}
        local current = Store.theme().name
        for _, t in ipairs(Theme.builtin) do
            items[#items + 1] = { text = t.name, mandatory = current == t.name and "✓" or nil, callback = function() Store.applyStyle(t); app:refresh(true); update() end }
        end
        for _, e in ipairs(Store.savedThemes()) do
            items[#items + 1] = { text = e.theme.name, mandatory = current == e.theme.name and "✓ Saved" or "Saved", callback = function() Store.setTheme(e.theme); app:refresh(true); update() end }
        end
        items[#items + 1] = { text = "Save my current look as a theme to share…", callback = function()
            ask("Name your theme", current, "Antique Rose", function(name)
                local folder, err = Store.exportTheme(name)
                if not folder then info(err); return false end
                Store.setThemeField("name", name)
                info("Saved to:\n" .. folder .. "\n\nShare that whole folder. Others put it in their own moodyshelf/themes folder. Only share fonts and pictures you're allowed to pass on.")
                update()
            end) end }
        return items
    end)
end

local SWATCHES = { -- six to a row: neutrals, pinks and reds, warm, greens, blues, purples
    "#FFFFFF", "#FFF9F0", "#EADBC4", "#A8A29A", "#4A4340", "#000000",
    "#F9D3DB", "#E67F9B", "#D85F80", "#BE2F5B", "#8E2F48", "#5C1A2E",
    "#F2B8A8", "#E07A5F", "#C8401C", "#A8281C", "#7E1F12", "#4A1C1A",
    "#F6E3A8", "#E0B45C", "#D09A2A", "#B07C14", "#8A5A22", "#4B2E17",
    "#DCE5C4", "#A9B88F", "#6F8A5B", "#4F6345", "#2F4A3C", "#1C2E25",
    "#D3E6EE", "#8FB8C9", "#4C8AA6", "#28536B", "#26384D", "#14202E",
    "#E4DAF2", "#B9A5DE", "#9D86D6", "#7A4FA8", "#5A3E7C", "#1D1B2A" }
-- cb(hex), or cb(nil) for "automatic"
local function pickColor(title, current, auto, cb)
    local page
    local function use(v) return function() UIManager:close(page); cb(v) end end
    page = list(title, function()
        local rows = {}
        rows[1] = { text = "Now", mandatory = current, swatch = current }
        if auto then rows[2] = { text = "Automatic: follow the theme", callback = use(nil) } end
        rows[#rows + 1] = { text = "Type a color code…", more = true, callback = function()
            ask("Color code", current, "#B8566B", function(v)
                if v:match("^%x%x%x%x%x%x$") then v = "#" .. v end
                if not Theme.isHex(v) then toast("Use a code like #B8566B"); return false end
                use(v:upper())()
            end) end }
        for i = 1, #SWATCHES, 6 do
            rows[#rows + 1] = { h = S(66), draw = function(c, x, y, w, h)
                local cw, r = w / 6, S(25)
                for k = 0, 5 do
                    local hex = SWATCHES[i + k]
                    local cx, cy = x + (k + 0.5) * cw, y + h / 2
                    if hex == current then c:rrect(cx - r - S(5), cy - r - S(5), 2 * r + S(10), 2 * r + S(10), r + S(5), c.theme.accent); c:rrect(cx - r - S(2), cy - r - S(2), 2 * r + S(4), 2 * r + S(4), r + S(2), c.theme.card) end
                    c:rrect(cx - r, cy - r, 2 * r, 2 * r, r, hex)
                    c:border(cx - r, cy - r, 2 * r, 2 * r, S(1), r, Theme.mix(c.theme.text, c.theme.card, 0.5))
                    c:zone(cx - cw / 2, y, cw, h, use(hex))
                end
            end }
        end
        return rows
    end)
end

local COLOR_GROUPS = {
    { "Buttons", { { "btn", "Button color", true }, { "btn_text", "Text on buttons", true } } },
    { "Font", { { "text", "Main text" }, { "muted", "Quiet text" }, { "heading", "Headings", true } } },
    { "Menu", { { "menu", "Menu background", true }, { "menu_text", "Menu text and icons", true } } },
    { "Widgets", { { "card", "Widget background" }, { "border", "Borders" }, { "bg", "Page background" },
        { "accent", "Main color" }, { "accent2", "Second color" }, { "accent3", "Third color" } } },
    { "Rewards", { { "earned", "A day you read" }, { "gold", "Goal met" } } },
}
local function colors(app)
    list("Colors", function(update)
        local t, items = Store.theme(), {}
        for _, g in ipairs(COLOR_GROUPS) do
            items[#items + 1] = { text = g[1], head = true }
            for _, f in ipairs(g[2]) do
                local now = t[f[1]] or Theme.resolve(t, f[1])
                items[#items + 1] = { text = f[2], swatch = now, mandatory = f[3] and not t[f[1]] and "Automatic" or now, callback = function()
                    pickColor(f[2], now, f[3], function(v) Store.setThemeField(f[1], v); app:refresh(); update() end) end }
            end
        end
        items[#items + 1] = { text = "Book spines", head = true }
        for i, hex in ipairs(t.spines) do
            items[#items + 1] = { text = "Spine " .. i, mandatory = hex, swatch = hex, callback = function()
                pickColor("Spine " .. i, hex, false, function(v)
                    local th = Store.theme(); th.spines[i] = v; Store.setTheme(th); app:refresh(); update() end) end }
        end
        local own = Theme.byStyle(t.style)
        if own then
            items[#items + 1] = { text = "Start over", head = true }
            items[#items + 1] = { text = "Use " .. own.name .. "'s own colors again", callback = function()
                show(ConfirmBox:new{ text = "Put all colors back to " .. own.name .. "'s own?", ok_text = "Yes", cancel_text = "No", ok_callback = function()
                    local th = Store.theme()
                    for _, f in ipairs(Theme.FIELDS) do th[f[1]] = own[f[1]] end
                    for _, k in ipairs(Theme.OPTIONAL) do th[k] = nil end
                    th.spines = Theme.copy(own.spines)
                    Store.setTheme(th); app:refresh(); update()
                end }) end }
        end
        return items
    end)
end

local function pickFont(app, field, title, update)
    local is_title = field == "title_font"
    list(title, function(again)
        local t = Store.theme()
        local now = t[field]
        local function use(v) return function() Store.setThemeField(field, v); app:refresh(true); again(); update() end end
        local function mark(v) return now == v and "✓" or nil end
        local own = is_title and t.style_title or not is_title and t.style_font or nil
        local items = {
            { text = "This theme's font" .. (own and ": " .. Theme.FONTS[own].name or ""), mandatory = mark(nil), callback = use(nil) },
            { text = "KOReader's own font", mandatory = mark("ui"), callback = use("ui") },
            { text = "Choose from all my fonts…", mandatory = now and now:find("^/") and "✓" or nil, callback = function()
                local FontChooser = require("ui/widget/fontchooser")
                UIManager:show(FontChooser:new{ title = title, font_file = now and now:find("^/") and now or nil, callback = function(file) use(file)() end })
            end } }
        local names = {}
        for file, f in pairs(Theme.FONTS) do names[#names + 1] = { file, f.name } end
        table.sort(names, function(x, y) return x[2] < y[2] end)
        for _, n in ipairs(names) do items[#items + 1] = { text = n[2], mandatory = mark("bundled:" .. n[1]), callback = use("bundled:" .. n[1]) } end
        return items
    end)
end
local function base(path) return path and path:gsub(".*/", ""):gsub("%.%w+$", "") or "Default" end

local function look(app)
    list("Fonts, wallpaper, symbols and widget look", function(update)
        local t = Store.theme()
        local function set(k) return function(v) Store.setThemeField(k, v); app:refresh(true); update() end end
        local function opts(names) local o = {}; for _, n in ipairs(names) do o[#o + 1] = { n, n:sub(1, 1):upper() .. n:sub(2) } end; return o end
        return {
            { text = "Title font", mandatory = Theme.fontName(t, true), callback = function() pickFont(app, "title_font", "Title font", update) end },
            { text = "Text font", mandatory = Theme.fontName(t, false), callback = function() pickFont(app, "font", "Text font", update) end },
            { text = "Text size", mandatory = t.font_scale .. "%", callback = function() spin("Text size", t.font_scale, 70, 150, 5, "%", set("font_scale")) end },
            { text = "Reset fonts", callback = function() local th = Store.theme(); th.font, th.title_font, th.font_scale = nil, nil, 100; Store.setTheme(th); app:refresh(true); update() end },
            { text = "Wallpaper", mandatory = t.wallpaper == "none" and "None" or t.wallpaper and base(t.wallpaper) or t.style_wall and "This theme's" or "None", callback = function()
                choose("Wallpaper", { { "style", "This theme's wallpaper" }, { "pick", "Choose my own picture" }, { "none", "None" } }, not t.wallpaper and "style" or t.wallpaper, function(v)
                    if v == "pick" then pickFile("Long-press a picture to use it", { png = 1, jpg = 1, jpeg = 1, webp = 1 }, set("wallpaper"))
                    elseif v == "style" then set("wallpaper")(nil) else set("wallpaper")("none") end
                end) end },
            { text = "Fade the wallpaper", mandatory = t.wallpaper_fade .. "%", callback = function() spin("Fade", t.wallpaper_fade, 0, 90, 10, "%", set("wallpaper_fade")) end },
            { text = "Symbol", mandatory = t.emblem, callback = function()
                local o = {}
                for _, e in ipairs(Emblem.LIST) do o[#o + 1] = { e[1], e[2] } end
                choose("Symbol for spines and rewards", o, t.emblem, set("emblem")) end },
            { text = "Mascot", mandatory = t.mascot, callback = function()
                local o = {}
                for _, e in ipairs(Emblem.LIST) do o[#o + 1] = { e[1], e[2] } end
                choose("Mascot for the clock, bars and prizes", o, t.mascot, set("mascot")) end },
            { text = "Progress bars", mandatory = ({ style = "This theme's", ribbon = "Symbol on a bar", symbols = "Row of symbols", plain = "Plain bar" })[t.bar], callback = function()
                choose("Progress bars", { { "style", "This theme's own" }, { "ribbon", "Symbol on a bar" }, { "symbols", "Row of symbols" }, { "plain", "Plain bar" } }, t.bar, set("bar")) end },
            { text = "Widget background", mandatory = t.card_style, callback = function() choose("Widget background", { { "filled", "Filled" }, { "outline", "Outline only" }, { "clear", "None" } }, t.card_style, set("card_style")) end },
            { text = "Widget border", mandatory = t.frame, callback = function() choose("Widget border", opts(Theme.FRAMES), t.frame, set("frame")) end },
            { text = "Rounded corners", mandatory = tostring(t.radius), callback = function() spin("Rounded corners", t.radius, 0, 40, 2, nil, set("radius")) end },
            { text = "Header pattern", mandatory = t.pattern, callback = function() choose("Header pattern", opts(Theme.PATTERNS), t.pattern, set("pattern")) end },
        }
    end)
end

-- ---------------------------------------------------------------- history tools
local function cleanup(app)
    local minutes = Store.get("accident_minutes", 5)
    local picked = {}
    list("Opened by accident?", function(update)
        local books = Data.accidental(minutes)
        local n = 0
        for _, b in ipairs(books) do if picked[b.key] then n = n + 1 end end
        local items = {
            { text = "Show books read for less than", mandatory = minutes .. " min", callback = function()
                spin("Read for less than", minutes, 1, 60, 1, "min", function(v) minutes = v; Store.set("accident_minutes", v); update() end) end },
            { text = "Remove the " .. n .. " ticked from my history", dim = n == 0, callback = function()
                if n == 0 then return toast("Tick a book first") end
                show(ConfirmBox:new{ text = "Remove " .. n .. (n == 1 and " book" or " books") .. " from your reading history?\n\nThe files stay on your device, and you can undo this under Reading history.",
                    ok_text = "Remove", ok_callback = function()
                        local failed
                        for _, b in ipairs(books) do
                            if picked[b.key] then
                                local ok, err = Data.removeFromHistory(b, app.ui)
                                if ok then picked[b.key] = nil else failed = err end
                            end
                        end
                        app:reload(); update()
                        if failed then info(failed) else toast("Removed") end
                    end })
            end } }
        for _, b in ipairs(books) do
            items[#items + 1] = { text = (picked[b.key] and "☑  " or "☐  ") .. b.title, mandatory = require("ms_widgets").duration(b.time or 0),
                callback = function() picked[b.key] = not picked[b.key] or nil; update() end }
        end
        if #books == 0 then items[#items + 1] = { text = "Nothing to clean up.", dim = true, callback = function() end } end
        return items
    end)
end
local function removed(app)
    list("Removed books", function(update)
        local items = {}
        for _, e in ipairs(Data.removedBooks()) do
            items[#items + 1] = { text = e.title, mandatory = os.date("%b %d", e.at), callback = function()
                show(ConfirmBox:new{ text = "Put \"" .. e.title .. "\" back in your reading history?", ok_text = "Put back", ok_callback = function()
                    if Data.restore(e.key) then toast("Restored") else info("That could not be restored. Please try again.") end
                    app:reload(); update()
                end }) end }
        end
        if #items == 0 then items[1] = { text = "Nothing has been removed.", callback = function() end } end
        return items
    end)
end

local function importHistory(app)
    pickFile("Long-press your Goodreads or StoryGraph .csv", { csv = 1 }, function(path)
        local n, new = Data.importFile(path)
        if not n then return info(new) end
        app:reload()
        info("Imported " .. n .. " books (" .. new .. " new).")
    end)
end
local function addManual(app)
    local d
    d = MultiInputDialog:new{ title = "Add a book you read elsewhere", fields = { { description = "Title", text = "" }, { description = "Author", text = "" } },
        buttons = { { { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
            { text = "Add", callback = function()
                local f = d:getFields()
                local title = Core.trim(f[1])
                if title == "" then return toast("Please add a title") end
                local key = Data.addManual(title, Core.trim(f[2]))
                UIManager:close(d)
                app:reload()
                for _, b in ipairs(Data.books) do if b.key == key then return A.book(app, b) end end
            end } } } }
    UIManager:show(d)
    d:onShowKeyboard()
end

-- KOReader's Cover Browser reads tags and covers from unopened books in the background.
function A.scan(app)
    local bim = Data.bookInfoManager()
    if not bim then return info("Turn on KOReader's \"Cover browser\" plugin first (Tools > More tools > Plugin management), then restart. MoodyShelf uses it to read covers, genres and blurbs of books you haven't opened.") end
    local files = {}
    for _, f in ipairs(Data.pending) do files[#files + 1] = { filepath = f, cover_specs = { max_cover_w = math.floor(Screen:getWidth() / 3), max_cover_h = math.floor(Screen:getHeight() / 3) } } end
    if #files == 0 then return info("All of your books have been scanned.") end
    if bim:isExtractingInBackground() then return info("A scan is already running.") end
    if not bim:extractInBackground(files) then return info("The scan could not start. Please try again.") end
    info("Reading details from " .. #files .. " books. This can take a while for a big library. You can keep using MoodyShelf, but please keep your device awake.")
    local function check()
        if bim:isExtractingInBackground() then return UIManager:scheduleIn(5, check) end
        Data.dirty = true
        local Dash = require("ms_screen")
        local open = Dash.instance or require("ms_home").active()
        if open then open:reload(); toast("Library scan finished") end
    end
    UIManager:scheduleIn(5, check)
end

-- ---------------------------------------------------------------- the menu
-- Each section is { text, items = function(update) }, used by KOReader's menu.
local function sections(app)
    local function toggle(k, d, update) return function() Store.set(k, not Store.get(k, d)); app:reload(); update() end end
    local function yes(k, d) return Store.get(k, d) and "on" or "off" end
    local function dayGoalText()
        local g = Core.dayGoal(Store.get("day_goals"), os.date("%Y-%m-%d"))
        return g.n .. (g.unit == "pages" and " pages" or " min")
    end
    return {
        { text = "Theme", about = Store.theme().name, items = function(update) local items = {
            { text = "Choose a theme", mandatory = Store.theme().name, callback = function() themes(app) end },
            { text = "Colors", callback = function() colors(app) end },
            { text = "Arrow at the top that opens the menu", mandatory = yes("menu_arrow", true), callback = function()
                Store.set("menu_arrow", not Store.get("menu_arrow", true)); app:refresh(); update()
                if not Store.get("menu_arrow", true) then toast("Swipe down from the top edge to open the menu") end end },
            { text = "Color KOReader's menu to match", mandatory = yes("menu_match", true), callback = function() Store.set("menu_match", not Store.get("menu_match", true)); update(); UIManager:setDirty("all", "ui") end },
            { text = "Fonts, wallpaper, symbols and widget look", callback = function() look(app) end },
        }
        local Scene = require("ms_scene")
        if Scene.has(Store.theme()) then
            table.insert(items, 2, { text = "Pages look like", mandatory = Scene.wanted() and "The theme's art" or "Simple cards", callback = function()
                choose("Pages look like", { { true, "The theme's own art" }, { false, "Simple cards" } }, Scene.wanted(), function(v)
                    Scene.broken, require("ms_tabs").broken = nil, nil
                    Store.set("home_scene", v); app.page = 1; app:refresh(true); update() end) end })
            table.insert(items, 3, { text = "When I meet my daily goal, say", mandatory = Scene.line() or "Nothing", callback = function()
                local o = {}
                for _, l in ipairs(Scene.lines()) do o[#o + 1] = { l, l } end
                o[#o + 1] = { "own", "Write my own…" }; o[#o + 1] = { "", "Nothing: keep showing the title" }
                local function set(v) Scene.setLine(v); app:refresh(); update() end
                choose("When I meet my daily goal, say", o, Scene.line() or "", function(v)
                    if v ~= "own" then return set(v) end
                    ask("Your own words", Scene.line() or "", Scene.lines()[1], function(s) if s == "" then return false end; set(s:sub(1, 60)) end)
                end) end })
        end
        local Bridge = require("ms_simpleui")
        if Bridge.available() then
            local Home = require("ms_home")
            items[#items + 1] = { text = "MoodyShelf is Simple UI's home screen", mandatory = yes("sui_home", true), callback = function()
                local on = not Store.get("sui_home", true)
                Store.set("sui_home", on)
                if on then Home.place() else Home.remove() end
                info(on and "MoodyShelf is your home screen. Your other pages are hidden, not deleted." or "Your earlier Simple UI home screen is back.")
                update()
            end }
            items[#items + 1] = { text = "Dress Simple UI in my theme", mandatory = yes("sui_match", true), callback = function()
                local on = not Store.get("sui_match", true)
                Store.set("sui_match", on)
                if on then Bridge.sync() else Bridge.restore(); info("Simple UI has its own look back. Restart KOReader if its font hasn't changed yet.") end
                update()
            end }
        end
        return items end },
        { text = "Widgets", items = function(update)
            local items = {}
            for _, tab in ipairs(Store.TABS) do if tab[1] ~= "shelf" then
                items[#items + 1] = { text = tab[2] .. ": choose and arrange", callback = function() app:peek(tab[1]); arrange(app, tab[1], tab[2], update) end }
                items[#items + 1] = { text = tab[2] .. ": widget sizes", callback = function() app:peek(tab[1]); sizes(app, tab[1], tab[2]) end }
            end end
            items[#items + 1] = { text = "Next read suggestions", mandatory = tostring(Store.get("next_count", 1)), callback = function()
                spin("Books to suggest", Store.get("next_count", 1), 1, 3, 1, nil, function(v) Store.set("next_count", v); app:refresh(); update() end) end }
            items[#items + 1] = { text = "Put every widget back where it was", callback = function()
                show(ConfirmBox:new{ text = "Go back to the original widgets on every tab?", ok_text = "Reset", ok_callback = function()
                    for _, tab in ipairs(Store.TABS) do Store.set("layout_" .. tab[1], nil) end
                    app:refresh(true) end }) end }
            return items
        end },
        { text = "Goals and rewards", items = function(update) return {
            { text = "Daily goal", mandatory = dayGoalText(), callback = function() Data.ensure(); A.dayGoal(app, update) end },
            { text = "Monthly and yearly goals", callback = function() Data.ensure(); A.goals(app) end },
            { text = "Days to read for the weekly prize", mandatory = tostring(Store.get("week_need", 5)), callback = function()
                spin("Days a week", Store.get("week_need", 5), 1, 7, 1, nil, function(v) Store.set("week_need", v); app:reload(); update() end) end },
            { text = "Week starts on", mandatory = Store.get("week_start", 2) == 2 and "Monday" or "Sunday", callback = function()
                Store.set("week_start", Store.get("week_start", 2) == 2 and 1 or 2); app:reload(); update() end },
            { text = "Favorites start at", mandatory = Store.get("favorite_stars", 5) .. " stars", callback = function()
                spin("Favorites start at", Store.get("favorite_stars", 5), 3, 5, 1, "stars", function(v) Store.set("favorite_stars", v); app:reload(); update() end) end },
        } end },
        { text = "Bookshelf", items = function(update) return {
            { text = "View", callback = function() A.shelfStyle(app) end },
            { text = "Sort by", callback = function() A.shelfSort(app) end },
            { text = "Fit each tab on one screen", mandatory = yes("one_screen", true), callback = function() Store.set("one_screen", not Store.get("one_screen", true)); app:refresh(); update() end },
            { text = "Shelves per page", mandatory = tostring(Store.get("shelf_rows", 3)), callback = function()
                spin("Shelves per page", Store.get("shelf_rows", 3), 2, 5, 1, nil, function(v) Store.set("shelf_rows", v); app:refresh(); update() end) end },
        } end },
        { text = "Reading history", items = function(update) return {
            { text = "Keep a finished book on Home until the next one", mandatory = yes("keep_finished", true), callback = function() Store.set("keep_finished", not Store.get("keep_finished", true)); app:refresh(); update() end },
            { text = "Opened by accident? Clean up", callback = function() cleanup(app) end },
            { text = "Removed books (undo)", callback = function() removed(app) end },
            { text = "Import from Goodreads or StoryGraph", callback = function() importHistory(app) end },
            { text = "Add a book I read elsewhere", callback = function() addManual(app) end },
            { text = "Count imported and added books", mandatory = yes("use_imports", true), callback = toggle("use_imports", true, update) },
            { text = "Treat \"On hold\" as did not finish", mandatory = yes("hold_is_dnf", true), callback = toggle("hold_is_dnf", true, update) },
        } end },
        { text = "Library", items = function(update) return {
            { text = "Scan for genres and covers", mandatory = Data.pending and #Data.pending > 0 and #Data.pending .. " new" or nil, callback = function() Data.ensure(); A.scan(app) end },
            { text = "Library folder", mandatory = base(Data.libraryDir()), callback = function()
                local PathChooser = require("ui/widget/pathchooser")
                UIManager:show(PathChooser:new{ select_file = false, path = Data.libraryDir(), onConfirm = function(p) Store.set("library_dir", p); app:reload(); update() end }) end },
            { text = "Swipe the right edge to refresh in menus", mandatory = yes("edge_swipe", true), callback = function() Store.set("edge_swipe", not Store.get("edge_swipe", true)); update() end },
            { text = "Open MoodyShelf when KOReader starts", mandatory = yes("open_on_start", false), callback = function() Store.set("open_on_start", not Store.get("open_on_start", false)); update() end },
        } end },
    }
end
A.sections = sections

-- The same options as a page of their own: long-press the dashboard.
function A.settings(app)
    list("Settings", function()
        local rows = {}
        for n, sec in ipairs(sections(app)) do
            rows[n] = { text = sec.text, mandatory = sec.about, more = true, callback = function()
                list(sec.text, function(update) return sections(app)[n].items(update) end)
            end }
        end
        rows[#rows + 1] = { text = "The same options are in KOReader's menu, under Tools > MoodyShelf.", note = true }
        return rows
    end)
end

-- And inside Simple UI's own settings window.
function A.windowMenu(app, refresh)
    local out = {}
    for n, sec in ipairs(sections(app)) do
        out[n] = { text = sec.text, value_func = function() return sections(app)[n].about end, sub_item_table_func = function()
            local sub = {}
            for i, it in ipairs(sections(app)[n].items(refresh)) do
                local function now() return sections(app)[n].items(refresh)[i] or it end
                local row = { text_func = function() return now().text end, keep_menu_open = true, callback = function()
                    now().callback()
                    -- a page of ours may have opened: show its changes here once it closes
                    local top = UIManager:getTopmostVisibleWidget()
                    if top and top.name == Page.name and not top.told then
                        local closed = top.on_close
                        top.told = true
                        top.on_close = function() if closed then closed() end refresh() end
                    end
                end }
                if it.mandatory == "on" or it.mandatory == "off" then row.checked_func = function() return now().mandatory == "on" end
                else row.value_func = function() return now().mandatory end end
                sub[i] = row
            end
            return sub
        end }
    end
    return out
end

-- Items for KOReader's Tools menu. getApp() gives the open dashboard, or a stand-in.
function A.touchMenu(getApp, openDash, closeDash)
    local out = { { text_func = function() return getApp().is_open and "Close MoodyShelf" or "Open MoodyShelf" end,
        callback = function(tm)
            if tm and tm.closeMenu then tm:closeMenu() end
            if getApp().is_open then closeDash() else openDash() end
        end, separator = true } }
    local function none() end
    for n, sec in ipairs(sections(getApp())) do
        out[#out + 1] = { text = sec.text, sub_item_table_func = function()
            local sub = {}
            for i in ipairs(sections(getApp())[n].items(none)) do
                sub[i] = { keep_menu_open = true,
                    text_func = function()
                        local it = sections(getApp())[n].items(none)[i]
                        return it.mandatory and it.text .. ": " .. it.mandatory or it.text
                    end,
                    callback = function(tm)
                        local function update() if tm and tm.updateItems then pcall(tm.updateItems, tm) end end
                        sections(getApp())[n].items(update)[i].callback()
                    end }
            end
            return sub
        end }
    end
    return out
end

return A
