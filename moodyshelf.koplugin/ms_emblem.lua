--[[ The symbol that goes with a style: used on spines, trackers, rewards and the clock.
Shapes are drawn from code in a -1..1 box. ]]
local Shapes = require("ms_shapes")
local E = {}

E.LIST = {
    { "rose", "Rose", "rose", "roses" }, { "bow", "Bow", "bow", "bows" }, { "heart", "Heart", "heart", "hearts" },
    { "star", "Star", "star", "stars" }, { "moon", "Moon", "moon", "moons" }, { "book", "Book", "book", "books" },
    { "leaf", "Leaf", "leaf", "leaves" }, { "flower", "Flower", "flower", "flowers" }, { "gem", "Gem", "gem", "gems" },
    { "mug", "Mug", "mug", "mugs" }, { "flame", "Flame", "flame", "flames" }, { "dragon", "Dragon", "dragon", "dragons" },
    { "owl", "Owl", "owl", "owls" }, { "mushroom", "Mushroom", "mushroom", "mushrooms" },
    { "yarn", "Ball of yarn", "ball of yarn", "balls of yarn" },
    { "kiss", "Kiss", "kiss", "kisses" }, { "zigzag", "Zigzag", "zigzag", "zigzags" },
}
function E.valid(id) for _, e in ipairs(E.LIST) do if e[1] == id then return true end end return false end
function E.noun(id, n) for _, e in ipairs(E.LIST) do if e[1] == id then return n == 1 and e[3] or e[4] end end return "stars" end

local function bez(out, p0, p1, p2, p3)
    for i = 0, 10 do
        local t = i / 10
        local u = 1 - t
        local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
        out[#out + 1] = { a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1], a * p0[2] + b * p1[2] + c * p2[2] + d * p3[2] }
    end
    return out
end
local function mirror(p) local o = {}; for i, q in ipairs(p) do o[i] = { -q[1], q[2] } end return o end
local function circle(cx, cy, r, n)
    local o = {}
    for i = 0, (n or 24) - 1 do local a = i / (n or 24) * 2 * math.pi; o[#o + 1] = { cx + r * math.cos(a), cy + r * math.sin(a) } end
    return o
end
local function polar(f, n)
    local o = {}
    for i = 0, n - 1 do local a = i / n * 2 * math.pi; local r = f(a); o[#o + 1] = { r * math.sin(a), -r * math.cos(a) } end
    return o
end

-- fill: closed outlines. detail: open lines on top. leaf = true uses the second color.
local make = {}
function make.heart()
    local p = {}
    for i = 0, 39 do
        local t = i / 40 * 2 * math.pi
        p[#p + 1] = { math.sin(t) ^ 3, -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16 }
    end
    return { fill = { p }, detail = {} }
end
function make.bow()
    local tail = { { -0.06, 0.08 }, { -0.62, 0.92 }, { -0.40, 0.80 }, { -0.26, 1.0 }, { 0.06, 0.16 } }
    local loop = {}
    bez(loop, { 0, -0.10 }, { -0.35, -0.55 }, { -0.95, -0.90 }, { -1, -0.48 })
    bez(loop, { -1, -0.48 }, { -1.02, -0.12 }, { -1, 0.36 }, { -0.74, 0.30 })
    bez(loop, { -0.74, 0.30 }, { -0.45, 0.24 }, { -0.2, 0.14 }, { 0, 0.06 })
    local fold1, fold2 = { { -0.24, -0.08 }, { -0.70, -0.36 } }, { { -0.24, 0.0 }, { -0.68, 0.06 } }
    return { fill = { tail, mirror(tail), loop, mirror(loop), circle(0, -0.02, 0.2, 16) }, detail = { fold1, mirror(fold1), fold2, mirror(fold2) } }
end
function make.rose()
    local spiral = {}
    for i = 0, 40 do
        local a = i / 40 * 4.4 * math.pi
        local r = 0.08 + 0.50 * i / 40
        spiral[#spiral + 1] = { r * math.cos(a), -0.12 + r * math.sin(a) }
    end
    local bloom = polar(function(a) return 0.74 + 0.07 * math.cos(5 * a) end, 50)
    for _, q in ipairs(bloom) do q[2] = q[2] - 0.12 end
    local leaf = {}
    bez(leaf, { -0.05, 0.62 }, { -0.35, 0.35 }, { -0.8, 0.45 }, { -1, 0.85 })
    bez(leaf, { -1, 0.85 }, { -0.65, 1.02 }, { -0.25, 1.0 }, { -0.05, 0.62 })
    return { fill = { leaf, mirror(leaf), bloom }, second = { true, true }, detail = { spiral } }
end
function make.star()
    local p = {}
    for i = 0, 9 do
        local a, r = -math.pi / 2 + i * math.pi / 5, i % 2 == 0 and 1 or 0.45
        p[#p + 1] = { r * math.cos(a), 0.05 + r * math.sin(a) }
    end
    return { fill = { p }, detail = {} }
end
function make.moon()
    local cx, cy, r, dx, dy, q = -0.08, 0, 0.94, 0.42, -0.16, 0.74
    local d = math.sqrt(dx * dx + dy * dy)
    local dir = math.atan2(dy, dx)
    local a = math.acos((r * r - q * q + d * d) / (2 * d * r))
    local b = math.acos((q * q - r * r + d * d) / (2 * d * q))
    local p = {}
    for i = 0, 30 do local t = dir + a + (2 * math.pi - 2 * a) * i / 30; p[#p + 1] = { cx + r * math.cos(t), cy + r * math.sin(t) } end
    for i = 0, 24 do local t = dir + math.pi + b - 2 * b * i / 24; p[#p + 1] = { cx + dx + q * math.cos(t), cy + dy + q * math.sin(t) } end
    return { fill = { p }, detail = {} }
end
function make.book()
    local page = {}
    bez(page, { -1, -0.52 }, { -0.7, -0.72 }, { -0.25, -0.68 }, { 0, -0.42 })
    bez(page, { 0, 0.74 }, { -0.25, 0.50 }, { -0.7, 0.46 }, { -1, 0.64 })
    local l1, l2 = { { -0.78, -0.24 }, { -0.24, -0.16 } }, { { -0.78, 0.10 }, { -0.24, 0.18 } }
    return { fill = { page, mirror(page) }, detail = { l1, mirror(l1), l2, mirror(l2) } }
end
function make.leaf()
    local p = {}
    bez(p, { 0.55, -1 }, { -0.5, -0.8 }, { -1.05, 0.1 }, { -0.35, 0.62 })
    bez(p, { -0.35, 0.62 }, { 0.5, 0.75 }, { 0.9, -0.2 }, { 0.55, -1 })
    return { fill = { p }, detail = { { { -0.62, 1 }, { -0.1, 0.2 }, { 0.3, -0.5 } }, { { -0.1, 0.2 }, { -0.42, 0.02 } }, { { -0.1, 0.2 }, { 0.32, 0.16 } } } }
end
function make.flower()
    return { fill = { polar(function(a) return 0.52 + 0.46 * math.abs(math.cos(2.5 * a)) end, 80), circle(0, 0, 0.24, 18) }, second = { false, true }, detail = {} }
end
function make.gem()
    return { fill = { { { -0.6, -0.7 }, { 0.6, -0.7 }, { 1, -0.2 }, { 0, 0.9 }, { -1, -0.2 } } },
        detail = { { { -1, -0.2 }, { 1, -0.2 } }, { { -0.35, -0.2 }, { 0, 0.9 }, { 0.35, -0.2 }, { 0, -0.7 }, { -0.35, -0.2 } } } }
end
function make.mug()
    local h1, h2 = {}, {}
    bez(h1, { 0.45, -0.12 }, { 1.05, -0.22 }, { 1.05, 0.62 }, { 0.4, 0.52 })
    bez(h2, { 0.42, 0.32 }, { 0.78, 0.38 }, { 0.78, 0.02 }, { 0.44, 0.08 })
    for _, q in ipairs(h2) do h1[#h1 + 1] = q end
    local body = { { -0.8, -0.28 }, { 0.5, -0.28 }, { 0.44, 0.55 }, { 0.22, 0.85 }, { -0.52, 0.85 }, { -0.74, 0.55 } }
    local s1, s2 = {}, {}
    bez(s1, { -0.4, -0.45 }, { -0.62, -0.65 }, { -0.2, -0.75 }, { -0.4, -1 })
    bez(s2, { 0.08, -0.45 }, { -0.14, -0.65 }, { 0.28, -0.75 }, { 0.08, -1 })
    return { fill = { h1, body }, detail = {}, always = { s1, s2 } }
end

function make.zigzag() -- the lines on every 90s bag
    local top, low = {}, {}
    for i = 0, 4 do
        local x, y = -0.8 + i * 0.4, i % 2 == 0 and 0.3 or -0.3
        top[#top + 1] = { x, y - 0.26 }; table.insert(low, 1, { x, y + 0.26 })
    end
    for _, q in ipairs(low) do top[#top + 1] = q end
    return { fill = { top }, detail = {} }
end
function make.kiss()
    local up, low = {}, {}
    bez(up, { -1, -0.06 }, { -0.7, -0.4 }, { -0.4, -0.6 }, { -0.18, -0.57 }); bez(up, { -0.18, -0.57 }, { -0.05, -0.55 }, { 0, -0.5 }, { 0, -0.43 })
    bez(up, { 0, -0.43 }, { 0, -0.5 }, { 0.05, -0.55 }, { 0.18, -0.57 }); bez(up, { 0.18, -0.57 }, { 0.4, -0.6 }, { 0.7, -0.4 }, { 1, -0.06 })
    bez(up, { 1, -0.06 }, { 0.62, -0.16 }, { 0.3, -0.14 }, { 0, -0.09 }); bez(up, { 0, -0.09 }, { -0.3, -0.14 }, { -0.62, -0.16 }, { -1, -0.06 })
    bez(low, { -0.92, 0.06 }, { -0.6, 0.03 }, { -0.3, 0.09 }, { 0, 0.09 }); bez(low, { 0, 0.09 }, { 0.3, 0.09 }, { 0.6, 0.03 }, { 0.92, 0.06 })
    bez(low, { 0.92, 0.06 }, { 0.68, 0.42 }, { 0.38, 0.62 }, { 0, 0.62 }); bez(low, { 0, 0.62 }, { -0.38, 0.62 }, { -0.68, 0.42 }, { -0.92, 0.06 })
    local d = {}
    for _, q in ipairs({ { -0.36, -0.42, -0.2 }, { 0.36, -0.42, -0.2 }, { -0.4, 0.18, 0.42 }, { 0, 0.2, 0.48 }, { 0.4, 0.18, 0.42 } }) do d[#d + 1] = { { q[1], q[2] }, { q[1] * 1.1, q[3] } } end
    return { fill = { up, low }, detail = d }
end
function make.yarn()
    local d = {}
    for _, q in ipairs({ { -0.6, -0.5 }, { -0.6, -0.15 }, { -0.6, 0.2 }, { 0.9, 0.15 }, { 0.9, 0.5 } }) do
        local a, y = q[1], q[2]
        local x = math.sqrt(math.max(0, 0.86 - y * y))
        local l, ca, sa = {}, math.cos(a), math.sin(a)
        for i = 0, 8 do
            local u = i / 8 * 2 - 1
            local px, py = u * x * 0.92, y - (1 - u * u) * 0.22
            l[#l + 1] = { px * ca - py * sa, px * sa + py * ca }
        end
        d[#d + 1] = l
    end
    return { fill = { circle(0, 0, 0.94, 36) }, detail = d }
end

local cache = {}
local function shape(id)
    if not cache[id] then cache[id] = Shapes[id] or (make[id] or make.star)() end
    return cache[id]
end
local function place(p, cx, cy, r, flip)
    local o = {}
    local sx = flip and -r or r
    for i, q in ipairs(p) do o[i] = { cx + q[1] * sx, cy + q[2] * r } end
    return o
end

-- opts: color, color2 (leaves, flower centers), line, filled (default true), bg (hides what's behind an outline)
function E.draw(c, id, cx, cy, r, o)
    local s = shape(id)
    local lw = math.max(1.2, r * 0.09)
    local filled = o.filled ~= false
    local line = o.line or o.color
    for i, p in ipairs(s.fill) do
        local q = place(p, cx, cy, r, o.flip)
        local role = s.roles and s.roles[i]
        if role == "light" or role == "dark" then
            if filled and r >= 7 then c:poly(q, role == "light" and (o.light or "#FFF7E6") or o.dark or "#2A1E1E")
            elseif not filled and r >= 14 then c:stroke(q, true, lw, line) end
        elseif filled then
            c:poly(q, (role == "second" or s.second and s.second[i]) and o.color2 or o.color)
            if o.line then c:stroke(q, true, lw, o.line) end
        else
            if o.bg then c:poly(q, o.bg) end
            c:stroke(q, true, lw, line)
        end
    end
    if r >= 9 then
        for _, p in ipairs(s.detail) do c:stroke(place(p, cx, cy, r, o.flip), false, lw, filled and (o.detail or o.line or line) or line) end
    end
    for _, p in ipairs(s.always or {}) do c:stroke(place(p, cx, cy, r, o.flip), false, lw * 1.3, filled and o.color or line) end
end

return E
