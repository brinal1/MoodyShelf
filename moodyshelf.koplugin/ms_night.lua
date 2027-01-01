--[[ Night mode for the books only. KOReader turns the colors of the whole screen around at
night. When the reader wants MoodyShelf to stay light, our windows are turned around once
more as they are painted, so the two cancel out. What a window keeps for itself (its drawn
page, what was behind it) is always in the usual colors. ]]
local Screen = require("device").screen
local Store = require("ms_store")

local Night = {}

function Night.wanted() return Store.get("night_books_only", false) end
local function inBook()
    local m = package.loaded["apps/reader/readerui"]
    if type(m) ~= "table" or not m.instance then return false end
    local D = package.loaded["ms_screen"]
    return not (type(D) == "table" and D.instance) -- MoodyShelf can lie on top of an open book
end
-- Is this the time to turn our colors back? In a book, what opens over the page goes with the page.
function Night.light() return Screen.night_mode == true and Night.wanted() and not inBook() end

local function turn(bb, d, x, y)
    bb:invertRect(math.floor(x or d.x), math.floor(y or d.y), math.ceil(d.w), math.ceil(d.h))
end
-- For a window that fills its own dimen and keeps or shows some of what is behind it.
function Night.wrap(w)
    local paint = w.paintTo
    w.paintTo = function(self, bb, x, y)
        if not Night.light() then return paint(self, bb, x, y) end
        turn(bb, self.dimen)
        local ok, err = xpcall(paint, debug.traceback, self, bb, x, y)
        turn(bb, self.dimen) -- always: the page behind must not stay turned around
        if not ok then error(err, 0) end
    end
    return w
end
-- For a page that covers everything in its place.
function Night.after(bb, d, x, y) if Night.light() then turn(bb, d, x, y) end end

return Night
