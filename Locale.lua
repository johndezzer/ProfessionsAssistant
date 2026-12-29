-- Professions Assistant: the texts. English; another language goes in below it.
local _, ns = ...

local L = {
	SUBTITLE = "Recipes you can learn, by zone",
	NO_PROFESSIONS = "You have no professions yet: showing every profession's recipes.",
	ALL_PROFESSIONS = "All professions",
	HIDE_KNOWN = "Hide known",
	MAP_PINS = "Map pins",
	COL_ZONE = "Zone",
	COL_NOW = "Now",
	COL_LATER = "Later",
	COL_KNOWN = "Known",
	COL_LEVEL = "Level",
	COL_TIP_ZONE = "The zone.",
	COL_TIP_LEVEL = "The zone's levels.",
	COL_TIP_NOW = "Recipes you can learn now.",
	COL_TIP_LATER = "Recipes for later: they need more skill, a level or reputation.",
	COL_TIP_KNOWN = "Recipes you know already.",
	HERE = "you are here",
	PROF_NONE = "Not learned",
	LIST_COL_NAME = "NPC, recipe",
	LIST_COL_SKILL = "Skill",
	LIST_COL_WHERE = "Where",
	LIST_YOUR_SKILL = "your skill",
	LIST_COL_VENDOR = "NPC",
	LIST_COL_MOB = "Mob",
	LIST_COL_LEVEL = "Level",
	LIST_COL_DIST = "Distance",
	LIST_COL_ZONE_LEVEL = "Zone lvl",
	RHEAD_RANKS = "Trainer", -- user, 2026-12-21: not "Rank"
	RHEAD_RECIPE_N = "Recipe (%d)",
	RCOL_UPTO = "Up to",
	RCOL_FROM = "From",
	RCOL_WHO = "NPC",
	RCOL_COST = "Cost",
	RHEAD_DROP = "Drop (%d)",
	RHEAD_QUEST = "Quest (%d)",
	CHEAD_LEARNED = "Learned (%d)",   -- Craft's own two parts
	CHEAD_OTHER = "Other (%d)",       -- from none of the above: a chest, a reputation
	RCOL_LEVEL = "Level",
	RCOL_MOBS = "Mobs",
	RCOL_CHANCE = "Chance",
	DROP_CLICK = "Click: beside, the zones it drops in and their mobs.",
	MOB_ELITE = "elite",
	MOB_RARE_ELITE = "rare elite",
	MOB_BOSS = "boss",
	MOB_RARE = "rare",
	COST_FAVOR_SHORT = "%d Favor",
	COST_LINE = "Cost: %s",
	ON_CONTINENT = "Only on %s.",
	ON_CONTINENT_ZONE = "On %s.",
	ELSEWHERE = "Elsewhere",
	TAB_RECIPES = "Recipes",
	TAB_ZONES = "Zones",
	TAB_FARM = "Farm",
	TAB_CRAFT = "Craft",
	-- the two pairs of tabs (user, 2026-12-20)
	TABS_LEARN = "Learn recipes",
	TABS_EARN = "Earn gold",
	TAB_SELL = "Sell",
	FCOL_REAGENT = "Reagent",
	FCOL_CHANCE = "Chance",
	FCOL_PRICE = "Price",
	FCOL_TREND = "Trend",
	FCOL_MOBS = "Mobs",
	FCOL_ITEM = "Item",
	MAP_TAB = "The zone's drops",   -- beside Quest Assistant's "The zone's quests"
	-- the button above the map (user, 2026-12-28)
	MAP_FILTER = "Where recipes come from",
	MAP_SHORT = "Professions",   -- on the button, where its whole name has no room
	MAP_PRIMARY = "Primary Professions",
	MAP_SECONDARY = "Secondary Professions",
	MAP_OTHERS = "Not Yours",
	MAP_SHOW = "Show",
	MAP_VENDORS = "Vendors",
	MAP_TRAINERS = "Trainers",
	MAP_QUESTS = "Quests",
	MAP_DROPS = "Drops",
	MAP_LIST = "Trainers",   -- the list on the map, its vendors too (user, 2026-12-28)
	MAP_ALSO = "Also in %s",
	MAP_PROF_TIP = "Click: choose the professions, here and on the map.",
	MAP_NOBODY = "Nobody here for these professions.",
	MAP_PART_PROF = "Profession drops",
	MAP_PART_OTHER = "Other drops",
	FUTURE = "Unlearned",     -- the tick beside Farm and Craft (user, 2026-12-28)
	CCOL_COST = "To craft",
	CCOL_LOW = "Lowest price",
	CCOL_MEDIAN = "Median price",
	CCOL_QTY = "#",        -- how many are on sale at that price; the word was wider than its numbers (user, 2026-12-29)
	-- what goes on with the median, in the window's head
	SCAN = { searching = "Median: %d / %d", reading = "Median: reading %d%%", asking = "Median: asking the auction house, %s", kept = "Median: %s",
		wait = "Median: next request in %s", closed = "Median: open the auction house" },
	CCOL_PROFIT = "Profit",
	SCOL_TOTAL = "Total",
	-- where a recipe comes from, in the profession window
	FROM_KINDS = { vendor = "Vendor", trainer = "Trainer", quest = "Quest", drop = "Drop", fishing = "Fishing",
		container = "Container", world_object = "World object", pickpocket = "Pickpocketing", crafted = "Crafted",
		start = "Comes with the profession", unknown = "Unknown" },
	SALE = "Sale",   -- under the reagents in the profession window
	LOWEST = "lowest",
	LAST_SCAN = "Last scan: %s",   -- over the reagents there: the auction house's
	MEDIAN = "median",
	SCOL_HAVE = "Own",     -- (user, 2026-12-29)
	LOADING = "Loading drops...",
	EVENT_WINTER_VEIL = "Winter Veil",
	SUBTITLE_RECIPES = "Recipes you can learn, from the lowest skill up",
	RCOL_RECIPE = "Recipe",
	RCOL_SKILL = "Skill",
	RCOL_PROF = "Profession",
	RCOL_NEAREST_ZONE = "Nearest zone",
	RCOL_TIP_RECIPE = "Each recipe vendors sell or trainers teach for this profession, once.",
	RCOL_TIP_SKILL = "The skill it needs.",
	RCOL_TIP_NEAREST = "To the nearest of them, in a straight line (another continent: its name).",
	RECIPE_CLICK = "Click: who sells or teaches it, beside.",
	TILE_ALL = "All",
	TILE_ALL_TIP = "Every profession in the list.",
	TIP_NOW = "Learn now",
	TIP_LATER = "Learn later",
	TILE_NONE = "No vendor or trainer has one.",
	RANK_LEARN = "Learn %s",  -- the profession window's Recommended at the cap (user, 2026-12-28)
	RANK_VENDOR = "Book",
	RANK_TRAINER = "Trainer",
	RANK_QUEST = "Quest",
	RANK_QUEST_FROM = "Quest: %s",
	RANK_BOOK_FROM = "Book: %s",
	RANK_CLICK = "Click: a waypoint there and the map.",
	RANK_RIGHT_CLICK = "Right-click: show on the map.",
	ENTRANCE = "Entrance",
	ENTRANCE_TO = "%s (%s, entrance)", -- a trainer in a dungeon, the dungeon
	NOTHING = "No vendor or trainer has a recipe for this choice.",
	PICK_ZONE = "Click a zone for its vendors and trainers.",
	VENDOR_CLICK = "Click: a waypoint here and the map.",
	AH_BUY = "Look for it on the auction house",
	AH_BUY_HOW = "The recipe is looked for there; the auction house closed, when you open it.",
	AH_LATER = "%s will be looked for when you open the auction house.",
	RECIPE_SHIFT = "Shift-click: link the recipe.",
	CRAFT_CLICK = "Click: open it in the profession window.",
	STATUS_NOW = "You can learn it now.",
	STATUS_SKILL = "Needs %s %d (you have %d).",
	STATUS_LEVEL = "Needs level %d.",
	STATUS_REP = "Needs %s with %s.",
	STATUS_KNOWN = "Already known.",
	STATUS_OTHER = "Not one of your professions.",
	COST_FAVOR = "Costs %d %s.",
	MORE = "... and %d more",
	NO_PIN = "(no map pin on this map)",
	MINIMAP_LEFT = "Left-click: open / close the window",
	MINIMAP_RIGHT = "Right-click: settings",
	MINIMAP_DRAG = "Drag: move it round the minimap",
	-- the Options page
	-- A card each: a short name, under it what it does.
	OPT_OPEN = "Open the recipe window",
	OPT_RESET = "Center the window",
	OPT_TIP_TRADE = "Where to get it: professions",
	OPT_TIP_TRADE_TIP = "Hover a reagent in the profession window: who sells or drops it, or where it is gathered. Off: hold Alt to see it.",
	OPT_TIP_BAGS = "Where to get it: bags and bank",
	OPT_TIP_BAGS_TIP = "Hover a reagent in your bags or bank: who sells or drops it, or where it is gathered. Off: hold Alt to see it.",
	OPT_MOBS = "What a mob drops",
	OPT_MOBS_TIP = "Hover a mob: its drops, their chance and price.",
	OPT_MAP_PINS = "What drops in the zone",
	OPT_MAP_PINS_TIP = "World map: the coin tab with the list of what drops in that zone.",
	OPT_KEY = "Key for the window:",
	OPT_KEY_NONE = "not set",
	OPT_KEY_SET = "Set key",
	OPT_KEY_PRESS = "Press a key...",
	OPT_KEY_CLEAR = "Clear",
	OPT_KEY_COMBAT = "Not in combat.",
	BINDING_TOGGLE = "Open / close the window",
	FLAT_LIST = "Flat list",  -- the profession window's Filter menu: no headings
	FILTER_COLOR = "Color",   -- a submenu of it
	FILTER_ORANGE = "Orange",
	FILTER_YELLOW = "Yellow",
	FILTER_GREEN = "Green",
	FILTER_UNLEARNED = "Unlearned", -- a tick over the submenus, in the game's own word (user, 2026-12-29)
	-- the squares right of the Recipes tab's search (user, 2026-12-28)
	COLOR_NAMES = { orange = "Orange", yellow = "Yellow", green = "Green", grey = "Gray", red = "Red" },
	COLOR_TIPS = {
		orange = "Making it always raises your skill.",
		yellow = "Making it often raises your skill.",
		green = "Making it seldom raises your skill.",
		grey = "Making it no longer raises your skill, whether you can learn it yet or not.",
		red = "It would raise your skill, but you can't learn it yet: it needs more skill, a level, reputation or a profession you don't have.",
	},
	COLOR_CLICK = "Click: show only this color. Several can be on; none on: all.",
	COLOR_SORT_TIP = "Click: sort by color, from orange to red (again: by skill).",
	COLORS_NONE = "No recipe of the chosen colors. Others: right of the search.",
	FILTER_SKILL = "Skill",   -- its other submenus
	FILTER_NEXT = "Next (%d-%d)", -- under Flat list: the step of 50 your skill is in
	FILTER_ENOUGH = "Enough skill (%d)", -- under Next: none above the skill you have (user, 2026-12-28)
	FILTER_PRICE = "Price",
	FILTER_SOURCE = "Source", -- where a recipe comes from (user, 2026-12-28)
	FILTER_FROM = { trainer = "Trainer", quest = "Quest", drop = "Drop", vendor = "Vendor" },
	-- what a recipe is made of, by the profession (user, 2026-12-28)
	FILTER_MAIN = { cloth = "Cloth", herb = "Herb", leather = "Leather", metal = "Metal", dust = "Dust", ore = "Ore" },
	-- the section on top of the list, and its tick in the menu (user, 2026-12-28)
	RECOMMENDED = "Recommended",
	OTHERS = "Others",        -- the flat list's heading under it (user, 2026-12-28)
	LIST_LEVEL = "Level",     -- the ticks over the list (user, 2026-12-28); the other one: FILTER_PRICE
	CRAFT_KEY = "Key",        -- beside Enchant, no key set (user, 2026-12-28)
	CRAFT_KEY_NONE = "No key",
	CRAFT_KEY_IS = "Key: %s",
	CRAFT_KEY_DOES = "Presses the button on the right, then Yes.",
	CRAFT_KEY_SET = "Click, then press a key.",
	CRAFT_KEY_CHANGE = "Click: another key. Right click: none.",
	FOR_MANY = "For how many",   -- the field in the reagents' Total (user, 2026-12-28)
	FOR_MANY_YES = "The reagents, their cost and the sale for that many.",
	MAKE_CLICK = "Click: open the recipe for %d.",   -- on what a reagent you lack is made of
	PART_EACH = "Per Craft",
	PER_UNIT = "Per Unit",     -- a reagent's price: of one, of all it takes (user, 2026-12-28)
	ALL_UNITS = "All Units",
	PART_NEED = "Need",
	CRAFT_TIMES = "How many in a row",   -- the number beside it (user, 2026-12-28)
	CRAFT_TIMES_YES = "Yes to each is yours: one press of the key.",
	LIST_NAME = "Name",       -- between them: a click on a word sorts by its column
	LIST_PRICES = { cost = "Craft cost", vendor = "Vendor profit", auction = "Auction profit" },
	-- where an item goes, how it is made (Ctrl-click on it)
	USED_IN = "Used in",
	USED_LEVEL = "Level",
	USED_QTY = "Qty",
	USED_PRICE = "Price",
	SORT_TIP = "Click: sort by this column (again: the other way round).",
}

ns.L = L

-- the key binding's names in the game's Key Bindings window (Bindings.xml)
BINDING_HEADER_RECIPEASSISTANT = "Professions Assistant"
BINDING_NAME_RECIPEASSISTANT_TOGGLE = L.BINDING_TOGGLE
