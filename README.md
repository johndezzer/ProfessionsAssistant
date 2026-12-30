# Professions Assistant

For World of Warcraft Forever.

## Install these too

- **[Questie](https://www.curseforge.com/wow/addons/questie)** and
  **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/all?page=1&pageSize=20&gameVersionTypeId=88568&showAlphaFiles=hide)**
  (the top file, marked Forever): the recipes that drop and the mobs that drop them, reagent
  drops and spawns, and vendors for recipes ours knows none for.
- **[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**: the
  auction prices of reagents.

Professions Assistant still loads without them, with those parts left out. Also
used when installed: **[Auction House Assistant](https://github.com/johndezzer/AuctionHouseAssistant)** (the price moves of
reagents), **[Quest Assistant](https://github.com/johndezzer/QuestAssistant)** or **[TomTom](https://www.curseforge.com/wow/addons/tomtom)** (an arrow to the waypoint).

## What it's for

Levelling a profession means hunting for recipes: some vendor in some town
sells the one you need, a mob somewhere drops another, and the trainer for
your next rank is on the other continent. Then you need the reagents, and
you need to know whether crafting is even worth it. Professions Assistant shows
all of that for your professions, nearest first, and puts a waypoint on
whatever you click.

## How it helps

### Where to buy your next recipes

**The problem:** recipe vendors are scattered across the world, each sells
a few recipes, and the game gives you no list. You find out about a recipe
long after you could have used it.

**How it's solved:** the minimap button (or a key you bind) opens a window
with a tile for each of your professions on top: your skill, and in its tooltip
how many recipes you can learn now and later, and your next rank: the skill it
takes, who gives it and where (right-click the tile: the map there, with a
waypoint). One profession is always chosen: the one you clicked last, at first the
first with something to show; Farm and Craft each remember their own. Below, two ways to look:

- **Recipes tab.** The chosen profession's recipes from the lowest skill
  up, sold by vendors or taught by trainers, each with its cost and the
  nearest zone that has it. A recipe's colour is how hard
  it is at your skill, as the game's: orange, yellow, green, grey; red, it
  needs more skill than you have. What else you lack to learn it, a reputation, is
  in its tooltip. Click a recipe to see
  every zone that has it and who sells or teaches it there, the place and how
  far, your continent first. The cost is the trainer's fee, or the price you saw at a vendor
  (remembered for all your characters), an estimate until you've seen it. Sold
  for something else than gold: how many and the item's icon, its name in the
  tooltip. To craft is what one craft costs, the same sum as in the profession
  window (needs Auctionator); a reagent with no known price stands before the
  sum of the rest, how many and its icon.
- **By colour.** Right of the search, a square for each colour with how many
  recipes have it. The ones you click are listed, in every part; none clicked,
  all of them. At first all but green and grey, then as you left it, for each
  character. A click on the word Skill sorts by colour, from orange to red;
  again, by skill.
- **Ranks ahead.** On top of the Recipes tab: Journeyman, Expert, Artisan,
  the skill each needs, and every trainer who gives it and the zone,
  the nearest first, the other continent's too. One in a dungeon (Annora in
  Uldaman): the entrance nearest to her. Click one for a waypoint. No more
  hitting the skill cap and wondering where the next trainer is.
- **Zones tab.** The zones with the most recipes to learn now, first: their
  levels, and recipes now / later. Click a zone to see who is there, how far,
  and what each has for you. Handy when you're heading to a town
  anyway. The list stands in two halves side by side.
- **Colours.** The numbers: green, to learn now; red, not yet (more skill, a level or
  reputation). A recipe: how hard it is, as in the Recipes tab. Grey: you know it.

### Recipes that drop

**The problem:** some recipes are never sold, only dropped, and you don't
know by whom or where.

**How it's solved** (needs Questie): a Drop part in the Recipes tab, folded
until you click it, lists the profession's recipes that drop. Click one for
the zones it drops in and the mobs there: their levels, the drop chance, the
nearest spawn (in a dungeon: the way in). Click a zone or a mob for a waypoint.

Of the parts in the Recipes tab (Trainer, Recipe, Quest, Drop) one is open at a
time: click another's head to open that one instead.

Some recipes come only from a quest. A Quest part, folded too, lists them:
the quest, who gives it and the zone. Click one for a waypoint to the
quest giver.

### Recipes on the world map

**The problem:** you fly past a vendor with a recipe you don't have, and never
know.

**How it's solved:** the Professions Assistant button above the map, left of the
game's own filter. Its menu has your professions (ticked), then the ones
you don't have, and under Show what to put on the map: Vendors, Trainers, Quests
and Drops, all ticked at first. A green mark: something to learn now; a red one: not
yet. Only recipes you don't know count.

- Hover a point for its recipes, the skill they need and what they cost. Click
  a vendor or a trainer for a waypoint, a quest for its page in Quest Assistant
  (without it, a waypoint to who gives it).
- Drops: ticked, it shows the zone the map is on. Or pick a zone in the list under
  it: by continent, from low levels to high, the levels coloured by how hard they
  are at yours, the other side's cities left out; a click on a column's name sorts
  by it, again the other way round. The numbers are how many recipes drop there
  that you can learn now (green) and later (red). Each kind of mob has one point where most of them stand; hover it for the
  recipes, their chance and all its places in the zone.
- On a continent, points that would lie on one another are one: hover it for each
  of them in turn with its own recipes, click it for their zone's map.
- **Trainers,** a button in the map's right corner and a tab at the map's side, under
  the coin: a list of everyone on it, vendors too (with the
  quest log open beside the map, in the log's place), by zone, one zone open at a
  time, each with the recipes, the skill they need and what they cost. Point at a line and its point lights up on the map, at a
  zone's name and all of the zone's do; click an NPC for a waypoint. Click a
  column's name to sort by it, the zones as well as the recipes, again the other way
  round. The arrow beside Profession opens a menu: tick the ones to show. They
  are the same ticks as in the button's menu, so the map follows. The list shows
  what is ticked in the button's menu; with none, it ticks Vendors and Trainers. On a map
  with nobody on it there is only the button, pale.
- The red cross on the button puts it all back.

### Where reagents come from

**The problem:** a recipe wants an item you've never seen. Is it sold, do
you gather it, which mobs drop it?

**How it's solved** (needs Questie): the item's tooltip gets a line or two
on where it comes from. If it's sold, the nearest vendor who always has it.
If not, where it's gathered, who drops it, or the quest that gives it.
If a profession makes it: which one and the skill it needs; a Ctrl-click shows
its reagents, how many of each and what one costs (the prices need Auctionator).
Hover a mob and what it drops is at the bottom of its tooltip: the
profession drops, and under them its other drops.
A gem's tooltip has its chance from that vein.
Hover a herb or a vein and its tooltip shows what one herb or ore brings at a
vendor and on the auction.
**Alt-click** the item for a waypoint, and dots on the map at every place
it comes from: the vendor, the herb or ore nodes, or the mobs that drop it.
Alt-click again, or Shift-click a dot, and the dots go.

### What's worth farming and crafting

**The problem:** you don't know which drops in a zone are worth farming,
or whether a craft makes gold or loses it.

**How it's solved** (needs Auctionator for prices):

- **Farm tab.** For your gathering professions: the reagents you can get
  in a zone, with their median price on the auction house and how many are on sale at it,
  as in Craft (without Auction House Assistant the lowest price), whether the price is moving (with
  Auction House Assistant), how many you have and the mobs that drop them (not
  for Fishing). The list stands in two halves side by side.
- **Craft tab.** Your learned recipes (open your profession window once so
  it knows them) with what one costs to make (the
  reagents at auction price, or at the vendor's when a vendor always has
  them), and what one of it sells for: the median price on the auction house, with
  how many are on sale at it (with Auction House Assistant; without it the lowest
  price; a dash: not known yet). After it the profit, for all the craft makes, less
  the auction house's 5% cut. The recipes stand in parts: Learned, then as in the Recipes tab
  Recipe, Quest and Drop, and Other for the rest; one part is open at a time, a
  click on a head opens it. In each the most profitable ones come first.
  Enchants aren't listed, they make nothing to sell, nor are the runed rods, bound to
  who makes them. A click on a recipe opens it in the profession window, ready to craft. With the
  auction house open their medians are looked for one after another, from the top; the
  window's head shows how many are done, then when they are from.
- **Unlearned.** A tick right of the search, in these two tabs, adds the recipes you don't know
  yet. Craft lists them with the skill each needs (red: above yours) and what they
  would bring; Farm lists the reagents they take that mobs drop (from a vein, an herb
  or the water only with the skill to gather them), for every
  profession you have.
- **An item's own window.** Ctrl-click an item: how it is made, with what its
  reagents cost and how many you have, and every recipe it goes into, with
  Craft's columns: cost, prices, profit, trend and how many you have.
  Each profession shows the ten most profitable; the mouse wheel over them
  brings the rest.
- **In the profession window.** It is dragged by its head and stays where you put it; a
  right click there puts it back in the game's place. Right of the reagents a table: the price of
  one and the total for all the craft takes, at the vendor's price or the
  auction's. Under them the sum, in place of Auctionator's To Craft line. In the
  field beside it type how many you want to make: the table says how many of each reagent
  that takes and what it all costs, and what the sale brings; Search looks for as many as you lack. Beside
  a reagent you lack and can make yourself (a bolt, a bar) stands what it is made of: how many
  you have and how many that takes; a click opens its recipe with the number you lack set. A
  dash: no price known, and the sum leaves it out. Five or more
  reagents stand in one column too, the table beside them. Under
  that sum: what a vendor pays for what you make and its lowest auction price (the
  median too, with Auction House Assistant; a dash: not known yet; nothing of the
  auction for what binds when picked up), how many are on
  sale at each, with the profit of each (the auction house's 5% cut taken off): green a
  gain, red a loss. Over the reagents, at the right: when Auctionator last scanned
  the whole auction house.
  In the list on the left, each recipe has the cost of one craft at its
  right, the same sum. Price in the Filter menu can show instead what is left when you
  sell what you made, to a vendor or on the auction house after its 5% cut:
  green a gain, red a loss. Under each heading they go by the skill they need,
  the highest first, the cheapest or most profitable first of the same skill, and the headings by
  the cheapest recipe in each. Unknown prices last. The two ticks over the
  list, Level and Price, hide the skill or the prices and give the names
  their room. A click on the words Level, Name and Price sorts the list by
  that column, another click the other way round.
  The auction's prices in this window change once in each visit to the auction house,
  a moment after the first new ones there, and then stand till the next visit.
  The window has the look of my other windows, dark blue with bronze and
  gold frames, and is wider than the game's: whole names in the list, all the
  prices on the recipe's page. Its buttons work as they always did.

### One key to craft and enchant

**The problem:** levelling Enchanting on the same bracers takes two clicks
for every enchant, Enchant and then Yes to replace the last one.

**How it's solved:** the small button left of Enchant (Create in the other
professions) takes a key: click it, then press the key; a right click removes
it. The key presses Enchant, and pressed again, Yes. It says Yes only
where an enchant is replaced with the same one. The number left of it is how many
enchants to do in a row: after each one the next begins by itself, so the key is
pressed once for each and not twice. The Yes stays yours, the game lets no addon
say it. It works while the profession
window is open and you are out of combat, and changes nothing in the game's key
bindings.

### What still raises your skill

**The problem:** the profession window can show only the recipes that still
give skill, but not only the ones likely to.

**How it's solved:** before each recipe stand the skill it needs and the
game's skill-up arrow, all in the colour of its chance of a skill-up: orange is the best, green the worst, grey
none, red needs more skill than you have. A recipe you haven't learned has the same colors, and a
book in the arrow's place. Color in the window's own Filter menu has Red, Orange, Yellow, Green and Gray (in place of
"Has skill up"): tick the ones you want to see. With none ticked, all are
there. Skill does the same by the skill a recipe needs, in steps of 50, those
above your rank too. Next, a tick in the menu itself, shows the step of
50 you are in (150-200 at 171, 200-250 from 200 on), the
recipes you haven't learned too. Enough skill (177), under it,
hides the recipes that need more skill than you have now, the red ones. Unlearned, with the same
book, shows those you haven't learned; untick it to see only your own. All three are ticked
at first; the red cross on Filter puts everything back to that. Source shows only what
comes from a trainer, a quest, a drop (a chest or a catch too) or a vendor. Under it stands what the
profession works with, from the simplest to the dearest: Cloth (Tailoring, First Aid), Herb (Alchemy),
Leather, Metal (Blacksmithing, Engineering), Dust (Enchanting) or Ore (smelting). Tick what you have:
a recipe with two of them goes with the dearer, a potion with each of its herbs. Flat list shows
them all by that skill, without the headings; with Recommended or favorites
over them they stand under Others. Your favorites stay at the top whatever is filtered.
All of these work together: a recipe is listed when it passes every one of them, and of the
ticks in one submenu any will do.

Under them, Recommended has the five best orange and yellow recipes (with
Auctionator), by what Price in the Filter menu shows: the cheapest to craft, or
the most profitable at a vendor or on the auction. Only recipes the filters let through are among them; ones you can learn now too,
if they are orange or yellow; what the recipe itself costs is not
in the sum. Point at one to see the reckoning and that price. With your skill at
its cap nothing raises it, so the section names the next rank instead, who teaches it and
where; click it for a waypoint. Recommended in the Filter menu turns the
section off and on.

### What you will learn next

**The problem:** the profession window lists only what you know. What comes
next, what it takes and where to get it, you look up elsewhere.

**How it's solved:** the recipes you don't know yet are in the same list,
a book before the name, in the color of how hard they are at your skill, among the others and
sorted as they are, up to the skill you have; with Enough skill unticked, up to what your rank allows, and search finds those above
it too. Unlearned in the Filter menu takes them out. One that waits for a reputation says so when
you point at it. Click one: its reagents and prices as for any other. Under the reagents
of a recipe you don't know yet are the nearest three places to get it: from
whom, at what price or chance, and in which zone. A click on a place: a waypoint
there. Shift-click the open recipe's icon or name: a link to it goes into the
chat, or its name into the auction house's search, if that is open and you are not
writing in the chat.

### Getting there

Click a vendor, a zone or a mob anywhere in the window or on the map: the
game's own map pin goes there and the map opens on that zone. With Quest
Assistant or TomTom, an arrow points the way.

The Options page (Esc > Options > AddOns > Professions Assistant) has a card with a
picture for each setting: the world map's coin
tab, what a mob drops in its tooltip (off at first), and where a reagent's
tooltip says where to get it: the profession window, your bags and bank
(untick one and Alt shows it there).
The tick by the name turns the whole addon off and on again, with a reload of
the interface.

## Thanks

**[Questie](https://www.curseforge.com/wow/addons/questie)** and **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb)** by Aero, Logon, Muehe, TheCrux (BreakBB),
Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and everyone else in the
Questie team (GPL-3): drops, spawns, the extra vendors and Wowhead's drop
chances are read from QuestieDB while you play, when it is installed. Two
lists in `Data/` were made from it: which gathering nodes give each herb
and ore (`GatherNodes.lua`) and which mobs drop each cloth (`ClothMobs.lua`).
Thank you!

The drops of WoW Forever's mobs and their chances (`Data/Drops.lua`, trade
goods and recipes, and what veins and herbs give now and then) are from **[forever-db](https://github.com/foreverfraddons/forever-db)**, the ForeverDB addon by
**Fatedfr** (https://github.com/foreverfraddons/forever-db), GPL v3. It merges the
Drop Tables contributors' WoW Forever loot counts (CC BY-SA 4.0), QuestieDB,
VMaNGOS, cMaNGOS, pfQuest and AllTheThings; their licences are in
`LICENSE-ForeverDB/`. Thank you all! Professions Assistant keeps its own copy and
does not need ForeverDB installed. That file is GPL v3, as forever-db is.

Which mobs have been killed on WoW Forever comes from **[Drop Tables](https://github.com/valcheffnet/DropTables)**,
the counts of the Forever Drop Tables contributors (CC BY-SA 4.0): both drop
lists show only those mobs. Thank you!

The recipe and vendor database is from **[What's Training?](https://www.curseforge.com/wow/addons/whats-training)** by **Sveng**
(MIT licence, see `LICENSE-WhatsTraining.txt`). Thank you! Professions Assistant
keeps its own copy in `Data/` and does not need What's Training? installed.

The levels of the zones Forever added (Hyjal, Zephras Isle, Riverglades,
Shen'dralas) and the fish each zone's waters give and the skill they take (`Data/FishZones.lua`) and the skill each herb and ore needs
(`Data/NodeSkill.lua`) are from **[Zone Info: Forever](https://www.curseforge.com/wow/addons/zone-info-forever)** by **Vaniron**.
Thank you! Professions Assistant keeps its own copy and does not need Zone Info:
Forever installed.

**[Auctionator](https://www.curseforge.com/wow/addons/auctionator)** by **plusmouse** and **Borjamacare**: the auction prices of
reagents. Thank you!

The minimap button: **LibDataBroker-1.1** (tekkub), **LibDBIcon-1.0**
(funkehdude), **CallbackHandler-1.0** and **LibStub** (the WowAce
authors), kept in `libs/`. Thank you!
