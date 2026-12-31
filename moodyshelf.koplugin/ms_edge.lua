--[[ Swipes along the screen's edges while a menu is open.
KOReader's gestures only work on its main screens; in menus the same swipe closes
them. Here the right edge refreshes the screen, and an edge that was given to the
light in KOReader's gesture settings keeps doing that. ]]
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Store = require("ms_store")

local Edge = {}
local LIGHT = { "increase_frontlight", "decrease_frontlight", "increase_frontlight_warmth", "decrease_frontlight_warmth", "toggle_frontlight", "night_mode" }

function Edge.refresh() UIManager:setDirty("all", "full") end

local function screenBelow()
    local RUI, FM = package.loaded["apps/reader/readerui"], package.loaded["apps/filemanager/filemanager"]
    local ui = type(RUI) == "table" and RUI.instance or type(FM) == "table" and FM.instance
    return ui or nil
end
local function gestures() local ui = screenBelow() return ui and ui.gestures end
-- KOReader sends what a gesture does to the window on top, and its own screens only listen
-- when they are that window. Here they are told directly while fn runs.
function Edge.route(ui, fn)
    local real, own = UIManager.sendEvent, rawget(UIManager, "sendEvent")
    local top = UIManager:getTopmostVisibleWidget()
    UIManager.sendEvent = function(this, event)
        -- something that opened meanwhile comes first, as usual
        if ui and this:getTopmostVisibleWidget() == top and ui:handleEvent(event) then return true end
        return real(this, event)
    end
    local ok, res = pcall(fn)
    UIManager.sendEvent = own
    if not ok then logger.warn("MoodyShelf: gesture:", res) end
    return ok, res
end

-- What the reader chose for this swipe: "refresh", an action list for the light, or nil.
local function chosen(name)
    local g = gestures()
    if type(g) ~= "table" then return end
    local data = type(g.data) == "table" and g.data or {}
    local light
    for _, set in ipairs({ g.gestures or {}, data.gesture_fm or {}, data.gesture_reader or {} }) do
        local actions = set[name]
        if type(actions) == "table" then
            if actions.full_refresh then return "refresh" end
            for _, k in ipairs(LIGHT) do if actions[k] ~= nil then light = light or actions end end
        end
    end
    return light
end

-- Returns true when the swipe was one of these and has been dealt with.
function Edge.handle(ges)
    if not ges or ges.ges ~= "swipe" or not ges.pos or not Store.get("edge_swipe", true) then return false end
    local dir = ges.direction == "south" and "down" or ges.direction == "north" and "up"
    if not dir then return false end
    local w = Screen:getWidth()
    local side = ges.pos.x >= w * 7 / 8 and "right" or ges.pos.x < w / 8 and "left"
    if not side then return false end
    local action = chosen("one_finger_swipe_" .. side .. "_edge_" .. dir)
    if type(action) == "table" then
        Edge.route(screenBelow(), function() require("dispatcher"):execute(action, { gesture = ges }) end)
        return true
    end
    if action == "refresh" or side == "right" then Edge.refresh() return true end
    return false
end

local function wrap(class, applies)
    local base = class.handleEvent
    class.handleEvent = function(self, event)
        if event.handler == "onGesture" and event.args and applies(self, event.args[1]) and Edge.handle(event.args[1]) then return true end
        return base(self, event)
    end
end
Edge.wrap = wrap

local installed
function Edge.install()
    if installed then return end
    installed = true
    -- the swipe that pulls the menu down arrives here too: leave that one alone
    wrap(require("ui/widget/touchmenu"), function(_, ges) return ges and ges.pos and not (ges.direction == "south" and ges.pos.y < Screen:getHeight() / 8) end)
    -- lists that have a close button; the library itself already has KOReader's gestures
    wrap(require("ui/widget/menu"), function(self) return not self.no_title end)
    wrap(require("ui/widget/sortwidget"), function() return true end)
end

return Edge
