--[[ The panel at the top: Wi-Fi, light, night mode, power, and the way to everything else.
All of it is done by KOReader itself. Nothing here runs while the panel is closed. ]]
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Screen = Device.screen

local Art = require("ms_art")
local Canvas = require("ms_canvas")
local Popup = require("ms_popup")
local Store = require("ms_store")
local Refresh = require("ms_store").Refresh
local Theme = require("ms_theme")
local S = Canvas.S

local function dot(c, x, y, q, col) c:rrect(x - q, y - q, 2 * q, 2 * q, q, col) end

local Panel = InputContainer:extend{ name = "moodyshelf_panel", covers_footer = true, ui = nil, go = nil, in_book = false }

function Panel:init()
    self.theme = Popup.colors()
    self.dithered = true
    local w, h = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = w, h = 10 }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    for name, ges in pairs({ Tap = "tap", Swipe = "swipe", Pan = "pan", Hold = "hold" }) do
        self.ges_events[name] = { GestureRange:new{ ges = ges, range = Geom:new{ x = 0, y = 0, w = w, h = h } } }
    end
    local bb = BB.new(1, 1)
    self:draw(Canvas.new(bb, self.theme), true) -- measures
    bb:free()
end
function Panel:getSize() return self.dimen end
function Panel:drop() if self.cache then self.cache:free(); self.cache = nil end end
function Panel:update()
    self:drop()
    UIManager:setDirty(self, function() return Refresh.touch(), self.dimen, true end)
end
function Panel:send(name, ...) return self.ui and self.ui:handleEvent(Event:new(name, ...)) end
local function safely(what, fn)
    local ok, res = pcall(fn)
    if ok then return res end
    logger.warn("MoodyShelf: panel:", what, res)
end

-- ---- what the device can do
local function power() return Device:getPowerDevice() end
local function network() return require("ui/network/manager") end

local function reader() local m = package.loaded["apps/reader/readerui"] return type(m) == "table" and m.instance or nil end

-- Every button there is, in the usual order. off: not shown until the reader adds it.
Panel.ITEMS = {
    { id = "wifi", name = "Wi-Fi" }, { id = "light", name = "Light" }, { id = "night", name = "Night mode" }, { id = "refresh", name = "Refresh" }, { id = "sleep", name = "Sleep" },
    { id = "folders", name = "Folders" }, { id = "collections", name = "Collections" }, { id = "recent", name = "Recent" }, { id = "search", name = "Search" }, { id = "get", name = "Get books" },
    { id = "settings", name = "Settings" }, { id = "files", name = "File browser" }, { id = "theme", name = "Themes" }, { id = "power", name = "Power" }, { id = "home", name = "MoodyShelf" },
    { id = "continue", name = "Keep reading", off = true }, { id = "random", name = "Surprise me", off = true }, { id = "shelf", name = "Bookshelf", off = true }, { id = "stats", name = "Statistics", off = true },
    { id = "dictionary", name = "Dictionary", off = true }, { id = "rotate", name = "Rotate", off = true }, { id = "usb", name = "USB", off = true }, { id = "goals", name = "Goals", off = true },
    { id = "menu", name = "KOReader menu", off = true },
}
-- The same for the panel inside a book: { id, name, off, event: what KOReader is asked to do }
Panel.BOOK_ITEMS = {
    { id = "home", name = "Close book" }, { id = "wifi", name = "Wi-Fi" }, { id = "light", name = "Light" }, { id = "night", name = "Night mode" }, { id = "sleep", name = "Sleep" },
    { id = "toc", name = "Contents", event = "ShowToc" }, { id = "notes", name = "Notes & bookmarks" },
    { id = "find", name = "Find", event = "ShowFulltextSearchInput" }, { id = "goto", name = "Go to page", event = "ShowGotoDialog" }, { id = "font", name = "Font, layout", event = "ShowConfigMenu" },
    { id = "dictionary", name = "Dictionary" }, { id = "stats", name = "Book stats", event = "ShowBookStats" }, { id = "refresh", name = "Refresh" }, { id = "trackers", name = "Update on…" }, { id = "info", name = "About book" },
    { id = "share", name = "Share progress", off = true }, { id = "settings", name = "Settings", off = true }, { id = "bookmark", name = "Bookmark", event = "ToggleBookmark", off = true }, { id = "marks", name = "My notes", event = "ShowBookmark", off = true },
    { id = "prevch", name = "Previous chapter", event = "GotoPrevChapter", off = true }, { id = "nextch", name = "Next chapter", event = "GotoNextChapter", off = true },
    { id = "lastbook", name = "Previous book", event = "OpenLastDoc", off = true }, { id = "rotate", name = "Rotate", off = true }, { id = "theme", name = "Themes", off = true }, { id = "power", name = "Power", off = true },
    { id = "usb", name = "USB", off = true }, { id = "menu", name = "KOReader menu", off = true },
}
local function kinds(book) return book and Panel.BOOK_ITEMS or Panel.ITEMS, book and "book_items" or "panel_items" end
-- The reader's own order: { { id, on }, ... }, with anything new at the end.
function Panel.order(book)
    local ITEMS, key = kinds(book)
    local out, seen, known = {}, {}, {}
    for _, it in ipairs(ITEMS) do known[it.id] = it end
    -- an order saved before "About book" took the place of Settings, and one button that of two
    if book and not Store.get("book_items_2") then
        Store.set("book_items_2", true)
        local old = Store.get(key)
        if old then
            local new, marks = {}, false
            for _, e in ipairs(old) do if (e.id == "bookmark" or e.id == "marks") and e.on then marks = true end end
            for _, e in ipairs(old) do
                if e.id == "settings" then new[#new + 1] = { id = "info", on = e.on }
                elseif e.id == "info" then new[#new + 1] = { id = "settings", on = false }
                elseif e.id == "bookmark" then new[#new + 1] = { id = "notes", on = marks }
                elseif e.id ~= "marks" then new[#new + 1] = e end
            end
            Store.set(key, new)
        end
    end
    for _, e in ipairs(Store.get(key, {})) do
        if known[e.id] and not seen[e.id] then seen[e.id] = true; out[#out + 1] = { id = e.id, on = e.on, name = known[e.id].name } end
    end
    for _, it in ipairs(ITEMS) do if not seen[it.id] then out[#out + 1] = { id = it.id, on = not it.off, name = it.name } end end
    return out
end
-- Can this device, or this moment, do anything with it?
function Panel.possible(id, in_book)
    if id == "wifi" then return Device:hasWifiToggle() elseif id == "light" then return Device:hasFrontlight()
    elseif id == "sleep" then return Device:canSuspend() elseif id == "usb" then return Device:canToggleMassStorage()
    elseif id == "home" then return in_book
    elseif id == "trackers" then return require("ms_actions").trackers(reader()) ~= nil end
    return true
end

function Panel:item(id)
    local function to(name) return function() self:onClose(); self.go(name) end end
    if self.in_book then
        if id == "home" then return { text = "Close book", on = true, tap = to("home") } end
        if id == "info" then return { text = "About book", tap = to("about") } end
        if id == "trackers" or id == "share" then return { text = id == "share" and "Share progress" or "Update on…", tap = to(id) } end
        if id == "notes" then return { text = "Notes & bookmarks", on = safely("bookmark", function() return self.ui.view.dogear_visible end) or false, tap = to("notes") } end
        for _, it in ipairs(Panel.BOOK_ITEMS) do
            if it.id == id and it.event then
                local on = id == "bookmark" and safely("bookmark", function() return self.ui.view.dogear_visible end) or false
                return { text = on and "Bookmarked" or it.name, on = on, tap = function()
                    self:onClose()
                    UIManager:nextTick(function() self:send(it.event) end)
                end }
            end
        end
    end
    if id == "wifi" then
        local on = safely("wifi", function() return network():isWifiOn() end) and true or false
        local linked = on and safely("wifi", function() return network():isConnected() end)
        return { text = on and (linked and "Connected" or "Wi-Fi on") or "Wi-Fi", on = on, tap = function()
            local function done() if self.open then self:update() end end
            safely("wifi", function() if on then network():toggleWifiOff(done, true) else network():toggleWifiOn(done, nil, true) end end)
            UIManager:scheduleIn(1.5, done)
        end }
    elseif id == "light" then
        return { text = "Light", on = safely("light", function() return power():isFrontlightOn() end) and true or false, tap = function()
            safely("light", function() power():toggleFrontlight() end)
            self:update()
            UIManager:scheduleIn(0.6, function() if self.open then self:update() end end) -- some lights fade
        end }
    elseif id == "night" then return { text = "Night mode", on = G_reader_settings:isTrue("night_mode"), tap = function()
            self:send("ToggleNightMode"); self:update()
            -- these pages stay as they are: say that something happened
            if not self.in_book and require("ms_night").wanted() then
                Popup.note(G_reader_settings:isTrue("night_mode") and "Night mode is on for your books" or "Night mode is off")
            end
        end }
    elseif id == "refresh" then return { text = "Refresh", tap = function() self:onClose(); UIManager:setDirty("all", "full") end }
    elseif id == "sleep" then return { text = "Sleep", tap = function() self:onClose(); self:send("RequestSuspend") end }
    elseif id == "power" then return { text = "Power", tap = function() self:onClose(); self:power() end }
    elseif id == "files" then return { text = self.in_book and "Close book" or "File browser", tap = to("files") }
    elseif id == "rotate" then return { text = "Rotate", tap = function() self:onClose(); self:send("SwapRotation") end }
    elseif id == "usb" then return { text = "USB", tap = function() self:onClose(); self:send("RequestUSBMS") end }
    elseif id == "dictionary" then return { text = "Dictionary", tap = function() self:onClose(); self:send("ShowDictionaryLookup") end } end
    for _, it in ipairs(Panel.ITEMS) do if it.id == id then return { text = it.name, tap = to(id) } end end
end
function Panel:items()
    local out = {}
    for _, e in ipairs(Panel.order(self.in_book)) do
        if e.on and Panel.possible(e.id, self.in_book) then
            local it = self:item(e.id)
            it.icon = e.id
            out[#out + 1] = it
        end
    end
    return out
end
function Panel:sliders()
    local out = {}
    if Device:hasFrontlight() and Store.get("panel_sliders", true) then
        local p = power()
        out[1] = { text = "Brightness", min = p.fl_min or 0, max = p.fl_max or 100, value = safely("light", function() return p:isFrontlightOn() and p:frontlightIntensity() or p.fl_min end) or 0,
            set = function(v) self:send("SetFlIntensity", v) end }
        if Device:hasNaturalLight() then
            out[2] = { text = "Warmth", min = p.fl_warmth_min or 0, max = p.fl_warmth_max or 100, value = safely("warmth", function() return p:toNativeWarmth(p:frontlightWarmth()) end) or 0,
                set = function(v) self:send("SetFlWarmth", v) end }
        end
    end
    return out
end
function Panel:power()
    local options = {}
    if Device:canRestart() then options[#options + 1] = { "Restart", "Restart KOReader" } end
    options[#options + 1] = { "Exit", "Exit KOReader" }
    if Device:canReboot() then options[#options + 1] = { "RequestReboot", "Restart the device" } end
    if Device:canPowerOff() then options[#options + 1] = { "RequestPowerOff", "Turn the device off" } end
    Popup.choose("Power", options, nil, function(v) self:send(v) end)
end
-- The tabs of KOReader's own menu: { icon, number }
function Panel:koTabs()
    if self.tabs == nil then
        self.tabs = {}
        local Bar = require("ms_bar")
        local menu = self.ui and self.ui.menu
        if menu and menu.onShowMenu and Store.get("panel_kobar", true) then
            safely("KOReader menu", function()
                if menu.tab_item_table == nil and menu.setUpdateItemTable then menu:setUpdateItemTable() end
                if Bar.wanted() then self.tabs[1] = { icon = Bar.ICON, go = "settings" } end
                for i, tab in ipairs(menu.tab_item_table or {}) do if tab.icon and tab.id ~= Bar.ID then self.tabs[#self.tabs + 1] = { icon = tab.icon, n = i } end end
            end)
        end
    end
    return self.tabs
end

-- ---------------------------------------------------------------- drawing
local COLUMNS = 5
-- Colors the reader chose for menus and buttons come before the drawn background.
function Panel:skin()
    local t = Store.theme()
    local k = Art.PANEL[t.style]
    if k and not (t.menu or t.menu_text or t.btn or t.btn_text) then return k end
    t = self.theme
    return { flat = true, head = t.heading, text = t.text, tile = t.text, on = Theme.resolve(t, "btn_text"), fill = Theme.resolve(t, "btn"), track = Theme.mix(t.card, t.border, 0.35), mid = 0.76 }
end
function Panel:tile(c, it, x, y, w, h)
    local k = self.k
    local style = Store.theme().style
    if k.flat or not Art.draw(c, style, it.on and "p_tile_on" or "p_tile", x, y, w, h) then Art.button(c, x + S(3), y + S(3), w - S(6), h - S(6), it.on, true) end
    local long = it.icon == "notes" and style ~= "academic"
    Art.icon(c, it.icon, x + w / 2, y + h * (k.icon or 0.38) - (long and h * 0.07 or 0), h * (long and 0.4 or 0.5), it.on)
    local size, room = 12, w - S(22)
    while size > 8 and c:measure(it.text, size, { bold = true }) > room do size = size - 1 end
    if size < 10 and it.text:find(" ") and style ~= "academic" then -- two short lines read better than one tiny one
        local one, two = it.text:match("^(.*) (.-)$")
        size = 11
        while size > 8 and math.max(c:measure(one, size, { bold = true }), (c:measure(two, size, { bold = true }))) > room do size = size - 1 end
        local _, th = c:measure("Ag", size, { bold = true })
        local step = th * 0.78
        for i, str in ipairs({ one, two }) do
            c:text(str, x + S(11), y + h * k.mid - th / 2 + (i - (style == "receipt" and 1.5 or 1.8)) * step, { size = size, bold = true, align = "center", w = room, color = it.on and k.on or k.tile })
        end
        return c:zone(x, y, w, h, it.tap, function() self:onClose(); self.go(self.in_book and "edit_book" or "edit") end)
    end
    local _, th = c:measure(it.text, size, { bold = true })
    c:text(it.text, x + S(11), y + h * k.mid - th / 2, { size = size, bold = true, align = "center", w = room, color = it.on and k.on or k.tile })
    c:zone(x, y, w, h, it.tap, function() self:onClose(); self.go(self.in_book and "edit_book" or "edit") end)
end
function Panel:slider(c, s, x, y, w)
    local k, h = self.k, S(42)
    local lw = S(92)
    local _, th = c:measure("Ag", 13, { bold = true })
    c:text(s.text, x, y + (h - th) / 2, { size = 13, bold = true, color = k.text, w = lw })
    local d = S(32)
    local bx, bw = x + lw + d + S(12), w - lw - 2 * d - S(24) - S(40)
    local function set(v)
        v = math.max(s.min, math.min(s.max, math.floor(v + 0.5)))
        if v == s.value then return end
        s.set(v)
        self:update()
    end
    local step = math.max(1, math.floor((s.max - s.min) / 24 + 0.5))
    for i, e in ipairs({ { x + lw, -step }, { bx + bw + S(12), step } }) do
        dot(c, e[1] + d / 2, y + h / 2, d / 2, k.fill)
        dot(c, e[1] + d / 2, y + h / 2, d / 2 - S(2), k.track)
        local cx, cy = e[1] + d / 2, y + h / 2
        local ink = Theme.on(k.track)
        c:rect(cx - S(6), cy - S(1), S(12), S(2.4), ink)
        if i == 2 then c:rect(cx - S(1), cy - S(6), S(2.4), S(12), ink) end
        c:zone(e[1] - S(3), y, d + S(6), h, function() set(s.value + e[2]) end, function() set(i == 1 and s.min or s.max) end)
    end
    local part = (s.value - s.min) / math.max(1, s.max - s.min)
    c:rrect(bx - S(1), y + h / 2 - S(5), bw + S(2), S(10), S(5), k.fill)
    c:rrect(bx, y + h / 2 - S(4), bw, S(8), S(4), k.track)
    if part > 0 then c:rrect(bx, y + h / 2 - S(4), math.max(S(8), bw * part), S(8), S(4), k.fill) end
    -- the knob is the theme's own mark
    local q = S(27)
    if k.flat or not Art.draw(c, Store.theme().style, "gold", bx + bw * part - q / 2, y + h / 2 - q / 2, q, q) then dot(c, bx + bw * part, y + h / 2, S(9), k.fill); dot(c, bx + bw * part, y + h / 2, S(5), k.track) end
    c:text(tostring(s.value), x + w - S(34), y + (h - th) / 2, { size = 13, bold = true, align = "right", w = S(34), color = k.text })
    self.bars[#self.bars + 1] = { x = bx - S(10), y = y, w = bw + S(20), h = h, set = function(px) set(s.min + math.max(0, math.min(1, (px - bx) / bw)) * (s.max - s.min)) end }
end
-- KOReader's own menu bar, in the ink of the theme.
function Panel:kobar(c, x, y, w, h)
    local tabs = self:koTabs()
    local IconWidget = require("ui/widget/iconwidget")
    local tw, size = w / #tabs, S(26)
    for i, tab in ipairs(tabs) do
        local cx = x + (i - 0.5) * tw
        safely("icon", function()
            local icon = IconWidget:new{ icon = tab.icon, width = size, height = size, alpha = true } -- no background of its own
            local mask = BB.new(size, size)
            mask:fill(BB.COLOR_WHITE)
            icon:paintTo(mask, 0, 0)
            icon:free()
            mask:invertRect(0, 0, size, size)
            c.bb:colorblitFromRGB32(mask, math.floor(cx - size / 2), math.floor(y + (h - size) / 2), 0, 0, size, size, Canvas.rgb(self.k.text))
            mask:free()
        end)
        c:zone(x + (i - 1) * tw, 0, tw, y + h, function()
            self:onClose()
            if tab.go then return self.go(tab.go) end
            UIManager:nextTick(function() self.ui.menu:onShowMenu(tab.n) end)
        end)
    end
    c:rect(x, y + h, w, S(1), self.k.head)
end
-- ---- where the reader is in the open book
function Panel:reading()
    if self.facts then return self.facts end
    local f, ui = { q = 0, ticks = {} }, self.ui
    self.facts = f
    safely("book", function()
        local props = ui.doc_props or {}
        f.title = props.display_title or props.title or ui.document.file:gsub(".*/", ""):gsub("%.%w+$", "")
        f.author = props.authors and props.authors:gsub("\n.*", "") or nil
    end)
    safely("page", function()
        local page, pages = ui:getCurrentPage(), ui.document:getPageCount()
        f.q = pages > 0 and math.max(0, math.min(1, page / pages)) or 0
        f.where = "page " .. page .. " of " .. pages
        f.pages, f.left = pages, math.max(0, pages - page)
        local map = ui.pagemap
        if map and map.wantsPageLabels and map:wantsPageLabels() then -- the pages of the paper book
            local now, last = map:getCurrentPageLabel(true), map:getLastPageLabel(true)
            if now and last then f.where = "page " .. now .. " of " .. last end
        end
        f.percent = math.floor(f.q * 100 + 0.5) .. "%"
        f.page = page
    end)
    safely("chapter", function()
        local name = ui.toc:getTocTitleByPage(f.page)
        f.chapter = name ~= "" and name or nil
        local left = ui.toc:getChapterPagesLeft(f.page) or f.left
        f.chapter_left = left == 0 and "last page of the chapter" or left .. (left == 1 and " page" or " pages") .. " left in the chapter"
    end)
    safely("chapters", function()
        for _, n in ipairs(ui.toc:getTocTicks(1) or {}) do if n > 1 and n < f.pages then f.ticks[#f.ticks + 1] = n / f.pages end end
        if #f.ticks > 60 then f.ticks = {} end
    end)
    safely("time left", function()
        local per = ui.statistics and ui.statistics.avg_time
        if per and per == per and per > 0 and f.left > 0 then f.time = "about " .. require("ms_widgets").duration(per * f.left) .. " left" end
    end)
    return f
end
function Panel:cover(w, h)
    if self.cover_bb == nil then
        self.cover_bb = safely("cover", function()
            local bb = require("ms_data").cover({ file = self.ui.document.file }, w, h)
            if bb then return bb end
            local img = self.ui.bookinfo and self.ui.bookinfo:getCoverImage(self.ui.document)
            return img and require("ui/renderimage"):scaleBlitBuffer(img, w, h, true)
        end) or false
    end
    return self.cover_bb
end
function Panel:book(c, x, y, w)
    local k, f = self.k, self:reading()
    local cw, ch = S(95), S(142)
    local bb = self:cover(cw, ch)
    c:rect(x - S(2), y - S(2), cw + S(4), ch + S(4), k.head)
    if bb then c:image(bb, x, y)
    else
        c:rect(x, y, cw, ch, k.track)
        c:paragraph(f.title or "", x + S(6), y + S(20), cw - S(12), 5, { size = 11, bold = true, align = "center", color = Theme.on(k.track) })
    end
    local tx, tw = x + cw + S(16), w - cw - S(16)
    local size = 21
    while size > 15 and c:measure(f.title or "", size, { title = true, bold = true }) > tw do size = size - 1 end
    local _, th = c:measure("Ag", size, { title = true, bold = true })
    local ty = y
    c:text(f.title or "", tx, ty, { size = size, title = true, bold = true, color = k.head, w = tw })
    ty = ty + th
    local _, sh = c:measure("Ag", 13)
    if f.author then c:text(f.author, tx, ty, { size = 13, color = k.text, w = tw }) end
    if f.chapter then c:text(f.chapter, tx, ty + sh + S(1), { size = 13, bold = true, color = k.text, w = tw }) end
    -- the bar, with a notch where each chapter starts
    local by, bh = y + ch - 2 * sh - S(17), S(10)
    local _, ph = c:measure(f.percent or "", 15, { bold = true })
    local bw = tw - S(50)
    c:text(f.percent or "", x + w - S(46), by + bh / 2 - ph / 2, { size = 15, bold = true, align = "right", w = S(46), color = k.head })
    c:rrect(tx - S(1), by - S(1), bw + S(2), bh + S(2), S(6), k.fill)
    c:rrect(tx, by, bw, bh, S(5), k.track)
    if f.q > 0 then c:rrect(tx, by, math.max(bh, bw * f.q), bh, S(5), k.fill) end
    for _, q in ipairs(f.ticks) do c:rect(tx + bw * q, by, math.max(1, S(1)), bh, q <= f.q and k.track or k.fill) end
    local q = S(24)
    if k.flat or not Art.draw(c, Store.theme().style, "gold", math.min(tx + bw - q, math.max(tx, tx + bw * f.q - q / 2)), by + bh / 2 - q / 2, q, q) then dot(c, tx + bw * f.q, by + bh / 2, S(8), k.fill) end
    c:text(table.concat({ f.where or "", f.time }, ", "), tx, y + ch - 2 * sh, { size = 13, color = k.text, w = tw })
    if f.chapter_left then c:text(f.chapter_left, tx, y + ch - sh, { size = 13, color = k.text, w = tw }) end
    local function ask(event) return function() self:onClose(); UIManager:nextTick(function() self:send(event) end) end end
    c:zone(x, y, cw, ch, function() self:onClose(); self.go("about") end)
    c:zone(tx, by - S(16), tw, S(42), ask("ShowGotoDialog"))
    return ch
end
function Panel:draw(c, measure)
    self.k = self:skin()
    local t, k = c.theme, self.k
    local style = Store.theme().style
    local w, m = self.dimen.w, S(22)
    local inner = w - 2 * m
    self.bars = {}
    if not measure then
        c:rect(0, 0, w, self.dimen.h, t.card)
        if not k.flat then
            local body = self.dimen.h - self.edge
            local ph = math.floor(w * 1200 / 1264)
            for top = 0, body - 1, ph do Art.draw(c, style, "p_panel", 0, top, w, ph, body - top) end
        end
    end
    local y = 0
    if #self:koTabs() > 0 then
        local h = S(44)
        if not measure then self:kobar(c, m, y, inner, h) end
        y = y + h
    end
    y = y + S(9)
    local twelve = G_reader_settings:isTrue("twelve_hour_clock")
    local clock = os.date(twelve and "%I:%M %p" or "%H:%M")
    if twelve then clock = clock:gsub("^0", "") end
    local cw, ch = c:measure(clock, 25, { title = true, bold = true })
    if not measure then
        c:text(clock, m, y, { size = 25, title = true, bold = true, color = k.head })
        local _, sh = c:measure("Ag", 13)
        c:text(os.date("%A, %B ") .. tonumber(os.date("%d")), m + cw + S(14), y + ch / 2 - sh, { size = 13, color = k.text, w = inner - cw - S(70) })
        local cap = safely("battery", function() return power():getCapacity() end)
        if cap then c:text("Battery " .. cap .. "%" .. (safely("battery", function() return power():isCharging() end) and ", charging" or ""), m + cw + S(14), y + ch / 2, { size = 13, color = k.text, w = inner - cw - S(70) }) end
        local q = S(15)
        local bx, by = w - m - q, y + ch / 2
        dot(c, bx, by, q, k.fill)
        local x_ink = Theme.on(k.fill)
        for _, s in ipairs({ -1, 1 }) do c:stroke({ { bx - S(5), by - s * S(5) }, { bx + S(5), by + s * S(5) } }, false, S(2.5), x_ink) end
        c:zone(w - m - S(46), y - S(8), m + S(46), ch + S(16), function() self:onClose() end)
    end
    y = y + ch + S(8)
    if self.in_book and Store.get("book_card", true) then
        if not measure then self:book(c, m + S(2), y + S(4), inner - S(4)) end
        y = y + S(142) + S(18)
    end
    local items, sliders = self:items(), self:sliders()
    local gap = S(5)
    local tw = math.floor((inner - (COLUMNS - 1) * gap) / COLUMNS)
    local th = math.floor(tw * 176 / 236)
    local rows = math.ceil(#items / COLUMNS)
    -- however many there are, the panel stays on the screen
    local room = Screen:getHeight() * 0.94 - y - #sliders * S(42) - S(30)
    if rows * (th + gap) > room then th = math.floor(room / rows) - gap end
    for i = 1, math.max(rows, 1) do
        if i <= rows then
            local n = math.min(COLUMNS, #items - (i - 1) * COLUMNS)
            local x = m + (inner - n * tw - (n - 1) * gap) / 2
            if not measure then for q = 1, n do self:tile(c, items[(i - 1) * COLUMNS + q], x + (q - 1) * (tw + gap), y, tw, th) end end
            y = y + th + gap
        end
        if i == 1 then
            for _, s in ipairs(sliders) do
                if not measure then self:slider(c, s, m, y, inner) end
                y = y + S(42)
            end
        end
    end
    y = y + S(8)
    self.edge = math.floor(w * 64 / 1264)
    if measure then self.dimen.h = math.floor(y) + self.edge
    elseif k.flat then c:rect(0, self.dimen.h - S(4), w, S(4), t.border) end
end
function Panel:paintTo(bb)
    if not self.cache then
        self.cache = BB.new(self.dimen.w, self.dimen.h, bb:getType())
        self.canvas = Canvas.new(self.cache, self.theme)
        self:draw(self.canvas)
    end
    if self.k.flat then return bb:blitFrom(self.cache, 0, 0, 0, 0, self.dimen.w, self.dimen.h) end
    local body = self.dimen.h - self.edge
    -- what is behind the lace, the grass or the torn paper
    if not self.behind then
        self.behind = BB.new(self.dimen.w, self.edge, bb:getType())
        self.behind:blitFrom(bb, 0, 0, 0, body, self.dimen.w, self.edge)
    end
    bb:blitFrom(self.cache, 0, 0, 0, 0, self.dimen.w, body)
    -- put together on a sheet of its own: see-through edges drawn on a screen that is turned around get a dark line
    local sheet = BB.new(self.dimen.w, self.edge, bb:getType())
    sheet:blitFrom(self.behind, 0, 0, 0, 0, self.dimen.w, self.edge)
    Art.draw(Canvas.new(sheet, self.theme), Store.theme().style, "p_edge", 0, 0, self.dimen.w, self.edge)
    bb:blitFrom(sheet, 0, body, 0, 0, self.dimen.w, self.edge)
    sheet:free()
end

require("ms_night").wrap(Panel)

-- ---------------------------------------------------------------- input
function Panel:bar(ges)
    for _, b in ipairs(self.bars or {}) do
        if ges.pos.x >= b.x and ges.pos.x < b.x + b.w and ges.pos.y >= b.y and ges.pos.y < b.y + b.h then b.set(ges.pos.x) return true end
    end
end
function Panel:onTap(_, ges)
    if ges.pos.y >= self.dimen.h then return self:onClose() end
    local f = self.canvas and self.canvas:hit(ges.pos.x, ges.pos.y, "tap")
    if f then f() else self:bar(ges) end
    return true
end
function Panel:onHold(_, ges)
    local f = self.canvas and self.canvas:hit(ges.pos.x, ges.pos.y, "hold")
    if f then f() end
    return true
end
function Panel:onPan() return true end
function Panel:onSwipe(_, ges)
    if ges.direction == "north" then return self:onClose() end
    if (ges.direction == "east" or ges.direction == "west") and ges.end_pos then -- dragging a slider
        for _, b in ipairs(self.bars or {}) do if ges.pos.y >= b.y and ges.pos.y < b.y + b.h then b.set(ges.end_pos.x) end end
    end
    return true
end
-- With a flash both ways: otherwise a page of black text shines through, and the panel does on the page.
function Panel:onShow() self.open = true; UIManager:setDirty(self, function() return Refresh.change(), self.dimen, true end) return true end
function Panel:onClose() UIManager:close(self) return true end
function Panel:onCloseWidget()
    self.open = false
    self:drop()
    if self.cover_bb then self.cover_bb:free(); self.cover_bb = nil end
    if self.behind then self.behind:free(); self.behind = nil end
    UIManager:setDirty(nil, function() return Refresh.change(), self.dimen, true end)
end
function Panel:onScreenResize() UIManager:close(self) end
Panel.onSetDimensions = Panel.onScreenResize
Panel.onShowingReader = Panel.onScreenResize
Panel.onSetupShowReader = Panel.onScreenResize

return Panel
