--[[ Covers that go missing. KOReader's Cover Browser reads books in the background, but that work is
cut off after five minutes, when a book is opened and when its own list needs something; a book that
was cut off three times is never tried again. So: a few books at a time, picked up where it stopped.
And some EPUBs have a cover their own details don't mention: that one is looked for in the file. ]]
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local ffiUtil = require("ffi/util")
local Store = require("ms_store")

local Covers = {}
local BATCH, TRIES = 16, 4

local function dir()
    local d = Store.dir .. "/covers"
    if lfs.attributes(d, "mode") ~= "directory" then lfs.mkdir(d) end
    return d
end
-- tries: how often a book was cut off. again: given a second chance. none: looked, no cover (by file size).
local memo
local function notes()
    if not memo then memo = require("luasettings"):open(dir() .. "/notes.lua") end
    return memo
end
local function note(kind) return notes():readSetting(kind, {}) end

local function bookInfo() return require("ms_data").bookInfoManager() end
local function info(file)
    local bim = bookInfo()
    if not bim then return end
    local ok, res = pcall(bim.getBookInfo, bim, file, false)
    return ok and res or nil
end
local function sizeOf(file) return lfs.attributes(file, "size") or 0 end
local function gaveUp(i) return type(i.unsupported) == "string" and i.unsupported:find("interruption", 1, true) ~= nil end

-- Does this book still have to be read (again)? i: what Cover Browser knows about it
function Covers.unread(file, i)
    if not i then return true end
    if i.cover_fetched ~= "Y" then return true end -- only its title was read
    if gaveUp(i) and not note("again")[file] then return true end
    local was = tonumber(i.filesize)
    return was ~= nil and was > 0 and was ~= sizeOf(file) -- a newer copy took its place
end

-- ---- a cover found by ourselves
local function picture(file)
    return dir() .. "/" .. require("ffi/sha2").md5(file .. "|" .. sizeOf(file)) .. ".png"
end
function Covers.found(file)
    local p = picture(file)
    return lfs.attributes(p, "mode") == "file" and p or nil
end
function Covers.worthLooking(file)
    return file:lower():match("%.epub$") ~= nil and note("none")[file] ~= sizeOf(file) and not Covers.found(file)
end

local function attr(tag, name) return tag:match("[%s:]" .. name .. "%s*=%s*\"([^\"]*)\"") or tag:match("[%s:]" .. name .. "%s*=%s*'([^']*)'") end
local function resolve(base, href)
    href = href:gsub("[#?].*$", ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end):gsub("&amp;", "&")
    local parts = {}
    for p in ((href:sub(1, 1) == "/" and "" or base) .. href):gmatch("[^/]+") do
        if p == ".." then table.remove(parts) elseif p ~= "." then parts[#parts + 1] = p end
    end
    return table.concat(parts, "/")
end
local function folderOf(path) return path:match("^(.*/)[^/]*$") or "" end
local function isImage(path) return path:lower():match("%.jpe?g$") or path:lower():match("%.png$") or path:lower():match("%.webp$") or path:lower():match("%.gif$") end

-- The pictures most likely to be the cover, best first: { path, sure }. read(path) gives a file of the book.
function Covers.candidates(read)
    local out, seen = {}, {}
    local function add(path, sure)
        if path and isImage(path) and not seen[path] then seen[path] = true; out[#out + 1] = { path, sure } end
    end
    local opf_path = (read("META-INF/container.xml") or ""):match("full%-path%s*=%s*[\"']([^\"']+)[\"']")
    local opf = opf_path and read(opf_path)
    if not opf then return out end
    local base = folderOf(opf_path)
    local items, list = {}, {}
    for tag in opf:gmatch("<[%w:]*item%s[^>]*>") do
        local id, href = attr(tag, "id"), attr(tag, "href")
        if href then
            local it = { id = id or "", path = resolve(base, href), props = attr(tag, "properties") or "" }
            items[it.id] = it; list[#list + 1] = it
        end
    end
    local function inPage(path, sure) -- the first picture of a page of the book
        local html = path and read(path)
        if not html then return end
        for tag in html:gmatch("<[^>]+>") do
            local src = tag:match("^<[%w:]*img%s") and attr(tag, "src") or tag:match("^<[%w:]*image%s") and attr(tag, "href")
            if src then return add(resolve(folderOf(path), src), sure) end
        end
    end
    for _, it in ipairs(list) do if (" " .. it.props .. " "):find(" cover-image ", 1, true) then add(it.path, true) end end
    for tag in opf:gmatch("<[%w:]*meta%s[^>]*>") do
        if attr(tag, "name") == "cover" then
            local v = attr(tag, "content") or ""
            local it = items[v]
            if it and isImage(it.path) then add(it.path, true) elseif it then inPage(it.path, true) elseif isImage(v) then add(resolve(base, v), true) end
        end
    end
    for tag in opf:gmatch("<[%w:]*reference%s[^>]*>") do
        if (attr(tag, "type") or ""):lower():find("cover", 1, true) and attr(tag, "href") then
            local p = resolve(base, attr(tag, "href"))
            if isImage(p) then add(p, true) else inPage(p, true) end
        end
    end
    for _, it in ipairs(list) do if (it.id .. " " .. it.path:gsub(".*/", "")):lower():find("cover", 1, true) and not it.path:lower():find("back", 1, true) then add(it.path, false) end end
    local first = opf:match("<[%w:]*itemref%s[^>]*>")
    first = first and items[attr(first, "idref") or ""]
    if first then inPage(first.path, false) end
    return out
end

-- Runs in a process of its own: a broken book can't take KOReader with it.
local function lookIn(file, mw, mh)
    local Reader = require("ffi/archiver").Reader
    local arc = Reader:new()
    if not arc:open(file) then return end
    local size = {}
    for e in arc:iterate() do if e.mode == "file" then size[e.path] = tonumber(e.size) end end
    local function read(path)
        if not size[path] or size[path] > 30 * 1024 * 1024 then return end
        return arc:extractToMemory(path)
    end
    local RenderImage = require("ui/renderimage")
    for _, c in ipairs(Covers.candidates(read)) do
        local data = read(c[1])
        local ok, bb = pcall(function() return data and RenderImage:renderImageData(data, #data) end)
        if ok and bb then
            local w, h = bb:getWidth(), bb:getHeight()
            if w >= 80 and h >= 100 and (c[2] or h > w and h < 2.2 * w and h >= 250) then
                local k = math.min(1, mw / w, mh / h)
                if k < 1 then bb = RenderImage:scaleBlitBuffer(bb, math.floor(w * k), math.floor(h * k), true) end
                local to = picture(file)
                bb:writePNG(to .. ".part")
                os.rename(to .. ".part", to)
                bb:free()
                break
            end
            bb:free()
        end
    end
    arc:close()
end
local looking
-- done(how many were found)
function Covers.look(files, done)
    local list = {}
    for _, f in ipairs(files) do if #list < 60 and Covers.worthLooking(f) then list[#list + 1] = f end end
    if #list == 0 or looking or not pcall(require, "ffi/archiver") then return done(0) end
    local UIManager, Screen = require("ui/uimanager"), require("device").screen
    local mw, mh = math.floor(Screen:getWidth() / 2), math.floor(Screen:getHeight() / 2)
    dir()
    local pid = ffiUtil.runInSubProcess(function()
        for _, f in ipairs(list) do
            local ok, err = pcall(lookIn, f, mw, mh)
            if not ok then logger.warn("MoodyShelf: looking for a cover:", f, err) end
        end
    end)
    if not pid then return done(0) end
    looking = true
    UIManager:preventStandby()
    local waited = 0
    local function check()
        waited = waited + 1
        if not ffiUtil.isSubProcessDone(pid) then
            if waited == 300 then ffiUtil.terminateSubProcess(pid) end
            return UIManager:scheduleIn(1, check)
        end
        looking = false
        UIManager:allowStandby()
        local n, none = 0, note("none")
        for _, f in ipairs(list) do if Covers.found(f) then n = n + 1 elseif waited < 300 then none[f] = sizeOf(f) end end
        notes():saveSetting("none", none); notes():flush()
        done(n)
    end
    UIManager:scheduleIn(1, check)
end

-- ---- reading books
local job
function Covers.busy() return job ~= nil end
local function inBook() local m = package.loaded["apps/reader/readerui"] return type(m) == "table" and m.instance ~= nil end
local function specs()
    local Screen = require("device").screen
    return { max_cover_w = math.floor(Screen:getWidth() / 3), max_cover_h = math.floor(Screen:getHeight() / 3) }
end
-- done(finished, covers found in the files): finished is false when a book was opened meanwhile; the rest waits for next time.
function Covers.run(files, done)
    local bim, UIManager = bookInfo(), require("ui/uimanager")
    if not bim or job then return false end
    local me = { queue = {}, all = files, skip = {} }
    for i, f in ipairs(files) do me.queue[i] = f end
    job = me
    local function finish(ok)
        notes():flush()
        if not ok then job = nil return done(false, 0) end
        local bare = {}
        for _, f in ipairs(me.all) do
            local i = info(f)
            if i and not i.has_cover then bare[#bare + 1] = f end
        end
        Covers.look(bare, function(n) job = nil; done(true, n) end)
    end
    local step
    local function guarded()
        local ok, err = xpcall(step, debug.traceback)
        if not ok then logger.warn("MoodyShelf: scan:", err); job = nil; done(false, 0) end
    end
    step = function()
        if inBook() then return finish(false) end
        if bim:isExtractingInBackground() then return UIManager:scheduleIn(2, guarded) end
        local tries, again = note("tries"), note("again")
        if me.batch then
            for _, f in ipairs(me.batch) do
                if not info(f) or Covers.unread(f, info(f)) then -- this is where it stopped
                    tries[f] = (tries[f] or 0) + 1
                    if tries[f] >= 2 * TRIES then me.skip[f] = true end
                    break
                end
            end
        end
        local left, seen = {}, {}
        for _, f in ipairs(me.queue) do
            if not seen[f] and not me.skip[f] and lfs.attributes(f, "mode") == "file" and Covers.unread(f, info(f)) then left[#left + 1] = f elseif not me.skip[f] then tries[f] = nil end
            seen[f] = true
        end
        notes():saveSetting("tries", tries); notes():saveSetting("again", again)
        if #left == 0 then return finish(true) end
        me.queue = left
        -- one that keeps stopping the work goes last, so the others get their turn
        local place = {}
        for i, f in ipairs(left) do place[f] = i end
        table.sort(left, function(a, b)
            local x, y = tries[a] or 0, tries[b] or 0
            if x ~= y then return x < y end
            return place[a] < place[b]
        end)
        local batch, todo = {}, {}
        for i = 1, math.min(BATCH, #left) do
            local f = left[i]
            local now = info(f)
            if now and gaveUp(now) then again[f] = true end
            -- forget earlier interruptions, or KOReader gives up on it after three
            if (tries[f] or 0) < TRIES then pcall(bim.deleteBookInfo, bim, f) end
            batch[i], todo[i] = f, { filepath = f, cover_specs = specs() }
        end
        me.batch = batch
        if not bim:extractInBackground(todo) then return finish(false) end
        UIManager:scheduleIn(4, guarded)
    end
    guarded()
    return true
end

function Covers.allow(file)
    local t = note("none")
    t[file] = nil
    notes():saveSetting("none", t)
end
-- Start over for these books: forget what was noted down about them.
function Covers.forget(files)
    local bim = bookInfo()
    for _, kind in ipairs({ "tries", "again", "none" }) do
        local t = note(kind)
        for _, f in ipairs(files) do t[f] = nil end
        notes():saveSetting(kind, t)
    end
    notes():flush()
    for _, f in ipairs(files) do
        if bim then pcall(bim.deleteBookInfo, bim, f) end
        require("ms_data").forget(f)
    end
end

return Covers
