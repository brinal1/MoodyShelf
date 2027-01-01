--[[ The menu of a book, of several selected books, and of the shelf's decorations. ]]
local UIManager = require("ui/uimanager")
local Screen = require("device").screen
local util = require("util")

local Core = require("ms_core")
local Data = require("ms_data")
local Deco = require("ms_deco")
local Files = require("ms_files")
local Popup = require("ms_popup")
local Store = require("ms_store")
local Theme = require("ms_theme")
local S = require("ms_canvas").S

local STATUS = { { "unread", "Not read" }, { "reading", "Reading" }, { "finished", "Finished" }, { "dnf", "DNF" } }

return function(A, H)
local list, choose, ask, info, toast = H.list, H.choose, H.ask, H.info, H.toast

local function plain(text) return text and Core.trim(util.htmlToPlainTextIfHtml(text)) or "" end
local function day(d)
    local y, m, n = (d or ""):match("(%d+)-(%d+)-(%d+)")
    return y and os.date("%b ", os.time{ year = y, month = m, day = n, hour = 12 }) .. tonumber(n) .. ", " .. y or d
end
local function duration(s) return require("ms_widgets").duration(s) end
local function confirm(text, ok_text, cb) return Popup.confirm(text, ok_text, cb) end
local function again(b) -- the same book, after the library was read anew
    for _, x in ipairs(Data.books) do if x.key == b.key or b.file and x.file == b.file then return x end end
end

-- ---------------------------------------------------------------- one book
function A.book(app, b)
    local d
    local function act(fn) return function() UIManager:close(d); fn(); app:reload() end end
    local function later(fn) return function() UIManager:close(d); fn() end end
    local rows, row = {}, nil
    local function add(...) rows[#rows + 1] = { ... } end

    row = {}
    for i = 1, 5 do row[i] = { star = (b.rating or 0) >= i, callback = act(function() Data.setRating(b, b.rating == i and 0 or i, app.ui) end) } end
    rows[1] = row
    row = {}
    for i, s in ipairs(STATUS) do
        row[i] = { text = (b.status == s[1] and "✓ " or "") .. s[2], callback = b.status == s[1] and later(function() end) or act(function() Data.setStatus(b, s[1], app.ui) end) }
    end
    rows[2] = row
    row = {}
    if b.file then row[1] = { text = "Open book", callback = later(function() app:openBook(b) end) } end
    row[#row + 1] = { text = b.fav and "✓ Favorite" or "Favorite", callback = act(function() Store.setBook(b.key, "fav", not b.fav) end) }
    row[#row + 1] = { text = b.tbr and "✓ On TBR" or "Add to TBR", enabled = b.status ~= "finished" and b.status ~= "dnf", callback = act(function() Data.setTBR(b, not b.tbr) end) }
    rows[3] = row
    add({ text = b.review and "My review" or "Write a review", callback = later(function() A.review(app, b) end) },
        { text = "Statistics", callback = later(function() A.bookStats(app, b) end) })
    add({ text = "Edit details", callback = later(function() A.details(app, b) end) },
        { text = "Refresh details", enabled = b.file ~= nil, callback = later(function() A.refreshBook(app, b) end) })
    add({ text = "Genres", callback = later(function() H.multiPick(app, "Genres", Core.GENRE_NAMES, b.genres, 3, function(v) Store.setBook(b.key, "genres", v) end) end) },
        { text = "Moods", callback = later(function() H.multiPick(app, "Moods", Core.MOODS, b.moods, 3, function(v) Store.setBook(b.key, "moods", v) end) end) },
        { text = b.series and "Series" .. (b.series_n and " #" .. b.series_n or "") or "Series", callback = later(function() A.setSeries(app, b) end) })
    local view = Store.book(b.key).view or "spine"
    row = { { text = "On my shelf: " .. ({ spine = "spine", cover = "cover", flat = "lying flat" })[view], callback = later(function()
        choose("\"" .. b.title .. "\" on my shelf", { { "spine", "Spine" }, { "cover", "Cover" }, { "flat", "Lying flat" } }, view, function(v)
            Store.setBook(b.key, "view", v)
            Store.set("shelf_style", "custom")
            app:reload()
        end) end) } }
    if b.file then row[2] = { text = "Collections", callback = later(function() A.bookCollections(app, { b }) end) } end
    if b.status == "finished" then
        rows[#rows + 1] = row
        row = {}
        row[1] = { text = b.finished_on and "Finished " .. day(b.finished_on) or "Date finished", callback = later(function()
            ask("Date finished", b.finished_on, "2026-12-25", function(v)
                if not v:match("^%d%d%d%d%-%d%d%-%d%d$") then toast("Use the form 2026-12-25"); return false end
                Store.setBook(b.key, "finished_on", v); app:reload()
            end) end) }
    end
    rows[#rows + 1] = row
    row = { { text = "Select several", callback = later(function()
        if app.close_page then app.close_page() end;
        (app.root or app):pick(b)
    end) } }
    if b.file then
        row[2] = { text = "Move to folder", callback = later(function() A.moveBooks(app, { b }) end) }
        local sender = Files.localSend(app.ui)
        if sender then row[3] = { text = "LocalSend", callback = later(function() sender:showFileSendFlow(b.file) end) } end
    end
    rows[#rows + 1] = row
    row = { { text = "Remove from history", enabled = b.status ~= "unread" or b.imported or false, callback = later(function() A.confirmRemove(app, b) end) } }
    if b.file then row[2] = { text = "Delete book", callback = later(function() A.deleteBooks(app, { b }) end) } end
    rows[#rows + 1] = row
    rows[#rows + 1] = { { text = "Close menu", on = true, callback = function() UIManager:close(d) end } }

    local facts, line = {}, {}
    if b.author ~= "" then facts[1] = table.concat(b.authors, ", ") end
    if b.series then line[#line + 1] = b.series .. (b.series_n and " #" .. b.series_n or "") end
    if #b.genres > 0 then line[#line + 1] = table.concat(b.genres, ", ") end
    if (b.time or 0) >= 60 then line[#line + 1] = duration(b.time) .. " read" end
    if #line > 0 then facts[#facts + 1] = table.concat(line, "  ·  ") end
    local text = plain(b.description)
    local empty = text == ""
    if empty then text = b.file and "No synopsis yet. “Refresh details” looks for one in the book, or add your own under “Edit details”." or "No synopsis yet. You can add one under “Edit details”." end
    d = Popup.menu{ title = b.title, facts = facts, synopsis = text, short_synopsis = empty, buttons = rows }
end

-- ---------------------------------------------------------------- the open book: "About book"
local function send(ui, event, ...) return ui:handleEvent(require("ui/event"):new(event, ...)) end
local function reading(ui) return require("ms_panel").reading({ ui = ui }) end
-- What this session added is still in memory.
local function openBook(ui)
    if ui.statistics and ui.statistics.insertDB then pcall(ui.statistics.insertDB, ui.statistics) end
    return Data.byFile(ui.document.file)
end
-- Reading a big library takes a moment: say so.
local function withBook(app, fn)
    local wait
    if not Data.books or Data.dirty then wait = Popup.wait("Getting your book…"); UIManager:forceRePaint() end
    local ok, b = pcall(openBook, app.ui)
    if wait then UIManager:close(wait) end
    if not ok or not b then require("logger").warn("MoodyShelf: about book:", b) return info("This book's details could not be read.") end
    return fn(b)
end
local function cover(ui)
    return function(w, h)
        local bb = Data.cover({ file = ui.document.file }, w, h)
        if bb then return bb end
        local ok, img = pcall(function() return ui.bookinfo:getCoverImage(ui.document) end)
        return ok and img and require("ui/renderimage"):scaleBlitBuffer(img, w, h, true) or nil
    end
end
local function tags(b)
    local out, seen = {}, {}
    local function put(name)
        name = Core.trim(name or "")
        if name ~= "" and #name < 40 and not seen[name:lower()] then seen[name:lower()] = true; out[#out + 1] = name end
    end
    for _, g in ipairs(b.genres or {}) do put(g) end
    for _, m in ipairs(b.moods or {}) do put(m) end
    for name in (b.tags or ""):gmatch("[^\n,;]+") do put(name) end
    return out
end
local function loaded(ui, key) return type(ui[key]) == "table" and ui[key] or nil end

function A.about(app)
    local ui = app.ui
    withBook(app, function(b)
        local d
        local function later(fn) return function() UIManager:close(d); fn() end end
        local function rows()
            local out = { {} }
            local function redraw() Data.dirty = true; d.buttons = rows(); d:update() end
            for i = 1, 5 do out[1][i] = { star = (b.rating or 0) >= i, callback = function()
                b.rating = b.rating ~= i and i or nil
                Data.setRating(b, b.rating or 0, ui)
                redraw()
            end } end
            out[1][6] = { heart = b.fav or false, callback = function()
                b.fav = not b.fav
                Store.setBook(b.key, "fav", b.fav)
                redraw()
                toast(b.fav and "Favorited" or "No longer a favorite")
            end }
            local function status(id, now, todo)
                return { text = b.status == id and "✓ " .. now or todo, callback = function()
                    local to = b.status == id and "reading" or id
                    Data.setStatus(b, to, ui)
                    b.status = to
                    redraw()
                    toast(to == "reading" and "Back to reading" or "Marked as " .. now)
                end }
            end
            out[2] = { status("finished", "Finished", "Mark as finished"), status("dnf", "DNF", "Mark as DNF") }
            -- without a plugin for it there is nothing to update
            local share = { text = "Share progress", callback = later(function() A.shareProgress(app) end) }
            local can_update = A.trackers(ui) ~= nil
            out[3] = { can_update and { text = "Update on…", callback = later(function() A.updateOn(app) end) } or share,
                { text = b.review and "My review" or "Write a review", callback = later(function() A.review(app, b) end) } }
            out[4] = { { text = "Book details", callback = later(function() A.metadata(app, b) end) }, { text = "Edit details", callback = later(function() A.details(app, b) end) } }
            local more = { can_update and share or nil }
            local sync = loaded(ui, "kosync")
            if sync and sync.onKOSyncPullProgress and type(sync.settings) == "table" and sync.settings.userkey then
                more[#more + 1] = { text = "Sync to furthest page", callback = later(function() sync:onKOSyncPullProgress() end) } end
            if loaded(ui, "xray") and ui.xray.onShowXRayQuickMenu then more[#more + 1] = { text = "Story guide", callback = later(function() ui.xray:onShowXRayQuickMenu() end) } end
            if #more > 0 then out[5] = more end
            out[#out + 1] = { { text = "Close", on = true, callback = function() UIManager:close(d) end } }
            return out
        end
        local f = reading(ui)
        local facts = {}
        if #b.authors > 0 then facts[1] = table.concat(b.authors, ", ") end
        if b.series then facts[#facts + 1] = b.series .. (b.series_n and " #" .. b.series_n or "") end
        local when = {}
        if f.time then when[1] = (f.time:gsub("^about", "About")) end
        if (b.time or 0) >= 60 then when[#when + 1] = duration(b.time) .. " read" end
        if #when > 0 then facts[#facts + 1] = table.concat(when, "  ·  ") end
        local text = plain(b.description)
        if text == "" then text = "No synopsis in this book. You can add your own under “Edit details”." end
        d = Popup.menu{ title = b.title, facts = facts, synopsis = text, picture = cover(ui), progress = { q = f.q, text = f.percent or "" }, chips = tags(b), buttons = rows() }
    end)
end

-- Everything KOReader knows about the book, and about reading it.
function A.metadata(app, b)
    local ui = app.ui
    local st = Files.stats(b)
    list("Book details", function()
        local rows = { { cover = b, text = b.title, sub = table.concat(b.authors or {}, ", ") } }
        local function fact(name, v) if v and v ~= "" then rows[#rows + 1] = { text = name, mandatory = tostring(v) } end end
        local props = ui.doc_props or {}
        local f = reading(ui)
        rows[#rows + 1] = { head = true, text = "The book" }
        fact("Series", b.series and b.series .. (b.series_n and " #" .. b.series_n or ""))
        fact("Pages", f.pages)
        fact("Language", props.language)
        for id in (props.identifiers or ""):gmatch("[^\n]+") do
            local kind, v = id:match("^%s*([%w%-_]+):(.+)$")
            if kind and #v < 40 then fact(({ isbn = "ISBN", ["mobi-asin"] = "ASIN", asin = "ASIN", goodreads = "Goodreads number" })[kind:lower()] or kind, v) end
        end
        fact("Tags", table.concat(tags(b), ", "))
        local size = require("libs/libkoreader-lfs").attributes(b.file, "size")
        fact("File", (b.file:match("%.(%w+)$") or ""):upper() .. (size and ", " .. util.getFriendlySize(size) or ""))
        rows[#rows + 1] = { head = true, text = "Your reading" }
        fact("Progress", (f.percent or "") .. (f.where and ", " .. f.where or ""))
        fact("Status", ({ reading = "Reading", finished = "Finished", dnf = "DNF" })[b.status])
        fact("Your stars", b.rating and ("★"):rep(b.rating))
        if st.first then fact("Started", day(st.first)) end
        if b.status == "finished" then fact("Finished", day(b.finished_on or st.last)) end
        if st.secs > 0 then fact("Time read", duration(st.secs)); fact("Days read", #st.days) end
        local ok, marks, notes = pcall(function() return ui.annotation:getNumberOfHighlightsAndNotes() end)
        if ok and marks then fact("Highlights", marks); fact("Notes", notes) end
        if ui.document and #st.days > 0 then rows[#rows + 1] = { text = "Day by day", more = true, callback = function() A.bookStats(app, b) end } end
        return rows
    end)
end

function A.notes(app)
    local ui = app.ui
    local d
    local function ask(event) return function() UIManager:close(d); UIManager:nextTick(function() send(ui, event) end) end end
    local on = ui.view and ui.view.dogear_visible
    local facts
    pcall(function()
        local marks, notes = ui.annotation:getNumberOfHighlightsAndNotes()
        local all = #ui.annotation.annotations
        local function n(x, one) return x .. " " .. one .. (x == 1 and "" or "s") end
        facts = { n(marks, "highlight") .. "  ·  " .. n(notes, "note") .. "  ·  " .. n(math.max(0, all - marks - notes), "bookmark") }
    end)
    d = Popup.menu{ title = "Notes & bookmarks", facts = facts, buttons = {
        { { text = on and "Remove this page's bookmark" or "Bookmark this page", callback = ask("ToggleBookmark") } },
        { { text = "See all notes & bookmarks", callback = ask("ShowBookmark") } },
        { { text = "Close", on = true, callback = function() UIManager:close(d) end } } } }
end

-- ---- the picture of the lock screen, with other words
function A.shareProgress(app)
    local Lock = require("ms_lock")
    withBook(app, function(b)
        local wait = Popup.wait("Making your picture…")
        UIManager:forceRePaint()
        local w, h = Screen:getWidth(), Screen:getHeight()
        local ok, bb = pcall(Lock.draw, math.min(w, h), math.max(w, h), b.status == "finished" and "I finished it!" or b.status == "dnf" and "Not for me" or "Currently reading")
        UIManager:close(wait)
        if not ok then require("logger").warn("MoodyShelf: share:", bb) return info("The picture could not be made.") end
        local path
        local function save()
            if path then return true end
            local dir = G_reader_settings:readSetting("screenshot_dir") or require("datastorage"):getFullDataDir() .. "/screenshots"
            util.makePath(dir)
            local to = dir .. "/MoodyShelf " .. util.getSafeFilename(b.title, nil, 60) .. os.date(" %Y-%m-%d %H%M%S") .. ".png"
            local bgr = require("device"):hasBGRFrameBuffer()
            pcall(function()
                local BB, out = require("ffi/blitbuffer"), bb
                if not bgr and bb:getType() == BB.TYPE_BBRGB32 then -- nothing see-through in the file
                    out = BB.new(bb:getWidth(), bb:getHeight(), BB.TYPE_BBRGB24)
                    out:blitFrom(bb, 0, 0, 0, 0, bb:getWidth(), bb:getHeight())
                end
                out:writePNG(to, bgr)
                if out ~= bb then out:free() end
            end)
            if (require("libs/libkoreader-lfs").attributes(to, "size") or 0) == 0 then info("The picture could not be saved.") return false end
            path = to
            return true
        end
        local buttons = { { text = "Save to screenshots", on = true, callback = function(page)
            if path or not save() then return end
            page.buttons[1] = { text = "Saved", enabled = false }
            page:update()
            toast("Saved to KOReader's screenshots")
        end } }
        local sender = Files.localSend(app.ui)
        if sender then buttons[2] = { text = "Send", callback = function(page)
            if save() then page:onLeave(); sender:showFileSendFlow(path) end
        end } end
        buttons[#buttons + 1] = { text = "Close", callback = function(page) page:onLeave() end }
        Lock.share(bb, buttons)
    end)
end

-- ---- Goodreads, Fable and the rest: done by their own plugins, opened from here
local SERVICES = { { "goodreads", "Goodreads" }, { "fable", "Fable" }, { "storygraph", "StoryGraph" }, { "hardcover", "Hardcover" }, { "pagebound", "Pagebound" }, { "librarything", "LibraryThing" } }
local SIGN_IN = {
    goodreads = "Goodreads has no sign-in for other apps. It only works with a cookie copied from your browser on a computer.",
    fable = "Sign in with your Fable email and password.",
    storygraph = "Sign in with your StoryGraph email and password.",
    hardcover = "Hardcover shows a code here that you confirm on your phone or computer.",
}
local function try(fn, ...) local res = { pcall(fn, ...) }; if res[1] then return res[2] end end
-- { { name, ready, linked, menu(), send(), link() }, ... } or nil when there is no such plugin.
function A.trackers(ui)
    if not ui then return end
    local out = {}
    local shelf = loaded(ui, "shelfsync")
    local engines = shelf and type(shelf.engines) == "table" and shelf.engines or {}
    local single = { goodreads = { loaded(ui, "goodreads"), "Goodreads" }, storygraph = { loaded(ui, "storygraph"), "StoryGraph" }, hardcover = { loaded(ui, "hardcoverappsync"), "Hardcover" } }
    for i, s in ipairs(SERVICES) do
        local id, name = s[1], s[2]
        local engine, e = engines[id], nil
        if type(engine) == "table" and type(engine.menu) == "table" and engine.menu.mainMenu then
            e = { name = name, id = id, ready = try(engine.isActive, engine) and true or false, linked = try(engine.settings.bookLinked, engine.settings) and true or false,
                menu = function() return engine.menu:mainMenu() end,
                send = id ~= "librarything" and function() engine:onUpdateProgress() end or nil, link = function() engine:onLink() end }
        end
        local p = single[id] and single[id][1]
        if p and p.menu and p.menu.mainMenu and not (e and e.ready) then
            local prefix = single[id][2]
            local ready = true
            if p._hasSession then ready = try(p._hasSession, p) and true or false end
            e = { name = name, id = id, own = true, ready = ready, linked = p.settings and p.settings.bookLinked and try(p.settings.bookLinked, p.settings) and true or false,
                menu = function() return p.menu:mainMenu() end,
                send = function() (p["on" .. prefix .. "UpdateProgress"] or p["on" .. prefix .. "SyncProgress"])(p) end, link = function() p["on" .. prefix .. "Link"](p) end }
        end
        if e and (i <= 4 or e.ready) then out[#out + 1] = e end
    end
    if #out == 0 then return end
    out.shelf = shelf
    return out
end
-- The plugin's own menu, by itself, in KOReader's menu window.
local function openMenu(ui, item, name)
    local ok, err = pcall(function()
        local table_ = item.sub_item_table or item.sub_item_table_func and item.sub_item_table_func()
        local tab = { icon = "appbar.tools" }
        for i, it in ipairs(table_) do tab[i] = it end
        local holder = require("ui/widget/container/centercontainer"):new{ covers_header = true, ignore = "height", dimen = Screen:getSize() }
        local menu = require("ui/widget/touchmenu"):new{ width = Screen:getWidth(), last_index = 1, tab_item_table = { tab }, show_parent = holder }
        menu.close_callback = function() UIManager:close(holder) end
        holder[1] = menu
        UIManager:show(holder)
    end)
    if not ok then
        require("logger").warn("MoodyShelf:", name, err)
        info(name .. " could not be opened from here. You'll find it in KOReader's menu, under Tools.")
    end
end
local function online(fn)
    require("ui/network/manager"):runWhenConnected(function()
        local ok, err = pcall(fn)
        if not ok then require("logger").warn("MoodyShelf: update:", err); info("That didn't work. Please try it from the plugin's own menu, under Tools.") end
    end)
end
function A.updateOn(app)
    local ui = app.ui
    local all = A.trackers(ui)
    if not all then
        return info("To update Goodreads, Fable, StoryGraph or Hardcover from here, add the free ShelfSync plugin to KOReader:\n\ngithub.com/Lyfts/ShelfSync\n\nThis button finds it by itself after a restart.")
    end
    local f = reading(ui)
    local d
    local function close(fn) return function() UIManager:close(d); fn() end end
    local rows, ready = {}, 0
    local function one(e)
        if not e.ready then
            return Popup.confirm((SIGN_IN[e.id] or "You need to sign in to " .. e.name .. " first.") .. "\n\nIf you are signed in already, check that " .. e.name .. " is switched on in its menu.", "Open " .. e.name, function() openMenu(ui, e.menu(), e.name) end)
        end
        local m
        local function go(fn) return function() UIManager:close(m); fn() end end
        local own = {}
        if e.linked and e.send then own[1] = { { text = "Send my progress (" .. (f.percent or "") .. ")", callback = go(function() online(e.send) end) } }
        elseif not e.linked then own[1] = { { text = "Find this book on " .. e.name, callback = go(function() online(e.link) end) } } end
        own[#own + 1] = { { text = e.linked and "Status, rating and more" or "All options", callback = go(function() openMenu(ui, e.menu(), e.name) end) } }
        own[#own + 1] = { { text = "Close", on = true, callback = function() UIManager:close(m) end } }
        m = Popup.menu{ title = e.name, facts = { e.linked and "This book is linked" or "This book isn't linked yet" }, buttons = own }
    end
    for _, e in ipairs(all) do
        if e.ready and e.linked and e.send and not e.own then ready = ready + 1 end
        rows[#rows + 1] = { { text = e.name .. (not e.ready and "  ·  sign in" or e.linked and "  ·  linked" or "  ·  not linked yet"), callback = close(function() one(e) end) } }
    end
    if ready > 1 and all.shelf and all.shelf.onShelfSyncUpdateAllProgress then
        table.insert(rows, 1, { { text = "Send my progress to all linked", callback = close(function() online(function() all.shelf:onShelfSyncUpdateAllProgress() end) end) } }) end
    rows[#rows + 1] = { { text = "Close", on = true, callback = function() UIManager:close(d) end } }
    d = Popup.menu{ title = "Update on…", facts = { (f.title or "This book") .. (f.percent and ", " .. f.percent or "") }, buttons = rows }
end

-- ---------------------------------------------------------------- review
function A.review(app, b)
    local d
    d = Popup.input{ title = "My review of \"" .. b.title .. "\"", input = b.review or "", input_hint = "What did you think of it?", allow_newline = true,
        text_height = Screen:scaleBySize(b.review and 260 or 160), buttons = { {
            { text = "Close", id = "close", callback = function() UIManager:close(d) end },
            { text = "Save", callback = function()
                Files.setReview(b, Core.trim(d:getInputText()), app.ui)
                UIManager:close(d)
                toast("Review saved")
                app:reload()
            end } } } }
    UIManager:show(d)
    if not b.review then d:onShowKeyboard() end -- a written one can be read first; tap it to edit
end

-- ---------------------------------------------------------------- details
local DETAILS = { { "title", "Title" }, { "authors", "Author", "One name per line" }, { "keywords", "Tags", "Romance, Fantasy" }, { "language", "Language", "en" }, { "description", "Synopsis" } }
local ONLY_FILE = { keywords = true, language = true }
function A.details(app, b)
    list("Edit details", function(update)
        local now, mine = Files.details(b)
        local rows = { { head = true, text = b.title } }
        local function done(props)
            local ok, err = Files.edit(b, props)
            if not ok then return info(err) end
            app:reload()
            b = again(b) or b
            update()
        end
        for _, f in ipairs(DETAILS) do
            if b.file or not ONLY_FILE[f[1]] then
                local key, value = f[1], now[f[1]]
                value = plain(value)
                rows[#rows + 1] = { text = f[2] .. (mine[key] and "  (changed)" or ""), mandatory = value ~= "" and value:gsub("%s*\n%s*", ", ") or "–", callback = function()
                    local d
                    local buttons = { { text = "Cancel", id = "close", callback = function() UIManager:close(d) end } }
                    if mine[key] then buttons[2] = { text = "Undo change", callback = function() UIManager:close(d); done({ [key] = false }) end } end
                    buttons[#buttons + 1] = { text = "Save", callback = function()
                        local v = Core.trim(d:getInputText())
                        if v == "" then return toast("Please write something") end
                        UIManager:close(d)
                        if v ~= value then done({ [key] = v }) end
                    end }
                    d = Popup.input{ title = f[2], input = value, input_hint = f[3], allow_newline = key == "authors" or key == "description" or key == "keywords",
                        text_height = key == "description" and Screen:scaleBySize(180) or nil, buttons = { buttons } }
                    UIManager:show(d)
                    d:onShowKeyboard()
                end }
            end
        end
        rows[#rows + 1] = { text = "Series", mandatory = b.series and b.series .. (b.series_n and " #" .. b.series_n or "") or "–", callback = function()
            A.setSeries(setmetatable({ reload = function() app:reload(); b = again(b) or b; update() end }, { __index = app }), b) end }
        if b.file then
            local custom = require("docsettings"):findCustomCoverFile(b.file)
            local function cover(image)
                if not Files.setCover(b, image) then return info("That picture could not be used.") end
                app:reload(); update()
            end
            rows[#rows + 1] = { text = "Cover", mandatory = custom and "My picture" or "From the book", callback = function()
                local function pick()
                    A.pickPath{ title = "Choose a picture", files = { png = 1, jpg = 1, jpeg = 1 }, cb = cover }
                end
                if not custom then return pick() end
                choose("Cover", { { "pick", "Choose another picture" }, { "own", "Back to the book's own cover" } }, nil, function(v) if v == "pick" then pick() else cover(nil) end end)
            end }
        end
        rows[#rows + 1] = { note = true, text = b.file and "Changes show up everywhere in KOReader. The book file itself isn't touched." or "This book isn't on your device, so changes are kept in MoodyShelf." }
        return rows
    end)
end

function A.refreshBook(app, b)
    local function go()
        toast("Reading the book's details…")
        Files.refresh(b, function(ok, err)
            app:reload()
            if ok then toast("Details refreshed") else info(err) end
        end)
    end
    if not Files.customized(b) then return go() end
    choose("You changed some of this book's details", { { "keep", "Keep my changes, refresh the rest" }, { "drop", "Undo my changes and refresh" } }, nil, function(v)
        if v == "drop" then Files.dropEdits(b) end
        go()
    end)
end

-- ---------------------------------------------------------------- statistics
function A.bookStats(app, b)
    local st = Files.stats(b)
    list("Statistics", function()
        local rows = { { cover = b, text = b.title, sub = table.concat(b.authors or {}, ", ") } }
        local function fact(name, v) if v then rows[#rows + 1] = { text = name, mandatory = v } end end
        local done = b.status == "finished"
        if b.status == "reading" or b.status == "dnf" then fact("Progress", math.floor(Data.progress(b) * 100 + 0.5) .. "%") end
        fact("Pages", b.pages and tostring(b.pages))
        if #st.days == 0 then
            fact("Finished", done and b.finished_on and day(b.finished_on))
            rows[#rows + 1] = { note = true, text = "KOReader has no reading time for this book." }
            return rows
        end
        fact("Time read", duration(st.secs))
        fact("Days read", tostring(#st.days))
        fact("Average on a reading day", duration(st.secs / #st.days))
        if st.pages > 0 and st.secs > 0 then
            fact("Pace", math.floor(st.pages / (st.secs / 3600) + 0.5) .. " pages an hour")
            local left = b.pages and b.status == "reading" and math.floor(b.pages * (1 - Data.progress(b)))
            if left and left > 0 then fact("Time left, about", duration(left * st.secs / st.pages)) end
        end
        fact("Started", day(st.first))
        if done then fact("Finished", day(b.finished_on or st.last)) else fact("Last read", day(st.last)) end
        rows[#rows + 1] = { head = true, text = "Day by day" }
        local most = 1
        for _, e in ipairs(st.days) do most = math.max(most, e.secs) end
        for _, e in ipairs(st.days) do
            rows[#rows + 1] = { h = S(34), draw = function(c, x, y, w, h)
                local t = c.theme
                local tw, th = c:measure("Sep 30, 2026", 13)
                local text = duration(e.secs) .. "  ·  " .. e.pages .. (e.pages == 1 and " page" or " pages")
                local rw = c:measure("10h 00m  ·  999 pages", 13)
                c:text(day(e.d), x, y + (h - th) / 2, { size = 13, color = t.text })
                c:text(text, x, y + (h - th) / 2, { size = 13, color = t.muted, align = "right", w = w })
                local bx, bw = x + tw + S(12), w - tw - rw - S(24)
                c:rrect(bx, y + h / 2 - S(4), bw, S(8), S(4), Theme.mix(t.card, t.border, 0.3))
                c:rrect(bx, y + h / 2 - S(4), math.max(S(8), bw * e.secs / most), S(8), S(4), t.accent)
            end }
        end
        return rows
    end)
end

-- ---------------------------------------------------------------- move and delete
local function each(books, fn)
    local n, err = 0, nil
    for _, b in ipairs(books) do
        local ok, why = fn(b)
        if ok then n = n + 1 else err = b.title .. ": " .. (why or "?") end
    end
    return n, err
end
local function refreshBrowser()
    local FM = require("apps/filemanager/filemanager").instance
    if FM and FM.onRefresh then pcall(FM.onRefresh, FM) end
end
local function howMany(n) return n .. (n == 1 and " book" or " books") end

function A.moveBooks(app, books, after)
    local at = books[1].file:match("^(.*)/[^/]*$")
    A.pickPath{ title = "Move " .. (#books == 1 and "the book" or howMany(#books)) .. " to…", button = "Move here", path = at, cb = function(folder)
        local function go()
            local n, err = each(books, function(b) return Files.move(b, folder) end)
            refreshBrowser()
            if after and n > 0 then after() end
            app:reload()
            if err then info((n > 0 and howMany(n) .. " moved.\n\n" or "") .. err) else toast(#books == 1 and "Moved to " .. folder:gsub(".*/", "") or howMany(n) .. " moved") end
        end
        local lib = Data.libraryDir():gsub("(.)/$", "%1")
        if (folder .. "/"):sub(1, #lib + 1) ~= lib .. "/" and lib ~= "/" then
            return confirm("That folder is outside your library folder, so MoodyShelf won't show " .. (#books == 1 and "this book" or "these books") .. " any more unless you've read " .. (#books == 1 and "it" or "them") .. ".\n\nMove anyway?", "Move", go)
        end
        go()
    end }
end

function A.deleteBooks(app, books, after)
    local one = #books == 1
    confirm((one and "Delete \"" .. books[1].title .. "\" from your device?" or "Delete these " .. howMany(#books) .. " from your device?")
        .. "\n\n" .. (one and "The file, with its highlights and notes, is gone for good." or "The files, with their highlights and notes, are gone for good.")
        .. " Books you've read stay in your MoodyShelf history.", "Delete", function()
        local n, err = each(books, Files.delete)
        refreshBrowser()
        if after and n > 0 then after() end
        app:reload()
        if err then info((n > 0 and howMany(n) .. " deleted.\n\n" or "") .. err) else toast(one and "Book deleted" or howMany(n) .. " deleted") end
    end)
end

-- ---------------------------------------------------------------- several books
function A.picked(app)
    local books, files, seen = {}, {}, app.picked and app.picked.keys or {}
    for _, b in ipairs(Data.books) do
        if seen[b.key] then
            books[#books + 1] = b
            if b.file then files[#files + 1] = b end
        end
    end
    if #books == 0 then return toast("Tap the books you want first") end
    local d
    local function stop() app.picked = nil end
    local function act(fn) return function() UIManager:close(d); for _, b in ipairs(books) do fn(b) end; stop(); app:reload() end end
    local function later(fn) return function() UIManager:close(d); fn() end end
    local all_fav, all_tbr = true, true
    for _, b in ipairs(books) do all_fav, all_tbr = all_fav and b.fav, all_tbr and b.tbr end
    local status = {}
    for i, s in ipairs(STATUS) do status[i] = { text = s[2], callback = act(function(b) if b.status ~= s[1] then Data.setStatus(b, s[1], app.ui) end end) } end
    local rows = { status,
        { { text = all_fav and "Not a favorite" or "Favorite", callback = act(function(b) Store.setBook(b.key, "fav", not all_fav) end) },
          { text = all_tbr and "Take off TBR" or "Add to TBR", callback = act(function(b) if all_tbr or b.status ~= "finished" and b.status ~= "dnf" then Data.setTBR(b, not all_tbr) end end) } },
        { { text = "Spines", callback = act(function(b) Store.setBook(b.key, "view", "spine"); Store.set("shelf_style", "custom") end) },
          { text = "Covers", callback = act(function(b) Store.setBook(b.key, "view", "cover"); Store.set("shelf_style", "custom") end) },
          { text = "Lying flat", callback = act(function(b) Store.setBook(b.key, "view", "flat"); Store.set("shelf_style", "custom") end) } } }
    if #files > 0 then rows[#rows + 1] = { { text = "Collections", callback = later(function() A.bookCollections(app, files) end) }, { text = "Move to folder", callback = later(function() A.moveBooks(app, files, stop) end) } } end
    rows[#rows + 1] = { { text = "Remove from history", callback = later(function()
        confirm("Remove " .. howMany(#books) .. " from your reading history?\n\nThe book files stay on your device, and you can undo this under Tools > MoodyShelf > Reading history.", "Remove", function()
            local n, err = each(books, function(b)
                if b.status == "unread" and not b.imported then return true end
                return Data.removeFromHistory(b, app.ui)
            end)
            stop()
            app:reload()
            if err then info(err) else toast(howMany(n) .. " removed from history") end
        end) end) } }
    if #files > 0 then rows[#rows + 1] = { { text = "Delete from device", callback = later(function() A.deleteBooks(app, files, stop) end) } } end
    rows[#rows + 1] = { { text = "Close menu", on = true, callback = function() UIManager:close(d) end } }
    d = Popup.menu{ title = howMany(#books) .. " selected", facts = #files < #books and { #files .. " of them on this device" } or nil, buttons = rows }
end

-- ---------------------------------------------------------------- decorations
-- Decorations side by side, each with its name. chosen(d): framed. tap(d)
local PER_ROW = 5
local function decoGrid(rows, items, chosen, tap)
    for i = 1, #items, PER_ROW do
        rows[#rows + 1] = { h = S(112), draw = function(c, x, y, w, h)
            local t, gap = c.theme, S(8)
            local cw = math.floor((w - (PER_ROW - 1) * gap) / PER_ROW)
            local _, th = c:measure("Ag", 11)
            for k = 0, PER_ROW - 1 do
                local d = items[i + k]
                if not d then break end
                local cx, on = x + k * (cw + gap), chosen and chosen(d)
                local room = h - th - S(18)
                if on then
                    c:rrect(cx, y + S(2), cw, h - S(6), S(8), Theme.mix(t.card, t.accent, 0.18))
                    c:border(cx, y + S(2), cw, h - S(6), S(2), S(8), Theme.resolve(t, "btn"))
                end
                local q = math.min(room / d.h, (cw - S(16)) / d.w)
                local dw, dh = math.max(1, math.floor(d.w * q)), math.max(1, math.floor(d.h * q))
                Deco.draw(c, d, cx + (cw - dw) / 2, y + S(8) + room, dw, dh)
                c:text(d.name, cx + S(3), y + room + S(9), { size = 11, bold = on, align = "center", w = cw - S(6), color = t.text })
                c:zone(cx - gap / 2, y, cw + gap, h, function() tap(d) end)
            end
        end }
    end
end
-- Every decoration there is, theme by theme.
local function allDecos(rows, style, mine, chosen, tap)
    if mine then
        local own = {}
        for _, d in ipairs(Deco.own(style)) do if not d.bad then own[#own + 1] = d end end
        if #own > 0 then
            rows[#rows + 1] = { head = true, text = "My own" }
            decoGrid(rows, own, chosen, tap)
        end
    end
    for _, t in ipairs(Deco.themes(style)) do
        if mine or t.style ~= style then
            rows[#rows + 1] = { head = true, text = t.name }
            decoGrid(rows, Deco.built(t.style), chosen, tap)
        end
    end
end
-- Add decorations of other themes to this one.
function A.guestDecos(app, update)
    local style = Store.theme().style
    list("From other themes", function(again)
        local rows = { { note = true, text = "Tap the ones you want on your shelves with this theme." } }
        allDecos(rows, style, false, function(d) return Deco.isGuest(style, d.id) end, function(d)
            Deco.invite(style, d.id, not Deco.isGuest(style, d.id))
            app:refresh(); again()
        end)
        return rows
    end, update)
end
-- One decoration on the shelf, held down.
function A.decoration(app, spot, d)
    if not spot then return A.decorations(app) end
    Deco.trading = nil
    local p
    local function put(id) Deco.put({ [spot] = id }); app:refresh() end
    local function later(fn) return function() UIManager:close(p); fn() end end
    local rows = {
        { { text = "Swap it for another one", on = true, callback = later(function()
            local page
            page = list("Put here instead", function()
                local o = {}
                allDecos(o, Store.theme().style, true, function(x) return x.id == d.id end, function(x) UIManager:close(page); put(x.id) end)
                return o
            end)
        end) } },
        { { text = "Trade places", callback = later(function()
            Deco.trading = { spot = spot, id = d.id }
            app:refresh()
            toast("Now tap the one to trade with")
        end) }, { text = "Keep this spot empty", callback = later(function() put("none") end) } },
    }
    if Deco.at(spot) then rows[#rows + 1] = { { text = "Back to the usual one", callback = later(function() put(false) end) } } end
    rows[#rows + 1] = { { text = "All decorations…", callback = later(function() A.decorations(app) end) }, { text = "Close menu", callback = function() UIManager:close(p) end } }
    p = Popup.menu{ title = d.name, buttons = rows }
end
function A.tradeDeco(app, spot, d)
    local first = Deco.trading
    Deco.trading = nil
    if first and first.spot ~= spot then Deco.put({ [first.spot] = d.id, [spot] = first.id }) end
    app:refresh()
end

function A.decorations(app)
    list("Decorations", function(update)
        local style = Store.theme().style
        local function option(name, key, default, options)
            local now = Store.get(key, default)
            local label
            for _, o in ipairs(options) do if o[1] == now then label = o[2] end end
            return { text = name, mandatory = label, callback = function() choose(name, options, now, function(v) Store.set(key, v); app:refresh(); update() end) end }
        end
        local rows = {
            option("Shelves with decorations", "deco_shelves", "other", { { "none", "None" }, { "other", "Every other shelf" }, { "every", "Every shelf" } }),
            option("Decorations on each of them", "deco_count", 1, { { 1, "One" }, { 2, "Two" }, { 3, "Three" }, { 4, "Four" } }),
            option("Size", "deco_size", "normal", { { "small", "Small" }, { "normal", "Normal" }, { "large", "Large" } }),
            option("Use", "deco_from", "both", { { "both", "The theme's and my own" }, { "theme", "The theme's" }, { "mine", "Only my own" } }),
        }
        local off = Store.get("deco_off", {})
        local function item(d)
            local function switch()
                off[d.id] = not off[d.id] or nil
                Store.set("deco_off", off)
                app:refresh(); update()
            end
            rows[#rows + 1] = { h = S(66), draw = function(c, x, y, w, h)
                local dw, dh = d.w, d.h
                local k = math.min((h - S(10)) / dh, S(80) / dw)
                if not d.bad then Deco.draw(c, d, x + (S(80) - dw * k) / 2, y + h - S(5), math.max(1, math.floor(dw * k)), math.max(1, math.floor(dh * k))) end
                local _, th = c:measure("Ag", 16)
                local hidden = off[d.id] or d.bad
                c:text(d.name, x + S(92), y + (h - th) / 2, { size = 16, color = hidden and c.theme.muted or c.theme.text, w = w - S(200) })
                c:text(d.bad or off[d.id] and "hidden" or "✓", x, y + (h - th) / 2, { size = 14, color = c.theme.muted, align = "right", w = w })
                c:rect(x, y + h - 1, w, 1, Theme.mix(c.theme.card, c.theme.border, 0.45))
                if not d.bad then c:zone(x, y, w, h, switch) end
            end }
        end
        rows[#rows + 1] = { text = "Add from other themes", more = true, mandatory = #Deco.guests(style) > 0 and #Deco.guests(style) .. " added" or nil, callback = function() A.guestDecos(app, update) end }
        if Deco.arranged() then
            rows[#rows + 1] = { text = "Put everything back in its usual place", callback = function()
                Popup.ask({ text = "Undo all the swaps and empty spots you made with this theme?", ok_text = "Put back", ok_callback = function() Deco.put(nil); app:refresh(); update() end })
            end }
        end
        rows[#rows + 1] = { note = true, text = "Hold a decoration on your shelf to swap it, move it or take it away." }
        rows[#rows + 1] = { head = true, text = Theme.byStyle(style) and Theme.byStyle(style).name or "Theme" }
        for _, d in ipairs(Deco.built(style)) do item(d) end
        if #Deco.guests(style) > 0 then
            rows[#rows + 1] = { head = true, text = "From other themes" }
            local here = {}
            for _, id in ipairs(Deco.guests(style)) do here[#here + 1] = Deco.find(id) end
            decoGrid(rows, here, function() return true end, function(d) Deco.invite(style, d.id, false); app:refresh(); update() end)
            rows[#rows + 1] = { note = true, text = "Tap one to send it back to its own theme." }
        end
        rows[#rows + 1] = { head = true, text = "My own" }
        local own = Deco.own(style)
        for _, d in ipairs(own) do item(d) end
        if #own == 0 then rows[#rows + 1] = { note = true, text = "None yet." } end
        rows[#rows + 1] = { text = "How to add your own", more = true, callback = function()
            info("Copy .png pictures into this folder, then open this page again:\n\n" .. Deco.folder()
                .. "\n\nPictures with a see-through background look best. For a picture that only belongs to this theme, make a folder named \"" .. style .. "\" in there and put it inside.") end }
        return rows
    end, function() app:refresh() end) -- pictures may have been added
end
end
