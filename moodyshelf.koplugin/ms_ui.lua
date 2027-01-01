--[[ MoodyShelf as the whole user interface: it opens when KOReader starts and after every
book, in place of Simple UI. KOReader's file browser stays underneath, one tap away. ]]
local Device = require("device")
local UIManager = require("ui/uimanager")
local logger = require("logger")

local Popup = require("ms_popup")
local Store = require("ms_store")

local UI = { show = nil } -- show(ui, tab): set by main.lua

function UI.simpleUI() -- is it running now?
    local m = package.loaded["infra/sui_core"]
    return type(m) == "table"
end
-- Installed, whether it is running or switched off.
function UI.folder()
    local lfs = require("libs/libkoreader-lfs")
    local dirs = { require("ms_theme").dir:gsub("/[^/]*$", ""), require("datastorage"):getDataDir() .. "/plugins", "plugins" }
    for _, d in ipairs(dirs) do if lfs.attributes(d .. "/simpleui.koplugin", "mode") == "directory" then return d .. "/simpleui.koplugin" end end
end
function UI.installed() return UI.simpleUI() or UI.folder() ~= nil end
function UI.wanted() return Store.get("full_ui", false) end
function UI.on() return UI.wanted() and not UI.simpleUI() end

local function fileManager() local m = package.loaded["apps/filemanager/filemanager"] return type(m) == "table" and m.instance or nil end
local function reader() local m = package.loaded["apps/reader/readerui"] return type(m) == "table" and m.instance or nil end
local function dash()
    return require("ms_screen").instance or require("ms_home").active()
end

-- Our windows above this one, closed first.
function UI.closePages()
    local open = {}
    for _, w in ipairs(UIManager._window_stack) do
        local n = w.widget and w.widget.name
        if n == "moodyshelf_page" or n == "moodyshelf_popup" or n == "moodyshelf_panel" then open[#open + 1] = w.widget end
    end
    for i = #open, 1, -1 do UIManager:close(open[i]) end
end

-- A plain page in the theme's colors while a book closes and the library is read. It is up
-- before the book starts to close, and stays the same page until MoodyShelf is there.
local waiting
function UI.dropSplash() if waiting then UIManager:close(waiting); waiting = nil end end
function UI.closing() -- a book was closed just now
    return UI.closed_at ~= nil and os.time() - UI.closed_at < 60
end
function UI.watchBook(ui) -- the book's own way home
    UI.closed_at = nil
    if type(ui.onHome) ~= "function" then return end
    local home = ui.onHome
    ui.onHome = function(this, ...)
        if UI.on() and this.document then
            UI.closed_at = os.time()
            local ok = pcall(function()
                UI.closePages()
                UI.splash()
                UIManager:forceRePaint()
                UIManager:scheduleIn(15, UI.dropSplash) -- in case something else opens instead
            end)
            if not ok then pcall(UI.dropSplash)
            elseif type(this.onClose) == "function" then
                -- the page is off the screen already: one flash less
                local close, own = this.onClose, rawget(this, "onClose")
                this.onClose = function(me, full)
                    me.onClose = own
                    if full == nil then full = false end
                    return close(me, full)
                end
            end
        end
        return home(this, ...)
    end
end
function UI.splash()
    local again = waiting ~= nil
    UI.dropSplash()
    UIManager:unschedule(UI.dropSplash)
    local words = UI.closing() and "Closing book…" or "Opening your shelves…"
    local Canvas = require("ms_canvas")
    local Geom = require("ui/geometry")
    local Screen = Device.screen
    local w, h = Screen:getWidth(), Screen:getHeight()
    local splash = require("ui/widget/widget"):new{ name = "moodyshelf_splash", covers_fullscreen = true, dimen = Geom:new{ x = 0, y = 0, w = w, h = h } }
    function splash:getSize() return self.dimen end
    local function draw(_, bb)
        local t = Store.theme()
        local c = Canvas.new(bb, t)
        c:rect(0, 0, w, h, t.bg)
        local ink = require("ms_theme").on(t.bg)
        c:emblem(w / 2, h * 0.42, Canvas.S(34), { mascot = true, detail = t.bg })
        c:text(words, 0, h * 0.5, { size = 20, title = true, align = "center", w = w, color = ink })
    end
    function splash:paintTo(bb) -- a book may still be closing underneath, but this page is ours
        draw(self, bb)
        if Device.screen.night_mode and require("ms_night").wanted() then bb:invertRect(0, 0, w, h) end
    end
    waiting = splash
    UIManager:show(splash, again and "ui" or "full") -- the second time it only comes back on top
    return splash
end

-- ---- the panel
local function with(fn)
    local app = dash()
    if app then return fn(app) end
    UI.show(reader() or fileManager())
    app = dash()
    if app then fn(app) end
end
-- Takes the dashboard's place while it is closed: changes only need saving.
function UI.standin(ui)
    local Data = require("ms_data")
    return { ui = ui, actions = require("ms_actions"), refresh = function() end, peek = function() end, reload = function() Data.dirty = true end,
        bookOptions = function() end, openBook = function(_, b) require("ms_actions").open(ui, b.file) end }
end
local GO = {
    home = function() local r = reader(); if r then r:onHome() end end, -- closes the book; MoodyShelf or the file browser follows
    folders = function() with(function(app) app.actions.folders(app) end) end,
    collections = function() with(function(app) app.actions.collections(app) end) end,
    recent = function() with(function(app) app.actions.recent(app) end) end,
    search = function() with(function(app) app.actions.search(app) end) end,
    get = function() with(function(app) app.actions.getBooks(app) end) end,
    edit = function() with(function(app) app.actions.editPanel(app) end) end,
    edit_book = function() require("ms_actions").editPanel(UI.standin(reader()), true) end,
    about = function() local r = reader(); if r then require("ms_actions").about(UI.standin(r)) end end,
    trackers = function() local r = reader(); if r then require("ms_actions").updateOn(UI.standin(r)) end end,
    notes = function() local r = reader(); if r then require("ms_actions").notes(UI.standin(r)) end end,
    share = function() local r = reader(); if r then require("ms_actions").shareProgress(UI.standin(r)) end end,
    theme = function()
        if reader() and not dash() then return require("ms_actions").themes(UI.standin(reader())) end
        with(function(app) app.actions.themes(app) end)
    end,
    goals = function() with(function(app) app.actions.goals(app) end) end,
    shelf = function() with(function(app) app:go("shelf") end) end,
    stats = function() with(function(app) app:go("today") end) end,
    continue = function() with(function(app)
        local b = require("ms_data").current()
        if b and b.file then app:openBook(b) else Popup.note("No book open yet") end
    end) end,
    random = function() with(function(app)
        local books = {}
        for _, b in ipairs(require("ms_data").books) do if b.file and b.status == "unread" then books[#books + 1] = b end end
        if #books == 0 then return Popup.note("You've read everything. Wow!") end
        math.randomseed(os.time())
        app.actions.book(app, books[math.random(#books)])
    end) end,
    settings = function() local app = dash() or UI.standin(reader() or fileManager()); require("ms_actions").settings(app) end,
    menu = function()
        local ui = reader() or fileManager()
        if ui and ui.menu and ui.menu.onShowMenu then ui.menu:onShowMenu() end
    end,
    files = function()
        local r = reader()
        if r then return r:onHome() end
        UI.files()
    end,
}
-- KOReader's own file browser. The house at its top left leads back.
function UI.files()
    local D = require("ms_screen").instance
    UI.closePages()
    if D then UIManager:close(D) end
    if UI.on() and not Store.get("files_told") then
        Store.set("files_told", true)
        Popup.info("This is KOReader's own file browser. Tap the house at the top left to come back to MoodyShelf.")
    end
end
-- Two arrows next to the house in KOReader's file browser: down opens all folders as a tree, up goes up one folder.
function UI.dressBrowser(fm)
    local bar = fm.title_bar
    if UI.simpleUI() or not Store.get("browse_buttons", true) or not bar or bar.moody_browse or not bar.left_button or not fm.file_chooser then return end
    local IconButton = require("ui/widget/iconbutton")
    local house = bar.left_button
    local size, pad = house.width, house.padding
    local gap = Device.screen:scaleBySize(12)
    house.padding_right = math.floor(gap / 2) -- its taps reached across the next two
    house:update()
    local function go(path) fm.file_chooser:changeToPath(path) end
    local function add(n, icon, tap, words, turned)
        local b = IconButton:new{ icon = icon, icon_rotation_angle = turned or 0, width = size, height = size, padding = pad, padding_left = math.ceil(gap / 2), padding_right = math.floor(gap / 2), padding_bottom = house.padding_bottom,
            overlap_offset = { pad + n * (size + gap) - math.ceil(gap / 2), 0 }, show_parent = bar.show_parent, callback = tap, hold_callback = function() Popup.note(words) end }
        table.insert(bar, b)
        return b
    end
    bar.moody_browse = {
        add(2, "move.up", function()
            local chooser = fm.file_chooser
            if chooser.path == "/" then return Popup.note("This is the top folder") end
            if G_reader_settings:isTrue("lock_home_folder") and chooser.path == G_reader_settings:readSetting("home_dir") then
                return Popup.note("Your home folder is locked in KOReader's settings")
            end
            chooser:onFolderUp()
        end, "Up one folder"),
        add(1, "chevron.up", function() require("ms_actions").browse(fm.file_chooser.path, go) end, "Browse all folders", 180),
    }
end
local dressed
function UI.watchBrowser(fm)
    local FM = package.loaded["apps/filemanager/filemanager"]
    if not dressed and type(FM) == "table" and FM.setupLayout then
        dressed = true
        local setup = FM.setupLayout
        FM.setupLayout = function(this, ...)
            local res = setup(this, ...)
            local ok, err = pcall(UI.dressBrowser, this)
            if not ok then logger.warn("MoodyShelf: file browser:", err) end
            return res
        end
    end
    if fm and not fm.document then
        local ok, err = pcall(UI.dressBrowser, fm)
        if not ok then logger.warn("MoodyShelf: file browser:", err) end
    end
end

function UI.panel(ui)
    local Panel = require("ms_panel")
    for _, w in ipairs(UIManager._window_stack) do if w.widget and w.widget.name == Panel.name then return true end end
    local r = reader()
    UIManager:show(Panel:new{ ui = r or fileManager() or ui, in_book = r ~= nil, go = function(name) UIManager:nextTick(GO[name]) end })
    return true
end

-- ---- gestures set up in KOReader work on MoodyShelf too, where nothing of ours is touched
function UI.gesture(ui, ges)
    if not ui or type(ui._ordered_touch_zones) ~= "table" then return false end
    local g = ui.gestures
    if type(g) ~= "table" or type(g.gestures) ~= "table" then return false end
    for _, z in ipairs(ui._ordered_touch_zones) do
        local id = z.def and z.def.id
        local set = id == "multiswipe" and g.multiswipes_enabled or type(g.gestures[id]) == "table" and next(g.gestures[id])
        if id and set and z.gs_range:match(ges) then
            -- up and down along an edge share a place: the wrong one says no
            local ok, res = require("ms_edge").route(ui, function() return z.handler(ges) end)
            if not ok or res then return true end
        end
    end
    return false
end

-- ---- on and off
local function restart()
    G_reader_settings:flush()
    local ui = reader() or fileManager()
    if ui and Device:canRestart() then return ui:handleEvent(require("ui/event"):new("Restart")) end
    Popup.info("Please close and start KOReader once.")
end
function UI.turnOn(done)
    if not UI.simpleUI() then
        Store.set("full_ui", true)
        if done then done() end
        local D = require("ms_screen").instance
        if D then D:becomeHome() elseif fileManager() and not reader() then UI.show(fileManager()) end
        Popup.info("MoodyShelf is your home now. It opens when KOReader starts and when you close a book.\n\nTap the arrow at the top, or swipe down from the top edge, for Wi-Fi, light, folders and more.")
        return
    end
    Popup.confirm("Use MoodyShelf instead of Simple UI?\n\nMoodyShelf then opens when KOReader starts and when you close a book. Simple UI is turned off, not deleted, and you can come back to it here at any time.\n\nKOReader restarts now.", "Yes, restart", function()
        local off = G_reader_settings:readSetting("plugins_disabled") or {}
        off.simpleui = true
        G_reader_settings:saveSetting("plugins_disabled", off)
        if G_reader_settings:readSetting("start_with") == "homescreen_simpleui" then -- known to Simple UI alone
            G_reader_settings:saveSetting("start_with", "filemanager")
            Store.set("sui_started", true)
        end
        Store.set("full_ui", true)
        Store.set("sui_off", true)
        restart()
    end)
end
function UI.turnOff(done)
    if Store.get("sui_off") then
        Popup.confirm("Go back to Simple UI?\n\nKOReader restarts now.", "Yes, restart", function()
            local off = G_reader_settings:readSetting("plugins_disabled") or {}
            off.simpleui = nil
            G_reader_settings:saveSetting("plugins_disabled", off)
            if Store.get("sui_started") then G_reader_settings:saveSetting("start_with", "homescreen_simpleui") end
            for _, k in ipairs({ "full_ui", "sui_off", "sui_started" }) do Store.set(k, nil) end
            restart()
        end)
        return
    end
    Store.set("full_ui", false)
    local D = require("ms_screen").instance
    if D then D.home = false; D:refresh() end
    if done then done() end
end

return UI
