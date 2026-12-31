--[[ A plant that grows when it is watered, and faster on days with some reading. One that nobody waters wilts. ]]
local BB = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")

local Art = require("ms_art")
local Data = require("ms_data")
local Popup = require("ms_popup")
local Store = require("ms_store")
local Theme = require("ms_theme")

local M = {}
local SHEET, CELL = Theme.dir .. "/scenes/friends/plants.png", 240
local kept, order = {}, {}
local function picture(col, row, size)
    size = math.max(8, math.floor(size))
    local key = col .. "." .. row .. "." .. size
    if not kept[key] then
        kept[key] = Art.cut(SHEET, col * CELL, row * CELL, CELL, CELL, size, size)
        order[#order + 1] = key
        if #order > 10 then local old = table.remove(order, 1); if kept[old] then kept[old]:free(); kept[old] = nil end end
    end
    return kept[key]
end
local function show(c, col, row, x, y, size)
    local bb = picture(col, row, size)
    if not bb then return end
    local kind, w, h = bb:getType(), bb:getWidth(), bb:getHeight()
    if kind == BB.TYPE_BBRGB32 or kind == BB.TYPE_BB8A then c.bb:pmulalphablitFrom(bb, math.floor(x), math.floor(y), 0, 0, w, h)
    else c.bb:blitFrom(bb, math.floor(x), math.floor(y), 0, 0, w, h) end
end
local function today() return os.date("%Y-%m-%d") end
local function readToday() return (Data.summary and Data.summary.today_minutes or 0) >= 1 end

-- ---------------------------------------------------------------- the plant
M.KINDS = { monstera = { name = "Monstera", row = 0, dies = 7 }, flower = { name = "Flowers", row = 2 } }
local STEPS = { 0, 1, 3, 7, 14, 24 } -- waterings until each size
local WORDS = {
    monstera = { "Just seeds", "A sprout!", "First leaves", "Its first split leaf", "Looking tall", "Full grown" },
    flower = { "Just seeds", "A sprout!", "First leaves", "It has buds!", "First bloom!", "In full bloom" },
}
local function noon(day) local y, m, d = day:match("(%d+)-(%d+)-(%d+)"); return os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 } end
local function since(day) return math.floor((noon(today()) - noon(day)) / 86400 + 0.5) end
-- nil without a plant. dry: days without water.
function M.plant()
    local p = Store.get("plant")
    if not p or not M.KINDS[p.kind] then return end
    local dry = math.max(0, since(p.watered or p.born))
    -- read on a day it was watered: it grows twice
    if p.watered == today() and p.bonus ~= p.watered and readToday() then p.bonus = p.watered; p.grown = p.grown + 1; Store.set("plant", p) end
    local size = 1
    for i, n in ipairs(STEPS) do if p.grown >= n then size = i end end
    local dies = M.KINDS[p.kind].dies
    return { p = p, kind = M.KINDS[p.kind], size = size, dry = dry, dead = dies and dry >= dies or false, wilted = dry >= 3, left = dies and dies - dry, more = STEPS[size + 1] and STEPS[size + 1] - p.grown }
end
function M.sow(kind) Store.set("plant", { kind = kind, born = today(), grown = 0 }) end
function M.water()
    local s = M.plant()
    if not s or s.dead or s.p.watered == today() then return false end
    s.p.watered = today(); s.p.grown = s.p.grown + 1
    Store.set("plant", s.p)
    return true
end
local function days(n) return n .. (n == 1 and " day" or " days") end
function M.words(s) -- a title, and how it is doing
    if s.dead then return "Oh no.", "It dried up after " .. days(s.dry) .. " without water." end
    local title = WORDS[s.p.kind][s.size]
    if s.p.watered == today() then return title, s.p.bonus == today() and "Watered. Your reading helped it grow!" or "Watered. Read today and it grows faster." end
    if s.wilted then return title, s.left and "It's wilting! " .. days(s.left) .. " left to save it." or "It's wilting. It misses you." end
    if s.dry == 0 then return title, "Give it some water to start." end
    return title, "Thirsty today."
end
function M.draw(c, s, x, y, size) show(c, s and (s.dead and 6 or s.size - 1) or 5, s and s.kind.row + (not s.dead and s.wilted and 1 or 0) or 0, x, y, size) end
function M.choose(app)
    Popup.choose("What do you want to grow?", { { "monstera", "A monstera. It dies if you forget it for a week" }, { "flower", "Flowers. They wilt, but they forgive you" } }, nil,
        function(v) M.sow(v); app:refresh() end)
end
-- What the button under the plant does now.
function M.button(s)
    if not s then return "Plant something", M.choose end
    if s.dead then return "Start over", M.choose end
    if s.p.watered ~= today() then return "Water it", function(app) M.water(); app:refresh() end end
end
function M.about(app)
    local s = M.plant()
    if not s then return M.choose(app) end
    local d
    local title, how = M.words(s)
    local text = how .. "\n\n" .. s.kind.name .. ", planted " .. (since(s.p.born) == 0 and "today" or days(since(s.p.born)) .. " ago") .. "."
    if not s.dead and s.more then text = text .. " " .. s.more .. (s.more == 1 and " more drink" or " more drinks") .. " until it grows again. A day you read counts twice." end
    local rows = {}
    local label, act = M.button(s)
    if label then rows[1] = { { text = label, on = true, callback = function() UIManager:close(d); act(app) end } } end
    rows[#rows + 1] = { { text = "Grow something else", callback = function()
        UIManager:close(d)
        if s.dead then return M.choose(app) end
        Popup.ask({ text = "Give this one away and start from seeds?", ok_text = "Start over", ok_callback = function() M.choose(app) end })
    end }, { text = "Close", callback = function() UIManager:close(d) end } }
    d = Popup.menu{ title = title, text = text, emote = function(c, x, y, size) M.draw(c, s, x, y, size) end, buttons = rows }
end

return M
