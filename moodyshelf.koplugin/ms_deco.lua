--[[ Things that stand between the books: five for each theme, and the reader's own pictures.
Own pictures are .png files in moodyshelf/decorations (for every theme) or in a
folder there named after a theme's style, such as moodyshelf/decorations/dragon. ]]
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local BB = require("ffi/blitbuffer")
local Store = require("ms_store")
local Theme = require("ms_theme")

local Deco = {}
-- tall: how much of the shelf's height it takes. top: small enough to stand on a pile of books.
local BUILT = {
    dragon = {
        { id = "candle", name = "Candle", w = 123, h = 325, tall = 0.8 },
        { id = "egg", name = "Dragon egg", w = 207, h = 212, tall = 0.52, top = true },
        { id = "goblet", name = "Goblet", w = 137, h = 253, tall = 0.62, top = true },
        { id = "castle", name = "Castle", w = 233, h = 355, tall = 0.86 },
        { id = "shield", name = "Shield and swords", w = 222, h = 347, tall = 0.86 },
    },
    coquette = {
        { id = "roses", name = "Roses", w = 175, h = 343, tall = 0.84 },
        { id = "perfume", name = "Perfume", w = 125, h = 246, tall = 0.6, top = true },
        { id = "teacup", name = "Teacup", w = 278, h = 162, tall = 0.42, top = true },
        { id = "mirror", name = "Hand mirror", w = 181, h = 329, tall = 0.8 },
        { id = "bow", name = "Bow", w = 240, h = 233, tall = 0.58, top = true },
    },
    owl = {
        { id = "owl", name = "Owl", w = 169, h = 310, tall = 0.76 },
        { id = "moon", name = "Moon", w = 198, h = 330, tall = 0.8 },
        { id = "snowglobe", name = "Snow globe", w = 192, h = 254, tall = 0.62, top = true },
        { id = "lantern", name = "Lantern", w = 130, h = 322, tall = 0.78 },
        { id = "telescope", name = "Telescope", w = 278, h = 304, tall = 0.74 },
    },
    academic = {
        { id = "globe", name = "Globe", w = 235, h = 314, tall = 0.8 },
        { id = "lamp", name = "Desk lamp", w = 256, h = 312, tall = 0.76 },
        { id = "hourglass", name = "Hourglass", w = 159, h = 288, tall = 0.7 },
        { id = "inkwell", name = "Ink and quill", w = 162, h = 288, tall = 0.7, top = true },
        { id = "bust", name = "Bust", w = 156, h = 292, tall = 0.72 },
    },
    cottage = {
        { id = "mushrooms", name = "Mushrooms", w = 231, h = 244, tall = 0.62, top = true },
        { id = "flowerpot", name = "Flowers", w = 191, h = 311, tall = 0.76 },
        { id = "teapot", name = "Teapot", w = 245, h = 212, tall = 0.52, top = true },
        { id = "honey", name = "Honey jar", w = 171, h = 271, tall = 0.66, top = true },
        { id = "cottage", name = "Cottage", w = 196, h = 322, tall = 0.78 },
    },
    gothic = {
        { id = "candelabra", name = "Candelabra", w = 227, h = 350, tall = 0.86 },
        { id = "cloche", name = "Rose under glass", w = 191, h = 344, tall = 0.84 },
        { id = "skull", name = "Skull", w = 218, h = 249, tall = 0.62, top = true },
        { id = "raven", name = "Raven", w = 166, h = 292, tall = 0.72 },
        { id = "wine", name = "Wine glass", w = 119, h = 245, tall = 0.6, top = true },
    },
    rose = {
        { id = "vase", name = "Vase of roses", w = 243, h = 342, tall = 0.84 },
        { id = "clock", name = "Mantel clock", w = 222, h = 303, tall = 0.74 },
        { id = "cameo", name = "Cameo", w = 217, h = 292, tall = 0.72 },
        { id = "teacup", name = "Teacup", w = 278, h = 162, tall = 0.42, top = true },
        { id = "candle", name = "Candle", w = 112, h = 326, tall = 0.8 },
    },
    plain = {
        { id = "cactus", name = "Cactus", w = 155, h = 268, tall = 0.66, top = true },
        { id = "mug", name = "Mug", w = 156, h = 210, tall = 0.52, top = true },
        { id = "cat", name = "Cat", w = 208, h = 271, tall = 0.66 },
        { id = "frame", name = "Framed star", w = 217, h = 261, tall = 0.64 },
        { id = "lamp", name = "Desk lamp", w = 248, h = 303, tall = 0.74 },
    },
    receipt = {
        { id = "cup", name = "Coffee to go", w = 135, h = 286, tall = 0.7, top = true },
        { id = "bell", name = "Counter bell", w = 202, h = 175, tall = 0.44, top = true },
        { id = "bag", name = "Bakery bag", w = 149, h = 300, tall = 0.72 },
        { id = "spike", name = "Receipt spike", w = 138, h = 264, tall = 0.66 },
        { id = "barcode", name = "Price stand", w = 188, h = 201, tall = 0.5, top = true },
    },
    casefile = {
        { id = "fedora", name = "Fedora", w = 278, h = 180, tall = 0.46, top = true },
        { id = "magnifier", name = "Magnifying glass", w = 213, h = 258, tall = 0.7 },
        { id = "marker", name = "Evidence marker", w = 190, h = 201, tall = 0.5, top = true },
        { id = "phone", name = "Telephone", w = 257, h = 200, tall = 0.5, top = true },
        { id = "mug", name = "Mug", w = 156, h = 210, tall = 0.52, top = true },
    },
    brigand = {
        { id = "chest", name = "Treasure chest", w = 256, h = 236, tall = 0.58, top = true },
        { id = "spyglass", name = "Spyglass", w = 343, h = 132, tall = 0.36, top = true },
        { id = "compass", name = "Compass", w = 202, h = 287, tall = 0.7 },
        { id = "ship", name = "Ship in a bottle", w = 364, h = 184, tall = 0.46, top = true },
        { id = "skull", name = "Skull", w = 182, h = 228, tall = 0.56, top = true },
    },
    wizard = {
        { id = "cauldron", name = "Cauldron", w = 263, h = 287, tall = 0.7, top = true },
        { id = "orb", name = "Crystal ball", w = 205, h = 293, tall = 0.72 },
        { id = "hat", name = "Wizard hat", w = 252, h = 322, tall = 0.8 },
        { id = "potions", name = "Potions", w = 282, h = 319, tall = 0.78 },
        { id = "post", name = "Owl with a letter", w = 183, h = 315, tall = 0.78 },
    },
    wizard_bw = {
        { id = "cauldron", name = "Cauldron", w = 267, h = 289, tall = 0.7, top = true },
        { id = "orb", name = "Crystal ball", w = 209, h = 297, tall = 0.72 },
        { id = "hat", name = "Wizard hat", w = 256, h = 326, tall = 0.8 },
        { id = "potions", name = "Potions", w = 286, h = 323, tall = 0.78 },
        { id = "post", name = "Owl with a letter", w = 187, h = 319, tall = 0.78 },
    },
    jams = {
        { id = "boombox", name = "Boombox", w = 376, h = 246, tall = 0.6 },
        { id = "readman", name = "Readman", w = 297, h = 204, tall = 0.5, top = true },
        { id = "pager", name = "Pager", w = 267, h = 158, tall = 0.4, top = true },
        { id = "videos", name = "Video tapes", w = 240, h = 204, tall = 0.5 },
        { id = "grease", name = "Hair grease", w = 238, h = 201, tall = 0.56, top = true },
        { id = "panther", name = "Panther", w = 523, h = 143, tall = 0.36, top = true },
        { id = "earrings", name = "Bamboo earrings", w = 267, h = 294, tall = 0.72 },
        { id = "lamp", name = "Lady lamp", w = 126, h = 325, tall = 0.96 },
    },
    lace = {
        { id = "powder", name = "Powder dish", w = 280, h = 231, tall = 0.62, top = true },
        { id = "musicbox", name = "Music box", w = 225, h = 323, tall = 0.8 },
        { id = "perfume", name = "Perfume", w = 297, h = 242, tall = 0.62, top = true },
        { id = "candle", name = "Candle", w = 131, h = 323, tall = 0.8 },
        { id = "jewels", name = "Jewelry box", w = 240, h = 262, tall = 0.66, top = true },
    },
    yarn = {
        { id = "basket", name = "Yarn basket", w = 276, h = 362, tall = 0.88 },
        { id = "pile", name = "Yarn and needles", w = 282, h = 307, tall = 0.78 },
        { id = "rabbit", name = "Crocheted rabbit", w = 148, h = 356, tall = 0.86 },
        { id = "jar", name = "Hooks and needles", w = 223, h = 321, tall = 0.8 },
        { id = "mug", name = "Mug in a cozy", w = 172, h = 219, tall = 0.54, top = true },
    },
}
local LIMIT = 3000 -- bigger pictures would need too much memory

function Deco.folder()
    local dir = Store.dir .. "/decorations"
    if lfs.attributes(dir, "mode") ~= "directory" then lfs.mkdir(dir) end
    return dir
end

-- Width and height from the first bytes of a .png.
local function pngSize(path)
    local f = io.open(path, "rb")
    if not f then return end
    local head = f:read(24)
    f:close()
    if not head or #head < 24 or head:sub(1, 8) ~= "\137PNG\r\n\26\n" then return end
    local function int(at) local a, b, c, d = head:byte(at, at + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
    local w, h = int(17), int(21)
    if w > 0 and h > 0 then return w, h end
end
local sizes, broken = {}, {}
-- The reader's own pictures: { id, name, file, w, h, own = true, bad = reason }
function Deco.own(style)
    local out = {}
    local function scan(dir, prefix)
        if lfs.attributes(dir, "mode") ~= "directory" then return end
        local names = {}
        for name in lfs.dir(dir) do if name:lower():match("%.png$") and name:sub(1, 1) ~= "." then names[#names + 1] = name end end
        table.sort(names)
        for _, name in ipairs(names) do
            local path = dir .. "/" .. name
            local at = lfs.attributes(path)
            local stamp = at and at.modification .. ":" .. at.size or "" -- a replaced picture is read again
            if not sizes[path] or sizes[path].stamp ~= stamp then
                local w, h = pngSize(path)
                sizes[path] = { w = w, h = h, stamp = stamp }
                broken[path] = nil
            end
            local s = sizes[path]
            out[#out + 1] = { id = "own/" .. prefix .. name, name = name:gsub("%.%w+$", ""):gsub("[_%-]+", " "), file = path, w = s.w or 1, h = s.h or 1, tall = 0.72, own = true, stamp = stamp,
                bad = not s.w and "not a .png" or (s.w > LIMIT or s.h > LIMIT) and "too big" or broken[path] and "can't be read" or nil }
        end
    end
    scan(Deco.folder(), "")
    if style then
        local b = Theme.byStyle(style)
        style = b and b.of or style -- one folder for both looks
        scan(Deco.folder() .. "/" .. style, style .. "/")
    end
    return out
end
function Deco.built(style)
    local out = {}
    local x = 0
    for i, d in ipairs(BUILT[style] or BUILT.plain) do
        out[i] = { id = style .. "/" .. d.id, name = d.name, file = Theme.root(style) .. "/scenes/" .. (BUILT[style] and style or "plain") .. "/p_decos.png", x = x, w = d.w, h = d.h, tall = d.tall, top = d.top, stamp = "@" .. x }
        x = x + d.w + 4
    end
    return out
end
-- ---- from other themes, and each in its own place
-- id: "style/name", or "own/..." for the reader's own. nil when its theme isn't on this device.
function Deco.find(id)
    local from = id:match("^([^/]+)/")
    if from == "own" then
        for _, d in ipairs(Deco.own(Store.theme().style)) do if d.id == id and not d.bad then return d end end
    elseif BUILT[from] and Theme.byStyle(from) and require("ms_packs").has(from) then
        for _, d in ipairs(Deco.built(from)) do if d.id == id then return d end end
    end
end
-- Every theme that is here, this one first.
function Deco.themes(style)
    local out = {}
    for _, t in ipairs(Theme.builtin) do
        if BUILT[t.style] and require("ms_packs").has(t.style) then
            if t.style == style then table.insert(out, 1, t) else out[#out + 1] = t end
        end
    end
    return out
end
-- Those the reader added to this theme: a list of ids.
function Deco.guests(style) return Store.get("deco_guests", {})[style] or {} end
function Deco.isGuest(style, id) for _, v in ipairs(Deco.guests(style)) do if v == id then return true end end return false end
function Deco.invite(style, id, on)
    local all = Store.get("deco_guests", {})
    local list = {}
    for _, v in ipairs(all[style] or {}) do if v ~= id then list[#list + 1] = v end end
    if on then list[#list + 1] = id end
    all[style] = #list > 0 and list or nil
    Store.set("deco_guests", all)
end
-- spot: "shelf:place on it". A decoration, false (nothing there) or nil (the usual).
local function spots() return Store.get("deco_spots", {})[Store.theme().style] or {} end
function Deco.at(spot)
    local id = spots()[spot]
    if id == "none" then return false end
    return id and Deco.find(id) or nil
end
function Deco.arranged() return next(spots()) ~= nil end
function Deco.put(changes) -- { [spot] = id, "none" or false (back to the usual) }; nil: all of them back
    local all, style = Store.get("deco_spots", {}), Store.theme().style
    local mine = changes and (all[style] or {}) or {}
    for spot, id in pairs(changes or {}) do mine[spot] = id or nil end
    all[style] = next(mine) and mine or nil
    Store.set("deco_spots", all)
end

-- What may stand on the shelves now.
function Deco.active(style)
    if Store.get("deco_shelves", "other") == "none" then return {} end
    local from, off, out = Store.get("deco_from", "both"), Store.get("deco_off", {}), {}
    local own = from ~= "theme" and Deco.own(style) or {}
    if from ~= "mine" then for _, d in ipairs(Deco.built(style)) do if not off[d.id] then out[#out + 1] = d end end end
    for _, d in ipairs(own) do if not off[d.id] and not d.bad then out[#out + 1] = d end end
    for _, id in ipairs(Deco.guests(style)) do
        local d = Deco.find(id)
        if d then out[#out + 1] = d end
    end
    return out
end

-- Does this shelf of the page (1 at the top) have any?
function Deco.on(shelf)
    local which = Store.get("deco_shelves", "other")
    return which == "every" or which == "other" and shelf % 2 == 1
end

-- ---- pictures, at the size they were last drawn
local cache, order = {}, {}
function Deco.free()
    for _, bb in pairs(cache) do bb:free() end
    cache, order = {}, {}
end
local function image(d, w, h)
    local id = d.file .. d.stamp .. ":" .. w .. "x" .. h
    if cache[id] then return cache[id] end
    if broken[d.file] then return end
    local ok, bb = pcall(function()
        if d.x then return require("ms_art").cut(d.file, d.x, 0, d.w, d.h, w, h) end
        local RenderImage = require("ui/renderimage")
        local img = RenderImage:renderImageFile(d.file, false)
        return img and RenderImage:scaleBlitBuffer(img, w, h, true)
    end)
    if not ok or not bb then
        logger.warn("MoodyShelf: decoration", d.file, bb)
        broken[d.file] = true
        return
    end
    cache[id] = bb
    order[#order + 1] = id
    if #order > 24 then
        local old = table.remove(order, 1)
        if cache[old] then cache[old]:free(); cache[old] = nil end
    end
    return bb
end
function Deco.draw(c, d, x, base, w, h)
    local bb = image(d, w, h)
    if not bb then return end
    local kind = bb:getType()
    x = math.floor(x)
    local y = math.floor(base - h)
    if kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A then c.bb:pmulalphablitFrom(bb, x, y, 0, 0, w, h)
    else c.bb:blitFrom(bb, x, y, 0, 0, w, h) end
end
local SCALE = { small = 0.78, normal = 1, large = 1.2 }
-- Its size on a shelf of this height.
function Deco.size(d, row_h, room_h, room_w)
    local h = row_h * math.min(0.97, d.tall * SCALE[Store.get("deco_size", "normal")])
    h = math.min(h, room_h or h)
    local w = h * d.w / d.h
    local most = math.min(room_w or 1e9, row_h * 1.3)
    if w > most then w, h = most, h * most / w end
    return math.max(1, math.floor(w)), math.max(1, math.floor(h))
end

return Deco
