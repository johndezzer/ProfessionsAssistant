-- Professions Assistant: where a reagent comes from, in a line or two on its
-- tooltip (user, 2026-12-13: "short, not a sheet"). Bought: the nearest
-- vendor who always has it (not one who sells two or three now and then).
-- Not bought: where it is gathered, who drops it, the quest that gives it.
-- Alt-click the item: a waypoint to that place.
--
-- The vendors, drops, objects and spawns are QuestieDB's, read while the game
-- runs (user, 2026-12-13: "take it from Questie, nearly everyone has it").
-- Without QuestieDB the tooltip says nothing. Which vendor's stock is endless
-- is learned from every vendor window you open, account-wide.
local addonName, ns = ...
local RA = ns.RA
local R = {}

-- In a dungeon the game hides a mob's GUID and unit from addons: a
-- "secret" value, no key or argument of ours (user, 2026-12-14: errors in
-- Wailing Caverns). Such a mob is skipped.
local isSecret = _G.issecretvalue
local function Secret(v) return isSecret and isSecret(v) and true or false end
ns.Reagents = R

local T = {
	VENDOR = "Vendor",
	AUCTION = "Auction",
	OTHER_DROPS = "Other drops",
	GATHER = "Gather",
	DROP = "Drop",
	PER_KILL = "Per kill",
	QUEST = "Quest",
	KINDS = "%d kinds",
	LIMITED = "Vendors have it in limited stock only",
	UNCHECKED = "(stock not seen yet)",
	ALT = "Alt-click: waypoint and the map",
	NEEDS = "Needs %s",            -- a vein or an herb you can't gather: Mining 230
	HOLD_ALT = "Hold Alt: where to get it",
	CTRL = "Ctrl-click: its recipes",
	CTRL_MADE = "Ctrl-click: how it's made",
	CTRL_BOTH = "Ctrl-click: how it's made, its recipes",
	READING = "Used in: still reading the recipes",
	DROP = "Drop",
	FISH_IN = "%s: caught in %s",
}

local GOLD, GREY, DIM = "|cffffd100", "|cff9d9d9d", "|cff808080"

-- Bought from Trade Supplies and the like without end (the usual trade
-- goods); what a vendor window shows overrides it.
local ENDLESS = {
	[159] = true,    -- Refreshing Spring Water
	[1179] = true,   -- Ice Cold Milk
	[2320] = true,   -- Coarse Thread
	[2321] = true,   -- Fine Thread
	[2324] = true,   -- Bleach
	[2325] = true,   -- Black Dye
	[2604] = true,   -- Red Dye
	[2605] = true,   -- Green Dye
	[2678] = true,   -- Mild Spices
	[2692] = true,   -- Hot Spices
	[2880] = true,   -- Weak Flux
	[3371] = true,   -- Empty Vial
	[3372] = true,   -- Leaded Vial
	[3466] = true,   -- Strong Flux
	[3713] = true,   -- Soothing Spices
	[4289] = true,   -- Salt
	[4291] = true,   -- Silken Thread
	[4340] = true,   -- Gray Dye
	[4341] = true,   -- Yellow Dye
	[4342] = true,   -- Purple Dye
	[4470] = true,   -- Simple Wood
	[6217] = true,   -- Copper Rod
	[6260] = true,   -- Blue Dye
	[6261] = true,   -- Orange Dye
	[8343] = true,   -- Heavy Silken Thread
	[8925] = true,   -- Crystal Vial
	[10290] = true,  -- Pink Dye
	[14341] = true,  -- Rune Thread
	[17194] = true,  -- Holiday Spices
	[18256] = true,  -- Imbued Vial
	[30817] = true,  -- Simple Flour
}

-- Cloth: from humanoids only; not chests, not vendors (user, 2026-12-13).
-- QuestieDB has no mobs for cloth: they are Data/ClothMobs.lua's, by camp
-- (faction) and level, and any mob you have seen of a dropping kind in the
-- cloth's levels; one seen of another kind is left out (user, 2026-12-13:
-- "by mob families, and remember the kind on mouseover").
local HUMANOID = { Humanoid = true, Undead = true }
local CLOTH = {
	[2589] = { 4, 22, HUMANOID },        -- Linen Cloth
	[2592] = { 14, 35, HUMANOID },       -- Wool Cloth
	[4306] = { 24, 45, HUMANOID },       -- Silk Cloth
	[4338] = { 35, 55, HUMANOID },       -- Mageweave Cloth
	[14047] = { 48, 63, HUMANOID },      -- Runecloth
	[14256] = { 45, 63, { Demon = true } }, -- Felcloth
	[21877] = { 58, 73, HUMANOID },      -- Netherweave Cloth
}

-- Fish: caught in a zone's waters (Data/FishZones.lua, from Zone Info:
-- Forever), some in schools that come and go; QuestieDB knows where a few
-- schools spawn (user, 2026-12-13: "the nearest zone to fish it, its spots;
-- not a vendor").
local FISH_POOLS = {
	[21071] = { 180656, 180663 },                          -- Sagefish School
	[21153] = { 180684 },                                  -- Greater Sagefish School
	[6359] = { 180657, 180683, 180752, 180902 },           -- Firefin Snapper School
	[6358] = { 180582, 180664, 180682, 180750, 180900 },   -- Oily Blackmouth School
	[6522] = { 180658 },                                   -- School of Deviate Fish
	[13422] = { 180712 },                                  -- Stonescale Eel Swarm
}
-- Fish as cooked: caught and cooked, so never a mob's drop nor off a table
-- (user, 2026-12-28). All that QuestieDB has a drop of.
local COOKED_FISH = {
	[787] = true, [4592] = true, [4593] = true,    -- Slitherskin Mackerel, Longjaw Mud Snapper, Bristle Whisker Catfish
	[4594] = true, [6887] = true, [8364] = true,   -- Rockscale Cod, Spotted Yellowtail, Mithril Head Trout
	[8957] = true,                                 -- Spinefin Halibut
}
local fishZones
local function FishZones(item)
	if not fishZones then
		fishZones = {}
		for map, list in pairs(ns.FishZones or {}) do
			for _, fish in ipairs(list) do
				fishZones[fish] = fishZones[fish] or {}
				table.insert(fishZones[fish], map)
			end
		end
	end
	return fishZones[item]
end

-- A chest, a box, a cache: luck once, not a place to farm (user, 2026-12-13).
local function Chest(name)
	if type(name) ~= "string" then return true end
	return name:find("Chest") or name:find("Strongbox") or name:find("Lockbox") or name:find("Box$")
		or name:find("Booty") or name:find("Crate") or name:find("Coffer") or name:find("Cache")
		or name:find("Footlocker") or name:find("Trunk") or name:find("Stash") or name:find("Belongings")
end

-- ------------------------------------------------------------ QuestieDB
local lib
local function DB()
	if lib == nil then
		lib = false
		if type(GetLibQuestieDB) == "function" then
			local ok, got = pcall(GetLibQuestieDB, 6, addonName)
			if ok and type(got) == "table" then lib = got end
		end
	end
	return lib or nil
end

-- A field of an entity, nil on any failure. Kept once read: QuestieDB's
-- data never changes, and each read decodes it anew (user, 2026-12-13: the
-- game slow with the window open).
local memo, NONE = {}, {}
local function Get(kind, field, id)
	local key = kind .. field
	local m = memo[key]
	if not m then m = {} memo[key] = m end
	local v = m[id]
	if v ~= nil then
		if v == NONE then return nil end
		return v
	end
	local db = DB()
	local t = db and db[kind]
	local fn = t and t[field]
	if type(fn) ~= "function" then return nil end
	local ok, got = pcall(fn, id)
	if not ok then got = nil end
	m[id] = got == nil and NONE or got
	return got
end

-- QuestieDB's zones are areas; the game's maps are uiMaps.
local areaMap
local function MapOf(area)
	if not areaMap then
		areaMap = {}
		local db = DB()
		local zdb = db and db.Support and db.Support.Get and db.Support.Get("ZoneDB")
		local priv = zdb and zdb.private
		for _, key in ipairs({ "areaIdToUiMapId", "areaIdToUiMapIdOverride" }) do
			local src = priv and priv[key]
			if type(src) == "string" then
				local chunk = loadstring(src)
				local ok, t = false, nil
				if chunk then ok, t = pcall(chunk) end
				src = ok and t or nil
			end
			if type(src) == "table" then
				for a, m in pairs(src) do areaMap[a] = m end
			end
		end
	end
	local m = areaMap[area]
	if m and m > 0 then return m end
end

-- Wowhead's drop chances, where QuestieDB has them: item -> npc -> percent.
-- forever-db's drops of WoW Forever (Data/Drops.lua): an item's mobs, and
-- a mob's chance in % (nil: not known there)
local dropsBy = {}
local function DropNpcs(item)
	local d = ns.Drops and ns.Drops[item]
	if not d then return nil end
	local list = {}
	for i = 1, #d - 1, 2 do list[#list + 1] = d[i] end
	return list
end
local function DropChance(item, npc)
	local d = ns.Drops and ns.Drops[item]
	if not d then return nil end
	local m = dropsBy[item]
	if not m then
		m = {}
		for i = 1, #d - 1, 2 do m[d[i]] = d[i + 1] > 0 and d[i + 1] / 100 or false end
		dropsBy[item] = m
	end
	return m[npc] or nil
end
R.DropNpcs, R.DropChance = DropNpcs, DropChance

local rates
local function Rate(item, npc)
	local fd = DropChance(item, npc)
	if fd then
		if rates == nil then Rate(0, 0) end
		return fd
	end
	-- an item forever-db has: its chances only, none from Wowhead mixed in
	-- (user, 2026-12-13: "one base everywhere"); unknown: your own count
	if ns.Drops and ns.Drops[item] then
		if rates == nil then Rate(0, 0) end
		return nil
	end
	if rates == nil then
		rates = false
		local db = DB()
		local mod = db and db.Support and db.Support.Get and db.Support.Get("QuestieClassicItemDrops")
		local src = mod and mod.wowheadData
		if type(src) == "string" then
			local chunk = loadstring(src)
			local ok, t = false, nil
			if chunk then ok, t = pcall(chunk) end
			src = ok and t or nil
		end
		if type(src) == "table" then rates = src end
	end
	local byNpc = rates and rates[item]
	return byNpc and byNpc[npc]
end

-- ------------------------------------------------------------ places
local worldCache = {}
local function World(map, x, y)
	local key = map * 1e8 + math.floor(x * 100) * 1e4 + math.floor(y * 100)
	local hit = worldCache[key]
	if hit == nil then
		hit = false
		if C_Map.GetWorldPosFromMapPos and CreateVector2D then
			local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
			if ok and inst and type(pos) == "table" then
				local wx, wy = pos.x, pos.y
				if pos.GetXY then wx, wy = pos:GetXY() end
				if wx then hit = { inst, wx, wy } end
			end
		end
		worldCache[key] = hit
	end
	if hit then return hit[1], hit[2], hit[3] end
end

-- A spawn list straight from QuestieDB's stored field, its parts put back
-- together here: QuestieDB's own read of a field stored in parts came back
-- empty in the game (Peacebloom's 13-part node list; 2026-12-13).
local SPAWNS_FIELD = { Npc = 7, Object = 4 }
local function RawSpawns(kind, id)
	local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local enc = C_EncodingUtil
	if not (meta and enc and enc.DecodeBase64 and enc.DeserializeCBOR and SPAWNS_FIELD[kind]) then return nil end
	local key = "X-" .. kind .. "-" .. id .. "-" .. SPAWNS_FIELD[kind]
	local ok, head = pcall(meta, "QuestieDB", key)
	if not (ok and type(head) == "string") then return nil end
	local n = tonumber(head:match("^~(%d+)~$"))
	local whole = head
	if n then
		local parts = {}
		for i = 1, n do
			local okp, part = pcall(meta, "QuestieDB", key .. "-" .. i)
			if not (okp and type(part) == "string") then return nil end
			parts[i] = part
		end
		whole = table.concat(parts)
	end
	local okb, bytes = pcall(enc.DecodeBase64, whole)
	if not okb or not bytes then return nil end
	local okc, t = pcall(enc.DeserializeCBOR, bytes)
	if okc and type(t) == "table" then return t end
end

local function Faction()
	local f = UnitFactionGroup("player")
	return f == "Horde" and "H" or f == "Alliance" and "A" or nil
end

-- The other side's cities: no place there is ever offered (user, 2026-12-28:
-- Stormwind to a Horde player).
local CITIES = { [1453] = "A", [1455] = "A", [1457] = "A", [1454] = "H", [1456] = "H", [1458] = "H" }
local function TheirCity(map)
	local side, mine = CITIES[map], Faction()
	return side ~= nil and mine ~= nil and side ~= mine
end

-- An NPC's or object's spawns as maps: { { map, x, y }, ... }. Every zone
-- is in; one with very many (a herb's nodes) thinned evenly to 150. (The
-- first 300 of the world held only Kalimdor's Peacebloom.)
local PER_ZONE = 150
local spawnCache = { Npc = {}, Object = {} }
local function Spawns(kind, id)
	local hit = spawnCache[kind][id]
	if hit then return hit end
	hit = {}
	local spawns = Get(kind, "spawns", id)
	if type(spawns) ~= "table" or next(spawns) == nil then spawns = RawSpawns(kind, id) or spawns end
	if type(spawns) == "table" then
		for area, points in pairs(spawns) do
			local map = MapOf(area)
			if map and type(points) == "table" and not TheirCity(map) then
				local good = {}
				for _, p in ipairs(points) do
					if type(p) == "table" and p[1] and p[1] >= 0 then good[#good + 1] = p end
				end
				local step = math.max(1, #good / PER_ZONE)
				local i = 1
				while i <= #good do
					local p = good[math.floor(i)]
					hit[#hit + 1] = { map, p[1], p[2] }
					i = i + step
				end
			end
		end
	end
	spawnCache[kind][id] = hit
	return hit
end

-- The spawn nearest to you: { map, x, y, yards } (yards nil: another
-- continent or an instance; then the first spawn).
local function Nearest(points, pInst, pa, pb)
	local best
	for _, p in ipairs(points) do
		local yards
		if pInst then
			local inst, wa, wb = World(p[1], p[2], p[3])
			if inst == pInst then yards = math.sqrt((wa - pa) ^ 2 + (wb - pb) ^ 2) end
		end
		if yards and (not best or not best[4] or yards < best[4]) then
			best = { p[1], p[2], p[3], yards }
		elseif not best then
			best = { p[1], p[2], p[3], nil }
		end
	end
	return best
end

-- The ways into a dungeon, by its area, as spawns: { { map, x, y }, ... }; empty for
-- what is none. QuestieDB's, as the spawns.
local doors, doorsOf = nil, {}
local function Doors(area)
	if not area then return {} end
	if doorsOf[area] then return doorsOf[area] end
	if not doors then
		local db = DB()
		local zdb = db and db.Support and db.Support.Get and db.Support.Get("ZoneDB")
		local all = zdb and zdb.private and zdb.private.dungeons
		if type(all) ~= "table" then return {} end
		doors = {}
		for id, d in pairs(all) do
			for _, other in ipairs(type(d[2]) == "table" and d[2] or {}) do doors[other] = doors[other] or d[4] end
		end
		for id, d in pairs(all) do doors[id] = d[4] end   -- its own before another's
	end
	local out = {}
	for _, at in ipairs(type(doors[area]) == "table" and doors[area] or {}) do
		local map = MapOf(at[1])
		if map and at[2] and at[3] and not TheirCity(map) then out[#out + 1] = { map, at[2], at[3] } end
	end
	doorsOf[area] = out
	return out
end

-- One spawn per zone: the middle one of its list.
local EXACT = 10   -- mobs measured spawn by spawn, after the rough pass
local function Rough(points)
	local byMap, out = {}, {}
	for _, p in ipairs(points) do
		local list = byMap[p[1]]
		if not list then list = {} byMap[p[1]] = list out[#out + 1] = list end
		list[#list + 1] = p
	end
	for i, list in ipairs(out) do out[i] = list[math.floor((#list + 1) / 2)] end
	return out
end

-- ------------------------------------------------------------ mob kinds
-- RecipeAssistantMobTypes[npc] = "Humanoid" | "Beast" | ... as the game
-- named it, from every mob you put the mouse on, target or see a plate of.
local function MobTypes()
	RecipeAssistantMobTypes = type(RecipeAssistantMobTypes) == "table" and RecipeAssistantMobTypes or {}
	return RecipeAssistantMobTypes
end

-- Each mob looked at once a session (user, 2026-12-13: not again on every
-- mouseover and nameplate), and a kind of mob already known not again.
local learnedGuid = {}
local function Learn(unit)
	if not (UnitExists and UnitExists(unit)) or UnitIsPlayer(unit) then return end
	local guid = UnitGUID(unit)
	if Secret(guid) or type(guid) ~= "string" or learnedGuid[guid] then return end
	learnedGuid[guid] = true
	local kind, npc = strsplit("-", guid), nil
	if kind ~= "Creature" then return end
	npc = tonumber((select(6, strsplit("-", guid))))   -- one value: the 7th field is no base
	if not npc or MobTypes()[npc] then return end
	-- only what you can fight: a town's people are humanoids too (user,
	-- 2026-12-13: Raleigh Andrean in Undercity was shown for Wool Cloth)
	if UnitCanAttack and not UnitCanAttack("player", unit) then return end
	local what = UnitCreatureType and UnitCreatureType(unit)
	if npc and type(what) == "string" and what ~= "" then MobTypes()[npc] = what end
end

-- the mobs a cloth drops from
local function ClothMobs(item)
	local tier = CLOTH[item]
	local seen = MobTypes()
	local list, have = {}, {}
	for _, npc in ipairs(ns.ClothMobs and ns.ClothMobs[item] or {}) do
		local kind = seen[npc]
		if not kind or tier[3][kind] then
			list[#list + 1] = npc
			have[npc] = true
		end
	end
	-- seen ones too, but never one friendly to a side (kept from before
	-- Learn looked at that)
	for npc, kind in pairs(seen) do
		if tier[3][kind] and not have[npc] and not Get("Npc", "friendlyToFaction", npc) then
			local hi = Get("Npc", "maxLevel", npc) or 0
			if hi >= tier[1] and hi <= tier[2] then list[#list + 1] = npc end
		end
	end
	return list
end

-- ------------------------------------------------------------ stock
-- RecipeAssistantStock[item] = { [npc] = true (endless) | false (limited) }
local function Stock()
	if type(RecipeAssistantStock) ~= "table" then RecipeAssistantStock = {} end
	return RecipeAssistantStock
end

local function NpcOf(guid)
	if Secret(guid) or type(guid) ~= "string" then return end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" then return tonumber(id) end
end

local function IsReagentClass(item)
	local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not getInstant then return false end
	local class = select(6, getInstant(item))
	return class == 7 or class == 5   -- trade goods, reagents
end

-- The open vendor: what of its trade goods it has without end.
function R.ScanMerchant()
	local npc = NpcOf(UnitGUID and UnitGUID("npc"))
	if not (npc and GetMerchantNumItems) then return end
	local stock = Stock()
	for i = 1, GetMerchantNumItems() or 0 do
		local link = GetMerchantItemLink(i)
		local item = link and tonumber(link:match("item:(%d+)"))
		if item and IsReagentClass(item) then
			local _, numAvailable = ns.MerchantItem(i)
			if type(numAvailable) == "number" then
				stock[item] = stock[item] or {}
				stock[item][npc] = numAvailable < 0
			end
		end
	end
end

-- endless: true (always there), false (only limited seen), nil (not known)
local function Endless(item, npc)
	local seen = Stock()[item]
	if seen and seen[npc] ~= nil then return seen[npc] end
	if ENDLESS[item] then return true end
	return nil
end

-- ------------------------------------------------------------ sources
local function Friendly(npc, mine)
	local f = Get("Npc", "friendlyToFaction", npc)
	if not f or not mine then return true end
	return f:find(mine, 1, true) ~= nil
end

local function Levels(npc)
	local lo, hi = Get("Npc", "minLevel", npc), Get("Npc", "maxLevel", npc)
	if not lo then return "" end
	hi = hi or lo
	return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end

-- Where an item comes from, the best first:
-- { kind = "vendor"|"gather"|"drop"|"quest", name, place = { map, x, y, yards },
--   endless, count, levels, rate, limited }
-- Points all over a zone, { x, y, its place in the world }, by the shape the
-- zone has on its continent's map; kept, a zone's shape stays. Empty where the
-- game doesn't tell (a city).
local COLS_IN, ROWS_IN = 18, 12
local shapes = {}
local function Shape(map)
	local pts = shapes[map]
	if pts then return pts end
	pts = {}
	shapes[map] = pts
	local land, info = map, C_Map.GetMapInfo(map)
	local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
	while info and info.mapType > CONTINENT do
		land = info.parentMapID
		info = land and land > 0 and C_Map.GetMapInfo(land) or nil
	end
	if not (info and info.mapType == CONTINENT and C_Map.GetMapInfoAtPosition and C_Map.GetMapPosFromWorldPos
		and CreateVector2D) then return pts end
	for i = 1, COLS_IN do
		for k = 1, ROWS_IN do
			local x, y = (i - 0.5) / COLS_IN * 100, (k - 0.5) / ROWS_IN * 100
			local inst, a, b = World(map, x, y)
			if inst then
				local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, inst, CreateVector2D(a, b), land)
				if ok and pos then
					local lx, ly = pos.x, pos.y
					if pos.GetXY then lx, ly = pos:GetXY() end
					local ok2, at = pcall(C_Map.GetMapInfoAtPosition, land, lx, ly)
					if ok2 and at and at.mapID == map then pts[#pts + 1] = { x, y, a, b } end
				end
			end
		end
	end
	return pts
end

-- The point of a zone nearest to you, as a place { map, x, y, yards }: in
-- it, 0 yards; its waters are not known, its shape is. You are in it only when
-- the game says so: the maps' rectangles lie over one another, and Undercity is
-- in that of the Western Plaguelands (user, 2026-12-28).
local function ZonePlace(map, pInst, pa, pb)
	local inst = World(map, 50, 50)
	if not pInst or inst ~= pInst then return { map, 50, 50, nil } end
	if map == RA.PlayerZone() or map == C_Map.GetBestMapForUnit("player") then return { map, 50, 50, 0 } end
	local best, near
	for _, p in ipairs(Shape(map)) do
		local d = (p[3] - pa) ^ 2 + (p[4] - pb) ^ 2
		if not best or d < best then best, near = d, p end
	end
	if near then return { map, near[1], near[2], math.max(1, math.sqrt(best)) } end
	local _, a, b = World(map, 50, 50)
	return { map, 50, 50, math.max(1, math.sqrt((a - pa) ^ 2 + (b - pb) ^ 2)) }
end

-- How often a node gives it, in % (user, 2026-12-28: a gem from a vein), from
-- Data/Drops.lua; nil: always there (the ore, the herb), or not known.
local function NodeChance(item, obj)
	local d = ns.NodeDrops and ns.NodeDrops[item]
	for i = 1, d and #d - 1 or 0, 2 do
		if d[i] == obj then return d[i + 1] / 100 end
	end
end

function R.Sources(item)
	local out = {}
	if not DB() then return out end
	local pInst, pa, pb = RA.PlayerWorld()
	local mine = Faction()
	local level = UnitLevel("player") or 60
	local nodes = ns.GatherNodes and ns.GatherNodes[item]

	-- gathered (herbs, ore, stone, the gems in veins): its nodes only, the
	-- nearest; no vendor, no chest, no mob (user, 2026-12-13)
	if nodes then
		local gather
		for _, obj in ipairs(nodes) do
			local place = Nearest(Spawns("Object", obj), pInst, pa, pb)
			if place and (not gather or (place[4] and (not gather.place[4] or place[4] < gather.place[4]))) then
				gather = { kind = "gather", name = Get("Object", "name", obj), place = place, entity = "Object",
					rate = NodeChance(item, obj) }
			end
		end
		if gather then
			gather.ids = nodes
			out[1] = gather
		end
		return out
	end

	-- fish: the nearest zones whose waters give it, a school's spots in them
	-- where QuestieDB has them; nothing else
	local zones = FishZones(item)
	if zones then
		local spots = {}
		for _, obj in ipairs(FISH_POOLS[item] or {}) do
			for _, p in ipairs(Spawns("Object", obj)) do
				spots[p[1]] = spots[p[1]] or {}
				table.insert(spots[p[1]], p)
			end
		end
		local rows = {}
		for _, map in ipairs(zones) do
			local pts = spots[map] or {}
			local place = not TheirCity(map)
				and (pts[1] and Nearest(pts, pInst, pa, pb) or ZonePlace(map, pInst, pa, pb))
			if place then
				rows[#rows + 1] = { name = RA.ZoneName(map) or tostring(map), place = place, spawns = pts,
					skill = ns.FishSkill and ns.FishSkill[map],
					pools = pts[1] and #pts or nil }
			end
		end
		table.sort(rows, function(x, y)
			local dx, dy = x.place[4], y.place[4]
			if (dx ~= nil) ~= (dy ~= nil) then return dx ~= nil end
			if dx and dy and dx ~= dy then return dx < dy end
			return x.name < y.name
		end)
		if rows[1] then
			out[1] = { kind = "fish", name = rows[1].name, place = rows[1].place, rows = rows }
		end
		return out
	end
	local cloth = CLOTH[item]

	-- vendors: the nearest one who always has it; else one not yet seen
	local best, unknown, limited
	for _, npc in ipairs(not cloth and Get("Item", "vendors", item) or {}) do
		if Friendly(npc, mine) then
			local endless = Endless(item, npc)
			if endless == false then
				limited = true
			else
				local place = Nearest(Spawns("Npc", npc), pInst, pa, pb)
				if place then
					local s = { kind = "vendor", name = Get("Npc", "name", npc), place = place, endless = endless,
						entity = "Npc", ids = { npc } }
					local slot = endless and "best" or "unknown"
					local cur = slot == "best" and best or unknown
					if not cur or (place[4] and (not cur.place[4] or place[4] < cur.place[4])) then
						if slot == "best" then best = s else unknown = s end
					end
				end
			end
		end
	end
	if best then
		out[1] = best
		return out
	end

	if COOKED_FISH[item] then
		out.limited = limited
		return out
	end

	-- picked from an object (not a chest): the nearest
	local gather, objs = nil, {}
	for _, obj in ipairs(not cloth and Get("Item", "objectDrops", item) or {}) do
		local name = Get("Object", "name", obj)
		if not Chest(name) then
			objs[#objs + 1] = obj
			local place = Nearest(Spawns("Object", obj), pInst, pa, pb)
			if place and (not gather or (place[4] and (not gather.place[4] or place[4] < gather.place[4]))) then
				gather = { kind = "gather", name = name, place = place, entity = "Object" }
			end
		end
	end
	if gather then gather.ids = objs end

	-- dropped: the nearest mob you can take on (not far above you). Not for
	-- what is gathered: a herb or an ore is picked, not hunted (user,
	-- 2026-12-13: "what you gather must not speak of a mob's drop")
	local drop
	local npcs = gather and {} or DropNpcs(item) or cloth and ClothMobs(item) or Get("Item", "npcDrops", item) or {}
	local suitable = {}
	-- never a town's people, friendly to your side; nor the other side's for
	-- what a profession makes, where forever-db knows no drop (user,
	-- 2026-12-28: a waitress of Lakeshire for a cooked fish)
	do
		local fight, made = {}, R.Made(item) and not DropNpcs(item)
		for _, npc in ipairs(npcs) do
			local f = mine and Get("Npc", "friendlyToFaction", npc)
			if not (type(f) == "string" and (f:find(mine, 1, true) or made and f ~= "")) then fight[#fight + 1] = npc end
		end
		npcs = fight
	end
	for _, npc in ipairs(npcs) do
		if (Get("Npc", "maxLevel", npc) or 0) <= level + 3 then suitable[#suitable + 1] = npc end
	end
	-- every mob looked at, the nearest first: the tooltip's table shows a few
	local looked, mobs = 0, {}
	for pass = 1, 2 do
		for _, npc in ipairs(npcs) do
			local hi = Get("Npc", "maxLevel", npc) or 0
			if (pass == 1 and hi <= level + 3) or (pass == 2 and #mobs == 0) then
				-- every one (the first 80 of Questie's list were all in Dun
				-- Morogh for a potion; user, 2026-12-13)
				if looked < 1500 then
					looked = looked + 1
					-- roughly first (one spawn a zone): cloth drops from hundreds
					-- of kinds, every spawn of each was too slow (user, 2026-12-13)
					local spawns = Spawns("Npc", npc)
					local place = Nearest(Rough(spawns), pInst, pa, pb)
					if place then
						mobs[#mobs + 1] = { name = Get("Npc", "name", npc), place = place, levels = Levels(npc),
							rate = Rate(item, npc), npc = npc, spawns = spawns }
					end
				end
			end
		end
		if #mobs > 0 then break end
	end
	local function Closer(x, y)
		local dx, dy = x.place[4], y.place[4]
		if (dx ~= nil) ~= (dy ~= nil) then return dx ~= nil end
		return dx ~= nil and dx < dy
	end
	table.sort(mobs, Closer)
	-- then exactly, for the nearest few
	for i = #mobs, EXACT + 1, -1 do mobs[i] = nil end
	for _, m in ipairs(mobs) do m.place = Nearest(m.spawns, pInst, pa, pb) or m.place end
	table.sort(mobs, Closer)
	if mobs[1] then
		local m = mobs[1]
		drop = { kind = "drop", name = m.name, place = m.place, levels = m.levels, rate = m.rate, count = #npcs,
			entity = "Npc", npc = m.npc, rows = mobs }
	end

	-- on the map: every mob you can take on that drops it; many kinds
	-- (cloth): only those in the nearest one's zone
	if drop then
		local ids = #suitable > 0 and suitable or { drop.npc }
		drop.ids, drop.zoneOnly = ids, #npcs > 20 and drop.place[1] or nil
	end
	-- a vendor whose stock you have not seen may have it now and then only;
	-- not shown at all: a reagent's vendor only when he always has it (user,
	-- 2026-12-13: "no vendor unless it is a steady sale")
	-- (unknown: such a vendor is left out)
	if gather then out[#out + 1] = gather end
	if drop then out[#out + 1] = drop end
	-- the nearest you can measure first; then vendor, gather, drop
	for i, src in ipairs(out) do src.order = i end
	table.sort(out, function(x, y)
		local dx, dy = x.place and x.place[4], y.place and y.place[4]
		if (dx ~= nil) ~= (dy ~= nil) then return dx ~= nil end
		if dx and dy and dx ~= dy then return dx < dy end
		return x.order < y.order
	end)
	if #out == 0 then
		local quests = Get("Item", "questRewards", item)
		local q = type(quests) == "table" and quests[1]
		if q then out[1] = { kind = "quest", name = Get("Quest", "name", q) } end
	end
	if limited and #out == 0 then out.limited = true end
	return out
end

-- ------------------------------------------------------------ the tooltip
-- The tooltip's table: per source a title, the columns' names, its rows
-- (user, 2026-12-13: "a table with the right columns, each one named").
local DROP_ROWS = 5
-- each row's mob in its colour, the same on the map (ReagentMap.lua)
local MOB_COLORS = { { 1, 0.3, 0.3 }, { 0.35, 0.7, 1 }, { 1, 0.85, 0.2 }, { 0.5, 1, 0.35 }, { 0.85, 0.5, 1 } }
R.DROP_ROWS, R.MOB_COLORS = DROP_ROWS, MOB_COLORS
local function Swatch(c)
	return ("|TInterface\\Buttons\\WHITE8X8:9:9:0:0:8:8:0:8:0:8:%d:%d:%d|t "):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
-- Names no wider than what is under them (user, 2026-12-25): Lvl, %, Dist.
local HEADS = {
	vendor = { { "name", "Vendor" }, { "zone", "Zone" }, { "dist", "Dist" } },
	gather = { { "name", "Node" }, { "rate", "%" }, { "zone", "Zone" }, { "dist", "Dist" } },
	drop = { { "name", "Drop" }, { "levels", "Lvl" }, { "rate", "%" }, { "zone", "Zone" }, { "dist", "Dist" } },
	-- the skill its waters take: the nearest may be too hard yet (user, 2026-12-30)
	-- "Caught in", not "Zone": no drop's table (user, 2026-12-30)
	fish = { { "name", "Caught in" }, { "skill", "Level" }, { "pools", "Spots" }, { "dist", "Dist" } },
	made = { { "name", "Made by" }, { "level", "Level" } },
	caught = { { "name", "Caught by" }, { "level", "Level" } },
	used = { { "name", "Used in" }, { "recipes", "Recipes" }, { "range", "Level" } },
}

-- how far, or the continent's name when it is another one
local function Far(place)
	if not place then return "" end
	-- in the zone itself (a fishing zone you stand in)
	if place[4] and place[4] < 1 then return ns.L and ns.L.HERE or "here" end
	if place[4] then return RA.Distance(place[4]) end
	local zone = RA.ZoneName(place[1]) or ""
	local cont = RA.ContinentName and RA.ContinentName(place[1])
	return cont and cont ~= zone and cont or ""
end

local function Cells(s, row)
	return { name = row.name or "?", levels = row.levels or "", rate = row.rate and R.Percent(row.rate) or "",
		zone = row.place and RA.ZoneName(row.place[1]) or "", dist = Far(row.place),
		pools = row.pools and tostring(row.pools) or "",
		skill = row.skill and RA.LevelText(356, row.skill) or "" }
end

-- { title, heads = { {key, word} }, rows = { {key = text} } } for a source
local function Table(s)
	local list = s.rows or { s }
	local rows = {}
	for i = 1, math.min(#list, DROP_ROWS) do
		rows[i] = Cells(s, list[i])
		if s.kind == "drop" or (s.kind == "fish" and list[i].pools) then
			rows[i].name = Swatch(MOB_COLORS[i]) .. rows[i].name
		end
	end
	local heads, keep = {}, {}
	for _, h in ipairs(HEADS[s.kind]) do
		for _, r in ipairs(rows) do if r[h[1]] ~= "" then keep[h[1]] = true break end end
		if keep[h[1]] or h[1] == "name" then heads[#heads + 1] = h end
	end
	-- no title over it: the first column's name says what it is (user,
	-- 2026-12-13: "the name is there, why say Vendor twice")
	if s.kind == "drop" and (s.count or 0) > 1 then
		heads[1] = { "name", HEADS.drop[1][2] .. " (" .. T.KINDS:format(s.count) .. ")" }
	end
	return { heads = heads, rows = rows }
end

-- The recipe that makes a reagent: { prof, skill, spell, creates }; nil: none.
-- Of several the one of the lowest skill, a transmute only if there is no other.
local madeBy
local function MadeBy(item)
	if not madeBy then
		madeBy = {}
		local function Before(a, b)
			if (a.prof == 171) ~= (b.prof == 171) then return b.prof == 171 end
			return (a.skill or 0) < (b.skill or 0)
		end
		for prof, list in pairs(ns.Catalog or {}) do
			for _, r in ipairs(list) do
				if r.creates and r.spell then
					local e = { prof = prof, skill = r.skill, spell = r.spell, creates = r.creates }
					local old = madeBy[r.creates]
					if not old or Before(e, old) then madeBy[r.creates] = e end
				end
			end
		end
	end
	local e = madeBy[item]
	if not e then return nil end
	-- cooked food too (user, 2026-12-30)
	if e.prof == 185 then return e end
	-- else reagents only, not every potion and boot (what the game calls one too)
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	return (IsReagentClass(item) or info and select(17, info(item))) and e or nil
end

-- How it is made (user, 2026-12-26: "which profession, what skill, which
-- reagents, how many of each and their price"): one's price, as the
-- profession window has it (ReagentCost.lua). In the window of a Ctrl-click
-- (user, 2026-12-28); the tooltip has only who makes it (MadeTable).
function R.HowMade(item)
	local e = MadeBy(item)
	if not e then return end
	local parts, list = R.Parts(e.spell, e.creates), {}
	for i, r in ipairs(parts and parts.reagents or {}) do
		list[i] = { item = r[1], count = r[2], price = RA.ReagentPrice and RA.ReagentPrice(r[1]) }
	end
	return { prof = e.prof, skill = e.skill, spell = e.spell, reagents = list }
end

-- A profession's icon and name: yours white, another grey.
local function ProfCell(prof, mine)
	local icon, name = RA.ProfessionIcon(prof), RA.ProfessionName(prof)
	return (icon and "|T" .. icon .. ":14|t " or "") .. (mine and name or GREY .. name .. "|r")
end
-- Which profession makes it and from what skill, red till yours is there
-- (user, 2026-12-30: over "Used in").
local function MadeTable(e)
	return { heads = HEADS.made, rows = { { name = ProfCell(e.prof, RA.Skills()[e.prof] ~= nil),
		level = RA.LevelText(e.prof, math.max(e.skill or 1, 1)) } } }
end

-- A fish: caught by Fishing, as "Made by" (user, 2026-12-30: for every fish),
-- from the skill the easiest of its waters take. Not a local: 200 of them.
function R.CaughtTable(item)
	local zones, lo = FishZones(item), nil
	if not zones then return end
	for _, map in ipairs(zones) do
		local need = not TheirCity(map) and ns.FishSkill and ns.FishSkill[map]
		if need and (not lo or need < lo) then lo = need end
	end
	return { heads = HEADS.caught, rows = { { name = ProfCell(356, RA.Skills()[356] ~= nil),
		level = lo and RA.LevelText(356, lo) or "" } } }
end

-- What it goes into, a profession a row (user, 2026-12-28): how many recipes,
-- from which skill to which. Yours first and white, the others grey.
local function UsedTable(used)
	local rows = {}
	for i, g in ipairs(used) do
		-- no line of its own between yours and the others (user, 2026-12-28)
		rows[i] = { name = ProfCell(g.prof, g.mine),
			recipes = tostring(#g.recipes), range = R.Range(g) }
	end
	return { heads = HEADS.used, rows = rows }
end

-- The cells sit on blank lines the tooltip keeps for them; they go when it
-- hides or is cleared.
local GAP = 10   -- between columns: twice PADX, the same room in each
local function Unwide(tip)
	-- what the number by the item's name takes stays (Bag Assistant)
	local least = AssistantTipTable and AssistantTipTable.Least and AssistantTipTable.Least(tip) or 0
	if tip.raWide and tip.SetMinimumWidth then tip:SetMinimumWidth(least > 0 and least + 20 or 0) end
	tip.raWide = nil
	if tip.raBg and tip.raBg:IsShown() then
		tip.raBg:Hide()
		-- the frame gold still where the small table of prices is
		local prices = AssistantTipTable and AssistantTipTable.Width and AssistantTipTable.Width(tip) or 0
		if prices == 0 and tip.NineSlice and tip.NineSlice.SetBorderColor then tip.NineSlice:SetBorderColor(1, 1, 1, 1) end
	end
end

local function Pool(tip)
	if not tip.raCells then
		tip.raCells, tip.raUsed = {}, 0
		tip.raTex, tip.raTexUsed = {}, 0
		local function Clear()
			for _, fs in ipairs(tip.raCells) do fs:Hide() end
			for _, tx in ipairs(tip.raTex) do tx:Hide() end
			tip.raUsed, tip.raTexUsed = 0, 0
			for _, th in ipairs(tip.raThin or {}) do th[1]:SetFontObject(th[2] or GameTooltipText) end
			tip.raThin = nil
			tip.raStale = true
		end
		tip.raClear = Clear
		-- its width and background stay while it is only set again (the same
		-- item, refreshed): they go when it hides, or when what it shows next
		-- has no table (Unwide, after our post-call)
		tip:HookScript("OnHide", function()
			Clear()
			Unwide(tip)
		end)
		if tip:HasScript("OnTooltipCleared") then tip:HookScript("OnTooltipCleared", Clear) end
	end
	return tip
end

local function NewCell(tip)
	tip.raUsed = tip.raUsed + 1
	local fs = tip.raCells[tip.raUsed]
	if not fs then
		fs = tip:CreateFontString(nil, "ARTWORK", "GameTooltipText")
		tip.raCells[tip.raUsed] = fs
	end
	fs:ClearAllPoints()
	fs:Show()
	return fs
end

local function NewTex(tip, r, g, b, a, layer)
	tip.raTexUsed = tip.raTexUsed + 1
	local tx = tip.raTex[tip.raTexUsed]
	if not tx then
		tx = tip:CreateTexture(nil, "BORDER")
		tip.raTex[tip.raTexUsed] = tx
	end
	tx:SetDrawLayer(layer or "BORDER")
	tx:SetColorTexture(r, g, b, a)
	tx:ClearAllPoints()
	tx:Show()
	return tx
end

-- The table's look: the head on a dark band, a line between columns and
-- between rows, a frame round it (user, 2026-12-13: "a table, literally").
local PADX = 5
local LINE = { 0.12, 0.22, 0.25, 1 }
local function Grid(tip, firstLine, lastLine, x, total, offset)
	local top, bottom = firstLine, lastLine
	local L, R = offset - PADX, offset + total + PADX
	local function HLine(anchor, point, y)
		local tx = NewTex(tip, LINE[1], LINE[2], LINE[3], LINE[4], "ARTWORK")
		tx:SetHeight(1)
		tx:SetPoint("LEFT", anchor, point, L, y)
		tx:SetWidth(R - L)
	end
	-- the head's band
	local band = NewTex(tip, 0.060, 0.125, 0.160, 1, "BORDER")
	band:SetPoint("TOPLEFT", top, "TOPLEFT", L, 1)
	band:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", L, -1)
	band:SetWidth(R - L)
	-- rows: above the first, under each
	HLine(top, "TOPLEFT", 1)
	local i = top
	while true do
		HLine(i, "BOTTOMLEFT", -1)
		if i == bottom then break end
		i = i.raNext
	end
	-- columns: the frame's sides and a line between each two
	local edges = { L }
	for ci = 2, #x do edges[#edges + 1] = x[ci] - GAP / 2 end
	edges[#edges + 1] = R
	for _, ex in ipairs(edges) do
		local tx = NewTex(tip, LINE[1], LINE[2], LINE[3], LINE[4], "ARTWORK")
		tx:SetWidth(1)
		tx:SetPoint("TOPLEFT", top, "TOPLEFT", ex, 1)
		tx:SetPoint("BOTTOMLEFT", bottom, "BOTTOMLEFT", ex, -1)
	end
end

-- lay a table's cells on its lines, from line `first`; its width back
-- A line a few pixels high: the gap under a table.
local thinFont
local function Thin(tip, n)
	local fs = _G[tip:GetName() .. "TextLeft" .. n]
	if not fs then return end
	if not thinFont and CreateFont then
		thinFont = CreateFont("RecipeAssistantThinFont")
		thinFont:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 3, "")
	end
	if not thinFont then return end
	tip.raThin = tip.raThin or {}
	tip.raThin[#tip.raThin + 1] = { fs, fs:GetFontObject() }
	fs:SetFontObject(thinFont)
end

-- A row's line, a little higher than its words (user, 2026-12-28: neat tables)
local rowFont
local function Row(tip, n)
	local fs = _G[tip:GetName() .. "TextLeft" .. n]
	if not (fs and CreateFont) then return end
	if not rowFont then
		rowFont = CreateFont("RecipeAssistantRowFont")
		local file, size
		if GameTooltipText then file, size = GameTooltipText:GetFont() end
		rowFont:SetFont(file or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", (size or 12) + 4, "")
	end
	tip.raThin = tip.raThin or {}
	tip.raThin[#tip.raThin + 1] = { fs, fs:GetFontObject() }
	fs:SetFontObject(rowFont)
end

-- A hint's line in small grey letters (user, 2026-12-13: "small grey,
-- unobtrusive"): its own font put back when the tooltip clears, as Thin's
local function Small(tip, n)
	local fs = _G[tip:GetName() .. "TextLeft" .. n]
	if not (fs and GameTooltipTextSmall) then return end
	tip.raThin = tip.raThin or {}
	tip.raThin[#tip.raThin + 1] = { fs, fs:GetFontObject() }
	fs:SetFontObject(GameTooltipTextSmall)
end

-- A line as large as the tooltip's first
local function Heading(tip, n)
	local fs = _G[tip:GetName() .. "TextLeft" .. n]
	if not (fs and GameTooltipHeaderText) then return end
	tip.raThin = tip.raThin or {}
	tip.raThin[#tip.raThin + 1] = { fs, fs:GetFontObject() }
	fs:SetFontObject(GameTooltipHeaderText)
end

-- Not see-through while it holds a table (user, 2026-12-13: "I see what
-- is under it"): a solid layer of our own under its text, inside its edge;
-- Forever paints the tooltip's own background again after us.
local function Opaque(tip)
	if not tip.raBg then
		tip.raBg = tip:CreateTexture(nil, "BACKGROUND", nil, 7)
		tip.raBg:SetPoint("TOPLEFT", tip, "TOPLEFT", 3, -3)
		tip.raBg:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -3, 3)
	end
	-- the ground and the frame's gold of our windows, not the game's blue
	-- (user, 2026-12-28)
	tip.raBg:SetColorTexture(0.020, 0.071, 0.098, 1)
	tip.raBg:Show()
	if tip.NineSlice and tip.NineSlice.SetBorderColor then tip.NineSlice:SetBorderColor(0.76, 0.54, 0.16, 1) end
end

-- The coins of a column under each other, gold, silver, copper, in every table of
-- ours (user, 2026-12-28: not each sum just at the right). Each coin with its number
-- is a text of its own, ending at a place of its own from the cell's right edge: in
-- one text, with gaps in it, they were off by a few pixels, as the game does not
-- draw a gap as wide as it says (user, 2026-12-28: "why do the coins float?"). A
-- place has the room of two digits, the widest ones: "1 8", not "1 08". A lesser
-- coin that is not there is a 0, down to the copper.
-- A cell must end at its column's right edge; its text is the last coin's, the
-- others hang on it and go as it does, until it is given another text.
local UNITS = { "Gold", "Silver", "Copper" }
local coined = setmetatable({}, { __mode = "k" })   -- cell -> { text, width, used, parts }
local ruler
local twoWide = {}   -- by font: the widest two digits
local function Ruler(of)
	if not ruler then
		ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		ruler:Hide()
	end
	local file, size, flags = of:GetFont()
	if file then ruler:SetFont(file, size, flags) end
	local function W(text)
		ruler:SetText(text)
		return ruler:GetStringWidth()
	end
	local key = ("%s %s %s"):format(tostring(file), tostring(size), tostring(flags))
	if not twoWide[key] then
		local most = 0
		for d = 0, 9 do most = math.max(most, W(d .. d)) end
		twoWide[key] = most
	end
	return W, twoWide[key]
end
-- A sum's numbers and coins, what is before them (a minus) and its colour.
local function Split(text)
	if not (text and text:find("MoneyFrame", 1, true)) then return end
	local sum, from, to = { icon = {} }, nil, nil
	for i, unit in ipairs(UNITS) do
		local a, b, n, icon = text:find("(%d+)(|T[^|]-UI%-" .. unit .. "Icon[^|]*|t)")
		if a then
			from, to = from or a, b
			sum.lead = sum.lead or i
			sum[i], sum.icon[i] = n, icon
		end
	end
	if not from then return end
	sum.before, sum.after = text:sub(1, from - 1), text:sub(to + 1)
	-- goods and money: a text like any other, from the column's left. As part of the
	-- sum they pushed every sum of the column away from its head (user, 2026-12-28)
	if sum.before:find("|T", 1, true) then return end
	local color, rest = sum.before:match("^(|c%x%x%x%x%x%x%x%x)(.*)$")
	if color and sum.after == "|r" then sum.color, sum.before, sum.after = color, rest, "" end
	return sum
end
-- The column's sums by its texts, its coins, and how far from the right each ends.
-- A number's place is as wide as the widest there (user, 2026-12-28: a column of
-- 0s stood off its coins); alone: a cell lined up by itself, its column's others
-- unknown, so any two digits.
local function Plan(texts, of, alone)
	local sums, icon, any = {}, {}, false
	for k, text in ipairs(texts) do
		local sum = Split(text)
		sums[k] = sum or false
		for i, coin in pairs(sum and sum.icon or {}) do icon[i], any = coin, true end
	end
	if not any then return end
	for i = 2, #UNITS do
		icon[i] = icon[i] or icon[i - 1] and icon[i - 1]:gsub("UI%-%a+Icon", "UI-" .. UNITS[i] .. "Icon") or nil
	end
	local W, two = Ruler(of)
	local at, last, x = {}, nil, 0
	for i = #UNITS, 1, -1 do
		if icon[i] then
			at[i], last = x, last or i
			local most = alone and two or 0
			for _, sum in ipairs(alone and {} or sums) do
				if sum and sum.lead <= i then most = math.max(most, W(sum[i] or "0")) end
			end
			x = x + most + W("00" .. icon[i]) - W("00") + W("0 0") - W("00")
		end
	end
	local function Text(sum, i)
		local text = (i == sum.lead and sum.before or "") .. (sum[i] or "0") .. icon[i] .. (i == last and sum.after or "")
		return sum.color and sum.color .. text .. "|r" or text
	end
	local function Width(sum) return at[sum.lead] + W(Text(sum, sum.lead)) end
	return sums, at, last, Text, Width, W
end
-- The coins beside a cell's own text as that is now: shown, font, colour, scale.
local function Follow(fs)
	local c = coined[fs]
	if c.used == 0 and c.off then return end
	local on = c.used > 0 and fs:IsShown()
	local scale = fs.GetTextScale and fs:GetTextScale() or 1
	for k, p in ipairs(c.parts) do
		p:SetShown(on and k <= c.used)
		if on and k <= c.used then
			local font = fs:GetFontObject()
			if font then p:SetFontObject(font) else p:SetFont(fs:GetFont()) end
			if p.SetTextScale then p:SetTextScale(scale) end
			p:SetTextColor(fs:GetTextColor())
			p:ClearAllPoints()
			p:SetPoint("RIGHT", fs, "RIGHT", -c.at[k] * scale, 0)
		end
	end
	c.off = c.used == 0
end
local setting = false   -- a cell's text is being set by LineCoins itself
local function Coined(fs)
	local c = coined[fs]
	if c then return c end
	c = { used = 0, parts = {}, at = {} }
	coined[fs] = c
	hooksecurefunc(fs, "SetText", function()
		if setting then return end
		c.text, c.width, c.used = nil, nil, 0
		Follow(fs)
	end)
	for _, how in ipairs({ "Show", "Hide", "SetShown", "SetTextColor", "SetFontObject", "SetFont", "SetTextScale" }) do
		if fs[how] then hooksecurefunc(fs, how, function() Follow(fs) end) end
	end
	return c
end
-- A column's cells, all of one font. texts: others of the same column, not shown
-- now; alone: one cell of a column whose others aren't given (Plan).
function R.LineCoins(cells, texts, alone)
	if not cells[1] then return end
	local all = {}
	for k, fs in ipairs(cells) do all[k] = coined[fs] and coined[fs].text or fs:GetText() or "" end
	for _, text in ipairs(texts or {}) do all[#all + 1] = text end
	local sums, at, last, Text, Width = Plan(all, cells[1], alone)
	if not sums then return end
	for k, fs in ipairs(cells) do
		local sum = sums[k]
		if sum then
			local c = Coined(fs)
			c.text, c.width, c.used, c.lead = all[k], Width(sum), 0, sum.lead
			for i = sum.lead, last - 1 do
				if at[i] then
					c.used = c.used + 1
					local p = c.parts[c.used]
					if not p then
						p = fs:GetParent():CreateFontString(nil, "OVERLAY", "GameFontHighlight")
						local layer, level = fs:GetDrawLayer()
						if layer then p:SetDrawLayer(layer, level) end
						p:SetWordWrap(false)
						p:SetJustifyH("RIGHT")
						c.parts[c.used] = p
					end
					c.at[c.used] = at[i]
					p.sum = Text(sum, i)
				end
			end
			setting = true
			fs:SetText(Text(sum, last))
			setting = false
			c.off = false
			Follow(fs)
			for n = 1, c.used do c.parts[n]:SetText(c.parts[n].sum) end   -- its font is there now
		end
	end
end
-- A column's sums all of the same coins and as many digits, 0s where a sum has fewer:
-- 20 00 over 04 50, so that none is moved from the left nor has a gap in it (user,
-- 2026-12-29). Before LineCoins.
function R.Zeros(cells)
	local sums, lead, digits, coin = {}, #UNITS, {}, nil
	for k, fs in ipairs(cells) do
		local sum = Split(coined[fs] and coined[fs].text or fs:GetText())
		sums[k] = sum or false
		if sum then
			lead = math.min(lead, sum.lead)
			for i in ipairs(UNITS) do digits[i] = math.max(digits[i] or 1, #(sum[i] or "0")) end
			coin = coin or sum.icon[sum.lead]
		end
	end
	for k, fs in ipairs(cells) do
		local sum = sums[k]
		if sum then
			local out = {}
			for i = lead, #UNITS do
				local n = sum[i] or "0"
				out[#out + 1] = ("0"):rep(digits[i] - #n) .. n .. (sum.icon[i] or (coin:gsub("UI%-%a+Icon", "UI-" .. UNITS[i] .. "Icon")))
			end
			local text = sum.before .. table.concat(out, " ") .. sum.after
			fs:SetText(sum.color and sum.color .. text .. "|r" or text)
		end
	end
end
function R.HasCoins(fs) return coined[fs] ~= nil and coined[fs].width ~= nil end
-- How wide a cell's text is, with the coins beside it.
function R.CellW(fs)
	local c = coined[fs]
	if c and c.width then return c.width * (fs.GetTextScale and fs:GetTextScale() or 1) end
	return fs:GetStringWidth() or 0
end
-- The room of each sum of a column (its cells without the head), from the column's
-- left; it ends there, so the coins stand under each other, the widest sum's start
-- under the head. In a column that also has other currencies (Favor, goods) those
-- with no gold go by themselves: 44 silver stood away from the left, where a dearer
-- one's gold is, and the Favor beside at the left (user, 2026-12-28).
function R.SumRoom(cells)
	local mixed, most, room = false, {}, {}
	for _, fs in ipairs(cells) do
		-- a dash alone is no currency, nor the digits of its colour
		if not R.HasCoins(fs) and (fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):find("%d") then mixed = true break end
	end
	for _, fs in ipairs(cells) do
		if R.HasCoins(fs) then
			local kind = mixed and coined[fs].lead or 1
			most[kind] = math.max(most[kind] or 0, math.ceil(R.CellW(fs)))
		end
	end
	for _, fs in ipairs(cells) do
		if R.HasCoins(fs) then room[fs] = most[mixed and coined[fs].lead or 1] end
	end
	return room
end
-- How wide a column of such texts will be. of: a text in its font.
function R.CoinsW(texts, of)
	local sums, _, _, _, Width, W = Plan(texts, of)
	local most = 0
	if not sums then W = Ruler(of) end
	for k, text in ipairs(texts) do
		most = math.max(most, sums and sums[k] and Width(sums[k]) or W(text))
	end
	return math.ceil(most)
end

-- Each column's width, its coins lined up; the table's width back.
local function Columns(t)
	local total, n = 0, #t.heads
	for ci = 1, n do
		local w = 0
		for li = 1, #t.lines do w = math.max(w, R.CellW(t.made[li][ci])) end
		t.widths[ci] = w
		total = total + w + (ci < n and GAP or 0)
	end
	t.need = total + PADX * 2
	return t.need
end
-- column ci's cells of a table, its head's not, added to cells
local function Under(t, ci, cells)
	for li = 2, #t.lines do cells[#cells + 1] = t.made[li][ci] end
	return cells
end

-- Measure: the cells made, each column's width; the table's width back.
local function Measure(tip, t)
	local lines = { t.heads }
	for _, r in ipairs(t.rows) do lines[#lines + 1] = r end
	local widths, made = {}, {}
	for li, line in ipairs(lines) do
		made[li] = {}
		for ci, h in ipairs(t.heads) do
			local fs = NewCell(tip)
			local text = li == 1 and h[2] or line[h[1]]
			fs:SetText(text)
			if li == 1 then fs:SetTextColor(1, 0.80, 0.39) elseif ci == 1 then fs:SetTextColor(1, 1, 1)
			else fs:SetTextColor(0.85, 0.85, 0.85) end
			made[li][ci] = fs
		end
	end
	t.lines, t.made, t.widths = lines, made, widths
	for ci = 1, #t.heads do R.LineCoins(Under(t, ci, {})) end
	return Columns(t)
end

-- The tooltip as wide as the table, inset at each side, and no more. The game
-- adds its own edges to the least width asked for: the table's alone first, the
-- edges too only if it came out narrower.
local function Widen(tip, need, inset)
	local full = need + inset * 2
	-- the game's tooltip can keep its width secret: then as if it were too narrow
	local function Under(w)
		local now = tip:GetWidth()
		return Secret(now) or now < w
	end
	if tip.SetMinimumWidth then
		tip.raWide = true
		tip:SetMinimumWidth(need)
		tip:Show()
		if Under(full - 0.5) then
			tip:SetMinimumWidth(full)
			tip:Show()
		end
	end
	if Under(full) then tip:SetWidth(full) end
end

-- Place, from line `first`: each column as wide as what is in it, no more,
-- also in a wider tooltip (user, 2026-12-25: no empty room in the columns).
-- wide: tables one under another all as wide as the widest (user, 2026-12-28:
-- neat), the names take the room. An item's tables: R.Align first.
-- Equal shares of `wide`; what needs more than its share has what it needs, the
-- others share the rest. The same as in the small table of prices
-- (AssistantTipTable), so that their lines stand under each other.
-- Not a local: the file is at the 200 of them Lua allows.
function R.Share(needs, wide)
	local out, left, n, each = {}, wide, #needs, 0
	repeat
		local again = false
		each = math.floor(left / math.max(n, 1))
		for i, w in ipairs(needs) do
			if not out[i] and w > each then out[i], left, n, again = w, left - w, n - 1, true end
		end
	until not again
	local last = #needs   -- the odd pixels
	for i in ipairs(needs) do
		if not out[i] then out[i], left, last = each, left - each, i end
	end
	out[last] = out[last] + left
	return out
end
-- An item's tables stand on the same two upright lines (user, 2026-12-30: "how
-- to even these columns"): room for the widest first column, the widest last one
-- and the widest middle; with two columns the first one reaches over it.
-- Measured before (Measure).
-- Returns { first, middle, last } they need, { first, last } when all have two
-- columns at most; pair: what the first of two needs; the whole width; and by
-- how many columns a table has what each of them needs (the widest such table's).
function R.Lines(tables)
	local by, most = {}, 0
	for _, t in ipairs(tables) do
		local n = #t.heads
		by[n], most = by[n] or {}, math.max(most, n)
		for ci, w in ipairs(t.widths) do by[n][ci] = math.max(by[n][ci] or 0, w + GAP) end
	end
	local f, m, l, pair, one = 0, nil, 0, 0, 0
	for n, w in pairs(by) do
		if n == 1 then
			one = w[1]
		else
			l = math.max(l, w[n])
			if n == 2 then pair = w[1]
			else
				local mid = 0
				for ci = 2, n - 1 do mid = mid + w[ci] end
				f, m = math.max(f, w[1]), math.max(m or 0, mid)
			end
		end
	end
	if not m then f = pair end
	return { f, m or l, m and l }, pair, math.max(f + (m or 0) + l, pair + l, one), by, most
end
-- The lines are those of the table with the most columns; one with fewer stands
-- on some of them: on the first, then where its columns come out most even
-- (user, 2026-12-30: Level at the far edge, an empty place before it).
-- from: a line of the long one's; the columns' ends chosen, nil: none fit.
function R.OnLines(ends, needs, from)
	local best, least
	local k = #needs
	local function Try(col, line, at, sum, picked)
		if col == k then
			local w = ends[#ends] - at
			if w < needs[col] then return end
			sum = sum + w * w
			if not least or sum < least then
				best, least = { unpack(picked) }, sum
				best[k] = ends[#ends]
			end
			return
		end
		for e = line, #ends - (k - col) do
			local w = ends[e] - at
			if w >= needs[col] then
				picked[col] = ends[e]
				Try(col + 1, e + 1, ends[e], sum + w * w, picked)
			end
			if col == 1 and from then break end   -- the first line is the same in all
		end
		picked[col] = nil
	end
	Try(1, 1, 0, 0, {})
	return best
end
function R.Align(tables, wide)
	local needs, _, _, by, most = R.Lines(tables)
	-- each column as wide as what is in it, the room left over all in the first
	-- one, by the names (user, 2026-12-30, by a drawing: no empty room in Recipes
	-- and Level); so the first of two columns has its room too
	local at = { wide, needs[2], needs[3] }
	for i = 2, #needs do at[1] = at[1] - needs[i] end
	-- on the first line and the last one, the middle shared out
	local function Plain(n)
		if n == 1 then return { wide } end
		if n == 2 then return { wide - at[#at], wide } end
		local mids, x = {}, at[1]
		for ci = 2, n - 1 do mids[ci - 1] = by[n][ci] end
		local ends = { x }
		for i, w in ipairs(R.Share(mids, at[2])) do x = x + w ends[i + 1] = x end
		ends[n] = wide
		return ends
	end
	local ends = { [most] = Plain(most) }
	for n = most - 1, 1, -1 do
		if by[n] and n > 2 then
			ends[n] = R.OnLines(ends[most], by[n], true) or Plain(n)
		elseif by[n] and n == 2 then
			-- on a line of the three columns' if there are such, the evenest too (user,
			-- 2026-12-30: under Used in's Level it left "Caught by" half empty)
			ends[2] = ends[3] and R.OnLines(ends[3], by[2]) or R.OnLines(ends[most], by[2]) or Plain(2)
		elseif by[n] then ends[n] = Plain(n) end
	end
	for _, t in ipairs(tables) do
		local x = 0
		for ci, e in ipairs(ends[#t.heads]) do t.widths[ci], x = e - x - GAP, e end
		t.need = wide
	end
end
local function Place(tip, t, first, offset, wide)
	local name = tip:GetName()
	offset = offset or 0
	local lines, made, widths = t.lines, t.made, t.widths
	local n = #t.heads
	if wide and wide > t.need then
		widths[1] = widths[1] + wide - t.need
	end
	local x, total, room = {}, 0, {}   -- room: of a column's sums of money
	for ci = 1, n do
		room[ci] = R.SumRoom(Under(t, ci, {}))
		x[ci] = total + offset
		total = total + widths[ci] + (ci < n and GAP or 0)
	end
	for li = 1, #lines do
		local anchor = _G[name .. "TextLeft" .. (first + li - 1)]
		anchor.raNext = _G[name .. "TextLeft" .. (first + li)]
		for ci, fs in ipairs(made[li]) do
			-- the text at its column's left, the same way in from its line
			-- (user, 2026-12-13), numbers too (2026-12-28); of the sums the widest,
			-- the others' coins under its coins
			-- a little over its text, in the room before the line: never cut
			fs:SetWidth(widths[ci] + PADX - 1)
			if room[ci][fs] then
				fs:SetJustifyH("RIGHT")
				fs:SetPoint("RIGHT", anchor, "LEFT", x[ci] + room[ci][fs], 0)
			else
				fs:SetJustifyH("LEFT")
				fs:SetPoint("LEFT", anchor, "LEFT", x[ci], 0)
			end
		end
	end
	Grid(tip, _G[name .. "TextLeft" .. first], _G[name .. "TextLeft" .. (first + #lines - 1)], x, total, offset)
end

-- per item, again when you moved or after a while
local cache = {}
-- Counted once when the tooltip comes up for the item, then kept while it
-- stays up, though the game sets it again every moment: nothing counted
-- anew by itself; to see it again, point at the item again (user,
-- 2026-12-13: "I never asked to keep pulling it").
local function Cached(item)
	local c = cache[item]
	if c then
		-- the recipes are read little by little after the login: looked again
		-- till all are (user, 2026-12-28: no "Used in" right after a reload)
		if c.reading then c.used, c.reading = R.UsedIn(item), R.Reading() end
		return c
	end
	local sources = R.Sources(item)
	sources.used, sources.reading = R.UsedIn(item), R.Reading()
	cache[item] = sources
	return sources
end

local shownItem   -- the item whose tooltip carries our lines, for Alt-click
local usedItem    -- the one whose tooltip has recipes to show, for Ctrl-click

-- A reagent by its class, or any item shown from a profession window: the
-- owner or one of its parents is named so (Forever's window is not the old
-- TradeSkillFrame; spring water is a drink, not a reagent; 2026-12-13).
-- The items of the professions, wherever their tooltip shows (bags too;
-- user, 2026-12-13: "the same items as in the professions, nothing else"):
-- what a recipe makes (our catalog), and what a recipe takes, as seen in a
-- profession window (kept for all characters).
local products
function R.Made(item)
	if not products then
		products = {}
		for _, list in pairs(ns.Catalog or {}) do
			for _, r in ipairs(list) do
				if r.creates then products[r.creates] = true end
			end
		end
	end
	return products[item] == true
end
local function Craft(item)
	return R.Made(item) or (RecipeAssistantReagents and RecipeAssistantReagents[item]) or false
end

local function ItemOfLink(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- the open profession window's reagents learned (tradeskills, and the
-- enchanting window where the client has it apart)
local function LearnReagents()
	RecipeAssistantReagents = RecipeAssistantReagents or {}
	local known = RecipeAssistantReagents
	local function scan(count, reagents, link)
		if type(count) ~= "function" then return end
		local okN, n = pcall(count)
		for i = 1, okN and n or 0 do
			local okR, m = pcall(reagents, i)
			for j = 1, okR and m or 0 do
				local okL, l = pcall(link, i, j)
				local id = okL and ItemOfLink(l)
				if id then known[id] = true end
			end
		end
	end
	scan(GetNumTradeSkills, GetTradeSkillNumReagents, GetTradeSkillReagentItemLink)
	scan(GetNumCrafts, GetCraftNumReagents, GetCraftReagentItemLink)
	-- each recipe whole, for the Craft tab: what it makes, how many, from
	-- what. RecipeAssistantCrafts[made item] = { made = n, reagents = { {
	-- item, count }, ... } }
	if type(RecipeAssistantCrafts) ~= "table" then RecipeAssistantCrafts = {} end
	local crafts = RecipeAssistantCrafts
	local okN, n = pcall(GetNumTradeSkills or function() return 0 end)
	for i = 1, okN and n or 0 do
		local okI, _, kind = pcall(GetTradeSkillInfo, i)
		local okM, mlink = pcall(GetTradeSkillItemLink, i)
		local made = okI and kind ~= "header" and okM and ItemOfLink(mlink)
		if made then
			local lo, hi = 1, 1
			if GetTradeSkillNumMade then
				local ok3, a, b = pcall(GetTradeSkillNumMade, i)
				if ok3 then lo, hi = a or 1, b or a or 1 end
			end
			local list, whole = {}, true
			local okR, m = pcall(GetTradeSkillNumReagents, i)
			for j = 1, okR and m or 0 do
				local okL, l = pcall(GetTradeSkillReagentItemLink, i, j)
				local okC, _, _, count = pcall(GetTradeSkillReagentInfo, i, j)
				local id = okL and ItemOfLink(l)
				if id and okC and count then list[#list + 1] = { id, count } else whole = false end
			end
			if whole and list[1] then crafts[made] = { made = (lo + hi) / 2, reagents = list } end
		end
	end
end

local function Relevant(tip, item)
	if IsReagentClass(item) or Craft(item) or FishZones(item) or R.IsUsed(item) then return true end
	local frame = tip.GetOwner and tip:GetOwner()
	for _ = 1, 8 do
		if not frame then break end
		local name = frame.GetName and frame:GetName()
		if type(name) == "string" and (name:find("TradeSkill") or name:find("Reagent") or name:find("Profession")
			or name:find("Craft")) then
			return true
		end
		frame = frame.GetParent and frame:GetParent()
	end
	return false
end

-- The sources only while Alt is held (user, 2026-12-13: they took a lot of
-- room by default); Alt-click still opens the map.
local function AltOnly()
	return IsAltKeyDown and IsAltKeyDown() and not (IsShiftKeyDown and IsShiftKeyDown())
		and not (IsControlKeyDown and IsControlKeyDown())
end

-- Without Alt where the Options say so (user, 2026-12-14: "nobody will hold
-- Alt"): the profession window, the bags.
-- Each on by default; off, back to Alt. Elsewhere (auction house, chat
-- links) still Alt.
local PLACES = {
	{ "tipTrade", { "TradeSkill", "Craft", "Profession" } },
	{ "tipBags", { "ContainerFrame", "BankFrame", "BagAssistantBankView" } },
	-- The addon's own window, its list and the world map's: always (user,
	-- 2026-12-20, 2026-12-24).
	{ true, { "RecipeAssistantFrame", "RecipeAssistantList", "RecipeAssistantUsed", "RecipeAssistantMapPanel" } },
}
local function Always(tip)
	local db = ns.RA and ns.RA.db
	if not db then return false end
	local frame = tip.GetOwner and tip:GetOwner()
	for _ = 1, 8 do
		if not frame then break end
		local name = frame.GetName and frame:GetName()
		if type(name) == "string" then
			for _, p in ipairs(PLACES) do
				for _, word in ipairs(p[2]) do
					if name:find(word) then return p[1] == true or db[p[1]] ~= false end
				end
			end
		end
		frame = frame.GetParent and frame:GetParent()
	end
	return false
end
-- Options' "What a mob drops": on or off, no Alt (user, 2026-12-24).
local function MobsOn()
	local db = ns.RA and ns.RA.db
	return db and db.mobDrops == true
end

function R.OnTooltipItem(tip, item)
	if not item then return end
	local made = MadeBy(item)
	-- food that goes into nothing: only who cooks it, not where to buy it
	local relevant = Relevant(tip, item)
	if not (relevant or made and made.prof == 185) then return end
	local sources = relevant and Cached(item) or {}
	local used = sources.used
	local recipes = used or made
	-- what the window of a Ctrl-click has for this one (user, 2026-12-30)
	local ctrl = made and (used and T.CTRL_BOTH or T.CTRL_MADE) or T.CTRL
	if not (sources[1] or sources.limited or recipes) then return end
	if not tip:GetName() then return end
	if recipes and tip == GameTooltip then usedItem = item end
	Pool(tip)
	local function Hint(line)
		tip:AddLine(GREY .. line .. "|r", 1, 1, 1)
		Small(tip, tip:NumLines())
	end
	-- without Alt only how to see them (user, 2026-12-13: "you can't guess
	-- Alt")
	if not (AltOnly() or Always(tip)) then
		Hint(recipes and T.HOLD_ALT .. "    " .. ctrl or T.HOLD_ALT)
		tip:Show()
		return
	end
	-- apart from the game's own lines (user, 2026-12-13); right under the small
	-- table of prices (Auction House Assistant, Bag Assistant) less room does
	local under = AssistantTipTable and AssistantTipTable.IsLast(tip)
	tip:AddLine(" ")
	if under then Thin(tip, tip:NumLines()) end
	local tables, shown = {}, 0
	-- not blank at the tooltip's end: it leaves blank lines out of its height
	local function Gap()
		tip:AddLine("\194\160")
		Thin(tip, tip:NumLines())
	end
	local function Add(t)
		t.first = tip:NumLines() + 1
		for _ = 0, #t.rows do
			tip:AddLine(" ")
			Row(tip, tip:NumLines())
		end
		Gap()
		tables[#tables + 1] = t
	end
	-- who makes it, where it goes, where it comes from under that; what a click does
	-- right under the table it is about (user, 2026-12-28)
	local from = sources[1] or sources.limited
	local reading = sources.reading and not used and IsReagentClass(item)
	if made then Add(MadeTable(made)) end
	if used then Add(UsedTable(used)) elseif reading then tip:AddLine(GREY .. T.READING .. "|r", 1, 1, 1) end
	if recipes then Hint(ctrl) end
	if (recipes or reading) and from then Gap() end
	-- who catches it, right over where (user, 2026-12-30: down there, not on top)
	local caught = R.CaughtTable(item)
	if caught then Add(caught) end
	local place = sources[1] and sources[1].place
	for i, s in ipairs(sources) do
		if shown < 2 then
			shown = shown + 1
			if s.kind == "quest" then
				tip:AddLine(GOLD .. T.QUEST .. ":|r " .. (s.name or "?"), 1, 1, 1)
			elseif HEADS[s.kind] then
				Add(Table(s))
			end
			-- a vein is no use without Mining (user, 2026-12-28)
			local lacks = s.kind == "gather" and R.Lacks(item)
			if lacks then
				tip:AddLine("|cffff4040" .. T.NEEDS:format(lacks) .. "|r", 1, 1, 1)
				Small(tip, tip:NumLines())
			end
			-- the click goes to the first one's place
			if i == 1 and place then
				Hint(T.ALT)
				if sources[2] then Gap() end
			end
		end
	end
	if sources.limited then tip:AddLine(GREY .. T.LIMITED .. "|r", 1, 1, 1) end
	if place and tip == GameTooltip then shownItem = item end
	tip:Show()
	-- all as wide as the widest, the small one of prices too
	local prices = AssistantTipTable and AssistantTipTable.Fit and AssistantTipTable
	local need = 0
	for _, t in ipairs(tables) do Measure(tip, t) end
	-- the prices' columns stand on the same lines as those of the tables under
	-- them (user, 2026-12-30, by a drawing)
	local all, own = { unpack(tables) }, nil
	local columns = tables[1] and prices and prices.Needs and prices.Needs(tip)
	if columns then
		own = { heads = columns, widths = {} }
		for i, w in ipairs(columns) do own.widths[i] = w - GAP end
		all[#all + 1] = own
	end
	if tables[1] then need = select(3, R.Lines(all)) end
	if need > 0 and prices then need = math.max(need, prices.Width(tip), prices.Least and prices.Least(tip) or 0) end
	if need > 0 then R.Align(all, need) end
	if own then
		for i, w in ipairs(own.widths) do own.widths[i] = w + GAP end
	end
	local left = _G[tip:GetName() .. "TextLeft1"]
	local inset = left and left:GetLeft() and tip:GetLeft() and (left:GetLeft() - tip:GetLeft()) or 10
	-- wide enough for the table, also when another addon adds a line later
	if need > 0 then
		if prices then prices.Fit(tip, need, own and own.widths) end
		Widen(tip, need, inset)
	end
	if #tables > 0 then
		tip.raStale = false
		Opaque(tip)
		-- its frame on the line the text above starts from
		-- (user, 2026-12-13: "the same indent as the text above")
		for _, t in ipairs(tables) do Place(tip, t, t.first, PADX, need) end
	end
end

-- the best place to go for an item: the first source with a place
function R.Target(item)
	for _, s in ipairs(Cached(item)) do
		if s.place then return s end
	end
end

R.Spawns = Spawns
R.Levels = Levels
R.Get = Get

-- A link to where one can go: the line of chat being written, the auction house's
-- search, else a new line of chat (user, 2026-12-28: "goes neither into the chat nor
-- the auction"). The game itself puts only an item's into the search, not an
-- enchant's (its name goes there then), and opens no line of chat.
-- tried: the game has had its go already.
function R.Link(link, name, tried)
	local Insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
	if not tried and link and Insert and Insert(link) then return end
	-- Auctionator's own tab has searched for it by now
	if AuctionatorShoppingFrame and AuctionatorShoppingFrame:IsVisible() then return end
	local ah = AuctionHouseFrame
	if name and ah and ah:IsVisible() and ah.SetSearchText and ah:SetSearchText(name) then return end
	local Open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
	if not (link and Insert and Open) then return end
	Open()   -- what was written there stays
	Insert(link)
end

-- Alt-click: the map opened there, the source's spawns on it (a drop: the
-- table's mobs in their colours); the same item again, or a
-- right-click on a dot: they go.
function R.Go(item)
	local map = ns.ReagentMap
	-- the same item again: the dots go (user, 2026-12-13)
	if item and map and map.Item() == item then
		map.Clear()
		return true
	end
	local s = item and R.Target(item)
	if not s then return false end
	-- a fish with no school spots known: no waypoint, no map, only the zones
	-- whose waters give it, nearest first (user, 2026-12-13: "it says it is
	-- on the map and I see nothing"; a zone's edge was marked)
	if s.kind == "fish" and s.rows then
		local pooled
		for _, row in ipairs(s.rows) do if row.pools then pooled = row break end end
		if not pooled then
			local names = {}
			for k = 1, math.min(5, #s.rows) do names[#names + 1] = s.rows[k].name end
			local name = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(item)) or ("item " .. item)
			print(("|cffffd100%s|r: %s"):format(RA.TITLE, T.FISH_IN:format(name, table.concat(names, ", "))))
			return true
		end
		-- the waypoint at a school's spot, not at a zone's edge
		s.place, s.name = pooled.place, pooled.name
	end
	-- the waypoint there, so the arrow points at what you Alt-clicked last
	-- (user, 2026-12-13), and the map with the dots; the game's own marker is
	-- kept off a map that shows our dots ("that marker is plainly too much")
	RA.Waypoint(s.place[1], s.place[2], s.place[3], s.name, true)
	if map then map.Show(item, s) end
	return true
end

local function ItemOf(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- ------------------------------------------------------------ a mob's loot
-- What a mob drops for any profession, in its tooltip: trade goods and
-- recipes, with the chance where Wowhead's (QuestieDB's) has it (user,
-- 2026-12-13: "what drops for the professions, with the chance; no slop").
-- Gathered once, a few seconds after login, a little at a time; then only
-- read.
local loot = {}   -- npc -> { [item] = chance or false }
local function AddLoot(npc, item, chance)
	local t = loot[npc]
	if not t then t = {} loot[npc] = t end
	if not t[item] then t[item] = chance or false end
end
-- Forever has only the new C_Item ones (user, 2026-12-13: no Murloc Eye)
local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function ProfItem(item)
	if not Instant then return false end
	local classID = select(6, Instant(item))
	return classID == 7 or classID == 9   -- trade goods, recipes
end
-- a list worked through a little at a time, then `done`
-- a list done a part each frame (wait: seconds between parts, 0 the next
-- frame), then done()
local function Steps(list, per, fn, done, wait)
	local at = 1
	local function Batch()
		for k = at, math.min(at + per - 1, #list) do fn(list[k]) end
		at = at + per
		if at <= #list then C_Timer.After(wait or 0.1, Batch) elseif done then done() end
	end
	Batch()
end

local WORLD_DROP = 80   -- dropped by more mobs than this: a world drop, left out
local function GatherLoot()
	-- forever-db's drops of WoW Forever first, chances and all; the other
	-- sources only for what it has not (user, 2026-12-13)
	local covered = {}
	for item, d in pairs(ns.Drops or {}) do
		if ProfItem(item) then
			covered[item] = true
			for i = 1, #d - 1, 2 do AddLoot(d[i], item, d[i + 1] > 0 and d[i + 1] / 100 or nil) end
		end
	end
	R.covered = covered
	-- forever-db's mobs in their zones now, before Wowhead's chances are read
	R.IndexZones()
	Rate(0, 0)   -- Wowhead's chances read in
	for item, npcs in pairs(rates or {}) do
		if type(npcs) == "table" and not covered[item] and ProfItem(item) then
			for npc, chance in pairs(npcs) do AddLoot(npc, item, chance) end
		end
	end
	-- the recipes that drop, from the catalog: QuestieDB's mobs for each
	local teach, seen = {}, {}
	for _, list in pairs(ns.Catalog or {}) do
		for _, recipe in ipairs(list) do
			local id = recipe.teach
			if id and not seen[id] and not covered[id] then
				for _, src in ipairs(recipe.source or {}) do
					if src == "drop" then seen[id] = true teach[#teach + 1] = id break end
				end
			end
		end
	end
	local function Teach(id)
		local npcs = Get("Item", "npcDrops", id)
		local byNpc = rates and rates[id]
		-- a world drop (QuestieDB lists every mob of its levels) only with
		-- Wowhead's chance: else it is on nearly every mob, noise
		local few = type(npcs) == "table" and #npcs <= 20
		for _, npc in ipairs(type(npcs) == "table" and npcs or {}) do
			local chance = byNpc and byNpc[npc]
			if chance or few then AddLoot(npc, id, chance) end
		end
	end
	-- every trade good QuestieDB knows a mob for, its chance unknown (user,
	-- 2026-12-13: "add them; we will count ourselves")
	local db = DB()
	local okIds, all = pcall(function() return db and db.Item and db.Item.GetAllIds and db.Item.GetAllIds() end)
	all = okIds and type(all) == "table" and all or {}
	local goods, leather = {}, {}
	local function Pick(id)
		local _, _, _, _, _, class, sub = Instant(id)
		if class == 7 and sub == 6 then leather[#leather + 1] = id end   -- leather and hides: Skinning's
		if not covered[id] and not (rates and rates[id]) and ProfItem(id) and class == 7 then goods[#goods + 1] = id end
	end
	local function Good(id)
		local npcs = Get("Item", "npcDrops", id)
		if type(npcs) == "table" and #npcs > 0 and #npcs <= WORLD_DROP then
			for _, npc in ipairs(npcs) do AddLoot(npc, id, nil) end
		end
	end
	-- the zones of forever-db's mobs at once: the map's list has them in a
	-- few seconds, not after the whole scan (user, 2026-12-13: "empty, one
	-- may think it does not work"); the scan's mobs are put in after
	R.IndexZones(function()
	Steps(teach, 25, Teach, function()
		Steps(all, 2000, Pick, function()
			R.goodsCount = #goods
			R.leather = leather
			-- cloth: QuestieDB names no mob for it; the cloth list's camps
			-- (humanoid, undead, of its levels), the chance unknown (user,
			-- 2026-12-13: a Rot Hide Gnoll showed nothing, its Linen left out)
			for item, npcs in pairs(ns.ClothMobs or {}) do
				if not covered[item] then
					for _, npc in ipairs(npcs) do AddLoot(npc, item, nil) end
				end
			end
			Steps(goods, 40, Good, function() R.IndexZones() end)
		end, 0)
	end)
	end)
end

-- ------------------------------------------------------------ your own counts
-- What you killed and what it dropped (user, 2026-12-13: "count it
-- ourselves, by what was killed and what dropped"): a kill when the combat
-- log says you or your pet dealt its death; a drop when you loot that
-- corpse or roll on its item. Quest items are not kept. RecipeAssistantLoot[npc] =
-- { k = kills, [item] = corpses it was on }.
local OWN_MIN = 5   -- kills before your own chance is shown
local killed, counted = {}, {}   -- this session: guid -> npc; guid..item -> true
local lastKill   -- { guid, npc, at }: the kill a loot roll is put down to
local zonesIndexed = false
local lootByMap = {}
local function Own()
	if type(RecipeAssistantLoot) ~= "table" then RecipeAssistantLoot = {} end
	return RecipeAssistantLoot
end
local function NpcOf(guid)
	if Secret(guid) or type(guid) ~= "string" or strsplit("-", guid) ~= "Creature" then return nil end
	return tonumber((select(6, strsplit("-", guid))))
end
local function OwnChance(npc, item)
	local d = Own()[npc]
	-- never seen drop yet: not 0%, unknown (a rare recipe)
	if d and (d.k or 0) >= OWN_MIN and (d[item] or 0) > 0 then return d[item] / d.k * 100 end
end
R.OwnChance = OwnChance

-- Your target died, and it was yours (not tapped by another): a kill. The
-- combat log is closed to addons on this client: registering for it was
-- blocked (user, 2026-12-13: the popup right after a reload).
local function OnKill()
	if not (UnitExists("target") and UnitIsDead("target")) then return end
	if UnitIsTapDenied and UnitIsTapDenied("target") then return end
	local dst = UnitGUID("target")
	local npc = NpcOf(dst)
	if not npc or killed[dst] then return end
	killed[dst] = npc
	lastKill = { guid = dst, npc = npc, at = GetTime() }
	local d = Own()[npc]
	if not d then d = { k = 0 } Own()[npc] = d end
	d.k = d.k + 1
end

-- One item seen on one corpse: counted once. Every item but quest items
-- (user, 2026-12-14: "it does not add what dropped"): the profession ones
-- to the mob's table and the map, the others to its other drops.
local function Seen(guid, npc, item)
	if counted[guid .. ":" .. item] then return end
	if not Instant then return end
	local classID = select(6, Instant(item))
	if classID == nil or classID == 12 then return end
	counted[guid .. ":" .. item] = true
	local d = Own()[npc]
	d[item] = (d[item] or 0) + 1
	if not (classID == 7 or classID == 9) then return end
	-- a mob or a drop our data had not: on the map from now
	local new = not loot[npc]
	AddLoot(npc, item, nil)
	if new and zonesIndexed then
		local area = Get("Npc", "zoneID", npc)
		local map = area and MapOf(area)
		if map then
			lootByMap[map] = lootByMap[map] or {}
			table.insert(lootByMap[map], npc)
		end
	end
end

local function OnLoot()
	if not (GetNumLootItems and GetLootSourceInfo) then return end
	for slot = 1, GetNumLootItems() do
		local link = GetLootSlotLink and GetLootSlotLink(slot)
		local item = link and tonumber(link:match("item:(%d+)"))
		if item then
			local src = { GetLootSourceInfo(slot) }
			for k = 1, #src, 2 do
				local guid = src[k]
				local npc = not Secret(guid) and guid and killed[guid]
				if npc then Seen(guid, npc, item) end
			end
		end
	end
end

-- A roll on an item (group loot): the corpse is not ours to open, so no
-- loot window; it is put down to the dead mob you target, else to your
-- last kill of the last minute (user, 2026-12-14: Tigerseye rolled on a
-- Pyrewood Leatherworker looted by another).
local function OnRoll(rollID)
	local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
	local item = link and tonumber(link:match("item:(%d+)"))
	if not item then return end
	local guid = UnitExists("target") and UnitIsDead("target") and UnitGUID("target")
	if Secret(guid) then guid = nil end
	local npc = guid and killed[guid]
	if not npc and lastKill and GetTime() - lastKill.at < 60 then guid, npc = lastKill.guid, lastKill.npc end
	if npc then Seen(guid, npc, item) end
end
R.OnKill, R.OnLoot, R.OnRoll = OnKill, OnLoot, OnRoll

-- each mob with loot by the map of its zone, once, a little at a time
-- Each mob put in its zone once; a call does the ones not yet in, then
-- done(). The zones forever-db's file gives at once (nothing worked out:
-- user, 2026-12-13, "not loading in front of the player"); the others
-- asked of QuestieDB, 300 a frame.
local zoned = {}
local function InZone(map, npc)
	lootByMap[map] = lootByMap[map] or {}
	table.insert(lootByMap[map], npc)
end
function R.IndexZones(done)
	local npcs, given = {}, ns.DropZones or {}
	for npc in pairs(loot) do
		if not zoned[npc] then
			zoned[npc] = true
			local maps = given[npc]
			if maps then
				for _, map in ipairs(maps) do InZone(map, npc) end
			else
				npcs[#npcs + 1] = npc
			end
		end
	end
	-- the map's list right away
	zonesIndexed = true
	R.zonesIndexed = true
	if ns.Pins and ns.Pins.AfterIndex then pcall(ns.Pins.AfterIndex) end
	if #npcs == 0 then
		if done then done() end
		return
	end
	local at = 1
	local function Batch()
		for i = at, math.min(at + 299, #npcs) do
			local npc = npcs[i]
			local area = Get("Npc", "zoneID", npc)
			local map = area and MapOf(area)
			if map then InZone(map, npc) end
		end
		at = at + 300
		if at <= #npcs then C_Timer.After(0, Batch)
		else
			if ns.Pins and ns.Pins.AfterIndex then pcall(ns.Pins.AfterIndex) end
			if done then done() end
		end
	end
	Batch()
end

local LOOT_LINES = 4
local AH_CUT = 0.95   -- what a sale brings, the auction house's 5% taken

-- money with the game's coin icons (user, 2026-12-13: "coins, not s")
local COIN = {
	g = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t",
	s = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t",
	c = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t",
}
-- whole: with the 0s after its first coin
local function Coins(copper, whole)
	copper = math.floor(copper + 0.5)
	local g, sv, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. COIN.g end
	if sv > 0 or whole and g > 0 then out[#out + 1] = sv .. COIN.s end
	-- also from a gold on: a 0 there is a 0 (LineCoins)
	if c > 0 or whole and out[1] then out[#out + 1] = c .. COIN.c end
	return out[1] and table.concat(out, " ") or ("0" .. COIN.c)
end

-- Auctionator's price from your last scan; Auction House Assistant's move
-- (Market moves): each only when that addon is on, no dependency
local function AhPrice(item)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID) then return nil end
	local ok, v = pcall(api.GetAuctionPriceByItemID, "ProfessionsAssistant", item)
	return ok and type(v) == "number" and v > 0 and v or nil
end
-- What it sells for, one: the lowest, how many are on sale at it, the median,
-- how many at that; the same prices as in its tooltip (user, 2026-12-28).
-- Without Auction House Assistant only the lowest.
local function Market(item)
	local ours = AuctionHouseAssistant_Price
	if ours then
		local ok, median, low, _, nLow, nMedian = pcall(ours, item, (select(2, C_Item.GetItemInfo(item))))
		if ok and low then return low, nLow, median, nMedian end
	end
	local low = AhPrice(item)
	return low and (ours and math.max(1, low - 1) or low) or nil
end
local function AhTrend(item)
	local fn = AuctionHouseAssistant_MarketTrend
	if type(fn) ~= "function" then return nil end
	local ok, t = pcall(fn, item)
	return ok and type(t) == "table" and (t.dir or t.last) and t or nil
end
-- its move, as Market moves writes it: a coloured percent, brighter when the
-- demand moves with it; grey: the last scan alone, a small move or one the
-- scan before did not show (user, 2026-12-24: empty cells looked like no data)
local function TrendText(t)
	if not t then return "" end
	if not t.dir then
		local pct = math.floor(t.last * 100 + 0.5)
		return "|cff999999" .. (pct == 0 and "0%" or ("%+d%%"):format(pct)) .. "|r"
	end
	local pct = math.floor(t.price * 100 + 0.5)
	local c = t.dir > 0 and (t.verdict and "|cff40ff40" or "|cff8fd88f") or (t.verdict and "|cffff4040" or "|cffd88f8f")
	return c .. ("%+d%%"):format(pct) .. "|r"
end
R.Coins, R.AhPrice, R.AhTrend, R.TrendText = Coins, AhPrice, AhTrend, TrendText

-- A mob's profession loot, the likeliest first: { item, chance, price,
-- trend, reagent } each, and what a kill brings on average (reagents only:
-- a recipe's rare chance would make it look better than it is).
function R.MobLoot(npc)
	local t = loot[npc]
	if not t then return nil end
	local list, perKill = {}, 0
	for item, chance in pairs(t) do
		local own = not chance and OwnChance(npc, item)
		local mine = Own()[npc]
		local e = { item = item, chance = chance or own or nil, own = own and true, price = AhPrice(item),
			seen = mine and (mine[item] or 0) > 0,
			trend = AhTrend(item),
			reagent = Instant and select(6, Instant(item)) == 7 }
		if e.reagent and e.chance and e.price then perKill = perKill + e.chance / 100 * e.price * AH_CUT end
		list[#list + 1] = e
	end
	table.sort(list, function(a, b)
		if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
		return a.item < b.item
	end)
	return list, perKill
end

local function ItemLabel(item)
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo   -- Forever has only the new one
	local name, _, quality
	if info then name, _, quality = info(item) end
	name = name or Get("Item", "name", item) or ("#" .. item)
	local icon = Instant and select(5, Instant(item))
	local hex = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] and ITEM_QUALITY_COLORS[quality].hex
		or "|cffffffff"
	return (icon and ("|T" .. icon .. ":14|t ") or "") .. hex .. name .. "|r"
end
R.ItemLabel = ItemLabel

-- a chance as shown: to a tenth; under one "<0.1%", never 0 (user, 2026-12-25)
function R.Percent(c)
	if c >= 0.1 then return ("%.1f%%"):format(c) end
	return "<0.1%"
end

local LOOT_HEADS = { { "name", "Drop" }, { "rate", "%" }, { "price", "Price" }, { "trend", "Trend" } }
-- the table: its columns as the item tooltips' (user, 2026-12-13: "a table,
-- thin borders: the name apart, the price apart, the trend apart")
local function LootTable(list, perKill, title)
	local rows = {}
	-- the likeliest few, and every one you saw drop (user, 2026-12-14)
	for i, e in ipairs(list) do
		if i <= LOOT_LINES or e.seen then rows[#rows + 1] = { name = ItemLabel(e.item),
			-- yours marked *; none known: a dash
			rate = e.chance and (R.Percent(e.chance) .. (e.own and "*" or "")) or "-",
			price = e.price and Coins(e.price) or "", trend = TrendText(e.trend) } end
	end
	-- no "per kill" row (user, 2026-12-13: not needed); the map's coin says it
	-- a column none of its rows has is left out; a dash (no chance known)
	-- counts as none (user, 2026-12-13: no chance, no column)
	local heads = {}
	for _, h in ipairs(LOOT_HEADS) do
		local any = h[1] == "name"
		for _, r in ipairs(rows) do
			local v = r[h[1]]
			if v ~= "" and v ~= "-" then any = true break end
		end
		if any then heads[#heads + 1] = (title and h[1] == "name") and { "name", title } or h end
	end
	return { heads = heads, rows = rows }
end

-- Items forever-db gave no class: by the game's, quest items are not
-- other drops, nor what the mob's profession table has already; the other
-- profession items are (user, 2026-12-14: "do not throw them out")
local function NotOther(item, npc)
	local classID = Instant and select(6, Instant(item))
	if classID == 12 then return true end
	return (classID == 7 or classID == 9) and loot[npc] ~= nil and loot[npc][item] ~= nil
end

-- What else a mob drops (user, 2026-12-14): Data/OtherDrops.lua, forever-db's
-- other items from mobs (not chests), 1% or more, the likeliest first; the
-- auction's price, else the vendor's.
function R.OtherLoot(npc)
	local d = ns.OtherDrops and ns.OtherDrops[npc]
	if not d then return nil end
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local list = {}
	for i = 1, #d - 1, 2 do
		local item = d[i]
		if not NotOther(item, npc) then
			local price = AhPrice(item)
			if not price and info then
				local sell = select(11, info(item))
				price = type(sell) == "number" and sell > 0 and sell or nil
			end
			list[#list + 1] = { item = item, chance = d[i + 1] / 100, price = price, trend = AhTrend(item) }
		end
	end
	return list
end
local DataOther = R.OtherLoot

-- and what you saw it drop that the data has not, your chance after
-- enough kills, a dash before
function R.OtherLoot(npc)
	local list = DataOther(npc) or {}
	local mine = Own()[npc]
	if mine then
		local have = {}
		for _, e in ipairs(list) do
			have[e.item] = true
			if (mine[e.item] or 0) > 0 then e.seen = true end
		end
		local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		for item, n in pairs(mine) do
			if type(item) == "number" and n > 0 and not have[item] and not NotOther(item, npc) then
				local price = AhPrice(item)
				if not price and info then
					local sell = select(11, info(item))
					price = type(sell) == "number" and sell > 0 and sell or nil
				end
				local own = OwnChance(npc, item)
				list[#list + 1] = { item = item, chance = own, own = own and true, seen = true, price = price,
					trend = AhTrend(item) }
			end
		end
		table.sort(list, function(a, b)
			if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
			return a.item < b.item
		end)
	end
	return list[1] and list or nil
end

-- A mob's table at the end of its own tooltip, under its name, level and
-- the lines other addons add (Questie's kills) (user, 2026-12-14: it sat
-- in a tooltip of its own over the mob's). A frame after the tooltip is
-- set, so the others' lines are in first; drawn again when the game sets
-- the tooltip anew.
local function OnTooltipUnit(tip)
	local _, unit = tip:GetUnit()
	if Secret(unit) then return end
	-- any mob not friendly to you, a corpse too (it cannot be attacked;
	-- user, 2026-12-13: nothing shown on a dead Vile Fin Shredder)
	if not unit or UnitIsPlayer(unit) or (UnitIsFriend and UnitIsFriend("player", unit)) then return end
	local guid = UnitGUID(unit)
	if Secret(guid) or type(guid) ~= "string" or strsplit("-", guid) ~= "Creature" then return end
	local npc = tonumber((select(6, strsplit("-", guid))))
	local list, perKill = R.MobLoot(npc)
	local other = R.OtherLoot(npc)
	local tables = {}
	if list and list[1] then tables[#tables + 1] = LootTable(list, perKill) end
	-- the rest it drops, under a gap, in a table of its own
	if other and other[1] then tables[#tables + 1] = LootTable(other, nil, T.OTHER_DROPS) end
	if not tables[1] then return end
	tip.raMob = guid
	R.DrawLoot(tip, unpack(tables))
end

-- The mob under the mouse: its table into the tooltip, once per setting.
local function DrawMob()
	local tip = GameTooltip
	if not (tip:IsShown() and MobsOn()) then return end
	local _, u = tip:GetUnit()
	if Secret(u) or not (u and UnitIsUnit(u, "mouseover")) then return end
	local guid = UnitGUID(u)
	if Secret(guid) then return end
	if tip.raMob and tip.raMob == guid then return end
	local ok, err = pcall(OnTooltipUnit, tip)
	R.unitCalls = (R.unitCalls or 0) + 1
	if not ok then R.unitErr = err end
	-- no table this time: the last one's width goes too
	if not tip.raMob and tip.raStale then Unwide(tip) end
end
local function DrawMobSoon() C_Timer.After(0, DrawMob) end

-- A herb or vein under the mouse: what one of its herb or ore brings, at a
-- vendor and on the auction (user, 2026-12-14). The node's name (QuestieDB's,
-- as the game's tooltip shows it) to the item, made once QuestieDB is there.
local nodeItem
local function NodeItem(name)
	if not nodeItem then
		local map, any = {}, false
		for item in pairs(ns.NodeSkill or {}) do
			for _, obj in ipairs(ns.GatherNodes and ns.GatherNodes[item] or {}) do
				local n = Get("Object", "name", obj)
				if n then
					any = true
					if not map[n] then map[n] = item end
				end
			end
		end
		if not any then return nil end   -- QuestieDB not ready: try again later
		nodeItem = map
	end
	return nodeItem[name]
end

local function DrawNode()
	local tip = GameTooltip
	-- the world's: owned by UIParent (a map pin's, a list row's are not)
	if not tip:IsShown() or tip.raNode or tip:GetUnit() or tip:GetOwner() ~= UIParent then return end
	if tip.GetItem and tip:GetItem() then return end
	local first = _G.GameTooltipTextLeft1
	local text = first and first:GetText()
	local item = not Secret(text) and text and NodeItem(text)
	if not item then return end
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local sell = info and select(11, info(item))
	if sell == nil and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
	local ah = AhPrice(item)
	sell = type(sell) == "number" and sell > 0 and sell or nil
	if not (sell or ah) then return end
	tip.raNode = item
	-- a table as the others, in the words of the profession window's
	local rows = {}
	if sell then rows[#rows + 1] = { name = T.VENDOR, price = Coins(sell) } end
	if ah then rows[#rows + 1] = { name = T.AUCTION, price = Coins(ah) } end
	R.DrawLoot(tip, { heads = { { "name", ns.L.SALE }, { "price", ns.L.FCOL_PRICE } }, rows = rows })
end
local function DrawNodeSoon() C_Timer.After(0, function() pcall(DrawNode) end) end

-- The tooltip set again (another mob, or the game's refresh): drawn anew a
-- frame later. Not a post-call into the game's unit tooltip code: that
-- tainted it (see Hook).
local function HookMobTooltip()
	Pool(GameTooltip)
	GameTooltip:HookScript("OnTooltipCleared", function(self)
		self.raMob, self.raNode = nil, nil
		DrawMobSoon()
		DrawNodeSoon()
	end)
	GameTooltip:HookScript("OnShow", DrawNodeSoon)
	GameTooltip:HookScript("OnHide", function(self) self.raMob, self.raNode = nil, nil end)
end

-- The table drawn at the tooltip's end, under a thin gap.
-- Tables one under another share their columns (user, 2026-12-14: the
-- mob's two tables lined up): each gets every column any of them has, its
-- own name head kept; a column as wide as its widest in all of them.
local function SameColumns(tip, ts)
	local has = {}
	for _, t in ipairs(ts) do for _, h in ipairs(t.heads) do has[h[1]] = true end end
	for _, t in ipairs(ts) do
		local title, heads = t.heads[1][2], {}
		for _, h in ipairs(t.order or LOOT_HEADS) do
			if has[h[1]] then heads[#heads + 1] = h[1] == "name" and { "name", title } or h end
		end
		t.heads = heads
	end
	for _, t in ipairs(ts) do Measure(tip, t) end
	-- the coins of all of them under each other too
	for ci = 1, #ts[1].heads do
		local cells = {}
		for _, t in ipairs(ts) do Under(t, ci, cells) end
		R.LineCoins(cells)
	end
	for _, t in ipairs(ts) do Columns(t) end
	local n, total = #ts[1].heads, 0
	for ci = 1, n do
		local most = 0
		for _, t in ipairs(ts) do most = math.max(most, t.widths[ci] or 0) end
		for _, t in ipairs(ts) do t.widths[ci] = most end
		total = total + most + (ci < n and GAP or 0)
	end
	for _, t in ipairs(ts) do t.need = total + PADX * 2 end
	return total + PADX * 2
end

-- One table or more, one under another, each under a thin gap, all as
-- wide as the widest (a mob's: its profession drops, then the rest). A table's
-- own lines over it: above, { { text, r, g, b }, ... }, the first a heading.
-- own: its columns are lined up only with those of the others marked so.
function R.DrawLoot(tip, ...)
	local ts = { ... }
	do
		Pool(tip)
		local firsts = {}
		for k, t in ipairs(ts) do
			tip:AddLine(" ")
			Thin(tip, tip:NumLines())
			for i, l in ipairs(t.above or {}) do
				if i == 1 then   -- clear of the table before it
					tip:AddLine(" ")
					Thin(tip, tip:NumLines())
				end
				tip:AddLine(l[1], l[2], l[3], l[4])
				if i == 1 then Heading(tip, tip:NumLines()) end
			end
			if t.above then
				tip:AddLine(" ")
				Thin(tip, tip:NumLines())
			end
			firsts[k] = tip:NumLines() + 1
			for _ = 0, #t.rows do
				tip:AddLine(" ")
				Row(tip, tip:NumLines())
			end
		end
		-- the last line not blank: the tooltip leaves blank lines at its end
		-- out of its height, and cut the table (user, 2026-12-13)
		tip:AddLine("\194\160")
		Thin(tip, tip:NumLines())
		tip:Show()
		local need, own, rest = 0, {}, {}
		for _, t in ipairs(ts) do table.insert(t.own and own or rest, t) end
		for _, g in ipairs({ own, rest }) do
			if #g > 1 then need = math.max(need, SameColumns(tip, g))
			elseif g[1] then need = math.max(need, Measure(tip, g[1])) end
		end
		local left = _G[tip:GetName() .. "TextLeft1"]
		local inset = left and left:GetLeft() and tip:GetLeft() and (left:GetLeft() - tip:GetLeft()) or 10
		Widen(tip, need, inset)
		tip.raStale = false
		Opaque(tip)
		for k, t in ipairs(ts) do Place(tip, t, firsts[k], PADX, need) end
	end
end
R.LootTable = LootTable

-- A mob's level is grey (no use to you) up to this
local function GreyUpTo(level)
	if level <= 5 then return 0 end
	if level <= 39 then return level - 5 - math.floor(level / 10) end
	if level <= 59 then return level - 1 - math.floor(level / 5) end
	return level - 9
end

-- Of a mob's spawns on one map, the densest spot: the point with most others
-- near it, then the middle of those (no more than 40 looked at). taken: spots
-- already used, { { x, y } }: one of them only when there is no other.
local SPOT, APART = 6, 2
local function Densest(pts, taken)
	local step = math.max(1, #pts / 40)
	local best, bestN = nil, -math.huge
	local function Used(x, y)
		for _, t in ipairs(taken or {}) do
			if math.abs(t[1] - x) < APART and math.abs(t[2] - y) < APART then return true end
		end
		return false
	end
	local i = 1
	while i <= #pts do
		local p, n = pts[math.floor(i)], 0
		for _, q in ipairs(pts) do
			if math.abs(q[2] - p[2]) + math.abs(q[3] - p[3]) < SPOT then n = n + 1 end
		end
		if Used(p[2], p[3]) then n = n - 1000 end
		if n > bestN then best, bestN = p, n end
		i = i + step
	end
	local sx, sy, sn = 0, 0, 0
	for _, q in ipairs(pts) do
		if math.abs(q[2] - best[2]) + math.abs(q[3] - best[3]) < SPOT then
			sx, sy, sn = sx + q[2], sy + q[3], sn + 1
		end
	end
	if Used(sx / sn, sy / sn) then return best[2], best[3] end
	return sx / sn, sy / sn
end

local FARM_TOP, FARM_ABOVE = 10, 3
-- The mobs of a zone most worth killing for their profession loot, for
-- your level (not grey, at most 3 above you): the best first, each with
-- the densest spot of its spawns on that map (user, 2026-12-13: "the top 10
-- on the map, so it shows").
function R.ZoneFarm(map)
	local lvl = UnitLevel and UnitLevel("player") or 1
	local grey = GreyUpTo(lvl)
	local f = UnitFactionGroup and UnitFactionGroup("player")
	local mine = f == "Horde" and "H" or f == "Alliance" and "A" or nil
	local out = {}
	for _, npc in ipairs(lootByMap[map] or {}) do
		local lo = Get("Npc", "minLevel", npc) or 0
		local hi = Get("Npc", "maxLevel", npc) or lo
		local friend = mine and Get("Npc", "friendlyToFaction", npc)
		if lo > 0 and hi > grey and lo <= lvl + FARM_ABOVE
			and not (type(friend) == "string" and friend:find(mine, 1, true)) then
			local list = R.MobLoot(npc)
			-- the order: its dearest reagent, the chance left aside (user,
			-- 2026-12-13: "no chance known: forget the chance, the price and
			-- its move"; only wool was on the map, most have no chance)
			local score = 0
			for _, e in ipairs(list or {}) do
				if e.reagent and e.price and e.price > score then score = e.price end
			end
			local perKill = score
			if score > 0 then
				local pts = {}
				for _, p in ipairs(Spawns("Npc", npc)) do if p[1] == map then pts[#pts + 1] = p end end
				if pts[1] then
					local x, y = Densest(pts)
					-- its loot's biggest price move, as the coin's label (none in grey)
					local trend
					for _, e in ipairs(list) do
						if e.trend and e.trend.dir and e.reagent and (not trend or math.abs(e.trend.price) > math.abs(trend.price)) then
							trend = e.trend
						end
					end
					out[#out + 1] = { npc = npc, name = Get("Npc", "name", npc) or ("#" .. npc), lo = lo, hi = hi,
						perKill = perKill, list = list, map = map, x = x, y = y, count = #pts, trend = trend }
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.perKill > b.perKill end)
	for k = #out, FARM_TOP + 1, -1 do out[k] = nil end
	return out
end

-- ------------------------------------------------------------ recipes from mobs, by zone
-- For the map (MapPins.lua; user, 2026-12-28: some 1500 kinds of mobs drop
-- recipes, so a zone is chosen first). wanted: RA.UnknownDrops.
local foe = {}   -- npc -> can be killed by your side
local function Foe(npc)
	if foe[npc] == nil then
		local mine = Faction()
		local f = mine and Get("Npc", "friendlyToFaction", npc)
		foe[npc] = not (type(f) == "string" and f:find(mine, 1, true))
	end
	return foe[npc]
end

-- The zones: { { map, name, now, later } }, how many of the wanted recipes
-- drop there; by level.
function R.DropZoneList(wanted)
	local out = {}
	if not DB() then return out end
	for map, npcs in pairs(lootByMap) do
		local info = C_Map.GetMapInfo(map)
		-- zones only: no dungeon has places on a map
		local zone = info and info.mapType == (Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3)
			and not TheirCity(map)
		local name, seen, now, later = zone and RA.ZoneName(map), {}, 0, 0
		for _, npc in ipairs(name and npcs or {}) do
			for item in pairs(loot[npc] or {}) do
				local r = wanted[item]
				if r and not seen[item] and Foe(npc) then
					seen[item] = true
					if r.status == "now" then now = now + 1 else later = later + 1 end
				end
			end
		end
		if now + later > 0 then
			-- the continent it lies on
			local up, T = info, Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
			while up and up.mapType ~= T do
				up = (up.parentMapID or 0) > 0 and C_Map.GetMapInfo(up.parentMapID) or nil
				if up and up.mapType < T then up = nil end
			end
			local low, high = RA.ZoneLevels(map)
			out[#out + 1] = { map = map, name = name, now = now, later = later, land = up and up.name or nil,
				low = low, high = high }
		end
	end
	table.sort(out, function(a, b)
		-- by level, those without one (cities) last (user, 2026-12-28)
		if (a.low or 999) ~= (b.low or 999) then return (a.low or 999) < (b.low or 999) end
		if (a.high or 999) ~= (b.high or 999) then return (a.high or 999) < (b.high or 999) end
		return a.name < b.name
	end)
	return out
end

-- One zone's mobs that drop them, a point each: { npc, name, map, x, y, now,
-- spawns, zones = { names of the others it lives in }, recipes = { { spell,
-- recipe, prof, name, status, chance } } }, the chance in % or nil.
-- rest: called after each mob, to leave the frame for a while (MapPins.lua).
function R.DropPoints(map, wanted, rest)
	local out, taken = {}, {}
	if not DB() then return out end
	for _, npc in ipairs(lootByMap[map] or {}) do
		if rest then rest() end
		local recipes, now = {}, false
		for item, chance in pairs(loot[npc] or {}) do
			local r = wanted[item]
			if r then
				recipes[#recipes + 1] = { spell = r.spell, recipe = r.recipe, prof = r.prof, name = r.name,
					status = r.status, chance = chance or OwnChance(npc, item) or nil }
				now = now or r.status == "now"
			end
		end
		if recipes[1] and Foe(npc) then
			local pts, zones, seen = {}, {}, { [map] = true }
			for _, p in ipairs(Spawns("Npc", npc)) do
				if p[1] == map then pts[#pts + 1] = p
				elseif not seen[p[1]] then
					seen[p[1]] = true
					zones[#zones + 1] = RA.ZoneName(p[1])
				end
			end
			if pts[1] then
				table.sort(recipes, function(a, b)
					if (a.status == "now") ~= (b.status == "now") then return a.status == "now" end
					if (a.chance or 0) ~= (b.chance or 0) then return (a.chance or 0) > (b.chance or 0) end
					return a.name < b.name
				end)
				table.sort(zones)
				out[#out + 1] = { kind = "drops", npc = npc, name = Get("Npc", "name", npc) or ("#" .. npc), map = map,
					zone = map, now = now, spawns = pts, zones = zones, recipes = recipes }
			end
		end
	end
	-- the ones with something to learn now get their best spot first
	table.sort(out, function(a, b)
		if a.now ~= b.now then return a.now end
		return a.npc < b.npc
	end)
	for _, p in ipairs(out) do
		p.x, p.y = Densest(p.spawns, taken)
		taken[#taken + 1] = { p.x, p.y }
	end
	return out
end

local function Hook()
	-- A mob's table is put in by the mouseover event, a moment after the
	-- game has built the tooltip: not from inside the game's tooltip code,
	-- which a post-call into it tainted (user, 2026-12-13: "blocked from an
	-- action only available to the Blizzard UI").
	HookMobTooltip()
	C_Timer.After(1, GatherLoot)
	local function post(tip, data)
		local item = type(data) == "table" and data.id
		if not item and tip.GetItem then item = ItemOf(select(2, tip:GetItem())) end
		-- kept for "/rareagent why": the last tooltip, the frames under it,
		-- its error
		local chain, frame = {}, tip.GetOwner and tip:GetOwner()
		for _ = 1, 8 do
			if not frame then break end
			chain[#chain + 1] = tostring(frame.GetName and frame:GetName() or "?")
			frame = frame.GetParent and frame:GetParent()
		end
		local t0 = debugprofilestop and debugprofilestop() or 0
		tip.raStale = true
		if tip == GameTooltip then usedItem = nil end
		-- the last item's cells away first: moving from one bag slot to the
		-- next, the tooltip may neither hide nor clear in between
		if tip.raClear then tip.raClear() end
		local ok, err = xpcall(R.OnTooltipItem, function(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2, 4, 0) or "") end, tip, item)
		R.last = { item = item, chain = chain, err = not ok and err or nil, relevant = item and Relevant(tip, item),
			ms = debugprofilestop and (debugprofilestop() - t0) or nil }
		if tip.raStale then Unwide(tip) end
		if not ok then geterrorhandler()(err) end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
			if tip == GameTooltip or tip == ItemRefTooltip then post(tip, data) end
		end)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) post(self) end) end
		end
	end
	GameTooltip:HookScript("OnHide", function() shownItem, usedItem = nil, nil wipe(cache) end)
	if ItemRefTooltip then ItemRefTooltip:HookScript("OnHide", function() wipe(cache) end) end

	-- Alt pressed or let go over an item: its tooltip set again, so the
	-- table comes and goes; as its button would (OnEnter), or by its link
	local mod = CreateFrame("Frame")
	mod:RegisterEvent("MODIFIER_STATE_CHANGED")
	mod:SetScript("OnEvent", function(_, _, key)
		if key ~= "LALT" and key ~= "RALT" then return end
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			-- shown anyway there (Always): nothing to redo
			if tip and tip:IsShown() and tip.GetItem and not Always(tip) then
				local link = select(2, tip:GetItem())
				if link and Relevant(tip, ItemOf(link) or 0) then
					local owner = tip:GetOwner()
					local enter = owner and owner.GetScript and owner:GetScript("OnEnter")
					if tip == GameTooltip and enter and owner:IsMouseOver() then
						pcall(enter, owner)
					else
						pcall(tip.SetHyperlink, tip, link)
					end
				end
			end
		end
	end)

	-- Alt-click: on a button that hands the item on (bags, the profession
	-- window's reagents), or on whatever shows its tooltip
	local last = 0
	local function go(item)
		if GetTime() - last < 0.3 then return end
		if R.Go(item) then last = GetTime() end
	end
	-- Ctrl-click the same way: all its recipes (UI.lua). Not with the mailbox
	-- open: Bag Assistant sends the item with it.
	local function CtrlOnly()
		return IsControlKeyDown() and not IsAltKeyDown() and not IsShiftKeyDown()
			and not (MailFrame and MailFrame:IsShown())
	end
	if type(HandleModifiedItemClick) == "function" then
		hooksecurefunc("HandleModifiedItemClick", function(link)
			local item = CtrlOnly() and ItemOf(link)
			if item then ns.UI.ShowUsed(item) end
			if IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown() then go(ItemOf(link)) end
		end)
	end
	local f = CreateFrame("Frame")
	if pcall(f.RegisterEvent, f, "GLOBAL_MOUSE_DOWN") then
		f:SetScript("OnEvent", function(_, _, button)
			if button == "LeftButton" and usedItem and GameTooltip:IsShown() and CtrlOnly() then
				local owner = GameTooltip:GetOwner()
				if owner and owner.IsMouseOver and owner:IsMouseOver() then ns.UI.ShowUsed(usedItem) end
				return
			end
			if button ~= "LeftButton" or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
			if not (shownItem and GameTooltip:IsShown()) then return end
			local owner = GameTooltip:GetOwner()
			if owner and owner.IsMouseOver and owner:IsMouseOver() then go(shownItem) end
		end)
	end
end

-- The QuestieDB helpers, shared with Core: the recipes that drop (from
-- whom, where) and the vendors our data lacks.
ns.QDB = { DB = DB, Get = Get, MapOf = MapOf, Rate = Rate, Spawns = Spawns, Nearest = Nearest,
	Doors = Doors }

-- ------------------------------------------------------------ the tabs' data
-- Farm (user, 2026-12-13): the profession reagents that drop in a zone,
-- each with its best chance there, its price, its move, the mobs.
function R.ZoneItems(map)
	local f = UnitFactionGroup and UnitFactionGroup("player")
	local mine = f == "Horde" and "H" or f == "Alliance" and "A" or nil
	local byItem, out = {}, {}
	for _, npc in ipairs(lootByMap[map] or {}) do
		local friend = mine and Get("Npc", "friendlyToFaction", npc)
		if not (type(friend) == "string" and friend:find(mine, 1, true)) then
			for item, chance in pairs(loot[npc] or {}) do
				if Instant and select(6, Instant(item)) == 7 then
					local e = byItem[item]
					if not e then
						e = { item = item, mobs = {}, price = AhPrice(item), trend = AhTrend(item) }
						byItem[item] = e
						out[#out + 1] = e
					end
					e.mobs[#e.mobs + 1] = npc
					local c = chance or OwnChance(npc, item)
					if c and (not e.chance or c > e.chance) then e.chance, e.own = c, not chance end
				end
			end
		end
	end
	-- a known chance first, highest down; then the rest by price, dearest
	-- down (user, 2026-12-13)
	table.sort(out, function(a, b)
		if (a.chance ~= nil) ~= (b.chance ~= nil) then return a.chance ~= nil end
		if a.chance and a.chance ~= b.chance then return a.chance > b.chance end
		if (a.price or -1) ~= (b.price or -1) then return (a.price or -1) > (b.price or -1) end
		return a.item < b.item
	end)
	return out
end

-- The rest that drops in a zone (user, 2026-12-14: the map's list, a
-- second part under the profession drops): Data/OtherDrops.lua's items of
-- the mobs there that are not friendly to you, each with its best chance,
-- its price (the auction's, else the vendor's), its mobs. The grey ones
-- left out (user, 2026-12-24: "nobody needs them"). An item the game has
-- not loaded has no quality yet: listed, and the list drawn again when the
-- game brings it (each is waited for once).
local otherByMap
local waits = {}   -- item -> true: waited for, false: it came
local function Grey(item)
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not info then return false end
	local name, _, quality = info(item)   -- asks the game for it too
	if name then return quality == 0 end
	if waits[item] == nil then waits[item] = true end
	return false
end
function R.CameForList(item)
	if not waits[item] then return false end
	waits[item] = false
	return true
end

function R.ZoneOther(map)
	if not otherByMap then
		otherByMap = {}
		local zones, more = ns.DropZones or {}, ns.OtherDropZones or {}
		for npc in pairs(ns.OtherDrops or {}) do
			for _, m in ipairs(zones[npc] or more[npc] or {}) do
				otherByMap[m] = otherByMap[m] or {}
				table.insert(otherByMap[m], npc)
			end
		end
	end
	local f = UnitFactionGroup and UnitFactionGroup("player")
	local mine = f == "Horde" and "H" or f == "Alliance" and "A" or nil
	local byItem, out, grey = {}, {}, {}
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	for _, npc in ipairs(otherByMap[map] or {}) do
		local friend = mine and Get("Npc", "friendlyToFaction", npc)
		if not (type(friend) == "string" and friend:find(mine, 1, true)) then
			local d = ns.OtherDrops[npc]
			for i = 1, #d - 1, 2 do
				local item, c = d[i], d[i + 1] / 100
				local e = byItem[item]
				if grey[item] == nil then grey[item] = Grey(item) end
				if grey[item] or NotOther(item, npc) then
					-- grey, or in this mob's profession table: not here
				elseif not e then
					local price = AhPrice(item)
					if not price and info then
						local sell = select(11, info(item))
						price = type(sell) == "number" and sell > 0 and sell or nil
					end
					e = { item = item, mobs = {}, price = price, trend = AhTrend(item) }
					byItem[item] = e
					out[#out + 1] = e
				end
				if e and not NotOther(item, npc) then
					e.mobs[#e.mobs + 1] = npc
					if not e.chance or c > e.chance then e.chance = c end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.chance ~= b.chance then return a.chance > b.chance end
		if (a.price or -1) ~= (b.price or -1) then return (a.price or -1) > (b.price or -1) end
		return a.item < b.item
	end)
	return out
end

-- A zone's drops by a column, the way a head was clicked: name, rate,
-- price, trend, mobs; nothing known always last (user, 2026-12-13:
-- "sorting", on the map's list and the Farm tab alike)
local SORT_BY = {
	name = function(e)
		local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		return (get and get(e.item)) or ""
	end,
	rate = function(e) return e.chance end,
	price = function(e) return e.price end,
	-- Farm's
	median = function(e) return e.median end, nMedian = function(e) return e.nMedian end,
	low = function(e) return e.low end, nLow = function(e) return e.nLow end,
	trend = function(e) return e.trend and (e.trend.dir and e.trend.price or e.trend.last) end,
	mobs = function(e) return #e.mobs end,
	have = function(e) return e.have end,
}
function R.SortItems(list, key, desc)
	local by = key and SORT_BY[key]
	if not by then return list end
	table.sort(list, function(a, b)
		-- by Trend: the confirmed moves first, the grey ones after them
		if key == "trend" then
			local ca, cb = a.trend and a.trend.dir and true or false, b.trend and b.trend.dir and true or false
			if ca ~= cb then return ca end
		end
		local x, y = by(a), by(b)
		if x == nil or y == nil then
			if x ~= y then return x ~= nil end
			return a.item < b.item
		end
		if x ~= y then
			if desc then return x > y end
			return x < y
		end
		return a.item < b.item
	end)
	return list
end

-- Craft: your recipes the profession windows showed, what making one costs
-- (its reagents at the auction's price, a vendor's endless ones at the
-- vendor's), what it sells for (the auction's, its 5% taken), the gain;
-- the best first.
local function BuyPrice(item)
	local ah = AhPrice(item)
	local endless = false
	for _, v in pairs(Stock()[item] or {}) do if v then endless = true break end end
	if ENDLESS and ENDLESS[item] then endless = true end
	if endless then
		local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		local sell = info and select(11, info(item))
		if type(sell) == "number" and sell > 0 then
			local vendor = sell * 4   -- a vendor sells for four times what it pays
			if not ah or vendor < ah then return vendor end
		end
	end
	return ah
end
-- A recipe's parts, by its spell: from the game, no profession window
-- needed on this client (user, 2026-12-13: GetRecipeSchematic "yes"); else
-- what a profession window showed. { item, made, reagents = { {id, n} } }
local partsMemo = {}
local function Parts(spell, made)
	local p = partsMemo[spell]
	if p ~= nil then return p or nil end
	p = false
	local T = C_TradeSkillUI
	if T and T.GetRecipeSchematic then
		local ok, sc = pcall(T.GetRecipeSchematic, spell, false)
		if ok and type(sc) == "table" and type(sc.reagentSlotSchematics) == "table" then
			local basic, all = {}, {}
			local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
			for _, slot in ipairs(sc.reagentSlotSchematics) do
				local r = slot.reagents and slot.reagents[1]
				local n = slot.quantityRequired or 0
				if r and r.itemID and n > 0 then
					all[#all + 1] = { r.itemID, n }
					if slot.reagentType == nil or slot.reagentType == BASIC then basic[#basic + 1] = { r.itemID, n } end
				end
			end
			local list = #basic > 0 and basic or all
			if #list > 0 then
				local lo = sc.quantityMin or 1
				p = { item = (sc.outputItemID and sc.outputItemID > 0) and sc.outputItemID or made,
					made = (lo + (sc.quantityMax or lo)) / 2, reagents = list }
			end
		end
	end
	if not p and made then
		local c = type(RecipeAssistantCrafts) == "table" and RecipeAssistantCrafts[made]
		if c then p = { item = made, made = c.made or 1, reagents = c.reagents } end
	end
	partsMemo[spell] = p
	return p or nil
end
R.Parts = Parts

-- Where a reagent goes, in any profession, yours or not (user, 2026-12-28):
-- every recipe's parts read once after the login, a little each frame (2 ms),
-- none in a fight. The other faction's recipes and those no one can learn are
-- left out.
local usedIn = {}   -- item -> { { prof, spell, recipe, count }, ... }
local toRead, missed, tries
local reader = CreateFrame("Frame")
local function ReadSome(budget)
	local t0 = debugprofilestop()
	while toRead[1] do
		local e = table.remove(toRead)
		local spell = e.recipe.spell
		local parts = Parts(spell, e.recipe.creates)
		if parts then
			for _, r in ipairs(parts.reagents) do
				local list = usedIn[r[1]]
				if not list then
					list = {}
					usedIn[r[1]] = list
				end
				local last = list[#list]
				if last and last.spell == spell then last.count = last.count + r[2]
				else list[#list + 1] = { prof = e.prof, spell = spell, recipe = e.recipe, count = r[2] } end
			end
		else   -- maybe not there yet: asked again
			partsMemo[spell] = nil
			missed[#missed + 1] = e
		end
		if budget and debugprofilestop() - t0 > budget then return end
	end
	reader:SetScript("OnUpdate", nil)
	tries = tries + 1
	if missed[1] and tries < 3 then
		toRead, missed = missed, {}
		C_Timer.After(20, R.ReadRecipes)
	end
end
function R.ReadRecipes()
	if not toRead then
		toRead, missed, tries = {}, {}, 0
		local faction = UnitFactionGroup("player")
		for prof, list in pairs(ns.Catalog or {}) do
			for _, recipe in ipairs(list) do
				if recipe.spell and not recipe.rank and not (recipe.faction and recipe.faction ~= faction)
					and (recipe.source or recipe.autoLearned or (recipe.skill or 1) <= 1 or RA.Known(recipe.spell)) then
					toRead[#toRead + 1] = { prof = prof, recipe = recipe }
				end
			end
		end
	end
	reader:SetScript("OnUpdate", function() if not InCombatLockdown() then ReadSome(2) end end)
end
function R.IsUsed(item) return usedIn[item] ~= nil end
function R.IsUsedBy(item, prof)
	for _, u in ipairs(usedIn[item] or {}) do if u.prof == prof then return true end end
	return false
end
function R.Reading() return not toRead or toRead[1] ~= nil end
-- By profession, yours first, then those with the most recipes; each one's
-- from the highest skill down: { { prof, mine, lo, hi, recipes }, ... }
function R.UsedIn(item)
	local list = usedIn[item]
	if not list then return end
	local mine, by, out = RA.Skills(), {}, {}
	for _, u in ipairs(list) do
		local g = by[u.prof]
		if not g then
			g = { prof = u.prof, mine = mine[u.prof] ~= nil, recipes = {} }
			by[u.prof], out[#out + 1] = g, g
		end
		g.recipes[#g.recipes + 1] = u
		local skill = u.recipe.skill
		if skill then g.lo, g.hi = math.min(g.lo or skill, skill), math.max(g.hi or skill, skill) end
	end
	for _, g in ipairs(out) do
		table.sort(g.recipes, function(a, b)
			local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
			if sa ~= sb then return sa > sb end
			return a.spell < b.spell
		end)
	end
	table.sort(out, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		if #a.recipes ~= #b.recipes then return #a.recipes > #b.recipes end
		return a.prof < b.prof
	end)
	return out
end
-- Each end red till your skill is there.
function R.Range(g)
	if not g.lo then return "" end
	local lo = math.max(g.lo, 1)
	if lo == g.hi then return RA.LevelText(g.prof, lo) end
	return RA.LevelText(g.prof, lo, lo .. "-") .. RA.LevelText(g.prof, g.hi)
end

-- your learned recipes that make an item; prof: one profession's only
-- What a gathering profession brings in (user, 2026-12-13: "Herbalism:
-- at least farm it, herbs rise or fall"): herbs and ore from the nodes'
-- list, fish from the zones' waters, leather and hides from QuestieDB.
local HERBALISM, MINING, SKINNING, FISHING = 182, 186, 393, 356
-- the skill an item's nodes need: Zone Info: Forever's level, else (gems,
-- stone) the lowest of the herbs or ore met in the same nodes; nil unknown
local needOf
local function NeedSkill(id)
	if not needOf then
		needOf = {}
		local given, nodes = ns.NodeSkill or {}, ns.GatherNodes or {}
		local byNode = {}
		for item, objs in pairs(nodes) do
			local lv = given[item]
			if lv then
				for _, o in ipairs(objs) do
					if not byNode[o] or lv < byNode[o] then byNode[o] = lv end
				end
			end
		end
		for item, objs in pairs(nodes) do
			local lv = given[item]
			if not lv then
				for _, o in ipairs(objs) do
					local n = byNode[o]
					if n and (not lv or n < lv) then lv = n end
				end
			end
			needOf[item] = lv
		end
	end
	return needOf[id]
end
R.NeedSkill = NeedSkill

-- What you lack to gather an item from its nodes: "Mining 230"; nil: nothing, or
-- it has none.
function R.Lacks(item)
	if not (ns.GatherNodes and ns.GatherNodes[item]) then return end
	local _, _, _, _, _, class, sub = Instant(item)
	local prof = class == 7 and sub == 9 and HERBALISM or MINING
	local need, s = NeedSkill(item), RA.Skills and RA.Skills()[prof]
	local rank = type(s) == "table" and s.rank or tonumber(s)
	if s and not (need and rank and need > rank) then return end
	return RA.ProfessionName(prof) .. (need and " " .. need or "")
end

local function Gathered(prof)
	local out = {}
	if prof == HERBALISM or prof == MINING then
		-- only what your skill can gather (user, 2026-12-13: "Black Lotus
		-- needs 300, I have 65: how would I gather it?"); unknown: kept
		local s = RA.Skills and RA.Skills()[prof]
		local rank = type(s) == "table" and s.rank or tonumber(s)
		for id in pairs(ns.GatherNodes or {}) do
			local _, _, _, _, _, class, sub = Instant(id)
			local herb = class == 7 and sub == 9
			local need = NeedSkill(id)
			if herb == (prof == HERBALISM) and not (need and rank and need > rank) then out[id] = true end
		end
	elseif prof == FISHING then
		for _, list in pairs(ns.FishZones or {}) do
			for _, id in ipairs(list) do out[id] = true end
		end
	elseif prof == SKINNING then
		for _, id in ipairs(R.leather or {}) do out[id] = true end
	end
	return out
end

-- what your bags hold: { [item] = count }; unbound only, when the game says
local function Bags()
	local C = C_Container
	local numSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
	local itemID = (C and C.GetContainerItemID) or GetContainerItemID
	local info = (C and C.GetContainerItemInfo) or GetContainerItemInfo
	local count, bound = {}, {}
	for bag = 0, 4 do
		for slot = 1, numSlots and numSlots(bag) or 0 do
			local id = itemID and itemID(bag, slot)
			if id then
				local n, isBound = 1, nil
				local i = info and info(bag, slot)
				if type(i) == "table" then n, isBound = i.stackCount or 1, i.isBound
				elseif i then n = select(2, info(bag, slot)) or 1 end
				if isBound then bound[id] = true end
				count[id] = (count[id] or 0) + n
			end
		end
	end
	for id in pairs(bound) do count[id] = nil end
	return count
end

-- What a craft costs and brings (Craft, and an item's own window, UI.lua): its
-- reagents' prices; not learned yet: the cost Recipes and the profession window
-- have. have: the bags' count. sum: the cost known already.
local function Gains(made, many, cost, have)
	local low, nLow, median, nMedian = Market(made)
	-- what the craft brings at the lowest, all it makes, the 5% off
	local sale = low and low * many * AH_CUT
	-- and at the median, a number of its own (user, 2026-12-28)
	local mid = median and median * many * AH_CUT
	return { item = made, cost = cost, low = low, nLow = nLow, median = median, nMedian = nMedian,
		profit = cost and sale and (sale - cost) or nil,
		profitMedian = cost and mid and (mid - cost) or nil, trend = AhTrend(made), have = have[made] or 0 }
end
local function KnownCost(p)
	local cost = 0
	for _, r in ipairs(p and p.reagents or {}) do
		local price = BuyPrice(r[1])
		if not price then return nil end
		cost = cost + price * r[2]
	end
	return p and cost or nil
end
-- the same for one recipe, whatever makes it; an enchant only costs
function R.CraftOf(spell, creates, have)
	local p = Parts(spell, creates)
	local cost
	if RA.Known(spell) then cost = KnownCost(p) else cost = RA.CraftCost(spell) end
	local made = p and p.item or creates
	if not made then return { cost = cost, have = 0 } end
	return Gains(made, p and p.made or 1, cost, have)
end
R.Bags, R.AhTrend = Bags, AhTrend

-- Farm: what your gathering professions bring in (prof: one of them): what it
-- sells for, as Craft's (user, 2026-12-29), move, how many you have, the mobs that drop it. Clicked: where to
-- get it, on the map. future: also what mobs drop of the reagents your recipes
-- not learned yet take, of any profession (user, 2026-12-28). A gem of a vein, an
-- herb, a fish among them only when you can gather it: mobs have it once in
-- thousands (user, 2026-12-28: Blue Sapphire was first with no Mining).
function R.FarmList(prof, future)
	local have = Bags()
	local out = {}
	local items = {}
	for skill in pairs(RA.Skills and RA.Skills() or {}) do
		if not prof or skill == prof then
			for id in pairs(Gathered(skill)) do items[id] = true end
			for _, f in ipairs(future and RA.FutureRecipes(skill) or {}) do
				local p = Parts(f.spell, f.item)
				for _, r in ipairs(p and p.reagents or {}) do
					local id = r[1]
					if not items[id] then
						local node = ns.GatherNodes and ns.GatherNodes[id]
						if node or FishZones(id) then
							if node and not R.Lacks(id) or not node and RA.Skills()[FISHING] then items[id] = true end
						else
							items[id] = "dropped"
						end
					end
				end
			end
		end
	end
	for id, how in pairs(items) do
		local endless = ENDLESS and ENDLESS[id]
		for _, v in pairs(Stock()[id] or {}) do if v then endless = true break end end
		if not endless then
			local npcs = DropNpcs(id) or Get("Item", "npcDrops", id)
			local mobs = type(npcs) == "table" and npcs or {}
			if how ~= "dropped" or #mobs > 0 then
				local low, nLow, median, nMedian = Market(id)
				out[#out + 1] = { item = id, low = low, nLow = nLow, median = median, nMedian = nMedian,
					trend = AhTrend(id), have = have[id] or 0, mobs = mobs }
			end
		end
	end
	-- by the price shown; no median known: after those with one, by the lowest
	table.sort(out, function(a, b)
		if (a.median or -1) ~= (b.median or -1) then return (a.median or -1) > (b.median or -1) end
		if (a.low or -1) ~= (b.low or -1) then return (a.low or -1) > (b.low or -1) end
		return a.item < b.item
	end)
	return out
end

-- ------------------------------------------------------------ events
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("MERCHANT_SHOW")
pcall(ev.RegisterEvent, ev, "MERCHANT_UPDATE")
pcall(ev.RegisterEvent, ev, "UPDATE_MOUSEOVER_UNIT")
pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
pcall(ev.RegisterEvent, ev, "NAME_PLATE_UNIT_ADDED")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do
	pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_HEALTH", "target")
else pcall(ev.RegisterEvent, ev, "UNIT_HEALTH") end
pcall(ev.RegisterEvent, ev, "LOOT_OPENED")
pcall(ev.RegisterEvent, ev, "START_LOOT_ROLL")
ev:SetScript("OnEvent", function(self, event, unit)
	if ns.turnedOff then self:UnregisterAllEvents() return end -- Core.lua
	if event == "UNIT_HEALTH" then
		if unit == "target" then OnKill() end
		return
	elseif event == "LOOT_OPENED" then
		OnLoot()
		return
	elseif event == "START_LOOT_ROLL" then
		OnRoll(unit)
		return
	end
	if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" or event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
		LearnReagents()
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		Learn("mouseover")
		DrawMobSoon()
	elseif event == "PLAYER_TARGET_CHANGED" then
		Learn("target")
		OnKill()
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		if unit then Learn(unit) end
	elseif event == "PLAYER_LOGIN" then
		MobTypes()
		Stock()
		Hook()
		C_Timer.After(5, R.ReadRecipes)
	else
		R.ScanMerchant()
		wipe(cache)
	end
end)

-- ------------------------------------------------------------ diagnosis
-- "/rareagent <item id or link>": what QuestieDB gives for the item and what
-- of it can be measured from where you stand.
SLASH_RECIPEASSISTANTREAGENT1 = "/rareagent"
SlashCmdList.RECIPEASSISTANTREAGENT = function(msg)
	local p = function(...) print("|cffffd100RA reagent|r", ...) end
	-- "/rareagent mob": what we have for your target
	if strtrim(msg or ""):lower() == "mob" then
		local n = 0
		for _ in pairs(loot) do n = n + 1 end
		local guid = UnitGUID("target")
		local npc = not Secret(guid) and type(guid) == "string" and tonumber((select(6, strsplit("-", guid))))
		local t, items = npc and loot[npc], 0
		for _ in pairs(t or {}) do items = items + 1 end
		p("mobs with loot", n, "target", npc or "-", "items", items,
			"new tooltips", tostring(TooltipDataProcessor ~= nil), "rates", tostring(rates ~= nil and rates ~= false),
			"tooltip calls", R.unitCalls or 0, "error", tostring(R.unitErr))
		local here = RA.PlayerZone and RA.PlayerZone()
		p("trade goods found", R.goodsCount or "not yet", "zones indexed", tostring(R.zonesIndexed or false),
			"mobs here", here and lootByMap[here] and #lootByMap[here] or 0, "items here",
			here and #R.ZoneItems(here) or 0, "on the map", here and #R.ZoneFarm(here) or 0)
		-- Wowhead's items for it, and what class the game gives each
		for item, byNpc in pairs(npc and rates or {}) do
			if type(byNpc) == "table" and byNpc[npc] then
				local _, _, _, _, _, classID, subID = Instant(item)
				p(item, Get("Item", "name", item) or "?", ("%.1f%%"):format(byNpc[npc]), "class", tostring(classID),
					tostring(subID), "kept", tostring(t and t[item] ~= nil))
			end
		end
		return
	end
	-- "/rareagent raw Object 1618 4": a stored field's parts, and the error
	local rk, rid, rf = (msg or ""):match("^raw (%a+) (%d+) (%d+)")
	if rk then
		local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
		local key = "X-" .. rk .. "-" .. rid .. "-" .. rf
		local head = meta("QuestieDB", key)
		p(key, head and (#head .. " chars, starts " .. head:sub(1, 6)) or "nil")
		local n = head and tonumber(head:match("^~(%d+)~$"))
		local parts, total = {}, 0
		for i = 1, n or 0 do
			local part = meta("QuestieDB", key .. "-" .. i)
			parts[i] = part or ""
			total = total + (part and #part or 0)
			if not part or i == 1 or i == n then p("  part", i, part and #part or "nil") end
		end
		local whole = n and table.concat(parts) or head
		if whole and C_EncodingUtil then
			local ok, bytes = pcall(C_EncodingUtil.DecodeBase64, whole)
			p("  base64", ok and ("ok " .. #bytes .. " bytes") or ("fail: " .. tostring(bytes)))
			if ok then
				local ok2, t = pcall(C_EncodingUtil.DeserializeCBOR, bytes)
				local areas = 0
				if ok2 and type(t) == "table" then for _ in pairs(t) do areas = areas + 1 end end
				p("  cbor", ok2 and ("ok, keys " .. areas) or ("fail: " .. tostring(t)))
			end
		end
		local db = DB()
		local ok3, err = pcall(db[rk].spawns, tonumber(rid))
		p("  QuestieDB read:", ok3 and type(err) or ("error: " .. tostring(err)))
		return
	end
	-- "/rareagent why": the last item tooltip, and why it said nothing
	if msg == "why" then
		local l = R.last
		if not l then p("no item tooltip seen yet") return end
		p("item", l.item, "relevant:", tostring(l.relevant), "class:", l.item and select(6, (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(l.item)))
		p("under the mouse:", table.concat(l.chain, " < "))
		p("took", l.ms and (math.floor(l.ms) .. " ms") or "?")
		if l.err then p("|cffff4040error:|r", l.err) end
		if l.item then
			local ok, src = pcall(R.Sources, l.item)
			if not ok then p("|cffff4040sources error:|r", src) return end
			p("sources:", #src, src.limited and "(limited)" or "")
			for _, x in ipairs(src) do
				p("  ", x.kind, x.name, x.place and (RA.ZoneName(x.place[1]) or x.place[1]) or "-",
					x.place and x.place[4] and RA.Distance(x.place[4]) or "-", x.rows and (#x.rows .. " rows") or "")
			end
		end
		return
	end
	local item = tonumber(msg and msg:match("item:(%d+)") or msg and msg:match("(%d+)"))
	if not item then p("usage: /rareagent <item id or link>") return end
	if not DB() then p("no QuestieDB") return end
	local pInst, pa, pb = RA.PlayerWorld()
	p("item", item, "you:", pInst, pa and math.floor(pa), pb and math.floor(pb), "zone map", C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
	for _, kind in ipairs({ { "objectDrops", "Object" }, { "npcDrops", "Npc" }, { "vendors", "Npc" } }) do
		local ids = Get("Item", kind[1], item) or {}
		p(kind[1], #ids)
		for n, id in ipairs(ids) do
			if n > 6 then p("  ...") break end
			local raw = Get(kind[2], "spawns", id)
			local areas = 0
			if type(raw) == "table" then for _ in pairs(raw) do areas = areas + 1 end end
			local byMap, measured, best = {}, 0, nil
			for _, s in ipairs(Spawns(kind[2], id)) do
				byMap[s[1]] = (byMap[s[1]] or 0) + 1
				local inst, wa, wb = World(s[1], s[2], s[3])
				if inst and inst == pInst then
					measured = measured + 1
					local d = math.sqrt((wa - pa) ^ 2 + (wb - pb) ^ 2)
					if not best or d < best then best = d end
				end
			end
			local maps = {}
			for m, c in pairs(byMap) do maps[#maps + 1] = m .. ":" .. c end
			p(("  %s %s areas=%d maps=[%s] measured=%d nearest=%s"):format(id, tostring(Get(kind[2], "name", id)),
				areas, table.concat(maps, " "), measured, best and RA.Distance(best) or "-"))
		end
	end
end
