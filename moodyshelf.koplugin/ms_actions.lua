--[[ Dialogs and settings. "app" is the dashboard. ]]
local MultiInputDialog = require("ui/widget/multiinputdialog")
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
local Popup = require("ms_popup")
local Covers = require("ms_covers")

local info, toast, choose = Popup.info, Popup.note, Popup.choose

-- build(update) returns the rows; update() draws them again after a change.
local function list(title, build, on_close)
    local page
    local function update() page:update() end
    page = Page:new{ title = title, rows = function() return build(update) end, on_close = on_close }
    UIManager:show(page)
    return page
end
local function ask(title, text, hint, cb, desc)
    local d
    d = Popup.input{ title = title, input = text or "", input_hint = hint, description = desc, buttons = { {
        { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
        { text = "Save", is_enter_default = true, callback = function()
            local v = d:getInputText()
            if cb(Core.trim(v)) ~= false then UIManager:close(d) end
        end } } } }
    UIManager:show(d)
    d:onShowKeyboard()
end
local function pickFile(title, exts, cb) A.pickPath{ title = title, files = exts, cb = cb } end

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
    Popup.ask({
        text = "Remove \"" .. b.title .. "\" from your reading history?\n\nIts reading time, status and place in your history will be removed. The book itself stays on your device, and you can undo this under Tools > MoodyShelf > Reading history.",
        ok_text = "Remove",
        ok_callback = function()
            local ok, err = Data.removeFromHistory(b, app.ui)
            if not ok then return info(err) end
            toast("Removed from history")
            app:reload()
        end })
end

function A.setSeries(app, b)
    local d
    local function save(name, n)
        if b.file and name ~= "" then -- in the book's details, where all of KOReader sees it
            require("ms_files").edit(b, { series = name or false, series_index = n or false })
            for _, k in ipairs({ "series", "series_n" }) do Store.setBook(b.key, k, nil) end
        else Store.setBook(b.key, "series", name); Store.setBook(b.key, "series_n", n) end
        UIManager:close(d); app:reload()
    end
    d = Popup.input({ title = "Series of \"" .. b.title .. "\"", fields = {
            { description = "Series name (empty: not part of a series)", text = b.series or "" },
            { description = "Number in the series", text = b.series_n and tostring(b.series_n) or "", input_type = "number" } },
        buttons = { {
            { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
            { text = "Automatic", callback = function() save(nil, nil) end },
            { text = "Save", callback = function()
                local f = d:getFields()
                local name = Core.trim(f[1] or "")
                save(name, name ~= "" and tonumber(f[2]) or nil)
            end } } } }, MultiInputDialog)
    UIManager:show(d)
    d:onShowKeyboard()
end

-- One series: what is read, what comes next, what isn't here.
function A.series(app, key)
    local page
    local through = setmetatable({
        reload = function() app:reload(); page:update() end,
        refresh = function() app:refresh(); page:update() end,
        openBook = function(_, b) UIManager:close(page); app:openBook(b) end,
        root = app.root or app, close_page = function() UIManager:close(page) end,
    }, { __index = app })
    local function find() for _, s in ipairs(Data.series()) do if s.key == key then return s end end end
    local s = find()
    if not s then return end
    page = list(s.name, function()
        local s = find()
        if not s then return { { text = "No books in this series any more.", note = true } } end
        local rows = { { head = true, text = s.author or s.name, mandatory = require("ms_shelf").seriesNote(s) } }
        if s.next then rows[#rows + 1] = { text = "Next up: " .. s.next.title, note = true }
        elseif s.read == #s.books and #s.missing == 0 then rows[#rows + 1] = { text = "You've read every book you have in this series.", note = true } end
        if #s.missing > 0 and #s.missing <= 12 then
            rows[#rows + 1] = { text = "Not in your library: book" .. (#s.missing > 1 and "s " or " ") .. table.concat(s.missing, ", "), note = true }
        end
        for _, b in ipairs(s.books) do
            local sub = b.series_n and { "Book " .. b.series_n } or {}
            if b.status == "finished" then
                local y, m, d = (b.finished_on or ""):match("(%d+)-(%d+)-(%d+)")
                sub[#sub + 1] = y and "finished " .. os.date("%b ", os.time{ year = y, month = m, day = d, hour = 12 }) .. tonumber(d) .. ", " .. y or "finished"
            elseif b.status == "reading" then sub[#sub + 1] = b.percent and math.floor(b.percent * 100 + 0.5) .. "% read" or "reading"
            else sub[#sub + 1] = b.status == "dnf" and "did not finish" or b.tbr and "on your TBR" or "not read yet" end
            rows[#rows + 1] = { cover = b, text = b.title, sub = table.concat(sub, "  ·  "), callback = function() A.book(through, b) end }
        end
        return rows
    end)
end

function A.search(app)
    local d
    local function go(q) UIManager:close(d); app:search(q) end
    d = Popup.input{ title = "Search my library", input = app.query or "", input_hint = "Title, author, series or genre", buttons = { {
        { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
        { text = "Search", is_enter_default = true, callback = function() go(Core.trim(d:getInputText())) end } } } }
    UIManager:show(d)
    d:onShowKeyboard()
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
    d = Popup.menu{ title = os.date("%A, %B ", os.time{ year = y, month = m, day = day.n, hour = 12 }) .. day.n, buttons = rows }
end

function A.confirmClose(app)
    Popup.ask({ text = "Exit MoodyShelf?", ok_text = "Yes", cancel_text = "No", ok_callback = function() app:onClose() end })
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
        root = app.root or app, close_page = function() UIManager:close(page) end,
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
    d = Popup.input({ title = "Reading goals", fields = {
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
            end } } } }, MultiInputDialog)
    UIManager:show(d)
    d:onShowKeyboard()
end

local spin = Popup.number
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
    choose("Bookshelf view", { { "covers", "Covers" }, { "spines", "Spines" }, { "random", "Mixed at random" }, { "flat", "Piles of books lying flat" }, { "custom", "My mix (long-press a book to choose)" } },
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
        local size, out, was = {}, {}, {}
        for _, l in ipairs(Store.layout(tab)) do size[l.id] = l.size; was[l.id] = l.on end
        for _, it in ipairs(items) do out[#out + 1] = { id = it.id, on = it.on, size = size[it.id] } end
        Store.setLayout(tab, out)
        app:refresh(true)
        done()
        -- a theme's own Home has room for a few widgets; the others are on its next page
        local Scene = require("ms_scene")
        if tab ~= "home" or not Scene.on(app) then return end
        local new = {}
        for _, it in ipairs(items) do if it.on and not was[it.id] and not Scene.TELLS[it.id] then new[#new + 1] = it.text end end
        if #new == 0 then return end
        info(table.concat(new, ", ") .. (#new == 1 and " is" or " are") .. " on the next page of Home. Swipe left there, or tap the little arrow at the top right.")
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

function A.swapInk(app) Store.setTheme(Theme.swapped(Store.theme())); app:refresh(true) end
-- Downloads a theme, then does what was asked for.
function A.getTheme(style, after)
    local Packs = require("ms_packs")
    local name = Theme.byStyle(style).name
    local function go()
        local wait = Popup.wait("Getting " .. name .. "…")
        UIManager:forceRePaint()
        UIManager:nextTick(function()
            local fine, ok, why = pcall(Packs.fetch, style)
            UIManager:close(wait)
            if not fine then require("logger").warn("MoodyShelf: theme:", ok); ok, why = nil, "Something went wrong with the download. Please try again." end
            if not ok then return info(why) end
            pcall(function() require("ms_art").free() end)
            pcall(function() require("ms_deco").free() end)
            after()
            toast(name .. " is on your device")
        end)
    end
    if Packs.byHand(style) then go() else require("ui/network/manager"):runWhenOnline(go) end
end
-- The theme that was in use became a download. Asked once.
function A.offerTheme(app)
    local Packs = require("ms_packs")
    local now = Store.theme().style
    local style = Store.awayStyle() or Packs.old(now) and now
    if not style or Store.get("pack_asked") == style then return false end
    Store.set("pack_asked", style)
    local name = Theme.byStyle(style).name
    if Packs.has(style) then
        Popup.ask({ text = name .. " has new pictures, for the panel, the shelves and the pages of your books.\n\nGet them now? It's " .. Packs.sizeText(style) .. ", and everything you set stays.",
            ok_text = "Update", cancel_text = "Not now", ok_callback = function() A.getTheme(style, function() app:refresh(true) end) end })
        return true
    end
    Popup.ask({ text = name .. " is now a theme you download.\n\nGet it back now? It's " .. require("ms_packs").sizeText(style) .. ", and everything you set stays. You can also do it later under Tools > MoodyShelf > Theme > Choose a theme.",
        ok_text = "Download", cancel_text = "Not now",
        ok_callback = function() A.getTheme(style, function() if Store.on_theme then Store.on_theme() end app:refresh(true) end) end })
    return true
end
local function themes(app)
    local Packs = require("ms_packs")
    list("Themes", function(update)
        local items = {}
        local current = Store.theme().name
        local now = Store.theme()
        for _, t in ipairs(Theme.builtin) do if Packs.has(t.style) then
            -- a theme that comes in color and in ink has a line for each
            local pair = t.of or t.ink
            local mine = pair and now.style == t.style or not pair and current == t.name
            items[#items + 1] = { text = t.name .. (t.ink and ", in color" or t.of and ", in black and white" or ""), mandatory = mine and "✓" or nil, callback = function()
                if pair and now.style == pair then Store.setTheme(Theme.swapped(Store.theme())) elseif not mine then Store.applyStyle(t) end
                app:refresh(true); update()
            end }
        end end
        for _, e in ipairs(Store.savedThemes()) do
            items[#items + 1] = { text = e.theme.name, mandatory = current == e.theme.name and "✓ Saved" or "Saved", callback = function()
                local function use() Store.setTheme(e.theme); app:refresh(true); update() end
                if Packs.has(e.theme.style) then use() else A.getTheme(e.theme.style, use) end
            end }
        end
        items[#items + 1] = { text = "Save my current look as a theme to share…", callback = function()
            ask("Name your theme", current, "Antique Rose", function(name)
                local folder, err = Store.exportTheme(name)
                if not folder then info(err); return false end
                Store.setThemeField("name", name)
                info("Saved to:\n" .. folder .. "\n\nShare that whole folder. Others put it in their own moodyshelf/themes folder. Only share fonts and pictures you're allowed to pass on.")
                update()
            end) end }
        local more, mine = {}, {}
        for _, t in ipairs(Theme.builtin) do if Packs.LIST[t.style] then
            if Packs.downloaded(t.style) then mine[#mine + 1] = { t.style, t.name } end
            if not Packs.has(t.style) or Packs.old(t.style) then
                more[#more + 1] = { text = t.name, mandatory = (Packs.has(t.style) and "Update, " or "Download, ") .. Packs.sizeText(t.style), callback = function()
                    A.getTheme(t.style, function()
                        local style = Store.theme().style
                        if style ~= t.style then Store.applyStyle(t) end
                        app:refresh(true); update()
                    end)
                end }
            end
        end end
        if #more > 0 then
            items[#items + 1] = { head = true, text = "More themes to download" }
            for _, r in ipairs(more) do items[#items + 1] = r end
        end
        if #mine > 0 then
            items[#items + 1] = { text = "Remove a downloaded theme…", callback = function()
                choose("Which one? You can download it again any time.", mine, nil, function(style)
                    if Store.theme().style == style then Store.applyStyle(Theme.byStyle(Packs.LIST[style].like)) end
                    Packs.remove(style)
                    app:refresh(true); update()
                    toast(Theme.byStyle(style).name .. " was removed")
                end)
            end }
        end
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
                Popup.ask({ text = "Put all colors back to " .. own.name .. "'s own?", ok_text = "Yes", cancel_text = "No", ok_callback = function()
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

-- own: { get, set } for a font that is kept outside the theme.
local function pickFont(app, field, title, update, own_place)
    local is_title = field == "title_font"
    list(title, function(again)
        local t = Store.theme()
        local now
        if own_place then now = own_place.get() else now = t[field] end
        local function use(v) return function()
            if own_place then own_place.set(v) else Store.setThemeField(field, v); app:refresh(true) end
            again(); update()
        end end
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
                Popup.ask({ text = "Remove " .. n .. (n == 1 and " book" or " books") .. " from your reading history?\n\nThe files stay on your device, and you can undo this under Reading history.",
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
                Popup.ask({ text = "Put \"" .. e.title .. "\" back in your reading history?", ok_text = "Put back", ok_callback = function()
                    if Data.restore(e.key) then toast("Restored") else info("That could not be restored. Please try again.") end
                    app:reload(); update()
                end }) end }
        end
        if #items == 0 then items[1] = { text = "Nothing has been removed.", callback = function() end } end
        return items
    end)
end

local function importHistory(app)
    pickFile("Choose your Goodreads or StoryGraph .csv", { csv = 1 }, function(path)
        local n, new = Data.importFile(path)
        if not n then return info(new) end
        app:reload()
        info("Imported " .. n .. " books (" .. new .. " new).")
    end)
end
local function addManual(app)
    local d
    d = Popup.input({ title = "Add a book you read elsewhere", fields = { { description = "Title", text = "" }, { description = "Author", text = "" } },
        buttons = { { { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
            { text = "Add", callback = function()
                local f = d:getFields()
                local title = Core.trim(f[1])
                if title == "" then return toast("Please add a title") end
                local key = Data.addManual(title, Core.trim(f[2]))
                UIManager:close(d)
                app:reload()
                for _, b in ipairs(Data.books) do if b.key == key then return A.book(app, b) end end
            end } } } }, MultiInputDialog)
    UIManager:show(d)
    d:onShowKeyboard()
end

-- Shows what was read, once nothing of ours lies on top of the page.
local function showNew(tries)
    Data.dirty = true
    local Dash = require("ms_screen")
    local open = Dash.instance or require("ms_home").active()
    if not open then return end
    local top = UIManager:getTopmostVisibleWidget()
    if Dash.instance and top ~= open or not Dash.instance and #UIManager._window_stack > 2 then
        if (tries or 0) < 200 then UIManager:scheduleIn(3, function() showNew((tries or 0) + 1) end) end
        return
    end
    open:reload()
    if open ~= Dash.instance then open:refresh() end
end
local NEED = "Turn on KOReader's \"Cover browser\" plugin first (Tools > More tools > Plugin management), then restart. MoodyShelf uses it to read covers, genres and blurbs of books you haven't opened."
local function scan(files, words)
    if Covers.busy() then return info("A scan is already running.") end
    local started = Covers.run(files, function(ok)
        showNew()
        if not ok then return end -- a book was opened: the rest is read the next time
        Store.set("scan_done", true)
        local n = #Data.coverless()
        toast(n > 0 and "Scan finished. " .. n .. (n == 1 and " book has" or " books have") .. " no cover inside" or "Library scan finished")
    end)
    if not started then return info("The scan could not start. Please try again.") end
    info(words)
end
local function reading(n) return "Reading " .. n .. (n == 1 and " book" or " books") .. ". This can take a while for a big library. You can keep using MoodyShelf, but please keep your device awake.\n\nIf you open a book, the rest is read when you come back." end

-- KOReader's Cover Browser reads tags and covers from unopened books in the background.
function A.scan(app)
    if not Data.bookInfoManager() then return info(NEED) end
    if #Data.pending == 0 then
        if #Data.coverless() > 0 then return A.findCovers(app) end
        return info("All of your books have been scanned.")
    end
    scan(Data.pending, reading(#Data.pending))
end
-- Once more for the books that show no cover.
function A.findCovers()
    if not Data.bookInfoManager() then return info(NEED) end
    if Covers.busy() then return info("A scan is already running.") end
    Data.ensure()
    local files = Data.coverless()
    for _, f in ipairs(Data.pending) do files[#files + 1] = f end
    if #files == 0 then return info("Every book on your device has its cover.") end
    Popup.ask({ text = #files .. (#files == 1 and " book has" or " books have") .. " no cover yet.\n\nRead " .. (#files == 1 and "it" or "them") .. " again and look inside the files?\n\nIf a book has no picture in it at all, long-press it and choose Cover to pick your own.", ok_text = "Look again", ok_callback = function()
        Covers.forget(files)
        scan(files, reading(#files))
    end })
end

-- New books: read them without asking, once the library was scanned before.
function A.scanQuietly()
    if not Data.bookInfoManager() or not Store.get("scan_offered") or Covers.busy() or not Data.pending then return end
    local n = #Data.pending
    if n == 0 then
        if not Store.get("scan_done") then Store.set("scan_done", true) end
        -- read, but without a cover: maybe it is in there after all
        return Covers.look(Data.bare or {}, function(found) if found > 0 then showNew() end end)
    end
    if n > 40 and not Store.get("scan_done") then return end
    Covers.run(Data.pending, function() showNew() end)
end
-- Books in a folder outside the library. done() when there is something new to show.
function A.readThese(files, done)
    if not Data.bookInfoManager() or Covers.busy() or #files == 0 then return end
    Covers.run(files, function() done() end)
end

-- ---------------------------------------------------------------- the panel's buttons
function A.editPanel(app, book)
    local Panel = require("ms_panel")
    local Art = require("ms_art")
    list(book and "My panel in books" or "My panel", function(update)
        local order = Panel.order(book)
        local function save()
            local o = {}
            for i, e in ipairs(order) do o[i] = { id = e.id, on = e.on } end
            Store.set(book and "book_items" or "panel_items", o)
            update()
        end
        local function flip(key) return function() Store.set(key, not Store.get(key, true)); update() end end
        local rows = {
            { text = "KOReader's menu bar on top", mandatory = Store.get("panel_kobar", true) and "on" or "off", callback = flip("panel_kobar") },
            { text = "Brightness and warmth", mandatory = Store.get("panel_sliders", true) and "on" or "off", callback = flip("panel_sliders") },
            { head = true, text = "Buttons" },
            { note = true, text = "Tap a name to show or hide it. The arrows move it." },
        }
        if book then table.insert(rows, 1, { text = "The book: cover, chapter, how far you are", mandatory = Store.get("book_card", true) and "on" or "off", callback = flip("book_card") }) end
        for i, e in ipairs(order) do
            rows[#rows + 1] = { h = S(50), draw = function(c, x, y, w, h)
                local t = c.theme
                Art.icon(c, e.id, x + S(18), y + h / 2, S(36))
                local _, th = c:measure("Ag", 16)
                c:text(e.name, x + S(46), y + (h - th) / 2, { size = 16, color = e.on and t.text or t.muted, w = w - S(200) })
                local aw = S(40)
                if not Art.mark(c, e.on, x + w - 2 * aw - S(12), y + h / 2) then c:text(e.on and "shown" or "hidden", x, y + (h - th) / 2, { size = 13, align = "right", w = w - 2 * aw - S(12), color = t.muted }) end
                c:zone(x - S(10), y, w - 2 * aw, h, function() e.on = not e.on; save() end)
                for k, dir in ipairs({ -1, 1 }) do
                    local ax = x + w - (3 - k) * aw
                    local live = order[i + dir] ~= nil
                    local cx, cy = ax + aw / 2, y + h / 2
                    c:stroke({ { cx - S(7), cy - dir * S(3.5) }, { cx, cy + dir * S(4.5) }, { cx + S(7), cy - dir * S(3.5) } }, false, S(2.6), live and t.accent or Theme.mix(t.card, t.border, 0.35))
                    if live then c:zone(ax, y, aw, h, function() order[i], order[i + dir] = order[i + dir], order[i]; save() end) end
                end
                c:rect(x, y + h - 1, w, 1, Theme.mix(t.card, t.border, 0.45))
            end }
        end
        rows[#rows + 1] = { text = "Put the panel back as it was", callback = function()
            Popup.ask({ text = "Go back to the usual buttons and order?", ok_text = "Reset", ok_callback = function()
                for _, k in ipairs({ book and "book_items" or "panel_items", "panel_kobar", "panel_sliders", book and "book_card" or nil }) do Store.set(k, nil) end
                update() end }) end }
        return rows
    end)
end

-- ---------------------------------------------------------------- the menu
-- Who sits in the Moody Friends widget, how they talk and what they are called.
local function friendRows(app, update)
    local Critter = require("ms_critter")
    local items = {}
    items[#items + 1] = { text = "Moody Friends", mandatory = Critter.guest() and Critter.name() or "Moody the bookworm", callback = function()
        local theirs, options = Critter.theirs(), { { false, "Moody the bookworm" } }
        for _, f in ipairs(Critter.CAST) do options[#options + 1] = { f.id, f.name .. (f.who and ", " .. f.who or "") } end
        for _, f in ipairs(Critter.friends(true)) do -- Simple UI is installed: its critters may move in
            options[#options + 1] = { f.id, f.name .. (f.id == theirs and " (yours in Simple UI)" or " (Simple UI)") }
        end
        choose("Who keeps you company?", options, Critter.guest() and Critter.guest().id or false, function(v) Store.set("critter_who", v or nil); app:refresh(); update() end)
    end }
    if not (Critter.guest() and Critter.guest().row) then -- Moody's friends have manners of their own
    items[#items + 1] = { text = "They talk", mandatory = ({ little = "A little sassy", sassy = "Extra sassy", sweet = "Sweet", drama = "Dramatic" })[Critter.manner()], callback = function()
        choose("How should " .. Critter.name() .. " talk?", Critter.MOODS, Critter.manner(), function(v) Store.set("critter_manner", v); app:refresh(); update() end) end }
    end
    items[#items + 1] = { text = "Your friend's name", mandatory = Critter.name(), callback = function()
        ask("Name your friend", Critter.name(), Critter.guest() and Critter.guest().name or "Moody", function(v) Critter.rename(v:sub(1, 24)); app:refresh(); update() end) end }
    return items
end
function A.miniShelf(app, update)
    local Shelf = require("ms_shelf")
    choose("What goes on the mini bookshelf?", Shelf.MINI, Store.get("mini_shelf", "auto"), function(v) Store.set("mini_shelf", v); app:refresh(); if update then update() end end)
end
-- The same, from a long press on the widget.
function A.friend(app) list("Moody Friends", function(update) return friendRows(app, update) end) end

-- Each section is { text, items = function(update) }, used by KOReader's menu.
local function sections(app)
    local function toggle(k, d, update) return function() Store.set(k, not Store.get(k, d)); app:reload(); update() end end
    local function yes(k, d) return Store.get(k, d) and "on" or "off" end
    local function dayGoalText()
        local g = Core.dayGoal(Store.get("day_goals"), os.date("%Y-%m-%d"))
        return g.n .. (g.unit == "pages" and " pages" or " min")
    end
    return {
        { text = "Theme", icon = "theme", about = Store.theme().name, items = function(update) local items = {
            { text = "Choose a theme", mandatory = Store.theme().name, callback = function() themes(app) end },
            { text = "Colors", callback = function() colors(app) end },
            { text = "Show the arrow at the top", mandatory = yes("menu_arrow", true), callback = function()
                Store.set("menu_arrow", not Store.get("menu_arrow", true)); app:refresh(); update()
                if not Store.get("menu_arrow", true) then toast("Swipe down from the top to open it") end end },
            { text = "Clean the screen (ghosting)", mandatory = ({ always = "Every time", some = "Now and then", off = "Never" })[require("ms_store").Refresh.setting()], callback = function()
                choose("Clean the screen when it changes", { { "always", "Every time: cleanest, with a flash" }, { "some", "Now and then: fewer flashes" }, { "off", "Never: quickest, but it ghosts" } }, require("ms_store").Refresh.setting(), function(v) Store.set("ghosting", v); app:refresh(); update() end) end },
            { text = "Night mode is for", mandatory = Store.get("night_books_only", false) and "Only my books" or "Everything", callback = function()
                choose("Night mode is for", { { false, "Everything" }, { true, "Only my books: MoodyShelf stays light" } }, Store.get("night_books_only", false), function(v)
                    Store.set("night_books_only", v); update(); UIManager:setDirty("all", "full") end) end },
            { text = "Color KOReader's menu to match", mandatory = yes("menu_match", true), callback = function() Store.set("menu_match", not Store.get("menu_match", true)); update(); UIManager:setDirty("all", "ui") end },
            { text = "Fonts, wallpaper, symbols and widget look", callback = function() look(app) end },
        }
        if Theme.twin(Store.theme().style) then
            table.insert(items, 2, { text = "Color or black and white", mandatory = Theme.isInk(Store.theme().style) and "Black and white" or "Color", callback = function()
                choose("The Wizard's Tower in", { { false, "Color" }, { true, "Black and white" } }, Theme.isInk(Store.theme().style), function(v)
                    if v ~= Theme.isInk(Store.theme().style) then A.swapInk(app) end
                    update() end) end })
        end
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
        if Store.theme().style == "jams" then
            local Jams = require("ms_jams")
            table.insert(items, 2, { text = "Write your own labels", mandatory = table.concat(Jams.labels(), ", "), callback = function()
                local d
                local function save(v) Jams.setLabels(v); UIManager:close(d); app:refresh(); update() end
                local own, fields = Store.get("tape_labels") or {}, {}
                for i, v in ipairs(Jams.USUAL) do fields[i] = { description = ({ "Top cassette", "Middle cassette", "Bottom cassette" })[i], text = own[i] or "", hint = v } end
                d = Popup.input({ title = "What's on your cassettes?", fields = fields, buttons = { {
                    { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
                    { text = "The usual ones", callback = function() save(nil) end },
                    { text = "Save", callback = function()
                        local o = {}
                        for i, v in ipairs(d:getFields()) do o[i] = Core.trim(v or ""):sub(1, 40) end
                        save(o)
                    end } } } }, MultiInputDialog)
                UIManager:show(d); d:onShowKeyboard()
            end })
        end
        return items end },
        { text = "Pages of my books", icon = "marks", about = (require("ms_bar").page.on() or require("ms_bar").page.back.choice()) and "on" or nil, items = function(update)
            local Page = require("ms_bar").page
            local RUI = package.loaded["apps/reader/readerui"]
            local ui = type(RUI) == "table" and RUI.instance or nil
            local function done(was) Page.apply(ui, was); update() end
            local items = {
                { text = "Progress bar at the bottom", mandatory = yes("page_bar", false), callback = function()
                    local was = Page.on()
                    -- KOReader's status bar: taps while ours is on change its setting, so remember it and put it back
                    if not was then Store.set("page_footer", G_reader_settings:readSetting("reader_footer_mode"))
                    elseif Store.get("page_footer") ~= nil then G_reader_settings:saveSetting("reader_footer_mode", Store.get("page_footer")) end
                    Store.set("page_bar", not was)
                    done(was)
                    if was then return end
                    if ui and not Page.fits(ui) then info("It's on, but this book can't show it. The bar needs a book whose text can move, like an EPUB, so PDFs and comics stay as they are.")
                    elseif not ui then toast("On. Open a book to see it") end
                end },
            }
            if Page.on() then
                items[#items + 1] = { text = "Which bar", mandatory = Store.get("page_bar_style") and Page.nameOf(Page.style()) or "My theme's", callback = function()
                    local o = { { false, "The one for my theme" } }
                    for _, s in ipairs(Page.ORDER) do if require("ms_packs").has(s) then o[#o + 1] = { s, Page.nameOf(s) } end end
                    choose("Which progress bar?", o, Store.get("page_bar_style") or false, function(v) Store.set("page_bar_style", v or nil); done(true) end) end }
                items[#items + 1] = { text = "Size of the bar", mandatory = ({ small = "Small", normal = "Normal", large = "Large" })[Store.get("page_bar_size", "normal")], callback = function()
                    choose("Size of the bar", { { "small", "Small" }, { "normal", "Normal" }, { "large", "Large" } }, Store.get("page_bar_size", "normal"), function(v) Store.set("page_bar_size", v); done(true) end) end }
            end
            local Back = Page.back
            local function setBack(v)
                Store.set("page_back", v or nil)
                done(Page.on())
                if not v then return end
                if ui and not Page.fits(ui) then info("It's on, but this book can't show it. It needs a book whose text can move, like an EPUB.")
                elseif not ui then toast("On. Open a book to see it") end
            end
            local function ownBack()
                pickFile("Choose a picture for your pages", { png = 1, jpg = 1, jpeg = 1, webp = 1, bmp = 1, gif = 1 }, function(path) Store.set("page_back_file", path); setBack("file") end)
            end
            local mine = Back.NAMES[Store.theme().style] or Back.NAMES.plain
            items[#items + 1] = { text = "Picture behind the words", mandatory = Back.name() or "None", callback = function()
                choose("Picture behind the words", { { false, "None" }, { "1", mine[1] }, { "2", mine[2] }, { "other", "From another theme…" }, { "file", "My own picture…" } }, Store.get("page_back") or false, function(v)
                    if v == "file" then return ownBack() end
                    if v ~= "other" then return setBack(v) end
                    local o = {}
                    for _, s in ipairs(Page.ORDER) do if require("ms_packs").has(s) then for n = 1, 2 do o[#o + 1] = { s .. ":" .. n, Back.NAMES[s][n] .. (s == "wizard_bw" and " (black and white)" or "") } end end end
                    choose("Which picture?", o, Store.get("page_back"), setBack)
                end) end }
            if Back.choice() then
                if Back.choice() ~= "file" then
                    items[#items + 1] = { text = "Where the picture goes", mandatory = Store.get("page_back_where") == "all" and "All over the page" or "In two corners", callback = function()
                        choose("Where the picture goes", { { "corners", "In two corners" }, { "all", "All over the page" } }, Store.get("page_back_where", "corners"), function(v) Store.set("page_back_where", v); done(Page.on()) end) end }
                    items[#items + 1] = { text = "Size of the picture", mandatory = ({ small = "Small", normal = "Normal", large = "Large" })[Store.get("page_back_size", "normal")], callback = function()
                        choose("Size of the picture", { { "small", "Small" }, { "normal", "Normal" }, { "large", "Large" } }, Store.get("page_back_size", "normal"), function(v) Store.set("page_back_size", v); done(Page.on()) end) end }
                end
                items[#items + 1] = { text = "How strong it is", mandatory = ({ soft = "Barely there", normal = "Gentle", strong = "Stronger" })[Store.get("page_back_strength", "normal")], callback = function()
                    choose("How strong the picture is", { { "soft", "Barely there" }, { "normal", "Gentle" }, { "strong", "Stronger" } }, Store.get("page_back_strength", "normal"), function(v) Store.set("page_back_strength", v); done(Page.on()) end) end }
            end
            items[#items + 1] = { text = "Words at the top", mandatory = yes("page_top", false), callback = function() Store.set("page_top", not Page.topOn()); done(Page.on()) end }
            for i, s in ipairs(Page.SLOTS) do
                if i <= 2 and Page.on() or i > 2 and Page.topOn() then
                    local now
                    for _, w in ipairs(Page.WORDS) do if w[1] == Page.word(s[1]) then now = w[2] end end
                    items[#items + 1] = { text = s[2], mandatory = now, callback = function() choose(s[2], Page.WORDS, Page.word(s[1]), function(v) Store.set(s[1], v); done(Page.on()) end) end }
                end
            end
            if Page.on() or Page.topOn() then
                items[#items + 1] = { text = "Font of the words", mandatory = Page.fontName(), callback = function()
                    pickFont(app, "page_font", "Font of the words", update, { get = function() return Store.get("page_font") end, set = function(v) Store.set("page_font", v); Page.apply(ui, Page.on()) end })
                end }
            end
            items[#items + 1] = { text = "How this works", callback = function()
                info("The bar and the words sit in the margins of your page, so the page gets a little more room and your page numbers can change a bit.\n\nKOReader's own status bar steps aside while the bar is on. Tap the bottom of the page to bring it back, and tap again until it's gone to hide it.\n\nThe clock moves on when you turn a page.\n\nThe picture behind the words never moves your text. Covers, maps and other big pictures in a book are left as they are.") end }
            return items
        end },
        { text = "Widgets", icon = "widgets", items = function(update)
            local items = {}
            for _, tab in ipairs(Store.TABS) do if tab[1] ~= "shelf" then
                items[#items + 1] = { text = tab[2] .. ": choose and arrange", callback = function() app:peek(tab[1]); arrange(app, tab[1], tab[2], update) end }
                items[#items + 1] = { text = tab[2] .. ": widget sizes", callback = function() app:peek(tab[1]); sizes(app, tab[1], tab[2]) end }
            end end
            items[#items + 1] = { text = "Next read suggestions", mandatory = tostring(Store.get("next_count", 1)), callback = function()
                spin("Books to suggest", Store.get("next_count", 1), 1, 3, 1, nil, function(v) Store.set("next_count", v); app:refresh(); update() end) end }
            local mini = { auto = "Finished", finished = "Finished", reading = "Reading", tbr = "TBR", fav = "Favorites", unread = "Not started" }
            items[#items + 1] = { text = "Mini bookshelf shows", mandatory = mini[Store.get("mini_shelf", "auto")], callback = function() A.miniShelf(app, update) end }
            local Critter = require("ms_critter")
            items[#items + 1] = { text = "Quotes come from", mandatory = ({ mine = "My highlights", famous = "Famous lines", both = "Both" })[Critter.source()], callback = function()
                choose("Quotes come from", { { "both", "My highlights and famous lines" }, { "mine", "Only my highlights" }, { "famous", "Only famous lines" } }, Critter.source(), function(v) Store.set("quote_from", v); app:refresh(); update() end) end }
            for _, r in ipairs(friendRows(app, update)) do items[#items + 1] = r end
            local plant = require("ms_care").plant()
            items[#items + 1] = { text = "Plant", mandatory = plant and plant.kind.name or "none yet", callback = function() require("ms_care").about(app) end }
            items[#items + 1] = { text = "Put every widget back where it was", callback = function()
                Popup.ask({ text = "Go back to the original widgets on every tab?", ok_text = "Reset", ok_callback = function()
                    for _, tab in ipairs(Store.TABS) do Store.set("layout_" .. tab[1], nil) end
                    app:refresh(true) end }) end }
            return items
        end },
        { text = "Goals and rewards", icon = "goals", items = function(update) return {
            { text = "Daily goal", mandatory = dayGoalText(), callback = function() Data.ensure(); A.dayGoal(app, update) end },
            { text = "Monthly and yearly goals", callback = function() Data.ensure(); A.goals(app) end },
            { text = "Days to read for the weekly prize", mandatory = tostring(Store.get("week_need", 5)), callback = function()
                spin("Days a week", Store.get("week_need", 5), 1, 7, 1, nil, function(v) Store.set("week_need", v); app:reload(); update() end) end },
            { text = "Week starts on", mandatory = Store.get("week_start", 2) == 2 and "Monday" or "Sunday", callback = function()
                Store.set("week_start", Store.get("week_start", 2) == 2 and 1 or 2); app:reload(); update() end },
            { text = "Favorites start at", mandatory = Store.get("favorite_stars", 5) .. " stars", callback = function()
                spin("Favorites start at", Store.get("favorite_stars", 5), 3, 5, 1, "stars", function(v) Store.set("favorite_stars", v); app:reload(); update() end) end },
        } end },
        { text = "My UI", icon = "home", items = function(update)
            local UI = require("ms_ui")
            local Bridge = require("ms_simpleui")
            local items = {
                { text = "MoodyShelf is my UI", mandatory = UI.wanted() and "on" or "off", callback = function()
                    if UI.wanted() then UI.turnOff(update) else UI.turnOn(update) end end },
            }
            if UI.installed() then
                local running = Bridge.available()
                items[2] = { text = "MoodyShelf is Simple UI's home screen", mandatory = not UI.on() and Store.get("sui_home", true) and "on" or "off", callback = function()
                    if not running then -- Simple UI is switched off: this brings it back
                        Store.set("sui_home", true)
                        if UI.wanted() then return UI.turnOff(update) end
                        return info("Simple UI is switched off. Turn it on under Tools > More tools > Plugin management and restart KOReader.")
                    end
                    local Home = require("ms_home")
                    local on = not Store.get("sui_home", true)
                    Store.set("sui_home", on)
                    if on then Home.place() else Home.remove() end
                    info(on and "MoodyShelf is your home screen. Your other pages are hidden, not deleted." or "Your earlier Simple UI home screen is back.")
                    update()
                end }
                if running and not UI.on() and Store.get("sui_home", true) then
                    local Home = require("ms_home")
                    items[4] = { text = "Keep Simple UI's critter or quotes", mandatory = ({ none = "no", critter = "Critter", quote = "Quotes", both = "Both" })[Home.extras()], callback = function()
                        choose("Keep on a page next to MoodyShelf", { { "none", "Neither" }, { "critter", "Tiny Critter" }, { "quote", "Quote of the Day" }, { "both", "Both" } }, Home.extras(), function(v)
                            Home.setExtras(v)
                            if v ~= "none" then info("It's on its own page now. Swipe left on MoodyShelf's Home to visit, and right to come back.") end
                            update()
                        end) end }
                end
                items[3] = { text = "Dress Simple UI in my theme", mandatory = yes("sui_match", true), callback = function()
                    local on = not Store.get("sui_match", true)
                    Store.set("sui_match", on)
                    if running then
                        if on then Bridge.sync() else Bridge.restore(); info("Simple UI has its own look back. Restart KOReader if its font hasn't changed yet.") end
                    else toast(on and "Simple UI will wear your theme" or "Simple UI will keep its own look") end
                    update()
                end }
            end
            for _, it in ipairs({
                { text = "Arrow at the top opens", mandatory = Store.get("arrow_opens", "panel") == "panel" and "Panel" or "KOReader's menu", callback = function()
                    choose("Arrow at the top opens", { { "panel", "The panel: Wi-Fi, light, folders and more" }, { "menu", "KOReader's menu" } }, Store.get("arrow_opens", "panel"), function(v) Store.set("arrow_opens", v); update() end) end },
                { text = "Panel: choose and order the buttons", callback = function() A.editPanel(app) end },
                { text = "In a book, swiping down opens", mandatory = Store.get("book_swipe", true) and "Panel" or "KOReader's menu", callback = function()
                    choose("In a book, swiping down from the top opens", { { true, "MoodyShelf's panel" }, { false, "KOReader's menu" } }, Store.get("book_swipe", true), function(v) Store.set("book_swipe", v); update() end) end },
                { text = "In a book, tapping the top opens", mandatory = require("ms_bar").tapOpens() and "Panel" or "KOReader's menu", callback = function()
                    choose("In a book, a tap at the top opens", { { true, "MoodyShelf's panel" }, { false, "KOReader's menu" } }, require("ms_bar").tapOpens(), function(v) Store.set("book_tap", v); update() end) end },
                { text = "Panel in books: choose and order the buttons", callback = function() A.editPanel(app, true) end },
                { text = "MoodyShelf button in KOReader's menu bar", mandatory = yes("menu_button", true), callback = function()
                    Store.set("menu_button", not Store.get("menu_button", true)); require("ms_bar").sync(); update() end },
                { text = "Use KOReader's gestures on MoodyShelf", mandatory = yes("own_gestures", true), callback = function() Store.set("own_gestures", not Store.get("own_gestures", true)); update() end },
                { text = "Open the panel now", callback = function() UI.panel(app.ui) end },
                { text = "Folders", callback = function() Data.ensure(); A.folders(app) end },
                { text = "Arrows in KOReader's file browser", mandatory = yes("browse_buttons", true), callback = function()
                    Store.set("browse_buttons", not Store.get("browse_buttons", true)); update(); toast("You'll see it after a restart") end },
                { text = "Collections", callback = function() Data.ensure(); A.collections(app) end },
                { text = "Get books", callback = function() A.getBooks(app) end },
            }) do items[#items + 1] = it end
            return items
        end },
        { text = "Bookshelf", icon = "shelf", items = function(update) return {
            { text = "View", callback = function() A.shelfStyle(app) end },
            { text = "Sort by", callback = function() A.shelfSort(app) end },
            { text = "Books lying flat", mandatory = ({ none = "None", some = "A few", many = "Many" })[Store.get("flat_amount", "some")], callback = function()
                choose("Books lying flat, in Mixed and Spines", { { "none", "None" }, { "some", "A few" }, { "many", "Many" } }, Store.get("flat_amount", "some"), function(v) Store.set("flat_amount", v); app:refresh(); update() end) end },
            { text = "Most books on one pile", mandatory = tostring(Store.get("flat_most", 3)), callback = function()
                spin("Most books on one pile", Store.get("flat_most", 3), 1, 6, 1, nil, function(v) Store.set("flat_most", v); app:refresh(); update() end) end },
            { text = "Decorations", callback = function() A.decorations(app) end },
            { text = "Fit each tab on one screen", mandatory = yes("one_screen", true), callback = function() Store.set("one_screen", not Store.get("one_screen", true)); app:refresh(); update() end },
            { text = "Shelves per page", mandatory = tostring(Store.get("shelf_rows", 3)), callback = function()
                spin("Shelves per page", Store.get("shelf_rows", 3), 2, 5, 1, nil, function(v) Store.set("shelf_rows", v); app:refresh(); update() end) end },
        } end },
        { text = "Reading history", icon = "history", items = function(update) return {
            { text = "Keep a finished book on Home until the next one", mandatory = yes("keep_finished", true), callback = function() Store.set("keep_finished", not Store.get("keep_finished", true)); app:refresh(); update() end },
            { text = "Opened by accident? Clean up", callback = function() cleanup(app) end },
            { text = "Removed books (undo)", callback = function() removed(app) end },
            { text = "Import from Goodreads or StoryGraph", callback = function() importHistory(app) end },
            { text = "Add a book I read elsewhere", callback = function() addManual(app) end },
            { text = "Count imported and added books", mandatory = yes("use_imports", true), callback = toggle("use_imports", true, update) },
            { text = "Treat \"On hold\" as did not finish", mandatory = yes("hold_is_dnf", true), callback = toggle("hold_is_dnf", true, update) },
        } end },
        { text = "Lock screen", icon = "sleep", items = function(update)
            local Lock = require("ms_lock")
            local kind = Lock.kind()
            local names = { theme = "My theme", cover = "Book cover", picture = "My own picture", random_image = "Random picture", readingprogress = "Reading progress", bookstatus = "Book status", message = "A message", disable = "The page I'm on" }
            local pictures = { png = 1, jpg = 1, jpeg = 1, webp = 1, bmp = 1, gif = 1 }
            local function picture() pickFile("Choose a lock screen picture", pictures, function(path)
                G_reader_settings:saveSetting("screensaver_document_cover", path); Lock.set("picture"); toast("That's your lock screen now"); update() end) end
            local function folder() A.pickPath{ title = "Folder with lock screen pictures", button = "Use this folder", path = G_reader_settings:readSetting("screensaver_dir"), cb = function(path)
                G_reader_settings:saveSetting("screensaver_dir", path); Lock.set("random_image"); toast("A picture from there each time it sleeps"); update() end } end
            local items = { { text = "When my device sleeps, show", mandatory = names[kind] or "Something else", callback = function()
                choose("When my device sleeps, show", { { "theme", "My theme, with the book I'm reading" }, { "cover", "The cover of my book" }, { "picture", "One picture of my own" }, { "random_image", "A random picture from a folder" }, { "readingprogress", "Reading progress" }, { "disable", "The page I'm on" } }, kind, function(v)
                    if v == "picture" then return picture() elseif v == "random_image" and not G_reader_settings:readSetting("screensaver_dir") then return folder() end
                    Lock.set(v); update() end) end } }
            if kind == "theme" then
                items[#items + 1] = { text = "See it now", callback = function() Lock.preview() end }
                items[#items + 1] = { text = "Words", mandatory = Lock.words(), callback = function() ask("Words on the lock screen", Store.get("lock_words") or "", Lock.words(), function(v) Store.set("lock_words", v ~= "" and v or nil); update() end, "Leave it empty for the theme's own words.") end }
                items[#items + 1] = { text = "Show the book I'm reading", mandatory = yes("lock_book", true), callback = function() Store.set("lock_book", not Store.get("lock_book", true)); update() end }
            elseif kind == "picture" then items[#items + 1] = { text = "Picture", mandatory = base(G_reader_settings:readSetting("screensaver_document_cover")), callback = picture }
            elseif kind == "random_image" then items[#items + 1] = { text = "Folder", mandatory = base(G_reader_settings:readSetting("screensaver_dir")), callback = folder } end
            if kind == "picture" or kind == "random_image" or kind == "cover" then
                items[#items + 1] = { text = "Stretch it to fill the screen", mandatory = G_reader_settings:isTrue("screensaver_stretch_images") and "on" or "off", callback = function() G_reader_settings:flipNilOrFalse("screensaver_stretch_images"); update() end }
            end
            return items
        end },
        { text = "Library", icon = "library", items = function(update) return {
            { text = "Scan for genres and covers", mandatory = Data.pending and #Data.pending > 0 and #Data.pending .. " new" or nil, callback = function() Data.ensure(); A.scan(app) end },
            { text = "Find missing covers", mandatory = Data.books and #Data.coverless() > 0 and tostring(#Data.coverless()) or nil, callback = function() A.findCovers(app) end },
            { text = "Library folder", mandatory = base(Data.libraryDir()), callback = function()
                A.pickPath{ title = "Library folder", library = true, app = app, path = Data.libraryDir(), cb = function(p) Store.set("library_dir", p); app:reload(); update() end } end },
            { text = "Swipe the right edge to refresh in menus", mandatory = yes("edge_swipe", true), callback = function() Store.set("edge_swipe", not Store.get("edge_swipe", true)); update() end },
            { text = "Open MoodyShelf when KOReader starts", mandatory = yes("open_on_start", false), callback = function() Store.set("open_on_start", not Store.get("open_on_start", false)); update() end },
        } end },
    }
end
A.sections = sections
A.themes = themes
require("ms_library")(A, { list = list, ask = ask })
require("ms_book")(A, { list = list, choose = choose, ask = ask, info = info, toast = toast, multiPick = multiPick, base = base })

-- The same options as a page of their own: long-press the dashboard.
function A.settings(app)
    list("Settings", function()
        local rows = {}
        for n, sec in ipairs(sections(app)) do
            rows[n] = { text = sec.text, icon = sec.icon, mandatory = sec.about, more = true, callback = function()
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
function A.touchMenu(getApp, openDash, closeDash, leaveBook)
    local out = { { text_func = function() return getApp().is_open and "Close MoodyShelf" or "Open MoodyShelf" end,
        callback = function(tm)
            if tm and tm.closeMenu then tm:closeMenu() end
            if getApp().is_open then closeDash() else openDash() end
        end, separator = true } }
    if leaveBook then
        table.insert(out, 1, { text = "Close this book", callback = function(tm)
            if tm and tm.closeMenu then tm:closeMenu() end
            UIManager:nextTick(leaveBook)
        end })
    end
    local function none() end
    for n, sec in ipairs(sections(getApp())) do
        local function build()
            local sub = {}
            for i in ipairs(sections(getApp())[n].items(none)) do
                sub[i] = { keep_menu_open = true,
                    text_func = function()
                        local it = sections(getApp())[n].items(none)[i]
                        if not it then return "" end
                        return it.mandatory and it.text .. ": " .. it.mandatory or it.text
                    end,
                    callback = function(tm)
                        local function update()
                            if not tm or not tm.updateItems then return end
                            if tm.item_table == sub then tm.item_table = build() end -- a choice can add lines or take some away
                            pcall(tm.updateItems, tm)
                        end
                        local it = sections(getApp())[n].items(update)[i]
                        if it then it.callback() end
                    end }
            end
            return sub
        end
        out[#out + 1] = { text = sec.text, sub_item_table_func = build }
    end
    return out
end

return A
