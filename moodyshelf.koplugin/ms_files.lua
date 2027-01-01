--[[ Changes to a book itself: its details, folder, review and file. Everything goes through
KOReader's own functions and files, so the rest of KOReader sees the same thing. ]]
local Core = require("ms_core")
local Data = require("ms_data")
local Store = require("ms_store")
local DocSettings = require("docsettings")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local logger = require("logger")

local Files = {}

local function fileManager() return require("apps/filemanager/filemanager") end
local function reader() local m = package.loaded["apps/reader/readerui"] return type(m) == "table" and m.instance or nil end
local function bookList() local ok, m = pcall(require, "ui/widget/booklist") return ok and m or nil end
local function isOpen(b)
    local ui = reader()
    return b.file and ui and ui.document and ui.document.file == b.file or false
end
Files.isOpen = isOpen
local function changed(b)
    Data.forget(b.file)
    local BL = bookList()
    if BL and BL.resetBookInfoCache then BL.resetBookInfoCache(b.file) end
end

-- What the reader chose for a book follows it when its title or author changes.
function Files.rekey(old, new)
    if old == new then return end
    local all = Store.books:readSetting("books", {})
    if all[old] then
        local to = all[new] or {}
        for k, v in pairs(all[old]) do if to[k] == nil then to[k] = v end end
        all[new], all[old] = to, nil
        Store.books:saveSetting("books", all)
    end
    Store.books:flush()
    local im = Store.imports:readSetting("books", {})
    if im[old] and not im[new] then
        im[new], im[old] = im[old], nil
        im[new].key = new
        Store.imports:saveSetting("books", im)
        Store.imports:flush()
    end
end

-- ---------------------------------------------------------------- details
local FROM_FILE = { "title", "authors", "series", "series_index", "language", "keywords", "description" }
local function ownDetails(file) -- { changed ones }, { the book's own }, settings
    local path = DocSettings:findCustomMetadataFile(file)
    if not path then return {}, nil, nil end
    local ds = DocSettings.openSettingsFile(path)
    return ds:readSetting("custom_props") or {}, ds:readSetting("doc_props") or {}, ds
end
function Files.customized(b) return b.file ~= nil and DocSettings:findCustomMetadataFile(b.file) ~= nil end

local function original(file)
    local out = {}
    if DocSettings:hasSidecarFile(file) then
        for k, v in pairs(DocSettings:open(file):readSetting("doc_props") or {}) do out[k] = v end
    end
    local bim = Data.bookInfoManager()
    local ok, info = pcall(function() return bim and bim:getBookInfo(file, false) end)
    if ok and info then
        for _, k in ipairs(FROM_FILE) do if (out[k] == nil or out[k] == "") and info[k] then out[k] = info[k] end end
        out.pages = out.pages or info.pages
    end
    return out
end

-- What a book's details say now, and whether the reader changed them.
function Files.details(b)
    if not b.file then
        local e = Store.book(b.key).edit or {}
        return { title = b.title, authors = b.author, description = b.description }, e
    end
    local custom, own = ownDetails(b.file)
    own = own or original(b.file)
    local now = {}
    for _, k in ipairs(FROM_FILE) do now[k] = custom[k] or own[k] end
    now.title = now.title and now.title ~= "" and now.title or b.title
    return now, custom
end

-- props: { title = "new", authors = false (back to the book's own) }
function Files.edit(b, props)
    if not b.file then -- only known from an import or the statistics: kept by MoodyShelf
        local e = Store.book(b.key).edit or {}
        for k, v in pairs(props) do e[k] = v or nil end
        Store.setBook(b.key, "edit", next(e) and e or nil)
        return true
    end
    local custom, own, ds = ownDetails(b.file)
    if not ds then
        own = original(b.file)
        ds = DocSettings.openSettingsFile()
        ds:saveSetting("doc_props", own)
    end
    for k, v in pairs(props) do
        if v == false or v == own[k] then custom[k] = nil else custom[k] = v end
    end
    if next(custom) then
        ds:saveSetting("custom_props", custom)
        if not ds:flushCustomMetadata(b.file) then return false, "The new details could not be saved." end
    else
        local path = DocSettings:findCustomMetadataFile(b.file)
        if path then
            os.remove(path)
            DocSettings.removeSidecarDir((util.splitFilePathName(path)))
        end
    end
    -- KOReader's file browser keeps a copy of its own
    local bim, row = Data.bookInfoManager(), {}
    for k in pairs(props) do
        local v = custom[k] or own[k]
        row[k] = v == nil and false or v
    end
    if bim and bim.setBookInfoProperties then
        local ok, err = pcall(bim.setBookInfoProperties, bim, b.file, row)
        if not ok then logger.warn("MoodyShelf: book list:", err) end
    end
    if isOpen(b) then
        local ui = reader()
        for k in pairs(props) do ui.doc_props[k] = custom[k] or own[k] end
        ui.doc_props.display_title = ui.doc_props.title or ui.doc_props.display_title
        if ui.doc_settings.getCustomMetadataFile then ui.doc_settings:getCustomMetadataFile(true) end
    end
    changed(b)
    UIManager:broadcastEvent(Event:new("BookMetadataChanged"))
    local title, author = custom.title or own.title, custom.authors or own.authors
    if title and title ~= "" then Files.rekey(b.key, Data.keyFor(b, title, author or b.author or "", custom.series_index or own.series_index)) end
    return true
end

function Files.dropEdits(b)
    local path = b.file and DocSettings:findCustomMetadataFile(b.file)
    if path then
        os.remove(path)
        DocSettings.removeSidecarDir((util.splitFilePathName(path)))
    end
    for _, k in ipairs({ "edit", "series", "series_n" }) do Store.setBook(b.key, k, nil) end
    changed(b)
end

-- Read the details and the cover again from the book file, as KOReader does it: in the background.
-- done(ok, message)
function Files.refresh(b, done)
    local bim = Data.bookInfoManager()
    if not bim then return done(false, "Turn on KOReader's \"Cover browser\" plugin first (Tools > More tools > Plugin management), then restart. It is what reads books.") end
    if bim:isExtractingInBackground() then return done(false, "Another scan is still running. Please try again in a moment.") end
    local Screen = require("device").screen
    local old, keep = b.key, Files.customized(b)
    pcall(bim.deleteBookInfo, bim, b.file)
    changed(b)
    local started = bim:extractInBackground({ { filepath = b.file, cover_specs = { max_cover_w = math.floor(Screen:getWidth() / 3), max_cover_h = math.floor(Screen:getHeight() / 3) } } })
    if not started then return done(false, "The book could not be read. Please try again.") end
    local tries = 0
    local function check()
        tries = tries + 1
        if bim:isExtractingInBackground() and tries < 60 then return UIManager:scheduleIn(1, check) end
        local ok, info = pcall(bim.getBookInfo, bim, b.file, false)
        info = ok and info or nil
        if not info or not info.title and not info.authors and not info.has_meta then
            changed(b)
            return done(false, "KOReader could not find any details in this book.")
        end
        -- a book that was opened before also keeps them in its own settings
        if not keep and not isOpen(b) and DocSettings:hasSidecarFile(b.file) then
            local ds = DocSettings:open(b.file)
            local props = ds:readSetting("doc_props") or {}
            for _, k in ipairs(FROM_FILE) do if info[k] ~= nil and info[k] ~= "" then props[k] = info[k] end end
            ds:saveSetting("doc_props", props)
            ds:flush()
        end
        changed(b)
        if not keep and info.title and info.title ~= "" then Files.rekey(old, Data.keyFor(b, info.title, info.authors or "", info.series_index)) end
        if info.has_cover then return done(true) end
        local Covers = require("ms_covers") -- perhaps it has one that its details don't mention
        Covers.allow(b.file)
        Covers.look({ b.file }, function() done(true) end)
    end
    UIManager:scheduleIn(1, check)
end

function Files.setCover(b, image)
    local old = DocSettings:findCustomCoverFile(b.file)
    if old then
        os.remove(old)
        DocSettings.removeSidecarDir((util.splitFilePathName(old)))
    end
    if image and not DocSettings:flushCustomCover(b.file, image) then return false end
    changed(b)
    return true
end

-- ---------------------------------------------------------------- the file
function Files.move(b, folder)
    if isOpen(b) then return false, "Please close this book first." end
    local from = ffiUtil.realpath(b.file)
    folder = ffiUtil.realpath(folder)
    if not from or not folder then return false, "That book or folder can't be found." end
    local name = from:gsub(".*/", "")
    local to = (folder == "/" and "" or folder) .. "/" .. name
    if to == from then return false, "It is already in that folder." end
    if lfs.attributes(to, "mode") then return false, "That folder already has a file named\n" .. name end
    local FM = fileManager()
    if not FM.moveFile(FM, from, folder) or lfs.attributes(to, "mode") ~= "file" then return false, "The book could not be moved." end
    -- its reading place, history and collections go along
    DocSettings.updateLocation(from, to, false)
    require("readhistory"):updateItem(from, to)
    require("readcollection"):updateItem(from, to)
    local bim = Data.bookInfoManager()
    if bim and bim.setBookInfoProperties then
        local ok, err = pcall(function() bim:deleteBookInfo(to); bim:setBookInfoProperties(from, { directory = (util.splitFilePathName(to)) }) end)
        if not ok then logger.warn("MoodyShelf: book list:", err) end
    end
    changed(b)
    b.file = to
    changed(b)
    return true
end

function Files.renameFolder(dir, name)
    if name == "" or name:find("/") or name:sub(1, 1) == "." then return false, "Please choose another name." end
    local to = dir:gsub("[^/]+$", "") .. name
    if to == dir then return true end
    if lfs.attributes(to, "mode") then return false, "There already is a folder or file with that name." end
    local ui = reader()
    if ui and ui.document and ui.document.file:sub(1, #dir + 1) == dir .. "/" then return false, "Please close the book you're reading first." end
    local inside = {}
    for _, b in ipairs(Data.books or {}) do if b.file and b.file:sub(1, #dir + 1) == dir .. "/" then inside[#inside + 1] = b.file end end
    if not os.rename(dir, to) then return false, "The folder could not be renamed." end
    require("readhistory"):updateItemsByPath(dir, to)
    require("readcollection"):updateItemsByPath(dir, to)
    local bim = Data.bookInfoManager()
    for _, f in ipairs(inside) do
        Data.forget(f)
        if bim and bim.setBookInfoProperties then pcall(bim.setBookInfoProperties, bim, f, { directory = (util.splitFilePathName(to .. f:sub(#dir + 1))) }) end
    end
    for _, k in ipairs({ "library_dir", "last_folder" }) do
        local v = Store.get(k)
        if v and (v == dir or v:sub(1, #dir + 1) == dir .. "/") then Store.set(k, to .. v:sub(#dir + 1)) end
    end
    return true
end

-- The file goes; the memory of having read it stays.
function Files.delete(b)
    if isOpen(b) then return false, "Please close this book first." end
    local file = ffiUtil.realpath(b.file)
    if not file then return false, "That book file is no longer on your device." end
    local done = b.status == "finished" or b.status == "dnf"
    local keep = { status = b.status, finished_on = b.finished_on, rating = b.rating, note = b.review, genres = #(b.genres or {}) > 0 and b.genres or nil,
        moods = #(b.moods or {}) > 0 and b.moods or nil, series = b.series, series_n = b.series_n, fav = b.fav, view = Store.book(b.key).view }
    local FM = fileManager()
    if not FM.deleteFile(FM, file, true) then return false, "The book could not be deleted." end
    local key
    for _, st in ipairs(Data.stats and Data.stats.list or {}) do
        if b.stat_ids and st.id == b.stat_ids[1] then
            key = Core.makeKey(st.title, st.authors)
            if b.key ~= Core.shortOf(b.key) then key = Data.statKey(st) end
        end
    end
    if not key and done and not b.imported then -- not in KOReader's statistics: note it down
        local im = Store.imports:readSetting("books", {})
        im[b.key] = { key = b.key, title = b.title, author = b.author, status = b.status, finished_on = b.finished_on, rating = b.rating, pages = b.pages, tags = b.tags, source = "import" }
        Store.imports:saveSetting("books", im)
        Store.imports:flush()
    end
    if key or done or b.imported then
        key = key or b.key
        Files.rekey(b.key, key)
        for k, v in pairs(keep) do if k ~= "status" or done then Store.setBook(key, k, v) end end
    end
    changed(b)
    return true
end

-- ---------------------------------------------------------------- words and numbers
function Files.setReview(b, text, ui)
    if text == "" then text = nil end
    if b.file and DocSettings:hasSidecarFile(b.file) then
        Store.setBook(b.key, "note", nil)
        Data.writeSummary(b, ui, nil, nil, text or false)
        if not text and b.imported then Store.setBook(b.key, "note", "") end
    else Store.setBook(b.key, "note", text or b.imported and "" or nil) end -- a book never opened stays unread in KOReader
end

-- { days = { { d, secs, pages } newest first }, secs, pages, first, last }
function Files.stats(b)
    local out = { days = {}, secs = 0, pages = 0 }
    if not b.stat_ids or #b.stat_ids == 0 then return out end
    local ids = {}
    for i, id in ipairs(b.stat_ids) do ids[i] = tostring(math.floor(id)) end
    ids = table.concat(ids, ",")
    Data.withDB(function(conn)
        local r = conn:exec("SELECT strftime('%Y-%m-%d', start_time, 'unixepoch', 'localtime') AS d, sum(duration), count(DISTINCT page) FROM page_stat_data WHERE id_book IN (" .. ids .. ") GROUP BY d ORDER BY d DESC;")
        if r then for i = 1, #r[1] do
            out.days[i] = { d = r[1][i], secs = tonumber(r[2][i]) or 0, pages = tonumber(r[3][i]) or 0 }
            out.secs = out.secs + out.days[i].secs
        end end
        r = conn:exec("SELECT count(DISTINCT page) FROM page_stat_data WHERE id_book IN (" .. ids .. ");")
        if r then out.pages = tonumber(r[1][1]) or 0 end
        return true
    end)
    out.last, out.first = out.days[1] and out.days[1].d, out.days[#out.days] and out.days[#out.days].d
    return out
end

-- The LocalSend plugin, when it is installed and running.
function Files.localSend(ui)
    local FM = package.loaded["apps/filemanager/filemanager"]
    for _, u in ipairs({ ui or false, type(FM) == "table" and FM.instance or false, reader() or false }) do
        if u then
            for _, m in pairs(u) do
                if type(m) == "table" and type(m.showFileSendFlow) == "function" and not m.recovery_mode then return m end
            end
        end
    end
end

return Files
