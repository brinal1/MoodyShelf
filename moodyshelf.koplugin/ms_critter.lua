--[[ Two small things that talk: Moody the bookworm, dressed for each theme, and a widget with quotes.
Quotes are the reader's own highlights, and a few famous lines from old books that belong to everyone. ]]
local BB = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")

local Art = require("ms_art")
local Core = require("ms_core")
local Data = require("ms_data")
local Popup = require("ms_popup")
local Store = require("ms_store")

local M = {}

-- ---------------------------------------------------------------- quotes
local FAMOUS = {
    { "I declare after all there is no enjoyment like reading!", "Jane Austen, Pride and Prejudice" },
    { "The person, be it gentleman or lady, who has not pleasure in a good novel, must be intolerably stupid.", "Jane Austen, Northanger Abbey" },
    { "If I loved you less, I might be able to talk about it more.", "Jane Austen, Emma" },
    { "There is no charm equal to tenderness of heart.", "Jane Austen, Emma" },
    { "You pierce my soul. I am half agony, half hope.", "Jane Austen, Persuasion" },
    { "I am no bird; and no net ensnares me: I am a free human being with an independent will.", "Charlotte Brontë, Jane Eyre" },
    { "I would always rather be happy than dignified.", "Charlotte Brontë, Jane Eyre" },
    { "Whatever our souls are made of, his and mine are the same.", "Emily Brontë, Wuthering Heights" },
    { "There is no Frigate like a Book to take us Lands away.", "Emily Dickinson" },
    { "I'm not afraid of storms, for I'm learning how to sail my ship.", "Louisa May Alcott, Little Women" },
    { "She is too fond of books, and it has turned her brain.", "Louisa May Alcott, Work" },
    { "Beware; for I am fearless, and therefore powerful.", "Mary Shelley, Frankenstein" },
    { "Listen to them, the children of the night. What music they make!", "Bram Stoker, Dracula" },
    { "Some books are to be tasted, others to be swallowed, and some few to be chewed and digested.", "Francis Bacon, Of Studies" },
    { "We are such stuff as dreams are made on, and our little life is rounded with a sleep.", "William Shakespeare, The Tempest" },
    { "It's no use going back to yesterday, because I was a different person then.", "Lewis Carroll, Alice's Adventures in Wonderland" },
    { "Curiouser and curiouser!", "Lewis Carroll, Alice's Adventures in Wonderland" },
    { "I can resist everything except temptation.", "Oscar Wilde, Lady Windermere's Fan" },
    { "The books that the world calls immoral are books that show the world its own shame.", "Oscar Wilde, The Picture of Dorian Gray" },
    { "There is nothing more deceptive than an obvious fact.", "Arthur Conan Doyle, The Boscombe Valley Mystery" },
    { "It was the best of times, it was the worst of times.", "Charles Dickens, A Tale of Two Cities" },
    { "I have been bent and broken, but, I hope, into a better shape.", "Charles Dickens, Great Expectations" },
    { "Dear old world, you are very lovely, and I am glad to be alive in you.", "L. M. Montgomery, Anne of Green Gables" },
    { "Isn't it splendid to think of all the things there are to find out about?", "L. M. Montgomery, Anne of Green Gables" },
    { "Where you tend a rose, my lad, a thistle cannot grow.", "Frances Hodgson Burnett, The Secret Garden" },
    { "To die will be an awfully big adventure.", "J. M. Barrie, Peter and Wendy" },
    { "Second to the right, and straight on till morning.", "J. M. Barrie, Peter and Wendy" },
    { "All that we see or seem is but a dream within a dream.", "Edgar Allan Poe" },
    { "There is no place like home.", "L. Frank Baum, The Wonderful Wizard of Oz" },
    { "I am large, I contain multitudes.", "Walt Whitman, Song of Myself" },
    { "Call me Ishmael.", "Herman Melville, Moby-Dick" },
}
local mine, mine_of
local function highlights()
    if mine and mine_of == Data.loads then return mine end
    mine, mine_of = {}, Data.loads
    for _, b in ipairs(Data.books or {}) do
        for _, text in ipairs(b.quotes or {}) do mine[#mine + 1] = { text, (b.authors and b.authors[1] and b.authors[1] .. ", " or "") .. b.title, b } end
    end
    table.sort(mine, function(x, y) return Core.hash(x[1]) < Core.hash(y[1]) end) -- mixed, but the same every time
    return mine
end
function M.source() return Store.get("quote_from", "both") end
-- A new one every day, and with every tap.
function M.quote(ahead) -- ahead: so many quotes further on
    local from, own = M.source(), highlights()
    if from == "mine" and #own == 0 then return { "Highlight a line you love while you read, and it will show up here.", "Your highlights" } end
    local n = tonumber(os.date("%j")) + tonumber(os.date("%Y")) + Store.get("quote_n", 0) + (ahead or 0)
    -- two of three are the reader's own, once there are some
    if from == "mine" or from == "both" and #own > 0 and n % 3 ~= 0 then return own[(from == "both" and math.floor(n * 2 / 3) or n) % #own + 1] end
    return FAMOUS[n * 7 % #FAMOUS + 1]
end
function M.nextQuote(app, by) Store.set("quote_n", (Store.get("quote_n", 0) + (by or 1)) % 100000); app:refresh() end

-- ---------------------------------------------------------------- Simple UI's critters
-- Shown from Simple UI's own folder, and from the one where readers keep critters of their
-- own, as long as Simple UI is installed. Nothing of them is part of MoodyShelf.
local friends
local function image(dir, stem)
    for _, ext in ipairs({ "png", "svg" }) do
        local path = dir .. "/" .. stem .. "." .. ext
        if lfs.attributes(path, "mode") == "file" then return path end
    end
end
local function look(root, by_id)
    if lfs.attributes(root, "mode") ~= "directory" then return end
    local ok, iter, obj = pcall(lfs.dir, root)
    if not ok then return end
    for name in iter, obj do
        local path = root .. "/" .. name
        local stem = name:match("^([^.].*)%.png$") or name:match("^([^.].*)%.svg$")
        local id = stem or name
        local label = id:gsub("[_%-]+", " "):gsub("^%l", string.upper)
        if stem and lfs.attributes(path, "mode") == "file" then by_id[id] = { id = id, name = label, file = path }
        elseif name:sub(1, 1) ~= "." and name ~= "decor" and lfs.attributes(path, "mode") == "directory" and image(path, "neutral") then
            by_id[id] = { id = id, name = label, dir = path, file = image(path, "neutral") }
        end
    end
end
function M.friends(anew)
    if friends and not anew then return friends end
    local by_id = {}
    friends = {}
    local home = require("ms_ui").folder()
    if home then
        look(home .. "/modules/critter/assets", by_id)
        look(require("datastorage"):getSettingsDir() .. "/simpleui/sui_critters", by_id)
        for _, f in pairs(by_id) do friends[#friends + 1] = f end
        table.sort(friends, function(a, b) return a.name:lower() < b.name:lower() end)
    end
    return friends
end
-- ---------------------------------------------------------------- Moody's friends
-- Drawn for MoodyShelf, all in one picture: a row for each, their faces side by side.
M.CAST = {
    { id = "ms_paige", name = "Paige Turner", who = "Moody's big sister", row = 3 },
    { id = "ms_char", name = "Char", who = "the dragon", row = 0 },
    { id = "ms_hugh", name = "Hugh Knew", who = "the owl", row = 1 },
    { id = "ms_maggie", name = "Maggie", who = "the highland cow", row = 2 },
    { id = "ms_sula", name = "Sula", row = 4 },
    { id = "ms_adrian", name = "Adrian", row = 5 },
    { id = "ms_keli", name = "Keli", row = 6 },
    { id = "ms_eli", name = "Eli", row = 7 },
}
local SHEET = require("ms_theme").dir .. "/scenes/friends/faces.png"
local CELL, COLUMN = 240, { happy = 0, sleepy = 1, cheer = 2, love = 3, think = 4 }
-- The one chosen in Simple UI, if it can be asked.
function M.theirs()
    local ok, s = pcall(function() return package.loaded["infra/sui_store"] end)
    if not ok or type(s) ~= "table" or not s.get then return end
    local fine, id = pcall(s.get, s, "simpleui_critter_cfg_pick")
    return fine and (id or "suey") or nil
end
-- nil: Moody
function M.guest()
    local id = Store.get("critter_who")
    if not id then return end
    for _, f in ipairs(M.CAST) do if f.id == id then return f end end
    for _, f in ipairs(M.friends()) do if f.id == id then return f end end
end
local FACE = { happy = "happy", sleepy = "sleepy", cheer = "cheer", love = "love", think = "curious" }
local drawn, shelf = {}, {}
-- Small pictures are pixel art: they grow by whole steps, so that the pixels stay sharp.
local function portrait(f, mood, size)
    local path = f.row and f.id .. mood or f.dir and image(f.dir, FACE[mood] or mood) or f.file
    local key = path .. "|" .. size
    if drawn[key] then return drawn[key] end
    local ok, bb, straight = pcall(function()
        local RenderImage = require("ui/renderimage")
        if f.row then return Art.cut(SHEET, (COLUMN[mood] or 0) * CELL, f.row * CELL, CELL, CELL, size, size) end
        if path:sub(-4) == ".svg" then
            local svg, plain_alpha = RenderImage:renderSVGImageFile(path, size, size)
            return svg, plain_alpha
        end
        local img = RenderImage:renderImageFile(path, false)
        if not img then return end
        local w, h = img:getWidth(), img:getHeight()
        if math.max(w, h) <= 64 and math.max(w, h) <= size then
            local k = math.floor(size / math.max(w, h))
            if k < 2 then return img end
            local big = img:scale(w * k, h * k)
            img:free()
            return big
        end
        local k = size / math.max(w, h)
        return RenderImage:scaleBlitBuffer(img, math.max(1, math.floor(w * k)), math.max(1, math.floor(h * k)), true)
    end)
    if not ok or not bb then return end
    drawn[key] = { bb = bb, straight = straight }
    shelf[#shelf + 1] = key
    if #shelf > 6 then
        local old = table.remove(shelf, 1)
        drawn[old].bb:free()
        drawn[old] = nil
    end
    return drawn[key]
end

-- ---------------------------------------------------------------- the bookworm
function M.name()
    local f = M.guest()
    if f then return Store.get("critter_name_" .. f.id, f.name) end
    return Store.get("critter_name", "Moody")
end
function M.rename(v) local f = M.guest(); Store.set(f and "critter_name_" .. f.id or "critter_name", v ~= "" and v or nil) end
-- { mood, line, only when... }. {book} {left} {streak} {minutes} {goal} {done} are filled in.
local LINES = {
    morning = { { "happy", "Good morning! One page before the world wakes up?" }, { "sleepy", "Morning already? I was up reading." }, { "happy", "Rise and read!" } },
    afternoon = { { "happy", "Hi! I saved your seat." }, { "think", "Is it too early for a reading break? No. It is not." }, { "happy", "I've been guarding your bookmark." } },
    evening = { { "love", "Evening. Blanket, tea, book. In that order." }, { "happy", "The best part of the day: chapter time." }, { "happy", "Cozy up. I'll hold the page." } },
    night = { { "sleepy", "One more chapter… that's what you said last time." }, { "sleepy", "It's late. I won't tell anyone." }, { "think", "Sleep, or find out what happens? Hard one." } },
    any = { { "think", "I've eaten a few books. The endings were the best part." }, { "happy", "I'm a bookworm. It says so on my book." }, { "love", "You have excellent taste in books." }, { "think", "Is a pile of unread books a problem or a personality?" },
        { "happy", "Turn the page. I want to see too." }, { "think", "Bookmarks are just tiny promises." }, { "cheer", "New book smell! Even on a screen, I pretend." }, { "happy", "I read over your shoulder. Hope that's okay." } },
    book = { { "think", "What do you think happens next in {book}?" }, { "happy", "{book} is waiting for us." }, { "love", "I really like {book}. No spoilers!" }, { "think", "{left}% of {book} to go. I'm not ready." } },
    close = { { "cheer", "So close to the end of {book}!" }, { "love", "Only {left}% left of {book}. Hold my hand." } },
    none = { { "think", "We need a new book. Shall we look?" }, { "happy", "So many books, and all of them unopened." } },
    today = { { "cheer", "{minutes} minutes today. Look at you!" }, { "happy", "{minutes} minutes so far. My kind of day." } },
    goal = { { "cheer", "Daily goal: done! I'm doing a wiggle." }, { "cheer", "You met your goal! Snack time." }, { "love", "Goal met. I'm so proud of you." } },
    quiet = { { "happy", "No reading yet today. Even one page counts." }, { "think", "Our book misses you a little." } },
    streak = { { "cheer", "{streak} days in a row!" }, { "love", "{streak} days of reading. We're on a roll." } },
    done = { { "cheer", "{done} books this year! Where do you put them all?" }, { "love", "{done} books finished this year. Wow." } },
    pat = { { "love", "Hehe. That's the spot." }, { "love", "Again, please!" }, { "cheer", "Best reader ever." }, { "love", "I'd purr, but I'm a worm." } },
}
local OWN = {
    dragon = { { "happy", "The crown is heavy. The book is heavier." }, { "think", "Dost thou think the dragon can read?" }, { "cheer", "To the library, on horseback!" } },
    coquette = { { "love", "Do you like my bow? I tied it myself." }, { "happy", "Pretty, clever and on chapter twelve." }, { "love", "Every page deserves a ribbon." } },
    owl = { { "sleepy", "The moon and I kept the light on for you." }, { "happy", "Night owls get the quietest chapters." }, { "sleepy", "I put my nightcap on. I'm still reading." } },
    academic = { { "think", "I have notes. Mostly doodles." }, { "happy", "Today's lecture: one more chapter." }, { "cheer", "Full marks for reading!" } },
    cottage = { { "love", "I picked these flowers for you." }, { "happy", "The kettle's on. The book's open." }, { "happy", "A good book grows on you, like moss." } },
    gothic = { { "love", "You look lovely in the dark, darling." }, { "think", "I only bite paper." }, { "happy", "Fall for the villain. I always do." } },
    rose = { { "love", "I pressed a rose in your page." }, { "happy", "I do adore a proper love story." }, { "think", "A letter came for you. It's 400 pages long." } },
    plain = { { "happy", "Extra, extra! Reader found on couch." }, { "think", "I'm writing about you. It's all good news." }, { "cheer", "Front page: you, with a book." } },
    receipt = { { "happy", "One book, extra chapters, coming up." }, { "think", "No refunds on emotional damage." }, { "cheer", "Your total today: one happy worm." } },
    casefile = { { "think", "I have a theory. It's always the butler." }, { "think", "Clue number one: you can't stop reading." }, { "happy", "This case stays open until the last page." } },
    brigand = { { "happy", "Hand over the book and nobody gets spoiled." }, { "cheer", "X marks the next chapter!" }, { "think", "The real treasure is an unread sequel." } },
    wizard = { { "cheer", "I cast… five more minutes!" }, { "think", "This potion smells like old paper." }, { "happy", "My hat says I belong in the library." } },
    jams = { { "happy", "Side B is where the plot gets good." }, { "love", "I made you a mixtape. It’s all audiobooks." }, { "think", "Be kind. Rewind. Then reread." } },
    lace = { { "love", "Is it warm in here, or is it chapter twelve?" }, { "happy", "I only wear lace for the good books." }, { "think", "Lipstick on the page? No idea whose." } },
    yarn = { { "happy", "Knit one, read two." }, { "think", "I dropped a stitch at the plot twist." }, { "love", "I made this hat. It took three audiobooks." } },
}
OWN.wizard_bw = OWN.wizard
-- A critter from Simple UI has no hat to talk about, and is no worm.
local CAST_LINES = {
    ms_paige = {
        any = { { "love", "I used to be a bookworm too. Then I turned a page." }, { "happy", "Moody's my baby brother. Did he tell you about his snacks?" }, { "think", "My wings are chapters nine and ten. Don't fold the corners." }, { "cheer", "Big sister rule: read first, clean later." }, { "think", "Moody thinks he'll get wings too. I told him to finish his book." }, { "happy", "I flutter. I float. I spoil nothing." } },
        morning = { { "happy", "Up already? Good. Wings out, book open." } },
        night = { { "sleepy", "I grew wings. I still didn't grow a bedtime." } },
        book = { { "love", "{book}? Oh honey, you're going to love what's coming." }, { "think", "I'd tell you about {book}, but big sisters keep secrets." } },
        close = { { "cheer", "{left}% left of {book}. Deep breath. I've got you." } },
        none = { { "think", "No book? Come here, let's find you one." } },
        today = { { "happy", "{minutes} minutes today. I'm telling Moody. He'll be jealous." } },
        goal = { { "cheer", "Goal met! Now that's a glow-up." } },
        quiet = { { "happy", "A slow day is still a day. One page, for me?" } },
        streak = { { "cheer", "{streak} days! See? Growth." } },
        done = { { "love", "{done} books this year. You've practically got wings." } },
        pat = { { "love", "Careful with the wings, sweetie." }, { "happy", "Aw. Moody never lets me have a turn." } },
    },
    ms_char = {
        any = { { "cheer", "I finished that one in a day. I was on fire." }, { "think", "I hoard books, not gold. Gold has no plot." }, { "happy", "This scene is hot. That wasn't me." }, { "love", "Need a warm spot to read? Come sit by me." }, { "think", "Why does the dragon always lose? Who's writing these?" }, { "happy", "Knights are overrated. Librarians, however…" } },
        morning = { { "sleepy", "Don't talk to me until I've had my embers." } },
        night = { { "sleepy", "Reading by firelight. My own." } },
        book = { { "cheer", "{book} is on fire! Not literally. I checked." }, { "think", "If there's a dragon in {book}, he'd better be the hero." } },
        close = { { "cheer", "{left}% of {book} left. Burn through it!" } },
        none = { { "think", "My hoard is right there. Take one. ONE." } },
        today = { { "cheer", "{minutes} minutes! You're heating up." } },
        goal = { { "cheer", "Goal: ROASTED." } },
        quiet = { { "think", "The fire's getting low. Toss in a chapter." } },
        streak = { { "cheer", "{streak} days! You're officially on fire." } },
        done = { { "love", "{done} books this year. That's a hoard. I'm proud. And a little jealous." } },
        pat = { { "love", "Mind the horns. Yes, there. Right there." }, { "happy", "If I purr, smoke comes out. Ignore it." } },
    },
    ms_hugh = {
        any = { { "think", "The butler did it? Hugh knew." }, { "happy", "A plot twist! Hugh knew." }, { "cheer", "Hoo's ready for the next chapter?" }, { "think", "Who? Whom. Never mind, keep reading." }, { "think", "I've read the footnotes. All of them. You're welcome." }, { "happy", "The hat isn't for show. I have a degree in chapters." } },
        morning = { { "sleepy", "Morning? That's my bedtime. Carry on without me." } },
        night = { { "cheer", "Now this is a proper hour for reading." } },
        book = { { "think", "I have a theory about {book}. It has footnotes." }, { "happy", "{book}. An excellent choice. Hugh knew you'd like it." } },
        close = { { "think", "{left}% to go in {book}. I know how it ends. Of course I do." } },
        none = { { "think", "No book? That is not a wise choice." } },
        today = { { "happy", "{minutes} minutes of study today. Very wise." } },
        goal = { { "cheer", "Goal met. Who knew? I did." } },
        quiet = { { "think", "Class is in session whenever you are." } },
        streak = { { "cheer", "{streak} days straight. That's what I call higher learning." } },
        done = { { "cheer", "{done} books this year. I'm preparing your diploma." } },
        pat = { { "love", "Hoo-hoo. Ahem. I mean, that will do." }, { "think", "Please don't ruffle the feathers. Fine. Once more." } },
    },
    ms_maggie = {
        any = { { "happy", "I can't see the page. It's the bangs. Read it to me?" }, { "love", "A good book is worth mooving for." }, { "think", "I've been chewing on that last chapter." }, { "cheer", "Udderly gripping!" }, { "happy", "Rain, hills, a book. What else is there?" }, { "think", "I had a bookmark. I ate it. Sorry." } },
        morning = { { "happy", "Mornin', love. Grass is wet, pages are dry." } },
        night = { { "sleepy", "The hills are quiet. Just us and the pages." } },
        book = { { "love", "How's {book}? I can only see the bottom half of it." }, { "happy", "{book} is a good one to graze on." } },
        close = { { "cheer", "{left}% left of {book}! I'm on the edge of my hay." } },
        none = { { "think", "No book? Well, that's a bare field." } },
        today = { { "happy", "{minutes} minutes today. Slow and steady, love." } },
        goal = { { "cheer", "Goal met! Holy cow! That's me." } },
        quiet = { { "happy", "No rush. I've been standing here all day anyway." } },
        streak = { { "cheer", "{streak} days! You're on a proper moove." } },
        done = { { "love", "{done} books this year. That's a whole herd!" } },
        pat = { { "love", "Ooh, behind the ears. Lovely." }, { "happy", "Mind the horns. They're wider than I remember." } },
    },
    ms_sula = {
        any = { { "happy", "Bow on. Book open. Let's go." }, { "cheer", "I read that in one sitting!" }, { "think", "I already know how it ends. I'm not telling." }, { "think", "Shh. She's about to find the letter." }, { "happy", "One more chapter, then bed. That's what I told my mom." }, { "love", "The best friend is always the best character. Always." } },
        morning = { { "happy", "I did my hair AND read a chapter. What did you do?" } },
        night = { { "sleepy", "I can't sleep yet. They haven't made up!" } },
        book = { { "think", "Okay, so in {book}, whose side are we on?" }, { "love", "I'd be friends with everybody in {book}. Almost everybody." } },
        close = { { "cheer", "Only {left}% left of {book}! Nobody talk to me!" } },
        none = { { "think", "You need a book. I have a list. It's long." } },
        today = { { "cheer", "{minutes} minutes, that's progress!" } },
        goal = { { "cheer", "Goal met! Do the dance. I'm already doing it." } },
        quiet = { { "think", "Zero minutes? I know you're not done for the day." } },
        streak = { { "cheer", "{streak} days in a row. We don't miss." } },
        done = { { "cheer", "{done} books this year! That needs a new bow." } },
        pat = { { "think", "You can pat my shoulder. Not the hair." }, { "happy", "Aww. High five instead?" } },
    },
    ms_adrian = {
        any = { { "cheer", "Okay, that part was so good." }, { "happy", "Just one more. I mean it this time." }, { "think", "I bet I can guess the twist." }, { "love", "I have a new favorite book. Don't tell my old one." }, { "think", "If they split up to look for clues, I'm out." }, { "happy", "I do all the voices when I read. All of them." } },
        morning = { { "sleepy", "I'm up. My eyes aren't. Read to me?" } },
        night = { { "sleepy", "I'm not asleep. I'm reading with my eyes closed." } },
        book = { { "cheer", "I'd make a movie of {book}. I'd play everybody." }, { "think", "Wait, go back a page in {book}. Did you catch that?" } },
        close = { { "cheer", "{left}% left of {book}! Go, go, go!" } },
        none = { { "happy", "Pick any book. I'll make popcorn." } },
        today = { { "cheer", "{minutes} minutes! Level up!" } },
        goal = { { "cheer", "GOAL! The crowd goes wild!" } },
        quiet = { { "happy", "Bet you can't read just one page. Bet." } },
        streak = { { "cheer", "{streak} days! New high score!" } },
        done = { { "cheer", "{done} books this year? That's boss level." } },
        pat = { { "happy", "Hey, watch the curls!" }, { "love", "Okay, that was kind of nice." } },
    },
    ms_keli = {
        any = { { "happy", "I saved you a spot in the reading fort." }, { "love", "Can we read the cute part again?" }, { "cheer", "New chapter! New chapter!" }, { "think", "My bookmark is a ribbon. My other bookmark is a sock." }, { "love", "I named all my books. This one's Gerald." }, { "happy", "Do you think the horse is okay? I need the horse to be okay." } },
        morning = { { "cheer", "Good morning! I already picked today's bow AND today's book!" } },
        night = { { "sleepy", "Wake me up at the good part." } },
        book = { { "love", "I'm sending {book} a friendship bracelet." }, { "think", "Are they going to kiss in {book}? Don't tell me. Tell me." } },
        close = { { "think", "Only {left}% left of {book}? But I just moved in!" } },
        none = { { "cheer", "Ooh, no book yet? Can I pick? Please?" } },
        today = { { "cheer", "{minutes} minutes! That gets a sticker." } },
        goal = { { "cheer", "You did it! Two stickers!" } },
        quiet = { { "happy", "The fort's still up. Come in whenever." } },
        streak = { { "cheer", "{streak} days! I'm running out of stickers!" } },
        done = { { "love", "{done} books this year! I made each one a tiny blanket." } },
        pat = { { "love", "Yay! Now I pat you." }, { "cheer", "Pat, pat! Best day!" } },
    },
    ms_eli = {
        any = { { "happy", "Is there a map in the front? I love a map." }, { "cheer", "The hero just did the thing!" }, { "think", "What if the villain has a point?" }, { "love", "Don't tell anyone, but I cried a little." }, { "happy", "Did you know an octopus has three hearts? I read that." }, { "happy", "I keep a list of every made-up word. It's a big list." } },
        morning = { { "happy", "I packed a sandwich and two books. Just in case." } },
        night = { { "sleepy", "Five more minutes. Five more pages." } },
        book = { { "think", "I'm taking notes on {book}. I have so many questions." }, { "happy", "In {book}, I'd be the one who reads the instructions." } },
        close = { { "cheer", "{left}% left of {book}. I can see the end from here!" } },
        none = { { "think", "Every quest starts with a book. Which way?" } },
        today = { { "happy", "{minutes} minutes. I wrote it down. For science." } },
        goal = { { "cheer", "Quest complete!" } },
        quiet = { { "happy", "The trail's right where we left it." } },
        streak = { { "cheer", "{streak} days on the road and nobody got lost!" } },
        done = { { "cheer", "{done} books this year. That's a lot of maps." } },
        pat = { { "happy", "Oh! Um. Thanks." }, { "love", "That's going in my notebook." } },
    },
}
local GUEST = { { "happy", "I followed you here from Simple UI." }, { "love", "New shelf, same me." }, { "think", "The bookworm said I could stay. We share snacks." }, { "cheer", "Look at this place! Can I sit on the shelf?" } }
local WORM = { "worm", "butterfly", "no arms", "wiggle", "eaten a few", "a cat", "my book%." }
local function forAll(line)
    for _, w in ipairs(WORM) do if line[2]:find(w) then return false end end
    return true
end
-- The same moments with more attitude. Teasing, never scolding.
local SASSY = {
    morning = { { "think", "Oh, look who's up. The book has been ready for hours." }, { "sleepy", "Mornings are a plot hole." } },
    afternoon = { { "think", "Pretending to be busy? Bold. Read instead." }, { "happy", "I cleared your schedule. You're welcome." } },
    evening = { { "happy", "Cancel your plans. Oh wait, I'm your plans." }, { "cheer", "Finally. I was about to start without you." } },
    night = { { "think", "“One more chapter.” Sure. And I'm a butterfly." }, { "sleepy", "Tomorrow you is going to have opinions about this." } },
    any = { { "think", "You bought another book? In this economy?" }, { "think", "I'm not judging your TBR. I'm just counting it. Loudly." }, { "happy", "I'm the main character. You're the page turner." }, { "think", "Go on, poke me again. I have all day and no arms." },
        { "cheer", "Plot twist: I'm adorable." }, { "think", "You skimmed that last page. I saw." }, { "happy", "I read the ending. Ask nicely." }, { "think", "Some people have hobbies. You have a situation." } },
    book = { { "think", "{book}? I have thoughts. You're not ready." }, { "happy", "Don't look at me. Look at {book}." }, { "think", "{left}% left of {book}, and you're here talking to a worm?" } },
    close = { { "cheer", "{left}% left and you stopped HERE? Who raised you?" }, { "think", "{book} is almost done. Get the tissues. Or don't. Be brave." } },
    none = { { "think", "No book open? I'll pretend I didn't see that." }, { "think", "You own all these books and picked none. Iconic." } },
    today = { { "happy", "{minutes} minutes. Not bad. I've seen worse. I've seen you." }, { "cheer", "{minutes} minutes! Okay, show-off." } },
    goal = { { "cheer", "Goal met. Try not to be smug. I'll be smug for you." }, { "happy", "You did it. I barely had to nag." } },
    quiet = { { "think", "Zero minutes today. I'm not mad. I'm a worm." }, { "think", "Your book called. It said “wow, okay.”" } },
    streak = { { "cheer", "{streak} days in a row. Who even are you?" }, { "think", "{streak} days straight. Don't you dare break it now." } },
    done = { { "cheer", "{done} books this year. Leave some for the rest of us." }, { "think", "{done} books. And you still say “I have nothing to read.”" } },
    pat = { { "think", "Excuse you. …Okay, one more." }, { "happy", "That's going to cost you a chapter." }, { "love", "I tolerate this. Don't stop." }, { "think", "Do I look like a cat?" } },
}
local DRAMA = {
    any = { { "love", "I have loved and lost. Mostly my place on the page." }, { "think", "Must every chapter end? Must I?" }, { "cheer", "At last! You return! I had already written my memoirs!" }, { "sleepy", "I faint. Read to me, or I shall never recover." },
        { "think", "They said it was just a book. They were FOOLS." }, { "love", "Swear to me you'll never see the movie first." } },
    night = { { "think", "The night is dark, and full of chapters." } },
    morning = { { "sleepy", "The sun! How dare it. We were at the good part." } },
    book = { { "love", "{book} has ruined me. I need more." }, { "think", "Oh, {book}. What have you done to us?" } },
    close = { { "think", "{left}% left of {book}. I am not emotionally prepared." } },
    none = { { "think", "No book? Then this is how my story ends." } },
    today = { { "cheer", "{minutes} glorious minutes! Songs will be sung!" } },
    goal = { { "cheer", "Victory! Fetch the good bookmark!" } },
    quiet = { { "think", "Not one page today. I stare out the window. It rains." } },
    streak = { { "cheer", "{streak} days! Tell my family I witnessed greatness!" } },
    done = { { "love", "{done} books! And I wept at every single one!" } },
    pat = { { "love", "I shall remember this pat for the rest of my days." }, { "cheer", "Oh! To be patted is to LIVE!" } },
}
M.MOODS = { { "little", "A little sassy" }, { "sassy", "Extra sassy" }, { "sweet", "Sweet" }, { "drama", "Dramatic" } }
function M.manner() return Store.get("critter_manner", "little") end
-- The lines for one kind of moment, in the manner the reader likes.
local function voice(id)
    local own = M.guest() and CAST_LINES[M.guest().id]
    if own then return own[id] or {} end -- Moody's friends speak for themselves, whatever the manner
    local how = M.manner()
    if how == "sweet" then return LINES[id] end
    if how == "sassy" then return SASSY[id] or LINES[id] end
    if how == "drama" then return DRAMA[id] or DRAMA.any end
    local out = {}
    for _, set in ipairs({ LINES[id], SASSY[id] }) do for _, l in ipairs(set) do out[#out + 1] = l end end
    return out
end

local said, n = nil, 0
local function facts()
    local s = Data.summary or {}
    local b = Data.books and Data.current()
    local reading = b and b.status == "reading"
    local q = reading and Data.progress(b) or 0
    return { book = reading and b.title or nil, left = math.max(1, math.floor((1 - q) * 100 + 0.5)), q = q, streak = s.streak or 0, minutes = s.today_minutes or 0,
        met = s.day_goal and s.day_goal.n and (s.day_goal.unit == "pages" and (s.today_pages or 0) or s.today_minutes or 0) >= s.day_goal.n or false, done = s.finished_year or 0 }
end
local function fill(line, f)
    if f.minutes == 1 then line = line:gsub("{minutes} minutes", "1 minute") end
    return (line:gsub("{(%w+)}", function(k)
        local v = tostring(f[k] or "")
        if k == "book" and #v > 40 then v = "our book" end
        return v
    end))
end
local function pick(sets, f)
    local all, guest = {}, M.guest()
    for _, set in pairs(sets) do for _, l in ipairs(set) do if not guest or guest.row or forAll(l) then all[#all + 1] = l end end end
    -- a stride without a common divisor visits every line before one comes back
    local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
    local step = math.max(1, math.floor(#all * 0.38))
    while gcd(step, #all) > 1 do step = step + 1 end
    local at = Core.hash(os.date("%Y%j%H")) + n * step
    local l = all[at % #all + 1]
    if said and #all > 1 and l[2] == said.raw then l = all[(at + step) % #all + 1] end
    return { mood = l[1], text = fill(l[2], f), raw = l[2] }
end
local function chatter()
    local f, h = facts(), tonumber(os.date("%H"))
    local sets = { voice(h < 5 and "night" or h < 12 and "morning" or h < 17 and "afternoon" or h < 22 and "evening" or "night"), voice("any"), OWN[Store.theme().style], OWN[Store.theme().style] }
    if M.guest() then sets[3], sets[4] = not CAST_LINES[M.guest().id] and GUEST or nil, nil end
    local function add(id) sets[#sets + 1] = voice(id) end
    if f.book then add(f.q > 0.85 and "close" or "book") else add("none") end
    if f.met then add("goal") elseif f.minutes > 0 then add("today") else add("quiet") end
    if f.streak >= 3 then add("streak") end
    if f.done >= 2 then add("done") end
    return pick(sets, f)
end
-- What he says now: the same until the hour, the theme or the day's reading changes, or someone taps him.
function M.now()
    local f = facts()
    local key = table.concat({ os.date("%j%H"), n, Store.theme().style, M.manner(), Store.get("critter_who") or "", tostring(f.met), f.book or "" }, "|")
    if not said or said.key ~= key then
        said = chatter()
        said.key = key
    end
    return said
end
function M.again(app) n = n + 1; app:refresh() end
-- cx: middle, base: where the book stands
function M.draw(c, mood, x, y, size)
    local guest = M.guest()
    local pic = guest and portrait(guest, mood, math.floor(size))
    if pic then
        local bb, to = pic.bb, c.bb
        local w, h = bb:getWidth(), bb:getHeight()
        local px, py = math.floor(x + (size - w) / 2), math.floor(y + (size - h) / 2)
        local kind = bb:getType()
        if kind ~= BB.TYPE_BBRGB32 and kind ~= BB.TYPE_BB8A then to:blitFrom(bb, px, py, 0, 0, w, h)
        elseif pic.straight then to:alphablitFrom(bb, px, py, 0, 0, w, h)
        else to:pmulalphablitFrom(bb, px, py, 0, 0, w, h) end
        return
    end
    local style = Store.theme().style
    if not Art.draw(c, style, "p_moody_" .. mood, x, y, size, size) then c:emblem(x + size / 2, y + size / 2, size * 0.3, { mascot = true, detail = c.theme.card }) end
end

-- A little talk. Nothing he says needs an answer.
function M.chat(app)
    local d
    local talk
    local function show(line, extra)
        if d then UIManager:close(d) end
        local function say(sets) return function() n = n + 1; said = nil; talk(pick(sets, facts())) end end
        local rows = extra or {}
        rows[#rows + 1] = { { text = "Pat " .. M.name(), callback = say({ voice("pat") }) }, { text = "How am I doing?", callback = function()
            local f, s = facts(), Data.summary
            local parts = { f.minutes > 0 and f.minutes .. (f.minutes == 1 and " minute" or " minutes") .. " today" or "Nothing yet today" }
            if f.streak > 1 then parts[#parts + 1] = f.streak .. " days in a row" end
            parts[#parts + 1] = f.done .. (f.done == 1 and " book" or " books") .. " finished this year"
            talk({ mood = (f.met or f.streak > 2) and "cheer" or f.minutes > 0 and "happy" or "think", text = table.concat(parts, ", ") .. ". " .. (f.met and "Goal met. You're amazing!" or s.streak > 2 and "Keep it going!" or "Every page counts.") })
        end } }
        rows[#rows + 1] = { { text = "What should I read?", callback = function()
            local list, total = Core.recommend(Data.books, n, 1)
            n = n + 1
            local r = list[1]
            if not r then return talk({ mood = "think", text = "I looked everywhere. There's no unread book on this device!" }) end
            local by = r.book.authors and r.book.authors[1]
            talk({ mood = "love", text = "Try " .. r.book.title .. (by and " by " .. by or "") .. ". " .. r.reason .. "." },
                { { { text = "Open it", on = true, callback = function() UIManager:close(d); app:openBook(r.book) end } } })
        end }, { text = "Read me something", callback = function()
            Store.set("quote_n", (Store.get("quote_n", 0) + 1) % 100000)
            local q = M.quote()
            talk({ mood = "happy", text = "“" .. q[1] .. "”\n\n" .. q[2] })
        end } }
        rows[#rows + 1] = { { text = "Bye, " .. M.name(), on = true, callback = function() UIManager:close(d); app:refresh() end } }
        d = Popup.menu{ title = M.name(), text = line.text, emote = function(c, x, y, size) M.draw(c, line.mood, x, y, size) end, buttons = rows }
    end
    talk = show
    show(M.now())
end

return M
