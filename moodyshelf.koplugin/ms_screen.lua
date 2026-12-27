--[[ Full-screen dashboard. ]]
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Widget = require("ui/widget/widget")
local logger = require("logger")
local Screen = Device.screen

local Canvas = require("ms_canvas")
local Data = require("ms_data")
local Scene = require("ms_scene")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Theme = require("ms_theme")
local W = require("ms_widgets")
local S = Canvas.S

-- The drawn page. Kept apart from the window so that Simple UI can fit it between its own bars.
local Body = Widget:extend{ dash = nil }
function Body:getSize() return self.dimen end
function Body:paintTo(bb, x, y)
    self.at_x, self.at_y = x, y
    if self.cache and (self.cache_w ~= self.dimen.w or self.cache_h ~= self.dimen.h) then self:drop() end
    if not self.cache then self.dash:render(bb:getType()) end
    bb:blitFrom(self.cache, x, y, 0, 0, self.dimen.w, self.dimen.h)
end
function Body:drop() if self.cache then self.cache:free(); self.cache = nil end end

local Dash
Dash = InputContainer:extend{
    name = "moodyshelf_dashboard", -- Simple UI finds the window by this name
    covers_fullscreen = true,
    ui = nil,        -- FileManager or ReaderUI
    tab = "home",    -- "home" | "today" | "about" | "shelf"
    page = 1,
    month = 0,       -- months back from now, on the Month tab
    filter = "finished",
    is_open = true,
}

Dash.Body = Body

function Dash:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then
        self.key_events.AskClose = { { Device.input.group.Back } }
        self.key_events.NextPage = { { Device.input.group.PgFwd } }
        self.key_events.PrevPage = { { Device.input.group.PgBack } }
    end
    if Device:isTouchDevice() then
        for name, ges in pairs({ Tap = "tap", Hold = "hold", Swipe = "swipe" }) do
            self.ges_events[name] = { GestureRange:new{ ges = ges, range = self.dimen } }
        end
    end
    self.actions = require("ms_actions")
    self.dithered = true
    self.body = Body:new{ dash = self, dimen = Geom:new{ x = 0, y = 0, w = self.dimen.w, h = self.dimen.h } }
    self[1] = self.body
    self.tick = function() self:onTick() end
    Data.ensure()
end

-- ---------------------------------------------------------------- painting
function Dash:wallpaper(c)
    local t, w, h = c.theme, self.body.dimen.w, self.body.dimen.h
    c:rect(0, 0, w, h, t.bg)
    local file = Theme.wallpaperPath(t)
    if not file then
        if self.wall then self.wall:free(); self.wall, self.wall_id = nil, nil end
        return
    end
    local id = file .. w .. "x" .. h
    if self.wall_id ~= id then
        if self.wall then self.wall:free(); self.wall = nil end
        self.wall_id = id
        local RenderImage = require("ui/renderimage")
        local ok, img = pcall(RenderImage.renderImageFile, RenderImage, file, false)
        if ok and img then
            local iw, ih = img:getWidth(), img:getHeight()
            local k = math.max(w / iw, h / ih) -- fill the screen, crop the overflow
            self.wall = RenderImage:scaleBlitBuffer(img, math.ceil(iw * k), math.ceil(ih * k), true)
        else
            logger.warn("MoodyShelf: cannot load wallpaper", file)
        end
    end
    if self.wall then
        local ox, oy = math.floor((self.wall:getWidth() - w) / 2), math.floor((self.wall:getHeight() - h) / 2)
        c.bb:blitFrom(self.wall, 0, 0, ox, oy, w, h)
        if t.wallpaper_fade > 0 then
            if Theme.lum(t.bg) > 128 then c.bb:lightenRect(0, 0, w, h, t.wallpaper_fade / 100)
            else c.bb:darkenRect(0, 0, w, h, t.wallpaper_fade / 100) end
        end
    end
end

local function pattern(c, w, h)
    local t = c.theme
    if t.pattern == "none" then return false end
    local tint, strong = Theme.mix(t.card, t.accent, 0.28), Theme.mix(t.card, t.accent, 0.55)
    c:rect(0, 0, w, h, t.card)
    local q = S(9)
    if t.pattern == "gingham" then
        for x = 0, w, 2 * q do c:rect(x, 0, q, h, tint) end
        for y = 0, h - 1, 2 * q do
            local hh = math.min(q, h - y)
            c:rect(0, y, w, hh, tint)
            for x = 0, w, 2 * q do c:rect(x, y, q, hh, strong) end
        end
    elseif t.pattern == "stripes" then
        for x = 0, w, 2 * q do c:rect(x, 0, q, h, tint) end
    else
        for y = 0, math.floor(h / q) do
            for x = 0, math.floor(w / q) do
                if (x + y) % 2 == 0 and (y + 1) * q <= h then c:rrect(x * q + S(3), y * q + S(3), S(4), S(4), S(2), strong) end
            end
        end
    end
    return true
end

local function button(c, label, x, y, o)
    local size = o.size or 13
    local tw, th = c:measure(label, size, { bold = o.on })
    local w, h = o.w or tw + S(20), th + S(8)
    local t = c.theme
    if o.right then x = x - w end
    local btn, fill, ink, edge = Theme.resolve(t, "btn"), t.card, t.text, t.border
    if o.on then fill, ink = btn, Theme.resolve(t, "btn_text")
    elseif t.btn then fill, edge = Theme.mix(t.card, btn, 0.22), btn end -- buttons in the reader's own color
    c:rrect(x, y, w, h, math.floor(h / 2), fill)
    if not o.on then c:border(x, y, w, h, S(1), math.floor(h / 2), edge) end
    c:text(label, x, y + S(4), { size = size, bold = o.on, color = ink, align = "center", w = w })
    c:zone(x - S(2), y - S(6), w + S(4), h + S(12), o.tap)
    return w, h
end

function Dash:header(c)
    if self.embedded then return end -- Simple UI has the menu arrow and the way around
    local w, m = self.body.dimen.w, S(14)
    local t = c.theme
    local h = select(2, c:measure("Ag", 13)) + S(20)
    local striped = pattern(c, w, h)
    local patterned = striped or self.wall ~= nil -- labels need a plain backing over a picture
    if Store.get("menu_arrow", true) then -- in the middle: KOReader's own menu
    local aw, ah = S(46), S(24)
    local ax, ay = (w - aw) / 2, patterned and S(6) or 0
    c:rrect(ax, ay - (patterned and 0 or S(8)), aw, ah + (patterned and 0 or S(8)), S(8), t.card)
    c:border(ax, ay - (patterned and 0 or S(8)), aw, ah + (patterned and 0 or S(8)), S(1), S(8), t.border)
    local cx, cy = w / 2, ay + ah / 2 + S(1)
    c:stroke({ { cx - S(8), cy - S(4) }, { cx, cy + S(4) }, { cx + S(8), cy - S(4) } }, false, S(2.5), Theme.resolve(t, "btn"))
    c:zone(ax - S(24), 0, aw + S(48), h, function() self:showMenu() end)
    end

    button(c, "Close", w - m, S(6), { right = true, tap = function() self:onAskClose() end })
    local ok, battery = pcall(function() return Device:getPowerDevice():getCapacity() end)
    if ok and battery then
        local label = battery .. "%"
        local tw, th = c:measure(label, 13)
        local bw, y, ih = tw + S(48), S(6), S(11)
        if patterned then c:rrect(m, y, bw, th + S(8), math.floor((th + S(8)) / 2), t.card) end
        local col = patterned and t.text or t.on_bg
        local ix, iy = m + S(10), y + (th + S(8) - ih) / 2
        c:border(ix, iy, S(20), ih, S(1), S(2), col)
        c:rect(ix + S(20), iy + S(3), S(2), ih - S(6), col)
        c:rect(ix + S(2), iy + S(2), S(16) * math.min(100, battery) / 100, ih - S(4), col)
        c:text(label, ix + S(27), y + S(4), { size = 13, color = col })
    end
    if striped then c:rect(0, h, w, S(2), t.border) end
end
function Dash:headerH(c)
    if self.embedded then return S(4) end
    return select(2, c:measure("Ag", 13)) + S(20) + (c.theme.pattern ~= "none" and S(2) or 0)
end

function Dash:footer(c)
    local w, h = self.body.dimen.w, self.body.dimen.h
    local fh = self:footerH(c)
    local y = h - fh
    c:rect(0, y, w, fh, c.theme.card)
    c:rect(0, y, w, S(1), c.theme.border)
    local tw = w / #Store.TABS
    for i, tab in ipairs(Store.TABS) do
        local x = (i - 1) * tw
        local on = self.tab == tab[1]
        local label = tab[2]
        c:text(label, x, y + S(8), { size = 13, bold = on, color = on and c.theme.accent or c.theme.muted, align = "center", w = tw - S(4) })
        if on then c:rect(x + tw * 0.2, y, tw * 0.6, S(3), c.theme.accent) end
        c:zone(x, y, tw, fh, function() self:go(tab[1]) end)
    end
end
function Dash:footerH(c) return select(2, c:measure("Ag", 14)) + S(18) end

-- Arrows for a tab that needs more than one page.
function Dash:pagerH() return S(44) end
function Dash:pager(c, y)
    local t, w, h = c.theme, (self.body or self).dimen.w, self:pagerH() - S(6)
    local bw = math.min(S(300), w - S(28))
    local x, r = (w - bw) / 2, math.floor(h / 2)
    c:rrect(x, y, bw, h, r, t.card)
    c:border(x, y, bw, h, S(1), r, t.border)
    c:text("Page " .. self.page .. " of " .. self.pages, x, y + (h - select(2, c:measure("Ag", 14))) / 2, { size = 14, bold = true, align = "center", w = bw })
    for _, s in ipairs({ -1, 1 }) do
        local live = s < 0 and self.page > 1 or s > 0 and self.page < self.pages
        local q = r - S(3)
        local cx, cy = s < 0 and x + r or x + bw - r, y + h / 2
        c:rrect(cx - q, cy - q, 2 * q, 2 * q, q, live and Theme.resolve(t, "btn") or Theme.mix(t.card, t.border, 0.25))
        c:stroke({ { cx - s * S(3), cy - S(7) }, { cx + s * S(4), cy }, { cx - s * S(3), cy + S(7) } }, false, S(3), live and Theme.resolve(t, "btn_text") or t.card)
        c:zone(s < 0 and x - S(20) or x + bw / 2, y - S(4), bw / 2 + S(20), h + S(8), function()
            if s < 0 then self:onPrevPage() else self:onNextPage() end
        end)
    end
end

-- Each step gives up a little more to keep a tab on one screen.
local FITS = { {}, { tight = true }, { tight = true, dense = true }, { tight = true, dense = true, k = 0.93 },
    { tight = true, dense = true, packed = true } }
for _, k in ipairs({ 0.95, 0.9, 0.86, 0.82 }) do FITS[#FITS + 1] = { tight = true, dense = true, packed = true, k = k } end
-- then shorter lists
for _, k in ipairs({ 0.95, 0.9, 0.86, 0.82, 0.78, 0.74 }) do FITS[#FITS + 1] = { tight = true, dense = true, packed = true, slim = true, k = k } end

function Dash:drawCards(c, top, bottom)
    -- the picture on Home is page 1; the widgets it doesn't tell come after it
    local base = Scene.on(self) and 1 or 0
    W.skip = base > 0 and Scene.TELLS or nil
    if base > 0 then bottom = bottom - self:pagerH() end
    local ok, err = xpcall(function() self:placeCards(c, top, bottom, base) end, debug.traceback)
    Canvas.k, W.dense, W.slim, W.skip = 1, false, false, nil
    if not ok then error(err, 0) end
end
function Dash:placeCards(c, top, bottom, base)
    local m, gap = S(12), S(8)
    local w = self.body.dimen.w - 2 * m
    local function layout(fit)
        Canvas.k, W.dense, W.slim, c.tight, c.k = fit.k or 1, fit.dense or false, fit.slim or false, fit.tight or false, fit.k or 1
        gap = S(8)
        c.room, c.cal_room = bottom - top, nil
        local tab = self.year and "year" or self.tab
        local source = fit.packed and W.packed(tab) or W.rows(tab)
        local function tall(row, iw)
            local h = 0
            for _, id in ipairs(row) do h = math.max(h, math.ceil(W[id].height(c, iw))) end
            return h
        end
        local function width(row) return math.floor((w - gap * (#row - 1)) / #row) end
        if fit.dense then -- the calendar takes what the other cards leave
            local room = bottom - top + gap
            local has = false
            for _, row in ipairs(source) do
                room = room - gap
                if row[1] == "calendar" then has = true else room = room - tall(row, width(row)) end
            end
            c.cal_room = has and room or nil
        end
        local pages, cur, used = {}, {}, 0
        for _, row in ipairs(source) do
            local iw = width(row)
            local h = tall(row, iw)
            if used > 0 and used + h > bottom - top + 2 then pages[#pages + 1] = cur; cur, used = {}, 0 end
            cur[#cur + 1] = { ids = row, w = iw, h = h }
            used = used + h + gap
        end
        if #cur > 0 then pages[#pages + 1] = cur end
        return pages
    end
    local pages = layout(FITS[1])
    if #pages > 1 then
        local one = Store.get("one_screen", true)
        for i = 2, one and #FITS or 2 do
            pages = layout(FITS[i])
            if #pages == 1 then break end
        end
        if #pages > 1 then -- too much for one screen: comfortable pages, with arrows
            Canvas.k = 1
            if base == 0 then bottom = bottom - self:pagerH() end
            pages = layout(FITS[2])
            if one and #pages > 2 then -- fewer pages if cards can go side by side
                local packed = layout(FITS[5])
                if #packed < #pages then pages = packed else pages = layout(FITS[2]) end
            end
        end
    end
    self.pages = base + math.max(1, #pages)
    self.page = math.min(self.page, self.pages)
    if #pages == 0 then
        W.frame(c, m, top + S(24), w, S(110))
        c:paragraph("This tab has no widgets yet. Long-press the screen and choose Widgets to add some.", m + S(20), top + S(40), w - S(40), 3, { size = 15, align = "center" })
        return
    end
    local shown, total = pages[self.page - base], -gap
    local paged = self.pages > 1
    for _, r in ipairs(shown) do total = total + r.h + gap end
    -- share a little leftover height between the cards
    local extra = math.min(S(14), math.floor((bottom - top - total) / math.max(1, #shown)))
    if extra < 0 then extra = 0 end
    local y = top
    for _, r in ipairs(shown) do
        for i, id in ipairs(r.ids) do
            local x = m + (i - 1) * (r.w + gap)
            if id == "clock" then -- keep what's behind it, to redraw the time alone
                self:keepClock(x, y, r.w, r.h)
            end
            W[id].draw(c, x, y, r.w, r.h)
        end
        y = y + r.h + gap + extra
    end
    if paged then
        Canvas.k = 1
        self:pager(c, bottom + S(3))
    end
end

function Dash:keepClock(x, y, w, h)
    self:dropClock()
    x, y = math.floor(x), math.floor(y)
    self.clock_bg = BB.new(w, h, self.body.cache:getType())
    self.clock_bg:blitFrom(self.body.cache, 0, 0, x, y, w, h)
    self.clock_at = { x = x, y = y, w = w, h = h }
end
function Dash:dropClock() if self.clock_bg then self.clock_bg:free() end self.clock_bg, self.clock_at = nil, nil end

function Dash:drawShelf(c, top, bottom)
    local m = S(14)
    local w = self.body.dimen.w - 2 * m
    local x, y, rh = m, top, 0
    for _, f in ipairs(Shelf.FILTERS) do
        local n = Data.summary.counts[f.id]
        local label = f.name .. " " .. n
        local bw = c:measure(label, 12, { bold = true }) + S(16)
        if x + bw > m + w then x = m; y = y + rh + S(8) end
        local _, h = button(c, label, x, y, { size = 12, w = bw, on = self.filter == f.id, tap = function() self.filter = f.id; self.page = 1; self:refresh() end })
        x, rh = x + bw + S(6), h
    end
    y = y + rh + S(14)
    local styles = { covers = "Covers", spines = "Spines", random = "Mixed", custom = "My mix" }
    local sorts = { recent = "Newest", title = "Title", author = "Author" }
    local bw = button(c, "View: " .. styles[Store.get("shelf_style", "random")], m, y, { size = 12, tap = function() self.actions.shelfStyle(self) end })
    local bw2, bh = button(c, "Sort: " .. sorts[Store.get("shelf_sort", "recent")], m + bw + S(8), y, { size = 12, tap = function() self.actions.shelfSort(self) end })
    if Store.get("shelf_style", "random") == "random" then
        button(c, "Shuffle", m + bw + bw2 + S(16), y, { size = 12, tap = function()
            Store.set("shelf_seed", Store.get("shelf_seed", 1) + 1); self:refresh() end })
    end
    y = y + bh + S(12)
    local list = Shelf.select(Data.books, self.filter)
    if #list == 0 then
        self.pages, self.page = 1, 1
        W.frame(c, m, y + S(30), w, S(100))
        c:paragraph(({ tbr = "Your TBR is empty. Long-press a book in Unread to add it.", dnf = "Nothing here. Long-press a book to mark it as did not finish.",
            fav = "No favorites yet. Long-press a book to rate it or make it a favorite." })[self.filter] or "No books here yet.",
            m + S(20), y + S(50), w - S(40), 3, { size = 16, align = "center" })
        return
    end
    local nrows = Store.get("shelf_rows", 3)
    local gap = S(Shelf.PLANK) + S(14)
    local row_h = math.floor((bottom - y) / nrows) - gap
    local pages = Shelf.pack(list, w - S(12), row_h, nrows)
    if #pages > 1 then -- room for the arrows
        bottom = bottom - self:pagerH()
        row_h = math.floor((bottom - y) / nrows) - gap
        pages = Shelf.pack(list, w - S(12), row_h, nrows)
    end
    self.pages = #pages
    self.page = math.min(self.page, self.pages)
    for i = 1, nrows do
        Shelf.drawRow(c, pages[self.page][i], m + S(6), y + (i - 1) * (row_h + gap), w - S(12), row_h)
    end
    if self.pages > 1 then self:pager(c, bottom + S(3)) end
end

function Dash:render(bbtype)
    local body = self.body
    body:drop()
    self:dropClock()
    body.cache = BB.new(body.dimen.w, body.dimen.h, bbtype)
    body.cache_w, body.cache_h = body.dimen.w, body.dimen.h
    local c = Canvas.new(body.cache, Store.theme())
    c.app = self
    self.canvas = c
    if Scene.on(self) then
        local more = Scene.hasMore()
        if not more then self.page = 1 end
        if self.page == 1 and Scene.render(self, c) then
            self.pages = more and math.max(2, self.pages or 2) or 1
            return
        end
    end
    local Tabs = require("ms_tabs")
    if Tabs.on(self) and (self.tab ~= "home" or Scene.on(self)) and Tabs.render(self, c) then return end
    self:wallpaper(c)
    local top, bottom = self:headerH(c) + S(8), body.dimen.h - self:footerH(c) - S(6)
    if self.tab == "shelf" then self:drawShelf(c, top, bottom) else self:drawCards(c, top, bottom) end
    self:header(c)
    self:footer(c)
end

-- ---------------------------------------------------------------- the clock
function Dash:schedule()
    UIManager:unschedule(self.tick)
    UIManager:scheduleIn(61 - tonumber(os.date("%S")), self.tick)
end
function Dash:onTick()
    if Dash.instance ~= self then return end
    self:schedule()
    if self.day and self.day ~= os.date("%d") then self.day = os.date("%d"); return self:reload() end
    -- leave the screen alone while a menu or dialog is open
    if not self.clock_at or not self.body.cache or UIManager:getTopmostVisibleWidget() ~= self then return end
    local a = self.clock_at
    self.body.cache:blitFrom(self.clock_bg, a.x, a.y, 0, 0, a.w, a.h)
    self:redrawClock(a)
    UIManager:setDirty(self, "ui", Geom:new{ x = self.body.at_x + a.x, y = self.body.at_y + a.y, w = a.w, h = a.h })
end
function Dash:redrawClock(a)
    if self.canvas.pen then Scene.clock(self, self.canvas) else W.redraw(self.canvas, "clock", a) end
end
function Dash:onResume()
    UIManager:unschedule(self.tick)
    UIManager:scheduleIn(1, self.tick)
end

-- ---------------------------------------------------------------- app interface used by cards
function Dash:refresh(flash)
    self.body:drop()
    UIManager:setDirty(self, flash and "flashui" or "ui", nil, true)
end
function Dash:reload()
    Data.load()
    Shelf.freeCovers()
    self:refresh(true)
end
function Dash:turnMonth(by) self.month = math.min(0, self.month + by); self.page = 1; self:refresh() end
function Dash:showDay(d) self.actions.day(self, d) end
function Dash:showYear(y) self.tab = "month"; self.year = y; self.page = 1; self:refresh(true) end -- nil: back to the month
function Dash:go(tab) self.tab = tab; self.year = nil; self.month = 0; self.page = 1; self:refresh(true) end
function Dash:peek(tab) if self.tab ~= tab or self.year then self.tab = tab; self.year = nil; self.page = 1; self:refresh() end end -- show the tab being edited
function Dash:openShelf(filter) self.filter = filter; self:go("shelf") end
function Dash:another(n) Store.set("next_offset", (Store.get("next_offset", 0) + n) % 100000); self:refresh() end
function Dash:cyclePeriod()
    local nxt = { all = "year", year = "month", month = "all" }
    Store.set("period", nxt[Store.get("period", "all")])
    Data.resummarize()
    self:refresh()
end
function Dash:editDayGoal() self.actions.dayGoal(self) end
function Dash:editGoals() self.actions.goals(self) end
function Dash:showGenres() self.actions.genres(self) end
function Dash:showProfile() self.actions.profile(self) end
function Dash:bookOptions(b) self.actions.book(self, b) end
function Dash:openBook(b)
    if not b.file then return self:bookOptions(b) end
    UIManager:close(self)
    self.actions.open(self.ui, b.file)
end

-- KOReader's full menu, from whichever screen is underneath.
function Dash:showMenu()
    local FM, RUI = require("apps/filemanager/filemanager"), require("apps/reader/readerui")
    local ui = RUI.instance or FM.instance or self.ui
    if ui and ui.menu and ui.menu.onShowMenu then ui.menu:onShowMenu() end
    return true
end
-- A book or folder was opened from that menu: get out of the way.
function Dash:onShowingReader() UIManager:close(self) end
Dash.onSetupShowReader = Dash.onShowingReader

-- ---------------------------------------------------------------- input
function Dash:onTap(_, ges)
    local f = self.canvas and self.canvas:hit(ges.pos.x - (self.body.at_x or 0), ges.pos.y - (self.body.at_y or 0), "tap")
    if f then f() end
    return true
end
function Dash:onHold(_, ges)
    local f = self.canvas and self.canvas:hit(ges.pos.x - (self.body.at_x or 0), ges.pos.y - (self.body.at_y or 0), "hold")
    if f then f() else self.actions.settings(self) end -- anywhere that isn't a book
    return true
end
function Dash:onSwipe(_, ges)
    local pull = ges.direction == "south" and ges.pos.y - (self.body.at_y or 0) < S(60)
    if not pull and require("ms_edge").handle(ges) then return true end
    if ges.direction == "west" then return self:onNextPage() end
    if ges.direction == "east" then return self:onPrevPage() end
    if ges.direction == "south" then
        -- from the top edge: the menu, as everywhere in KOReader. Elsewhere: leave.
        if ges.pos.y - (self.body.at_y or 0) < S(60) then return self:showMenu() end
        return self:onAskClose()
    end
    return true
end
function Dash:onNextPage()
    if self.page < (self.pages or 1) then self.page = self.page + 1; self:refresh() end
    return true
end
function Dash:onPrevPage()
    if self.page > 1 then self.page = self.page - 1; self:refresh() end
    return true
end
function Dash:onShow()
    self.day = os.date("%d")
    self:schedule()
    UIManager:setDirty(self, "full", nil, true)
    return true
end
function Dash:onScreenResize() -- rotation: start over at the new size, on the same tab
    if self.reopening or (Screen:getWidth() == self.dimen.w) then return end
    self.reopening = true
    local tab, reopen = self.tab, self.reopen
    UIManager:nextTick(function()
        UIManager:close(self)
        if reopen then reopen(tab) end
    end)
end
Dash.onSetDimensions = Dash.onScreenResize
-- KOReader itself sends "Close" when shutting down, so only people get asked.
function Dash:onAskClose()
    if self.year then self:showYear(nil) return true end -- first back to the month
    self.actions.confirmClose(self) return true end
function Dash:onClose()
    UIManager:close(self)
    return true
end
function Dash:onCloseWidget()
    UIManager:unschedule(self.tick)
    self.body:drop()
    self:dropClock()
    if self.wall then self.wall:free(); self.wall = nil; self.wall_id = nil end
    Scene.free(self)
    Shelf.freeCovers()
    if Dash.instance == self then Dash.instance = nil end
    UIManager:setDirty(nil, "full")
end

return Dash
