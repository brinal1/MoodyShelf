# MoodyShelf 0.9.7

A customizable reading dashboard for KOReader. Works on its own, or alongside Simple UI.

## Install on a Kobo
1. Back up `.adds/koreader/settings/statistics.sqlite3` (your reading stats) to your computer.
2. Unzip, and copy the `moodyshelf.koplugin` folder into `.adds/koreader/plugins/`. The `.adds` folder is hidden. To see it:
   - **Windows 11:** open File Explorer and click **View > Show > Hidden items**.
   - **Windows 10:** open File Explorer, click the **View** tab and check **Hidden items**.
   - **Mac:** press Cmd+Shift+. in Finder.
3. Restart KOReader, then open the Tools menu and tap MoodyShelf.
4. Say yes to the library scan. It reads genres, blurbs and covers with KOReader's Cover Browser plugin, which must be on.

KOReader's Reading statistics plugin must also be on for time, pages and streaks.
You can assign "MoodyShelf dashboard" to a gesture in KOReader's gesture settings.
In Simple UI, add widgets from Add Module > Extras.

## Updating from an earlier version
Replace the old `moodyshelf.koplugin` folder with this one and restart. Your settings are kept in `.adds/koreader/moodyshelf/`. If you already had a theme that is now a download, copy the new folder over the old one and it stays. If you deleted the old folder first, MoodyShelf offers to download it again.

## Themes
Fifteen: Medieval Dragon, Coquette, Night Owl, Academic, Cottagecore, Dark Romance, Antique Rose, Plain Paper, The Receipt, Case File, The Brigand's Map, The Wizard's Tower, Knit & Crochet, Black Lace and Slow Jams. Eleven come with MoodyShelf. Dark Romance, The Receipt, The Brigand's Map and Black Lace are free downloads: Tools > MoodyShelf > Theme > Choose a theme, at the bottom of the list. No Wi-Fi on your e-reader? Download the theme's .zip from the `theme-packs` folder at github.com/brinal1/MoodyShelf, put it in `.adds/koreader/moodyshelf/packs/` without unzipping it, and tap the theme in the list. In Slow Jams you can write your own names on the cassettes: Theme > Write your own labels.

## Using it
- Tabs: Home, Today, Month, About you, Bookshelf.
- Series and search are on the Bookshelf. To add or fix a series, long-press a book > Series.
- To use MoodyShelf instead of Simple UI: Tools > MoodyShelf > My UI. The arrow at the top opens a panel with Wi-Fi, light, folders, collections and power. KOReader's own menu and file browser are in there too; from the file browser, the house at the top left leads back.
- Long-press a book for its synopsis, status, review, statistics, details, cover, folder and more, or to select several.
- Shelf decorations and books lying flat: Tools > MoodyShelf > Bookshelf. Your own .png pictures go in koreader/moodyshelf/decorations (or in a folder there named after a theme's style: dragon, coquette, owl, academic, cottage, gothic, rose, plain, receipt, casefile, brigand).
- To mix themes, hold a decoration on the shelf: swap it for one from any theme, trade places, or keep the spot empty. "Add from other themes" on the Decorations page adds more to the ones your theme uses. Each theme remembers its own arrangement.
- In KOReader's file browser, the arrow pointing down next to the house opens all folders as a tree, and the one pointing up goes up one folder. To hide them: Tools > MoodyShelf > My UI. (With Simple UI running, its own title bar is used.)
- A cover is missing? Tools > MoodyShelf > Library > Find missing covers. If the book has no picture inside, long-press it and choose Cover to pick your own.
- Month: tap a day to see what you read. The arrows go back to earlier months. A gold badge marks the day you finished a book.
- Your year in books: tap the button at the bottom of Month. Swipe or use the arrows at the bottom to turn the page, and the arrows beside the year to see other years. Tap Month to go back. Books you imported or added yourself count toward books, pages, authors and ratings; hours and streaks come from KOReader.
- In a book, swipe down and tap About book for the synopsis, stars, favorite, finished/DNF, details and sharing. "Update on…" needs the ShelfSync plugin (github.com/Lyfts/ShelfSync) or the separate Goodreads, StoryGraph or Hardcover plugin.
- Quotes and Moody the bookworm: two widgets to add under Tools > MoodyShelf > Widgets. On Home, the quote shares a spot with your next read: tap the small round button to turn from one to the other, or tap the quote for a new one. Where quotes come from, and Moody's name and manner (a little sassy, extra sassy, sweet, dramatic), are set there too.
- Moody Friends: Moody the bookworm, his big sister Paige Turner (a butterfly), Char the dragon, Hugh Knew the owl, Maggie the highland cow, and four young readers, Sula, Adrian, Keli and Eli. Choose who keeps you company under Tools > MoodyShelf > Widgets > Moody Friends. You can rename them all. Long-press one to get to the same menu.
- Plant: a widget of its own. Choose a monstera or flowers, start from seeds and water it once a day. On days you read it grows faster. Flowers wilt when you forget them, a monstera dies after a week.
- With Simple UI installed, one of its critters or your own can sit in the widget instead of Moody: Tools > MoodyShelf > Widgets > Moody Friends. The pictures are read from Simple UI's folder and aren't part of MoodyShelf.
- Simple UI's own critter: Tools > MoodyShelf > My UI > Keep Simple UI's critter or quotes gives it a page next to MoodyShelf.
- Lock screen: Tools > MoodyShelf > Lock screen. My theme draws your shelf with the book you are reading; you can also use a cover, one picture of your own, or a random one from a folder.
- Ghosting: Tools > MoodyShelf > Theme > Clean the screen. "Every time" flashes with each new page and leaves nothing behind (usual for the color themes on a color screen); "Now and then" flashes less.
- Night mode only for your books: Tools > MoodyShelf > Theme > Night mode is for > Only my books. MoodyShelf's own pages and pop-ups stay light. KOReader's menus, keyboard and file browser, and Simple UI's bars, still follow night mode.
- In a book: swipe down from the top for the panel, with your cover, chapter, progress and a Close book button. Choose its buttons by long-pressing one. My UI has a switch if you would rather have KOReader's menu there.
- The arrow at the top opens the panel. KOReader's own menu bar is right above it. To hide the arrow: Tools > MoodyShelf > Theme. Swiping down from the top still opens the panel. Everything you can customize is under Tools > MoodyShelf, and under Settings in the panel.
- Long-press any button in the panel to choose which buttons you see and in what order.
- When you finish a book it stays on Home until you open the next one. To turn that off: Tools > MoodyShelf > Reading history.
- Tap a book to open it. Long-press for stars, TBR, did not finish, favorite, genres, moods, spine or cover, and removal.
- Tap Today's goal to change the daily goal (30 minutes to start with).
- To leave: tap Close, or swipe down in the middle of the screen. It asks first.
- Home is a picture in every theme, drawn from your own reading:
  - Medieval Dragon: a manuscript page. The dragon's fire reaches the castle when you meet today's goal.
  - Coquette: a scrapbook. The bow slides along its ribbon as you read; pearls are today's goal.
  - Night Owl: the moon fills with your book, windows light up for today's goal, and your week is a constellation.
  - Academic: a library card, with a pencil on the ruler at your page and a date stamp for each reading day.
  - Cottagecore: a snail on the garden path to the cottage, with a flower bed for today's goal.
  - Dark Romance: the wine is what's left of your book, and the candles are today's goal.
  - Antique Rose: Lady Marginalia's society papers. A rose opens for every twentieth of the book; three teacups are today's goal.
  - Plain Paper: the front page of The Moody Shelf.
  - The Receipt: a barcode prints as you read, and today's goal punches a loyalty card.
  - Case File: a blacked-out witness statement is uncovered as you read, and today's goal is counted in tally marks.
  - The Brigand's Map: a masked brigand rides from his hideout to the king's vault as you read, your book is on a WANTED poster, and today's goal is a pile of stolen coins.
  - The Wizard's Tower: floating candles light up with today's goal, a wand trails stars as far as you've read, and your next read comes by owl. Theme > Color or black and white switches it.
  - Knit & Crochet: a scarf grows on its needles as you read, and a crochet hook chains today's goal.
- Tap the book, the goal or the next read in a picture to use it. Pick or write what it says when you meet your goal under Theme. Extra widgets on Home follow on the next page. Prefer plain cards on every page? Choose Theme > Pages look like > Simple cards.
- Today, Month, About you and Bookshelf belong to the same world: every theme has its own paper, day marks, charts, badges and shelves. Which widgets you show, and their order and size, still count.
- Long-press the dashboard anywhere that isn't a book to open Settings: every option from the menu, on one page. Long-press a book for that book's options.
- In menus, swipe up or down along the right edge to refresh the screen. An edge you gave to brightness or warmth in KOReader's gesture settings keeps doing that. To turn this off: Tools > MoodyShelf > Library.
- On About you, tap Most-read genres to see which books are in each genre.
- Each tab fits its widgets on one screen: smaller covers, small widgets side by side, shorter lists. If that is still too much, arrows at the bottom turn the page. To keep every widget full size, turn off "Fit each tab on one screen" under Tools > MoodyShelf, next to "Shelves per page".

## Your reading page
A progress bar at the bottom of the page you're reading, drawn for your theme. It moves along as you read.

**Turn it on (it's off until you do):**
1. Open an EPUB and swipe down from the top of the page. (If MoodyShelf is your UI, tapping the top works too.)
2. Tap the **MoodyShelf button**, the little bookshelf at the top left. (Tools > MoodyShelf in KOReader's menu gets you to the same place.)
3. Tap **Pages of my books**.
4. Tap **Progress bar at the bottom**. That's it! The bar matches your theme.

**Make it yours**, on that same page:
- **Which bar:** the one for your theme, or any other theme's.
- **Size of the bar:** small, normal or large.
- **Under the bar, on the left / right:** page number, percent, pages left in the chapter, time left, clock, battery and more, or nothing.
- **Words at the top:** the time and the title, in your theme's font. You can pick another font, or show the author, chapter or battery instead.

**A picture behind the words** (off until you turn it on, and it works with or without the progress bar)
1. On that same page, tap **Picture behind the words**.
2. Pick one of the two for your theme, one from another theme, or a picture of your own.
3. Then choose where it goes (two corners or all over the page), its size, and how strong it is.

Your text stays where it is. Covers, maps and other big pictures in a book are left alone.

| Theme | Pictures |
|---|---|
| Coquette | Cherries, Bows |
| Knit & Crochet | Balls of yarn, Granny squares |
| The Wizard's Tower | Night sky, Potions and books |
| Medieval Dragon | Dragons and fire, Castles and shields |
| Night Owl | Moons and stars, Owls |
| Academic | Old books, Ivy |
| Cottagecore | Wildflowers, Mushrooms and bees |
| Dark Romance | Roses and thorns, Bats and candles |
| Antique Rose | Climbing roses, Tea and lace |
| Plain Paper | Doodles, Pencils |
| The Receipt | Coffee to go, Coffee rings |
| Case File | Fingerprints, Footprints |
| The Brigand's Map | Treasure map, Ships and anchors |

**Good to know**
- Both work in books whose text can move, like EPUBs. PDFs and comics stay as they are.
- KOReader's own status bar steps aside while the bar is on. Tap the bottom of the page to bring it back, and tap again until it's gone to hide it.
- The page makes a little room for the bar, so your page numbers can change a bit.
- To turn it off, tap **Progress bar at the bottom** again. Everything goes back to how it was.

| Theme | Bar |
|---|---|
| Coquette | Cherries, and a basket with a bow that fills up |
| Knit & Crochet | A ball of yarn rolling along its string, winding itself back up |
| The Wizard's Tower | A broom flying to a castle whose windows light up (color or black and white) |
| Medieval Dragon | A dragon breathing fire, further with every page, until the castle is in flames |
| Night Owl | An owl among the stars, and a moon that gets fuller |
| Academic | Books filling a shelf, and a lamp that glows brighter |
| Cottagecore | A bee on a flowering vine, and a honey jar |
| Dark Romance | A bat on a vine of roses, and a goblet |
| Antique Rose | A rose colored carriage on its way to a brick manor, where the roses bloom and the windows light up |
| Plain Paper | A pencil, writing its way to the end |
| The Receipt | A barcode and a cup of coffee |
| Case File | Footprints, a magnifying glass and a file |
| The Brigand's Map | A ship on its way to the treasure |

Inspired by the Bookends plugin, with MoodyShelf's own art and code.

## Rewards
- Read for at least a minute and the day earns your theme's symbol. Reach the daily goal and it changes color.
- Read on 5 days in a week (you can change this) to win the weekly prize.
- Changing a goal never changes rewards you already earned.

## Your history
- Tools > MoodyShelf > Reading history has "Opened by accident?", undo, and imports. Book files are never deleted.
- If you use KOReader's statistics sync, a sync can bring removed stats back.

## Themes
Medieval Dragon, Coquette, Night Owl, Academic, Cottagecore, Dark Romance, Antique Rose, Plain Paper, The Receipt, Case File, The Brigand's Map.
- Under Theme > Colors you can change the buttons, fonts, menu, widgets and book spines one by one, or go back to the theme's own colors.
- Pick one under Tools > MoodyShelf > Theme > Choose a theme. It changes the colors, fonts, wallpaper, widget borders, progress bars and symbols.
- To change just the fonts or wallpaper, use Theme > Fonts, wallpaper, symbols and widgets. Each font can be the theme's own, KOReader's own, any bundled font, or any font on your device.
- Choosing a new theme brings its own fonts and wallpaper with it. Save a look you've customized first if you want to keep it.

## With Simple UI
- MoodyShelf becomes your Simple UI home screen, with all five tabs. The pages you had before are hidden, not deleted. To get them back: Tools > MoodyShelf > My UI > "MoodyShelf is Simple UI's home screen".
- If Simple UI is reset and loses MoodyShelf, it is put back the next time KOReader starts, as long as that setting is on. To choose another home screen, turn the setting off.
- "Open MoodyShelf" opens the dashboard full screen on its own, without Simple UI's bars. Close brings you back.
- On Simple UI's Home, long-press between the widgets for the same options, above Simple UI's own.
- KOReader's pull-down menu, with Simple UI's panel in it, takes the theme's colors on color screens. So do Simple UI's settings windows, with a light theme. To turn that off: Tools > MoodyShelf > Theme > "Color KOReader's menu to match".
- Simple UI wears your MoodyShelf theme: its wallpaper, colors, bars, widgets and font follow whichever theme you pick. Restart KOReader once after a font change to see it everywhere.
- Your earlier Simple UI look is saved. To get it back, turn off Tools > MoodyShelf > My UI > "Dress Simple UI in my theme". Turn off both settings before removing MoodyShelf.

## Sharing a theme
Tools > MoodyShelf > Theme > Choose a theme > "Save my current look as a theme to share". Share the folder it makes in `.adds/koreader/moodyshelf/themes/`.
Only include fonts and pictures you are allowed to share.

## If something goes wrong
Delete the `moodyshelf.koplugin` folder and restart. The error details are in `.adds/koreader/crash.log`.

License: AGPL-3.0. The wallpapers and symbols are original artwork made for MoodyShelf.
The bundled fonts are free to share under the SIL Open Font License, except Special Elite, which is under the Apache License 2.0; their licenses are in `fonts/`.
