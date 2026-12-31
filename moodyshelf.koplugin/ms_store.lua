local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local json = require("json")
local lfs = require("libs/libkoreader-lfs")
local ffiUtil = require("ffi/util")
local util = require("util")
local Theme = require("ms_theme")

local Store = {}

Store.WIDGETS = {
    { id = "clock", name = "Date and time" },
    { id = "current", name = "Current read" },
    { id = "today_time", name = "Time read today" },
    { id = "today_pages", name = "Pages read today" },
    { id = "day_goal", name = "Today's goal bar" },
    { id = "next_read", name = "Next read" },
    { id = "week_rewards", name = "This week's rewards" },
    { id = "rewards", name = "Rewards table" },
    { id = "badges", name = "Badges" },
    { id = "month_stats", name = "Month at a glance" },
    { id = "calendar", name = "Reading calendar" },
    { id = "month_books", name = "Books this month" },
    { id = "year_link", name = "Button: your year in books" },
    { id = "profile", name = "Reader profile" },
    { id = "month_goals", name = "Monthly goals" },
    { id = "year_goal", name = "Yearly goal" },
    { id = "streak", name = "Reading streak" },
    { id = "totals", name = "Reading totals" },
    { id = "genres", name = "Most-read genres" },
    { id = "authors", name = "Most-read authors" },
    { id = "moods", name = "Reading style" },
    { id = "reading", name = "Reading now" },
    { id = "tbr", name = "To be read" },
    { id = "favorites", name = "Favorites" },
    { id = "dnf", name = "Did not finish" },
    { id = "shelf", name = "Mini bookshelf" },
    { id = "week", name = "Minutes this week" },
    { id = "quotes", name = "Quotes" },
    { id = "critter", name = "Moody Friends" },
    { id = "plant", name = "Plant" },
}
Store.TABS = { { "home", "Home" }, { "today", "Today" }, { "month", "Month" }, { "about", "About you" }, { "shelf", "Bookshelf" } }
local HALF = { today_time = true, today_pages = true, month_goals = true, year_goal = true, streak = true, totals = true, authors = true, moods = true, week = true }
-- The next read is small everywhere but on Home, where it has a place of its own.
local function usualSize(tab, id) return (HALF[id] or id == "next_read" and tab ~= "home") and "half" or "full" end
-- Any card can go on any of these tabs; these are the starting points.
local DEFAULT_LAYOUT = {
    home = { "clock", "current", "today_time", "today_pages", "day_goal", "next_read" },
    today = { "week_rewards", "rewards", "badges", "streak", "week" },
    month = { "month_stats", "calendar", "month_books", "year_link" },
    about = { "profile", "month_goals", "streak", "genres", "authors", "moods", "favorites", "tbr", "week", "year_goal" },
}

function Store.init()
    if Store.s then return Store end
    local dir = DataStorage:getFullDataDir() .. "/moodyshelf"
    if lfs.attributes(dir, "mode") ~= "directory" then lfs.mkdir(dir) end
    if lfs.attributes(dir .. "/themes", "mode") ~= "directory" then lfs.mkdir(dir .. "/themes") end
    if lfs.attributes(dir .. "/decorations", "mode") ~= "directory" then lfs.mkdir(dir .. "/decorations") end
    Store.dir = dir
    Store.s = LuaSettings:open(dir .. "/settings.lua")
    Store.books = LuaSettings:open(dir .. "/books.lua")   -- what the reader set by hand
    Store.imports = LuaSettings:open(dir .. "/imported.lua")
    -- counts changes, so that a page already drawn can be shown again as long as nothing did
    Store.changes = 0
    for _, s in ipairs({ Store.s, Store.books }) do
        for _, name in ipairs({ "saveSetting", "delSetting" }) do
            local original = s[name]
            s[name] = function(self, key, ...)
                if not (type(key) == "string" and key:match("^sui_")) then Store.changes = Store.changes + 1 end
                return original(self, key, ...)
            end
        end
    end
    -- 0.1 had a single page of cards, which is now "About you"
    local old = Store.s:readSetting("layout")
    if old then Store.s:saveSetting("layout_about", old); Store.s:delSetting("layout"); Store.s:flush() end
    return Store
end

function Store.get(key, default)
    local v = Store.s:readSetting(key)
    if v == nil then return default end
    return v
end
function Store.set(key, value) Store.s:saveSetting(key, value); Store.s:flush() end

-- ---- per-book choices
function Store.book(key) return Store.books:readSetting("books", {})[key] or {} end
function Store.setBook(key, field, value)
    local all = Store.books:readSetting("books", {})
    all[key] = all[key] or {}
    all[key][field] = value
    if not next(all[key]) then all[key] = nil end
    Store.books:saveSetting("books", all)
    Store.books:flush()
end

-- ---- layout of a tab: { {id=, on=, size=}, ... }
function Store.layout(tab)
    local l = Store.s:readSetting("layout_" .. tab)
    if not l then
        l = {}
        for _, id in ipairs(DEFAULT_LAYOUT[tab]) do l[#l + 1] = { id = id, on = true, size = usualSize(tab, id) } end
    end
    -- pick up cards added by a newer version, drop unknown ones
    local known, seen, out = {}, {}, {}
    for _, w in ipairs(Store.WIDGETS) do known[w.id] = true end
    for _, w in ipairs(l) do if known[w.id] and not seen[w.id] then seen[w.id] = true; out[#out + 1] = w end end
    for _, w in ipairs(Store.WIDGETS) do
        if not seen[w.id] then out[#out + 1] = { id = w.id, on = w.id == "year_link" and tab == "month", -- new in 0.9.4
            size = usualSize(tab, w.id) } end
    end
    for _, w in ipairs(out) do if w.id == "next_read" and not w.on then w.size = usualSize(tab, w.id) end end
    return out
end
-- True while a tab still has its usual widgets in their usual order and size, even if some are off.
function Store.usual(tab)
    local l = Store.s:readSetting("layout_" .. tab)
    if not l then return true end
    local at, i = {}, 0
    for n, id in ipairs(DEFAULT_LAYOUT[tab]) do at[id] = n end
    for _, w in ipairs(l) do
        if w.on then
            if not at[w.id] or at[w.id] < i or w.size ~= (usualSize(tab, w.id)) then return false end
            i = at[w.id]
        end
    end
    return true
end
function Store.setLayout(tab, l) Store.set("layout_" .. tab, l) end
function Store.widgetName(id) for _, w in ipairs(Store.WIDGETS) do if w.id == id then return w.name end end end

-- ---- themes
function Store.theme()
    local t = Store.s:readSetting("theme")
    local Packs = require("ms_packs")
    local away = t and Packs.LIST[t.style]
    if away and not Packs.has(t.style) then -- a download that isn't here: one like it, until it is
        local o = Theme.copy(Theme.byStyle(away.like))
        o.font_scale = t.font_scale
        return Theme.sanitize(o)
    end
    return Theme.sanitize(t or Theme.byStyle("rose"))
end
-- The style that was chosen but isn't on this device.
function Store.awayStyle()
    local t = Store.s:readSetting("theme")
    local Packs = require("ms_packs")
    return t and Packs.LIST[t.style] and not Packs.has(t.style) and t.style or nil
end
function Store.setTheme(t)
    Store.set("theme", Theme.sanitize(t))
    if Store.on_theme then Store.on_theme() end
end
-- A style brings its own fonts and wallpaper; only the text size stays.
function Store.applyStyle(b)
    local t = Theme.copy(b)
    t.font_scale = Store.theme().font_scale
    Store.setTheme(t)
end
function Store.setThemeField(k, v)
    local t = Store.theme()
    t[k] = v
    Store.setTheme(t)
end

local function safeName(name) return (name:gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- A shared theme is a folder: theme.json plus its wallpaper and fonts.
function Store.savedThemes()
    local out = {}
    local root = Store.dir .. "/themes"
    for name in lfs.dir(root) do
        local folder = root .. "/" .. name
        if name:sub(1, 1) ~= "." and lfs.attributes(folder, "mode") == "directory" then
            local f = io.open(folder .. "/theme.json", "r")
            if f then
                local ok, t = pcall(json.decode, f:read("*a"))
                f:close()
                if ok and type(t) == "table" then
                    t = Theme.sanitize(t)
                    for _, k in ipairs({ "wallpaper", "font", "title_font" }) do
                        if t[k] and t[k] ~= "ui" and t[k] ~= "none" and not t[k]:find("^bundled:") then
                            local path = folder .. "/" .. t[k]:gsub(".*/", "")
                            t[k] = lfs.attributes(path, "mode") == "file" and path or (k ~= "wallpaper" and not t[k]:find("^/") and t[k]) or nil
                        end
                    end
                    out[#out + 1] = { theme = t, folder = folder }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.theme.name < b.theme.name end)
    return out
end

function Store.exportTheme(name)
    local t = Store.theme()
    t.name = name
    local dirname = safeName(name)
    if dirname == "" then return nil, "Please use letters or numbers in the name." end
    local folder = Store.dir .. "/themes/" .. dirname
    if lfs.attributes(folder, "mode") ~= "directory" then lfs.mkdir(folder) end
    local out = Theme.copy(t)
    for _, k in ipairs({ "wallpaper", "font", "title_font" }) do
        local src = t[k]
        if src and src:find("^[/.]") and lfs.attributes(src, "mode") == "file" then
            local base = src:gsub(".*/", "")
            local dest = folder .. "/" .. base
            if ffiUtil.realpath(src) ~= ffiUtil.realpath(dest) then
                local err = ffiUtil.copyFile(src, dest)
                if err then return nil, "Could not copy " .. base .. "." end
            end
            out[k] = base
        end
    end
    local ok = util.writeToFile(json.encode(out), folder .. "/theme.json")
    if not ok then return nil, "Could not write the theme." end
    return folder
end

--[[ How the screen is cleaned when one picture takes another's place. KOReader's usual refresh for
menus leaves the old picture shining through, most of all under color: only "full" and "partial"
use a color screen's own way of drawing. "full" flashes and leaves nothing behind. ]]
local Screen = require("device").screen
local R = { count = 0 }
-- Black on white hardly ghosts: a flash now and then does there, and saves battery.
local INK = { plain = true, receipt = true, casefile = true, brigand = true, wizard_bw = true }
local function ink() return INK[Store.theme().style or "plain"] or false end
function R.setting() return Store.get("ghosting", nil) or Screen:isColorEnabled() and not ink() and "always" or "some" end
-- something else fills the screen or a good part of it
function R.change()
    local how = R.setting()
    if how == "off" then return "ui" end
    R.count = R.count + 1
    local was, now = R.ink, ink()
    R.ink = now
    -- also the first time after a colorful theme (or a book: nothing is known then)
    if how == "always" or was ~= now or R.count % 4 == 0 then return "full" end
    return "partial"
end
-- the same picture with something different on it
function R.touch() return R.setting() == "off" and "ui" or "partial" end
Store.Refresh = R

return Store
