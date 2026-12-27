--[[ MoodyShelf as Simple UI's home screen: the whole dashboard, tabs included,
drawn by one home screen module that fills the page. ]]
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Screen = Device.screen

local Canvas = require("ms_canvas")
local Data = require("ms_data")
local Dash = require("ms_screen")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local W = require("ms_widgets")
local S = Canvas.S

local Home = { ID = "moodyshelf_home" }
local LAYOUT, PFX = "simpleui_layout", "simpleui_hs_"

local function sui(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
local function engine() return package.loaded["engines/sui_screen_engine"] end
local function fileManager() return require("apps/filemanager/filemanager").instance end

-- The dashboard without its own window. It is not part of the widget tree, so
-- events meant for a window (Close, ShowingReader...) never reach it.
local View = setmetatable({}, { __index = Dash })
View.__index = View

local view
function Home.view()
    if not view then
        view = setmetatable({ embedded = true, is_open = false, dithered = true }, View)
        view.actions = require("ms_actions")
        view.body = Dash.Body:new{ dash = view, dimen = Geom:new{ x = 0, y = 0, w = 100, h = 100 } }
        view.tick = function() view:onTick() end
    end
    return view
end
-- The dashboard people are looking at, if it is the one on the home screen.
function Home.active() return view and view.on_screen and view or nil end

local function screens()
    local E, out = engine(), {}
    if not E or not E.visible then return out end
    for _, id in ipairs(E.visibleScreenIds and E.visibleScreenIds() or { "hs" }) do
        local w = E.visible(id)
        if w then out[#out + 1] = w end
    end
    return out
end
function View:refresh(flash)
    self.body:drop()
    for _, w in ipairs(screens()) do UIManager:setDirty(w, flash and "flashui" or "ui", nil, true) end
end
function View:reload()
    Data.load()
    Shelf.freeCovers()
    self:refresh(true)
end
function View:openBook(b)
    if not b.file then return self:bookOptions(b) end
    self.actions.open(fileManager(), b.file)
end
-- While a book is open only the page itself is kept, not the art it was made of.
function Home.rest() if view then require("ms_scene").free(view); if view.wall then view.wall:free(); view.wall, view.wall_id = nil, nil end end end
function View:onAskClose() return true end
function View:onClose() return true end

-- Simple UI has painted its wallpaper already: keep it as the background.
function View:wallpaper(c)
    local WP = sui("features/sui_wallpaper")
    self.over_picture = false
    if WP and WP.isWallpaperPaintedOnHome and WP.isWallpaperPaintedOnHome() and self.behind then
        c.bb:blitFrom(self.behind, 0, 0, self.body.at_x, self.body.at_y, self.body.dimen.w, self.body.dimen.h)
        self.over_picture = true
    else
        Dash.wallpaper(self, c)
    end
end

-- What the drawn page depends on, apart from its size.
local function state(v)
    return table.concat({ Store.changes or 0, Data.loads or 0, os.date("%Y-%m-%d"), v.tab, v.page, v.month, v.year or 0, v.filter, tostring(Store.theme().wallpaper), tostring(_G.G_reader_settings and G_reader_settings:isTrue("night_mode")) }, "|")
end
function View:render(bbtype)
    Dash.render(self, bbtype)
    self.drawn = state(self)
end
-- Simple UI builds its home screen anew each time it shows it. Drawing ours again is only
-- needed when something changed; over Simple UI's own picture it always is.
function View:keep()
    if self.body.cache and not self.over_picture and self.drawn == state(self) then
        if self.clock_at then self:setClock() end
    else self.body:drop() end
end
function View:setClock()
    local a = self.clock_at
    self.body.cache:blitFrom(self.clock_bg, a.x, a.y, 0, 0, a.w, a.h)
    self:redrawClock(a)
end

function View:onTick()
    if not self.on_screen then return end
    self:schedule()
    local top, mine = UIManager:getTopmostVisibleWidget(), false
    for _, w in ipairs(screens()) do if w == top then mine = true end end
    if self.day ~= os.date("%d") then self.day = os.date("%d"); if mine then return self:reload() end end
    local a = self.clock_at
    if not mine or not a or not self.body.cache then return end
    self:setClock()
    UIManager:setDirty(top, "ui", Geom:new{ x = self.body.at_x + a.x, y = self.body.at_y + a.y, w = a.w, h = a.h })
end

-- Reading the library can take a moment: show the page first, then fill it.
local loading
local function loadSoon()
    if loading then return end
    loading = true
    UIManager:scheduleIn(0.2, function()
        loading = false
        local ok, err = pcall(function() Home.view():reload() end)
        if not ok then
            logger.err("MoodyShelf:", err)
            Data.dirty = false
            Home.view().failed = true
            Home.view():refresh()
        elseif Home.on_loaded then Home.on_loaded(Home.view()) end
    end)
end

local Page = InputContainer:extend{ width = nil, height = nil, gap = 0 }
function Page:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.width, h = self.height }
    self.area = Geom:new{ x = 0, y = 0, w = self.width, h = self.height }
    local function area() return self.area end
    self.ges_events = { MoodyTap = { GestureRange:new{ ges = "tap", range = area } }, MoodyHold = { GestureRange:new{ ges = "hold", range = area } } }
end
function Page:getSize() return self.dimen end
function Page:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local v = Home.view()
    -- use the empty margins Simple UI leaves at the sides and above
    local core = sui("infra/sui_core")
    local top = core and core.getContentTop and core.getContentTop() or y
    local up = y - top <= self.gap + 2 and math.max(0, y - top) or 0
    local a = self.area
    a.x, a.y, a.w, a.h = 0, y - up, bb:getWidth(), self.height + up
    v.body.dimen.w, v.body.dimen.h = a.w, a.h
    if not Data.books or Data.dirty then
        if not v.failed then loadSoon() end
        if not Data.books then
            local c = Canvas.new(bb, Store.theme())
            local w = math.floor(a.w * 0.7)
            W.frame(c, (a.w - w) / 2, a.y + a.h * 0.4, w, S(70))
            c:text(v.failed and "MoodyShelf couldn't read your library" or "Reading your shelves…", (a.w - w) / 2, a.y + a.h * 0.4 + S(24), { size = 15, align = "center", w = w })
            return
        end
    end
    v.behind = bb
    v.on_screen = true
    v.body.at_x, v.body.at_y = a.x, a.y
    local ok, err = xpcall(function() v.body:paintTo(bb, a.x, a.y) end, debug.traceback)
    v.behind = nil
    if not ok then logger.err("MoodyShelf:", err) return end
    if not v.day then v.day = os.date("%d") end
    if v.clock_at then v:schedule() end
end
local function hit(ges, kind)
    local v = Home.view()
    if not v.canvas or not v.body.cache then return end
    return v.canvas:hit(ges.pos.x - (v.body.at_x or 0), ges.pos.y - (v.body.at_y or 0), kind)
end
function Page:onMoodyTap(_, ges)
    local f = hit(ges, "tap")
    if f then f() return true end
end
-- A hold on anything else opens Simple UI's own settings for the page.
function Page:onMoodyHold(_, ges)
    local f = hit(ges, "hold")
    if f then f() return true end
end
-- Simple UI hands sideways swipes here first.
function Page:onSwipe(_, ges)
    local v = Home.view()
    local before = v.page
    if ges.direction == "west" then v:onNextPage() elseif ges.direction == "east" then v:onPrevPage() end
    if v.page ~= before then return true end
    -- nothing to turn: only pass it on if Simple UI has another page of its own
    for _, w in ipairs(screens()) do if (tonumber(w._total_pages) or 1) > 1 then return false end end
    return ges.direction == "west" or ges.direction == "east"
end
function Page:onCloseWidget()
    local v = Home.view()
    v.on_screen = false
    UIManager:unschedule(v.tick)
end

local function pageHeight(ctx)
    local core, Config, store = sui("infra/sui_core"), sui("infra/sui_config"), sui("infra/sui_store")
    local screen = type(ctx) == "table" and ctx._screen_widget
    local h = screen and tonumber(screen._layout_content_h) or core and core.getContentHeight and core.getContentHeight() or Screen:getHeight()
    local pfx = type(ctx) == "table" and ctx.pfx or PFX
    local gap = core and core.MOD_GAP or Screen:scaleBySize(23)
    if Config and Config.getModuleGapPx then gap = tonumber(Config.getModuleGapPx(Home.ID, pfx, gap)) or gap end
    h = h - gap
    -- room for Simple UI's page bar, when there are other pages
    if screen and (tonumber(screen._total_pages) or 1) > 1 and not (store and store:isTrue(pfx .. "pagination_hidden")) then
        h = h - Screen:scaleBySize(40)
    end
    return math.max(200, math.floor(h)), gap
end

function Home.module()
    local m = { id = Home.ID, name = "MoodyShelf", category = "extras", enabled_key = Home.ID .. "_enabled", default_on = false,
        is_book_mod = true, has_covers = true, owns_chrome = true }
    function m.build(w, ctx)
        local h, gap = pageHeight(ctx)
        Home.view():keep()
        return Page:new{ width = math.floor(w), height = h, gap = gap }
    end
    function m.getHeight(ctx) return (pageHeight(ctx)) end
    -- what a long press shows, above Simple UI's own Appearance and Top Margin
    function m.getMenuItems(menu)
        return require("ms_actions").windowMenu(Home.view(), menu and menu.refresh or function() end)
    end
    return m
end

-- ---------------------------------------------------------------- placing it
local function pageIds(page)
    local set = {}
    for _, e in ipairs(page.modules or {}) do set[type(e) == "table" and e.id or e] = true end
    return set
end
function Home.isPlaced()
    local store = sui("infra/sui_store")
    local layout = store and store:get(LAYOUT)
    for _, p in ipairs(type(layout) == "table" and layout.pages or {}) do
        if not p.hidden and pageIds(p)[Home.ID] then return true end
    end
    return false
end

-- Puts MoodyShelf first and hides (never deletes) the pages that were there.
function Home.place()
    local L, R = sui("infra/sui_layout"), sui("modules/moduleregistry")
    if not L or not R or not R.get(Home.ID) then return false end
    if Home.isPlaced() then return true end
    local layout = L.load(PFX, LAYOUT)
    for i = #layout.pages, 1, -1 do -- one of ours left over, hidden by hand
        if pageIds(layout.pages[i])[Home.ID] then table.remove(layout.pages, i) end
    end
    for _, p in ipairs(layout.pages) do
        if not p.hidden then p.hidden = true; p.moodyshelf_hid = true end
    end
    table.insert(layout.pages, 1, { id = 1, modules = {} })
    for i, p in ipairs(layout.pages) do p.id = i end
    L.load(PFX, LAYOUT)
    layout.pages[1].modules[1] = Home.ID
    L.save(layout, PFX, LAYOUT, "hs", { silent = true })
    local store = sui("infra/sui_store")
    store:set(PFX .. Home.ID .. "_enabled", true)
    Home.rebuild()
    return true
end
function Home.remove()
    local L = sui("infra/sui_layout")
    if not L then return end
    local layout = L.load(PFX, LAYOUT)
    for i = #layout.pages, 1, -1 do
        local p = layout.pages[i]
        for k = #p.modules, 1, -1 do if L.entryId(p.modules[k]) == Home.ID then table.remove(p.modules, k); p.was_ours = true end end
        if p.was_ours and #p.modules == 0 and #layout.pages > 1 then table.remove(layout.pages, i) end
        p.was_ours = nil
        if p.moodyshelf_hid then p.hidden, p.moodyshelf_hid = nil, nil end
    end
    for i, p in ipairs(layout.pages) do p.id = i end
    L.save(layout, PFX, LAYOUT, "hs", { silent = true })
    sui("infra/sui_store"):set(PFX .. Home.ID .. "_enabled", false)
    if view then view.on_screen = false; UIManager:unschedule(view.tick) end
    Home.rebuild()
end
function Home.rebuild()
    local E = engine()
    if E and E.rebuildAllLayouts then
        local ok, err = pcall(E.rebuildAllLayouts, { keep_wallpaper = true })
        if not ok then logger.warn("MoodyShelf: home screen:", err) end
    end
    for _, w in ipairs(screens()) do UIManager:setDirty(w, "ui") end
end

return Home
