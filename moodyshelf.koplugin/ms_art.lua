--[[ Small pictures drawn for each theme (scenes/<style>/p_*.png): panel buttons, icons, on/off marks.
And the shapes of buttons whose width depends on their words. ]]
local BB = require("ffi/blitbuffer")
local logger = require("logger")
local lfs = require("libs/libkoreader-lfs")
local Store = require("ms_store")
local Theme = require("ms_theme")
local S = require("ms_canvas").S

local Art = {}
local cache, order, missing = {}, {}, {}

-- ---- sheets: several pictures in one file
local ICONS = {}
for n, id in ipairs({ "wifi", "light", "night", "refresh", "sleep", "folders", "collections", "recent", "search", "get", "settings", "menu", "files", "power", "home", "continue", "random",
    "stats", "dictionary", "rotate", "shelf", "theme", "goals", "history", "library", "usb", "widgets", "wifi_on", "light_on", "night_on",
    "toc", "bookmark", "marks", "find", "goto", "font", "info", "prevch", "nextch", "lastbook", "trackers", "share" }) do ICONS["p_ic_" .. id] = n - 1 end
ICONS.p_ic_notes = ICONS.p_ic_marks
local FACES = { p_moody_happy = 0, p_moody_sleepy = 1, p_moody_cheer = 2, p_moody_love = 3, p_moody_think = 4 } -- see ms_critter
local function place(name)
    local n = ICONS[name]
    if FACES[name] then return "p_icons", FACES[name] * 200, 500, 200, 200 end
    if n then return "p_icons", n % 10 * 100, math.floor(n / 10) * 100, 100, 100 end
    if name:sub(1, 5) == "p_ic_" then return "p_icons" end
    if name == "p_panel" then return "p_panel", 0, 0, 1264, 1200 elseif name == "p_edge" then return "p_panel", 0, 1200, 1264, 64 end
    if name == "p_tile" then return "p_tiles", 0, 0, 236, 176 elseif name == "p_tile_on" then return "p_tiles", 236, 0, 236, 176 end
    return name
end
local sheets = {}
local function dropSheets()
    for k, bb in pairs(sheets) do bb:free(); sheets[k] = nil end
end
local function sheet(file) -- kept for a moment, as its other pictures are usually next
    if not sheets[file] then
        sheets[file] = require("ui/renderimage"):renderImageFile(file, false)
        local UIManager = require("ui/uimanager")
        UIManager:unschedule(dropSheets)
        UIManager:scheduleIn(5, dropSheets)
    end
    return sheets[file]
end
-- One picture of a sheet at the size asked for.
function Art.cut(file, sx, sy, sw, sh, w, h)
    local all = sheet(file)
    if not all then return end
    local bb = BB.new(sw, sh, all:getType())
    bb:blitFrom(all, 0, 0, sx, sy, sw, sh)
    return require("ui/renderimage"):scaleBlitBuffer(bb, w, h, true)
end

function Art.free()
    for _, bb in pairs(cache) do bb:free() end
    cache, order = {}, {}
    dropSheets()
end
local function image(style, name, w, h)
    local src, sx, sy, sw, sh = place(name)
    if src ~= name and not sx then return end
    local file = Theme.root(style) .. "/scenes/" .. style .. "/" .. src .. ".png"
    local id = style .. name .. w .. "x" .. h
    if cache[id] then return cache[id] end
    if missing[file] == nil then missing[file] = lfs.attributes(file, "mode") ~= "file" end
    if missing[file] then return end
    local ok, bb = pcall(function()
        if sx then return Art.cut(file, sx, sy, sw, sh, w, h) end
        local RenderImage = require("ui/renderimage")
        local img = RenderImage:renderImageFile(file, false)
        return img and RenderImage:scaleBlitBuffer(img, w, h, true)
    end)
    if not ok or not bb then
        logger.warn("MoodyShelf: picture", file, bb)
        missing[file] = true
        return
    end
    cache[id] = bb
    order[#order + 1] = id
    if #order > 70 then
        local old = table.remove(order, 1)
        if cache[old] then cache[old]:free(); cache[old] = nil end
    end
    return bb
end
-- Returns false when there is no such picture. crop_h: only the upper part.
function Art.draw(c, style, name, x, y, w, h, crop_h)
    x, y, w, h = math.floor(x), math.floor(y), math.max(1, math.floor(w)), math.max(1, math.floor(h))
    local bb = image(style, name, w, h)
    if not bb then return false end
    local kind = bb:getType()
    local ch = math.min(h, crop_h or h)
    if kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A then c.bb:pmulalphablitFrom(bb, x, y, 0, 0, w, ch)
    else c.bb:blitFrom(bb, x, y, 0, 0, w, ch) end
    return true
end
function Art.icon(c, name, cx, cy, size, on)
    local style = Store.theme().style
    return on and Art.draw(c, style, "p_ic_" .. name .. "_on", cx - size / 2, cy - size / 2, size, size)
        or Art.draw(c, style, "p_ic_" .. name, cx - size / 2, cy - size / 2, size, size)
end

-- Colors on the panel, which has a background of its own. mid: where the words stand in a button.
Art.PANEL = {
    dragon = { head = "#F3D27A", text = "#EFE0BC", tile = "#2E1C12", on = "#FFE9B0", fill = "#C8401C", track = "#1B0E09", mid = 0.72 },
    coquette = { head = "#A32A52", text = "#6B1C38", tile = "#7F2445", on = "#FFFFFF", fill = "#D85F80", track = "#FFFFFF", mid = 0.74 },
    owl = { head = "#F6C64C", text = "#EDE8FA", tile = "#F3EBD3", on = "#1B1938", fill = "#F0C56B", track = "#3A3468", mid = 0.76 },
    academic = { head = "#F0D28A", text = "#F3E9D7", tile = "#26201A", on = "#26201A", fill = "#C79A45", track = "#2A170A", mid = 0.745, icon = 0.33 },
    cottage = { head = "#B4503A", text = "#4A3222", tile = "#3A2413", on = "#FFFBEF", fill = "#B4503A", track = "#D9CFA6", mid = 0.76 },
    gothic = { head = "#F0C98A", text = "#F2E4DC", tile = "#F2E4DC", on = "#FFF1E4", fill = "#C22B4B", track = "#3A1D2E", mid = 0.77, icon = 0.42 },
    rose = { head = "#7A3B47", text = "#4A2F28", tile = "#5B3B2C", on = "#FFF6EA", fill = "#B8566B", track = "#FFFFFF", mid = 0.75 },
    plain = { head = "#111111", text = "#111111", tile = "#111111", on = "#FFFFFF", fill = "#111111", track = "#CFCFCF", mid = 0.76 },
    receipt = { head = "#111111", text = "#111111", tile = "#111111", on = "#FFFFFF", fill = "#111111", track = "#CFCFCF", mid = 0.785, icon = 0.35 },
    casefile = { head = "#111111", text = "#111111", tile = "#111111", on = "#FFFFFF", fill = "#222222", track = "#F4F4F4", mid = 0.76 },
    wizard = { head = "#F6CF6B", text = "#EDE6FF", tile = "#2B1B3D", on = "#2B1B3D", fill = "#D3A24A", track = "#1A1243", mid = 0.75 },
    wizard_bw = { head = "#FFFFFF", text = "#FFFFFF", tile = "#111111", on = "#FFFFFF", fill = "#FFFFFF", track = "#555555", mid = 0.75 },
    yarn = { head = "#F3CD62", text = "#FBF3E2", tile = "#3B2A2A", on = "#FFF9EC", fill = "#DDA032", track = "#254446", mid = 0.74 },
    jams = { head = "#FFDD1F", text = "#FFFFFF", tile = "#1B1020", on = "#1B1020", fill = "#FF8A1F", track = "#2A0F45", mid = 0.745 },
    lace = { head = "#A80334", text = "#1B1216", tile = "#1B1216", on = "#FBC3CF", fill = "#CD013A", track = "#FFFFFF", mid = 0.745 },
    brigand = { head = "#111111", text = "#111111", tile = "#111111", on = "#FFFFFF", fill = "#111111", track = "#CFCFCF", mid = 0.76 },
}

-- ---------------------------------------------------------------- buttons of any width
-- Each theme cuts its buttons differently.
local function outline(style, x, y, w, h)
    local r, b = x + w, y + h
    local n = math.min(h * 0.32, w * 0.2)
    if style == "dragon" then return { { x, y }, { r, y }, { r - n * 0.8, y + h / 2 }, { r, b }, { x, b }, { x + n * 0.8, y + h / 2 } } -- a ribbon
    elseif style == "owl" then return { { x + n, y }, { r - n, y }, { r, y + h / 2 }, { r - n, b }, { x + n, b }, { x, y + h / 2 } }
    elseif style == "gothic" then -- cut corners, and a point in the middle of the long sides
        local q, m, k = math.min(S(7), h * 0.25), x + w / 2, S(3)
        return { { x + q, y + k }, { m - S(12), y + k }, { m, y }, { m + S(12), y + k }, { r - q, y + k }, { r, y + k + q }, { r, b - k - q }, { r - q, b - k }, { m + S(12), b - k }, { m, b }, { m - S(12), b - k }, { x + q, b - k }, { x, b - k - q }, { x, y + k + q } }
    elseif style == "rose" then -- hollow corners
        local p, q = {}, math.min(S(8), h * 0.28)
        for _, k in ipairs({ { r, y, math.pi, math.pi / 2 }, { r, b, 1.5 * math.pi, math.pi }, { x, b, 2 * math.pi, 1.5 * math.pi }, { x, y, math.pi / 2, 0 } }) do
            for i = 0, 5 do local a = k[3] + (k[4] - k[3]) * i / 5; p[#p + 1] = { k[1] + q * math.cos(a), k[2] + q * math.sin(a) } end
        end
        return p
    elseif style == "wizard" then -- a label with square notches
        local q = math.min(S(5), h * 0.2)
        return { { x + q, y }, { r - q, y }, { r - q, y + q }, { r, y + q }, { r, b - q }, { r - q, b - q }, { r - q, b }, { x + q, b }, { x + q, b - q }, { x, b - q }, { x, y + q }, { x + q, y + q } }
    elseif style == "casefile" then return { { x + n, y }, { r, y }, { r, b }, { x, b }, { x, y + n } }
    elseif style == "cottage" or style == "brigand" then -- cut or drawn by hand
        local p, j = {}, S(style == "cottage" and 1.6 or 2)
        local steps = math.max(2, math.floor(w / S(60)))
        local seed = math.floor(w * 7 + x * 3 + y)
        local function off() seed = (seed * 73 + 41) % 997; return (seed / 997 - 0.5) * 2 * j end
        for i = 0, steps do p[#p + 1] = { x + j + (w - 2 * j) * i / steps, y + j + off() } end
        p[#p + 1] = { r - j + off(), y + h / 2 }
        for i = steps, 0, -1 do p[#p + 1] = { x + j + (w - 2 * j) * i / steps, b - j + off() } end
        p[#p + 1] = { x + j + off(), y + h / 2 }
        return p
    end
end
local function dashes(c, x, y, w, h, col)
    local d, t = S(6), math.max(1, S(1.3))
    for px = x, x + w - d, 2 * d do c:rect(px, y, d, t, col); c:rect(px, y + h - t, d, t, col) end
    for py = y, y + h - d, 2 * d do c:rect(x, py, t, d, col); c:rect(x + w - t, py, t, d, col) end
end
-- Draws the button and returns the color for its words. live: can be pressed.
function Art.button(c, x, y, w, h, on, live)
    local t = c.theme
    local style = t.style == "wizard_bw" and "wizard" or t.style or "plain"
    local btn, ink = Theme.resolve(t, "btn"), Theme.resolve(t, "btn_text")
    local line = Theme.mix(t.card, t.border, live and 0.9 or 0.35)
    local fill = on and btn or Theme.mix(t.card, t.border, live and 0.14 or 0.04)
    local edge = on and Theme.mix(btn, "#000000", 0.35) or line
    local text = on and ink or live and t.text or Theme.mix(t.card, t.text, 0.42)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    local lw = math.max(1.5, S(1))
    local p = outline(style, x, y, w, h)
    if p then
        c:poly(p, fill)
        c:stroke(p, true, lw, edge)
        local inner = on and Theme.mix(btn, ink, 0.6) or Theme.mix(t.card, t.border, live and 0.45 or 0.2)
        if style == "dragon" then for _, yy in ipairs({ y + S(3), y + h - S(4) }) do c:rect(x + S(8), yy, w - S(16), 1, inner) end
        elseif style == "owl" then for _, px in ipairs({ x + S(12), x + w - S(12) }) do if w > S(70) then c:star(px, y + h / 2, S(3.4), on and ink or t.gold) end end
        elseif style == "wizard" then
            for _, yy in ipairs({ y + S(3), y + h - S(4) }) do c:rect(x + S(8), yy, w - S(16), 1, inner) end
            for _, px in ipairs({ x + S(11), x + w - S(11) }) do
                if w > S(70) then local q, z = S(4), S(1.1); local m = y + h / 2; c:poly({ { px, m - q }, { px + z, m - z }, { px + q, m }, { px + z, m + z }, { px, m + q }, { px - z, m + z }, { px - q, m }, { px - z, m - z } }, on and ink or t.accent) end
            end
        elseif style == "gothic" then
            c:stroke(outline(style, x + S(3), y + S(3), w - S(6), h - S(6)), true, 1.2, inner)
            if w > S(70) then for _, px in ipairs({ x + S(12), x + w - S(12) }) do local q = S(2.6); c:poly({ { px, y + h / 2 - q }, { px + q, y + h / 2 }, { px, y + h / 2 + q }, { px - q, y + h / 2 } }, on and ink or t.accent) end end
        elseif style == "rose" then c:stroke(outline(style, x + S(3), y + S(3), w - S(6), h - S(6)), true, 1.5, inner)
        elseif style == "casefile" then
            local q = S(3)
            c:rrect(x + S(9), y + h / 2 - q, 2 * q, 2 * q, q, on and ink or edge)
            c:rrect(x + S(10), y + h / 2 - q + S(1), 2 * q - S(2), 2 * q - S(2), q, t.card)
        elseif style == "cottage" then
            for _, k in ipairs({ 0.32, 0.7 }) do c:rect(x + S(14), y + h * k, w - S(28), 1, inner) end
            for _, px in ipairs({ x + S(7), x + w - S(7) }) do c:rrect(px - S(1.6), y + h / 2 - S(1.6), S(3.2), S(3.2), S(1.6), edge) end
        end
    elseif style == "coquette" then
        c:rrect(x, y, w, h, h / 2, edge)
        c:rrect(x + S(1), y + S(1), w - S(2), h - S(2), h / 2, fill)
        local stitch = on and ink or Theme.mix(t.card, t.accent, live and 0.6 or 0.25)
        for px = x + h / 2, x + w - h / 2 - S(4), S(8) do c:rect(px, y + S(4), S(4), 1.5, stitch); c:rect(px, y + h - S(5), S(4), 1.5, stitch) end
        if on and w > S(80) then for _, px in ipairs({ x + S(14), x + w - S(14) }) do require("ms_emblem").draw(c, "bow", px, y + h / 2, S(6), { color = ink, color2 = ink, detail = btn }) end end
    elseif style == "lace" then -- satin with a lace edge above and below
        local q, col = S(3.4), Theme.mix(t.card, t.text, live and 0.9 or 0.35)
        local n = math.max(1, math.floor((w - S(16)) / (2.2 * q)))
        local step = (w - S(16)) / n
        for i = 0, n - 1 do for _, yy in ipairs({ y + q, y + h - q }) do
            local cx = x + S(8) + (i + 0.5) * step
            c:rrect(cx - q, yy - q, 2 * q, 2 * q, q, col); c:rrect(cx - q + S(1.1), yy - q + S(1.1), 2 * q - S(2.2), 2 * q - S(2.2), q, t.card)
        end end
        local top, tall = y + S(3.4), h - 2 * S(3.4)
        c:rrect(x, top, w, tall, S(6), col); c:rrect(x + S(1.3), top + S(1.3), w - S(2.6), tall - S(2.6), S(5), on and t.text or fill)
        c:border(x + S(4), top + S(4), w - S(8), tall - S(8), 1, S(3), on and t.gold or Theme.mix(t.card, t.gold, live and 0.8 or 0.35))
        if on then text = "#FBE6E6" end
    elseif style == "jams" then -- a card on two tacks
        c:rrect(x, y, w, h, S(4), edge)
        c:rrect(x + S(1.5), y + S(1.5), w - S(3), h - S(3), S(3), fill)
        local W = require("ms_widgets")
        if live or on then for i, px in ipairs({ x + S(6), x + w - S(6) }) do W.tack(c, px, y + S(6), S(3.4), W.TACKS[(math.floor(x + y) + i * 2) % 4 + 1]) end end
    elseif style == "yarn" then -- a felt patch with a running stitch
        c:rrect(x, y, w, h, S(7), edge)
        c:rrect(x + S(1.5), y + S(1.5), w - S(3), h - S(3), S(6), fill)
        dashes(c, x + S(5), y + S(4), w - S(10), h - S(8), on and ink or live and t.gold or Theme.mix(t.card, t.gold, 0.35))
    elseif style == "academic" then -- a brass label
        c:rrect(x, y, w, h, S(3), edge)
        c:rrect(x + S(1.5), y + S(1.5), w - S(3), h - S(3), S(2), on and btn or Theme.mix(t.card, t.border, live and 0.6 or 0.2))
        c:rect(x + S(4), y + S(4), w - S(8), h - S(8), fill)
        for _, px in ipairs({ x + S(8), x + w - S(8) }) do c:rrect(px - S(1.8), y + h / 2 - S(1.8), S(3.6), S(3.6), S(1.8), line) end
    elseif style == "receipt" then
        if on then c:rect(x, y, w, h, btn) else c:rect(x, y, w, h, t.card); dashes(c, x, y, w, h, line) end
        local q = S(5)
        for _, px in ipairs({ x, x + w }) do
            c:rrect(px - q, y + h / 2 - q, 2 * q, 2 * q, q, on and t.card or line)
            c:rrect(px - q + S(1.3), y + h / 2 - q + S(1.3), 2 * q - S(2.6), 2 * q - S(2.6), q, t.card)
            c:rect(px < x + w / 2 and px - q - 1 or px + 1, y + h / 2 - q - 1, q + 1, 2 * q + 2, t.card)
        end
    else -- a boxed notice in the paper
        c:rect(x, y, w, h, on and btn or t.card)
        if not on then
            for _, yy in ipairs({ y, y + h - S(2) }) do c:rect(x, yy, w, S(2), line) end
            for _, yy in ipairs({ y + S(4), y + h - S(5) }) do c:rect(x, yy, w, 1, line) end
        end
    end
    return text
end

-- A switch, as the theme marks a day that was read.
function Art.mark(c, on, right, cy)
    local d = S(26)
    return Art.draw(c, Store.theme().style, on and "on" or "off", right - d, cy - d / 2, d, d)
end

return Art
