-- Professions Assistant: the recipes you can buy, by zone and vendor, nearest
-- first. The data is our own copy of What's Training?'s database (by Sveng,
-- MIT; see Data/ and tools/import_whatstraining.lua). This file: your
-- professions and recipes, distances, the zone list, waypoints.
local ADDON, ns = ...
local RA = {}
ns.RA = RA

RA.TITLE = "Professions Assistant"   -- was Recipe Assistant (user, 2026-12-25): the code keeps its old names, and the saved tables
local L = ns.L

-- ------------------------------------------------------------ small helpers
local function SpellName(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(id)
		return info and info.name
	end
	return GetSpellInfo and (GetSpellInfo(id))
end
RA.SpellName = SpellName

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture and GetSpellTexture(id)
end

local function Known(spell)
	if C_SpellBook and C_SpellBook.IsSpellKnown and Enum and Enum.SpellBookSpellBank then
		return C_SpellBook.IsSpellKnown(spell, Enum.SpellBookSpellBank.Player)
	end
	if IsPlayerSpell then return IsPlayerSpell(spell) end
	return IsSpellKnown and IsSpellKnown(spell)
end
RA.Known = Known

local function Localized(t)
	if type(t) ~= "table" then return nil end
	return t[GetLocale()] or t.enUS
end

function RA.Label(key) return Localized(ns.Labels and ns.Labels[key]) or key end

-- Vendors there only for a feast: its name in brackets before theirs
-- (user, 2026-12-13: "[event] before the name"). Winter Veil's are the
-- Smokywood Pastures vendors Questie lists, there 15 December to 2 January.
local SEASONAL = {}
for _, id in ipairs({ 13418, 13420, 13429, 13430, 13431, 13432, 13433, 13434, 13435, 13436, 14961, 14962, 14963,
	14964, 15124, 15125, 15732, 216902 }) do
	SEASONAL[id] = "EVENT_WINTER_VEIL"
end

function RA.SourceName(src)
	local names = ns.Names and ns.Names[src.kind]
	local name = (names and names[src.id]) or src.name or "?"
	local event = src.kind == "npc" and SEASONAL[src.id]
	-- in blue, the name after it in the line's own colour (user, 2026-12-13)
	if event then name = "|cff59a8ff[" .. L[event] .. "]|r " .. name end
	return name
end

function RA.FactionName(id)
	local name = GetFactionInfoByID and GetFactionInfoByID(id)
	return name or Localized(ns.Factions and ns.Factions[id]) or ("#" .. id)
end

local function ZoneName(map)
	local info = map and C_Map.GetMapInfo(map)
	return info and info.name ~= "" and info.name or nil
end
RA.ZoneName = ZoneName

local function AreaName(area)
	local name = area and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
	return name and name ~= "" and name or nil
end

-- Metres, far off in km.
function RA.Distance(yards)
	if not yards then return nil end
	local m = yards * 0.9144
	if m >= 1000 then return ("%.1f km"):format(m / 1000) end
	return ("%d m"):format(m + 0.5)
end

-- ------------------------------------------------------------ professions
-- The skill window names a profession; a spell of it gives that name in your
-- language (as What's Training? finds them).
local nameSpells = {
	[129] = 3273,  -- First Aid
	[186] = 2575,  -- Mining
	[185] = 2550,  -- Cooking
	[393] = 8613,  -- Skinning
	[182] = 9134,  -- Herbalism
	[164] = 2018,  -- Blacksmithing
	[356] = 7620,  -- Fishing
	[171] = 2259,  -- Alchemy
	[165] = 2108,  -- Leatherworking
	[197] = 3908,  -- Tailoring
	[333] = 7411,  -- Enchanting
	[202] = 4036,  -- Engineering
}
RA.Professions = {}
for id in pairs(nameSpells) do RA.Professions[#RA.Professions + 1] = id end

local skills, scanned, muted = {}, false, false

function RA.ProfessionIcon(id)
	local spell = nameSpells[id]
	if not spell then return nil end
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spell) end
	return GetSpellTexture and GetSpellTexture(spell)
end

function RA.ProfessionName(id)
	return (skills[id] and skills[id].name) or SpellName(nameSpells[id]) or ("#" .. id)
end

-- Your professions by skill line, the ways this client has (user,
-- 2026-12-13: "you have no professions" with professions learned, since
-- Forever has no GetNumSkillLines / GetSkillLineInfo):
--  1. C_SkillInfo.GetSkillLineInfoByID (Forever's: rank, maxRank, modifier);
--  2. GetProfessions / GetProfessionInfo (their skill line ids);
--  3. C_TradeSkillUI.GetProfessionInfoBySkillLineID;
--  4. the old skill window list, by name (Era, TBC).
local function Entry(id, name, rank, modifier, maxRank)
	return { name = (name and name ~= "" and name) or SpellName(nameSpells[id]) or ("#" .. id),
		rank = (rank or 0) + (modifier or 0), maxRank = maxRank or 0 }
end

local function ModernSkills()
	local found, any = {}, false
	local byID = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
	if byID then
		for id in pairs(nameSpells) do
			local ok, info = pcall(byID, id)
			if ok and type(info) == "table" and (info.rank or 0) > 0 then
				found[id] = Entry(id, info.name or info.skillLineDisplayName, info.rank, info.modifier, info.maxRank)
				any = true
			end
		end
	end
	if not any and GetProfessions and GetProfessionInfo then
		for _, index in pairs({ GetProfessions() }) do
			local name, _, level, maxLevel, _, _, line, modifier = GetProfessionInfo(index)
			if line and nameSpells[line] and (level or 0) > 0 then
				found[line] = Entry(line, name, level, modifier, maxLevel)
				any = true
			end
		end
	end
	local trade = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
	if not any and trade then
		for id in pairs(nameSpells) do
			local ok, info = pcall(trade, id)
			if ok and type(info) == "table" and (info.skillLevel or 0) > 0 then
				found[id] = Entry(id, info.professionName, info.skillLevel, info.skillModifier, info.maxSkillLevel)
				any = true
			end
		end
	end
	return any and found or nil
end

-- The old way: opens the folded skill headers, reads, folds them back.
local function ScanSkills()
	local modern = ModernSkills()
	if modern then
		skills, scanned = modern, true
		return
	end
	if not (GetNumSkillLines and GetSkillLineInfo) then return end
	scanned = true
	local idByName = {}
	for id, spell in pairs(nameSpells) do
		local name = SpellName(spell)
		if name then idByName[name] = id end
	end
	local collapsed = {}
	for i = 1, GetNumSkillLines() do
		local name, isHeader, isExpanded = GetSkillLineInfo(i)
		if isHeader and not isExpanded then collapsed[name] = true end
	end
	muted = true
	if next(collapsed) and ExpandSkillHeader then ExpandSkillHeader(0) end
	local found, fold = {}, {}
	for i = 1, GetNumSkillLines() do
		local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
		if isHeader then
			if collapsed[name] then fold[#fold + 1] = i end
		elseif idByName[name] then
			found[idByName[name]] = { name = name, rank = (rank or 0) + (modifier or 0), maxRank = maxRank or 0 }
		end
	end
	if CollapseSkillHeader then
		for j = #fold, 1, -1 do CollapseSkillHeader(fold[j]) end
	end
	skills = found
	C_Timer.After(0, function() muted = false end)
end

-- Read again each time while none were found (at login the skills may not be
-- there yet); the new ways are cheap, so they are read every time.
function RA.Skills()
	local modern = ModernSkills()
	if modern then
		skills, scanned = modern, true
	elseif not scanned or not next(skills) then
		ScanSkills()
	end
	return skills
end

-- ------------------------------------------------------------ the data, indexed
local bySpell      -- spell -> { recipe = catalog entry, prof = skill line }
local vendorsOf    -- source index -> { spell, ... } (recipes it sells or, a trainer, teaches)
local extraSources = {}   -- "q<npc>" -> a vendor from Questie, as our sources

-- NPCs of one side that the data has no side of, so both got them (user,
-- 2026-12-28: Melanie Sable, of Farholde Keep, offered to the Horde). All who sell or
-- teach a recipe were compared with Questie's data that day; her own is by her quest
-- there, for the Alliance alone, and by the trainer guides.
do
	local SIDES = {
		[251973] = "Alliance",   -- Dominique Stefano
		[259287] = "Alliance",   -- Melanie Sable
		[270780] = "Horde",      -- Qujo
	}
	for _, src in pairs(ns.Sources or {}) do
		if src.kind == "npc" and not src.side then src.side = SIDES[src.id] end
	end
end

-- The catalog without what nobody sells in Forever (ns.NotSold), but for what you
-- saw at a vendor's (prices: RecipeAssistantPrices). Once, before it is read.
local notSold = {}   -- items that teach those left out
local function DropNotSold(prices)
	local gone = {}
	for _, spell in ipairs(ns.NotSold or {}) do gone[spell] = true end
	for _, list in pairs(ns.Catalog or {}) do
		for i = #list, 1, -1 do
			local r = list[i]
			if gone[r.spell] and not (r.teach and prices[r.teach]) then
				if r.teach then notSold[r.teach] = true end
				table.remove(list, i)
			end
		end
	end
end

-- QuestieDB's helpers (Reagents.lua), when it is installed
local function QDB()
	local q = ns.QDB
	return q and q.DB() and q or nil
end

-- Vendors Questie knows for recipes our data knows none for (user,
-- 2026-12-13: "Questie is kept up to date: take from it what we lack").
local function QuestieVendors()
	local q = QDB()
	if not q then return end
	local made = {}
	for spell, e in pairs(bySpell) do
		local facts = (ns.RecipeSources or {})[spell]
		local teach = e.recipe.teach
		if teach and not e.recipe.rank and not (facts and facts.vendors) then
			local npcs = q.Get("Item", "vendors", teach)
			for _, npc in ipairs(type(npcs) == "table" and npcs or {}) do
				local key = "q" .. npc
				if made[key] == nil then
					made[key] = false
					local name, spawns = q.Get("Npc", "name", npc), q.Get("Npc", "spawns", npc)
					local places = {}
					for area, pts in pairs(type(spawns) == "table" and spawns or {}) do
						local map = q.MapOf(area)
						if map and type(pts) == "table" then
							local pins = {}
							for _, pt in ipairs(pts) do
								if type(pt) == "table" and pt[1] and pt[1] >= 0 and #pins < 80 then
									pins[#pins + 1], pins[#pins + 2] = pt[1], pt[2]
								end
							end
							if pins[2] then places[#places + 1] = { area = area, map = map, pins = pins } end
						end
					end
					if name and places[1] then
						local f = q.Get("Npc", "friendlyToFaction", npc)
						local side = f == "A" and "Alliance" or f == "H" and "Horde" or nil
						extraSources[key] = { id = npc, kind = "npc", name = name, places = places, side = side }
						made[key] = true
					end
				end
				if made[key] then
					vendorsOf[key] = vendorsOf[key] or {}
					table.insert(vendorsOf[key], spell)
				end
			end
		end
	end
end

local function Index()
	if bySpell then return end
	bySpell, vendorsOf = {}, {}
	for prof, list in pairs(ns.Catalog or {}) do
		for _, recipe in ipairs(list) do bySpell[recipe.spell] = { recipe = recipe, prof = prof } end
	end
	for spell, facts in pairs(ns.RecipeSources or {}) do
		-- those who sell it, and the trainers who teach it (user, 2026-12-25:
		-- Silk Bandage, a trainer's, was nowhere in the lists)
		if bySpell[spell] then
			local seen = {}
			for _, from in ipairs({ facts.vendors or {}, facts.trainers or {} }) do
				for _, index in ipairs(from) do
					if not seen[index] then
						seen[index] = true
						local list = vendorsOf[index]
						if not list then list = {}; vendorsOf[index] = list end
						list[#list + 1] = spell
					end
				end
			end
		end
	end
	local ok, err = pcall(QuestieVendors)
	if not ok then geterrorhandler()(err) end
end

-- ------------------------------------------------------------ positions
-- World coordinates of a map point (yards), cached; and yours.
local worldCache = {}
local function World(map, x, y)
	local key = map * 1e8 + math.floor(x * 100) * 1e4 + math.floor(y * 100)
	local hit = worldCache[key]
	if hit == nil then
		hit = false
		if C_Map.GetWorldPosFromMapPos and CreateVector2D then
			local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
			if ok and inst and pos then
				local wx, wy = pos.x, pos.y
				if pos.GetXY then wx, wy = pos:GetXY() end
				hit = { inst, wx, wy }
			end
		end
		worldCache[key] = hit
	end
	if hit then return hit[1], hit[2], hit[3] end
end

-- UnitPosition gives (y, x) in the order the map's world positions give (x, y).
function RA.PlayerWorld()
	if not UnitPosition then return end
	local a, b, _, inst = UnitPosition("player")
	if a then return inst, a, b end
end

-- A place's spawn nearest to you: x, y (0-100) and yards (nil: another
-- continent, or you are in an instance).
local function NearestPin(place, pInst, pa, pb)
	local pins = place.pins
	if not (place.map and type(pins) == "table" and pins[2]) then return end
	local bx, by, best = pins[1], pins[2], nil
	if pInst then
		for i = 1, #pins - 1, 2 do
			local inst, wa, wb = World(place.map, pins[i], pins[i + 1])
			if inst == pInst then
				local d = math.sqrt((wa - pa) ^ 2 + (wb - pb) ^ 2)
				if not best or d < best then bx, by, best = pins[i], pins[i + 1], d end
			end
		end
	end
	return bx, by, best
end

-- The zone (uiMap of type Zone) a map is in: a city's or a cave's parent zone.
local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
local function ZoneOf(map)
	local seen = 0
	while map and seen < 6 do
		local info = C_Map.GetMapInfo(map)
		if not info then return map end
		if info.mapType <= ZONE or not info.parentMapID or info.parentMapID == 0 then return map end
		map, seen = info.parentMapID, seen + 1
	end
	return map
end

-- The continent a map is on, by name ("Kalimdor"): the distance column's
-- word for a zone too far to measure (user, 2026-12-13: blank distances
-- for Kalimdor, seen from Undercity).
local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
local continentCache = {}
local function ContinentName(map)
	local hit = continentCache[map]
	if hit ~= nil then return hit or nil end
	local m, seen = map, 0
	hit = false
	while m and seen < 8 do
		local info = C_Map.GetMapInfo(m)
		if not info then break end
		if info.mapType == CONTINENT then hit = info.name or false break end
		m, seen = info.parentMapID, seen + 1
	end
	continentCache[map] = hit
	return hit or nil
end
RA.ContinentName = ContinentName

-- The dungeons and raids, by QuestieDB's area: the continent they are on
-- (1414 Kalimdor, 1415 the Eastern Kingdoms), for mobs with no place on a
-- map (user, 2026-12-13: "Blackfathom Deeps in Kalimdor too").
local DUNGEON_CONTINENT = {
	-- Kalimdor
	[2437] = 1414, [718] = 1414, [719] = 1414, [491] = 1414, [722] = 1414, [1176] = 1414,
	[2100] = 1414, [2557] = 1414, [2159] = 1414, [3429] = 1414, [3428] = 1414,
	-- the Eastern Kingdoms
	[1581] = 1415, [209] = 1415, [717] = 1415, [721] = 1415, [796] = 1415, [1337] = 1415,
	[1477] = 1415, [1584] = 1415, [1583] = 1415, [2057] = 1415, [2017] = 1415, [1977] = 1415,
	[2717] = 1415, [2677] = 1415, [3456] = 1415,
}

-- An area with no map of its own (Forever's "Excavation Site: Wetlands"):
-- the zone whose name is in its name, the longest such (user, 2026-12-13:
-- "Wetlands, so Eastern Kingdoms"). Its map, or nil.
local zonesByName
local function ZoneInName(name)
	if type(name) ~= "string" then return nil end
	if not zonesByName then
		zonesByName = {}
		local ok, kids = pcall(C_Map.GetMapChildrenInfo, 946, ZONE, true)
		if not (ok and type(kids) == "table" and kids[1]) then
			ok, kids = pcall(C_Map.GetMapChildrenInfo, 947, ZONE, true)
		end
		for _, k in ipairs(ok and type(kids) == "table" and kids or {}) do
			if k.name and k.name ~= "" then zonesByName[#zonesByName + 1] = { k.name, k.mapID } end
		end
	end
	local best
	for _, z in ipairs(zonesByName) do
		if name:find(z[1], 1, true) and (not best or #z[1] > #best[1]) then best = z end
	end
	return best and best[2] or nil
end

-- A zone's levels: min, max (the game's, where it knows them; else
-- Data/ZoneLevels.lua). nil for a city.
function RA.ZoneLevels(map)
	if C_Map.GetMapLevels then
		local ok, low, high = pcall(C_Map.GetMapLevels, map)
		if ok and low and high and low > 0 and high > 0 then return low, high end
	end
	local t = ns.ZoneLevels and ns.ZoneLevels[map]
	if t then return t[1], t[2] end
end

function RA.PlayerZone()
	local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	return map and ZoneOf(map)
end

-- ------------------------------------------------------------ a recipe for you
-- status: "known", "now" (learn it now), "skill" (needs more skill), "level",
-- "rep" (reputation), "other" (not one of your professions).
local STANDING_OK = 8

local function Reputation(recipe)
	local rep = recipe.reputation
	if not rep then return true end
	local first
	for _, pair in ipairs(rep) do
		local id, need = pair[1], pair[2]
		local name, _, standing = nil, nil, nil
		if GetFactionInfoByID then name, _, standing = GetFactionInfoByID(id) end
		if standing then
			if standing >= need then return true, id, need end
			first = first or { id, need }
		end
	end
	if not first then first = rep[1] end
	return false, first[1], first[2]
end

local function RecipeStatus(recipe, prof, skillsNow, knownRank)
	if Known(recipe.spell) or (recipe.rank and knownRank and recipe.skill <= knownRank) then return "known" end
	local skill = skillsNow[prof]
	if not skill then return "other" end
	if recipe.skill and recipe.skill > skill.rank then return "skill" end
	if recipe.level and recipe.level > (UnitLevel("player") or 0) then return "level" end
	if not Reputation(recipe) then return "rep" end
	return "now"
end

-- Taught by a trainer, sold by none.
local function TrainerOnly(recipe)
	local facts = (ns.RecipeSources or {})[recipe.spell]
	return facts and facts.trainers and not facts.vendors and true or false
end

-- A trainer's recipe of a specialization (Weaponsmith, Gnomish Engineer...)
-- you don't have: he won't teach it to you.
local function OtherSpec(recipe)
	return recipe.spec and TrainerOnly(recipe) and not Known(recipe.spec) or false
end

-- A higher rank (Expert...) takes the lower ones from the spellbook: what a
-- known rank covers.
local function KnownRanks(skillsNow)
	local ranks = {}
	for prof in pairs(skillsNow) do
		local best = 0
		for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
			if recipe.rank and recipe.skill > best and Known(recipe.spell) then best = recipe.skill end
		end
		ranks[prof] = best
	end
	return ranks
end

function RA.RecipeDetails(spell)
	Index()
	local e = bySpell[spell]
	if not e then return end
	local ok, id, need = Reputation(e.recipe)
	return e.recipe, e.prof, (not ok) and id or nil, need
end

-- Where a recipe comes from, for the profession window's filter: { trainer = true,
-- quest, drop, vendor }, those for your side. A drop is whatever else holds it too:
-- a chest, a catch, a pocket. Empty: one you have from the start, or not known.
local origins = {}
function RA.RecipeOrigins(spell)
	if origins[spell] then return origins[spell] end
	Index()
	local e, out = bySpell[spell], {}
	local facts, faction = (ns.RecipeSources or {})[spell] or {}, UnitFactionGroup("player")
	local function Mine(list)
		if not list then return true end
		for _, index in ipairs(list) do
			local src = (ns.Sources or {})[index]
			if src and (src.side == nil or src.side == faction) then return true end
		end
		return false
	end
	local function MyQuest()
		if not facts.quests then return true end
		for _, quest in ipairs(facts.quests) do
			for _, alt in ipairs(quest.alternatives or {}) do
				if not alt.sides then return true end
				for _, side in ipairs(alt.sides) do if side == faction then return true end end
			end
		end
		return false
	end
	for _, kind in ipairs(e and e.recipe.source or {}) do
		if kind == "trainer" then out.trainer = Mine(facts.trainers) or nil
		elseif kind == "vendor" then out.vendor = Mine(facts.vendors) or nil
		elseif kind == "quest" then out.quest = MyQuest() or nil
		elseif kind ~= "crafted" then out.drop = true end
	end
	for index in pairs(extraSources) do   -- Questie's vendors
		for _, sold in ipairs(not out.vendor and vendorsOf[index] or {}) do
			if sold == spell and (extraSources[index].side or faction) == faction then out.vendor = true end
		end
	end
	if faction then origins[spell] = out end
	return out
end

-- What of a profession you don't know yet, the lowest skill first, for the
-- profession window's list (SkillFilter.lua): { spell, skill, status }. Second
-- value: the skill you can reach now, with one rank more once it is reached.
function RA.FutureRecipes(prof)
	local skillsNow, list = RA.Skills(), {}
	local skill = skillsNow[prof]
	if not skill then return list, 0 end
	local faction = UnitFactionGroup("player")
	for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
		-- a rank (Expert...) is no recipe; one from nowhere can't be learned
		if recipe.source and not recipe.rank and not (recipe.faction and recipe.faction ~= faction)
			and not OtherSpec(recipe) then
			local status = RecipeStatus(recipe, prof, skillsNow)
			if status ~= "known" then
				list[#list + 1] = { spell = recipe.spell, skill = recipe.skill or 0, status = status, item = recipe.creates }
			end
		end
	end
	table.sort(list, function(a, b)
		if a.skill ~= b.skill then return a.skill < b.skill end
		return a.spell < b.spell
	end)
	local reach = skill.maxRank > 0 and skill.maxRank or math.huge
	if skill.rank >= reach then reach = reach + 75 end
	return list, reach
end

-- ------------------------------------------------------------ the zone list
-- opts: all (every profession), hideKnown, search (lowercase text), prof
-- (one profession only), on (fn(prof): that one or not), from ("vendors" or
-- "trainers": only what those have).
-- Zones: { map, name, here, yards, vendors = { { name, area, map, x, y,
-- yards, recipes = { { spell, recipe, prof, name, status } } } }, count }.
function RA.BuildZones(opts)
	Index()
	opts = opts or {}
	local skillsNow = RA.Skills()
	local knownRank = KnownRanks(skillsNow)
	local faction = UnitFactionGroup("player")
	local pInst, pa, pb = RA.PlayerWorld()
	local here = RA.PlayerZone()
	local zones, byMap = {}, {}
	local search = opts.search and opts.search ~= "" and opts.search or nil
	local sources = ns.Sources or {}
	-- A recipe as the lists show it, or false: worked out once, however many
	-- have it (a trainer's recipe has some twenty trainers).
	local function ListEntry(spell)
		local e = bySpell[spell]
		local recipe = e.recipe
		if recipe.rank then return false end   -- a rank (Expert...) is no recipe: RA.NextRank
		if opts.prof and e.prof ~= opts.prof or opts.on and not opts.on(e.prof) then return false end
		if recipe.faction and recipe.faction ~= faction then return false end
		local status = RecipeStatus(recipe, e.prof, skillsNow, knownRank[e.prof])
		if status == "other" and not opts.all or status == "known" and opts.hideKnown then return false end
		if OtherSpec(recipe) then return false end
		local name = SpellName(spell) or ("#" .. spell)
		if search and not name:lower():find(search, 1, true)
			and not RA.ProfessionName(e.prof):lower():find(search, 1, true) then return false end
		return { spell = spell, recipe = recipe, prof = e.prof, name = name, status = status }
	end
	-- Sold (or taught) there: one of Questie's is a vendor.
	local function Gives(spell, index)
		if not opts.from then return true end
		if type(index) == "string" then return opts.from == "vendors" end
		for _, i in ipairs(((ns.RecipeSources or {})[spell] or {})[opts.from] or {}) do
			if i == index then return true end
		end
		return false
	end
	local entries = {}
	local stands = {}   -- an NPC on a map -> its vendor
	for index, spells in pairs(vendorsOf) do
		local src = sources[index] or extraSources[index]
		if src and (src.side == nil or src.side == faction) then
			local recipes = {}
			for _, spell in ipairs(spells) do
				local entry = entries[spell]
				if entry == nil then
					entry = ListEntry(spell)
					entries[spell] = entry
				end
				if entry and Gives(spell, index) then recipes[#recipes + 1] = entry end
			end
			if #recipes > 0 then
				local name = RA.SourceName(src)
				for _, place in ipairs(src.places or {}) do
					local x, y, yards = NearestPin(place, pInst, pa, pb)
					if x then
						local zmap = ZoneOf(place.map)
						local zone = byMap[zmap]
						if not zone then
							zone = { map = zmap, name = ZoneName(zmap) or ("#" .. zmap), here = zmap == here,
								continent = ContinentName(zmap), vendors = {}, count = 0 }
							zone.minLevel, zone.maxLevel = RA.ZoneLevels(zmap)
							byMap[zmap] = zone
							zones[#zones + 1] = zone
						end
						-- one NPC, some of its recipes ours, some Questie's: one
						-- vendor (user, 2026-12-28: Lilly stood there twice)
						local key = src.kind == "npc" and src.id and src.id .. ":" .. place.map
						local v = key and stands[key]
						if v and v.index ~= index then
							local all, have = {}, {}   -- a new list: an NPC's places share theirs
							for _, list in ipairs({ v.recipes, recipes }) do
								for _, r in ipairs(list) do
									if not have[r.spell] then
										have[r.spell] = true
										all[#all + 1] = r
									end
								end
							end
							zone.count = zone.count + #all - #v.recipes
							v.recipes = all
						else
							v = { name = name, area = AreaName(place.area), map = place.map,
								x = x, y = y, yards = yards, recipes = recipes, index = index, seller = src.id }
							zone.vendors[#zone.vendors + 1] = v
							zone.count = zone.count + #recipes
							if key then stands[key] = v end
						end
						if yards and (not zone.yards or yards < zone.yards) then zone.yards = yards end
					end
				end
			end
		end
	end
	local order = { now = 1, rep = 2, level = 3, skill = 4, other = 5, known = 6 }
	for _, zone in ipairs(zones) do
		-- each recipe once, however many of the zone's vendors sell it
		local seen = {}
		zone.now, zone.later, zone.known = 0, 0, 0
		for _, v in ipairs(zone.vendors) do
			for _, r in ipairs(v.recipes) do
				if not seen[r.spell] then
					seen[r.spell] = true
					if r.status == "now" then zone.now = zone.now + 1
					elseif r.status == "known" then zone.known = zone.known + 1
					else zone.later = zone.later + 1 end
				end
			end
		end
		table.sort(zone.vendors, function(a, b)
			if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
			if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
			return a.name < b.name
		end)
		for _, v in ipairs(zone.vendors) do
			table.sort(v.recipes, function(a, b)
				if order[a.status] ~= order[b.status] then return order[a.status] < order[b.status] end
				local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
				if sa ~= sb then return sa < sb end
				return a.name < b.name
			end)
		end
	end
	table.sort(zones, function(a, b)
		if a.here ~= b.here then return a.here end
		if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
		if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
		return a.name < b.name
	end)
	return zones
end

-- The status as a line, and its colour.
function RA.Status(recipe, prof) return RecipeStatus(recipe, prof, RA.Skills()) end
RA.STATUS_COLOR = {
	-- not to learn yet, for whatever reason: red, as the game's own tooltip
	-- shows it (user, 2026-12-13); one of a profession you don't have too
	-- (user, 2026-12-28)
	now = { 0.25, 1, 0.25 }, skill = { 1, 0.25, 0.25 }, level = { 1, 0.25, 0.25 },
	rep = { 1, 0.25, 0.25 }, other = { 1, 0.25, 0.25 }, known = { 0.5, 0.5, 0.5 },
}
-- How hard a recipe is at your skill, in the game's colours (user, 2026-12-28):
-- red above it, orange, yellow, green, grey. By the game's own numbers
-- (ns.RecipeRanks); white where it has none.
local function Hue(color, r, g, b)
	if color and color.GetRGB then return { color:GetRGB() } end
	return { r, g, b }
end
local HUE = { orange = Hue(DIFFICULT_DIFFICULTY_COLOR, 1, 0.5, 0.25), yellow = Hue(FAIR_DIFFICULTY_COLOR, 1, 1, 0),
	green = Hue(EASY_DIFFICULTY_COLOR, 0.25, 0.75, 0.25), grey = Hue(TRIVIAL_DIFFICULTY_COLOR, 0.5, 0.5, 0.5), white = { 1, 1, 1 } }
local turns   -- by spell: { yellow at, grey at }
function RA.SkillColor(spell, recipe, prof)
	if not turns then
		turns = {}
		for id, yellow, grey in (ns.RecipeRanks or ""):gmatch("(%d+)=(%d+)%-(%d+)") do
			turns[tonumber(id)] = { tonumber(yellow), tonumber(grey) }
		end
	end
	local have, at = RA.Skills()[prof], turns[spell]
	if not have or recipe.skill and recipe.skill > have.rank then return RA.STATUS_COLOR.skill end
	if not at then return HUE.white end
	return (have.rank >= at[2] and HUE.grey) or (have.rank >= (at[1] + at[2]) / 2 and HUE.green)
		or (have.rank >= at[1] and HUE.yellow) or HUE.orange
end
-- Its name: that colour too, as in the profession window. Red only for want of skill;
-- a reputation you lack is in its tooltip (user, 2026-12-29: all in these lists are
-- still to learn, and stood there red one after another).
function RA.RecipeColor(r) return RA.SkillColor(r.spell, r.recipe, r.prof) end
-- That colour by its name in HUE, "red" for what needs more skill; "white": the game's
-- numbers for it are not known.
RA.HUE = HUE
function RA.RecipeHue(r)
	local c = RA.RecipeColor(r)
	for name, hue in pairs(HUE) do if hue == c then return name end end
	return "red"
end
-- A character's level it asks for: red above yours, else as a quest's.
function RA.LevelColor(level)
	local over = level - (UnitLevel("player") or 0)
	if over > 0 then return RA.STATUS_COLOR.level end
	local range = C_QuestLog and C_QuestLog.GetTrivialRange and C_QuestLog.GetTrivialRange()
		or GetQuestGreenRange and GetQuestGreenRange() or 10
	return over >= -2 and HUE.yellow or -over <= range and HUE.green or HUE.grey
end
-- A level of a profession as text: red while yours is lower, or you don't have
-- the profession (user, 2026-12-28); reached: as the text around it.
function RA.LevelText(prof, level, text)
	local have = RA.Skills()[prof]
	text = tostring(text or level)
	return have and have.rank >= level and text or "|cffff4040" .. text .. "|r"
end
function RA.StatusText(r)
	local s = r.status
	if s == "now" then return L.STATUS_NOW end
	if s == "known" then return L.STATUS_KNOWN end
	if s == "other" then return L.STATUS_OTHER end
	if s == "skill" then
		local skill = RA.Skills()[r.prof]
		return L.STATUS_SKILL:format(RA.ProfessionName(r.prof), r.recipe.skill or 0, skill and skill.rank or 0)
	end
	if s == "level" then return L.STATUS_LEVEL:format(r.recipe.level or 0) end
	if s == "rep" then
		local _, id, need = Reputation(r.recipe)
		local standing = _G["FACTION_STANDING_LABEL" .. tostring(need)] or tostring(need)
		return L.STATUS_REP:format(standing, RA.FactionName(id))
	end
end

function RA.RecipeIcon(r)
	local creates = r.recipe.creates
	return (creates and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(creates))
		or SpellIcon(r.spell) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- ------------------------------------------------------------ waypoints
-- The game's own map pin (other addons' arrows follow it: Quest Assistant's,
-- TomTom's "/way" too if installed) and the map opened on that zone.
-- dots: the map shows the places as dots, this one of them (ReagentMap.lua).
function RA.Waypoint(map, x, y, title, dots)
	local set = false
	if C_Map.SetUserWaypoint and UiMapPoint then
		local can = not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(map)
		if can then
			set = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
			if set and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
				pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
			end
		end
	end
	local tomtom = _G.TomTom
	if tomtom and tomtom.AddWaypoint then
		pcall(tomtom.AddWaypoint, tomtom, map, x / 100, y / 100, { title = title, from = RA.TITLE })
		set = true
	end
	print(("|cffffd100%s|r: %s — %s %.1f, %.1f%s"):format(RA.TITLE, title or "", ZoneName(map) or "", x, y,
		set and "" or (" " .. L.NO_PIN)))
	if WorldMapFrame then
		if not WorldMapFrame:IsShown() and ToggleWorldMap then pcall(ToggleWorldMap) end
		if WorldMapFrame:IsShown() then pcall(WorldMapFrame.SetMapID, WorldMapFrame, map) end
	end
	if ns.ReagentMap then ns.ReagentMap.Target(map, x, y, set, dots) end
end

-- ------------------------------------------------------------ by recipe
-- The zones' recipes, each once (user, 2026-12-13: "every recipe, from the
-- lowest skill to the highest; a click: where to learn it"):
-- { { spell, recipe, prof, name, status, count (vendors), yards (nearest),
--     continent (of the nearest, when too far to measure),
--     zones = { { zone, vendors = { vendor, ... } } } } },
-- by skill, then name; a recipe's zones and vendors nearest first.
local function Nearer(a, b)
	local da, db = a.yards or math.huge, b.yards or math.huge
	if da ~= db then return da < db end
	return (a.name or "") < (b.name or "")
end

function RA.RecipesFrom(zones)
	local by, out = {}, {}
	for _, zone in ipairs(zones) do
		for _, v in ipairs(zone.vendors) do
			for _, r in ipairs(v.recipes) do
				local rec = by[r.spell]
				if not rec then
					rec = { spell = r.spell, recipe = r.recipe, prof = r.prof, name = r.name, status = r.status,
						zones = {}, byZone = {} }
					by[r.spell] = rec
					out[#out + 1] = rec
				end
				local z = rec.byZone[zone.map]
				if not z then
					z = { zone = zone, name = zone.name, vendors = {} }
					rec.byZone[zone.map] = z
					rec.zones[#rec.zones + 1] = z
				end
				z.vendors[#z.vendors + 1] = v
				if v.yards and (not z.yards or v.yards < z.yards) then z.yards = v.yards end
				if v.yards and (not rec.yards or v.yards < rec.yards) then rec.yards = v.yards end
			end
		end
	end
	for _, rec in ipairs(out) do
		table.sort(rec.zones, Nearer)
		for _, z in ipairs(rec.zones) do table.sort(z.vendors, Nearer) end
		rec.byZone = nil
		if not rec.yards and rec.zones[1] then rec.continent = rec.zones[1].zone.continent end
	end
	table.sort(out, function(a, b)
		local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
		if sa ~= sb then return sa < sb end
		return a.name < b.name
	end)
	return out
end

-- An item's mobs: forever-db's drops of WoW Forever (Data/Drops.lua) first,
-- QuestieDB's where it has none (user, 2026-12-13)
local function DropMobs(q, item)
	local R = ns.Reagents
	local npcs = R and R.DropNpcs and R.DropNpcs(item)
	if npcs and #npcs > 0 then return npcs end
	return q and q.Get("Item", "npcDrops", item)
end

-- ------------------------------------------------------------ drops (Questie)
-- The profession's recipes that drop, as Questie knows them: { spell, recipe,
-- prof, name, status, mobs (how many kinds drop it) }, by skill; nil
-- without Questie.
function RA.DropRecipes(opts)
	Index()
	local q = QDB()
	if not (q and opts.prof) then return nil end
	local skillsNow = RA.Skills()
	local knownRank = KnownRanks(skillsNow)
	local faction = UnitFactionGroup("player")
	local search = opts.search and opts.search ~= "" and opts.search or nil
	local out = {}
	for _, recipe in ipairs((ns.Catalog or {})[opts.prof] or {}) do
		if recipe.teach and not recipe.rank and (not recipe.faction or recipe.faction == faction) then
			local npcs = DropMobs(q, recipe.teach)
			if type(npcs) == "table" and #npcs > 0 then
				local status = RecipeStatus(recipe, opts.prof, skillsNow, knownRank[opts.prof])
				local name = SpellName(recipe.spell) or ("#" .. recipe.spell)
				local show = not (opts.hideKnown and status == "known")
					and (not search or name:lower():find(search, 1, true) ~= nil)
				if show then
					out[#out + 1] = { spell = recipe.spell, recipe = recipe, prof = opts.prof, name = name,
						status = status, mobs = #npcs }
				end
			end
		end
	end
	table.sort(out, function(a, b)
		local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
		if sa ~= sb then return sa < sb end
		return a.name < b.name
	end)
	return out
end

-- Where an item drops: { { map, name, here, continent, minLevel, maxLevel,
-- yards, mobs = { { npc, name, lo, hi, rank, rate, map, x, y, yards } } } },
-- your zone first, then the nearest; every mob (user, 2026-12-13). In a dungeon
-- (entrance, on the zone and its mobs) the place is the way in nearest to you
-- (user, 2026-12-28: "where is Where, and the distance?").
function RA.DropPlaces(item)
	local q = QDB()
	local npcs = DropMobs(q, item)
	if type(npcs) ~= "table" then return {} end
	local list = {}
	-- never one friendly to your side: not a mob you can kill (user,
	-- 2026-12-13: a Greater Silithid Flayer, friendly, nowhere, as "?")
	local f = UnitFactionGroup("player")
	local mine = f == "Horde" and "H" or f == "Alliance" and "A" or nil
	for _, npc in ipairs(npcs) do
		local friend = mine and q.Get("Npc", "friendlyToFaction", npc)
		if not (type(friend) == "string" and friend:find(mine, 1, true)) then
			local lo = q.Get("Npc", "minLevel", npc) or 0
			list[#list + 1] = { npc = npc, lo = lo, hi = q.Get("Npc", "maxLevel", npc) or lo }
		end
	end
	local pInst, pa, pb = RA.PlayerWorld()
	local here = RA.PlayerZone()
	local byZone, zones = {}, {}
	local function ZoneFor(key, map, name)
		local zone = byZone[key]
		if not zone then
			zone = { map = map, name = name or "?", here = map ~= nil and map == here,
				continent = map and ContinentName(map), mobs = {} }
			if map then zone.minLevel, zone.maxLevel = RA.ZoneLevels(map) end
			byZone[key] = zone
			zones[#zones + 1] = zone
		end
		return zone
	end
	for _, m in ipairs(list) do
		local name = q.Get("Npc", "name", m.npc) or ("#" .. m.npc)
		local rank = q.Get("Npc", "rank", m.npc)
		local rate = q.Rate(item, m.npc)
		local byMap = {}
		for _, pt in ipairs(q.Spawns("Npc", m.npc) or {}) do
			local z = ZoneOf(pt[1])
			byMap[z] = byMap[z] or {}
			table.insert(byMap[z], pt)
		end
		local any = false
		for zmap, pts in pairs(byMap) do
			any = true
			local best = q.Nearest(pts, pInst, pa, pb) or {}
			local zone = ZoneFor(zmap, zmap, ZoneName(zmap))
			zone.mobs[#zone.mobs + 1] = { npc = m.npc, name = name, lo = m.lo, hi = m.hi, rank = rank, rate = rate,
				map = best[1], x = best[2], y = best[3], yards = best[4], spawns = pts }
			if best[4] and (not zone.yards or best[4] < zone.yards) then zone.yards = best[4] end
		end
		if not any then
			-- an instance's mob: its area's name, no place on a map; one with
			-- neither a place nor an area is nowhere to be found: left out
			local area = q.Get("Npc", "zoneID", m.npc)
			local areaName = AreaName(area)
			if areaName then
				local zone = ZoneFor("a" .. tostring(area), nil, areaName)
				local door = q.Nearest(q.Doors(area), pInst, pa, pb) or {}
				local inside = DUNGEON_CONTINENT[area] or door[1] or ZoneInName(areaName)
				if inside and not zone.continent then zone.continent = ContinentName(inside) end
				zone.entrance, zone.yards = door[1] ~= nil, door[4]
				zone.mobs[#zone.mobs + 1] = { npc = m.npc, name = name, lo = m.lo, hi = m.hi, rank = rank, rate = rate,
					map = door[1], x = door[2], y = door[3], yards = door[4], entrance = zone.entrance }
			end
		end
	end
	for _, zone in ipairs(zones) do table.sort(zone.mobs, Nearer) end
	table.sort(zones, function(a, b)
		if a.here ~= b.here then return a.here end
		return Nearer(a, b)
	end)
	return zones
end

-- ------------------------------------------------------------ ranks
-- A profession's ranks raise its cap: Journeyman 150, Expert 225, Artisan 300
-- (user, 2026-12-13: "a skill, not a recipe; useful, show it apart").
local CAP = { Journeyman = 150, Expert = 225, Artisan = 300 }

local function Zoned(where)
	if where then
		where.zone = ZoneName(ZoneOf(where.map))
		where.continent = ContinentName(where.map)
	end
	return where
end

-- The nearest place of any of these sources (your faction's):
-- { name, area, zone, map, x, y, yards, continent }, or nil.
local function NearestSource(list)
	if type(list) ~= "table" then return nil end
	local faction = UnitFactionGroup("player")
	local pInst, pa, pb = RA.PlayerWorld()
	local best
	for _, index in ipairs(list) do
		local src = (ns.Sources or {})[index] or extraSources[index]
		if src and (src.side == nil or src.side == faction) then
			for _, place in ipairs(src.places or {}) do
				local x, y, yards = NearestPin(place, pInst, pa, pb)
				if x and (not best or (yards and (not best.yards or yards < best.yards))) then
					best = { name = RA.SourceName(src), area = AreaName(place.area), map = place.map,
						x = x, y = y, yards = yards, seller = src.id }
				end
			end
		end
	end
	return Zoned(best)
end

-- The nearest first, then the ones too far to measure, by continent and zone.
local function PlaceOrder(a, b)
	if a.yards ~= b.yards then return a.yards ~= nil and (b.yards == nil or a.yards < b.yards) end
	for _, key in ipairs({ "continent", "zone", "name" }) do
		local one, two = a[key] or "", b[key] or ""
		if one ~= two then return one < two end
	end
	return false
end

-- The way in to a dungeon, by its area, for a trainer inside (user, 2026-12-28: a
-- click on Annora showed nothing on the map). Uldaman's back door, in the east of
-- the Badlands: she is much nearer to it than to the front one (44.6, 12.1).
local ENTRANCE = { [1337] = { map = 1418, pins = { 65.2, 43.5 } } }

-- The first of these sources (your faction's) that has no coordinates, being in
-- a dungeon: its name, the dungeon's (user, 2026-12-28: Annora in Uldaman, the row
-- was empty) and, where known, the way in: { name, zone, entrance = true, map, x, y,
-- yards, continent }, or nil.
local function Unplaced(list)
	for _, index in ipairs(type(list) == "table" and list or {}) do
		local src = (ns.Sources or {})[index]
		local place = src and (src.side == nil or src.side == UnitFactionGroup("player")) and (src.places or {})[1]
		if place and not place.map then
			local where, door = { name = RA.SourceName(src), zone = AreaName(place.area) }, ENTRANCE[place.area]
			if door then
				where.entrance, where.map, where.continent = true, door.map, ContinentName(door.map)
				where.x, where.y, where.yards = NearestPin(door, RA.PlayerWorld())
			end
			return where
		end
	end
end

-- Every one of these sources (your faction's), each at its nearest place.
local function AllSources(list)
	local out = {}
	for _, index in ipairs(type(list) == "table" and list or {}) do
		out[#out + 1] = NearestSource({ index }) or Unplaced({ index })
	end
	table.sort(out, PlaceOrder)
	return out
end

-- How far each trainer of a profession goes: { [source index] = the highest
-- cap it gives }. One that goes past a rank won't take you on for it (user,
-- 2026-12-13: Doctor Herbert Halsey, Artisan Alchemist, turns a Journeyman
-- away to Felben or Marsh), so a rank goes to the trainers that stop at it.
local trainerTops = {}
local function TrainerTops(prof)
	local tops = trainerTops[prof]
	if tops then return tops end
	tops = {}
	for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
		local cap = recipe.rank and CAP[recipe.rank]
		local facts = cap and (ns.RecipeSources or {})[recipe.spell]
		for _, index in ipairs(facts and facts.trainers or {}) do
			if cap > (tops[index] or 0) then tops[index] = cap end
		end
	end
	trainerTops[prof] = tops
	return tops
end

-- The nearest trainer for a rank, one whose top it is, else any; and the list
-- that one is from.
local function RankTrainer(prof, cap, list)
	local tops, own = TrainerTops(prof), {}
	for _, index in ipairs(list) do
		if tops[index] == cap then own[#own + 1] = index end
	end
	local where = NearestSource(own)
	if where then return where, own end
	return NearestSource(list), list
end

-- The next rank of one of your professions: { recipe, name, cap, capped (your
-- skill is at its cap now), ready (skill and level enough), kind ("vendor",
-- "trainer", "quest"), quest (its name), where (NearestSource) }, or nil.
-- Every rank still ahead (user, 2026-12-13: "all of them, to the last"),
-- from the next one up: { recipe, cap, name, capped, ready, kind, quest, where }.
-- capped and ready belong to the next one; the later ones are never ready.
-- list: who gives it, for RA.RankSources (not a quest's).
function RA.Ranks(prof)
	local skill = RA.Skills()[prof]
	if not skill then return {} end
	local faction = UnitFactionGroup("player")
	local byCap, out = {}, {}
	for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
		local cap = recipe.rank and CAP[recipe.rank]
		if cap and cap > (skill.maxRank or 0) and not byCap[cap]
			and (not recipe.faction or recipe.faction == faction) then
			byCap[cap] = { recipe = recipe, cap = cap, prof = prof }
			out[#out + 1] = byCap[cap]
		end
	end
	table.sort(out, function(x, y) return x.cap < y.cap end)
	for i, best in ipairs(out) do
		local recipe = best.recipe
		best.name = RA.Label(recipe.rank)
		best.capped = i == 1 and (skill.maxRank or 0) > 0 and skill.rank >= skill.maxRank
		best.ready = i == 1 and skill.rank >= (recipe.skill or 0) and (UnitLevel("player") or 0) >= (recipe.level or 0)
		local facts = (ns.RecipeSources or {})[recipe.spell] or {}
		if facts.vendors then
			best.kind, best.where, best.list = "vendor", NearestSource(facts.vendors), facts.vendors
		elseif facts.trainers then
			best.kind = "trainer"
			best.where, best.list = RankTrainer(prof, best.cap, facts.trainers)
		elseif facts.quests and facts.quests[1] then
			local q = facts.quests[1]
			best.kind, best.quest = "quest", q.name
			for _, alt in ipairs(q.alternatives or {}) do
				local mine = not alt.sides
				for _, side in ipairs(alt.sides or {}) do if side == faction then mine = true end end
				if mine then best.where = NearestSource(alt.starts) break end
			end
		end
		best.where = best.where or Unplaced(best.list)
	end
	return out
end

function RA.NextRank(prof) return RA.Ranks(prof)[1] end

-- Everyone who gives a rank of RA.Ranks, the nearest first (user, 2026-12-26:
-- "show them all, not the nearest only").
function RA.RankSources(rank)
	if rank.list then return AllSources(rank.list) end
	return { rank.where }
end

-- ------------------------------------------------------------ quests
-- Of the quests that give a recipe, your side's nearest, where it starts, and
-- its id.
local function NearestQuest(quests, faction)
	local quest, where, id
	for _, qq in ipairs(quests) do
		for _, alt in ipairs(qq.alternatives or {}) do
			local mine = not alt.sides
			for _, side in ipairs(alt.sides or {}) do if side == faction then mine = true end end
			if mine then
				local w = NearestSource(alt.starts)
				if not quest or (w and w.yards and not (where and where.yards and where.yards <= w.yards)) then
					quest, where, id = qq, w, alt.id
				end
			end
		end
	end
	return quest, where, id
end

-- The profession's recipes a quest gives and nothing sells (user,
-- 2026-12-21: Powerful Poultice, from "Transmuted Tincture", was nowhere in
-- the window): { spell, recipe, prof, name, status, quest (its name), level
-- (the quest's), where (its giver: NearestSource) }, by skill. One that drops
-- too is in the drop list, one a trainer teaches in the recipe list, not
-- here; one with no quest for your side, left out.
function RA.QuestRecipes(opts)
	if not opts.prof then return {} end
	Index()
	local q = QDB()
	local skillsNow = RA.Skills()
	local knownRank = KnownRanks(skillsNow)
	local faction = UnitFactionGroup("player")
	local search = opts.search and opts.search ~= "" and opts.search or nil
	local out = {}
	for _, recipe in ipairs((ns.Catalog or {})[opts.prof] or {}) do
		local facts = (ns.RecipeSources or {})[recipe.spell]
		local quests = facts and not facts.vendors and facts.quests
		local drops = quests and q and recipe.teach and DropMobs(q, recipe.teach)
		if quests and quests[1] and not recipe.rank and (not recipe.faction or recipe.faction == faction)
			and not (type(drops) == "table" and #drops > 0) and not NearestSource(facts.trainers) then
			local quest, where, id = NearestQuest(quests, faction)
			if quest then
				local status = RecipeStatus(recipe, opts.prof, skillsNow, knownRank[opts.prof])
				local name = SpellName(recipe.spell) or ("#" .. recipe.spell)
				local show = not (opts.hideKnown and status == "known")
					and (not search or name:lower():find(search, 1, true) ~= nil)
				if show then
					out[#out + 1] = { spell = recipe.spell, recipe = recipe, prof = opts.prof, name = name,
						status = status, quest = quest.name, id = id, level = quest.level, where = where }
				end
			end
		end
	end
	table.sort(out, function(a, b)
		local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
		if sa ~= sb then return sa < sb end
		return a.name < b.name
	end)
	return out
end

-- ------------------------------------------------------------ on the map
RA.IS_SECONDARY = { [185] = true, [129] = true, [356] = true }   -- Cooking, First Aid, Fishing
-- The professions that have recipes, the primary ones first: yours, then the others.
function RA.RecipeProfessions()
	local yours, others, have = {}, {}, RA.Skills()
	for prof, list in pairs(ns.Catalog or {}) do
		for _, recipe in ipairs(list) do
			if not recipe.rank then
				local to = have[prof] and yours or others
				to[#to + 1] = prof
				break
			end
		end
	end
	-- the primary ones first (user, 2026-12-28)
	local second = RA.IS_SECONDARY
	local function Order(a, b)
		if second[a] ~= second[b] then return not second[a] end
		return RA.ProfessionName(a) < RA.ProfessionName(b)
	end
	table.sort(yours, Order)
	table.sort(others, Order)
	return yours, others
end

-- Who has recipes you don't know, for the map's points (MapPins.lua): kind
-- "vendors", "trainers" or "quests"; on(prof): that profession's or not.
-- { { kind, name, area, map, zone, x, y, now (one of them to learn now),
-- recipes = { { spell, recipe, prof, name, status } } } }; a quest's: quest (its
-- name), id, level too, name being who gives it.
function RA.MapPoints(kind, on)
	local out = {}
	local function Add(p)
		p.kind, p.now = kind, false
		for _, r in ipairs(p.recipes) do if r.status == "now" then p.now = true end end
		out[#out + 1] = p
	end
	if kind ~= "quests" then
		for _, zone in ipairs(RA.BuildZones({ all = true, hideKnown = true, from = kind, on = on })) do
			for _, v in ipairs(zone.vendors) do
				Add({ name = v.name, area = v.area, map = v.map, zone = zone.map, x = v.x, y = v.y, recipes = v.recipes,
					seller = v.seller })
			end
		end
		return out
	end
	local byQuest = {}
	for prof in pairs(ns.Catalog or {}) do
		for _, r in ipairs(on(prof) and RA.QuestRecipes({ prof = prof, hideKnown = true }) or {}) do
			local w = r.where
			if w and w.map and w.x then
				local key = r.id or r.quest
				local p = byQuest[key]
				if not p then
					p = { quest = r.quest, id = r.id, level = r.level, name = w.name, area = w.area, map = w.map,
						zone = ZoneOf(w.map), x = w.x, y = w.y, recipes = {} }
					byQuest[key] = p
				end
				p.recipes[#p.recipes + 1] = r
			end
		end
	end
	for _, p in pairs(byQuest) do Add(p) end
	return out
end

-- The recipes you don't know that drop, by the item that teaches them:
-- { [item] = { spell, recipe, prof, name, status } }
function RA.UnknownDrops(on)
	local out, skillsNow = {}, RA.Skills()
	local knownRank = KnownRanks(skillsNow)
	local faction = UnitFactionGroup("player")
	for prof, list in pairs(ns.Catalog or {}) do
		if on(prof) then
			for _, recipe in ipairs(list) do
				if recipe.teach and not recipe.rank and (not recipe.faction or recipe.faction == faction) then
					local status = RecipeStatus(recipe, prof, skillsNow, knownRank[prof])
					if status ~= "known" then
						out[recipe.teach] = { spell = recipe.spell, recipe = recipe, prof = prof, status = status,
							name = SpellName(recipe.spell) or ("#" .. recipe.spell) }
					end
				end
			end
		end
	end
	return out
end

-- ------------------------------------------------------------ one recipe
-- Where one recipe comes from, for the profession window (ReagentCost.lua):
-- the nearest who sell or teach it, then a quest, then the zones it drops in,
-- the nearest mob of each; most in all: { kind (as its source in the
-- catalog), name, zone, map, x, y, yards, continent, rate (a drop's) }. With
-- no place known for any, only the kinds, from the catalog; never empty. Kept for a while:
-- the game draws a recipe again at each thing that enters the bags.
local KEEP = 20   -- seconds
local from = {}
function RA.WhereFrom(spell, most)
	if from.spell == spell and from.most == most and GetTime() - from.at < KEEP then return from.list end
	Index()
	local e = bySpell[spell]
	if not e then return { { kind = "unknown" } } end
	local recipe, facts, list = e.recipe, (ns.RecipeSources or {})[spell] or {}, {}
	local function Add(kind, index)
		local where = NearestSource({ index })
		if where then
			where.kind = kind
			list[#list + 1] = where
		end
	end
	for _, index in ipairs(facts.vendors or {}) do Add("vendor", index) end
	for _, index in ipairs(facts.trainers or {}) do Add("trainer", index) end
	for index in pairs(extraSources) do   -- Questie's vendors
		for _, sold in ipairs(vendorsOf[index] or {}) do
			if sold == spell then Add("vendor", index) end
		end
	end
	table.sort(list, PlaceOrder)
	if #list == 0 and facts.quests then
		local quest, where = NearestQuest(facts.quests, UnitFactionGroup("player"))
		if quest then
			where = where or {}
			where.kind, where.name = "quest", quest.name or where.name
			list[1] = where
		end
	end
	if #list < most and recipe.teach and QDB() then
		for _, zone in ipairs(RA.DropPlaces(recipe.teach)) do
			local mob = zone.mobs[1]
			if #list >= most then break end
			list[#list + 1] = { kind = "drop", name = mob.name, zone = zone.name, map = mob.map, x = mob.x, y = mob.y,
				yards = mob.yards, continent = zone.continent, rate = mob.rate, entrance = mob.entrance }
		end
	end
	for i = #list, most + 1, -1 do list[i] = nil end
	if #list == 0 then
		for _, kind in ipairs(recipe.source or {}) do
			-- what holds it, by its name (user, 2026-12-28: "what container?")
			local named = false
			for _, drop in ipairs(facts.drops or {}) do
				for _, index in ipairs(drop.category == kind and drop.sources or {}) do
					local src = (ns.Sources or {})[index]
					if src and src.name and #list < most then
						local name = src.kind == "container" and C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(src.id)
						list[#list + 1] = { kind = kind, name = name or src.name }
						named = true
					end
				end
			end
			if not named and #list < most then list[#list + 1] = { kind = kind } end
		end
		if #list == 0 then list[1] = { kind = (recipe.autoLearned or (recipe.skill or 0) <= 1) and "start" or "unknown" } end
	end
	from = { spell = spell, most = most, at = GetTime(), list = list }
	return list
end

-- ------------------------------------------------------------ prices
-- What a vendor asks for a recipe (user, 2026-12-13: "the cost is missing").
-- The database has none (its cost is a trainer's fee), so: the price seen at
-- a vendor's window, kept for all your characters; till then four times what
-- a vendor pays for it (as the old recipes go), marked as a guess. A recipe
-- only a trainer has: his fee. Not all are sold for gold: what else he asks is
-- always named (user, 2026-12-28).
local asked = {}   -- items whose info the client was asked for
-- The character level a recipe asks for: to learn it, or to use what it
-- makes (the made item's "Requires Level"), the higher; nil when none or
-- not known yet (the item is asked for, the window refreshes when it comes).
function RA.UseLevel(recipe)
	local level = recipe.level or 0
	local id = recipe.creates
	if id then
		local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		local name, _, _, _, minLevel = nil, nil, nil, nil, nil
		if getInfo then name, _, _, _, minLevel = getInfo(id) end
		if name then
			if type(minLevel) == "number" and minLevel > level then level = minLevel end
		elseif not asked[id] and C_Item and C_Item.RequestLoadItemDataByID then
			asked[id] = true
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
	end
	return level > 1 and level or nil
end

-- { { item, how many }, ... } he asks for it, or nil; second: gold on top. seller:
-- the vendor, where two ask differently; none given: the least.
local function Barter(id, seller, seen)
	local known = ns.RecipeBarter and ns.RecipeBarter[id]
	if known and (known[seller or 0] or type(seen) ~= "string") then
		return { { known[1], known[seller or 0] or known[2] } }
	end
	if type(seen) ~= "string" then return end
	local goods = {}
	for n, item in seen:gmatch("(%d+)x(%d+)") do goods[#goods + 1] = { tonumber(item), tonumber(n) } end
	return goods[1] and goods or nil, tonumber(seen:match("^(%d+);"))
end

-- Such goods as text: "8" and the item's icon; names: its name too.
function RA.GoodsText(goods, names)
	local parts = {}
	for i, g in ipairs(goods) do
		local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(g[1])
		local name = (names or not icon) and ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(g[1])
		parts[i] = g[2] .. (icon and ("|T%s:0:0:2:0|t"):format(icon) or "") .. (name and " " .. name or "")
	end
	return table.concat(parts, " + ")
end

-- copper, sure, Merchant's Favor, goods (Barter): what it costs, in what
local buy
function RA.Price(recipe, seller)
	if recipe.merchantFavor then return nil, true, recipe.merchantFavor end
	if TrainerOnly(recipe) then return recipe.cost, true end
	local id = recipe.teach
	if not id then return nil end
	local seen = type(RecipeAssistantPrices) == "table" and RecipeAssistantPrices[id]
	if type(seen) == "number" then return seen, true end
	local goods, gold = Barter(id, seller, seen)
	if goods then return gold, true, nil, goods end
	if not buy then
		buy = {}
		for item, copper in (ns.RecipeBuy or ""):gmatch("(%d+)=(%d+)") do buy[tonumber(item)] = tonumber(copper) end
	end
	if buy[id] then return buy[id], false end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local sell = getInfo and select(11, getInfo(id))
	if type(sell) == "number" and sell > 0 then return sell * 4, false end
	if not asked[id] and C_Item and C_Item.RequestLoadItemDataByID then
		asked[id] = true
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	return nil
end

-- A vendor item's price and how many it has (-1: no end), or nil. Forever's
-- GetMerchantItemInfo can fail inside itself (user, 2026-12-16: "attempt to
-- call a nil value" on selling an item at a vendor): every call guarded,
-- the newer C_MerchantFrame.GetItemInfo first where there is one.
function ns.MerchantItem(i)
	local modern = C_MerchantFrame and C_MerchantFrame.GetItemInfo
	if type(modern) == "function" then
		local ok, info = pcall(modern, i)
		if ok and type(info) == "table" then return info.price, info.numAvailable end
	end
	if type(GetMerchantItemInfo) ~= "function" then return end
	local ok, _, _, price, _, numAvailable = pcall(GetMerchantItemInfo, i)
	if ok then return price, numAvailable end
end

-- The items he asks for it besides gold, as they are remembered: "gold;8x274030";
-- nil: none, or not all of them items.
local function MerchantGoods(i, price)
	if type(GetMerchantItemCostInfo) ~= "function" or type(GetMerchantItemCostItem) ~= "function" then return end
	local ok, count = pcall(GetMerchantItemCostInfo, i)
	if not ok or type(count) ~= "number" or count < 1 then return end
	local parts = {}
	for k = 1, count do
		local fine, _, n, link = pcall(GetMerchantItemCostItem, i, k)
		local item = fine and type(link) == "string" and link:match("item:(%d+)")
		if not item or type(n) ~= "number" or n < 1 then return end
		parts[k] = ("%dx%s"):format(n, item)
	end
	return (type(price) == "number" and price > 0 and ("%d;"):format(price) or "") .. table.concat(parts, " ")
end

-- the open vendor's prices, for the recipes in the database
local teaches
local function ScanMerchant()
	if type(RecipeAssistantPrices) ~= "table" or not GetMerchantNumItems then return end
	if not teaches then
		teaches = {}
		for id in pairs(notSold) do teaches[id] = true end   -- seen there after all: back at the next login
		for _, list in pairs(ns.Catalog or {}) do
			for _, recipe in ipairs(list) do
				if recipe.teach then teaches[recipe.teach] = true end
			end
		end
	end
	local changed
	for i = 1, GetMerchantNumItems() or 0 do
		local link = GetMerchantItemLink(i)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id and teaches[id] then
			local price = ns.MerchantItem(i)
			price = MerchantGoods(i, price) or price
			if (type(price) == "string" or type(price) == "number" and price > 0) and RecipeAssistantPrices[id] ~= price then
				RecipeAssistantPrices[id] = price
				changed = true
			end
		end
	end
	return changed
end

-- ------------------------------------------------------------ events
RA.Known = Known

-- What the windows show of you: each profession's skill and how many of its
-- recipes you know. The same after an event: nothing to redo (user,
-- 2026-12-13: the game slow with the window open; SPELLS_CHANGED and
-- SKILL_LINES_CHANGED come often, a weapon's skill-up too).
local lastSig
local function Signature()
	local parts = {}
	for prof, s in pairs(RA.Skills()) do
		local n = 0
		for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
			if recipe.spell and Known(recipe.spell) then n = n + 1 end
		end
		parts[#parts + 1] = prof .. "=" .. tostring(s.rank) .. "/" .. tostring(s.maxRank) .. ":" .. n
	end
	table.sort(parts)
	return table.concat(parts, ",")
end
local SAME_UNLESS_CHANGED = { SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true,
	LEARNED_SPELL_IN_SKILL_LINE = true, NEW_RECIPE_LEARNED = true }

local listeners = {}
function RA.OnChange(fn) listeners[#listeners + 1] = fn end
-- Each listener on its own: one that fails is reported, the others still run.
local function Changed(what)
	for _, fn in ipairs(listeners) do
		xpcall(function() fn(what) end, geterrorhandler())
	end
end

-- Each event on its own: one this client does not know is skipped (user,
-- 2026-12-13: Forever has no LEARNED_SPELL_IN_TAB, and its error stopped the
-- whole file, so no settings, no minimap button, no Options page).
local ev = CreateFrame("Frame")
-- The skills' events come several at once: looked at once for all of them.
local skillsDue
local function SkillsSoon(event)
	if skillsDue then
		skillsDue.scan = skillsDue.scan or event == "SKILL_LINES_CHANGED"
		return
	end
	skillsDue = { scan = event == "SKILL_LINES_CHANGED" }
	C_Timer.After(0.2, function()
		local scan = skillsDue.scan
		skillsDue = nil
		if scan then ScanSkills() end
		local sig = Signature()
		if sig == lastSig then return end
		lastSig = sig
		Changed(event)
	end)
end
local EVENTS = {
	"ADDON_LOADED", "PLAYER_LOGIN", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA",
	"NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED",
	"MERCHANT_SHOW", "MERCHANT_UPDATE", "GET_ITEM_INFO_RECEIVED",
}
for _, name in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, name) end
ev:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		RecipeAssistantDB = type(RecipeAssistantDB) == "table" and RecipeAssistantDB or {}
		RA.db = RecipeAssistantDB
		if RA.db.mapPins == nil then RA.db.mapPins = true end
		-- The map's kinds of points were off until ticked, now on until unticked
		-- (user, 2026-12-28): what somebody had chosen stays as it was.
		if type(RA.db.mapShow) == "table" and next(RA.db.mapShow) then
			local hide = {}
			for _, kind in ipairs({ "vendors", "trainers", "quests", "drops" }) do
				if not RA.db.mapShow[kind] then hide[kind] = true end
			end
			RA.db.mapHide = next(hide) and hide or nil
		end
		RA.db.mapShow = nil
		-- The Recipes tab's parts folded each by itself; one is open at a time
		-- now (user, 2026-12-28), kept in openPart: what they left is cleared.
		RA.db.rankShut, RA.db.recipeShut, RA.db.questShut, RA.db.dropShut = nil, nil, nil, nil
		RA.db.hideKnown = true   -- always, no longer an option (user, 2026-12-24)
		RecipeAssistantPrices = type(RecipeAssistantPrices) == "table" and RecipeAssistantPrices or {}
		DropNotSold(RecipeAssistantPrices)
		-- Turned off in its options (user, 2026-12-24): no event is followed
		-- and nothing is hooked or shown but the options page, to turn it on.
		if RA.db.disabled then
			ns.turnedOff = true
			self:UnregisterAllEvents()
			self:RegisterEvent("PLAYER_LOGIN")
		end
		return
	end
	if ns.turnedOff then
		ns.Options.Build()
		return
	end
	if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		if not ScanMerchant() then return end
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		if not asked[arg1] then return end
		asked[arg1] = nil
	end
	if SAME_UNLESS_CHANGED[event] then
		if not (event == "SKILL_LINES_CHANGED" and muted) then SkillsSoon(event) end
		return
	end
	if event == "PLAYER_LOGIN" then
		ScanSkills()
		-- your professions' items asked for once, a few at a time, so their
		-- names, levels and prices are there when the window opens
		local ids = {}
		for prof in pairs(RA.Skills()) do
			for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
				if recipe.creates then ids[#ids + 1] = recipe.creates end
				if recipe.teach then ids[#ids + 1] = recipe.teach end
			end
		end
		local at = 1
		local function Batch()
			for i = at, math.min(at + 49, #ids) do
				local id = ids[i]
				if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
			end
			at = at + 50
			if at <= #ids then C_Timer.After(0.2, Batch) end
		end
		if ids[1] then C_Timer.After(2, Batch) end
		lastSig = Signature()
	end
	Changed(event)
end)
