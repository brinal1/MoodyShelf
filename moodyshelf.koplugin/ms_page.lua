--[[ A full-screen list in the theme's own look: settings, colors, book lists.
rows() returns a list of:
  { text =, mandatory =, callback =, hold =, dim =, more =, swatch = "#hex", head = true, note = true, cover = book, sub = }
or { h = height, draw = function(c, x, y, w, h) end } for anything else. ]]
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Screen = Device.screen

local Canvas = require("ms_canvas")
local Night = require("ms_night")
local Shelf = require("ms_shelf")
local Store = require("ms_store")
local Refresh = require("ms_store").Refresh
local Theme = require("ms_theme")
local S = Canvas.S

local Page = InputContainer:extend{ name = "moodyshelf_page", open_count = 0, covers_fullscreen = true, title = "", rows = nil, page = 1, on_close = nil }

function Page:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.dithered = true
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
        self.key_events.NextPage = { { Device.input.group.PgFwd } }
        self.key_events.PrevPage = { { Device.input.group.PgBack } }
    end
    for name, ges in pairs({ Tap = "tap", Hold = "hold", Swipe = "swipe" }) do
        self.ges_events[name] = { GestureRange:new{ ges = ges, range = self.dimen } }
    end
end
function Page:getSize() return self.dimen end
-- How many menus lie under this page, of ours or KOReader's own: with any, it is a submenu.
function Page:under()
    local n = 0
    for _, w in ipairs(UIManager._window_stack or {}) do
        local it = w.widget
        if it == self then return n end
        if it.name == Page.name or not (it.covers_fullscreen or it.toast or it.invisible) then n = n + 1 end
    end
    return 0
end
-- The X leaves the menus altogether, the arrow only this page.
function Page:leave()
    local all = {}
    for _, w in ipairs(UIManager._window_stack or {}) do if w.widget.name == Page.name then table.insert(all, 1, w.widget) end end
    for _, p in ipairs(all) do UIManager:close(p) end
    return true
end
function Page:drop() if self.cache then self.cache:free(); self.cache = nil end end
function Page:paintTo(bb, x, y)
    if not self.cache then self:render(bb:getType()) end
    bb:blitFrom(self.cache, x, y, 0, 0, self.dimen.w, self.dimen.h)
    Night.after(bb, self.dimen, x, y)
end
-- A setting may have changed the look or the words of the pages underneath: they draw themselves anew.
function Page:others()
    for _, w in ipairs(UIManager._window_stack or {}) do
        if w.widget ~= self and w.widget.name == Page.name then w.widget:drop() end
    end
end
function Page:update()
    self:drop()
    self:others()
    UIManager:setDirty(self, Refresh.touch(), nil, true)
end

local function height(row)
    if row.h then return row.h end
    if row.cover then return S(70) end
    if row.head then return S(42) end
    if row.note then return S(38) end
    return S(48)
end

function Page:row(c, r, x, y, w, h)
    local t = c.theme
    if r.draw then return r.draw(c, x, y, w, h) end
    local ink, quiet = t.text, t.muted
    local right_edge, left_edge = x + w, x
    local function mid(size, o) return y + (h - select(2, c:measure("Ag", size, o))) / 2 end
    if r.head then
        local lx = x
        if r.swatch then c:rrect(x, y + h / 2 - S(6), S(13), S(13), S(4), r.swatch); lx = x + S(21) end
        local mw = 0
        if r.mandatory then mw = c:text(r.mandatory, x, mid(12), { size = 12, color = quiet, align = "right", w = w }) + S(8) end
        c:text(r.text, lx, mid(17, { title = true }), { size = 17, title = true, bold = true, color = Theme.resolve(t, "heading"), w = w - (lx - x) - mw })
        c:rect(x, y + h - S(2), w, S(1), t.border)
    elseif r.note then
        c:text(r.text, x, mid(12), { size = 12, color = quiet, w = w })
    elseif r.cover then
        local ch = h - S(10)
        local cw = math.floor(ch * 0.66)
        Shelf.cover(c, r.cover, x, y + S(5), cw, ch, { tap = false, progress = false, badge = false })
        local tx, tw = x + cw + S(12), w - cw - S(12)
        local _, th = c:measure("Ag", 15, { bold = true })
        local _, sh = c:measure("Ag", 12)
        local ty = y + (h - th - sh) / 2
        c:text(r.text, tx, ty, { size = 15, bold = true, color = ink, w = tw })
        c:text(r.sub or "", tx, ty + th, { size = 12, color = quiet, w = tw })
        c:rect(tx, y + h - 1, tw, 1, Theme.mix(t.card, t.border, 0.45))
    else
        local right = x + w
        if r.icon then require("ms_art").icon(c, r.icon, x + S(16), y + h / 2, S(34)); x = x + S(42) end
        if r.more then
            local cy = y + h / 2
            c:stroke({ { right - S(7), cy - S(5) }, { right - S(2), cy }, { right - S(7), cy + S(5) } }, false, S(2), t.accent)
            right = right - S(16)
        end
        if r.swatch then
            local d = S(26)
            c:rrect(right - d, y + (h - d) / 2, d, d, d / 2, r.swatch)
            c:border(right - d, y + (h - d) / 2, d, d, S(1), d / 2, Theme.mix(t.text, t.card, 0.4))
            right = right - d - S(10)
        end
        local mw = 0
        if (r.mandatory == "on" or r.mandatory == "off") and require("ms_art").mark(c, r.mandatory == "on", right, y + h / 2) then mw = S(36)
        elseif r.mandatory and r.mandatory ~= "" then
            mw = c:text(r.mandatory, x + (right - x) * 0.4, mid(13), { size = 13, color = quiet, align = "right", w = (right - x) * 0.6 }) + S(10)
        end
        c:text(r.text, x, mid(16), { size = 16, color = r.dim and quiet or ink, w = right - x - mw })
        c:rect(x, y + h - 1, right_edge - x, 1, Theme.mix(t.card, t.border, 0.45))
    end
    if r.callback or r.hold then c:zone(left_edge - S(10), y, w + S(20), h, r.callback, r.hold or r.callback) end
end

function Page:render(bbtype)
    self:drop()
    local w, h = self.dimen.w, self.dimen.h
    self.cache = BB.new(w, h, bbtype)
    local t = Theme.copy(Store.theme())
    -- these pages are menus: they wear the menu colors
    local bg, ink = Theme.resolve(t, "menu"), Theme.resolve(t, "menu_text")
    if ink ~= t.text or bg ~= t.card then t.muted = Theme.mix(ink, bg, 0.3) end
    t.heading = t.heading or math.abs(Theme.lum(t.accent) - Theme.lum(bg)) > 50 and t.accent or ink
    t.card, t.text = bg, ink
    local c = Canvas.new(self.cache, t)
    self.canvas = c
    c:rect(0, 0, w, h, t.card)
    local m = S(18)
    -- title
    local _, th = c:measure("Ag", 21, { title = true })
    local top = th + S(22)
    local q = S(15)
    local bx, by = w - m - q, top / 2
    c:rrect(bx - q, by - q, 2 * q, 2 * q, q, Theme.resolve(t, "btn"))
    for _, s in ipairs({ -1, 1 }) do c:stroke({ { bx - S(5), by - s * S(5) }, { bx + S(5), by + s * S(5) } }, false, S(2.5), Theme.resolve(t, "btn_text")) end
    local tx = m
    if self:under() > 0 then
        local ax, on = m + q, Theme.resolve(t, "btn_text")
        c:rrect(ax - q, by - q, 2 * q, 2 * q, q, Theme.resolve(t, "btn"))
        c:stroke({ { ax - S(1), by - S(6) }, { ax - S(7), by }, { ax - S(1), by + S(6) } }, false, S(2.5), on)
        c:stroke({ { ax - S(6), by }, { ax + S(7), by } }, false, S(2.5), on)
        tx = m + 2 * q + S(10)
    end
    local room = w - tx - m - 2 * q - S(12)
    if tx == m or c:measure(self.title, 21, { title = true, bold = true }) + S(32) <= room then -- the arrow and the words come first
        c:emblem(tx + S(12), by, S(12), { detail = t.card })
        tx, room = tx + S(32), room - S(32)
    end
    c:text(self.title, tx, (top - th) / 2, { size = 21, title = true, bold = true, color = t.heading, w = room })
    c:rect(0, top, w, S(2), t.border)
    c:zone(w - m - S(50), 0, m + S(50), top, function() self:leave() end)
    if self:under() > 0 then c:zone(0, 0, m + 2 * q + S(12), top, function() self:onClose() end) end
    -- split into pages
    local rows = self.rows(self)
    local function split(room)
        local pages, cur, used = {}, {}, 0
        for i, r in ipairs(rows) do
            local rh = height(r)
            -- a heading stays with what follows it
            local need = rh + (r.head and rows[i + 1] and height(rows[i + 1]) or 0)
            if used > 0 and used + need > room then pages[#pages + 1] = cur; cur, used = {}, 0 end
            cur[#cur + 1] = r
            used = used + rh
        end
        if #cur > 0 or #pages == 0 then pages[#pages + 1] = cur end
        return pages
    end
    local y = top + S(8)
    local pages = split(h - y - S(8))
    if #pages > 1 then pages = split(h - y - S(60)) end
    self.pages = #pages
    self.page = math.max(1, math.min(self.page, self.pages))
    for _, r in ipairs(pages[self.page]) do
        local rh = height(r)
        self:row(c, r, m, y, w - 2 * m, rh)
        y = y + rh
    end
    if self.pages > 1 then require("ms_screen").pager(self, c, h - S(48)) end
end
Page.pagerH = function() return S(44) end

local function hit(self, ges, kind)
    local f = self.canvas and self.canvas:hit(ges.pos.x, ges.pos.y, kind)
    if f then f() end
    return true
end
function Page:onTap(_, ges) return hit(self, ges, "tap") end
function Page:onHold(_, ges) return hit(self, ges, "hold") end
function Page:onSwipe(_, ges)
    if require("ms_edge").handle(ges) then return true end
    if ges.direction == "west" then return self:onNextPage() end
    if ges.direction == "east" then return self:onPrevPage() end
    if ges.direction == "south" then return self:onClose() end
    return true
end
function Page:onNextPage() if self.page < (self.pages or 1) then self.page = self.page + 1; self:update() end return true end
function Page:onPrevPage() if self.page > 1 then self.page = self.page - 1; self:update() end return true end
function Page:onShow() Page.open_count = (Page.open_count or 0) + 1; UIManager:setDirty(self, Refresh.change(), nil, true) return true end
function Page:onClose() UIManager:close(self) return true end
function Page:onCloseWidget()
    Page.open_count = math.max(0, (Page.open_count or 1) - 1)
    self:drop()
    self:others()
    UIManager:setDirty(nil, Refresh.change(), nil, true)
    if self.on_close then self.on_close() end
end
function Page:onShowingReader() UIManager:close(self) end
Page.onSetupShowReader = Page.onShowingReader
function Page:onScreenResize() UIManager:close(self) end
Page.onSetDimensions = Page.onScreenResize

return Page
