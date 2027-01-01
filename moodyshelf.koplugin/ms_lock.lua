--[[ The lock screen. Pictures, covers and reading progress are KOReader's own sleep screen, only set here.
"My theme" is ours: the theme's shelf with the open book on it, drawn when the device goes to sleep. ]]
local BB = require("ffi/blitbuffer")
local Geom = require("ui/geometry")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local logger = require("logger")

local Art = require("ms_art")
local Canvas = require("ms_canvas")
local Deco = require("ms_deco")
local Popup = require("ms_popup")
local Store = require("ms_store")
local Theme = require("ms_theme")
local S = Canvas.S

local Lock = {}
local WORDS = {
    dragon = "The dragon sleepeth", coquette = "Beauty sleep, darling", owl = "Even night owls rest", academic = "The library is closed", cottage = "The garden is asleep",
    gothic = "Dream of me", rose = "This author has retired for the evening", plain = "THE MOODY SHELF IS ASLEEP", receipt = "CLOSED. PLEASE COME AGAIN", casefile = "The trail has gone cold. For now.",
    brigand = "Lying low until morning", wizard = "Lights out in the tower", wizard_bw = "Lights out in the tower", yarn = "Stitches can wait till morning", lace = "Do not disturb. I’m at the good part.", jams = "Quiet Storm. Do not disturb.",
}
function Lock.words() return Store.get("lock_words") or WORDS[Store.theme().style] or "Sweet dreams" end

local function instance(path) local m = package.loaded[path]; return type(m) == "table" and m.instance or nil end
-- title, author, how far, and the cover: from the open book, or the one that was read last
local function book()
    local ui = instance("apps/reader/readerui")
    if ui and ui.document then
        local f = require("ms_panel").reading({ ui = ui })
        return { title = f.title, author = f.author, q = f.q, where = f.percent, file = ui.document.file, document = ui.document, ui = ui }
    end
    local Data = require("ms_data")
    Data.ensure()
    local b = Data.current()
    if not b then return end
    local q = Data.progress(b)
    return { title = b.title, author = b.authors and b.authors[1], q = q, where = math.floor(q * 100 + 0.5) .. "%", file = b.file }
end
local function cover(b, w, h)
    if not b or not b.file then return end
    local bb = require("ms_data").cover({ file = b.file }, w, h)
    if not bb and b.document and b.ui.bookinfo then
        local img = b.ui.bookinfo:getCoverImage(b.document)
        bb = img and require("ui/renderimage"):scaleBlitBuffer(img, w, h, true)
    end
    return bb
end

function Lock.draw(w, h, words) -- words: for a picture to share
    local t = Store.theme()
    local bb = BB.new(w, h, Screen.bb:getType())
    local c = Canvas.new(bb, t)
    local app = { body = { dimen = Geom:new{ x = 0, y = 0, w = w, h = h } } }
    require("ms_screen").wallpaper(app, c)
    if app.wall then app.wall:free() end
    local b = (words or Store.get("lock_book", true)) and book() or nil
    local style = t.style or "plain"
    if style == "lace" then Art.draw(c, style, "drape", 0, 0, w, math.floor(w * 196 / 1264)) end
    if style == "jams" then Art.draw(c, style, "drape", 0, 0, w, math.floor(w * 420 / 1264)) end
    -- the shelf
    local base = math.floor(h * 0.70)
    local x, ph = 0, math.floor(w * 50 / 1264)
    local ch = math.floor(h * 0.44)
    local cw = math.floor(ch * 0.667)
    local list = Deco.active(style)
    if #list == 0 and Store.get("deco_shelves", "other") ~= "none" then list = Deco.built(style) end
    local prowler -- he walks in front of the book
    if style == "jams" and Store.get("deco_shelves", "other") ~= "none" then
        local rest, readman = {}, nil
        for _, d in ipairs(list) do if d.id == "jams/panther" then prowler = d elseif d.id == "jams/readman" then readman = d elseif d.id ~= "jams/earrings" then rest[#rest + 1] = d end end
        list = readman and { readman } or rest -- the Readman is always beside the book, unless it was turned off
    end
    local day = tonumber(os.date("%j"))
    local side = (w - cw) / 2 - S(34)
    local function stand(d, cx, room, tall)
        local k = math.min(room / d.w, tall / d.h)
        local dw, dh = math.max(1, math.floor(d.w * k)), math.max(1, math.floor(d.h * k))
        Deco.draw(c, d, cx - dw / 2, base + S(1), dw, dh)
    end
    if b then
        local cx = math.floor((w - cw) / 2)
        if #list > 0 and not prowler then stand(list[day % #list + 1], S(24) + side / 2, side, h * 0.24) end
        if #list > 1 or prowler and #list > 0 then stand(list[(day + 1) % #list + 1], w - S(24) - side / 2, side, h * 0.24) end
        c:rect(cx - S(3), base - ch - S(3), cw + S(6), ch + S(3), t.card)
        c:border(cx - S(3), base - ch - S(3), cw + S(6), ch + S(3), S(1), 0, t.border)
        local img = cover(b, cw, ch)
        if img then c:image(img, cx, base - ch); img:free()
        else
            local bg = t.spines[#(b.title or "") % #t.spines + 1]
            c:rect(cx, base - ch, cw, ch, bg)
            c:paragraph(b.title or "", cx + S(16), base - ch + S(60), cw - S(32), 5, { size = 24, title = true, bold = true, align = "center", color = Theme.on(bg) })
        end
        if prowler then stand(prowler, w * 0.235, w * 0.43, h) end -- in front of the book
    elseif prowler then stand(prowler, w * 0.3, w * 0.54, h); if #list > 0 then stand(list[day % #list + 1], w * 0.79, w * 0.3, h * 0.3) end
    else for i = 0, math.min(2, #list - 1) do stand(list[(day + i) % #list + 1], w * (2 * i + 1) / 6, w * 0.29, h * 0.36) end end
    if not Art.draw(c, style, "plank", x, base - S(2), w, ph) then c:rect(0, base, w, S(10), t.border) end
    -- the words
    local cardw = math.min(w - 2 * S(28), S(520))
    local cy, cx = base + ph + S(18), math.floor((w - cardw) / 2)
    local cardh = b and S(150) or S(76)
    if t.frame ~= "tacks" then c:rrect(cx - S(2), cy - S(2), cardw + S(4), cardh + S(4), S(t.radius) + S(2), Theme.mix(t.text, t.card, 0.25)) end
    local solid = Theme.copy(t)
    solid.card_style, solid.roomy = "filled", true
    c.theme = solid
    require("ms_widgets").frame(c, cx, cy, cardw, cardh)
    c.theme = t
    local inner = cardw - S(44)
    local function line(str, y, size, o)
        while size > 11 and c:measure(str, size, o) > inner do size = size - 1 end
        o.size, o.align, o.w = size, "center", inner
        c:text(str, cx + S(22), y, o)
        return y + select(2, c:measure("Ag", size, o))
    end
    local y = line(words or Lock.words(), cy + S(16), 25, { title = true, bold = true, color = Theme.resolve(t, "heading") })
    if b then
        y = line(b.title .. (b.author and b.author ~= "" and ", " .. b.author or ""), y + S(4), 16, { color = t.text })
        local bw = inner * 0.72
        local bx, by = cx + S(22), cy + cardh - S(34)
        local _, th = c:measure("Ag", 15, { bold = true })
        c:rrect(bx, by, bw, S(9), S(5), Theme.mix(t.card, t.border, 0.45))
        if b.q > 0 then c:rrect(bx, by, math.max(S(9), bw * b.q), S(9), S(5), t.accent) end
        local q = S(26)
        Art.draw(c, style, "gold", math.max(bx, math.min(bx + bw - q, bx + bw * b.q - q / 2)), by + S(4) - q / 2, q, q)
        c:text(b.where .. " read", bx + bw, by + S(4) - th / 2, { size = 15, bold = true, align = "right", w = inner - bw, color = t.text })
    end
    Art.free()
    return bb
end

-- ---- KOReader's sleep screen
local function get(k) return G_reader_settings:readSetting(k) end
function Lock.kind()
    if Store.get("lock_theme", false) then return "theme" end
    local v = get("screensaver_type")
    return v == "document_cover" and "picture" or v
end
function Lock.set(kind)
    Store.set("lock_theme", kind == "theme")
    if kind ~= "theme" then G_reader_settings:saveSetting("screensaver_type", kind == "picture" and "document_cover" or kind) end
end
function Lock.folder()
    local dir = Store.dir .. "/lockscreens"
    local lfs = require("libs/libkoreader-lfs")
    if lfs.attributes(dir, "mode") ~= "directory" then lfs.mkdir(dir) end
    return dir
end
local installed
function Lock.install()
    if installed then return end
    installed = true
    local ok, Saver = pcall(require, "ui/screensaver")
    if not ok or type(Saver) ~= "table" or not Saver.setup then return end
    local setup = Saver.setup
    Saver.setup = function(self, ...)
        local res = setup(self, ...)
        if self.ui and Store.get("lock_theme", false) then
            local w, h = Screen:getWidth(), Screen:getHeight()
            local fine, bb = pcall(Lock.draw, math.min(w, h), math.max(w, h))
            if fine and bb then
                if self.image and type(self.image) ~= "string" and self.image.free then self.image:free() end
                self.image, self.image_file = bb, nil
                self.screensaver_type, self.screensaver_background = "cover", "black"
                self.show_message = false
            else logger.warn("MoodyShelf: lock screen:", bb) end
        end
        return res
    end
end
-- How it will look; any tap closes it.
function Lock.preview()
    local w, h = Screen:getWidth(), Screen:getHeight()
    local ok, bb = pcall(Lock.draw, w, h)
    if not ok then logger.warn("MoodyShelf: lock screen:", bb) return Popup.note("The lock screen could not be drawn") end
    local GestureRange = require("ui/gesturerange")
    local Page = require("ui/widget/container/inputcontainer"):new{ name = "moodyshelf_lock", covers_fullscreen = true, dithered = true, dimen = Geom:new{ x = 0, y = 0, w = w, h = h } }
    for _, g in ipairs({ "tap", "hold", "swipe" }) do Page.ges_events["Leave" .. g] = { GestureRange:new{ ges = g, range = Page.dimen }, event = "Leave" } end
    if require("device"):hasKeys() then Page.key_events.Leave = { { require("device").input.group.Any or "Back" } } end
    function Page:getSize() return self.dimen end
    function Page:paintTo(to) to:blitFrom(bb, 0, 0, 0, 0, w, h) end
    require("ms_night").wrap(Page)
    function Page:onLeave() UIManager:close(self, "full") return true end
    function Page:onCloseWidget() bb:free() end
    UIManager:show(Page, "full")
end
-- A picture to share, a little smaller, with buttons below it: they are never part of the picture.
-- buttons: { { text, on, callback(page) }, ... }
function Lock.share(bb, buttons)
    local GestureRange = require("ui/gesturerange")
    local t = Popup.colors()
    local w, h = Screen:getWidth(), Screen:getHeight()
    local bar = S(39) + 2 * S(14)
    local k = math.min((h - bar - S(14)) / bb:getHeight(), (w - 2 * S(14)) / bb:getWidth())
    local pw, ph = math.floor(bb:getWidth() * k), math.floor(bb:getHeight() * k)
    local small = require("ui/renderimage"):scaleBlitBuffer(bb, pw, ph, false)
    local Page = require("ui/widget/container/inputcontainer"):new{ name = "moodyshelf_share", covers_fullscreen = true, dithered = true, dimen = Geom:new{ x = 0, y = 0, w = w, h = h }, buttons = buttons }
    Page.ges_events.Press = { GestureRange:new{ ges = "tap", range = Page.dimen } }
    if require("device"):hasKeys() then Page.key_events.Leave = { { require("device").input.group.Back } } end
    function Page:getSize() return self.dimen end
    function Page:paintTo(to)
        local c = Canvas.new(to, t)
        self.canvas = c
        c:rect(0, 0, w, h, t.card)
        local x, y = math.floor((w - pw) / 2), S(10)
        c:rect(x - S(2), y - S(2), pw + S(4), ph + S(4), t.border)
        to:blitFrom(small, x, y, 0, 0, pw, ph)
        local gap = S(8)
        local bw = (w - 2 * S(16) - (#self.buttons - 1) * gap) / #self.buttons
        for i, b in ipairs(self.buttons) do
            Popup.button({ gap = gap }, c, { text = b.text, on = b.on, enabled = b.enabled, callback = function() b.callback(self) end }, S(16) + (i - 1) * (bw + gap), h - S(39) - S(12), bw, S(39))
        end
    end
    require("ms_night").wrap(Page)
    function Page:onPress(_, ges)
        local f = self.canvas and self.canvas:hit(ges.pos.x, ges.pos.y, "tap")
        if f then f() end
        return true
    end
    function Page:update() UIManager:setDirty(self, require("ms_store").Refresh.touch(), nil, true) end
    function Page:onLeave() UIManager:close(self, "full") return true end
    function Page:onCloseWidget() small:free(); bb:free() end
    UIManager:show(Page, "full")
    return Page
end
return Lock
