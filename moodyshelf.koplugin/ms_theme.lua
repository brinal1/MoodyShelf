--[[ Themes are plain data, so they can be shared as .json files without running anyone's code. ]]
local Emblem = require("ms_emblem")
local Theme = {}

Theme.FIELDS = {
    { "bg", "Background" }, { "card", "Widgets" }, { "border", "Borders" }, { "text", "Text" },
    { "muted", "Quiet text" }, { "accent", "Accent 1" }, { "accent2", "Accent 2" }, { "accent3", "Accent 3" },
    { "earned", "Reward: a day you read" }, { "gold", "Reward: goal met" },
}
-- Set only when the reader picks a color; otherwise they follow the rest of the theme.
Theme.OPTIONAL = { "btn", "btn_text", "heading", "menu", "menu_text" }
Theme.FRAMES = { "none", "single", "double", "studs", "scallop", "stitched", "corners", "tacks" }
Theme.BARS = { "style", "ribbon", "symbols", "plain" }
Theme.FILLERS = { "flames", "lace", "stars", "books", "vine", "thorns", "gilded" }
Theme.PATTERNS = { "none", "gingham", "stripes", "dots" }

-- Bundled fonts (all under the SIL Open Font License, see fonts/).
-- k evens out how large they look; bold = false means never fake a bold.
Theme.FONTS = {
    ["PirataOne-Regular.ttf"] = { name = "Pirata One", k = 1.12, bold = false },
    ["Almendra-Regular.ttf"] = { name = "Almendra", k = 1.12, bold = "Almendra-Bold.ttf" },
    ["Parisienne-Regular.ttf"] = { name = "Parisienne", k = 1.12 },
    ["Delius-Regular.ttf"] = { name = "Delius", k = 0.98 },
    ["CinzelDecorative-Regular.ttf"] = { name = "Cinzel Decorative", k = 0.86, bold = "CinzelDecorative-Bold.ttf" },
    ["Philosopher-Regular.ttf"] = { name = "Philosopher", k = 1.05, bold = "Philosopher-Bold.ttf" },
    ["IMFeENsc28P.ttf"] = { name = "IM Fell English SC", k = 1.0 },
    ["CrimsonText-Regular.ttf"] = { name = "Crimson Text", k = 1.12, bold = "CrimsonText-Bold.ttf" },
    ["Elsie-Regular.ttf"] = { name = "Elsie", k = 1.0 },
    ["Fondamento-Regular.ttf"] = { name = "Fondamento", k = 1.04 },
    ["AveriaSerifLibre-Regular.ttf"] = { name = "Averia Serif", k = 0.98, bold = "AveriaSerifLibre-Bold.ttf" },
    ["Metamorphous-Regular.ttf"] = { name = "Metamorphous", k = 0.84 },
    ["Cinzel-Medium.ttf"] = { name = "Cinzel", k = 1.0, bold = "Cinzel-Bold.ttf" },
    ["CormorantGaramond-SemiBoldItalic.ttf"] = { name = "Cormorant Italic", k = 1.0, bold = "CormorantGaramond-BoldItalic.ttf" },
    ["Caveat-Medium.ttf"] = { name = "Caveat", k = 1.1, bold = "Caveat-Bold.ttf" },
    ["IMFePIrm28P.ttf"] = { name = "IM Fell Pica", k = 1.06 },
    ["IMFePIit28P.ttf"] = { name = "IM Fell Pica Italic", k = 1.06 },
    ["PinyonScript-Regular.ttf"] = { name = "Pinyon Script", k = 1.15 },
    ["SpecialElite-Regular.ttf"] = { name = "Special Elite", k = 0.94 },
    ["CourierPrime-Regular.ttf"] = { name = "Courier Prime", k = 0.96, bold = "CourierPrime-Bold.ttf" },
    ["ArchivoBlack-Regular.ttf"] = { name = "Archivo Black", k = 0.9, bold = false },
    ["Poppins-Medium.ttf"] = { name = "Poppins", k = 0.92, bold = "Poppins-Bold.ttf" },
    ["Spectral-Medium.ttf"] = { name = "Spectral", k = 1.02, bold = "Spectral-Bold.ttf" },
}

local here = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/[^/]*$") or "."
do
    local ok, ffiUtil = pcall(require, "ffi/util")
    here = ok and ffiUtil.realpath(here) or here
end
Theme.dir = here
-- Where a style's pictures are: here, or in a theme that was downloaded.
function Theme.root(style) return require("ms_packs").root(style) or here end

Theme.builtin = {
    { style = "dragon", name = "Medieval Dragon", bg = "#1B0F14", card = "#F3E6CB", border = "#7A4A22", text = "#2E1A12", muted = "#715239", accent = "#A8281C", accent2 = "#5C6B3A", accent3 = "#C27A1E", earned = "#C8401C", gold = "#D09A2A",
      frame = "studs", radius = 4, pattern = "none", emblem = "flame", mascot = "dragon", filler = "flames", bar = "style", card_style = "filled",
      style_title = "PirataOne-Regular.ttf", style_font = "Almendra-Regular.ttf", style_wall = "dragon.png",
      spines = { "#7E1F12", "#3B3F2A", "#8A5A22", "#2B2B33", "#C2702A", "#54201C", "#B9A27A", "#3E4F5A" } },
    { style = "coquette", name = "Coquette", bg = "#F9D3DB", card = "#FFF9F5", border = "#CF5F80", text = "#43192A", muted = "#7A4A5B", accent = "#BE2F5B", accent2 = "#8E4A74", accent3 = "#A97718", earned = "#BE2F5B", gold = "#B07C14",
      frame = "scallop", radius = 18, pattern = "gingham", emblem = "bow", mascot = "bow", filler = "lace", bar = "style", card_style = "filled",
      style_title = "Parisienne-Regular.ttf", style_font = "Delius-Regular.ttf", style_wall = "coquette.png",
      spines = { "#E67F9B", "#BE2F5B", "#FBE3D6", "#D79AB0", "#A84C6B", "#F0B3C1", "#7F2445", "#DCC08A" } },
    { style = "owl", name = "Night Owl", bg = "#1D1B2A", card = "#2A273B", border = "#8C7BB8", text = "#F3EEE2", muted = "#B8AFC9", accent = "#E0B45C", accent2 = "#9D86D6", accent3 = "#C2607A", earned = "#9D86D6", gold = "#E0B45C",
      frame = "single", radius = 8, pattern = "none", emblem = "moon", mascot = "owl", filler = "stars", bar = "style", card_style = "filled",
      style_title = "CinzelDecorative-Regular.ttf", style_font = "Philosopher-Regular.ttf", style_wall = "nightowl.png",
      spines = { "#5A3E7C", "#8E2F48", "#28536B", "#C49A45", "#3F6B57", "#7D6BB0", "#A65B4B", "#D8CDB4" } },
    { style = "academic", name = "Academic", bg = "#2B211B", card = "#3A2D24", border = "#A88446", text = "#F3E9D7", muted = "#C9B697", accent = "#DDAE58", accent2 = "#8FB08F", accent3 = "#C8714F", earned = "#8FB08F", gold = "#DDAE58",
      frame = "double", radius = 4, pattern = "none", emblem = "book", mascot = "book", filler = "books", bar = "style", card_style = "filled",
      style_title = "IMFeENsc28P.ttf", style_font = "CrimsonText-Regular.ttf", style_wall = "academic.png",
      spines = { "#6B2F2A", "#2F4A3C", "#7A5A2E", "#26384D", "#8A6B4A", "#4A2F3A", "#C2A878", "#554B3A" } },
    { style = "cottage", name = "Cottagecore", bg = "#EEF0D4", card = "#FFFBEF", border = "#8FAA6C", text = "#3B3A28", muted = "#6A694F", accent = "#B4503A", accent2 = "#6E8B50", accent3 = "#D19A35", earned = "#B4503A", gold = "#D9A441",
      frame = "stitched", radius = 16, pattern = "none", emblem = "flower", mascot = "mushroom", filler = "vine", bar = "style", card_style = "filled",
      style_title = "Fondamento-Regular.ttf", style_font = "AveriaSerifLibre-Regular.ttf", style_wall = "cottagecore.png",
      spines = { "#B4503A", "#6E8B50", "#E9C46A", "#F2B8A8", "#8C5A42", "#A9BF8A", "#C9A6D6", "#F6EBD3" } },
    { style = "gothic", name = "Dark Romance", bg = "#170D13", card = "#291820", border = "#9A6B45", text = "#F2E4DC", muted = "#C4A9A6", accent = "#E0566E", accent2 = "#7D8F66", accent3 = "#C79A5B", earned = "#E0566E", gold = "#D9AE62",
      frame = "corners", radius = 2, pattern = "none", emblem = "rose", mascot = "rose", filler = "thorns", bar = "style", card_style = "filled",
      style_title = "Cinzel-Medium.ttf", style_font = "Spectral-Medium.ttf", style_wall = "darkromance.png",
      spines = { "#7A1830", "#2A2A30", "#4A2238", "#9E1F3A", "#5A4632", "#3B4A3E", "#C2A08A", "#1F1820" } },
    { style = "rose", name = "Antique Rose", bg = "#F6EEE3", card = "#FFFBF4", border = "#B08D3C", text = "#3E2B2B", muted = "#80695F", accent = "#B8566B", accent2 = "#6F8A5B", accent3 = "#B08D3C", earned = "#B8566B", gold = "#B08D3C",
      frame = "double", radius = 10, pattern = "none", emblem = "rose", mascot = "rose", filler = "gilded", bar = "style", card_style = "filled",
      style_title = "Elsie-Regular.ttf", style_font = "Spectral-Medium.ttf", style_wall = "antiquerose.png",
      spines = { "#B8566B", "#D9A0A6", "#6F8A5B", "#A9B88F", "#B08D3C", "#7A3B47", "#EADBC4", "#4F6345" } },
    { style = "plain", name = "Plain Paper", bg = "#FFFFFF", card = "#FFFFFF", border = "#222222", text = "#000000", muted = "#555555", accent = "#222222", accent2 = "#777777", accent3 = "#AAAAAA", earned = "#9A9A9A", gold = "#222222",
      frame = "single", radius = 0, pattern = "none", emblem = "star", mascot = "star", filler = "gilded", bar = "ribbon", card_style = "filled",
      style_title = nil, style_font = nil, style_wall = nil,
      spines = { "#222222", "#EEEEEE", "#777777", "#BBBBBB", "#444444", "#DDDDDD", "#999999" } },
    { style = "receipt", name = "The Receipt", bg = "#FFFFFF", card = "#FFFFFF", border = "#222222", text = "#000000", muted = "#555555", accent = "#222222", accent2 = "#777777", accent3 = "#A0A0A0", earned = "#777777", gold = "#222222",
      frame = "none", radius = 0, pattern = "none", emblem = "mug", mascot = "mug", filler = "gilded", bar = "style", card_style = "filled",
      style_title = "CourierPrime-Regular.ttf", style_font = "CourierPrime-Regular.ttf", style_wall = nil,
      spines = { "#222222", "#EEEEEE", "#777777", "#BBBBBB", "#444444", "#DDDDDD", "#999999" } },
    { style = "casefile", name = "Case File", bg = "#FFFFFF", card = "#FFFFFF", border = "#222222", text = "#000000", muted = "#555555", accent = "#222222", accent2 = "#777777", accent3 = "#A0A0A0", earned = "#777777", gold = "#222222",
      frame = "single", radius = 0, pattern = "none", emblem = "book", mascot = "book", filler = "books", bar = "style", card_style = "filled",
      style_title = "SpecialElite-Regular.ttf", style_font = "SpecialElite-Regular.ttf", style_wall = nil,
      spines = { "#222222", "#EEEEEE", "#777777", "#BBBBBB", "#444444", "#DDDDDD", "#999999" } },
    { style = "brigand", name = "The Brigand's Map", bg = "#FFFFFF", card = "#FFFFFF", border = "#222222", text = "#000000", muted = "#555555", accent = "#222222", accent2 = "#777777", accent3 = "#A0A0A0", earned = "#777777", gold = "#222222",
      frame = "double", radius = 0, pattern = "none", emblem = "gem", mascot = "gem", filler = "gilded", bar = "style", card_style = "filled",
      style_title = "Almendra-Regular.ttf", style_font = "IMFePIrm28P.ttf", style_wall = nil,
      spines = { "#222222", "#EEEEEE", "#777777", "#BBBBBB", "#444444", "#DDDDDD", "#999999" } },
    { style = "wizard", name = "The Wizard's Tower", bg = "#1C1747", card = "#F6EACB", border = "#A98A52", text = "#2B1B3D", muted = "#6A5560", accent = "#6A3FA0", accent2 = "#2F7D6B", accent3 = "#B5791B", earned = "#6A3FA0", gold = "#C9922A",
      frame = "corners", radius = 4, pattern = "none", emblem = "star", mascot = "star", filler = "stars", bar = "style", card_style = "filled",
      style_title = "Metamorphous-Regular.ttf", style_font = "IMFePIrm28P.ttf", style_wall = "wizard.png", ink = "wizard_bw",
      spines = { "#5A3A96", "#7A1F33", "#1F5F52", "#C08A2E", "#2C3E7A", "#4A2A1C", "#D9C48F", "#8C4A6E" } },
    -- the same tower in black and white: a switch of the theme above, not one of its own in the list
    { style = "wizard_bw", of = "wizard", name = "The Wizard's Tower", bg = "#111111", card = "#FFFFFF", border = "#222222", text = "#000000", muted = "#555555", accent = "#222222", accent2 = "#777777", accent3 = "#A0A0A0", earned = "#777777", gold = "#222222",
      frame = "double", radius = 4, pattern = "none", emblem = "star", mascot = "star", filler = "stars", bar = "style", card_style = "filled",
      style_title = "Metamorphous-Regular.ttf", style_font = "IMFePIrm28P.ttf", style_wall = "wizard_bw.png",
      spines = { "#222222", "#EEEEEE", "#777777", "#BBBBBB", "#444444", "#DDDDDD", "#999999" } },
    { style = "jams", name = "Slow Jams", bg = "#6B2FA8", card = "#FFF0CC", border = "#1B1020", text = "#1B1020", muted = "#5B4A62", accent = "#C2142B", accent2 = "#27409A", accent3 = "#0F7A55", earned = "#17B8AA", gold = "#D98E0A",
      frame = "tacks", radius = 4, pattern = "none", emblem = "zigzag", mascot = "zigzag", filler = "gilded", bar = "style", card_style = "filled",
      style_title = "ArchivoBlack-Regular.ttf", style_font = "Poppins-Medium.ttf", style_wall = "jams.png",
      spines = { "#D81E34", "#27409A", "#F7B32B", "#0F7A55", "#FF3E8F", "#1B1020", "#12B5A6", "#FFF0CC" } },
    { style = "lace", name = "Black Lace", bg = "#F6A2B7", card = "#FFFAF5", border = "#8E5A66", text = "#1B1216", muted = "#553340", accent = "#A80334", accent2 = "#CE184C", accent3 = "#CC8719", earned = "#CD013A", gold = "#CC8719",
      frame = "scallop", radius = 6, pattern = "none", emblem = "kiss", mascot = "kiss", filler = "lace", bar = "style", card_style = "filled",
      style_title = "Elsie-Regular.ttf", style_font = "CormorantGaramond-SemiBoldItalic.ttf", style_wall = "lace.png",
      spines = { "#A80334", "#1B1216", "#F07194", "#FFF4EC", "#CE184C", "#5E1329", "#DB962B", "#CD013A" } },
    { style = "yarn", name = "Knit & Crochet", bg = "#3F696B", card = "#FBF3E2", border = "#C98F55", text = "#3B2A2A", muted = "#7A5F58", accent = "#B23A5E", accent2 = "#3F7F80", accent3 = "#C98A1E", earned = "#B23A5E", gold = "#C98A1E",
      frame = "stitched", radius = 14, pattern = "none", emblem = "yarn", mascot = "yarn", filler = "lace", bar = "style", card_style = "filled",
      style_title = "Delius-Regular.ttf", style_font = "Delius-Regular.ttf", style_wall = "yarn.png",
      spines = { "#B23A5E", "#DDA032", "#7E9A6C", "#FBF3E2", "#E29A9A", "#5B4A7A", "#A8623A", "#2F5557" } },
}
function Theme.byStyle(id) for _, b in ipairs(Theme.builtin) do if b.style == id then return b end end end
-- names used before 0.3
local LEGACY = { ["Antique Rose"] = "rose", ["Coquette"] = "coquette", ["Midnight Library"] = "owl", ["Old Library"] = "academic", ["Plain Paper"] = "plain" }

local function copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = copy(v) end
    return o
end
Theme.copy = copy

-- Themes that come in color and in black and white. Returns the style of the other one, if there is one.
function Theme.isInk(id) local b = Theme.byStyle(id); return b ~= nil and b.of ~= nil end
function Theme.twin(id) local b = Theme.byStyle(id); return b and (b.of or b.ink) end
-- The same look with its twin's colors; fonts, sizes and wallpaper choices stay.
function Theme.swapped(t)
    local b = Theme.byStyle(Theme.twin(t.style) or "")
    if not b then return t end
    local o = copy(b)
    for _, k in ipairs({ "font", "title_font", "font_scale", "wallpaper", "wallpaper_fade" }) do o[k] = t[k] end
    return o
end

function Theme.isHex(s) return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil end

-- Coquette was paler before 0.6. Colors nobody changed move to the deeper ones.
local PALE = { bg = "#FDEFF1", card = "#FFFAF6", border = "#E59AAC", text = "#5A3340", muted = "#94707B", accent = "#D85F80", accent2 = "#B98BA5", accent3 = "#C9A24B", earned = "#D85F80", gold = "#C9A24B" }
local PALE_SPINES = { "#F2A9BA", "#D85F80", "#FFF1E6", "#E8C8D4", "#C97B93", "#F7D9DF", "#A44A66", "#EBD9B8" }
local function deepen(t)
    if t.style ~= "coquette" then return t end
    local new, o = Theme.byStyle("coquette"), copy(t)
    for k, v in pairs(PALE) do if o[k] == v then o[k] = new[k] end end
    for i, v in ipairs(PALE_SPINES) do if type(o.spines) == "table" and o.spines[i] == v then o.spines[i] = new.spines[i] end end
    return o
end

local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end end

-- Anything missing or malformed in a shared theme falls back to the first built-in one.
function Theme.sanitize(t)
    t = type(t) == "table" and t or {}
    if t.style == "spellbook" then t = Theme.byStyle("brigand") end -- a theme of 0.9.3 alone
    local legacy = not t.style and LEGACY[t.name] and Theme.byStyle(LEGACY[t.name])
    if legacy and t.bg == legacy.bg and t.card == legacy.card and t.accent == legacy.accent and t.text == legacy.text then
        -- an untouched built-in look from an earlier version: move to its full style
        local up = copy(legacy)
        up.font_scale, up.font, up.title_font, up.wallpaper = t.font_scale, t.font, t.title_font, t.wallpaper
        t = up
    end
    t = deepen(t)
    if t.emblem == "barrette" or t.mascot == "barrette" then -- the first Slow Jams
        t = copy(t)
        if t.emblem == "barrette" then t.emblem = "zigzag" end
        if t.mascot == "barrette" then t.mascot = "zigzag" end
        if t.frame == "stitched" and t.radius == 12 then t.frame, t.radius = "tacks", 4 end
    end
    local base = Theme.byStyle(t.style) or Theme.byStyle("rose")
    local o = { style = Theme.byStyle(t.style) and t.style or nil }
    for _, f in ipairs(Theme.FIELDS) do o[f[1]] = Theme.isHex(t[f[1]]) and t[f[1]] or base[f[1]] end
    if not Theme.isHex(t.earned) then o.earned = o.accent end
    if not Theme.isHex(t.gold) then o.gold = o.accent3 end
    for _, f in ipairs(Theme.OPTIONAL) do if Theme.isHex(t[f]) then o[f] = t[f] end end
    o.name = type(t.name) == "string" and t.name ~= "" and t.name:sub(1, 40) or "My theme"
    o.frame = has(Theme.FRAMES, t.frame) and t.frame or "single"
    o.pattern = has(Theme.PATTERNS, t.pattern) and t.pattern or "none"
    o.card_style = has({ "filled", "outline", "clear" }, t.card_style) and t.card_style or "filled"
    o.bar = has(Theme.BARS, t.bar) and t.bar or "ribbon"
    o.filler = has(Theme.FILLERS, t.filler) and t.filler or "gilded"
    o.emblem = Emblem.valid(t.emblem) and t.emblem or nil
    if not o.emblem then o.emblem = legacy and legacy.emblem or "star" end -- looks saved before symbols existed
    o.mascot = Emblem.valid(t.mascot) and t.mascot or o.emblem
    o.radius = math.max(0, math.min(40, tonumber(t.radius) or 10))
    o.spines = {}
    if type(t.spines) == "table" then
        for _, c in ipairs(t.spines) do if Theme.isHex(c) and #o.spines < 24 then o.spines[#o.spines + 1] = c end end
    end
    if #o.spines == 0 then o.spines = copy(base.spines) end
    for _, k in ipairs({ "font", "title_font", "wallpaper" }) do
        if type(t[k]) == "string" and t[k] ~= "" then o[k] = t[k] end
    end
    o.font_scale = math.max(70, math.min(150, tonumber(t.font_scale) or 100))
    -- fonts: nil = the style's, "ui" = KOReader's, "bundled:x.ttf" or a path. wallpaper: nil = the style's, "none" or a path.
    if o.style then
        local b = Theme.byStyle(o.style)
        o.style_title, o.style_font, o.style_wall = b.style_title, b.style_font, b.style_wall
    end
    -- text drawn straight on the background
    o.on_bg = math.abs(Theme.lum(o.text) - Theme.lum(o.bg)) >= 90 and o.text or o.card
    o.wallpaper_fade = math.max(0, math.min(90, tonumber(t.wallpaper_fade) or 0))
    return o
end

function Theme.wallpaperPath(t)
    if t.wallpaper == "none" then return nil end
    if t.wallpaper then return t.wallpaper end
    return t.style_wall and Theme.root(t.style) .. "/wallpapers/" .. t.style_wall
end
-- Returns a font path (nil for KOReader's own), its size factor and its bold: a path, true (thicken it) or false.
function Theme.fontFor(t, title)
    local v
    if title then v = t.title_font or t.style_title and "bundled:" .. t.style_title or t.font
    else v = t.font or t.style_font and "bundled:" .. t.style_font end
    if not v or v == "ui" then return nil, 1, true end
    local file = v:match("^bundled:(.*)$")
    if not file then return v, 1, true end
    local f = Theme.FONTS[file]
    if not f then return nil, 1, true end
    local bold = f.bold
    if bold == nil then bold = true elseif bold then bold = Theme.dir .. "/fonts/" .. bold end
    return Theme.dir .. "/fonts/" .. file, f.k, bold
end
function Theme.fontName(t, title)
    local v = title and t.title_font or not title and t.font or nil
    if v == "ui" then return "KOReader's font" end
    local file = v and v:match("^bundled:(.*)$")
    if file and Theme.FONTS[file] then return Theme.FONTS[file].name end
    if v then return (v:gsub(".*/", ""):gsub("%.%w+$", "")) end
    local own = title and t.style_title or not title and t.style_font or nil
    return own and Theme.FONTS[own].name .. " (theme)" or "KOReader's font"
end

function Theme.rgb(hex)
    return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end
function Theme.lum(hex)
    local r, g, b = Theme.rgb(hex)
    return 0.299 * r + 0.587 * g + 0.114 * b
end
function Theme.resolve(t, k)
    if t[k] then return t[k] end
    if k == "btn" or k == "heading" then return t.accent end
    if k == "btn_text" then return Theme.on(Theme.resolve(t, "btn")) end
    if k == "menu" then return t.card end
    if k == "menu_text" then
        local bg = Theme.resolve(t, "menu")
        return math.abs(Theme.lum(t.text) - Theme.lum(bg)) >= 90 and t.text or Theme.on(bg)
    end
end
-- Text color that stays readable on a spine or button.
function Theme.on(hex) return Theme.lum(hex) > 140 and "#2A1E1E" or "#FFFFFF" end
function Theme.mix(a, b, t)
    local r1, g1, b1 = Theme.rgb(a)
    local r2, g2, b2 = Theme.rgb(b)
    local function m(x, y) return math.floor(x + (y - x) * t + 0.5) end
    return string.format("#%02X%02X%02X", m(r1, r2), m(g1, g2), m(b1, b2))
end

return Theme
