--[[ MoodyShelf's own button in KOReader's menu bar: the first one on the left, in the
file browser and in books. It holds the same settings as Tools > MoodyShelf. ]]
local Screen = require("device").screen
local logger = require("logger")
local Store = require("ms_store")
local Theme = require("ms_theme")

local Bar = { ID = "moodyshelf_tab", ICON = "moodyshelf_shelf", items = nil } -- items(ui): the menu's entries, set by main.lua

function Bar.wanted() return Store.get("menu_button", true) end
local function place(tabs) for i, tab in ipairs(tabs or {}) do if tab.id == Bar.ID then return i end end end
local function add(menu)
    local tabs = menu.tab_item_table
    if type(tabs) ~= "table" or place(tabs) or not Bar.wanted() or not menu.ui then return end
    local ok, tab = pcall(Bar.items, menu.ui)
    if not ok then logger.warn("MoodyShelf: menu button:", tab) return end
    tab.id, tab.icon = Bar.ID, Bar.ICON
    table.insert(tabs, 1, tab)
end

-- KOReader remembers the tab that was open by its number: one more on the left moves them all.
local function moved(by)
    local n = tonumber(G_reader_settings:readSetting("filemanagermenu_tab_index"))
    if n then G_reader_settings:saveSetting("filemanagermenu_tab_index", math.max(1, n + by)) end
end
function Bar.sync()
    local on = Bar.wanted()
    if on ~= Store.get("menu_button_there", false) then
        moved(on and 1 or -1)
        Store.set("menu_button_there", on)
    end
    for _, path in ipairs({ "apps/filemanager/filemanager", "apps/reader/readerui" }) do -- menus built before
        local class = package.loaded[path]
        local menu = type(class) == "table" and class.instance and class.instance.menu
        if menu and menu.tab_item_table then
            local at = place(menu.tab_item_table)
            if on then add(menu) elseif at then table.remove(menu.tab_item_table, at) end
        end
    end
end

-- What a tap at the top of a book's page opens. Until it is chosen: the panel where MoodyShelf is the UI.
function Bar.tapOpens()
    local v = Store.get("book_tap")
    if v == nil then return require("ms_ui").wanted() and true or false end
    return v
end

local installed
function Bar.install()
    if installed then return end
    installed = true
    local IconWidget = require("ui/widget/iconwidget")
    local init = IconWidget.init
    IconWidget.init = function(self)
        if self.icon == Bar.ICON and not self.image and not self.file then self.file = Theme.dir .. "/icon.svg" return end
        return init(self)
    end
    for _, path in ipairs({ "apps/filemanager/filemanagermenu", "apps/reader/modules/readermenu" }) do
        local ok, Menu = pcall(require, path)
        if ok and type(Menu) == "table" and Menu.setUpdateItemTable then
            local build, where = Menu.setUpdateItemTable, Menu._getTabIndexFromLocation
            Menu.setUpdateItemTable = function(self, ...)
                local res = build(self, ...)
                add(self)
                return res
            end
            -- the left third of the top edge goes on opening KOReader's own first tab
            if where then
                Menu._getTabIndexFromLocation = function(self, ges)
                    local n = where(self, ges)
                    if n == 1 and ges and ges.pos and ges.pos.x < Screen:getWidth() / 3 and place(self.tab_item_table) == 1 and #self.tab_item_table > 1 then return 2 end
                    return n
                end
            end
        else logger.warn("MoodyShelf: no menu for the button:", path) end
    end
    local ok, Menu = pcall(require, "apps/reader/modules/readermenu")
    if ok and type(Menu) == "table" and Menu.onSwipeShowMenu then
        local swipe = Menu.onSwipeShowMenu
        Menu.onSwipeShowMenu = function(self, ges)
            if ges and ges.direction == "south" and Store.get("book_swipe", true) then
                local fine, res = pcall(function() return require("ms_ui").panel(self.ui) end)
                if fine and res then
                    self.ui:handleEvent(require("ui/event"):new("HandledAsSwipe")) -- cancel any pan scroll made
                    return true
                end
                logger.warn("MoodyShelf: panel in a book:", res)
            end
            return swipe(self, ges)
        end
        -- a tap at the top does the same, unless KOReader was told to open menus with swipes only
        local tap = Menu.onTapShowMenu
        if tap then
            Menu.onTapShowMenu = function(self, ges)
                if self.activation_menu ~= "swipe" and Bar.tapOpens() then
                    local fine, res = pcall(function() return require("ms_ui").panel(self.ui) end)
                    if fine and res then return true end
                    logger.warn("MoodyShelf: panel in a book:", res)
                end
                return tap(self, ges)
            end
        end
    end
    Bar.sync()
end

-- ================================================================ the page of a book
-- A progress bar at its foot and a few words at its top, in the look of the theme. Off until the
-- reader turns them on. Drawn with the page itself, so they cost no refresh of their own, and only
-- in books whose pages KOReader lays out (EPUB and such): a PDF or a comic has no room to give.
local P = {}
Bar.page = P

-- One of these belongs to every theme; its pictures are in the lower part of p_tiles.png, see place().
-- step and size are parts of the bar's height. more: pictures that take turns with the first one.
local LOOK = {
    coquette = { name = "Cherries for the basket", step = 0.84, size = 0.86 },
    yarn = { name = "A ball of yarn, winding up", kind = "yarn" },
    jams = { name = "A tape, winding to the end", kind = "tape" },
    lace = { name = "Lipstick, drawing a line to a kiss", kind = "lipstick" },
    wizard = { name = "A broom to the castle", step = 0.6, size = 0.5, rides = true, sway = 0.1 },
    dragon = { name = "A dragon, breathing fire", kind = "fire" },
    owl = { name = "An owl and the moon", step = 0.62, size = 0.52, rides = true, sway = 0.12, line = "thin" },
    academic = { name = "Books on the shelf", step = 0.36, size = 0.92, more = { 0, 2, 3, 4, 5 }, line = "shelf" },
    cottage = { name = "A bee and the honey jar", step = 0.72, size = 0.56, rides = true, line = "vine" },
    gothic = { name = "A bat and the goblet", step = 0.74, size = 0.56, rides = true, line = "vine" },
    rose = { name = "A carriage to the manor", step = 0.34, size = 0.42, rides = true, low = true, line = "road" },
    plain = { name = "A pencil, writing", kind = "pencil" },
    receipt = { name = "A barcode and a coffee", kind = "barcode" },
    casefile = { name = "Footprints to the file", step = 0.6, size = 0.48, rides = true, walk = 0.13 },
    brigand = { name = "A ship to the treasure", step = 0.5, size = 0.6, rides = true, sway = 0.1 },
}
LOOK.wizard_bw = LOOK.wizard
P.ORDER = { "dragon", "coquette", "owl", "academic", "cottage", "gothic", "rose", "plain", "receipt", "casefile", "brigand", "wizard", "wizard_bw", "yarn", "lace", "jams" }
function P.nameOf(style) return LOOK[style] and LOOK[style].name .. (style == "wizard_bw" and " (black and white)" or "") end
-- Ink that reads on paper, and the line under the pictures: passed, ahead.
local INK = { dragon = "#2E1C12", coquette = "#7F2445", owl = "#2B2352", academic = "#21130B", cottage = "#4A3222", gothic = "#3A0F1C", rose = "#5B3B2C", wizard = "#2A1A4A", yarn = "#4A2A33", lace = "#3A1420", jams = "#1B1020" }
local LINE = { owl = { "#5F5596", "#D3CFE3" }, academic = { "#8E5A34", "#D8C7B4" }, cottage = { "#6E8B50", "#CFDBC0" }, gothic = { "#5C6B48", "#CDD2C4" }, rose = { "#A98A5B", "#E2D8C6" }, yarn = { "#B23A5E", "#E3B9C6" }, lace = { "#CD013A", "#DD6E8A" } }

function P.on() return Store.get("page_bar", false) end
function P.topOn() return Store.get("page_top", false) end
function P.style() local s = Store.get("page_bar_style"); return s and LOOK[s] and require("ms_packs").has(s) and s or LOOK[Store.theme().style] and Store.theme().style or "plain" end
local SIZES = { small = 0.78, normal = 1, large = 1.25 }
local function scale() return SIZES[Store.get("page_bar_size", "normal")] or 1 end
local function S(n) return math.floor(Screen:scaleBySize(n) + 0.5) end

-- ---- words
P.WORDS = { { "none", "Nothing" }, { "clock_title", "Clock and title" }, { "page", "Page number" }, { "percent", "Percent" }, { "chapter_left", "Pages left in the chapter" }, { "time_left", "Time left in the book" },
    { "title", "Title" }, { "author", "Author" }, { "chapter", "Chapter" }, { "clock", "Clock" }, { "battery", "Battery" }, { "clock_battery", "Clock and battery" } }
P.SLOTS = { { "page_left", "Under the bar, on the left", "page" }, { "page_right", "Under the bar, on the right", "percent" }, { "top_left", "At the top, on the left", "none" }, { "top_middle", "At the top, in the middle", "clock_title" }, { "top_right", "At the top, on the right", "none" } }
local USUAL = {}
for _, s in ipairs(P.SLOTS) do USUAL[s[1]] = s[3] end
function P.word(slot) return Store.get(slot, USUAL[slot]) end
local function clock()
    local twelve = G_reader_settings:isTrue("twelve_hour_clock")
    local t = os.date(twelve and "%I:%M %p" or "%H:%M")
    return twelve and t:gsub("^0", "") or t
end
local function battery() return math.floor(require("device"):getPowerDevice():getCapacity()) .. "%" end
local SAY = {
    page = function(ui, f)
        local map = ui.pagemap
        if map and map.wantsPageLabels and map:wantsPageLabels() then
            local now, last = map:getCurrentPageLabel(true), map:getLastPageLabel(true)
            if now and last then return "page " .. now .. " of " .. last end
        end
        return "page " .. f.page .. " of " .. f.pages
    end,
    percent = function(_, f) return math.floor(f.q * 100 + 0.5) .. "%" end,
    chapter_left = function(ui, f)
        local n = ui.toc:getChapterPagesLeft(f.page) or f.pages - f.page
        return n == 0 and "last page of the chapter" or n .. (n == 1 and " page" or " pages") .. " left in chapter"
    end,
    time_left = function(ui, f)
        local per = ui.statistics and ui.statistics.avg_time
        if per and per == per and per > 0 and f.page < f.pages then return require("ms_widgets").duration(per * (f.pages - f.page)) .. " left" end
    end,
    title = function(ui) local p = ui.doc_props or {}; return p.display_title or p.title end,
    author = function(ui) local p = ui.doc_props or {}; return p.authors and p.authors:gsub("\n.*", "") end,
    chapter = function(ui, f) local t = ui.toc:getTocTitleByPage(f.page); return t ~= "" and t or nil end,
    clock = clock, battery = battery,
    clock_title = function(ui)
        local p = ui.doc_props or {}
        local title = p.display_title or p.title
        return title and title ~= "" and clock() .. "  ·  " .. title or clock()
    end,
    clock_battery = function() return clock() .. "  ·  " .. battery() end,
}
-- A title font too thin for words this small: what the page gets in its place.
local CLEAR = { coquette = { font = "bundled:Delius-Regular.ttf", bold = true, size = 14 } }
-- The theme, with the font that was picked for the words on a page. None picked: the theme's own.
local function lettering()
    local t, font = Store.theme(), Store.get("page_font")
    local own = not font and not t.title_font and CLEAR[t.style] or nil -- a font the reader gave the theme stays
    if own then font = own.font end
    if font then t = Theme.copy(t); t.font, t.title_font = font, font end
    return t, own or {}
end
function P.fontName() local font = Store.get("page_font"); return font and Theme.fontName({ font = font }) or "My theme's" end
local function say(slot, ui, f)
    local fn = SAY[P.word(slot)]
    if not fn then return end
    local ok, text = pcall(fn, ui, f)
    text = ok and text and tostring(text) or nil
    return text ~= "" and text or nil
end

-- ---- room on the page
local function wordsH() return (P.word("page_left") ~= "none" or P.word("page_right") ~= "none") and S(17) or 0 end
local function barH() return S(38 * scale()) end
function P.room() -- top, bottom: the least the page's margins have to be
    return P.topOn() and S(28) or 0, P.on() and barH() + wordsH() + S(8) or 0
end

-- ---- drawing
local pics, night_pics = {}, nil
function P.free()
    if P.back then P.back.free() end
    for _, bb in pairs(pics) do bb:free() end
    pics = {}
end
local function night() return G_reader_settings:isTrue("night_mode") end
-- At night KOReader turns the whole screen's colors around. What has a color of its own is
-- turned around beforehand, so that cherries stay red.
local function flip(hex)
    local r, g, b = Theme.rgb(hex)
    return ("#%02X%02X%02X"):format(255 - r, 255 - g, 255 - b)
end
local function ink(hex) return night() and flip(Theme.mix(hex, "#FFFFFF", 0.62)) or hex end
local function picture(style, cell, size)
    size = math.max(4, math.floor(size + 0.5))
    if night_pics ~= night() then P.free(); night_pics = night() end
    local key = style .. cell .. "x" .. size
    if pics[key] ~= nil then return pics[key] or nil end
    local file = Theme.root(style) .. "/scenes/" .. style .. "/p_tiles.png"
    local ok, bb = pcall(require("ms_art").cut, file, cell % 8 * 120, 176 + math.floor(cell / 8) * 120, 120, 120, size, size)
    if not ok or not bb then logger.warn("MoodyShelf: page bar:", bb); pics[key] = false return end
    local BB, ffi = require("ffi/blitbuffer"), require("ffi")
    local kind = bb:getType()
    if night_pics and (kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A) then
        local n = kind == BB.TYPE_BBRGB32 and 4 or 2
        local strong = cell == 1 and 0.4 or 1 -- what is still ahead stays faint
        local data, stride = ffi.cast("uint8_t*", bb.data), tonumber(bb.stride)
        for y = 0, bb:getHeight() - 1 do
            local row = data + y * stride
            for x = 0, bb:getWidth() - 1 do
                local a = row[x * n + n - 1]
                for i = 0, n - 2 do row[x * n + i] = math.max(0, math.floor(a - row[x * n + i] * strong)) end -- premultiplied
            end
        end
    end
    pics[key] = bb
    return bb
end
local function put(c, style, cell, cx, cy, size)
    local bb = picture(style, cell, size)
    if not bb then return end
    local BB = require("ffi/blitbuffer")
    local w, h, kind = bb:getWidth(), bb:getHeight(), bb:getType()
    local x, y = math.floor(cx - w / 2 + 0.5), math.floor(cy - h / 2 + 0.5)
    if kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A then c.bb:pmulalphablitFrom(bb, x, y, 0, 0, w, h) else c.bb:blitFrom(bb, x, y, 0, 0, w, h) end
end
local function wave(x0, x1, y, high, long, step)
    local pts = {}
    for x = x0, x1, step do pts[#pts + 1] = { x, y + math.sin(x / long * 2 * math.pi) * high } end
    return pts
end

-- The left part of a picture, w wide.
local function part(c, style, cell, x, y, size, w)
    local bb = picture(style, cell, size)
    if not bb or w <= 0 then return end
    local BB = require("ffi/blitbuffer")
    local kind = bb:getType()
    x, y, w = math.floor(x + 0.5), math.floor(y + 0.5), math.min(bb:getWidth(), math.floor(w + 0.5))
    if kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A then c.bb:pmulalphablitFrom(bb, x, y, 0, 0, w, bb:getHeight()) else c.bb:blitFrom(bb, x, y, 0, 0, w, bb:getHeight()) end
end
-- Where the stretches of fire have no tongue at the top.
local BETWEEN = { [3] = { { 0, 26 }, { 62, 78 }, { 102, 120 } }, [4] = { { 0, 14 }, { 47, 62 }, { 92, 120 } }, [5] = { { 0, 20 }, { 60, 74 }, { 100, 120 } } }
-- q: 0 to 1. turn: changes with every page.
function P.drawBar(c, style, x, y, w, h, q, turn)
    local d = LOOK[style]
    q = math.max(0, math.min(1, q))
    local gx = x + w - h / 2 -- the end of the road
    local x0, x1 = x, x + w - h - S(5)
    local line = LINE[style] or { "#444444", "#CCCCCC" }
    local past, ahead = ink(line[1]), night() and flip(Theme.mix(line[1], "#000000", 0.45)) or line[2]
    local lw = math.max(2, S(1.6))
    local level = q >= 0.999 and 5 or math.min(4, math.floor(q * 5))
    if d.kind == "yarn" then
        local size = h * (0.46 + 0.5 * q)
        local cx = x0 + size / 2 + (x1 - x0 - size) * q
        local floor_y = y + h * 0.94
        for sx = x0, cx - size / 2 - S(4), S(9) do c:rect(sx, floor_y - lw / 2, S(4), lw, ahead) end -- where the yarn has been
        if q < 0.999 then
            local pts, from = {}, cx
            for px = from, x1, S(2.5) do
                local far = math.min(1, (px - from) / S(30)) -- it leaves the ball along the floor
                pts[#pts + 1] = { px + far * math.sin(px / S(13)) * S(3), floor_y - far * (1 - math.cos(px / S(13))) * S(4.4) }
            end
            c:stroke(pts, false, math.max(2, S(2)), past)
        end
        put(c, style, 2 + math.floor((cx - x0) / (h * 0.3)) % 4, cx, floor_y - size * 0.44, size)
    elseif d.kind == "tape" then
        -- one reel gets smaller, the other larger; the tape runs over the top of both
        local mid = y + h * 0.54
        local low, full = h * 0.24, h * 0.45
        local ra, rb = low + (full - low) * (1 - q), low + (full - low) * q
        local lx, rx = x0 + full, x + w - full
        local shell, tape = ink("#1B1020"), night() and flip("#D98A4A") or "#B5642E"
        local a, b, pts = mid - ra, mid - rb, {}
        for i = 0, 40 do
            local u = i / 40
            pts[#pts + 1] = { lx + (rx - lx) * u, a + (b - a) * u + math.sin(u * math.pi) * h * 0.2 + math.sin(u * math.pi * 6 + turn * 0.7) * h * 0.035 * math.sin(u * math.pi) }
        end
        c:stroke(pts, false, S(4), shell); c:stroke(pts, false, S(1.8), tape)
        for _, r in ipairs({ { lx, ra }, { rx, rb } }) do
            c:rrect(r[1] - r[2], mid - r[2], 2 * r[2], 2 * r[2], r[2], shell)
            local n = r[2] - S(1.4)
            c:rrect(r[1] - n, mid - n, 2 * n, 2 * n, n, night() and flip("#8A4A22") or "#8A4A22")
            put(c, style, 2 + turn % 4, r[1], mid, low * 2)
        end
        if q >= 0.999 then put(c, style, 11, rx, y + h / 2, h) end
        return
    elseif d.kind == "lipstick" then
        -- a line that is never quite even, as a hand would draw it. The point of the lipstick is at 34, 112 of its picture
        local size, thick = h, h * 0.1
        local mid = y + h * 0.66
        local tip = x0 + S(5) + (x1 - x0 - S(5) - h * 0.06) * q
        local function at(px) return mid + math.sin(px / S(38)) * S(0.9) end
        for px = tip + S(10), x1 - S(2), S(9) do c:rrect(px, mid - S(1), S(2.4), S(2.4), S(1.2), ahead) end
        if tip > x0 + S(6) then
            local up, low = {}, {}
            for px = x0, tip, S(3) do
                local w = thick * (1 + 0.16 * math.sin(px / S(11)) + 0.12 * math.sin(px / S(4.3))) * math.min(1, 0.4 + (px - x0) / S(14))
                up[#up + 1] = { px, at(px) - w }; table.insert(low, 1, { px, at(px) + w })
            end
            for _, v in ipairs(low) do up[#up + 1] = v end
            c:poly(up, past)
            local shine = {}
            for px = x0 + S(8), tip - S(6), S(6) do shine[#shine + 1] = { px, at(px) - thick * 0.3 } end
            if #shine > 1 then c:stroke(shine, false, math.max(1, S(0.9)), ink("#FF8FAB")) end
        end
        put(c, style, 2, tip + size * (60 - 38) / 120, at(tip) - size * (106 - 60) / 120, size)
    elseif d.kind == "fire" then
        local mouth = x0 + h * 0.88
        local at = mouth + (q > 0 and h * 0.3 or 0) + (x1 + S(4) - mouth - h * 0.3) * q -- a first puff right away
        local n = math.floor((x1 - mouth) / (h * 0.5))
        for i = 1, n do
            local cx = mouth + (i - 0.3) * h * 0.5
            if cx > at + h * 0.12 and cx < x1 then put(c, style, 1, cx, y + h * 0.56, h * 0.62) end
        end
        if q > 0 then
            -- it leaves the mouth, then come as many stretches as fit, and its head covers the end
            h = math.floor(h)
            local size = h * math.min(1, 0.35 + (at - mouth) / (h * 1.6))
            mouth = math.floor(mouth)
            -- the stream ends behind the head, between two tongues, so that none is cut in half
            local stop = at - size * 0.62
            for sx = math.floor(at - size * 0.36), math.ceil(at - size * 0.8), -1 do
                local n = math.floor((sx - mouth) / h)
                local u, found = (sx - mouth - n * h) / h * 120, false
                for _, v in ipairs(BETWEEN[n <= 0 and 3 or 4 + (turn + n - 1) % 2]) do found = found or u >= v[1] and u <= v[2] end
                if found then stop = sx break end
            end
            part(c, style, 3, mouth, y, h, stop - mouth)
            local px, i = mouth + h, turn
            while px < stop do
                part(c, style, 4 + i % 2, px, y, h, stop - px)
                px, i = px + h, i + 1
            end
            local far = math.min(1, (at - mouth) / h)
            put(c, style, 0, at - size / 2, y + h * (0.42 + 0.12 * far) - (size - h) * 0.03, size)
        end
        put(c, style, 2, x0 + h / 2, y + h / 2, h)
    elseif d.kind == "pencil" then
        local base = y + h * 0.84
        local size = h * 0.98
        local tip = x0 + (x1 - x0 - size * 0.45) * q
        for sx = tip + S(8), x1, S(8) do c:rect(sx, base - 1, S(3), lw, ahead) end
        local pts, r = {}, S(4.2)
        local a = 0
        while true do -- a line of loops, like someone practicing their e's
            local px = x0 + a * S(1.7) - math.sin(a) * r
            if x0 + a * S(1.7) > tip then break end
            -- short words, with gaps between them
            local word = math.floor(a / (2 * math.pi)) % 7
            if word == 6 then
                if #pts > 1 then c:stroke(pts, false, lw, ink("#111111")) end
                pts = {}
            else pts[#pts + 1] = { px, base - (1 - math.cos(a)) * r * (0.75 + 0.35 * ((math.floor(a / 6.3) * 7) % 3) / 2) } end
            a = a + 0.5
        end
        if #pts > 1 then c:stroke(pts, false, lw, ink("#111111")) end
        put(c, style, 2, tip, base - size * 0.36, size)
    elseif d.kind == "barcode" then
        local px, i = x0, 0
        local at = x0 + (x1 - x0) * q
        while px < x1 - S(3) do
            i = i + 1
            local bw = S(({ 1, 2, 1, 3, 1, 1, 2, 4, 1, 2, 3, 1, 2 })[i % 13 + 1])
            local long = i % 17 < 2
            c:rect(px, y + h * 0.12, bw, h * (long and 0.84 or 0.7), px < at and ink("#111111") or ahead)
            px = px + bw + S(({ 2, 1, 2, 1, 3, 1, 2 })[i % 7 + 1])
        end
    else
        local size, step = h * d.size, h * d.step
        local base = d.low and y + h * 0.94 - size / 2 or y + h * 0.54
        local rider = d.rides and h * 0.92 or 0
        local at = d.rides and x0 + rider / 2 + (x1 - x0 - rider) * q or x0 + (x1 - x0) * q
        if d.line == "vine" then
            c:stroke(wave(x0, at, base, h * 0.13, h * 1.44, S(3)), false, lw, past)
            c:stroke(wave(at, x1, base, h * 0.13, h * 1.44, S(3)), false, lw, ahead)
        elseif d.line == "thin" then
            c:rect(x0, base, at - x0, lw * 0.7, past); c:rect(at, base, x1 - at, lw * 0.7, ahead)
        elseif d.line == "road" or d.line == "shelf" then
            c:rect(x0, y + h * 0.95, at - x0, lw, past); c:rect(at, y + h * 0.95, x1 - at, lw, ahead)
        end
        local n = math.max(1, math.floor((x1 - x0) / step))
        step = (x1 - x0) / n
        if d.line == "shelf" then base = y + h * 0.95 - size * 0.42 end
        local late = {}
        for i = 1, n do
            local cx = x0 + (i - 0.5) * step
            local gone = d.rides and cx < at or not d.rides and (i - 0.5) / n <= q
            if math.abs(cx - at) > rider * 0.46 or not d.rides then
                local cy = base + (d.sway and math.sin(i * 1.3) * h * d.sway or 0) + (d.walk and (i % 2 == 0 and h * d.walk or -h * d.walk) or 0)
                if d.line == "vine" then cy = base + math.sin(cx / (h * 1.44) * 2 * math.pi) * h * 0.13 end
                put(c, style, gone and (d.more and d.more[i % #d.more + 1] or 0) or 1, cx, cy, size)
            end
        end
        if d.rides then put(c, style, 2 + turn % 4, at, d.low and y + h * 0.5 or y + h * 0.48, rider) end
    end
    put(c, style, 6 + level, gx, y + h / 2, h)
end

-- A color screen shows real colors only when a page says that it has some.
local GRAY = { plain = true, receipt = true, casefile = true, brigand = true, wizard_bw = true }
local function colorful(style) return not GRAY[style] and Screen.isColorEnabled ~= nil and Screen:isColorEnabled() end

local function facts(ui)
    local page, pages = ui:getCurrentPage() or 1, ui.document:getPageCount() or 1
    return { page = page, pages = pages, q = pages > 1 and (page - 1) / (pages - 1) or 1 }
end
-- ---- pictures behind the words
-- Two for every theme, in p_pages.png: the upper right corner, the lower left one, and a tile. The page
-- is drawn aside first; the ink of the picture is then taken off its white, so letters stay as black as they were.
local Back = {}
P.back = Back
Back.NAMES = {
    dragon = { "Dragons and fire", "Castles and shields" }, coquette = { "Cherries", "Bows" }, owl = { "Moons and stars", "Owls" },
    academic = { "Old books", "Ivy" }, cottage = { "Wildflowers", "Mushrooms and bees" }, gothic = { "Roses and thorns", "Bats and candles" },
    rose = { "Climbing roses", "Tea and lace" }, plain = { "Doodles", "Pencils" }, receipt = { "Coffee to go", "Coffee rings" },
    casefile = { "Fingerprints", "Footprints" }, brigand = { "Treasure map", "Ships and anchors" }, wizard = { "Night sky", "Potions and books" },
    yarn = { "Balls of yarn", "Granny squares" }, jams = { "90s zigzags", "Cassettes and headphones" }, lace = { "Black lace and pearls", "Kisses and heels" },
}
Back.NAMES.wizard_bw = Back.NAMES.wizard
local PIECE = 520
local STRONG = { soft = 0.2, normal = 0.34, strong = 0.55 }
-- The setting: nothing, "1" or "2" of the theme, "coquette:1" for one that stays, or "file".
function Back.choice()
    local v = Store.get("page_back")
    if not v then return end
    if v == "file" then return "file" end
    local style, n = v:match("^([%w_]+):([12])$")
    if not style then
        style, n = Store.theme().style, v
        if not Back.NAMES[style] then style = "plain" end
    end
    if not require("ms_packs").has(style) then style = Store.theme().style end -- its theme was removed
    if Back.NAMES[style] and tonumber(n) then return style, tonumber(n) end
end
function Back.name()
    local style, n = Back.choice()
    if style == "file" then return "My own picture" end
    return style and Back.NAMES[style][n] or nil
end
local layer -- { key, bb, rows }: the picture as it lies on this screen, and where on each row it has ink
local aside -- the page before the picture is added
function Back.free()
    if layer then layer.bb:free(); layer = nil end
    if aside then aside:free(); aside = nil end
end
local function bytes(bb) local ffi = require("ffi"); return ffi.cast("uint8_t*", bb.data), tonumber(bb.stride) end
-- Takes a picture's ink off the layer. src: premultiplied color with alpha.
local function press(into, src, x0, y0, strength, dark)
    local w, h = into:getWidth(), into:getHeight()
    local from, fs = bytes(src)
    local to, ts = bytes(into)
    local gray = into:getType() == require("ffi/blitbuffer").TYPE_BB8
    for y = math.max(0, -y0), math.min(src:getHeight(), h - y0) - 1 do
        local s, d = from + y * fs, to + (y + y0) * ts
        for x = math.max(0, -x0), math.min(src:getWidth(), w - x0) - 1 do
            local a = s[x * 4 + 3]
            if a > 0 then
                local r, g, b = s[x * 4], s[x * 4 + 1], s[x * 4 + 2]
                if not dark then r, g, b = a - r, a - g, a - b end -- at night the screen turns it around again
                if gray then d[x + x0] = math.max(0, d[x + x0] - (r * 0.299 + g * 0.587 + b * 0.114) * strength)
                else
                    local o = d + (x + x0) * 4
                    o[0] = math.max(0, o[0] - r * strength); o[1] = math.max(0, o[1] - g * strength); o[2] = math.max(0, o[2] - b * strength)
                end
            end
        end
    end
end
local function rgba(bb) -- a photo has no alpha: give it one. Frees bb when it makes another.
    local BB = require("ffi/blitbuffer")
    if bb:getType() == BB.TYPE_BBRGB32 then return bb end
    local out = BB.new(bb:getWidth(), bb:getHeight(), BB.TYPE_BBRGB32)
    out:fill(BB.COLOR_WHITE)
    if bb:getType() == BB.TYPE_BB8A then out:pmulalphablitFrom(bb, 0, 0, 0, 0, bb:getWidth(), bb:getHeight()) else out:blitFrom(bb, 0, 0, 0, 0, bb:getWidth(), bb:getHeight()) end
    bb:free()
    return out
end
local function build(w, h, kind)
    local style, n = Back.choice()
    if not style then return end
    local BB, RenderImage = require("ffi/blitbuffer"), require("ui/renderimage")
    local all_over = Store.get("page_back_where", "corners") == "all"
    local size, strength, dark = SIZES[Store.get("page_back_size", "normal")] or 1, STRONG[Store.get("page_back_strength", "normal")] or 0.34, night()
    local file = Store.get("page_back_file")
    local _, foot = P.room() -- the progress bar keeps clean paper
    local key = table.concat({ foot, style, n or file or "", w, h, kind, tostring(all_over), size, strength, tostring(dark) }, "|")
    if layer and layer.key == key then return layer end
    Back.free()
    local out = BB.new(w, h, kind)
    out:fill(BB.COLOR_WHITE)
    if style == "file" then
        local img = file and RenderImage:renderImageFile(file, false)
        if not img then out:free() error("can't read " .. tostring(file)) end
        local k = math.max(w / img:getWidth(), h / img:getHeight()) -- fills the page
        img = rgba(RenderImage:scaleBlitBuffer(img, math.ceil(img:getWidth() * k), math.ceil(img:getHeight() * k), true))
        press(out, img, math.floor((w - img:getWidth()) / 2), math.floor((h - img:getHeight()) / 2), strength, dark)
        img:free()
    else
        local sheet, short = Theme.root(style) .. "/scenes/" .. style .. "/p_pages.png", math.min(w, h)
        local function piece(i, px) return rgba(assert(require("ms_art").cut(sheet, i * PIECE, (n - 1) * PIECE, PIECE, PIECE, px, px), "no picture")) end
        if all_over then
            local px = math.floor(short / math.floor(3 / size + 0.5))
            local bb = piece(2, px)
            for y = 0, h - 1, px do for x = 0, w - 1, px do press(out, bb, x, y, strength, dark) end end
            bb:free()
        else
            local px = math.floor(short * 0.48 * size)
            local a, b = piece(0, px), piece(1, px)
            press(out, a, w - px, 0, strength, dark)
            press(out, b, 0, h - foot - px, strength, dark)
            a:free(); b:free()
        end
    end
    if foot > 0 then out:paintRect(0, h - foot, w, foot, BB.COLOR_WHITE) end
    -- from where to where there is ink, so that the empty part of a page costs nothing
    local ffi = require("ffi")
    local rows = ffi.new("int32_t[?]", h * 2)
    local data, stride = bytes(out)
    local step = kind == BB.TYPE_BB8 and 1 or 4
    for y = 0, h - 1 do
        local row, from, to = data + y * stride, -1, -1
        for x = 0, w - 1 do
            local p = row + x * step
            if p[0] < 255 or step == 4 and (p[1] < 255 or p[2] < 255) then
                if from < 0 then from = x end
                to = x
            end
        end
        rows[y * 2], rows[y * 2 + 1] = from, to
    end
    layer = { key = key, bb = out, rows = rows }
    return layer
end
local function blend(page, lay)
    local w, h = page:getWidth(), page:getHeight()
    local p, ps = bytes(page)
    local l, ls = bytes(lay.bb)
    local n = page:getType() == require("ffi/blitbuffer").TYPE_BB8 and 1 or 4
    local rows, shift = lay.rows, require("bit").rshift
    for y = 0, h - 1 do
        local from, to = rows[y * 2], rows[y * 2 + 1]
        if from >= 0 then
            local a, b = p + y * ps, l + y * ls
            if n == 1 then
                for x = from, to do a[x] = shift((a[x] * b[x] + 127) * 257, 16) end
            else
                for i = from * 4, to * 4, 4 do
                    a[i] = shift((a[i] * b[i] + 127) * 257, 16)
                    a[i + 1] = shift((a[i + 1] * b[i + 1] + 127) * 257, 16)
                    a[i + 2] = shift((a[i + 2] * b[i + 2] + 127) * 257, 16)
                end
            end
        end
    end
end
-- Stands in for one of the reader's own ways to draw a page.
local function under(draw)
    return function(view, bb, x, y)
        if not Back.choice() or Back.failed == Store.get("page_back") then return draw(view, bb, x, y) end
        local ok, err = pcall(function()
            local BB = require("ffi/blitbuffer")
            local kind = view.document.render_color and bb:getType() ~= BB.TYPE_BB8 and BB.TYPE_BBRGB32 or BB.TYPE_BB8
            local w, h = bb:getWidth(), bb:getHeight()
            local lay = build(w, h, kind)
            if aside and (aside:getWidth() ~= w or aside:getHeight() ~= h or aside:getType() ~= kind) then aside:free(); aside = nil end
            aside = aside or BB.new(w, h, kind)
            aside:fill(BB.COLOR_WHITE)
            draw(view, aside, x, y)
            -- a cover or a map keeps its page to itself
            local _, share = 0, 0
            if view.document.getDrawnImagesStatistics then _, share = view.document:getDrawnImagesStatistics() end
            if (share or 0) < 0.25 then blend(aside, lay) end
            bb:blitFrom(aside, 0, 0, 0, 0, w, h)
        end)
        if ok then return end
        logger.warn("MoodyShelf: picture behind a page:", err)
        Back.failed = Store.get("page_back")
        Back.free()
        return draw(view, bb, x, y)
    end
end

local Page = {}
function Page:paintTo(bb, x, y)
    if not P.on() and not P.topOn() then return end
    local ui, view = self.ui, self.view
    if not ui or not ui.document or view.footer_visible and P.on() then return end -- KOReader's own status bar was called back
    local ok, err = pcall(function()
        local Canvas = require("ms_canvas")
        local w, h = bb:getWidth(), bb:getHeight()
        local style, f = P.style(), facts(ui)
        local look, clear = lettering()
        local c = Canvas.new(bb, look)
        local color = ink(INK[style] or "#222222")
        local m = S(20)
        local loose = view.view_mode == "scroll" -- the text runs on underneath
        if P.on() then
            local _, room = P.room()
            local top = y + h - room
            if loose then c:rect(x, top - S(2), w, room + S(2), "#FFFFFF") end
            P.drawBar(c, style, x + m, top + S(2), w - 2 * m, barH(), f.q, f.page)
            if wordsH() > 0 then
                local ty = top + S(2) + barH() + S(1)
                local left, right = say("page_left", ui, f), say("page_right", ui, f)
                if left then c:text(left, x + m, ty, { size = 12, bold = clear.bold, color = color, w = (w - 2 * m) * (right and 0.6 or 1) }) end
                if right then c:text(right, x + m, ty, { size = 12, bold = clear.bold, color = color, align = "right", w = w - 2 * m }) end
            end
        end
        if P.topOn() then
            color = ink(INK[Store.theme().style] or "#222222") -- the bar can be another theme's; this line never is
            if loose then c:rect(x, y, w, S(28), "#FFFFFF") end
            local ty = y + S(7)
            local left, mid, right = say("top_left", ui, f), say("top_middle", ui, f), say("top_right", ui, f)
            local side = (w - 2 * m) * (mid and 0.27 or 0.48)
            if left then c:text(left, x + m, ty, { size = 12, bold = clear.bold, color = color, w = side }) end
            if right then c:text(right, x + w - m - side, ty, { size = 12, bold = clear.bold, color = color, align = "right", w = side }) end
            if mid then
                local most = (left or right) and (w - 2 * m) * 0.4 or (w - 2 * m) * 0.72
                local size = clear.size or 13
                local tw, th = c:measure(mid, size, { title = true, bold = clear.bold })
                tw = math.min(tw, most)
                c:text(mid, x + (w - tw) / 2, ty - S(1), { size = size, title = true, bold = clear.bold, color = color, w = tw + 2 })
                for _, s in ipairs({ -1, 1 }) do c:emblem(x + w / 2 + s * (tw / 2 + S(12)), ty + th / 2 - S(1), S(5), { color = color, detail = "#FFFFFF" }) end
            end
        end
    end)
    if not ok and not self.told then self.told = true; logger.warn("MoodyShelf: page of a book:", err) end
end

-- ---- in a book
function P.fits(ui) return ui ~= nil and ui.rolling ~= nil and ui.document ~= nil and ui.typeset ~= nil end
function P.attach(ui)
    if not P.fits(ui) or not ui.view or not ui.view.registerViewModule then return end
    local doc = ui.document
    local set = doc.setPageMargins
    if type(set) == "function" then
        doc.setPageMargins = function(this, left, top, right, bottom)
            local rt, rb = P.room()
            P.given = rt .. "|" .. rb
            return set(this, left, math.max(top, rt), right, math.max(bottom, rb))
        end
    end
    local view = ui.view
    if view.drawPageView then view.drawPageView = under(view.drawPageView) end
    if view.drawScrollView then view.drawScrollView = under(view.drawScrollView) end
    -- KOReader decides about color after everything has been drawn, so this comes after that.
    local paint = view.paintTo
    if paint then
        view.paintTo = function(this, ...)
            paint(this, ...)
            local back = Back.choice()
            if this.dialog and (P.on() and not this.footer_visible and colorful(P.style()) or back and colorful(back)) then this.dialog.dithered = true end
        end
    end
    ui.view:registerViewModule("moodyshelf_page", setmetatable({}, { __index = Page }))
end
-- KOReader's status bar makes way. A tap at the bottom brings it back, and one more hides it again.
function P.quiet(ui)
    local footer = ui and ui.view and ui.view.footer
    if P.fits(ui) and P.on() and footer and footer.applyFooterMode and footer.mode_list and ui.view.footer_visible then footer:applyFooterMode(footer.mode_list.off) end
end
-- After a change in the settings, with a book open.
function P.apply(ui, was_on)
    P.free()
    Back.failed = nil
    if not P.fits(ui) then return end
    local ok, err = pcall(function()
        local footer = ui.view.footer
        if P.on() then P.quiet(ui)
        elseif was_on and footer and footer.applyFooterMode then footer:applyFooterMode(G_reader_settings:readSetting("reader_footer_mode")) end
        -- KOReader lays the whole book out again for this, and opens it anew a little later: only when the room really changed
        local rt, rb = P.room()
        if P.given ~= rt .. "|" .. rb and ui.typeset.unscaled_margins then ui:handleEvent(require("ui/event"):new("SetPageMargins", ui.typeset.unscaled_margins)) end
    end)
    if not ok then logger.warn("MoodyShelf: page of a book:", err) end
    require("ui/uimanager"):setDirty(ui.dialog or "all", "partial")
end

return Bar
