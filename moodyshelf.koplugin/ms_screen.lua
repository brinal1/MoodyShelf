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

local Core = require("ms_core")
local Canvas = require("ms_canvas")
local Data = require("ms_data")
local Night = require("ms_night")
local Scene = require("ms_scene")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Refresh = require("ms_store").Refresh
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
    Night.after(bb, self.dimen, x, y)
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

    if not self.home then button(c, "Close", w - m, S(6), { right = true, tap = function() self:onAskClose() end }) end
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
    local top_y = y
    for _, f in ipairs(Shelf.FILTERS) do
        local label = f.name .. " " .. Shelf.count(f.id)
        local bw = c:measure(label, 12, { bold = true }) + S(16)
        if x + bw > m + w then x = m; y = y + rh + S(8) end
        local _, h = button(c, label, x, y, { size = 12, w = bw, on = not self.query and self.filter == f.id, tap = function() self:setFilter(f.id) end })
        x, rh = x + bw + S(6), h
    end
    if y > top_y then x = x + S(12) else x, y = m, y + rh + S(14) end
    local series = self.filter == "series" and not self.query
    local list = self.query and Core.search(Data.books, self.query) or series and Shelf.allSeries() or Shelf.select(Data.books, self.filter)
    local style = Store.get("shelf_style", "random")
    local styles = Shelf.STYLES
    local sorts = { recent = "Newest", title = "Title", author = "Author" }
    local function control(label, on, tap)
        local bw = c:measure(label, 12, { bold = on }) + S(20)
        if x > m and x + bw > m + w then x = m; y = y + rh + S(8) end
        button(c, label, x, y, { size = 12, w = bw, on = on, tap = tap })
        x = x + bw + S(8)
    end
    if self.picked then
        control(self.picked.n .. " selected", true, function() self.actions.picked(self) end)
        control("What to do…", false, function() self.actions.picked(self) end)
        control("Select all", false, function() self:pickAll(list) end)
        control("Cancel", false, function() self:endPick() end)
    elseif self.query then
        control(Shelf.queryLabel(self.query) .. ": " .. #list .. " found", true, function() self.actions.search(self) end)
        control("Clear", false, function() self:search(nil) end)
    else control("Search", false, function() self.actions.search(self) end) end
    if not self.picked then -- while selecting, nothing else to press
        if not series then control("View: " .. styles[style], false, function() self.actions.shelfStyle(self) end) end
        if not self.query then control("Sort: " .. sorts[Store.get("shelf_sort", "recent")], false, function() self.actions.shelfSort(self) end) end
        if style == "random" and not series and not self.query then control("Shuffle", false, function()
            Store.set("shelf_seed", Store.get("shelf_seed", 1) + 1); self:refresh() end) end
    end
    y = y + rh + S(12)
    if #list == 0 then
        self.pages, self.page = 1, 1
        W.frame(c, m, y + S(30), w, S(84))
        c:paragraph(self.query and "Nothing found. Try part of a title, an author, a series or a genre." or Shelf.EMPTY[self.filter] or "No books here yet.",
            m + S(20), y + S(48), w - S(40), 3, { size = 16, align = "center" })
        return
    end
    local nrows = Store.get("shelf_rows", 3)
    if series then
        nrows = math.min(nrows, 4)
        self.pages = math.ceil(#list / nrows)
        self.page = math.min(self.page, self.pages)
        if self.pages > 1 then bottom = bottom - self:pagerH() end
        local rh2, head = math.floor((bottom - y) / nrows), select(2, c:measure("Ag", 15, { title = true, bold = true })) + S(5)
        for i = 1, nrows do
            local s = list[(self.page - 1) * nrows + i]
            if s then
                local top, note = y + (i - 1) * rh2, Shelf.seriesNote(s)
                local nw = c:measure(note, 12)
                c:rrect(m, top - S(2), w, head, S(6), c.theme.card) -- readable on any picture
                c:text(s.name, m + S(6), top, { size = 15, title = true, bold = true, w = w - nw - S(30) })
                c:text(note, m + w - nw - S(6), top + S(3), { size = 12, w = nw + S(2) })
                c:zone(m, top - S(4), w, head + S(4), function() self.actions.series(self, s.key) end)
                Shelf.seriesRow(c, s, m + S(6), top + head, w - S(12), rh2 - head - S(Shelf.PLANK) - S(14), nil, i)
            end
        end
        if self.pages > 1 then self:pager(c, bottom + S(3)) end
        return
    end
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
-- Nothing to keep up to date while the device sleeps.
function Dash:onSuspend() UIManager:unschedule(self.tick) end
function Dash:onTick()
    if Dash.instance ~= self then return end
    -- without a clock on the page only the date matters: look again later, not every minute
    if self.body.cache and not self.clock_at and not (self.ui and self.ui.document) then
        local left = 86401 - (os.date("*t").hour * 3600 + os.date("*t").min * 60 + os.date("*t").sec)
        UIManager:unschedule(self.tick)
        UIManager:scheduleIn(math.min(left, 1800), self.tick)
    else self:schedule() end
    -- status bars of the book underneath may have drawn themselves over us
    if self.ui and self.ui.document then UIManager:scheduleIn(1.5, function() if Dash.instance == self then UIManager:setDirty("all", "ui") end end) end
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
    if self.schedule and Dash.instance == self then self:schedule() end
    UIManager:setDirty(self, Refresh.change(), nil, true)
end
function Dash:reload()
    Data.load()
    Shelf.freeCovers()
    self:refresh(true)
end
function Dash:turnMonth(by) self.month = math.min(0, self.month + by); self.page = 1; self:refresh() end
function Dash:showDay(d) self.actions.day(self, d) end
function Dash:showYear(y) self.tab = "month"; self.year = y; self.page = 1; self:refresh(true) end -- nil: back to the month
-- ---- selecting several books
function Dash:pick(b)
    self.picked = { n = 0, keys = {} }
    if self.tab ~= "shelf" or self.year then self.tab, self.year, self.page = "shelf", nil, 1; self.filter = b.status ~= "unread" and b.status or b.tbr and "tbr" or "unread" end
    self:togglePick(b)
end
function Dash:togglePick(b)
    local p = self.picked
    if p.keys[b.key] then p.keys[b.key] = nil; p.n = p.n - 1 else p.keys[b.key] = true; p.n = p.n + 1 end
    p.v = (p.v or 0) + 1
    self:refresh()
end
function Dash:pickAll(list)
    local p, books = self.picked, {}
    for _, x in ipairs(list) do if x.books then for _, b in ipairs(x.books) do books[#books + 1] = b end else books[#books + 1] = x end end
    local all = true
    for _, b in ipairs(books) do if not p.keys[b.key] then all = false end end
    p.keys, p.n, p.v = {}, 0, (p.v or 0) + 1
    if not all then for _, b in ipairs(books) do if not p.keys[b.key] then p.keys[b.key] = true; p.n = p.n + 1 end end end -- all were ticked: none
    self:refresh()
end
function Dash:endPick() self.picked = nil; self:refresh() end
function Dash:setFilter(id) self.filter = id; self.query = nil; self.page = 1; self:refresh() end
function Dash:search(q) self.query = q ~= "" and q or nil; self.tab = "shelf"; self.year = nil; self.page = 1; self:refresh() end
function Dash:go(tab) self.tab = tab; self.year = nil; self.query = nil; self.picked = nil; self.month = 0; self.page = 1; self:refresh(true) end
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
    if not self.embedded and Store.get("arrow_opens", "panel") == "panel" then return require("ms_ui").panel(self.ui) end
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
-- The reader's own KOReader gestures come first: every swipe they set up there, then taps and
-- holds where they don't meet anything of ours.
function Dash:onGesture(ges)
    if not self.embedded and self.ui and not self.ui.document and Store.get("own_gestures", true) then
        local mine = (ges.ges == "tap" or ges.ges == "hold") and self.canvas and self.canvas:hit(ges.pos.x, ges.pos.y, "tap") ~= nil
        if not mine and require("ms_ui").gesture(self.ui, ges) then return true end
    end
    return InputContainer.onGesture(self, ges)
end
-- The part of the top edge from which KOReader's menu is pulled down, too.
function Dash:pulls(ges)
    if ges.direction ~= "south" then return false end
    local x, y = ges.pos.x / self.dimen.w, (ges.pos.y - (self.body.at_y or 0)) / self.dimen.h
    if self.embedded then return ges.pos.y - (self.body.at_y or 0) < S(60) end
    for _, name in ipairs({ "DTAP_ZONE_MENU", "DTAP_ZONE_MENU_EXT" }) do
        local z = G_defaults and G_defaults:readSetting(name)
        if type(z) == "table" and x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then return true end
    end
    return y < 1 / 8
end
-- With nothing set up for a swipe, it does what it does in KOReader's own lists.
function Dash:onSwipe(_, ges)
    if self:pulls(ges) then return self:showMenu() end
    if require("ms_edge").handle(ges) then return true end
    if ges.direction == "west" then return self:onNextPage() end
    if ges.direction == "east" then return self:onPrevPage() end
    if ges.direction == "south" then
        if not self.home then return self:onAskClose() end
    elseif ges.direction ~= "north" then UIManager:setDirty("all", "full") end -- slanted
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
    if self.picked then self:endPick() return true end
    if self.query then self:search(nil) return true end
    if self.home then -- there is nowhere to leave to
        if self.tab ~= "home" then self:go("home") elseif self.page > 1 then self:onPrevPage() end
        return true
    end
    self.actions.confirmClose(self) return true end
function Dash:becomeHome() self.home = true; self:refresh() end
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
    UIManager:setDirty(nil, "full", nil, true)
end

return Dash
