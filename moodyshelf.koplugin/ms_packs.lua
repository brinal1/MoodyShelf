--[[ Themes that are a download. Their code is here with the others; their pictures come from MoodyShelf's
page on GitHub, or from the same .zip put in koreader/moodyshelf/packs by hand. A pack holds pictures only,
and lies outside the plugin, so it stays when MoodyShelf is updated. ]]
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Theme = require("ms_theme")

local Packs = {}
Packs.URL = "https://raw.githubusercontent.com/brinal1/MoodyShelf/main/theme-packs/"
-- v: goes up when the pictures change. like: the theme shown while this one isn't here.
Packs.LIST = {
    gothic = { zip = "dark-romance.zip", v = 1, size = 2385772, like = "rose" },
    receipt = { zip = "the-receipt.zip", v = 1, size = 246530, like = "plain" },
    brigand = { zip = "the-brigands-map.zip", v = 1, size = 617610, like = "plain" },
    lace = { zip = "black-lace.zip", v = 1, size = 1316603, like = "coquette" },
}
local LIMIT = 20 * 1024 * 1024

local function isFile(path) return lfs.attributes(path, "mode") == "file" end
local function mkdir(path) if lfs.attributes(path, "mode") ~= "directory" then lfs.mkdir(path) end end
function Packs.dir() return require("datastorage"):getFullDataDir() .. "/moodyshelf/packs" end

local roots = {}
function Packs.forget() roots = {} end
-- The folder that holds a style's scenes/ and wallpapers/: the plugin, a downloaded pack, or nil.
function Packs.root(style)
    local pack = Packs.LIST[style]
    if not pack then return Theme.dir end
    if roots[style] == nil then
        local got = Packs.dir() .. "/" .. style
        if isFile(got .. "/version") then roots[style] = got
        elseif isFile(Theme.dir .. "/scenes/" .. style .. "/inner.png") then roots[style] = Theme.dir -- a folder copied over an older one
        else roots[style] = false end
    end
    return roots[style] or nil
end
function Packs.has(style) return Packs.root(style) ~= nil end
function Packs.downloaded(style) local r = Packs.LIST[style] and Packs.root(style); return r ~= nil and r and r ~= Theme.dir end
function Packs.old(style)
    if not Packs.downloaded(style) then return false end
    local f = io.open(Packs.root(style) .. "/version", "r")
    local v = f and tonumber(f:read("*l") or "")
    if f then f:close() end
    return (v or 0) < Packs.LIST[style].v
end
function Packs.sizeText(style) return ("%.1f MB"):format(math.max(0.1, Packs.LIST[style].size / 1048576)) end

local function purge(dir) if lfs.attributes(dir, "mode") == "directory" then require("ffi/util").purgeDir(dir) end end

-- Whoever had these themes before they became a download keeps them: their pictures move from the plugin's
-- folder to where downloads live, and no later update can take them away.
function Packs.adopt()
    for style in pairs(Packs.LIST) do
        local from, dir = Theme.dir .. "/scenes/" .. style, Packs.dir()
        if isFile(from .. "/inner.png") and not isFile(dir .. "/" .. style .. "/version") then
            local dest = dir .. "/" .. style
            local full = isFile(from .. "/p_pages.png") -- before 0.9.6 there were fewer: an update is offered
            mkdir(dir); purge(dest); mkdir(dest); mkdir(dest .. "/scenes"); mkdir(dest .. "/wallpapers")
            local wall = Theme.byStyle(style).style_wall
            if os.rename(from, dest .. "/scenes/" .. style) then
                if wall then os.rename(Theme.dir .. "/wallpapers/" .. wall, dest .. "/wallpapers/" .. wall) end
                local f = io.open(dest .. "/version", "w")
                if f then f:write(full and "1\n" or "0\n"); f:close() end
            else purge(dest) end -- they are used from where they are
        end
    end
    Packs.forget()
end

-- Unpacks into a folder of its own first, so that half a theme never counts as one.
function Packs.unpack(style, zip)
    local pack, dir = Packs.LIST[style], Packs.dir()
    local part, dest = dir .. "/." .. style, dir .. "/" .. style
    purge(part)
    mkdir(part); mkdir(part .. "/scenes"); mkdir(part .. "/scenes/" .. style); mkdir(part .. "/wallpapers")
    local arc = require("ffi/archiver").Reader:new()
    if not arc:open(zip) then return nil, "The download can't be opened. Please try again." end
    local why, count, version = nil, 0, nil
    for e in arc:iterate() do
        if e.mode == "file" then
            local name = e.path:match("^scenes/" .. style .. "/[%w_]+%.png$") or e.path:match("^wallpapers/[%w_]+%.png$") or e.path == "version" and e.path
            if name and e.size <= LIMIT then
                local data = arc:extractToMemory(e.index)
                if not data or name ~= "version" and data:sub(1, 4) ~= "\137PNG" then why = "The download is damaged. Please try again." break end
                if name == "version" then version = data
                else
                    local f = io.open(part .. "/" .. name, "wb")
                    local ok = f and f:write(data)
                    if f then ok = f:close() and ok end
                    if not ok then why = "There isn't enough room on your device." break end
                    count = count + 1
                end
            end
        end
    end
    arc:close()
    if not why and (not version or count == 0 or not isFile(part .. "/scenes/" .. style .. "/p_tiles.png")) then why = "This isn't the right file for " .. Theme.byStyle(style).name .. "." end
    if not why then
        local f = io.open(part .. "/version", "w") -- last: with this file it is complete
        if f then f:write(version); f:close() end
        purge(dest)
        if not f or not os.rename(part, dest) then why = "The theme could not be saved." end
    end
    if why then purge(part) return nil, why end
    Packs.forget()
    return true
end

local function byHand(style) local p = Packs.dir() .. "/" .. Packs.LIST[style].zip; return isFile(p) and p or nil end
Packs.byHand = byHand

-- Gets a theme and unpacks it. Returns true, or nil and what to tell the reader.
function Packs.fetch(style)
    local pack = Packs.LIST[style]
    mkdir(Packs.dir())
    local zip = byHand(style)
    if zip then
        local ok, why = Packs.unpack(style, zip)
        if ok then os.remove(zip) end
        return ok, why
    end
    zip = Packs.dir() .. "/." .. pack.zip
    local http, socketutil = require("socket.http"), require("socketutil")
    local f = io.open(zip, "wb")
    if not f then return nil, "The theme could not be saved." end
    socketutil:set_timeout(15, 180)
    local fine, _, code = pcall(http.request, { url = Packs.URL .. pack.zip, method = "GET", sink = socketutil.file_sink(f) })
    socketutil:reset_timeout()
    pcall(function() f:close() end)
    local got = lfs.attributes(zip, "size") or 0
    local ok, why
    if not fine or type(code) ~= "number" then why = "The download stopped. Check your Wi-Fi and try again."
    elseif code == 404 then why = "This theme isn't up for download yet. Please try again later."
    elseif code ~= 200 then why = "GitHub didn't answer (" .. code .. "). Please try again later."
    elseif got == 0 then why = "The download was empty. Please try again."
    else ok, why = Packs.unpack(style, zip) end
    if not ok then logger.warn("MoodyShelf: theme", style, fine, code, got, why) end
    os.remove(zip)
    return ok, why
end

function Packs.remove(style)
    if not Packs.downloaded(style) then return end
    purge(Packs.dir() .. "/" .. style)
    Packs.forget()
end

return Packs
