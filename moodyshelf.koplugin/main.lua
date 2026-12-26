--[[ MoodyShelf: a reading dashboard for KOReader. License: AGPL-3.0, like KOReader. ]]
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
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

local MoodyShelf = WidgetContainer:extend{ name = "moodyshelf", is_doc_only = false }
local started, bridged

function MoodyShelf:init()
    Store.init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    Bridge.prepareFont()
    Store.on_theme = function()
        UIManager:unschedule(MoodyShelf.dress)
        UIManager:scheduleIn(0.5, MoodyShelf.dress)
    end
    if self.ui.document then Home.rest() end
    -- As early as possible: Simple UI builds its home screen right after the plugins start.
    pcall(function() require("ms_tint").install() end)
    pcall(function() require("ms_edge").install() end)
    self:joinSimpleUI()
    if not self.ui.document then
        UIManager:nextTick(function()
            local late = not bridged
            self:joinSimpleUI()
            -- once; after that it can be moved or removed in Simple UI like any page
            if bridged and Store.get("sui_home", true) and not Store.get("sui_home_placed") then
                local ok, res = pcall(Home.place)
                if not ok then logger.warn("MoodyShelf: home screen:", res) end
                if ok and res then Store.set("sui_home_placed", true) end
            elseif late and Home.isPlaced() then
                Home.rebuild()
            end
            MoodyShelf.dress()
            if not started and Store.get("open_on_start", false) then
                UIManager:scheduleIn(0.5, function() if not self.ui.document then self:onShowMoodyShelf() end end) -- on top of Simple UI's home
            end
            started = true
        end)
    end
end

function MoodyShelf:joinSimpleUI()
    if bridged then return end
    bridged = Bridge.register(function()
        local FM = require("apps/filemanager/filemanager")
        MoodyShelf.show(FM.instance)
    end)
    if bridged then pcall(function() require("ms_tint").simpleUI() end) end
end

local function offerScan(app)
    if #Data.pending == 0 or Store.get("scan_offered") then return end
    Store.set("scan_offered", true)
    local ConfirmBox = require("ui/widget/confirmbox")
    UIManager:show(ConfirmBox:new{ text = _("Welcome to MoodyShelf!\n\nScan your library now for genres, moods and covers? You need this for recommendations. You can also do it later under Tools > MoodyShelf > Library."),
        ok_text = _("Scan"), ok_callback = function() Actions.scan(app) end })
end
Home.on_loaded = offerScan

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
        wait = InfoMessage:new{ text = _("Putting up your theme…") }
        UIManager:show(wait)
        UIManager:forceRePaint()
    end
    local ok, changed, first = pcall(Bridge.syncIfNeeded)
    if wait then UIManager:close(wait) end
    if not ok then logger.warn("MoodyShelf: Simple UI style:", changed) return end
    if not changed then return end
    if first then
        UIManager:show(InfoMessage:new{ text = _("MoodyShelf is now your Simple UI home screen and theme.\n\nRestart KOReader once so that the font changes everywhere. Your earlier home screen is hidden, not deleted. To get it or your old look back, use Tools > MoodyShelf > Theme.") })
    end
end

function MoodyShelf:onDispatcherRegisterActions()
    Dispatcher:registerAction("moodyshelf_show", { category = "none", event = "ShowMoodyShelf", title = _("MoodyShelf dashboard"), general = true })
end

function MoodyShelf:addToMainMenu(menu_items)
    -- Changes made while the dashboard is closed only need saving.
    local standin = { ui = self.ui, refresh = function() end, peek = function() end,
        reload = function() Data.dirty = true end, bookOptions = function() end, openBook = function(_, b) Actions.open(self.ui, b.file) end }
    menu_items.moodyshelf = { text = _("MoodyShelf"), sorting_hint = "tools",
        sub_item_table_func = function()
            return Actions.touchMenu(function() return Dash.instance or Home.active() or standin end,
                function() self:onShowMoodyShelf() end,
                function() if Dash.instance then Dash.instance:onAskClose() end end)
        end }
end

function MoodyShelf.show(ui, tab)
    if Dash.instance then return end
    -- statistics of an open book are still in memory: write them first
    if ui and ui.document and ui.statistics and ui.statistics.insertDB then pcall(ui.statistics.insertDB, ui.statistics) end
    Data.dirty = true
    local wait = InfoMessage:new{ text = _("Reading your shelves…") }
    UIManager:show(wait)
    UIManager:forceRePaint()
    local ok, res = xpcall(function() return Dash:new{ ui = ui, tab = tab, reopen = function(t) MoodyShelf.show(ui, t) end } end, debug.traceback)
    UIManager:close(wait)
    if not ok then
        logger.err("MoodyShelf:", res)
        UIManager:show(InfoMessage:new{ text = _("MoodyShelf could not open. The details are in crash.log.") })
        return
    end
    Dash.instance = res
    UIManager:show(res)
    offerScan(res)
end

function MoodyShelf:onShowMoodyShelf()
    MoodyShelf.show(self.ui)
    return true
end

-- New reading: recalculate the next time a card or the dashboard is shown.
function MoodyShelf:onCloseDocument() Data.dirty = true end

return MoodyShelf
