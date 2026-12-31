--[[ Offers MoodyShelf cards to Simple UI's home screen, when Simple UI is installed. ]]
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local logger = require("logger")
local Canvas = require("ms_canvas")
local Data = require("ms_data")
local Store = require("ms_store")
local Theme = require("ms_theme")
local UIManager = require("ui/uimanager")
local W = require("ms_widgets")

local Bridge = {}
local OFFERED = { "week_rewards", "rewards", "badges", "month_stats", "calendar", "day_goal", "today_time", "today_pages", "profile", "month_goals", "year_goal", "genres", "authors", "moods", "next_read", "tbr", "favorites", "shelf", "quotes", "critter" }

local Card = InputContainer:extend{ id = nil, width = nil, show = nil }
function Card:init()
    Data.ensure()
    local probe = Canvas.new(nil, Store.theme())
    self.dimen = Geom:new{ x = 0, y = 0, w = self.width, h = math.ceil(W[self.id].height(probe, self.width)) }
    self.ges_events = { TapCard = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end
function Card:getSize() return self.dimen end
function Card:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local c = Canvas.new(bb, Store.theme())
    self.canvas = c
    c.app = {}
    if self.id == "quotes" or self.id == "critter" then -- these answer by themselves
        local UI = require("ms_ui")
        local FM = package.loaded["apps/filemanager/filemanager"]
        c.app = UI.standin(type(FM) == "table" and FM.instance or nil)
        c.app.refresh = function() UIManager:setDirty("all", "ui") end
    end
    W[self.id].draw(c, x, y, self.dimen.w, self.dimen.h)
end
function Card:onTapCard(_, ges)
    local f = (self.id == "quotes" or self.id == "critter") and self.canvas and ges and ges.pos and self.canvas:hit(ges.pos.x, ges.pos.y, "tap")
    if f then f() else self.show() end
    return true
end

-- ---------------------------------------------------------------- Simple UI wears the style
-- Uses only settings Simple UI offers itself. Its own values are kept the first
-- time and put back when this is turned off.
local BARS = { "statusbar", "navbar", "pagination", "titlebar", "module", "cover_strip" }
local KEYS = { "simpleui_style_accent", "simpleui_style_secondary", "simpleui_style_wallpaper", "simpleui_style_wallpaper_enabled",
    "simpleui_style_wallpaper_stretch", "simpleui_style_wallpaper_opacity", "simpleui_style_wallpaper_darken",
    "simpleui_library_backdrop", "simpleui_home_backdrop", "simpleui_ui_font_enabled", "simpleui_ui_font_name" }
for _, b in ipairs(BARS) do
    KEYS[#KEYS + 1] = "simpleui_" .. b .. "_tone"
    KEYS[#KEYS + 1] = "simpleui_" .. b .. "_backdrop"
end

local function suiStore()
    local ok, s = pcall(require, "infra/sui_store")
    if ok and type(s) == "table" and s.set and s.get and s.del then return s end
end
function Bridge.available() return package.loaded["infra/sui_core"] ~= nil and suiStore() ~= nil end

-- Simple UI looks fonts up by family name, and reads the list of families only
-- once, so all of ours are made known together.
local fonts_known
local function knowFonts(cre)
    if fonts_known then return end
    fonts_known = true
    local FontList = require("fontlist")
    FontList:getFontList()
    if not FontList.fontinfo[Theme.dir .. "/fonts/Delius-Regular.ttf"] then
        FontList:_readList(Theme.dir .. "/fonts", {})
        table.sort(FontList.fontlist)
    end
    local have = {}
    for _, name in ipairs(cre.getFontFaces()) do have[cre.getFontFaceFilenameAndFaceIndex(name) or ""] = true end
    local added
    for file, f in pairs(Theme.FONTS) do
        local path = Theme.dir .. "/fonts/" .. file
        if not have[path] then
            cre.registerFont(path)
            if type(f.bold) == "string" then cre.registerFont(Theme.dir .. "/fonts/" .. f.bold) end
            added = true
        end
    end
    if added and cre.regularizeRegisteredFontsWeights then cre.regularizeRegisteredFontsWeights(false) end
end
local function family(path)
    local cre = require("document/credocument"):engineInit()
    knowFonts(cre)
    for _, name in ipairs(cre.getFontFaces()) do
        if cre.getFontFaceFilenameAndFaceIndex(name) == path then return name end
    end
end
-- Simple UI asks for a family's upright letters; a family that only has slanted ones gives way to another.
local UPRIGHT = { ["CormorantGaramond-SemiBoldItalic.ttf"] = "Elsie-Regular.ttf" }
function Bridge.fontPath(t)
    local path = Theme.fontFor(t, false)
    local other = path and UPRIGHT[path:match("[^/]*$")]
    return other and Theme.dir .. "/fonts/" .. other or path
end
-- Before Simple UI starts, so that it finds the font it was given.
function Bridge.prepareFont()
    if not Store.get("sui_match", true) or not suiStore() then return end
    local ok, err = pcall(function() knowFonts(require("document/credocument"):engineInit()) end)
    if not ok then logger.warn("MoodyShelf: fonts for Simple UI:", err) end
end

local function put(s, key, value) if value == nil then s:del(key) else s:set(key, value) end end
local function repaint()
    local ok, Wall = pcall(require, "features/sui_wallpaper")
    if ok and Wall.freeCache then pcall(Wall.freeCache) end
    local Engine = package.loaded["engines/sui_screen_engine"]
    if type(Engine) == "table" and Engine.rebuildAllLayouts then pcall(Engine.rebuildAllLayouts) end
    -- recolor the status and navigation bars too
    local FM = package.loaded["apps/filemanager/filemanager"]
    local fm = FM and FM.instance
    local plugin = fm and fm._simpleui_plugin
    if plugin and plugin._rewrapAllWidgets then
        local fine, err = pcall(plugin._rewrapAllWidgets, plugin)
        if not fine then logger.warn("MoodyShelf: Simple UI bars:", err) end
    end
end

local function signature(t)
    local font = Bridge.fontPath(t)
    return table.concat({ t.accent, t.card, t.bg, Theme.wallpaperPath(t) or "none", t.wallpaper_fade, font or "ui", "1" }, "|")
end

function Bridge.sync()
    if not Store.get("sui_match", true) or not Bridge.available() then return false end
    local s, t = suiStore(), Store.theme()
    local backup = Store.get("sui_backup")
    local first = not backup
    if first then
        backup = {}
        for _, k in ipairs(KEYS) do
            local v = s:get(k)
            backup[k] = v == nil and "\0unset" or v
        end
        Store.set("sui_backup", backup)
    end
    local function original(k) local v = backup[k]; if v == "\0unset" then return nil end return v end

    s:set("simpleui_style_accent", t.accent)
    s:set("simpleui_style_secondary", t.card)
    for _, b in ipairs(BARS) do -- text on these follows the fill, so dark cards get light text
        s:set("simpleui_" .. b .. "_tone", "secondary")
        s:set("simpleui_" .. b .. "_backdrop", 100)
    end
    local wall = Theme.wallpaperPath(t)
    if wall then
        s:set("simpleui_style_wallpaper", wall)
        s:set("simpleui_style_wallpaper_enabled", true)
        s:set("simpleui_style_wallpaper_stretch", t.wallpaper == nil)
        s:set("simpleui_home_backdrop", 0)
        -- the file list always has black text: keep it readable
        s:set("simpleui_library_backdrop", Theme.lum(t.bg) > 128 and 70 or 88)
        s:set("simpleui_style_wallpaper_opacity", Theme.lum(t.bg) > 128 and t.wallpaper_fade or 0)
        s:set("simpleui_style_wallpaper_darken", Theme.lum(t.bg) > 128 and 0 or t.wallpaper_fade)
    else
        s:set("simpleui_style_wallpaper_enabled", false)
    end
    local path = Bridge.fontPath(t)
    local name
    if path then
        local ok, res = pcall(family, path)
        name = ok and res or nil
        if not ok then logger.warn("MoodyShelf: font for Simple UI:", res) end
    end
    if name then
        s:set("simpleui_ui_font_name", name)
        s:set("simpleui_ui_font_enabled", true)
        local ok, Style = pcall(require, "features/sui_style")
        if ok and Style.applyUIFont then pcall(Style.applyUIFont) end
        -- Simple UI switches off a font it can't find yet; keep it for the next start
        s:set("simpleui_ui_font_name", name)
        s:set("simpleui_ui_font_enabled", true)
    else
        put(s, "simpleui_ui_font_name", original("simpleui_ui_font_name"))
        put(s, "simpleui_ui_font_enabled", original("simpleui_ui_font_enabled"))
    end
    Store.set("sui_signature", signature(t))
    repaint()
    return true, first
end

function Bridge.restore()
    local s, backup = suiStore(), Store.get("sui_backup")
    if not s or not backup then return end
    for _, k in ipairs(KEYS) do
        local v = backup[k]
        if v == "\0unset" then v = nil end
        put(s, k, v)
    end
    Store.set("sui_backup", nil)
    Store.set("sui_signature", nil)
    repaint()
end

-- Only when the style has changed, so later tweaks made in Simple UI are left alone.
function Bridge.needed()
    return Store.get("sui_match", true) and Bridge.available() and Store.get("sui_signature") ~= signature(Store.theme())
end
function Bridge.syncIfNeeded()
    if not Bridge.needed() then return false end
    return Bridge.sync()
end

function Bridge.register(show)
    local ok, Registry = pcall(require, "modules/moduleregistry")
    if not ok or type(Registry) ~= "table" or not Registry.register then return false end
    local fine_home, err_home = pcall(function() Registry.register(require("ms_home").module()) end)
    if not fine_home then logger.warn("MoodyShelf: Simple UI home:", err_home) end
    for _, id in ipairs(OFFERED) do
        local m = { id = "moodyshelf_" .. id, name = "MoodyShelf: " .. Store.widgetName(id), category = "extras",
            enabled_key = "moodyshelf_" .. id .. "_enabled", default_on = false, is_book_mod = true, has_covers = true }
        function m.build(w)
            local built, card = pcall(Card.new, Card, { id = id, width = w, show = show })
            if built then return card end
            logger.warn("MoodyShelf: card failed:", card)
        end
        function m.getHeight(ctx)
            local w = ctx and ctx.col_w or require("device").screen:getWidth() * 0.9
            local fine, h = pcall(function() Data.ensure(); return math.ceil(W[id].height(Canvas.new(nil, Store.theme()), w)) end)
            return fine and h or 0
        end
        local fine, err = pcall(Registry.register, m)
        if not fine then logger.warn("MoodyShelf: Simple UI:", err); return false end
    end
    return true
end
return Bridge
