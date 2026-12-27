# MoodyShelf 0.9.4

A customizable reading dashboard for KOReader. Works on its own, or alongside Simple UI.

## Install on a Kobo
1. Back up `.adds/koreader/settings/statistics.sqlite3` (your reading stats) to your computer.
2. Unzip, and copy the `moodyshelf.koplugin` folder into `.adds/koreader/plugins/`. The `.adds` folder is hidden; on a Mac press Cmd+Shift+. to see it.
3. Restart KOReader, then open the Tools menu and tap MoodyShelf.
4. Say yes to the library scan. It reads genres, blurbs and covers with KOReader's Cover Browser plugin, which must be on.

KOReader's Reading statistics plugin must also be on for time, pages and streaks.
You can assign "MoodyShelf dashboard" to a gesture in KOReader's gesture settings.
In Simple UI, add widgets from Add Module > Extras.

## Updating from an earlier version
Replace the old `moodyshelf.koplugin` folder with this one and restart. Your settings are kept in `.adds/koreader/moodyshelf/`.

## Using it
- Tabs: Home, Today, Month, About you, Bookshelf.
- Month: tap a day to see what you read. The arrows go back to earlier months. A gold badge marks the day you finished a book.
- Your year in books: tap the button at the bottom of Month. Swipe or use the arrows at the bottom to turn the page, and the arrows beside the year to see other years. Tap Month to go back. Books you imported or added yourself count toward books, pages, authors and ratings; hours and streaks come from KOReader.
- The arrow at the top opens KOReader's own menu. Everything you can customize is there, under Tools > MoodyShelf. To hide the arrow: Tools > MoodyShelf > Theme. Swiping down from the top edge still opens the menu.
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
- Tap the book, the goal or the next read in a picture to use it. Pick or write what it says when you meet your goal under Theme. Extra widgets on Home follow on the next page. Prefer plain cards on every page? Choose Theme > Pages look like > Simple cards.
- Today, Month, About you and Bookshelf belong to the same world: every theme has its own paper, day marks, charts, badges and shelves. Which widgets you show, and their order and size, still count.
- Long-press the dashboard anywhere that isn't a book to open Settings: every option from the menu, on one page. Long-press a book for that book's options.
- In menus, swipe up or down along the right edge to refresh the screen. An edge you gave to brightness or warmth in KOReader's gesture settings keeps doing that. To turn this off: Tools > MoodyShelf > Library.
- On About you, tap Most-read genres to see which books are in each genre.
- Each tab fits its widgets on one screen: smaller covers, small widgets side by side, shorter lists. If that is still too much, arrows at the bottom turn the page. To keep every widget full size, turn off "Fit each tab on one screen" under Tools > MoodyShelf, next to "Shelves per page".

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
- MoodyShelf becomes your Simple UI home screen, with all five tabs. The pages you had before are hidden, not deleted. To get them back: Tools > MoodyShelf > Theme > "MoodyShelf is Simple UI's home screen".
- "Open MoodyShelf" opens the dashboard full screen on its own, without Simple UI's bars. Close brings you back.
- On Simple UI's Home, long-press between the widgets for the same options, above Simple UI's own.
- KOReader's pull-down menu, with Simple UI's panel in it, takes the theme's colors on color screens. So do Simple UI's settings windows, with a light theme. To turn that off: Tools > MoodyShelf > Theme > "Color KOReader's menu to match".
- Simple UI wears your MoodyShelf theme: its wallpaper, colors, bars, widgets and font follow whichever theme you pick. Restart KOReader once after a font change to see it everywhere.
- Your earlier Simple UI look is saved. To get it back, turn off Tools > MoodyShelf > Theme > "Dress Simple UI in my theme". Turn off both settings before removing MoodyShelf.

## Sharing a theme
Tools > MoodyShelf > Theme > Choose a theme > "Save my current look as a theme to share". Share the folder it makes in `.adds/koreader/moodyshelf/themes/`.
Only include fonts and pictures you are allowed to share.

## If something goes wrong
Delete the `moodyshelf.koplugin` folder and restart. The error details are in `.adds/koreader/crash.log`.

License: AGPL-3.0. The wallpapers and symbols are original artwork made for MoodyShelf.
The bundled fonts are free to share under the SIL Open Font License, except Special Elite, which is under the Apache License 2.0; their licenses are in `fonts/`.
