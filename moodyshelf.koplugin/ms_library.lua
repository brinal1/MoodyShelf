--[[ Folders, collections, recent books and ways to get new ones, as pages in the theme's look. ]]
local Device = require("device")
local DocumentRegistry = require("document/documentregistry")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")

local Core = require("ms_core")
local Data = require("ms_data")
local Files = require("ms_files")
local Page = require("ms_page")
local Popup = require("ms_popup")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")
local S = require("ms_canvas").S

return function(A, H)
local ask, info, toast, choose = H.ask, Popup.info, Popup.note, Popup.choose

local function many(n, one) return n .. " " .. one .. (n == 1 and "" or "s") end

-- ---------------------------------------------------------------- parts of a page
-- A row of small buttons: { text, tap, on }
local function pills(list)
    return { h = S(50), draw = function(c, x, y, w, h)
        local t = c.theme
        local gap, total = S(8), 0
        local size = 13
        for _, p in ipairs(list) do total = total + c:measure(p.text, size) + S(32) + gap end
        if total > w then size = 11 end
        local at = x
        for _, p in ipairs(list) do
            local tw, th = c:measure(p.text, size, { bold = p.on })
            local pw, ph = tw + S(size == 11 and 22 or 32), th + S(13)
            local py = y + (h - ph) / 2
            local ink = require("ms_art").button(c, at, py, pw, ph, p.on, true)
            c:text(p.text, at, py + S(6), { size = size, bold = p.on, align = "center", w = pw, color = ink })
            c:zone(at - gap / 2, y, pw + gap, h, p.tap)
            at = at + pw + gap
        end
    end }
end
local function folderRow(name, note, icon, tap, hold)
    return { h = S(54), draw = function(c, x, y, w, h)
        local t = c.theme
        require("ms_art").icon(c, icon, x + S(18), y + h / 2, S(34))
        local _, th = c:measure("Ag", 16)
        local nw = note and c:text(note, x, y + (h - th) / 2 + S(2), { size = 13, color = t.muted, align = "right", w = w }) or 0
        c:text(name, x + S(42), y + (h - th) / 2, { size = 16, color = t.text, w = w - S(54) - nw })
        c:rect(x, y + h - 1, w, 1, Theme.mix(t.card, t.border, 0.45))
        c:zone(x - S(10), y, w + S(20), h, tap, hold or tap)
    end }
end
local function about(b)
    if b.status == "reading" then return b.percent and math.floor(b.percent * 100 + 0.5) .. "%" or "reading" end
    if b.status == "finished" then return b.rating and string.rep("★", b.rating) or "read" end
    return b.status == "dnf" and "did not finish" or b.tbr and "on your TBR" or nil
end
-- Books as covers or as a list. app: how they are opened; hold: what a long press does instead of the menu.
local COLUMNS = 4
local function bookRows(app, books, hold)
    local rows = {}
    if Store.get("list_view", "covers") == "list" then
        for _, b in ipairs(books) do
            local sub = { table.concat(b.authors or {}, ", "), about(b) }
            if sub[1] == "" then table.remove(sub, 1) end
            rows[#rows + 1] = { cover = b, text = b.title, sub = table.concat(sub, "  ·  "), callback = function() app:openBook(b) end, hold = function() if hold then hold(b) else app:bookOptions(b) end end }
        end
        return rows
    end
    for i = 1, #books, COLUMNS do
        rows[#rows + 1] = { h = S(206), draw = function(c, x, y, w, h)
            local t, gap = c.theme, S(14)
            local cw = math.floor((w - (COLUMNS - 1) * gap) / COLUMNS)
            local _, th = c:measure("Ag", 11)
            local ch = math.min(math.floor(cw * 1.5), math.floor(h - 2 * th - S(18)))
            local iw = math.floor(ch / 1.5)
            for k = 0, COLUMNS - 1 do
                local b = books[i + k]
                if not b then break end
                local cx = x + k * (cw + gap)
                Shelf.cover(c, b, cx + (cw - iw) / 2, y + S(6), iw, ch, { tap = false })
                c:paragraph(b.title, cx, y + S(9) + ch, cw, 2, { size = 11, color = t.text, align = "center" })
                c:zone(cx - gap / 2, y, cw + gap, h, function() app:openBook(b) end, function() if hold then hold(b) else app:bookOptions(b) end end)
            end
        end }
    end
    return rows
end
local function viewPill(update)
    local covers = Store.get("list_view", "covers") == "covers"
    return { text = covers and "View: Covers" or "View: List", tap = function() Store.set("list_view", covers and "list" or "covers"); update() end }
end

-- An app that also keeps this page up to date, and leaves it when a book is opened.
local function throughPage(app, get)
    return setmetatable({
        reload = function() app:reload(); get():update() end,
        refresh = function() app:refresh(); get():update() end,
        openBook = function(_, b)
            if not b.file then return A.book(app, b) end
            UIManager:close(get())
            app:openBook(b)
        end,
        bookOptions = function(self, b) A.book(self, b) end,
        root = app.root or app, close_page = function() UIManager:close(get()) end,
    }, { __index = app })
end

-- ---------------------------------------------------------------- folders
local function realFolder(p) return p and lfs.attributes(p, "mode") == "directory" and (ffiUtil.realpath(p) or p) or nil end
local function top() return realFolder(Data.libraryDir()) or "/" end
local function parent(p) local up = p:match("^(.*)/[^/]+$") return up and (up == "" and "/" or up) or nil end
local function join(dir, name) return (dir == "/" and "" or dir) .. "/" .. name end
local function short(p)
    local lib = top()
    if p == lib then return "My library" end
    return p == "/" and "/" or p:gsub(".*/", "")
end
-- Folders and files in one place. want(path) says which files count.
local function read(dir, want, all) -- all: hidden ones too
    local dirs, files = {}, {}
    local ok, iter, obj = pcall(lfs.dir, dir)
    if ok then
        for name in iter, obj do
            if name ~= "." and name ~= ".." and (all or name:sub(1, 1) ~= ".") and not name:find("%.sdr$") then
                local path = join(dir, name)
                local mode = lfs.attributes(path, "mode")
                if mode == "directory" then dirs[#dirs + 1] = path elseif mode == "file" and want(path) then files[#files + 1] = path end
            end
        end
    end
    local function low(a, b) return a:lower() < b:lower() end
    table.sort(dirs, low); table.sort(files, low)
    return dirs, files
end
local function isBook(path) return DocumentRegistry:hasProvider(path) end
local function byFile()
    local out = {}
    for _, b in ipairs(Data.ensure().books) do if b.file then out[ffiUtil.realpath(b.file) or b.file] = b end end
    return out
end
-- A file MoodyShelf doesn't count as one of your books (another folder, a second copy, a picture).
local function stranger(path)
    local title, authors = Data.quickLook(path)
    return { file = path, title = title, author = authors or "", authors = Core.splitAuthors(authors or ""), key = "file:" .. path, genres = {}, moods = {}, status = "unread", stranger = true }
end

local function strangerMenu(app, b)
    local d
    local function later(fn) return function() UIManager:close(d); fn() end end
    d = Popup.menu{ title = b.title, facts = { b.file:gsub(".*/", "") }, buttons = {
        { { text = "Open", callback = later(function() app:openBook(b) end) } },
        { { text = "Move to folder", callback = later(function() A.moveBooks(app, { b }) end) }, { text = "Delete", callback = later(function() A.deleteBooks(app, { b }) end) } } } }
end

-- ---- all folders at once, as a tree
local function deviceRoot()
    local home, lib = realFolder(Device.home_dir), top()
    if home and home ~= "/" and (lib == home or lib:sub(1, #home + 1) == home .. "/") then return home end
    return lib
end
local function placeName(p) return p == realFolder(Device.home_dir) and "My " .. (Device:isKobo() and "Kobo" or "device") or short(p) end
-- Every folder below dir: { path, name, depth, own = books in it, total = with those further down, kids }
local function tree(dir, all)
    local out, left = {}, 1500
    local function walk(path, depth)
        left = left - 1
        local dirs, files = read(path, isBook, all)
        local node = { path = path, name = depth == 0 and placeName(path) or path:gsub(".*/", ""), depth = depth, own = #files, total = #files, kids = #dirs }
        out[#out + 1] = node
        if depth < 8 then
            for _, d in ipairs(dirs) do
                if left <= 0 then break end
                -- a link that leads elsewhere could go round in circles
                if lfs.symlinkattributes(d, "mode") ~= "link" then node.total = node.total + walk(d, depth + 1).total end
            end
        end
        return node
    end
    walk(dir, 0)
    return out
end
local function treeRow(n, folded, here, fold, tap, hold)
    return { h = S(46), draw = function(c, x, y, w, h)
        local t, step = c.theme, S(20)
        local cy, line = y + h / 2, Theme.mix(t.card, t.border, 0.6)
        for i = 1, n.depth do c:rect(x + (i - 1) * step + S(9), y, S(1), h, line) end
        local at = x + n.depth * step
        if n.kids > 0 then
            local a, b = S(5), S(3)
            local mx = at + S(9)
            c:rrect(mx - S(9), cy - S(9), S(18), S(18), S(9), t.card)
            c:stroke(folded and { { mx - b, cy - a }, { mx + b, cy }, { mx - b, cy + a } } or { { mx - a, cy - b }, { mx, cy + b }, { mx + a, cy - b } }, false, S(2), t.accent)
        end
        require("ms_art").icon(c, "folders", at + S(35), cy, S(28))
        local _, th = c:measure("Ag", 15)
        local note = n.total > 0 and many(n.total, "book") or n.kids > 0 and many(n.kids, "folder") or "no books"
        local nw = c:text(note, x, cy - th / 2 + S(1), { size = 12, color = t.muted, align = "right", w = w })
        c:text(n.name, at + S(56), cy - th / 2, { size = 15, bold = here, color = n.total > 0 and t.text or t.muted, w = w - (at - x) - S(66) - nw })
        c:rect(at + S(56), y + h - 1, w - (at - x) - S(56), 1, Theme.mix(t.card, t.border, 0.3))
        c:zone(at + S(24), y, w - (at - x) - S(24) + S(10), h, tap, hold)
        if n.kids > 0 then c:zone(at - S(10), y, S(34), h, fold) end
    end }
end
local function sizeOf(path)
    local b = lfs.attributes(path, "size") or 0
    return b >= 1048576 and ("%.1f MB"):format(b / 1048576) or b >= 1024 and ("%d KB"):format(b / 1024) or b .. " bytes"
end
local folds = {} -- folded by a tap, until KOReader closes
local asked = {} -- folders whose unknown books were read

-- The way around in KOReader's own file browser: folders that open up in place. go(path) shows one there.
function A.browse(now, go)
    local page
    now = realFolder(now) or top()
    local root = deviceRoot()
    if now ~= root and now:sub(1, #root + 1) ~= (root == "/" and "/" or root .. "/") then root = "/" end
    local open = { [root] = true }
    local p = now
    while p and p ~= root do open[p] = true; p = parent(p) end
    local function pick(path) UIManager:close(page); go(path) end
    page = H.list("Browse folders", function(update)
        local all = Store.get("folder_all", false)
        local bar = {}
        local up = parent(now)
        if up then bar[1] = { text = "Up one folder", tap = function() pick(up) end } end
        bar[#bar + 1] = { text = "My library", tap = function() pick(top()) end }
        if deviceRoot() ~= "/" then bar[#bar + 1] = { text = root == "/" and (deviceRoot() == top() and "Only my library" or placeName(deviceRoot())) or "Whole device", tap = function()
            root = root == "/" and deviceRoot() or "/"
            open[root] = true
            page.page = 1
            update()
        end } end
        bar[#bar + 1] = { text = all and "Hidden: shown" or "Hidden: off", tap = function() Store.set("folder_all", not all); update() end }
        local rows = { pills(bar) }
        local function walk(path, depth)
            local dirs, files = read(path, isBook, all)
            local node = { name = path == root and (path == "/" and "Whole device" or placeName(path)) or path:gsub(".*/", ""), depth = depth, total = #files, kids = #dirs }
            rows[#rows + 1] = treeRow(node, not open[path], path == now, function() open[path] = not open[path] or nil; update() end, function() pick(path) end)
            if open[path] and #rows < 1500 then for _, d in ipairs(dirs) do walk(d, depth + 1) end end
        end
        walk(root, 0)
        rows[#rows + 1] = { note = true, text = "Tap an arrow to open a folder up, or its name to go there. You're in the bold one." }
        return rows
    end)
    return page
end

function A.folders(app, start)
    local page
    local dir = realFolder(start) or realFolder(Store.get("last_folder")) or top()
    if not realFolder(dir) then dir = top() end
    local through = throughPage(app, function() return page end)
    local whole = not start and Store.get("folder_view", "tree") == "tree" -- all folders at once
    local grown -- the tree, read once until something changes
    local function all() return Store.get("folder_all", false) end
    local function go(p)
        dir, whole = p, false
        Store.set("folder_view", "one")
        Store.set("last_folder", p)
        page.title, page.page = short(p), 1
        page:update()
    end
    local function folderMenu(p)
        local d
        local function later(fn) return function() UIManager:close(d); fn() end end
        local dirs, files = read(p, function() return true end, true)
        local own = not p:find("/%.") and p ~= deviceRoot() -- what the device keeps for itself is only looked at
        d = Popup.menu{ title = p:gsub(".*/", ""), facts = { p }, buttons = {
            { { text = "Open", callback = later(function() go(p) end) } },
            { { text = "Rename", enabled = own, callback = later(function()
                ask("Rename folder", p:gsub(".*/", ""), "", function(name)
                    local ok, err = Files.renameFolder(p, name)
                    if not ok then info(err) return false end
                    grown = nil
                    through:reload()
                end) end) },
              { text = "Delete", enabled = own and #dirs == 0 and #files == 0, callback = later(function()
                Popup.confirm("Delete the empty folder \"" .. p:gsub(".*/", "") .. "\"?", "Delete", function()
                    if not os.remove(p) then info("The folder could not be deleted.") end
                    grown = nil
                    page:update()
                end) end) } },
            { { text = "Make this my library folder", callback = later(function()
                Store.set("library_dir", p)
                through:reload()
                toast("Your shelves now show the books in here")
            end) } } } }
    end
    local function hidden(update)
        return { text = all() and "Hidden: shown" or "Hidden: off", tap = function()
            Store.set("folder_all", not all())
            grown = nil
            if not all() and dir:find("/%.") then dir = top(); page.title = short(dir) end
            update()
        end }
    end
    local function showAll()
        whole, grown = true, nil
        Store.set("folder_view", "tree")
        page.title, page.page = "All folders", 1
        page:update()
    end
    page = H.list(whole and "All folders" or short(dir), function(update)
        if whole then
            grown = grown or tree(deviceRoot(), all())
            local rows, skip = {}, nil
            local open = false
            for _, n in ipairs(grown) do if n.kids > 0 and n.depth > 0 and not folds[n.path] then open = true end end
            rows[1] = pills({
                { text = open and "Fold all" or "Unfold all", tap = function()
                    for _, n in ipairs(grown) do if n.depth > 0 and n.kids > 0 then folds[n.path] = open or nil end end
                    page.page = 1
                    update()
                end },
                { text = "My library", tap = function() go(top()) end }, hidden(update) })
            for _, n in ipairs(grown) do
                if skip and n.depth > skip then -- inside a folded one
                else
                    skip = folds[n.path] and n.depth or nil
                    rows[#rows + 1] = treeRow(n, folds[n.path], n.path == top(), function() folds[n.path] = not folds[n.path] or nil; update() end, function() go(n.path) end, function() folderMenu(n.path) end)
                end
            end
            rows[#rows + 1] = { note = true, text = "Tap a folder to look inside, or its arrow to fold it. Your library is in bold." }
            return rows
        end
        local dirs, files = read(dir, function(f) return all() or isBook(f) end, all())
        local rows, bar = {}, {}
        local others = {}
        if all() then
            local books = {}
            for _, f in ipairs(files) do if isBook(f) then books[#books + 1] = f else others[#others + 1] = f end end
            files = books
        end
        bar[1] = { text = "All folders", tap = showAll }
        local up = parent(dir)
        if up then bar[#bar + 1] = { text = "Up", tap = function() go(up) end } end
        if dir ~= top() then bar[#bar + 1] = { text = "My library", tap = function() go(top()) end } end
        bar[#bar + 1] = viewPill(update)
        local sorts = { name = "Name", new = "Newest" }
        local sort = Store.get("folder_sort", "name")
        bar[#bar + 1] = { text = "Sort: " .. sorts[sort], tap = function() Store.set("folder_sort", sort == "name" and "new" or "name"); update() end }
        bar[#bar + 1] = { text = "New folder", tap = function()
            ask("New folder", "", "Name", function(name)
                if name == "" or name:find("/") or name:sub(1, 1) == "." then toast("Please choose another name") return false end
                if not lfs.mkdir(join(dir, name)) then toast("That folder could not be made") return false end
                update()
            end) end }
        rows[1] = pills(bar)
        do -- where this is
            local trail, p, root = { placeName(dir) }, dir, deviceRoot()
            while p ~= root and parent(p) and parent(p) ~= p do p = parent(p); table.insert(trail, 1, placeName(p)) end
            rows[2] = { note = true, text = "You're in: " .. table.concat(trail, "  ›  ") }
        end
        for _, p in ipairs(dirs) do
            local d2, f2 = read(p, isBook, all())
            local note = #f2 > 0 and many(#f2, "book") or #d2 > 0 and many(#d2, "folder") or "empty"
            rows[#rows + 1] = folderRow(p:gsub(".*/", ""), note, "folders", function() go(p) end, function() folderMenu(p) end)
        end
        local known, books = byFile(), {}
        if sort == "new" then
            local at = {}
            for _, f in ipairs(files) do at[f] = lfs.attributes(f, "modification") or 0 end
            table.sort(files, function(a, b) if at[a] ~= at[b] then return at[a] > at[b] end return a < b end)
        end
        for _, f in ipairs(files) do books[#books + 1] = known[f] or stranger(f) end
        if not asked[dir] then -- books outside the library: get their covers too
            asked[dir] = true
            local new = {}
            for _, f in ipairs(files) do if not known[f] and #new < 40 and Data.isUnread(f) then new[#new + 1] = f end end
            A.readThese(new, function()
                for _, w in ipairs(UIManager._window_stack) do if w.widget == page then Shelf.freeCovers(); update() end end
            end)
        end
        for _, r in ipairs(bookRows(through, books, function(b) if b.stranger then strangerMenu(through, b) else A.book(through, b) end end)) do rows[#rows + 1] = r end
        for _, f in ipairs(others) do rows[#rows + 1] = folderRow(f:gsub(".*/", ""), sizeOf(f), "files", function() info(f:gsub(".*/", "") .. "\n\n" .. sizeOf(f) .. "\n\nThis isn't a book, so it's only shown here.") end) end
        if #dirs == 0 and #files == 0 and #others == 0 then rows[#rows + 1] = { note = true, text = "This folder is empty." } end
        return rows
    end)
    return page
end

-- Choose a folder, or a file with one of these endings.
function A.pickPath(o) -- { title, path, files = { png = 1 }, button, cb }
    local page
    local dir = realFolder(o.path) or top()
    local function go(p) dir = p; page.page = 1; page:update() end
    local function done(p) UIManager:close(page); o.cb(p) end
    page = H.list(o.title, function(update)
        local dirs, files = read(dir, function(f) return o.files ~= nil and o.files[(f:match("%.(%w+)$") or ""):lower()] ~= nil end)
        local bar, up = {}, parent(dir)
        if not o.files then bar[1] = { text = o.button or "Choose this folder", on = true, tap = function() done(dir) end } end
        if up then bar[#bar + 1] = { text = "Up", tap = function() go(up) end } end
        if dir ~= top() then bar[#bar + 1] = { text = "My library", tap = function() go(top()) end } end
        if not o.files then bar[#bar + 1] = { text = "New folder", tap = function()
            ask("New folder", "", "Name", function(name)
                if name == "" or name:find("/") or name:sub(1, 1) == "." then toast("Please choose another name") return false end
                if not lfs.mkdir(join(dir, name)) then toast("That folder could not be made") return false end
                go(join(dir, name))
            end) end } end
        local books = {}
        if o.library then -- the way to the book that was open last, and what books are in here
            local h = (require("readhistory").hist or {})[1]
            local near = h and h.file and realFolder(h.file:match("^(.*)/[^/]+$"))
            if near and near ~= dir then bar[#bar + 1] = { text = "Where my last book is", tap = function() go(near) end } end
            books = select(2, read(dir, Data.isBook))
        end
        local rows = { pills(bar), { head = true, text = short(dir) } }
        if o.library then
            rows[#rows + 1] = { note = true, text = dir }
            if #books > 0 then rows[#rows + 1] = { note = true, text = many(#books, "book") .. " in here" } end
        end
        for _, p in ipairs(dirs) do rows[#rows + 1] = folderRow(p:gsub(".*/", ""), nil, "folders", function() go(p) end) end
        for _, p in ipairs(files) do rows[#rows + 1] = folderRow(p:gsub(".*/", ""), nil, "files", function() done(p) end) end
        if #books > 0 then -- cover, title and author, and whether it's been read
            local known = byFile()
            for _, f in ipairs(books) do
                local b = known[f] or stranger(f)
                local by, how = type(b.author) == "string" and b.author ~= "" and table.concat(Core.splitAuthors(b.author), ", ") or nil, nil
                if b.stranger then how = nil elseif b.status == "unread" then how = b.tbr and "on your TBR" or "not read yet"
                elseif b.status == "reading" then how = "reading" .. (b.percent and ", " .. math.floor(b.percent * 100 + 0.5) .. "%" or "")
                elseif b.status == "finished" then how = "finished" else how = "did not finish" end
                local tap = function() if b.stranger or not o.app then info(b.title .. (by and "\nby " .. by or "")) else A.book(throughPage(o.app, function() return page end), b) end end
                rows[#rows + 1] = { cover = b, text = b.title, sub = (by or "") .. (by and how and "  ·  " or "") .. (how or ""), callback = tap, hold = tap }
            end
        end
        if #dirs == 0 and #files == 0 and #books == 0 then rows[#rows + 1] = { note = true, text = o.library and "No books or folders in here." or o.files and "Nothing to choose in here." or "No folders in here." } end
        return rows
    end)
    return page
end

-- ---------------------------------------------------------------- collections (KOReader's own)
local function RC() return require("readcollection") end
local function collName(id) return id == RC().default_collection_name and "Favorites" or id end
local function collections()
    local out = {}
    for id in pairs(RC().coll) do out[#out + 1] = id end
    table.sort(out, function(a, b)
        local x, y = (RC().coll_settings[a] or {}).order or 0, (RC().coll_settings[b] or {}).order or 0
        if x ~= y then return x < y end
        return a < b
    end)
    return out
end
local function count(id) local n = 0; for _ in pairs(RC().coll[id] or {}) do n = n + 1 end return n end
local function newCollection(cb)
    ask("New collection", "", "Name", function(name)
        if name == "" or RC().coll[name] then toast(name == "" and "Please write a name" or "You already have that one") return false end
        RC():addCollection(name)
        RC():write({ [name] = true })
        cb(name)
    end)
end

function A.collection(app, id)
    local page
    local through = throughPage(app, function() return page end)
    page = H.list(collName(id), function(update)
        local rows, known, books = {}, byFile(), {}
        for _, it in ipairs(RC():getOrderedCollection(id)) do
            local f = ffiUtil.realpath(it.file) or it.file
            if lfs.attributes(f, "mode") == "file" then books[#books + 1] = known[f] or stranger(f) end
        end
        rows[1] = pills({ viewPill(update) })
        for _, r in ipairs(bookRows(through, books, function(b) if b.stranger then strangerMenu(through, b) else A.book(through, b) end end)) do rows[#rows + 1] = r end
        if #books == 0 then rows[#rows + 1] = { note = true, text = "Nothing in here yet. Long-press a book and choose Collections." } end
        return rows
    end)
    return page
end
function A.collections(app)
    H.list("Collections", function(update)
        local rows = { pills({ { text = "New collection", tap = function() newCollection(update) end } }) }
        for _, id in ipairs(collections()) do
            rows[#rows + 1] = folderRow(collName(id), many(count(id), "book"), "collections", function() A.collection(app, id) end, function()
                local d
                local own = id ~= RC().default_collection_name and id ~= "To Be Read"
                local function later(fn) return function() UIManager:close(d); fn() end end
                d = Popup.menu{ title = collName(id), facts = not own and { "This one can't be renamed or deleted here." } or nil, buttons = {
                    { { text = "Open", callback = later(function() A.collection(app, id) end) } },
                    { { text = "Rename", enabled = own, callback = later(function()
                        ask("Rename collection", id, "Name", function(name)
                            if name == "" or name ~= id and RC().coll[name] then toast("Please choose another name") return false end
                            if name ~= id then RC():renameCollection(id, name); RC():write({ [name] = true }) end
                            update()
                        end) end) },
                      { text = "Delete", enabled = own, callback = later(function()
                        Popup.confirm("Delete the collection \"" .. id .. "\"?\n\nThe books stay on your device.", "Delete", function() RC():removeCollection(id); RC():write({}); update() end) end) } } } }
            end)
        end
        return rows
    end)
end
-- Which collections a book is in.
function A.bookCollections(app, books)
    H.list("Collections", function(update)
        local rows = { { note = true, text = #books == 1 and books[1].title or many(#books, "book") }, pills({ { text = "New collection", tap = function()
            newCollection(function(name) for _, b in ipairs(books) do RC():addItem(b.file, name) end RC():write({ [name] = true }); update() end) end } }) }
        for _, id in ipairs(collections()) do
            local all = true
            for _, b in ipairs(books) do if not RC():isFileInCollection(b.file, id) then all = false end end
            rows[#rows + 1] = { text = (all and "✓  " or "     ") .. collName(id), mandatory = tostring(count(id)), callback = function()
                for _, b in ipairs(books) do
                    if all then RC():removeItem(b.file, id, true) elseif not RC():isFileInCollection(b.file, id) then RC():addItem(b.file, id) end
                end
                RC():write({ [id] = true })
                update()
            end }
        end
        return rows
    end, function() app:reload() end)
end

-- ---------------------------------------------------------------- recent
function A.recent(app)
    local page
    local through = throughPage(app, function() return page end)
    page = H.list("Recent", function(update)
        local books = {}
        for _, b in ipairs(Data.ensure().books) do if b.file and (b.last or 0) > 0 then books[#books + 1] = b end end
        table.sort(books, function(a, b) if a.last ~= b.last then return a.last > b.last end return a.key < b.key end)
        while #books > 60 do table.remove(books) end
        local rows = { pills({ viewPill(update) }) }
        for _, r in ipairs(bookRows(through, books)) do rows[#rows + 1] = r end
        if #books == 0 then rows[2] = { note = true, text = "Books you open show up here." } end
        return rows
    end)
end

-- ---------------------------------------------------------------- new books
function A.getBooks(app)
    local FM, RUI = package.loaded["apps/filemanager/filemanager"], package.loaded["apps/reader/readerui"]
    local ui = app.ui or type(FM) == "table" and FM.instance or type(RUI) == "table" and RUI.instance or nil
    H.list("Get books", function(update)
        local rows = {}
        local function add(icon, name, note, event, fn)
            rows[#rows + 1] = folderRow(name, note, icon, function()
                Store.recheck = true
                if fn then fn() else ui:handleEvent(Event:new(event)) end
            end)
        end
        if ui then
            if ui.opds then
                -- the catalogs KOReader comes with are free and legal; the reader's own are in the same list
                local servers = {}
                pcall(function() ui.opds:loadSettings(); servers = ui.opds.servers or {} end)
                for n, server in ipairs(servers) do
                    if n > 8 then break end
                    if type(server.title) == "string" and server.url then
                        add("library", server.title, "catalog", nil, function()
                            ui:handleEvent(Event:new("ShowOPDSCatalog"))
                            local browser = ui.opds.opds_browser
                            for i, item in ipairs(browser and browser.item_table or {}) do
                                if item.url == server.url then
                                    item.idx = item.idx or i
                                    local ok, err = pcall(browser.onMenuSelect, browser, item)
                                    if not ok then require("logger").warn("MoodyShelf: catalog:", err) end
                                    break
                                end
                            end
                        end)
                    end
                end
                add("library", "All catalogs, or add one", "OPDS", "ShowOPDSCatalog")
            end
            if ui.calibre then add("get", "Calibre", "wireless", "StartWirelessConnection") end
            if ui.cloudstorage then add("get", "Cloud storage", "Dropbox, FTP, WebDAV", "ShowCloudStorageList") end
            local ls = Files.localSend(ui)
            if ls and ls.onToggleLocalSend then
                local ok, on = pcall(function() return ls:isRunning() end)
                add("wifi", "Receive with LocalSend", ok and on and "on" or "off", nil, function() ls:onToggleLocalSend(); UIManager:scheduleIn(2, update) end)
            end
            if Device:canToggleMassStorage() then add("usb", "Connect to a computer", "USB", "RequestUSBMS") end
        end
        if #rows == 0 then rows[1] = { note = true, text = "Turn on KOReader's OPDS, Calibre or Cloud storage plugin to see it here." } end
        rows[#rows + 1] = { text = "Look for new books now", callback = function() A.checkNew(app, true) end }
        rows[#rows + 1] = { note = true, text = "New books show up on your shelves when you come back." }
        return rows
    end, function() A.checkNew(app) end)
end
-- After downloads: read the library again only when a file came or went.
local function fingerprint()
    local n, sum = 0, 0
    for _, f in ipairs(Data.listFiles()) do n = n + 1; sum = (sum + Core.hash(f)) % 2147483647 end
    return n .. ":" .. sum
end
function A.checkNew(app, say)
    if not Store.recheck and not say then return end
    Store.recheck = nil
    local now = fingerprint()
    if now == Data.fingerprint then if say then toast("No new books") end return end
    local before = #Data.books
    app:reload()
    if say then toast(#Data.books > before and many(#Data.books - before, "new book") or "Your shelves are up to date") end
    A.scanQuietly(app)
end
Data.fingerprintNow = fingerprint
end
