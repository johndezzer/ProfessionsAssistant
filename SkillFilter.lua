-- Professions Assistant: the profession window's list and its Filter menu.
--
-- The menu gets the recipes' colours, by the chance of a skill-up: orange,
-- yellow, green (user, 2026-12-26), grey, and red: it needs more skill than you have.
-- None ticked: all of them. Those not learned yet have a tick of their own, "Unlearned",
-- and go by the same colours (user, 2026-12-29: red said both, too hard and not learned). The game's "Has skill up" is out, the colours say more. The game
-- builds its list as always; what is not of a ticked colour is taken out of it
-- after, and what is left sorted by the skill it needs (ReagentCost.lua).
-- The skill a recipe needs is a filter too, in steps of 50 (user, 2026-12-26).
-- So is where it comes from: a trainer, a quest, a drop, a vendor (user, 2026-12-28);
-- and what it is made of: cloth, herbs, leather, metal, dust, ore.
-- "Flat list" takes the headings out: all recipes in one list by their skill.
-- What is ticked in one submenu is any of those; the submenus and the ticks over them
-- all at once: a recipe must pass each (user, 2026-12-29).
-- Favourites stay whatever is filtered, by the colours or by the game's own
-- filters (user, 2026-12-26); a search has none, as the game has it.
--
-- The recipes you can learn yet stand among the known ones, a book before the
-- name, sorted as they are (user, 2026-12-26). Up to the skill your rank goes to; a search
-- finds those above it too. A click opens it as any other, by the game itself.
-- Before each name the skill the recipe needs, and the game's skill-up arrow.
local _, ns = ...
local RA, L = ns.RA, ns.L

-- What is ticked, kept for the character: { orange = true, ... }
local function Ticked() return RA.db.skillColors end

local function AnyColor() return next(Ticked()) ~= nil end

-- The ticked steps of skill, by number: 1 is 1-50, 2 is 51-100... What needs
-- more than the last goes with the last. None ticked: all of them.
local STEP, TOP = 50, 300
local function Ranges() return RA.db.skillRanges end
local function AnyRange() return next(Ranges()) ~= nil end
-- "Next" in the menu (user, 2026-12-28): the step of 50 you are in, till you are
-- through it: 150-200 at 170, 200-250 from 200 on. Nil at the top.
local function NextRange(prof)
	local have = prof and RA.Skills()[prof]
	if not have or have.rank >= TOP then return end
	local low = math.floor(have.rank / STEP) * STEP
	return math.max(low, 1), math.min(low + STEP, TOP)
end
local function NextTicked(prof)
	if RA.db.skillNext then return NextRange(prof) end
end
-- "Enough skill" in the menu (user, 2026-12-28): none that needs more than you have
-- now, whatever else is ticked. Those you can learn already stay. The skill you
-- have; nil unticked. What you know never needs more, so only future ones are asked.
local function Mine(prof)
	local have = RA.db.skillEnough and prof and RA.Skills()[prof]
	return have and have.rank or nil
end
local function Between(skill, low, high) return low ~= nil and skill >= low and skill <= high end
-- low, high: what Next is ticked for; a recipe must be in that and in a ticked step.
local function RangeTicked(skill, low, high)
	if not skill or skill <= 0 then return true end   -- one we don't know stays
	if low and not Between(skill, low, high) then return false end
	if not AnyRange() then return true end
	return Ranges()[math.min(math.ceil(skill / STEP), math.ceil(TOP / STEP))] == true
end

-- The ticked sources; one of a recipe's is enough. None ticked: all of them.
local FROM = { "trainer", "quest", "drop", "vendor" }   -- in the menu
local function Sources() return RA.db.recipeFrom end
local function AnySource() return next(Sources()) ~= nil end
local function SourceTicked(spell)
	if not AnySource() then return true end
	local has = RA.RecipeOrigins(spell)
	for name in pairs(Sources()) do if has[name] then return true end end
	return false
end

-- The window's profession as our data has it (its skill line).
local function SkillLine(info)
	for _, id in ipairs({ info.professionID or 0, info.parentProfessionID or 0 }) do
		if (ns.Catalog or {})[id] then return id end
	end
	for _, id in ipairs(RA.Professions) do
		if info.professionName and RA.ProfessionName(id) == info.professionName then return id end
	end
end

-- What a profession mostly works with (user, 2026-12-28): cloth, herbs, leather,
-- metal, dust, ore, from the simplest to the dearest, a filter of each one's own.
-- { item, name, also = the same in another shape (a bolt, a hide, a tube), weak =
-- what counts only in a recipe with none of the others (a grinding stone, an
-- enchant of essences alone) }. A recipe goes with the dearest it takes: Felcloth
-- Pants with Felcloth, not with their runecloth. A potion goes with each of its
-- herbs (every). Cooking has no such thing.
local CLOTH = { label = "cloth",
	{ 2589, "Linen Cloth", also = { 2996 } }, { 2592, "Wool Cloth", also = { 2997 } }, { 4306, "Silk Cloth", also = { 4305 } },
	{ 4338, "Mageweave Cloth", also = { 4339 } }, { 14047, "Runecloth", also = { 14048 } }, { 14256, "Felcloth" },
	{ 14342, "Mooncloth" } }
local METAL = { label = "metal",
	{ 2840, "Copper Bar", also = { 4359, 4361 }, weak = { 2835, 3470, 4357 } },
	{ 2842, "Silver Bar", also = { 4404 } },
	{ 2841, "Bronze Bar", also = { 3576, 4371, 4375, 4382 }, weak = { 2836, 3478, 4364 } },
	{ 3577, "Gold Bar", also = { 10558 } },
	{ 3575, "Iron Bar", also = { 4387 }, weak = { 2838, 3486, 4377 } },
	{ 3859, "Steel Bar", also = { 4389 } },
	{ 6037, "Truesilver Bar" },
	{ 3860, "Mithril Bar", also = { 10559, 10560, 10561 }, weak = { 7912, 7966, 10505 } },
	{ 12359, "Thorium Bar", also = { 15994, 16000 }, weak = { 12365, 12644, 15992 } },
	{ 11371, "Dark Iron Bar" }, { 12655, "Enchanted Thorium Bar" }, { 249726, "Azerothium Bar" },
	{ 12360, "Arcanite Bar", also = { 16006 } }, { 251291, "Heavy Thorium Bar" }, { 251290, "Legionite Bar" } }
local MAIN = {
	[197] = CLOTH, [129] = CLOTH,     -- Tailoring, First Aid
	[164] = METAL, [202] = METAL,     -- Blacksmithing, Engineering
	[171] = { label = "herb", every = true,
		{ 2447, "Peacebloom" }, { 765, "Silverleaf" }, { 2449, "Earthroot" }, { 785, "Mageroyal" }, { 2450, "Briarthorn" },
		{ 2452, "Swiftthistle" }, { 249399, "Frilled Lichen" }, { 3820, "Stranglekelp" }, { 2453, "Bruiseweed" },
		{ 3355, "Wild Steelbloom" }, { 3369, "Grave Moss" }, { 3356, "Kingsblood" }, { 3357, "Liferoot" },
		{ 3818, "Fadeleaf" }, { 3821, "Goldthorn" }, { 3358, "Khadgar's Whisker" }, { 3819, "Wintersbite" },
		{ 4625, "Firebloom" }, { 8831, "Purple Lotus" }, { 8153, "Wildvine" }, { 8836, "Arthas' Tears" },
		{ 249424, "Rosecap" }, { 8838, "Sungrass" }, { 8839, "Blindweed" }, { 8845, "Ghost Mushroom" },
		{ 8846, "Gromsblood" }, { 13464, "Golden Sansam" }, { 13463, "Dreamfoil" }, { 13465, "Mountain Silversage" },
		{ 13466, "Plaguebloom" }, { 13467, "Icecap" }, { 13468, "Black Lotus" }, { 248821, "Demonsage" },
		{ 248822, "Death Lotus" }, { 248823, "Marefoil" }, { 249274, "Stranglevine" } },
	[165] = { label = "leather",
		{ 2318, "Light Leather", also = { 783, 4231 }, weak = { 2934 } }, { 2319, "Medium Leather", also = { 4232, 4233 } },
		{ 4234, "Heavy Leather", also = { 4235, 4236 } }, { 4304, "Thick Leather", also = { 8169, 8172 } },
		{ 8170, "Rugged Leather", also = { 8171, 15407 } }, { 248825, "Fel Leather", also = { 248824 } } },
	[333] = { label = "dust",
		{ 10940, "Strange Dust", weak = { 10938, 10939, 10998, 10978 } },
		{ 11083, "Soul Dust", weak = { 11082, 11134, 11084, 11138 } },
		{ 11137, "Vision Dust", weak = { 11135, 11174, 11139, 11177 } },
		{ 11176, "Dream Dust", weak = { 11175, 16202, 11178, 14343 } },
		{ 16204, "Illusion Dust", weak = { 16203, 14344, 20725 } } },
	[186] = { label = "ore",          -- smelting
		{ 2770, "Copper Ore" }, { 2771, "Tin Ore", also = { 3576, 2840 } }, { 2775, "Silver Ore" },
		{ 2772, "Iron Ore", also = { 3575 } }, { 2776, "Gold Ore" }, { 3858, "Mithril Ore" }, { 7911, "Truesilver Ore" },
		{ 11370, "Dark Iron Ore" }, { 10620, "Thorium Ore", also = { 12359 } }, { 249426, "Pitchblende" },
		{ 248815, "Heavy Thorium Ore" } },
}
-- item -> its place in the list; the weak ones apart
for _, list in pairs(MAIN) do
	list.at, list.weakAt = {}, {}
	for i, m in ipairs(list) do
		list.at[m[1]] = i
		for _, item in ipairs(m.also or {}) do list.at[item] = i end
		for _, item in ipairs(m.weak or {}) do list.weakAt[item] = i end
	end
end
-- The open window's profession and its list; the ticks, by item, are kept for
-- each profession apart.
local function Main()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local info = page and page.professionInfo
	local prof = info and SkillLine(info)
	return MAIN[prof or 0], prof
end
local function MainTicks(prof)
	local all = RA.db.recipeMain
	all[prof] = all[prof] or {}
	return all[prof]
end
local function AnyMain()
	local list, prof = Main()
	return list ~= nil and next(MainTicks(prof)) ~= nil
end
local function MainTicked(spell)
	local list, prof = Main()
	local ticks = list and MainTicks(prof)
	if not (ticks and next(ticks)) then return true end
	local parts = ns.Reagents.Parts(spell)
	if not parts then return true end   -- the game hasn't told yet: it stays
	local best, weak
	for _, r in ipairs(parts.reagents) do
		local at, less = list.at[r[1]], list.weakAt[r[1]]
		if at and list.every and ticks[list[at][1]] then return true end
		if at and (not best or at > best) then best = at end
		if less and (not weak or less > weak) then weak = less end
	end
	best = best or weak
	return best ~= nil and not list.every and ticks[list[best][1]] == true
end
-- Whether any recipe of the profession takes it; all of them while the recipes
-- are still being read.
local function MainUsed(m, prof)
	local R = ns.Reagents
	if R.Reading() or R.IsUsedBy(m[1], prof) then return true end
	for _, items in ipairs({ m.also or {}, m.weak or {} }) do
		for _, item in ipairs(items) do if R.IsUsedBy(item, prof) then return true end end
	end
	return false
end
-- By the game's name, in its language; ours till it has the item.
local function MainName(m)
	local name = C_Item.GetItemInfo(m[1])
	if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(m[1]) end
	return name or m[2]
end

local function Any() return AnyColor() or AnyRange() or AnySource() or AnyMain() end

-- The game's difficulties by our names; a recipe of no other is grey.
local ORDER = { "red", "orange", "yellow", "green", "grey" }   -- in the menu, the hardest first
local function NameOf(difficulty)
	local D = Enum.TradeskillRelativeDifficulty
	return (difficulty == D.Optimal and "orange") or (difficulty == D.Medium and "yellow")
		or (difficulty == D.Easy and "green") or nil
end

-- One still to learn has the colour it would have learned, red only while your skill
-- is too low for it (user, 2026-12-29); the menu's Color and Recommended go by that, as
-- by the known ones'. By our numbers, where they lack by the game's word.
local function FutureName(info)
	local recipe, prof = RA.RecipeDetails(info.recipeID)
	local color = recipe and RA.SkillColor(info.recipeID, recipe, prof)
	if color == RA.STATUS_COLOR.skill then return "red" end
	for _, name in ipairs(ORDER) do
		if color and color == RA.HUE[name] then return name end
	end
	return NameOf(info.relativeDifficulty) or "grey"
end
local function FutureTicked(info) return not AnyColor() or Ticked()[FutureName(info)] == true end

local FAVORITES = -1   -- the category the game puts them under

-- Out of the list's tree: the known recipes of other colours or skills, then the
-- headings left with no recipe under them; not the favourites. The game's own spacing rows stay. Returns
-- whether any recipe is left.
local function Prune(node, low, high)
	local children, left = node:GetNodes(), false
	for i = #children, 1, -1 do
		local child = children[i]
		local data = child:GetData()
		local keep
		if data.recipeInfo then
			local name = NameOf(data.recipeInfo.relativeDifficulty) or "grey"
			local recipe = RA.RecipeDetails(data.recipeInfo.recipeID)
			keep = (not AnyColor() or Ticked()[name] == true) and RangeTicked(recipe and recipe.skill, low, high)
				and SourceTicked(data.recipeInfo.recipeID) and MainTicked(data.recipeInfo.recipeID)
		elseif data.categoryInfo then
			keep = data.categoryInfo.categoryID == FAVORITES or Prune(child, low, high)
		end
		if keep then
			left = true
		elseif keep ~= nil then
			node:Remove(child, true)   -- true: the list is redrawn once, below
		end
	end
	return left
end

-- The game's own filters that an unlearned recipe can't be asked about; the
-- Slots it can, below.
local function GameFilters()
	local C = C_TradeSkillUI
	return C.GetOnlyShowMakeableRecipes() or C.GetOnlyShowSkillUpRecipes() or C.GetOnlyShowFirstCraftRecipes()
end

-- The menu's Slots for what a recipe makes (user, 2026-12-26: one unticked hid
-- all the red ones). The game tells only their names: a slot's own, or the
-- item's kind; what is not worn is Created Items.
local SLOTS = {
	INVTYPE_HEAD = { "HEADSLOT" }, INVTYPE_NECK = { "NECKSLOT" }, INVTYPE_SHOULDER = { "SHOULDERSLOT" },
	INVTYPE_BODY = { "SHIRTSLOT" }, INVTYPE_CHEST = { "CHESTSLOT" }, INVTYPE_ROBE = { "CHESTSLOT" },
	INVTYPE_WAIST = { "WAISTSLOT" }, INVTYPE_LEGS = { "LEGSSLOT" }, INVTYPE_FEET = { "FEETSLOT" },
	INVTYPE_WRIST = { "WRISTSLOT" }, INVTYPE_HAND = { "HANDSSLOT" }, INVTYPE_CLOAK = { "BACKSLOT" },
	INVTYPE_FINGER = { "FINGER0SLOT" }, INVTYPE_TRINKET = { "TRINKET0SLOT" }, INVTYPE_TABARD = { "TABARDSLOT" },
	INVTYPE_WEAPON = { "MAINHANDSLOT", "SECONDARYHANDSLOT" }, INVTYPE_2HWEAPON = { "MAINHANDSLOT" },
	INVTYPE_WEAPONMAINHAND = { "MAINHANDSLOT" }, INVTYPE_WEAPONOFFHAND = { "SECONDARYHANDSLOT" },
	INVTYPE_SHIELD = { "SECONDARYHANDSLOT" }, INVTYPE_HOLDABLE = { "SECONDARYHANDSLOT" },
	INVTYPE_RANGED = { "RANGEDSLOT" }, INVTYPE_RANGEDRIGHT = { "RANGEDSLOT" }, INVTYPE_THROWN = { "RANGEDSLOT" },
	INVTYPE_AMMO = { "AMMOSLOT" }, INVTYPE_BAG = { "BAGSLOT" },
}
for _, kind in ipairs({ "", "INVTYPE_NON_EQUIP", "INVTYPE_NON_EQUIP_IGNORE" }) do SLOTS[kind] = { "NONEQUIPSLOT" } end

-- Which are ticked, by name; nil with all of them.
local function TickedSlots()
	local C = C_TradeSkillUI
	if not C.AreAnyInventorySlotsFiltered() then return end
	local ticked = {}
	for i = 1, C.GetAllFilterableInventorySlotsCount() do
		ticked[C.GetFilterableInventorySlotName(i) or ""] = not C.IsInventorySlotFiltered(i)
	end
	return ticked
end

-- Whether they let an item through. In doubt it stays.
local function SlotTicked(ticked, item)
	if not (ticked and item) then return true end
	local kind = select(4, C_Item.GetItemInfoInstant(item))
	if not SLOTS[kind or false] then return true end
	local own = ticked[_G[kind] or ""]
	local found = own ~= nil
	for _, slot in ipairs(SLOTS[kind]) do
		local on = ticked[_G[slot] or ""]
		if on then return true end
		found = found or on ~= nil
	end
	return own or not found
end

-- Into a node of the tree at a place, without the game sorting it again.
local function Put(node, data, index)
	local sort = node.sortComparator
	node.sortComparator = nil
	local new = node:InsertNodeAtIndex(data, index)
	node.sortComparator = sort
	return new
end

-- What the tree has: its recipes by id, its headings by category, and the
-- number the game gives those of known recipes. Favourites are
-- the same recipes again.
local function Read(node, recipes, headings)
	local group
	for _, child in ipairs(node:GetNodes()) do
		local data = child:GetData()
		if data.recipeInfo then
			recipes[data.recipeInfo.recipeID] = true
		elseif data.categoryInfo and data.categoryInfo.categoryID ~= FAVORITES then
			headings[data.categoryInfo.categoryID] = child
			group = Read(child, recipes, headings) or data.group or group
		end
	end
	return group
end

-- A heading the game left out, having no known recipe under it: made as the
-- game makes them, in its place among the others.
local LEARNED = 2   -- the game's number for the group, with no heading to ask
local function Heading(page, root, headings, group, id)
	local category = C_TradeSkillUI.GetCategoryInfo(id)
	if not category then return end
	category.group = group
	local parent = headings[category.parentCategoryID or 0] or root
	local nodes = parent:GetNodes()
	local index = #nodes + 1
	for i, node in ipairs(nodes) do
		local data = node:GetData()
		if not data.categoryInfo
			or data.group == group and (data.categoryInfo.uiOrder or 0) > (category.uiOrder or 0) then
			index = i
			break
		end
	end
	local heading = Put(parent, { categoryInfo = category, group = group }, index)
	Put(heading, { topPadding = true, order = -1 }, 1)
	Put(heading, { bottomPadding = true, order = 1 }, 2)
	local collapses = page.GetCollapses and page:GetCollapses()
	if collapses and collapses[id] then heading:SetCollapsed(true) end
	headings[id] = heading
	return heading
end

local function AddFuture(page, root)
	local prof = SkillLine(page.professionInfo)
	if not prof then return false end
	local recipes, headings, added = {}, {}, false
	local group = Read(root, recipes, headings) or LEARNED
	local box = page.RecipeList.SearchBox
	local search = box:HasText() and box:GetText():lower() or nil
	local future, reach = RA.FutureRecipes(prof)
	local low, high = NextTicked(prof)
	local mine = Mine(prof)
	-- those above your rank only for a search, Next or a ticked step of skill
	local function Wanted(skill)
		if mine and skill > mine then return false end
		return (search or low or AnyRange() or skill <= reach) and RangeTicked(skill, low, high)
	end
	local slots = TickedSlots()
	for i, entry in ipairs(future) do
		if not recipes[entry.spell] and Wanted(entry.skill) and SlotTicked(slots, entry.item) and SourceTicked(entry.spell)
			and MainTicked(entry.spell) then
			local info = C_TradeSkillUI.GetRecipeInfo(entry.spell)
			local id = info and info.name and info.categoryID
			if id and not info.learned and FutureTicked(info) and (not search or info.name:lower():find(search, 1, true)) then
				local heading = headings[id] or Heading(page, root, headings, group, id)
				if heading then
					local nodes = heading:GetNodes()
					local last = nodes[#nodes]   -- the space under a heading's recipes stays last
					Put(heading, { recipeInfo = info, future = entry, order = i / (#future + 1) },
						last and last:GetData().bottomPadding and #nodes or #nodes + 1)
					added = true
				end
			end
		end
	end
	return added
end

-- The favourites the game's own filters left out, back under their heading,
-- first in the list, made as the game makes them. Returns them by id.
local function AddFavorites(page, root)
	local C, heading, there = C_TradeSkillUI, nil, {}
	for _, node in ipairs(root:GetNodes()) do
		local category = node:GetData().categoryInfo
		if category and category.categoryID == FAVORITES then heading = node end
	end
	for _, node in ipairs(heading and heading:GetNodes() or {}) do
		local recipe = node:GetData().recipeInfo
		if recipe then there[recipe.recipeID] = true end
	end
	local back
	for _, id in ipairs(C.GetAllRecipeIDs()) do
		local info = C.IsRecipeFavorite(id) and Professions.GetFirstRecipe(C.GetRecipeInfo(id))
		if info and info.learned and not there[info.recipeID] then
			there[info.recipeID] = true
			if not heading then
				local category = { name = PROFESSIONS_CATEGORY_FAVORITE, uiOrder = 0, group = 1, categoryID = FAVORITES }
				heading = Put(root, { categoryInfo = category, group = 1 }, 1)
				Put(heading, { topPadding = true, order = -1 }, 1)
				Put(heading, { bottomPadding = true, order = 1 }, 2)
				local collapses = page.GetCollapses and page:GetCollapses()
				if collapses and collapses[FAVORITES] then heading:SetCollapsed(true) end
			end
			info = CopyTable(info)
			info.favoritesInstance = true
			Put(heading, { recipeInfo = info, order = 0 }, #heading:GetNodes())   -- before the space under them
			back = back or {}
			back[info.recipeID] = info
		end
	end
	return back
end

-- Recommended (user, 2026-12-28): the recipes that raise your skill the
-- cheapest, five of them, on top of the list under the favourites; the same
-- recipes stay under their headings too. Orange and yellow ones, as
-- the list colours them, by what the list says at their right (ns.NetCost, ReagentCost.lua). Only of those the
-- filters let through (user, 2026-12-29): the ones in the list, but for the favourites.
-- With your skill at its cap none raises it: the next rank and who teaches it
-- instead (user, 2026-12-28: the section was gone without a word). Second of
-- what it returns; at the last cap nothing.
local RECOMMENDED, MOST = -2, 5
local listed = {}   -- by id: what the filters let through
local function Listed(node)
	for _, child in ipairs(node:GetNodes()) do
		local data = child:GetData()
		if data.recipeInfo then listed[data.recipeInfo.recipeID] = true
		elseif not (data.categoryInfo and data.categoryInfo.categoryID == FAVORITES) then Listed(child) end
	end
end
local function Best(page)
	local C, prof = C_TradeSkillUI, SkillLine(page.professionInfo)
	local have = prof and RA.Skills()[prof]
	if RA.db.hideRecommended or not (have and ns.NetCost) then return {} end
	if have.maxRank > 0 and have.rank >= have.maxRank then
		-- without prices there is no tick in the menu to take it away with
		return {}, ns.ListPrice and ns.ListPrice() and RA.NextRank(prof) or nil
	end
	local out, there = {}, {}
	local function Add(info, color, future)
		if not (info and info.name and listed[info.recipeID] and (color == "orange" or color == "yellow")) or there[info.recipeID] or info.disabled or info.isRecraft then return end
		there[info.recipeID] = true
		local wait = C.GetRecipeCooldown and C.GetRecipeCooldown(info.recipeID)
		if type(wait) == "number" and wait > 0 then return end
		local e = ns.NetCost(info, future and (RA.RecipeDetails(info.recipeID)))
		if not e then return end
		e.info, e.future, e.id = info, future, info.recipeID
		out[#out + 1] = e
	end
	for _, id in ipairs(C.GetAllRecipeIDs()) do
		local info = C.GetRecipeInfo(id)
		if info and info.learned then
			Add(Professions.GetFirstRecipe(info), NameOf(info.relativeDifficulty))
		end
	end
	for _, entry in ipairs((RA.FutureRecipes(prof))) do
		if entry.status == "now" then
			local info = C.GetRecipeInfo(entry.spell)
			if info and not info.learned then Add(info, FutureName(info), entry) end
		end
	end
	table.sort(out, function(a, b)
		if a.by ~= b.by then return a.by < b.by end
		return a.id < b.id
	end)
	for i = #out, MOST + 1, -1 do out[i] = nil end
	return out
end

-- The section as it is to be now. Returns whether anything changed.
local function AddRecommended(page, root)
	local best, rank = Best(page)
	local old, place = nil, 1
	local function Who(r) return r and r.cap .. (r.where and r.where.name or "") end
	for i, node in ipairs(root:GetNodes()) do
		local data = node:GetData()
		if data.best then old = node
		elseif data.categoryInfo and data.categoryInfo.categoryID == FAVORITES then place = i + 1 end
	end
	local was = old and old:GetData().best or {}
	local same = #was == #best and Who(old and old:GetData().rank) == Who(rank)
	for i, e in ipairs(best) do same = same and was[i].id == e.id and was[i].by == e.by and was[i].what == e.what and was[i].sale == e.sale end
	if same then return false end
	local collapses, shut = page.GetCollapses and page:GetCollapses(), nil
	if old then
		shut = old:IsCollapsed()
		root:Remove(old, true)
	else
		shut = collapses and collapses[RECOMMENDED]
	end
	if not (best[1] or rank) then return true end
	local category = { name = L.RECOMMENDED, uiOrder = 0, group = 1.5, categoryID = RECOMMENDED }
	local heading = Put(root, { categoryInfo = category, group = 1.5, best = best, rank = rank }, place)
	Put(heading, { topPadding = true, order = -1 }, 1)
	-- a bare row to the game, as high as this says; RankRow fills it
	if rank then Put(heading, { dividerHeight = 20, rank = rank, order = 0 }, 2) end
	for i, e in ipairs(best) do
		local info = CopyTable(e.info)
		info.favoritesInstance = "recommended"   -- told from the same recipe under its heading, as the game's favourites
		e.info = info
		Put(heading, { recipeInfo = info, future = e.future, bestOf = e, order = 0 }, i + 1)
	end
	Put(heading, { bottomPadding = true, order = 1 }, #best + (rank and 3 or 2))
	if shut then heading:SetCollapsed(true) end
	return true
end

-- Puts recipes in with one of those above; the list is redrawn once after
-- it, not at each. Returns what that does, false when it fails.
local function Quietly(add, page, provider)
	local redraw = provider.Invalidate
	provider.Invalidate = function() end
	local ok, added = pcall(add, page, provider:GetRootNode())
	provider.Invalidate = redraw
	if not ok then geterrorhandler()(added) end
	return ok and added
end

-- The recipes of every heading but the favourites' under none, in one spacing
-- row, so they stand as far in as before. SortNode (ReagentCost.lua) puts them
-- in order. The favourites are over them already, so not again among them
-- (user, 2026-12-28). Returns whether there were any.
local function Flatten(_, root)
	local rows, first, favorite, again = {}, nil, {}, false
	for _, node in ipairs(root:GetNodes()) do
		local category = node:GetData().categoryInfo
		if category and category.categoryID == FAVORITES then
			for _, child in ipairs(node:GetNodes()) do
				local recipe = child:GetData().recipeInfo
				if recipe then favorite[recipe.recipeID] = true end
			end
		end
	end
	local function Take(node)
		for _, child in ipairs(node:GetNodes()) do
			local data = child:GetData()
			if data.recipeInfo then
				if favorite[data.recipeInfo.recipeID] then again = true else rows[#rows + 1] = child end
			elseif data.categoryInfo and data.categoryInfo.categoryID == FAVORITES then
				first = child
			elseif data.categoryInfo then
				Take(child)
			end
		end
	end
	Take(root)
	if not (rows[1] or again) then return false end
	wipe(root:GetNodes())
	if first then table.insert(root:GetNodes(), first) end
	if not rows[1] then return true end
	local all = Put(root, { topPadding = true, flat = true, group = LEARNED }, first and 2 or 1)
	for i, row in ipairs(rows) do
		row.parent = all
		all:GetNodes()[i] = row
	end
	Put(all, { bottomPadding = true, order = 1 }, #rows + 1)
	return true
end

-- With the favourites or Recommended over it the flat list has a heading as they
-- have, "Others" (user, 2026-12-28: not only a gap between them); alone, none.
-- Returns whether that changed.
local OTHERS = -3
local function HeadOthers(page, root)
	local all, over
	for _, node in ipairs(root:GetNodes()) do
		if node:GetData().flat then all = node else over = true end
	end
	local data = all and all:GetData()
	if not data or (data.categoryInfo ~= nil) == (over == true) then return false end
	if over then
		data.topPadding = nil
		data.categoryInfo = { name = L.OTHERS, uiOrder = 0, group = LEARNED, categoryID = OTHERS }
		Put(all, { topPadding = true, order = -1 }, 1)
		local collapses = page.GetCollapses and page:GetCollapses()
		if collapses and collapses[OTHERS] then all:SetCollapsed(true) end
	else
		data.topPadding, data.categoryInfo = true, nil
		all:Remove(all:GetNodes()[1], true)
		all:SetCollapsed(false)
	end
	return true
end

local function Flat(page, provider)
	if not RA.db.flatList or C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsTradeSkillGuild()
		or not Professions.InLocalCraftingMode() then return false end
	return Quietly(Flatten, page, provider)
end

local function Favorites(page, provider)
	if page.RecipeList.SearchBox:HasText() or C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsTradeSkillGuild()
		or not Professions.InLocalCraftingMode() then return false end
	return Quietly(AddFavorites, page, provider)
end

local chosen   -- the recipe open was clicked under Recommended: its id
local function Recommended(page, provider)
	if page.RecipeList.SearchBox:HasText() or C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsTradeSkillGuild()
		or not Professions.InLocalCraftingMode() then return false end
	return Quietly(AddRecommended, page, provider)
end
-- That one marked again there, the list being new; true if it is there.
local function KeepChosen(page)
	local shown = chosen and page.SchematicForm:GetRecipeInfo()
	shown = shown and Professions.GetFirstRecipe(shown) or shown
	if not (shown and shown.recipeID == chosen) then return end
	for _, node in ipairs(page.RecipeList.ScrollBox:GetDataProvider():GetRootNode():GetNodes()) do
		for _, e in ipairs(node:GetData().best or {}) do
			if e.id == chosen then
				page.RecipeList:SelectRecipe(e.info, false)
				return true
			end
		end
	end
	-- no longer among them: under its heading
	page.RecipeList:SelectRecipe(shown, false)
end

-- Whether any was put in.
local function Future(page, provider)
	if not RA.db.skillUnlearned or GameFilters() or C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsTradeSkillGuild()
		or not Professions.InLocalCraftingMode() then return false end
	return Quietly(AddFuture, page, provider)
end

-- Left of each name: the skill it needs, and the game's arrow with its tooltip,
-- the chance of a skill-up; the name in that chance's colour too (user, 2026-12-26:
-- the arrow and the colour are hints, both stay). One not learned yet has a book in
-- the arrow's place (user, 2026-12-29).
local numbers, tints = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local books = setmetatable({}, { __mode = "k" })
local BOOK = "Interface\\Icons\\INV_Misc_Book_09"
local BOOK_X, BOOK_W = 25, 13   -- its middle, between the number (16) and the name (34)
local COLORS = { orange = DIFFICULT_DIFFICULTY_COLOR, yellow = FAIR_DIFFICULTY_COLOR, green = EASY_DIFFICULTY_COLOR }
local SKILL, ARROW = 16, 2   -- the number's right edge; the arrow's frame, itself at its right
-- The numbers hidden by the tick over them (ReagentCost.lua): the arrow and the
-- name this much to the left, in their place.
function ns.ListShift() return RA.db.hideLevels and 20 or 0 end
local function Tint(row)
	local color = tints[row]
	if not color then return end
	row.Label:SetVertexColor(unpack(color))
	row.Count:SetVertexColor(unpack(color))
end
local function Row(row, node)
	local data = node and node.GetData and node:GetData()
	local info = data and data.recipeInfo
	if not (info and row.Label and row.Count and row.SkillUps and row.SetLabelFontColors) then return end
	local number = numbers[row]
	if not number then
		number = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		number:SetPoint("RIGHT", row, "LEFT", SKILL, 0)
		numbers[row] = number
		-- more than one point at once: its count stood where our number is
		local points, icon = row.SkillUps.Text, row.SkillUps.Icon
		if points and icon then
			points:ClearAllPoints()
			points:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
			points:SetTextScale(0.8)
		end
		-- the game colours the name again as the mouse leaves it
		hooksecurefunc(row, "SetLabelFontColors", function(self, color)
			if color ~= HIGHLIGHT_FONT_COLOR then Tint(self) end
		end)
	end
	local recipe = RA.RecipeDetails(info.recipeID)
	local skill = recipe and recipe.skill or 0
	number:SetText(skill > 0 and skill or "")
	number:SetShown(not RA.db.hideLevels)
	local name = NameOf(info.relativeDifficulty)
	local color = COLORS[name]
	local future = data.future and FutureName(info)
	tints[row] = future and (RA.HUE[future] or RA.STATUS_COLOR.skill) or color and { color:GetRGB() } or nil
	if tints[row] then number:SetTextColor(unpack(tints[row])) else number:SetTextColor(0.5, 0.5, 0.5) end
	row:SetLabelFontColors(row:GetLabelColor())   -- the game's, then ours over it
	row.SkillUps:ClearAllPoints()
	row.SkillUps:SetPoint("LEFT", row, "LEFT", ARROW - ns.ListShift(), name == "orange" and 1 or 0)
	local book = books[row]
	if future and not book then
		book = row:CreateTexture(nil, "OVERLAY")
		book:SetTexture(BOOK)
		book:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- without the icon's own border
		book:SetSize(BOOK_W, BOOK_W)
		books[row] = book
	end
	if future then
		row.SkillUps:Hide()
		book:ClearAllPoints()
		book:SetPoint("CENTER", row, "LEFT", BOOK_X - ns.ListShift(), 0)
	end
	if book then book:SetShown(future ~= nil and future ~= false) end   -- the row is used again for the others
end

-- The next rank's row under Recommended: "Learn Artisan: Annora, Uldaman", how far;
-- a click: the way there. The game uses the bare rows again as spacing ones.
local rankRows = setmetatable({}, { __mode = "k" })
-- As in our own window (user, 2026-12-28: its card in place of a tooltip of text).
local function RankTip(self)
	ns.RankCard(self, self.rank, self.rank.prof):SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -4)
end
local function RankRow(row, node)
	local data = node and node.GetData and node:GetData()
	local rank = data and not data.categoryInfo and data.rank
	local b = rankRows[row]
	if not rank then
		if b then b:Hide() end
		return
	end
	if not b then
		b = CreateFrame("Button", nil, row)
		b:SetAllPoints()
		ns.Look.Hover(b, 0.1)
		b.far = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.far:SetPoint("RIGHT", -5, 0)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.text:SetPoint("LEFT", -5, 0)
		b.text:SetPoint("RIGHT", b.far, "LEFT", -8, 0)
		b.text:SetJustifyH("LEFT")
		b.text:SetWordWrap(false)
		b:SetScript("OnClick", function(self) ns.RankWaypoint(self.rank) end)
		b:SetScript("OnEnter", RankTip)
		b:SetScript("OnLeave", ns.CardHide)
		rankRows[row] = b
	end
	b.rank = rank
	local w, learn = rank.where, L.RANK_LEARN:format(rank.name)
	local who = w and w.name and (w.name .. (w.zone and ", " .. w.zone or ""))
	b.text:SetText("|cffffd100" .. learn .. (who and ":|r " .. who or "|r"))
	b.far:SetText(w and w.yards and RA.Distance(w.yards) or "")
	b:Show()
end

local lastProfession
local offset   -- how far the list was scrolled before the game built it anew

local function AfterInit(page)
	local info = page.professionInfo
	local changed = info and info.professionID ~= lastProfession
	lastProfession = info and info.professionID
	local list = page.RecipeList
	local provider = list.ScrollBox:GetDataProvider()
	if not (provider and provider.GetRootNode) then return end
	local low, high
	if info and Professions.InLocalCraftingMode() then low, high = NextTicked(SkillLine(info)) end
	local pruned = Any() or low ~= nil
	local left = pruned and Prune(provider:GetRootNode(), low, high)
	local back = info and Favorites(page, provider)
	local added = info and Future(page, provider)
	wipe(listed)
	Listed(provider:GetRootNode())
	local flat = info and Flat(page, provider)
	local best = info and Recommended(page, provider)
	if flat then Quietly(HeadOthers, page, provider) end
	local sorted = ns.SortList and ns.SortList(provider:GetRootNode())
	if not (pruned or sorted or added or back or flat or best) then return end
	provider:Invalidate()
	if pruned then list.NoResultsText:SetShown(not left) end
	if added or back or best then list.NoResultsText:Hide() end
	-- A profession just opened shows its first recipe: the first one now. One
	-- opened at a recipe: the list goes to where that one is now.
	local open = info and info.openRecipeID
	if not (changed or open) then
		if not (added or back or flat or best) then return end
		-- the game's list was shorter without them, and may have gone up
		if offset and not list.SearchBox:HasText() then
			list.ScrollBox:ScrollToOffset(offset, ScrollBoxConstants.NoScrollInterpolation)
		end
	end
	if not (changed or open) and KeepChosen(page) then return end
	-- a future one open: the game didn't find it in its list, or it is learned now
	local shown = page.SchematicForm:GetRecipeInfo()
	-- a favourite open that the game didn't find in its list: marked in it
	local first = back and shown and Professions.GetFirstRecipe(shown)
	if first and back[first.recipeID] and not (changed or open) then
		list:SelectRecipe(back[first.recipeID], false)
		return
	end
	local again = not (changed or open) and shown and not shown.learned and shown.recipeID
	if not (changed or open or again) then return end
	first = nil   -- with only future ones in the list, the first of them
	for _, node in provider:EnumerateEntireRange() do
		local data = node:GetData()
		local recipe = data.recipeInfo
		if data.bestOf then   -- the same one is under its heading
			recipe = nil
		elseif again then
			if recipe and recipe.recipeID == again then
				if data.future then list:SelectRecipe(recipe, false) else page:SelectRecipe(recipe) end
				return
			end
		elseif recipe and not recipe.isRecraft and (open and recipe.recipeID == open or not open and not data.future) then
			list:SelectRecipe(recipe, open ~= nil)
			return
		elseif data.future then
			first = first or recipe
		end
	end
	if first and changed and not open then list:SelectRecipe(first, false) end
end

local function Attach()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local list = page and page.RecipeList
	local dropdown = list and list.FilterDropdown
	if not (dropdown and dropdown.ResetButton and page.Init and page.Reset and Menu and Menu.ModifyMenu) then return end

	local function Rebuild()
		if not (page:IsVisible() and page.professionInfo) then return end
		if C_TradeSkillUI.IsDataSourceChanging() then return end   -- the game rebuilds it by itself then
		page:Init(Professions.GetProfessionInfo())
	end

	-- called right before the list gets what it returns
	hooksecurefunc(Professions, "GenerateCraftingDataProvider", function()
		offset = list.ScrollBox:GetDataProvider() and list.ScrollBox:GetDerivedScrollOffset() or nil
	end)
	hooksecurefunc(page, "Init", AfterInit)
	-- Opened at a recipe that a search or a filter keeps out of the list: shown all
	-- the same, the game would show the one before (user, 2026-12-28: a click in Craft)
	hooksecurefunc(page, "Init", function()
		local open = page.professionInfo and page.professionInfo.openRecipeID
		if not open then return end
		local shown = page.SchematicForm:GetRecipeInfo()
		local first = shown and Professions.GetFirstRecipe(shown) or shown
		if shown and (shown.recipeID == open or first.recipeID == open) then return end
		local info = C_TradeSkillUI.GetRecipeInfo(open)
		if info then page:SelectRecipe(info, true) end   -- true: not looked for in the list
	end)
	hooksecurefunc(page, "SelectRecipe", function(_, recipe)
		chosen = recipe and recipe.favoritesInstance == "recommended" and recipe.recipeID or nil
	end)
	-- the prices are others now (ReagentCost.lua)
	function ns.Recommend(provider)
		local anew = page.professionInfo and Recommended(page, provider)
		if anew then Quietly(HeadOthers, page, provider) end
		return anew
	end
	function ns.KeepChosen() KeepChosen(page) end
	if ScrollUtil and ScrollUtil.AddInitializedFrameCallback and ScrollUtil.AddAcquiredFrameCallback then
		ScrollUtil.AddInitializedFrameCallback(list.ScrollBox, function(_, row, node) Row(row, node) end, numbers)
		-- a bare row has no initializer, so it tells only of being taken
		ScrollUtil.AddAcquiredFrameCallback(list.ScrollBox, function(_, row, node) RankRow(row, node) end, rankRows)
		function ns.PaintLevels() list.ScrollBox:ForEachFrame(function(row, node) Row(row, node) end) end
	end
	-- closed: opened again, even on the same profession, it starts anew
	hooksecurefunc(page, "Reset", function() lastProfession = nil end)

	-- the game's own menu, without its "Has skill up" (user, 2026-12-26)
	local C = C_TradeSkillUI
	dropdown.menuMixin = ns.MenuSkin()   -- before the menu: it is made with it
	if dropdown.SetupMenu and TRADESKILL_FILTER_HAS_SKILL_UP then
		dropdown:SetupMenu(function(owner, root)
			local but = setmetatable({}, { __index = function(_, key)
				local value = root[key]
				if type(value) ~= "function" then return value end
				return function(_, ...)
					if key == "CreateCheckbox" and (...) == TRADESKILL_FILTER_HAS_SKILL_UP then return end
					return value(root, ...)
				end
			end })
			Professions.SetupFilterMenu(owner, but)
		end)
		-- ticked before, it could not be unticked any more
		if C.GetOnlyShowSkillUpRecipes() then C.SetOnlyShowSkillUpRecipes(false) end
	end

	local WRAP = { orange = COLORS.orange, yellow = COLORS.yellow, green = COLORS.green, red = CreateColor(unpack(RA.STATUS_COLOR.skill)),
		grey = CreateColor(unpack(RA.HUE.grey)) }
	local TEXTS = { orange = L.FILTER_ORANGE, yellow = L.FILTER_YELLOW, green = L.FILTER_GREEN, red = L.COLOR_NAMES.red,
		grey = L.COLOR_NAMES.grey }
	local function IsTicked(name) return Ticked()[name] == true end
	local function Toggle(name)
		Ticked()[name] = not Ticked()[name] or nil
		Rebuild()
	end
	local function IsRange(i) return Ranges()[i] == true end
	local function ToggleRange(i)
		Ranges()[i] = not Ranges()[i] or nil
		Rebuild()
	end
	local function Ours(root)
		if C_TradeSkillUI.IsTradeSkillGuild() then return end
		-- each group in a submenu of its own, as the game's Slots (user, 2026-12-26)
		-- under the game's ticks, over its submenus
		local place = 1
		for _, element in root:EnumerateElementDescriptions() do
			if element:HasElements() then break end
			place = place + 1
		end
		-- no submenu's (user, 2026-12-28); Flat list the last of the ticks
		local line = page.professionInfo and SkillLine(page.professionInfo)
		local low, high = NextRange(line)
		if low then
			root:Insert(MenuUtil.CreateCheckbox(L.FILTER_NEXT:format(low, high), function() return RA.db.skillNext == true end, function()
				RA.db.skillNext = not RA.db.skillNext
				Rebuild()
			end), place)
			place = place + 1
		end
		local have = line and RA.Skills()[line]
		if have then
			root:Insert(MenuUtil.CreateCheckbox(L.FILTER_ENOUGH:format(have.rank), function() return RA.db.skillEnough == true end, function()
				RA.db.skillEnough = not RA.db.skillEnough
				Rebuild()
			end), place)
			place = place + 1
		end
		-- its book is the one before their names in the list
		root:Insert(MenuUtil.CreateCheckbox(("|T%s:13:13:0:0:64:64:5:59:5:59|t %s"):format(BOOK, L.FILTER_UNLEARNED),
			function() return RA.db.skillUnlearned == true end, function()
				RA.db.skillUnlearned = not RA.db.skillUnlearned
				Rebuild()
			end), place)
		place = place + 1
		-- no prices without Auctionator, so none to recommend
		if ns.ListPrice and ns.ListPrice() then
			root:Insert(MenuUtil.CreateCheckbox(L.RECOMMENDED, function() return not RA.db.hideRecommended end, function()
				RA.db.hideRecommended = not RA.db.hideRecommended or nil
				Rebuild()
			end), place)   -- as Flat list: no filter
			place = place + 1
		end
		root:Insert(MenuUtil.CreateCheckbox(L.FLAT_LIST, function() return RA.db.flatList == true end, function()
			RA.db.flatList = not RA.db.flatList or nil
			Rebuild()
		end), place)   -- how the list looks, no filter: the red cross leaves it
		local colors = MenuUtil.CreateButton(L.FILTER_COLOR)
		root:Insert(colors, place + 1)
		for _, name in ipairs(ORDER) do
			colors:CreateCheckbox(WRAP[name]:WrapTextInColorCode(TEXTS[name]), IsTicked, Toggle, name)
		end
		local skills = MenuUtil.CreateButton(L.FILTER_SKILL)
		root:Insert(skills, place + 2)
		for i = 1, math.ceil(TOP / STEP) do
			skills:CreateCheckbox((i - 1) * STEP + 1 .. "-" .. math.min(i * STEP, TOP), IsRange, ToggleRange, i)
		end
		-- what the list says at each recipe's right (ReagentCost.lua): no filter,
		-- so the red cross leaves it as it is
		if ns.ListPrice and ns.ListPrice() then
			local listed = root:CreateButton(L.FILTER_PRICE)
			for _, what in ipairs({ "cost", "vendor", "auction" }) do
				listed:CreateRadio(L.LIST_PRICES[what], function(key) return ns.ListPrice() == key end,
					function(key) ns.ListPrice(key) end, what)
			end
		end
		local sources = root:CreateButton(L.FILTER_SOURCE)
		for _, name in ipairs(FROM) do
			sources:CreateCheckbox(L.FILTER_FROM[name], function(key) return Sources()[key] == true end, function(key)
				Sources()[key] = not Sources()[key] or nil
				Rebuild()
			end, name)
		end
		local list, prof = Main()
		if list then
			local mains, ticks, lines = root:CreateButton(L.FILTER_MAIN[list.label]), MainTicks(prof), 0
			for _, m in ipairs(list) do
				-- one ticked stays, to untick it
				if ticks[m[1]] or MainUsed(m, prof) then
					lines = lines + 1
					mains:CreateCheckbox(MainName(m), function(key) return MainTicks(prof)[key] == true end, function(key)
						MainTicks(prof)[key] = not MainTicks(prof)[key] or nil
						Rebuild()
					end, m[1])
				end
			end
			if lines > 18 then mains:SetScrollMode(400) end   -- the herbs
		end
	end
	Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(owner, root)
		if owner ~= dropdown then return end
		Ours(root)
		ns.DressMenu(root)   -- in our look, as the map's
	end)

	-- the red cross on the Filter button: there with a colour, a skill, a source or a material ticked,
	-- or Next, Enough skill or Unlearned not, and it puts them back as they are at first: those three alone
	local function AsAtFirst() return not Any() and RA.db.skillEnough and RA.db.skillNext and RA.db.skillUnlearned end
	hooksecurefunc(dropdown, "ValidateResetState", function(self)
		if not AsAtFirst() then self.ResetButton:Show() end
	end)
	dropdown.ResetButton:HookScript("OnClick", function()
		if AsAtFirst() then return end
		RA.db.skillNext, RA.db.skillEnough, RA.db.skillUnlearned = true, true, true
		wipe(Ticked())
		wipe(Ranges())
		wipe(Sources())
		local list, prof = Main()
		if list then wipe(MainTicks(prof)) end
		Rebuild()
	end)
	dropdown:ValidateResetState()
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if type(RA.db.skillColors) ~= "table" then RA.db.skillColors = {} end
	if RA.db.skillNext == nil then RA.db.skillNext = true end   -- ticked at first (user, 2026-12-28); false: unticked
	if RA.db.skillEnough == nil then RA.db.skillEnough = true end   -- so is this one (user, 2026-12-29)
	-- and Unlearned (user, 2026-12-29); till then the red tick was it, now that is another thing
	if RA.db.skillUnlearned == nil then RA.db.skillUnlearned, RA.db.skillColors.red = true, nil end
	RA.db.skillMine = nil   -- "Up to mine", a tick no longer there
	if type(RA.db.skillRanges) ~= "table" then RA.db.skillRanges = {} end
	if type(RA.db.recipeFrom) ~= "table" then RA.db.recipeFrom = {} end
	if type(RA.db.recipeMain) ~= "table" then RA.db.recipeMain = {} end
	RA.db.recipeCloth = nil   -- the cloths alone, before the other professions had theirs
	-- the game loads its window when it is first opened; a client with the
	-- old window never does
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)
