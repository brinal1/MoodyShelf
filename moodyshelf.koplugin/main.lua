--[[ MoodyShelf: a reading dashboard for KOReader. License: AGPL-3.0, like KOReader. ]]
local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local _ = require("gettext")

local Store = require("ms_store")
local Data = require("ms_data")
local Dash = require("ms_screen")
local Actions = require("ms_actions")
local Bridge = require("ms_simpleui")
local Home = require("ms_home")
local Popup = require("ms_popup")
local UI = require("ms_ui")
local Bar = require("ms_bar")

local MoodyShelf = WidgetContainer:extend{ name = "moodyshelf", is_doc_only = false }
local started, bridged

function MoodyShelf:init()
    Store.init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    pcall(function() require("ms_packs").adopt() end)
    Bridge.prepareFont()
    Store.on_theme = function()
        UIManager:unschedule(MoodyShelf.dress)
        UIManager:scheduleIn(0.5, MoodyShelf.dress)
    end
    if self.ui.document then
        Home.rest()
        UI.watchBook(self.ui)
        local fine, why = pcall(Bar.page.attach, self.ui)
        if not fine then logger.warn("MoodyShelf: page of a book:", why) end
    end
    -- As early as possible: Simple UI builds its home screen right after the plugins start.
    pcall(function() require("ms_tint").install() end)
    pcall(function() require("ms_edge").install() end)
    pcall(function() require("ms_lock").install() end)
    pcall(Popup.dressUSB)
    local ok, err = pcall(Bar.install)
    if not ok then logger.warn("MoodyShelf: menu button:", err) end
    self:joinSimpleUI()
    if not self.ui.document then
        UIManager:nextTick(function()
            local late = not bridged
            self:joinSimpleUI()
            -- Simple UI can lose the page when it is updated or reset, or a preset is chosen:
            -- as long as the setting is on, it is put back at the next start.
            if bridged and Store.get("sui_home", true) and (not Store.get("sui_home_placed") or not started and not Home.isHome()) then
                local ok, res = pcall(Home.place)
                if not ok then logger.warn("MoodyShelf: home screen:", res) end
                if ok and res then Store.set("sui_home_placed", true) end
            elseif bridged and Store.get("sui_home_placed") and not Store.get("sui_home", true) then
                pcall(Home.repair)
            elseif late and Home.isPlaced() then
                Home.rebuild()
            end
            if bridged then pcall(Home.watch) end
            -- Asked once, of people who had it and no longer do: 0.9.4 could leave them without it.
            if bridged and not Store.get("sui_home_asked") then
                Store.set("sui_home_asked", true)
                if Store.get("sui_home_placed") and not Store.get("sui_home", true) then
                    UIManager:scheduleIn(1, MoodyShelf.offerHome)
                end
            end
            MoodyShelf.dress()
            UI.watchBrowser(self.ui)
            if UI.on() then
                self:beHome()
            elseif not started and Store.get("open_on_start", false) then
                UIManager:scheduleIn(0.5, function() if not self.ui.document then self:onShowMoodyShelf() end end) -- on top of Simple UI's home
            end
            started = true
        end)
    end
end

-- This file browser is only the ground MoodyShelf stands on.
function MoodyShelf:beHome()
    local fm = self.ui
    local home = fm.onHome
    fm.onHome = function(this, ...)
        if UI.on() then MoodyShelf.show(this) return true end
        return home(this, ...)
    end
    if not fm.selected_files then MoodyShelf.show(fm) end -- unless KOReader is in the middle of choosing files
end

function MoodyShelf:joinSimpleUI()
    if bridged then return end
    bridged = Bridge.register(function()
        local FM = require("apps/filemanager/filemanager")
        MoodyShelf.show(FM.instance)
    end)
    if bridged then pcall(function() require("ms_tint").simpleUI() end) end
end

function MoodyShelf.offerHome()
    Popup.ask({
        text = _("Make MoodyShelf your Simple UI home screen?\n\nIt then opens every time KOReader starts. You can change this under Tools > MoodyShelf > My UI."),
        ok_text = _("Yes"), cancel_text = _("Not now"),
        ok_callback = function()
            Store.set("sui_home", true)
            local ok, err = pcall(Home.place)
            if not ok then logger.warn("MoodyShelf: home screen:", err) end
        end })
end

local function offerScan(app)
    if Actions.offerTheme(app) then return end
    if #Data.pending == 0 or Store.get("scan_offered") then return end
    Store.set("scan_offered", true)
    Popup.ask({ text = _("Welcome to MoodyShelf!\n\nScan your library now for genres, moods and covers? You need this for recommendations. You can also do it later under Tools > MoodyShelf > Library."),
        ok_text = _("Scan"), ok_callback = function() Actions.scan(app) end })
end
Home.on_loaded = function(app) offerScan(app); Actions.scanQuietly(app) end

-- Simple UI follows the style, when it is installed.
function MoodyShelf.dress()
    if not Bridge.needed() then return end
    -- Changing Simple UI takes a few seconds in which taps wait. So not while someone is
    -- still choosing, but once, when the lists are closed, and with a word about it.
    if (require("ms_page").open_count or 0) > 0 then
        UIManager:unschedule(MoodyShelf.dress)
        UIManager:scheduleIn(0.4, MoodyShelf.dress)
        return
    end
    local wait
    if started then
        wait = Popup.wait(_("Putting up your theme…"))
        UIManager:forceRePaint()
    end
    local ok, changed, first = pcall(Bridge.syncIfNeeded)
    if wait then UIManager:close(wait) end
    if not ok then logger.warn("MoodyShelf: Simple UI style:", changed) return end
    if not changed then return end
    if first then
        Popup.info(_("MoodyShelf is now your Simple UI home screen and theme.\n\nRestart KOReader once so that the font changes everywhere. Your earlier home screen is hidden, not deleted. To get it or your old look back, use Tools > MoodyShelf > My UI."))
    end
end

function MoodyShelf:onDispatcherRegisterActions()
    Dispatcher:registerAction("moodyshelf_show", { category = "none", event = "ShowMoodyShelf", title = _("MoodyShelf dashboard"), general = true })
    Dispatcher:registerAction("moodyshelf_panel", { category = "none", event = "ShowMoodyShelfPanel", title = _("MoodyShelf panel (Wi-Fi, light, folders)"), general = true })
end

function MoodyShelf:menuItems()
    local standin = UI.standin(self.ui)
    return Actions.touchMenu(function() return Dash.instance or Home.active() or standin end,
        function() self:onShowMoodyShelf() end,
        function() if Dash.instance then Dash.instance:onAskClose() end end,
        self.ui and self.ui.document and function() self.ui:onHome() end or nil)
end
Bar.items = function(ui) return (ui.moodyshelf or MoodyShelf).menuItems(ui.moodyshelf or { ui = ui, onShowMoodyShelf = MoodyShelf.onShowMoodyShelf }) end

function MoodyShelf:addToMainMenu(menu_items)
    menu_items.moodyshelf = { text = _("MoodyShelf"), sorting_hint = "tools",
        sub_item_table_func = function()
            return self:menuItems()
        end }
end

function MoodyShelf.show(ui, tab)
    if Dash.instance then UI.dropSplash() return end
    -- statistics of an open book are still in memory: write them first
    if ui and ui.document and ui.statistics and ui.statistics.insertDB then pcall(ui.statistics.insertDB, ui.statistics) end
    Data.dirty = true
    local home = UI.on() and ui ~= nil and not ui.document
    -- as the home, a page of its own: KOReader's file list underneath shouldn't flash up
    local wait = home and UI.splash and UI.splash() or Popup.wait(_("Reading your shelves…"))
    UIManager:forceRePaint()
    local ok, res = xpcall(function() return Dash:new{ ui = ui, tab = tab, home = home, reopen = function(t) MoodyShelf.show(ui, t) end } end, debug.traceback)
    UI.dropSplash()
    UI.closed_at = nil
    UIManager:close(wait)
    if not ok then
        logger.err("MoodyShelf:", res)
        Popup.info(_("MoodyShelf could not open. The details are in crash.log."))
        return
    end
    Dash.instance = res
    UIManager:show(res)
    offerScan(res)
    Actions.scanQuietly(res)
end
UI.show = MoodyShelf.show

function MoodyShelf:onShowMoodyShelfPanel() return UI.panel(self.ui) end
-- The file browser goes when KOReader closes or a book opens: whatever stands on it goes too.
function MoodyShelf:onCloseWidget()
    local D = Dash.instance
    if D and D.ui == self.ui then
        UI.closePages()
        UIManager:close(D)
    end
end

function MoodyShelf:onShowMoodyShelf()
    -- as the home screen, it takes the book's place instead of lying on top of it
    if UI.on() and self.ui and self.ui.document and self.ui.onHome then self.ui:onHome() return true end
    MoodyShelf.show(self.ui)
    return true
end

-- New reading: recalculate the next time a card or the dashboard is shown.
function MoodyShelf:onReaderReady() pcall(Bar.page.quiet, self.ui) end
function MoodyShelf:onCloseDocument() Bar.page.free(); Data.dirty = true; UI.closed_at = os.time() end

return MoodyShelf
