--[[ Gives KOReader's own menu and dialogs the theme's menu colors.
They are drawn black on white, so the finished picture is recolored: white becomes
the menu color, black the menu text color, and the grays fall in between. ]]
local BB = require("ffi/blitbuffer")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Store = require("ms_store")
local Theme = require("ms_theme")

local Tint = { live = setmetatable({}, { __mode = "k" }) }

local function possible() return Screen:isColorEnabled() and type(Screen.bb.multiplyRectRGB) == "function" end
local function colors()
    local t = Store.theme()
    local bg, ink = Theme.resolve(t, "menu"), Theme.resolve(t, "menu_text")
    if bg == "#FFFFFF" and ink == "#000000" then return end
    return bg, ink
end
local function dark(bg, ink) return Theme.lum(bg) < Theme.lum(ink) end

local function recolor(bb, x, y, w, h)
    local bg, ink = colors()
    if not bg or w <= 0 or h <= 0 then return end
    local lo, hi = { Theme.rgb(ink) }, { Theme.rgb(bg) }
    if dark(bg, ink) then
        bb:invertRect(x, y, w, h)
        lo, hi = hi, lo
    end
    local mul, scr = {}, {}
    for i = 1, 3 do
        local l, u = math.min(lo[i], hi[i]), hi[i]
        mul[i] = l >= 255 and 0 or math.floor(255 * (u - l) / (255 - l) + 0.5)
        scr[i] = 255 - l
    end
    bb:multiplyRectRGB(x, y, w, h, BB.ColorRGB24(mul[1], mul[2], mul[3]))
    bb:invertRect(x, y, w, h)
    bb:multiplyRectRGB(x, y, w, h, BB.ColorRGB24(scr[1], scr[2], scr[3]))
    bb:invertRect(x, y, w, h)
end
Tint.recolor = recolor

local function whole(d) return math.floor(d.x), math.floor(d.y), math.floor(d.w), math.floor(d.h) end

-- On a dark menu Simple UI's colored buttons would come out in odd hues: let it use grays there.
local plain = 0
local function quietly(fn, ...)
    local Accent = package.loaded["infra/sui_accent"]
    local bg, ink = colors()
    if type(Accent) ~= "table" or not Accent.isSupported or not bg or not dark(bg, ink) then return fn(...) end
    local real = Accent.isSupported
    plain = plain + 1
    Accent.isSupported = function() return false end
    local ok, err = xpcall(fn, debug.traceback, ...)
    Accent.isSupported = real
    plain = plain - 1
    if not ok then error(err, 0) end
end

local installed
function Tint.install()
    if installed then return end
    installed = true
    local TouchMenu = require("ui/widget/touchmenu")
    local function on() return Store.get("menu_match", true) and possible() end
    local paint = TouchMenu.paintTo
    TouchMenu.paintTo = function(self, bb, x, y)
        if not on() then return paint(self, bb, x, y) end
        quietly(paint, self, bb, x, y)
        local d = self.menu_frame and self.menu_frame.dimen
        if not d then return end
        local ok, err = pcall(recolor, bb, whole(d))
        if not ok then logger.warn("MoodyShelf: menu colors:", err) end
        Tint.live[self.show_parent or self] = d
    end
    local update = TouchMenu.updateItems
    TouchMenu.updateItems = function(self, ...)
        if not on() then return update(self, ...) end
        return quietly(update, self, ...)
    end
    -- Buttons redraw themselves on their own when pressed.
    local repaint = UIManager.widgetRepaint
    UIManager.widgetRepaint = function(this, widget, x, y)
        repaint(this, widget, x, y)
        if not widget or not widget.background or not next(Tint.live) then return end
        local d = Tint.live[this:getTopmostVisibleWidget()]
        if not d or not (x and y) or x < d.x or y < d.y or y >= d.y + d.h then return end
        local sz = widget:getSize()
        pcall(recolor, Screen.bb, math.floor(x), math.floor(y), sz.w, sz.h)
    end
end

local function frameOf(w, depth)
    if type(w) ~= "table" or depth > 7 then return end
    if w.background and w.bordersize and w.paintTo and w[1] then return w end
    for i = 1, #w do
        local f = frameOf(w[i], depth + 1)
        if f then return f end
    end
end
-- A dialog of ours. Its rounded corners keep what is behind them.
-- find(w) names the frame, and wanted() can skip it, when it isn't one of ours.
function Tint.dress(w, find, wanted)
    if not possible() then return w end
    local paint = w.paintTo
    w.paintTo = function(self, bb, x, y)
        if wanted and not wanted() then
            Tint.live[self] = nil
            return paint(self, bb, x, y)
        end
        local behind = bb:copy()
        paint(self, bb, x, y)
        local ok, err = pcall(function()
            local f = find and find(self) or frameOf(self, 0)
            if not f or not f.dimen then return end
            local fx, fy, fw, fh = whole(f.dimen)
            local size = f:getSize() -- what was drawn can be a border wider
            fw, fh = math.max(fw, size.w), math.max(fh, size.h)
            recolor(bb, fx, fy, fw, fh)
            local r = f.radius or 0
            for i = 0, r - 1 do
                local d = r - i
                local cut = math.floor(r - math.sqrt(math.max(0, r * r - d * d)))
                cut = cut - 1 -- stay clear of the border itself
                if cut > 0 then
                    for _, yy in ipairs({ fy + i, fy + fh - 1 - i }) do
                        bb:blitFrom(behind, fx, yy, fx, yy, cut, 1)
                        bb:blitFrom(behind, fx + fw - cut, yy, fx + fw - cut, yy, cut, 1)
                    end
                end
            end
            Tint.live[self] = f.dimen
        end)
        behind:free()
        if not ok then logger.warn("MoodyShelf: dialog colors:", err) end
    end
    return w
end

-- Simple UI's settings windows. They hold pictures and color samples, which a
-- dark menu would turn into negatives, so those themes leave them as they are.
function Tint.simpleUI()
    local ok, Window = pcall(require, "engines/sui_window")
    if not ok or type(Window) ~= "table" or not Window.show or Window._moodyshelf then return end
    Window._moodyshelf = true
    local open = Window.show
    Window.show = function(self, ...)
        local res = open(self, ...)
        if self._wrapper then
            require("ms_edge").wrap(self._wrapper, function() return true end)
            Tint.dress(self._wrapper, function() return self._modal_frame end, function()
                local bg, ink = colors()
                return bg and not dark(bg, ink) and Store.get("menu_match", true)
            end)
        end
        return res
    end
end

return Tint
