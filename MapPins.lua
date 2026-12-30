-- Professions Assistant: the world map. Points where recipes you don't know come
-- from (vendors, trainers, quests, one zone's mobs), chosen with a button above
-- the map; and the list of what drops in the zone.
local _, ns = ...
local RA, L = ns.RA, ns.L
local Pins = {}
ns.Pins = Pins

local TEMPLATE = "RecipeAssistantPinTemplate"

-- What is shown, chosen in the button's menu (user, 2026-12-28): RA.db.mapProfs
-- = { [prof] = on }, only those changed: yours are on, the others off;
-- RA.db.mapHide = { vendors, trainers, quests, drops = true }, those unticked: all
-- are on at first (user, 2026-12-28).
local KINDS = { "vendors", "trainers", "quests" }
local ICON = {
	vendors = "Interface\\GossipFrame\\VendorGossipIcon",
	trainers = "Interface\\GossipFrame\\TrainerGossipIcon",
	quests = "Interface\\Icons\\INV_Scroll_03",   -- not a "!", which is Questie's
	drops = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
}

-- fn(prof): that profession's recipes shown or not
local function ProfOn()
	local set, have = RA.db.mapProfs or {}, RA.Skills()
	return function(prof)
		if set[prof] ~= nil then return set[prof] end
		return have[prof] ~= nil
	end
end

local function Shows(kind) return not (RA.db.mapHide and RA.db.mapHide[kind]) end
local function ShowsAny()
	for _, kind in ipairs(KINDS) do if Shows(kind) then return true end end
	return Shows("drops")
end

local function IsDefault()
	return not (next(RA.db.mapProfs or {}) or next(RA.db.mapHide or {}))
end

local List = {}    -- the list at the map's side, below
local shown = {}   -- whose points are on the map now, a zone's drops not: the list's
local live = {}    -- the pins there now

-- The pin template's mixin (Pins.xml names it). points: one place, or on a
-- continent all that would lie on one another.
RecipeAssistantPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantPinMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

-- Pointed at in the list: larger, on a gold disc that comes and goes.
function RecipeAssistantPinMixin:Light(on)
	if not on and not self.disc then return end
	if not self.disc then
		self.disc = self:CreateTexture(nil, "BACKGROUND")
		self.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		self.disc:SetVertexColor(unpack(ns.Look.GOLD))
		self.disc:SetPoint("CENTER")
		self.disc:SetSize(36, 36)
		self.pulse = self.disc:CreateAnimationGroup()
		self.pulse:SetLooping("BOUNCE")
		local a = self.pulse:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0.35)
		a:SetDuration(0.5)
	end
	self.disc:SetShown(on)
	if on then self.pulse:Play() else self.pulse:Stop() end
	self:Sizes(on and 24 or 16)
end

-- A vendor's bag is brown, as the map is, and wasn't seen on it (user,
-- 2026-12-28): bright gold (user, 2026-12-29: not turquoise), its light twice, a
-- dark edge around it. The other kinds as they are; the map uses a pin again for
-- another kind.
local BAG = { 1, 0.76, 0.18 }
function RecipeAssistantPinMixin:Sizes(size)
	self.Icon:SetSize(size, size)
	if self.edge then
		self.edge:SetSize(size + 5, size + 5)
		self.glow:SetSize(size, size)
	end
end
function RecipeAssistantPinMixin:Paint(kind)
	local bag = kind == "vendors"
	if bag and not self.edge then
		self.edge = self:CreateTexture(nil, "BORDER")
		self.glow = self:CreateTexture(nil, "ARTWORK", nil, 1)
		for _, t in ipairs({ self.edge, self.glow }) do
			t:SetTexture(ICON.vendors)
			t:SetPoint("CENTER", self.Icon)
		end
		self.edge:SetVertexColor(0, 0, 0)
		self.glow:SetDesaturated(true)
		self.glow:SetVertexColor(unpack(BAG))
		self.glow:SetBlendMode("ADD")
	end
	if self.edge then
		self.edge:SetShown(bag)
		self.glow:SetShown(bag)
	end
	self.Icon:SetDesaturated(bag)
	if bag then self.Icon:SetVertexColor(unpack(BAG)) else self.Icon:SetVertexColor(1, 1, 1) end
end

function RecipeAssistantPinMixin:OnAcquired(points, x, y)
	self.points = points
	live[self] = true
	self:Paint(points[1].kind)
	self:Sizes(16)
	self:Light(false)
	self:SetPosition(x, y)
	local kind, now = points[1].kind, false
	for _, p in ipairs(points) do now = now or p.now end
	self.Icon:SetTexture(ICON[kind])
	if kind == "quests" then self.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else self.Icon:SetTexCoord(0, 1, 0, 1) end
	self.Dot:SetVertexColor(now and 0.25 or 1, now and 1 or 0.25, 0.25)
end

local function Tint(text, c)
	return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, text)
end

local function Cost(recipe, seller)
	local copper, _, favor, goods = RA.Price(recipe, seller)
	if favor then return L.COST_FAVOR_SHORT:format(favor) end
	if goods then return RA.GoodsText(goods) .. (copper and " + " .. ns.Reagents.Coins(copper) or "") end
	return copper and ns.Reagents.Coins(copper) or ""
end

-- from the lowest skill down to the highest (user, 2026-12-28)
local function BySkill(recipes)
	local list = {}
	for i, r in ipairs(recipes) do list[i] = r end
	table.sort(list, function(a, b)
		local sa, sb = a.recipe.skill or 0, b.recipe.skill or 0
		if sa ~= sb then return sa < sb end
		return (a.name or "") < (b.name or "")
	end)
	return list
end

-- Its recipes as the tables of the item tooltips: by how hard they are, red not
-- yet; what they cost at a vendor's or a trainer's, their chance from a mob. All
-- of them, none left out (user, 2026-12-28): too many for the screen's height go
-- on beside the first ones, in so many blocks of columns.
local function RecipeTable(p, blocks)
	local third = p.kind == "drops" and "rate" or p.kind ~= "quests" and "price" or nil
	local list, rows, any = BySkill(p.recipes), {}, false
	local high = math.ceil(#list / blocks)
	for i, r in ipairs(list) do
		local at, block = (i - 1) % high + 1, math.floor((i - 1) / high) + 1
		local n = block > 1 and block or ""
		local value = third == "rate" and (r.chance and ns.Reagents.Percent(r.chance) or "")
			or third == "price" and Cost(r.recipe, p.seller) or ""
		any = any or value ~= ""
		local row = rows[at] or {}
		rows[at] = row
		row["name" .. n] = Tint(r.name, RA.RecipeColor(r))
		-- the profession and the skill apart, each its own column (user, 2026-12-28)
		row["prof" .. n] = RA.ProfessionName(r.prof)
		-- in the colour of what it gives you, as in the window (user, 2026-12-28)
		row["skill" .. n] = Tint(r.recipe.skill or 0, RA.SkillColor(r.spell, r.recipe, r.prof))
		if third then row[third .. n] = value end
	end
	-- order: the columns of several under one pin, the same in each
	local heads, order = {}, {}
	for block = 1, blocks do
		local n = block > 1 and block or ""
		local cols = { { "name" .. n, L.RCOL_RECIPE }, { "prof" .. n, L.RCOL_PROF }, { "skill" .. n, L.RCOL_SKILL } }
		if third then cols[4] = { third .. n, third == "rate" and "%" or L.RCOL_COST } end
		for i, h in ipairs(cols) do
			order[#order + 1] = h
			if i < 4 or any then heads[#heads + 1] = h end
			for _, row in ipairs(rows) do row[h[1]] = row[h[1]] or "" end
		end
	end
	return { heads = heads, rows = rows, order = order }
end

local function Place(p) return p.area or RA.ZoneName(p.map) or "" end

-- Who it is, over its tables: { text, r, g, b }. A quest: its name alone, who
-- gives it is in a table of its own (GiverTable). No coordinates (user, 2026-12-28).
local function Who(p)
	if p.kind == "quests" then
		local name = (p.level and p.level > 0 and ("[%d] "):format(p.level) or "") .. (p.quest or "?")
		return { { L.RANK_QUEST_FROM:format(name), 1, 0.82, 0 } }
	end
	return { { p.name, 1, 0.82, 0 }, { Place(p), 0.8, 0.8, 0.8 } }
end

-- Who gives the quest and in which zone. own: its columns are not the recipes'.
local function GiverTable(p)
	local heads = { { "name", L.RCOL_WHO }, { "zone", L.COL_ZONE } }
	return { own = true, heads = heads, order = heads, rows = { { name = p.name or "?", zone = Place(p) } } }
end

-- A point's tables, added to list: a quest's giver, then the recipes
local function AddTables(list, p, blocks)
	if p.kind == "quests" then list[#list + 1] = GiverTable(p) end
	list[#list + 1] = RecipeTable(p, blocks)
	return list
end

-- How many of the points the screen has room for, each with all its recipes, and
-- in how many blocks of columns: first more blocks, then fewer places.
local LINE_H, BLOCKS = 20, 3
local function Fit(points)
	local room = math.floor((UIParent:GetHeight() or 768) / LINE_H) - 3
	local function Lines(n, blocks)
		local sum = 0
		for i = 1, n do
			-- 4: who, where, the heads, the gap; a quest's giver is a table: a line more
			sum = sum + (points[i].kind == "quests" and 5 or 4) + math.ceil(#points[i].recipes / blocks)
		end
		return sum
	end
	local n, blocks = #points, 1
	while blocks < BLOCKS and Lines(n, blocks) > room do blocks = blocks + 1 end
	while n > 1 and Lines(n, blocks) > room do n = n - 1 end
	return n, blocks
end

-- Several places under one pin: one after another, each with its own recipes
-- (user, 2026-12-28), as many as the screen has room for; a click opens the
-- zone's map, where each has its own pin.
local function Crowd(tip, points)
	local n, blocks = Fit(points)
	local tables = {}
	for i = 1, n do
		local first = #tables + 1
		AddTables(tables, points[i], blocks)
		if i > 1 then tables[first].above = Who(points[i]) end
	end
	for _, l in ipairs(Who(points[1])) do tip:AddLine(l[1], l[2], l[3], l[4]) end
	tip:Show()
	ns.Reagents.DrawLoot(tip, unpack(tables))
	if n < #points then
		tip:AddLine(L.MORE:format(#points - n), 0.8, 0.8, 0.8)
		tip:Show()
	end
end

function RecipeAssistantPinMixin:OnMouseEnter()
	local R, tip, p = ns.Reagents, GameTooltip, self.points[1]
	tip:SetOwner(self, "ANCHOR_RIGHT")
	if #self.points > 1 then return Crowd(tip, self.points) end
	local who = Who(p)
	tip:AddLine(unpack(who[1]))
	if p.kind == "drops" then
		local levels = R.Levels(p.npc)
		if levels and levels ~= "" then tip:AddLine(L.RCOL_LEVEL .. " " .. levels, 0.8, 0.8, 0.8) end
		if p.zones[1] then tip:AddLine(L.MAP_ALSO:format(table.concat(p.zones, ", ")), 0.8, 0.8, 0.8, true) end
	elseif who[2] then
		tip:AddLine(unpack(who[2]))
	end
	tip:Show()
	local _, blocks = Fit(self.points)
	R.DrawLoot(tip, unpack(AddTables({}, p, blocks)))
	-- where else in the zone it stands, while the mouse is on it
	if p.kind == "drops" and ns.ReagentMap then
		local dots = {}
		for i, s in ipairs(p.spawns) do dots[i] = { s[1], s[2], s[3], p.name } end
		ns.ReagentMap.Peek(p.name, "drop", dots)
	end
end

function RecipeAssistantPinMixin:OnMouseLeave()
	GameTooltip:Hide()
	if ns.ReagentMap then ns.ReagentMap.Unpeek() end
end

-- A click: the map calls OnMouseUp and, on clients that have it, OnClick
-- too; one waypoint per click (user, 2026-12-13: the click did nothing,
-- since the map replaced the pin's own OnMouseUp script). A quest: its page
-- in Quest Assistant, with the Wowhead link. Several under one pin: their zone.
local lastClick
local function Click(pin, button)
	if button ~= "LeftButton" or not pin.points then return end
	local now = GetTime()
	if lastClick == now then return end
	lastClick = now
	local p = pin.points[1]
	if #pin.points > 1 then
		pcall(WorldMapFrame.SetMapID, WorldMapFrame, p.zone)
	elseif p.kind == "quests" and p.id and QuestKillXP_ShowQuest then
		QuestKillXP_ShowQuest(p.id, pin, "right")
	else
		RA.Waypoint(p.map, p.x, p.y, p.name)
	end
end

-- from a line of the list: at: the line, points: whose it is
function List.Go(at, points)
	lastClick = nil
	at.points = points
	Click(at, "LeftButton")
end

function RecipeAssistantPinMixin:OnMouseUp(button, upInside)
	if upInside or (upInside == nil and self:IsMouseOver()) then Click(self, button) end
end

function RecipeAssistantPinMixin:OnClick(button) Click(self, button) end

-- ------------------------------------------------------------ the provider
local button   -- above the map, built below
local provider = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin)

-- The points of a kind, a zone's drops by its map id: kept until what you
-- know or what is ticked changes.
local points = {}
local function Points(kind)
	if not points[kind] then points[kind] = RA.MapPoints(kind, ProfOn()) end
	return points[kind]
end

-- A zone's drops take a while to count: a few milliseconds a frame, so that the
-- map does not stumble. done(): they are in points.
local SLICE = 4   -- milliseconds
local function CountDrops(mapID, done)
	local now, till = debugprofilestop or function() return 0 end, 0
	local job = {}
	points.job = job
	local co = coroutine.create(function()
		return ns.Reagents.DropPoints(mapID, RA.UnknownDrops(ProfOn()), function()
			if now() > till then coroutine.yield() end
		end)
	end)
	local function Step()
		-- another zone, or something changed meanwhile
		if points.job ~= job then return end
		till = now() + SLICE
		local ok, out = coroutine.resume(co)
		if not ok then
			points.job = nil
			geterrorhandler()(out)
		elseif coroutine.status(co) == "dead" then
			points.job, points[mapID] = nil, out
			done()
		else
			C_Timer.After(0, Step)
		end
	end
	Step()
end

-- A point's place on the shown map, 0 to 1: on a zone's only its own, on a
-- continent's every one that lies there.
local function MapPos(p, mapID, continent)
	if p.map == mapID then return p.x / 100, p.y / 100 end
	if not (continent or p.zone == mapID) then return end
	if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
	local ok, inst, world = pcall(C_Map.GetWorldPosFromMapPos, p.map, CreateVector2D(p.x / 100, p.y / 100))
	if not (ok and inst and world) then return end
	local ok2, shownMap, pos = pcall(C_Map.GetMapPosFromWorldPos, inst, world, mapID)
	if not (ok2 and shownMap == mapID and pos) then return end
	local x, y = pos.x, pos.y
	if pos.GetXY then x, y = pos:GetXY() end
	if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

local CROWD = 0.02   -- closer than this on a continent: one pin
local function Draw(map, mapID, kind, continent)
	local pins = {}
	for _, p in ipairs(Points(kind)) do
		local x, y = MapPos(p, mapID, continent)
		if x then
			if ICON[kind] then shown[#shown + 1] = p end
			local at
			for _, pin in ipairs(continent and pins or {}) do
				if math.abs(pin.x - x) < CROWD and math.abs(pin.y - y) < CROWD then at = pin break end
			end
			if at then at[#at + 1] = p else pins[#pins + 1] = { p, x = x, y = y } end
		end
	end
	for _, pin in ipairs(pins) do map:AcquirePin(TEMPLATE, pin, pin.x, pin.y) end
end

if provider then
	function provider:RemoveAllData()
		self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
		wipe(live)
		wipe(shown)
	end

	-- Drawn a frame after the map has opened: counting while it opens is the
	-- likely reason Questie's "!" once went missing (2026-12-14). Nothing
	-- ticked: nothing counted.
	function provider:RefreshAllData()
		self:RemoveAllData()
		C_Timer.After(0, function() if button then button.Fit() end end)
		local any = ShowsAny()
		points.job = nil
		if not any and not self.waiting then
			local info = WorldMapFrame:GetMapID() and C_Map.GetMapInfo(WorldMapFrame:GetMapID())
			List.Refresh(info ~= nil and info.mapType >= (Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2))
		end
		if not any or self.waiting then return end
		self.waiting = true
		C_Timer.After(0, function()
			self.waiting = nil
			local map = self:GetMap()
			local mapID = map and map:IsShown() and map:GetMapID()
			local info = mapID and C_Map.GetMapInfo(mapID)
			local T = Enum and Enum.UIMapType or {}
			-- not on the world's
			if not info or info.mapType < (T.Continent or 2) then return List.Refresh(false) end
			self:RemoveAllData()
			for _, kind in ipairs(KINDS) do
				if Shows(kind) then Draw(map, mapID, kind, info.mapType == (T.Continent or 2)) end
			end
			List.Refresh(true)
			-- drops: of the zone the map shows, too many for a continent's
			if Shows("drops") and info.mapType > (T.Continent or 2) and ns.Reagents.DropPoints then
				if points[mapID] then
					Draw(map, mapID, mapID)
				else
					CountDrops(mapID, function()
						if map:IsShown() and map:GetMapID() == mapID and Shows("drops") then
							Draw(map, mapID, mapID)
						end
					end)
				end
			end
		end)
	end
end

-- ------------------------------------------------------------ the button
-- On the end of the path above the map, looking as the path's own buttons
-- (user, 2026-12-28) and working as the game's map filter: a menu of ticks, a
-- red cross when something is changed, which puts it back.
local function Redraw()
	if button then button.ResetButton:SetShown(not IsDefault()) end
	if provider and provider.owningMap and WorldMapFrame:IsShown() then provider:RefreshAllData() end
end

-- anything but a plain "on" is not kept
local function Set(key, name, value)
	local t = RA.db[key] or {}
	t[name] = value
	RA.db[key] = next(t) ~= nil and t or nil
	wipe(points)
	Redraw()
end

-- The menus in the look of our windows (user, 2026-12-28; ns.Look in
-- Options.lua): the ground with its double frame for this button's menus alone,
-- and each line's words, box and light changed after the game has made them.
-- The menus' frames are the game's, used again for others: only textures they
-- lend, which they take back themselves.
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local DARK = { 0.012, 0.027, 0.031 }
local GRID = { 0.12, 0.22, 0.25, 0.8 }   -- thin lines, under heads too: Damage Assistant's (user, 2026-12-28)
local RADIO_W = 20   -- a line's box, the words after it
local function Skin()
	local skin, Look = CreateFromMixins(MenuStyle1Mixin), ns.Look
	local ground = Look.GROUND
	local inset = { left = 10, top = 10, right = 10, bottom = 10 }
	function skin:Generate()
		local bg = self:AttachTexture()
		bg:SetDrawLayer("BACKGROUND", -8)
		bg:SetPoint("TOPLEFT")
		bg:SetPoint("BOTTOMRIGHT")
		Look.Paint(bg, ground, Look.GLASS)
		for at, color in pairs({ [0] = Look.BRONZE, [3] = Look.MID }) do
			for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
				local t = self:AttachTexture()
				t:SetDrawLayer("BACKGROUND", -7)
				t:SetColorTexture(unpack(color))
				if side == "TOP" or side == "BOTTOM" then
					local y = side == "TOP" and -at or at
					t:SetHeight(1)
					t:SetPoint(side .. "LEFT", at, y)
					t:SetPoint(side .. "RIGHT", -at, y)
				else
					local x = side == "LEFT" and at or -at
					t:SetWidth(1)
					t:SetPoint("TOP" .. side, x, -at)
					t:SetPoint("BOTTOM" .. side, x, at)
				end
			end
		end
	end
	function skin:GetInset() return inset end
	return skin
end

local function DressLine(line)
	local Look = ns.Look
	if line.highlight then
		line.highlight:SetBlendMode("BLEND")
		line.highlight:SetColorTexture(0.35, 0.75, 0.85, 0.18)
	end
	if line.arrow then line.arrow:SetVertexColor(unpack(Look.GOLD)) end
	if line.divider then
		line.divider:SetColorTexture(unpack(Look.DIM))
		line.divider:SetHeight(1)
		return 10, 13
	end
	local words = line.fontString
	if not words then return end
	if not line.highlight then   -- no light: a title, gold over a thin line
		words:SetTextColor(unpack(Look.GOLD))
		local under = line:AttachTexture()
		under:SetDrawLayer("BACKGROUND")
		under:SetPoint("BOTTOMLEFT")
		under:SetPoint("BOTTOMRIGHT")
		under:SetHeight(1)
		under:SetColorTexture(unpack(GRID))
		return
	end
	words:SetFontObject("GameFontHighlight")   -- one size with the titles (user, 2026-12-28)
	words:SetTextColor(unpack(Look.WHITE))
	if not line.leftTexture1 then return end
	-- the box: a square with a tick, or a ring with a dot
	local round = line:GetElementDescription():IsRadio()
	local function Fill(t, size, color, level)
		t:ClearAllPoints()
		t:SetPoint("CENTER", line, "LEFT", 7, 0)
		t:SetSize(size, size)
		t:SetDrawLayer("ARTWORK", level)
		if round then
			t:SetTexture(DISC)
			t:SetTexCoord(0, 1, 0, 1)
			t:SetVertexColor(unpack(color))
		else
			t:SetColorTexture(unpack(color))
		end
	end
	-- quiet until ticked: a dim box, grey words (a zone's stay white)
	local tick = line.leftTexture2
	Fill(line.leftTexture1, 10, tick and Look.BRONZE or Look.MID, 0)
	Fill(line:AttachTexture(), 8, DARK, 1)
	if round then
		if tick then words:SetTextColor(unpack(Look.GOLD)) end
	elseif not tick then
		words:SetTextColor(unpack(Look.GREY))
	end
	if tick then
		Fill(tick, 4, Look.GOLD, 2)
		if not round then
			tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			tick:SetTexCoord(0, 1, 0, 1)
			tick:SetSize(15, 15)
			tick:SetPoint("CENTER", line, "LEFT", 7, 1)
		end
	end
	words:ClearAllPoints()
	words:SetPoint("LEFT", RADIO_W, 0)
	return RADIO_W + math.ceil(words:GetStringWidth()), 20
end
local function Dress(description)
	description:AddInitializer(DressLine)
	return description
end
-- For the menu of the profession window too (SkillFilter.lua): all its lines,
-- the game's own as well.
ns.MenuSkin = Skin
function ns.DressMenu(root)
	for _, line in root:EnumerateElementDescriptions() do
		Dress(line)
		if line:HasElements() then ns.DressMenu(line) end
	end
end

-- The zones of a continent as a table (user, 2026-12-28: the numbers one under
-- another): name, levels, to learn now, later. The columns' widths are those of
-- the whole list, so every row says the same width.
local ruler
local ZONE_COLS = { "levels", "now", "later" }
local ZONE_GAP = 14
-- How wide the sums of money among these cells are.
local function SumsWide(cells)
	local most = 0
	for _, fs in ipairs(cells) do
		if ns.Reagents.HasCoins(fs) then most = math.max(most, math.ceil(ns.Reagents.CellW(fs))) end
	end
	return most
end
local ZONE_PAD = 6   -- the last column to the table's right edge

-- A zone's levels in the colour of how hard they are at yours (user,
-- 2026-12-28), by the rule of the quest log's headers and Zone Info: Forever's
-- label on the map: inside them yellow, under them by the lowest, over them by
-- nearly the highest. Grey where the game doesn't tell.
local function ZoneColor(z)
	local my, c = UnitLevel("player"), nil
	if z.low and my then
		if my >= z.low and my <= z.high then
			c = QuestDifficultyColors and QuestDifficultyColors.difficult
		elseif GetRelativeDifficultyColor then
			c = GetRelativeDifficultyColor(my, my < z.low and z.low or z.high - 2)
		end
	end
	if c then return { c.r, c.g, c.b } end
	return { 0.6, 0.6, 0.6 }
end

-- The order of the zones, by a click on a column's name (user, 2026-12-28); not
-- kept, as the main window's: at first by level. Those without one (cities) last.
local zoneSort = { key = "levels", desc = false }
-- a click on a column's name: by it, down first or not; again the other way round
local function SortBy(sort, key, down)
	if sort.key == key then sort.desc = not sort.desc else sort.key, sort.desc = key, down or false end
end
-- two that differ; what there is none of last, either way
local function Before(a, b, down)
	if a == nil or b == nil then return b == nil end
	if down then return a > b end
	return a < b
end
local function SortLand(zones)
	local key, desc = zoneSort.key, zoneSort.desc
	local byLevel = key == "levels"
	local function Value(z)
		if byLevel then return desc and z.high or z.low end
		return z[key]
	end
	table.sort(zones, function(a, b)
		local va, vb = Value(a), Value(b)
		if va ~= vb then return Before(va, vb, desc) end
		if a.low ~= b.low then return Before(a.low, b.low, byLevel and desc) end
		if a.high ~= b.high then return Before(a.high, b.high, byLevel and desc) end
		return a.name < b.name
	end)
end

-- The columns' names over the list: they stay while it scrolls, so they are no
-- row of the menu but a frame of ours in it, for which its top edge is made
-- wider. The game forgets that change when the menu closes.
local HEAD_H = 22
local HEADS = { name = "ZONE", levels = "LEVEL", now = "NOW", later = "LATER" }
local heads
local function BuildHeads()
	heads = CreateFrame("Frame", nil, UIParent)
	heads:Hide()
	local under = heads:CreateTexture(nil, "ARTWORK")
	under:SetHeight(1)
	under:SetPoint("BOTTOMLEFT")
	under:SetPoint("BOTTOMRIGHT")
	under:SetColorTexture(unpack(GRID))
	-- the table's top, its sides and the lines before its columns (PlaceHeads)
	local top = heads:CreateTexture(nil, "ARTWORK")
	top:SetHeight(1)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetColorTexture(unpack(GRID))
	heads.divs = {}
	for i = 1, #ZONE_COLS + 2 do
		local t = heads:CreateTexture(nil, "ARTWORK")
		t:SetWidth(1)
		t:SetColorTexture(unpack(GRID))
		heads.divs[i] = t
	end
	-- its menu closed: the game uses that frame for other menus too
	heads:SetScript("OnHide", function(self)
		self:Hide()
		self:SetParent(UIParent)
		self:ClearAllPoints()
	end)
	heads.cols = {}
	for key, word in pairs(HEADS) do
		local head = CreateFrame("Button", nil, heads)
		head.fs = head:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		head.fs:SetText(L["COL_" .. word])
		local hl = head:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
		head:SetScript("OnClick", function()
			SortBy(zoneSort, key, key == "now" or key == "later")
			for _, zones in pairs(heads.lands) do SortLand(zones) end
			-- the rows are filled again, each with the zone now in its place
			local menu = heads:GetParent()
			menu:SendResponse(heads.row, MenuResponse.Refresh)
			if menu.ScrollBox and menu.ScrollBox:IsShown() then menu.ScrollBox:ScrollToBegin() end
		end)
		head:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L["COL_" .. word], 1, 0.82, 0)
			GameTooltip:AddLine(L["COL_TIP_" .. word], 1, 1, 1, true)
			GameTooltip:AddLine(L.SORT_TIP, 0.5, 0.8, 1, true)
			GameTooltip:Show()
		end)
		head:SetScript("OnLeave", GameTooltip_Hide)
		heads.cols[key] = head
	end
end

-- The upright lines of the table on f (a row, the heads): its sides, and one
-- before each column. Line(i) gives the i-th texture.
local function ZoneLines(f, w, Line)
	local function Put(i, side, x)
		local t = Line(i)
		t:ClearAllPoints()
		t:SetPoint("TOP" .. side, f, "TOP" .. side, x, 0)
		t:SetPoint("BOTTOM" .. side, f, "BOTTOM" .. side, x, 0)
	end
	Put(1, "LEFT", 0)
	Put(2, "RIGHT", 0)
	local right = ZONE_PAD
	for i = #ZONE_COLS, 1, -1 do
		right = right + w[ZONE_COLS[i]] + ZONE_GAP
		Put(i + 2, "RIGHT", ZONE_GAP / 2 - right)
	end
end

-- width: the rows'; w: the columns'; font: the rows'.
local function PlaceHeads(menu, row, lands, width, w, font)
	if not heads then BuildHeads() end
	heads.row, heads.lands = row, lands
	if not menu.headInset then
		local inset = menu:GetInset()
		menu.headInset = inset
		menu.GetInset = function()
			return { left = inset.left, top = inset.top + HEAD_H, right = inset.right, bottom = inset.bottom }
		end
	end
	if heads:GetParent() ~= menu then
		heads:Hide()
		heads:SetParent(menu)
	end
	heads:ClearAllPoints()
	heads:SetPoint("TOPLEFT", menu, "TOPLEFT", menu.headInset.left, -menu.headInset.top)
	heads:SetSize(width + menu:GetChildExtentPadding().width, HEAD_H)
	heads:SetFrameStrata(menu:GetFrameStrata())
	heads:SetFrameLevel(menu:GetFrameLevel() + 20)
	ZoneLines(heads, w, function(i) return heads.divs[i] end)
	local right = ZONE_PAD
	for i = #ZONE_COLS, 0, -1 do
		local key = ZONE_COLS[i] or "name"
		local head = heads.cols[key]
		head:ClearAllPoints()
		head:SetPoint("TOPRIGHT", -right, 0)
		head:SetHeight(HEAD_H - 2)
		head.fs:ClearAllPoints()
		if i == 0 then
			head:SetPoint("TOPLEFT")
			head.fs:SetPoint("LEFT", RADIO_W, 0)
		else
			head:SetWidth(w[key] + ZONE_GAP)
			head.fs:SetPoint("RIGHT")
			head.fs:SetWidth(w[key])   -- from the column's left, as its values
			head.fs:SetJustifyH("LEFT")
			right = right + w[key] + ZONE_GAP
		end
		ns.Look.Big(head.fs)   -- larger than the rows (user, 2026-12-28)
		-- the one it is sorted by: white
		head.fs:SetTextColor(unpack(zoneSort.key == key and ns.Look.WHITE or ns.Look.GOLD))
	end
	heads:Show()
end

-- The row at a place of the list, whichever zone the order puts there.
local function ZoneRow(place, zones, lands)
	return function(row, description, menu)
		local z, name = zones[place], row.fontString
		local font = name.GetFontObject and name:GetFontObject()
		if name.SetTextToFit then name:SetTextToFit(z.name) else name:SetText(z.name) end
		if not zones.w then
			ruler = ruler or button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			ruler:Hide()
			if font then ruler:SetFontObject(font) end
			local function Wide(text)
				ruler:SetText(text)
				return math.ceil(ruler:GetStringWidth())
			end
			zones.w = {}
			for key, word in pairs(HEADS) do
				ruler:SetFontObject(ns.Look.HEAD)
				zones.w[key] = Wide(L["COL_" .. word])
				ruler:SetFontObject(font or "GameFontHighlight")
				for _, o in ipairs(zones) do zones.w[key] = math.max(zones.w[key], Wide(tostring(o[key] or ""))) end
			end
		end
		local under = row:AttachTexture()
		under:SetDrawLayer("BACKGROUND")
		under:SetPoint("BOTTOMLEFT")
		under:SetPoint("BOTTOMRIGHT")
		under:SetHeight(1)
		under:SetColorTexture(unpack(GRID))
		local w, right = zones.w, ZONE_PAD
		ZoneLines(row, w, function()
			local t = row:AttachTexture()
			t:SetDrawLayer("BACKGROUND")
			t:SetWidth(1)
			t:SetColorTexture(unpack(GRID))
			return t
		end)
		for i = #ZONE_COLS, 1, -1 do
			local key = ZONE_COLS[i]
			local value = z[key]
			local fs = row:AttachFontString()
			fs:SetFontObject("GameFontHighlight")
			fs:SetHeight(20)
			fs:SetPoint("RIGHT", row, "RIGHT", -right, 0)
			fs:SetWidth(w[key])
			fs:SetJustifyH("LEFT")
			fs:SetText(value ~= 0 and tostring(value or "") or "")
			local c = key == "levels" and ZoneColor(z) or key == "now" and ns.Look.WHITE or ns.Look.GREY
			fs:SetTextColor(c[1], c[2], c[3])
			right = right + w[key] + ZONE_GAP
		end
		local width = RADIO_W + w.name + right + 4
		if place == 1 then PlaceHeads(menu, description, lands, width, w, font) end
		return width, 20
	end
end

-- The professions' ticks: in the button's menu, and in the list's under its
-- column Profession; the same ones, so the list and the map show the same.
local function ProfTicks(root)
	local yours, others = RA.RecipeProfessions()
	local have = RA.Skills()
	local function Prof(prof)
		local icon = RA.ProfessionIcon(prof)
		Dress(root:CreateCheckbox((icon and ("|T%s:16:16:0:0|t "):format(icon) or "") .. RA.ProfessionName(prof),
			function() return ProfOn()(prof) end,
			function()
				local on = not ProfOn()(prof)
				if on == (have[prof] ~= nil) then on = nil end
				Set("mapProfs", prof, on)
				-- the zones' numbers are those of the ticked ones
				C_Timer.After(0, function() if button:IsMenuOpen() then button:GenerateMenu() end end)
			end))
	end
	-- yours under two heads (user, 2026-12-28); the addon's name is on the button
	local head
	for _, prof in ipairs(yours) do
		local word = RA.IS_SECONDARY[prof] and L.MAP_SECONDARY or L.MAP_PRIMARY
		if word ~= head then Dress(root:CreateTitle(word)) end
		head = word
		Prof(prof)
	end
	if yours[1] and others[1] then Dress(root:CreateTitle(L.MAP_OTHERS)) end
	for _, prof in ipairs(others) do Prof(prof) end
end

local function Menu(_, root)
	ProfTicks(root)
	Dress(root:CreateDivider())
	local show = Dress(root:CreateButton(L.MAP_SHOW))
	local function Tick(kind)
		return Dress(show:CreateCheckbox(L["MAP_" .. kind:upper()],
			function() return Shows(kind) end,
			function() Set("mapHide", kind, Shows(kind) or nil) end))
	end
	for _, kind in ipairs(KINDS) do Tick(kind) end
	-- Ticked: the drops of the zone the map shows, whichever it is. Under it the
	-- zones by continent, in the order chosen (user, 2026-12-28); a click opens
	-- that zone's map, and ticks it.
	local drops = Tick("drops")
	local lands, names = {}, {}
	for _, z in ipairs(ns.Reagents.DropZoneList and ns.Reagents.DropZoneList(RA.UnknownDrops(ProfOn())) or {}) do
		if z.land then
			if not lands[z.land] then
				lands[z.land] = {}
				names[#names + 1] = z.land
			end
			z.levels = z.low and (z.low == z.high and tostring(z.low) or z.low .. "-" .. z.high) or ""
			table.insert(lands[z.land], z)
		end
	end
	table.sort(names)
	for _, land in ipairs(names) do
		local sub = Dress(drops:CreateButton(land))
		sub:SetScrollMode(400)
		local zones = lands[land]
		SortLand(zones)
		for place, z in ipairs(zones) do
			local radio = sub:CreateRadio(z.name,
				function() return WorldMapFrame:GetMapID() == zones[place].map end,
				function()
					Set("mapHide", "drops", nil)
					pcall(WorldMapFrame.SetMapID, WorldMapFrame, zones[place].map)
					return MenuResponse and MenuResponse.CloseAll
				end)
			Dress(radio):AddInitializer(ZoneRow(place, zones, lands))
		end
	end
end

-- As wide as the addon's name; a long path above the map leaves less room: a
-- shorter word then, or none. Where hardly a gap would stay it reaches the
-- path, whose arrow then lies on it as on the path's own buttons.
local TIP = 21   -- the arrow at a path button's right end, outside of it
local function Label()
	if not (button and button:IsShown()) then return end
	local path = WorldMapFrame.NavBar.navList
	local last = path and path[#path]
	local free, right = nil, button:GetRight()
	if last and last.GetRight and last:GetRight() and right then
		free = right - last:GetRight() * last:GetEffectiveScale() / button:GetEffectiveScale()
	end
	local width = 0
	for _, text in ipairs({ RA.TITLE, L.MAP_SHORT, "" }) do
		button:SetText(text)
		width = text ~= "" and 40 + math.ceil(button.text:GetStringWidth()) or 24
		if not free or width <= free then break end
	end
	local joined = free ~= nil and free >= width and free < width + 2 * TIP
	button.joint:SetShown(joined)
	button:SetWidth(joined and free or width)
end

local function BuildButton()
	local bar = WorldMapFrame and WorldMapFrame.NavBar
	if button or not bar then return end
	-- UIParent's, as the tab below: a child of the world map taints it. A button
	-- of the path itself (user, 2026-12-28), at the end of its bar.
	button = CreateFrame("DropdownButton", "RecipeAssistantMapFilter", UIParent, "NavButtonTemplate")
	button:SetScript("OnShow", nil)   -- the template's: the path's own menus
	button.arrowDown:Hide()   -- the pressed one, seen till the first click
	button.Fit = Label
	button:SetFrameStrata("FULLSCREEN_DIALOG")
	button:SetPoint("RIGHT", bar, "RIGHT", -TIP, 0)
	button:Hide()
	-- the small arrow down: only a picture, the whole button opens the menu
	button.MenuArrowButton:EnableMouse(false)
	button.MenuArrowButton:SetPoint("RIGHT", button, "TOPRIGHT", 3, -15)
	button.MenuArrowButton:Show()
	-- the path's arrow over its left end (Label), and the bar's shade over all
	button.joint = button:CreateTexture(nil, "OVERLAY", nil, 2)
	button.joint:SetTexture("Interface\\HelpFrame\\CS_HelpTextures")
	button.joint:SetTexCoord(0.88867188, 0.92968750, 0.29687500, 0.53125000)
	button.joint:SetSize(TIP, 30)
	button.joint:SetPoint("LEFT")
	local shade = button:CreateTexture(nil, "OVERLAY", nil, 5)
	shade:SetTexture("Interface\\HelpFrame\\CS_HelpTextures_Tile", "REPEAT")
	shade:SetHorizTile(true)
	shade:SetTexCoord(0, 1, 0.25781250, 0.32421875)
	shade:SetPoint("TOPLEFT", 0, 2)
	shade:SetPoint("BOTTOMRIGHT", TIP, -2)
	button.ResetButton = CreateFrame("Button", nil, button, "UIResetButtonTemplate")
	button.ResetButton:SetFrameLevel(button:GetFrameLevel() + 10)
	button.ResetButton:SetPoint("CENTER", button, "TOPRIGHT", 7, -5)
	button.ResetButton:SetScript("OnClick", function()
		RA.db.mapProfs, RA.db.mapHide = nil, nil
		wipe(points)
		if button:IsMenuOpen() then button:CloseMenu() end
		Redraw()
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.MAP_FILTER, 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button.menuMixin = Skin()   -- before the menu: it is made with it
	button:SetupMenu(Menu)
	local function Shown()
		button:SetShown(WorldMapFrame:IsShown() and bar:IsShown())
		button.ResetButton:SetShown(not IsDefault())
		C_Timer.After(0, Label)   -- the path is laid out by then
	end
	bar:HookScript("OnSizeChanged", function() C_Timer.After(0, Label) end)
	WorldMapFrame:HookScript("OnShow", Shown)
	WorldMapFrame:HookScript("OnHide", function()
		if button:IsMenuOpen() then button:CloseMenu() end
		button:Hide()
	end)
	Shown()
end

-- The game's own picture behind its quest log, in our blue (user, 2026-12-28: a plain
-- ground was dull; then on every tab beside the map). It is very dark, a blue
-- laid over it would hide it: so its light alone, tinted, twice, on a ground darker
-- than our windows', which it brings back to about theirs. Without a picture
-- the ground is the windows'. On f, over its ground (base), as large as at;
-- gives what looks again whether the game has put another one; off: none, a window's
-- ground. The same in Quest Assistant for its tabs.
local UNDER, TINT = { 0.004, 0.016, 0.024 }, { 0.20, 0.50, 0.65 }
local function MapPicture(f, base, at)
	local two, last = {}, nil
	for i = 1, 2 do
		two[i] = f:CreateTexture(nil, "BACKGROUND", nil, i - 8)
		two[i]:SetPoint("TOPLEFT", at or f, "TOPLEFT")
		two[i]:SetPoint("BOTTOMRIGHT", at or f, "BOTTOMRIGHT")
		two[i]:Hide()
	end
	return function(off)
		local from = not off and QuestScrollFrame and QuestScrollFrame.Background
		local atlas = from and from.GetAtlas and from:GetAtlas()
		local file = from and not atlas and from:GetTexture() or nil
		local now = atlas or file
		if (now or off) == last then return end
		last = now or off
		ns.Look.Paint(base, now and UNDER or ns.Look.GROUND, off and ns.Look.GLASS or 1)
		for _, t in ipairs(two) do
			if atlas then
				t:SetAtlas(atlas)
			elseif file then
				t:SetTexture(file)
				t:SetTexCoord(from:GetTexCoord())
			end
			t:SetDesaturated(true)
			t:SetVertexColor(unpack(TINT))
			t:SetBlendMode("ADD")
			t:SetShown(now ~= nil)
		end
	end
end

-- A tab at the map's side, the look of Quest Assistant's beside it. UIParent's:
-- a child of the world map taints it.
local TAB_STEP = 46   -- tab to tab, as Quest Assistant's
local function MapTab(name, icon, tip)
	local tab = CreateFrame("CheckButton", name, UIParent)
	tab:SetFrameStrata("FULLSCREEN_DIALOG")
	tab:SetSize(32, 32)
	local frame = tab:CreateTexture(nil, "BACKGROUND")
	frame:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	frame:SetSize(64, 64)
	frame:SetPoint("TOPLEFT", -3, 11)
	tab:SetNormalTexture(icon)
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	if tab.GetCheckedTexture and tab:GetCheckedTexture() then tab:GetCheckedTexture():SetBlendMode("ADD") end
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(tip, 1, 1, 1)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	tab:Hide()
	return tab
end

-- ------------------------------------------------------------ the list on the map
-- Everyone the points stand for, by zone, each with the recipes, at the right
-- of a map that fills the screen (user, 2026-12-28), or with the quest log at the
-- map's side in its place, so that it hides no points. A button on the map opens it,
-- the cross closes it; one zone open at a time. Pointing at a line lights its
-- points on the map; a click on an NPC does what a click on the point does.
do
	local LIST_TOP, LIST_ROW, ZONE_H, SIDE, BAR_W = 46, 20, 24, 8, 18
	local APART = 6   -- around the open zone
	local BAND = { 0.060, 0.125, 0.160 }   -- under the heads, as in the tooltips
	local list, opener, measure
	local npcTab   -- the list's own tab at the map's side, under the coin (user, 2026-12-28)
	local open          -- the open zone's map; false: all closed; nil: not chosen yet
	local allowed = false   -- the shown map has points at all (not the world's)
	-- The open zone's recipes, by a click on a column's name (user, 2026-12-28); not
	-- kept. No key at first: by skill, the NPCs as they come.
	local recSort = { desc = false }
	-- The map whose list stays though nobody is left on it: the last profession
	-- was unticked in the list itself, and is to be ticked there again.
	local kept
	local ARROW = 16   -- beside the word Profession: it opens a menu

	local function Place() return WorldMapFrame:IsShown() and WorldMapFrame.ScrollContainer or nil end
	-- The quest log at the map's side: the list goes over it, opened anew each time
	-- (sideOn), else the map would open without the log.
	local sideOn = false
	local function Side()
		local log = QuestMapFrame
		return log and log:IsVisible() and (log:GetWidth() or 0) > 100 and log or nil
	end
	local function Open(on)
		if Side() then sideOn = on else RA.db.mapList = on or nil end
	end

	local function Ticked()
		for _, kind in ipairs(KINDS) do if Shows(kind) then return true end end
		return false
	end

	local function Wide(text, font)
		measure = measure or list:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		measure:Hide()
		measure:SetFontObject(font or "GameFontHighlight")
		measure:SetText(text)
		return math.ceil(measure:GetStringWidth())
	end

	-- { { map, name, low, high, levels, now, later, points } }, in the order of
	-- the menu's zones
	local function Zones()
		local zones, by, seen = {}, {}, {}
		for _, p in ipairs(shown) do
			local z = by[p.zone]
			if not z then
				z = { map = p.zone, name = RA.ZoneName(p.zone) or "", now = 0, later = 0, points = {} }
				z.low, z.high = RA.ZoneLevels(p.zone)
				z.levels = z.low and (z.low == z.high and tostring(z.low) or z.low .. "-" .. z.high) or ""
				by[p.zone], seen[p.zone] = z, {}
				zones[#zones + 1] = z
			end
			z.points[#z.points + 1] = p
			for _, r in ipairs(p.recipes) do   -- each once, however many have it
				if not seen[p.zone][r.spell] then
					seen[p.zone][r.spell] = true
					local key = r.status == "now" and "now" or "later"
					z[key] = z[key] + 1
				end
			end
		end
		SortLand(zones)
		return zones
	end

	-- { { point, its recipes } } in the order chosen; the NPCs by the first of theirs
	local function Sorted(points)
		local key, desc, groups = recSort.key, recSort.desc, {}
		for i, p in ipairs(points) do
			local recipes, value, at = BySkill(p.recipes), {}, {}
			for k, r in ipairs(recipes) do
				at[r] = k
				if key == "name" then value[r] = r.name
				elseif key == "prof" then value[r] = RA.ProfessionName(r.prof)
				elseif key == "skill" then value[r] = r.recipe.skill or 0
				elseif key == "cost" and p.kind ~= "quests" then
					local copper, _, favor, goods = RA.Price(r.recipe, p.seller)
					value[r] = favor and 1e12 + favor or goods and 1e12 + goods[1][2] or copper   -- another coin: after the money
				end
			end
			if key then
				table.sort(recipes, function(a, b)
					if value[a] ~= value[b] then return Before(value[a], value[b], desc) end
					return at[a] < at[b]
				end)
			end
			groups[i] = { p, recipes, value = value[recipes[1]], at = i }
		end
		if key then
			table.sort(groups, function(a, b)
				if a.value ~= b.value then return Before(a.value, b.value, desc) end
				return a.at < b.at
			end)
		end
		return groups
	end

	local function LightRow(row)
		for pin in pairs(live) do
			local on = false
			for _, p in ipairs(pin.points) do
				on = on or p == row.point or row.kind == "zone" and p.zone == row.zone
			end
			pin:Light(on)
		end
	end
	local function Unlight() for pin in pairs(live) do pin:Light(false) end end

	local function Enter(row)
		LightRow(row)
		if row.kind ~= "recipe" then return end
		local r = row.recipe
		GameTooltip:SetOwner(row, "ANCHOR_LEFT")
		if r.recipe.teach then GameTooltip:SetItemByID(r.recipe.teach) else GameTooltip:SetSpellByID(r.spell) end
		GameTooltip:Show()
	end

	local function Row(i)
		local row = list.rows[i]
		if row then return row end
		row = CreateFrame("Button", nil, list.content)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		local light = row:CreateTexture(nil, "HIGHLIGHT")
		light:SetAllPoints()
		light:SetColorTexture(0.35, 0.75, 0.85, 0.10)
		local under = row:CreateTexture(nil, "BORDER")
		under:SetHeight(1)
		under:SetPoint("BOTTOMLEFT")
		under:SetPoint("BOTTOMRIGHT")
		under:SetColorTexture(unpack(GRID))
		row.divs, row.cells = {}, {}
		for k = 1, 5 do   -- two sides, three before columns
			local t = row:CreateTexture(nil, "BORDER")
			t:SetWidth(1)
			t:SetColorTexture(unpack(GRID))
			row.divs[k] = t
		end
		for k = 1, 4 do
			local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			fs:SetWordWrap(false)
			row.cells[k] = fs
		end
		row:SetScript("OnEnter", Enter)
		row:SetScript("OnLeave", function()
			GameTooltip:Hide()
			Unlight()
		end)
		row:SetScript("OnClick", function(self)
			if self.kind == "zone" then
				if open == self.zone then open = false else open = self.zone end
				List.Refresh()
			elseif self.point then
				Unlight()
				GameTooltip:Hide()
				List.Go(self, { self.point })
			end
		end)
		list.rows[i] = row
		return row
	end

	-- The texts of a row in its columns: the first takes what the others leave.
	-- widths: of the 2nd on; indent: the first's; size: a head's or a row's font.
	-- Every text from its column's left (user, 2026-12-28); sums: R.SumRoom.
	local function Cells(row, w, texts, widths, indent, font)
		local right = 0
		for k = 4, 1, -1 do
			local fs, div = row.cells[k], k > 1 and row.divs[k + 1]
			local cw = widths[k - 1]
			local hit = row.hits and row.hits[k]
			if hit then
				hit:ClearAllPoints()
				hit:SetPoint("TOPRIGHT", -right, 0)
				hit:SetPoint("BOTTOMLEFT", row, k > 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", k > 1 and -right - cw - 10 or 0, 0)
			end
			fs:SetShown(texts[k] ~= nil)
			if div then div:SetShown(texts[k] ~= nil and cw ~= nil) end
			if texts[k] ~= nil then
				fs:SetFontObject(font)
				fs:SetTextColor(unpack(texts[k][2]))
				fs:SetText(texts[k][1])
				fs:ClearAllPoints()
				if k == 1 then
					fs:SetJustifyH("LEFT")
					fs:SetPoint("LEFT", indent, 0)
					fs:SetWidth(math.max(20, w - right - indent - 4))
				else
					fs:SetJustifyH("LEFT")
					fs:SetPoint("RIGHT", -right - 5, 0)
					fs:SetWidth(cw + 1)
					right = right + cw + 10
					div:ClearAllPoints()
					div:SetPoint("TOPLEFT", row, "TOPRIGHT", -right, 0)
					div:SetPoint("BOTTOMLEFT", row, "BOTTOMRIGHT", -right, 0)
				end
			end
		end
		for k, side in ipairs({ "LEFT", "RIGHT" }) do
			row.divs[k]:ClearAllPoints()
			row.divs[k]:SetPoint("TOP" .. side)
			row.divs[k]:SetPoint("BOTTOM" .. side)
		end
	end

	-- Where the menu of professions hangs: not on its arrow itself, which moves with
	-- the list as they are ticked, and the menu would go from under the mouse.
	local function PlaceMenu(arrow)
		local left = arrow:GetParent():GetLeft()   -- the column's
		if arrow:IsMenuOpen() or not left then return end
		list.menuAt:ClearAllPoints()
		list.menuAt:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, arrow:GetBottom())
	end

	local function HeadTip(at, title, tip, click)
		GameTooltip:SetOwner(at, "ANCHOR_TOP")
		GameTooltip:SetText(title, 1, 0.82, 0)
		if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
		GameTooltip:AddLine(click, 0.5, 0.8, 1, true)
		GameTooltip:Show()
	end

	local function HeadLight(f)
		local light = f:CreateTexture(nil, "HIGHLIGHT")
		light:SetAllPoints()
		light:SetColorTexture(0.35, 0.75, 0.85, 0.10)
	end

	-- The names of the columns on a row, each a button that sorts by it. cols:
	-- { key, word, tip, down first }
	local function Heads(row, sort, cols)
		row.hits = {}
		for k, col in ipairs(cols) do
			local hit = CreateFrame("Button", nil, row)
			HeadLight(hit)
			hit:SetScript("OnClick", function()
				SortBy(sort, col[1], col[4])
				List.Refresh()
				if sort == zoneSort then list.scroll:SetVerticalScroll(0) end
			end)
			hit:SetScript("OnEnter", function(self) HeadTip(self, col[2], col[3], L.SORT_TIP) end)
			hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
			row.hits[k] = hit
		end
	end

	-- The arrow beside the word Profession: the word sorts, the arrow opens the
	-- professions' ticks (user, 2026-12-28).
	local function ProfArrow(hit)
		local arrow = CreateFrame("DropdownButton", nil, hit)
		arrow:SetPoint("TOPRIGHT")
		arrow:SetPoint("BOTTOMRIGHT")
		arrow:SetWidth(ARROW + 4)
		HeadLight(arrow)
		local down = arrow:CreateTexture(nil, "ARTWORK")
		down:SetTexture("Interface\\Buttons\\UI-SortArrow")   -- it points down
		down:SetTexCoord(0, 0.5625, 0, 1)
		down:SetSize(9, 8)
		down:SetPoint("CENTER", 0, -1)
		down:SetVertexColor(unpack(ns.Look.GOLD))
		arrow.menuMixin = Skin()   -- before the menu: it is made with it
		if arrow.SetMenuAnchor and AnchorUtil then
			arrow:SetMenuAnchor(AnchorUtil.CreateAnchor("TOPLEFT", list.menuAt, "BOTTOMLEFT", 0, 0))
		end
		arrow:SetupMenu(function(_, root) ProfTicks(root) end)
		arrow:SetScript("OnEnter", function(self)
			if self:IsMenuOpen() then return end
			PlaceMenu(self)
			HeadTip(self, L.RCOL_PROF, nil, L.MAP_PROF_TIP)
		end)
		arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)
		list.profArrow = arrow
	end

	-- The columns by all there is, a closed zone's too: the list keeps its width.
	local function Widths(zones)
		-- no Now and Later here, all in one size of letters (user, 2026-12-30)
		local level = Wide(L.COL_LEVEL)
		-- the profession apart from the skill, no coordinates (user, 2026-12-28)
		local rec = { Wide(L.RCOL_PROF) + ARROW, Wide(L.RCOL_SKILL), Wide(L.RCOL_COST) }
		local names, recipes, seen = Wide(L.COL_ZONE), Wide(L.RCOL_RECIPE), {}
		local costs = {}
		for _, z in ipairs(zones) do
			names = math.max(names, Wide("+ " .. z.name))
			level = math.max(level, Wide(z.levels))
			for _, p in ipairs(z.points) do
				recipes = math.max(recipes, Wide(p.quest or p.name or "") + 20)   -- its icon
				for _, r in ipairs(p.recipes) do
					if p.kind ~= "quests" then costs[#costs + 1] = Cost(r.recipe, p.seller) end
					if not seen[r.spell] then
						seen[r.spell] = true
						recipes = math.max(recipes, Wide(r.name) + 18)
						rec[1] = math.max(rec[1], Wide(RA.ProfessionName(r.prof)))
						rec[2] = math.max(rec[2], Wide(tostring(r.recipe.skill or 0)))
					end
				end
			end
		end
		Wide("")   -- in the rows' font
		rec[3] = math.max(rec[3], ns.Reagents.CoinsW(costs, measure))
		-- Level over Skill, as wide; over Cost nothing, the line before it goes on (user,
		-- 2026-12-30)
		rec[2] = math.max(rec[2], level)
		local zone = { rec[2], rec[3] }
		return zone, rec, math.max(names + zone[1] + zone[2] + 20, recipes + rec[1] + rec[2] + rec[3] + 30) + 14, costs
	end

	-- full: as large as the room, over the quest log; bar: with room for the bar
	local function Fill(zones, room, most, full, bar)
		local Look = ns.Look
		local GOLD, WHITE = Look.GOLD, Look.WHITE
		-- over the quest log its picture is behind the rows, as behind the log's: no
		-- ground of their own, only a light band under an NPC (user, 2026-12-28)
		local well, band = Look.WELL, BAND
		if full then well, band = nil, { Look.LIGHT[1], Look.LIGHT[2], Look.LIGHT[3], 0.07 } end
		local zoneW, recW, w, costs = Widths(zones)
		local costCells = {}
		w = math.floor(full and most - 2 * SIDE - (bar and BAR_W or 0) or math.min(w, most - 2 * SIDE - BAR_W))
		-- one zone: open; else where you are, or the first
		local at = open
		if #zones == 1 and open ~= false then at = zones[1].map end
		local found = false
		for _, z in ipairs(zones) do found = found or z.map == at end
		if at ~= false and not found and zones[1] then
			local here = RA.PlayerZone()
			at = zones[1].map
			for _, z in ipairs(zones) do if z.map == here then at = here end end
			open = at
		end
		local n, y = 0, 0
		-- ground: the row's own colour, else the window's; row: not one of the many
		local function Add(kind, h, texts, widths, indent, font, ground, row)
			if not row then
				n = n + 1
				row = Row(n)
			end
			row.kind, row.zone, row.point, row.recipe = kind, nil, nil, nil
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetSize(w, h)
			row.bg:SetShown(ground ~= nil)
			if ground then row.bg:SetColorTexture(unpack(ground)) end
			row:EnableMouse(kind ~= "head" and kind ~= "none")
			Cells(row, w, texts, widths, indent, font)
			row:Show()
			y = y + h
			return row
		end
		-- The open zone is a block of its own (user, 2026-12-28: it was lost in the
		-- list): a gold frame, apart from the others, its name gold on a lighter
		-- ground, the recipes on a darker one. The other zones' names are white.
		list.box:Hide()
		-- the one it is sorted by: white
		local function Head(sort, key, word) return { word, sort.key == key and WHITE or GOLD } end
		local headed = false
		local function RecipeHead()
			headed = true
			Add("head", LIST_ROW, { Head(recSort, "name", L.RCOL_RECIPE), Head(recSort, "prof", L.RCOL_PROF),
				Head(recSort, "skill", L.RCOL_SKILL), Head(recSort, "cost", L.RCOL_COST) }, recW, 6,
				"GameFontNormal", well, list.recHead)
		end
		if not zones[1] then   -- kept: its menu is there to tick a profession again
			RecipeHead()
			Add("none", LIST_ROW, { { L.MAP_NOBODY, Look.GREY } }, recW, 6, "GameFontHighlight")
		end
		for i, z in ipairs(zones) do
			local isOpen = z.map == at
			if isOpen and i > 1 then y = y + APART end
			local top = y
			Add("zone", ZONE_H, { { (isOpen and "- " or "+ ") .. z.name, isOpen and GOLD or WHITE }, { z.levels, ZoneColor(z) }, { "", WHITE } },
				zoneW, 6, "GameFontHighlight",
				isOpen and Look.PICKED or nil).zone = z.map
			if isOpen then
				list.openAt = top
				RecipeHead()
				for _, group in ipairs(Sorted(z.points)) do
					local p = group[1]
					Add("npc", LIST_ROW, { { ("|T%s:14|t %s"):format(ICON[p.kind], p.quest or p.name or ""), GOLD } }, recW, 6, "GameFontHighlight", band).point = p
					for _, r in ipairs(group[2]) do
						local cost = p.kind == "quests" and "" or Cost(r.recipe, p.seller)
						local row = Add("recipe", LIST_ROW, { { r.name, RA.RecipeColor(r) },
							{ RA.ProfessionName(r.prof), WHITE },
							-- in the colour of what it gives you, as in the window (user, 2026-12-28)
							{ r.recipe.skill or 0, RA.SkillColor(r.spell, r.recipe, r.prof) },
							{ cost, WHITE } }, recW, 24, "GameFontHighlight", well)
						row.point, row.recipe = p, r
						costCells[#costCells + 1] = row.cells[4]
					end
				end
				list.box:ClearAllPoints()
				list.box:SetPoint("TOPLEFT", 0, -top)
				list.box:SetSize(w, y - top)
				list.box:Show()
				if i < #zones then y = y + APART end
			end
		end
		ns.Reagents.LineCoins(costCells, costs)   -- by all there is, as the widths
		for fs, room in pairs(ns.Reagents.SumRoom(costCells)) do
			fs:SetJustifyH("RIGHT")
			fs:SetPoint("RIGHT", room - recW[3] - 5, 0)
			fs:SetWidth(room + 1)
		end
		for i = n + 1, #list.rows do list.rows[i]:Hide() end
		if not headed then list.recHead:Hide() end   -- not before: its menu would close
		list.head:SetSize(w, ZONE_H)
		Cells(list.head, w, { Head(zoneSort, "name", L.COL_ZONE), Head(zoneSort, "levels", L.COL_LEVEL),
			{ "", WHITE } }, zoneW, 6, "GameFontNormal")
		-- words over the table, not in it: lines there hung in the air (user, 2026-12-30)
		for _, div in ipairs(list.head.divs) do div:Hide() end
		-- as high as its rows, the bar only when they don't fit
		local above = LIST_TOP + ZONE_H
		local fits = above + y + SIDE <= room
		local scrollBar = list.scroll.ScrollBar
		if scrollBar then scrollBar:SetShown(not fits) end
		list.content:SetSize(w, math.max(1, y))
		if full then list:SetSize(most, room)
		else list:SetSize(w + 2 * SIDE + (fits and 0 or BAR_W), fits and above + y + SIDE or room) end
		if fits then list.scroll:SetVerticalScroll(0) end
		return fits, room - above - SIDE, y
	end

	local function Build()
		if list then return end
		local Look = ns.Look
		-- UIParent's, as the others: a child of the world map taints it
		list = CreateFrame("Frame", "RecipeAssistantMapList", UIParent)
		list:SetFrameStrata("FULLSCREEN_DIALOG")
		list:SetFrameLevel(5)
		list:EnableMouse(true)
		list:EnableMouseWheel(true)   -- else the map under it zooms
		list:SetScript("OnMouseWheel", function() end)
		local base = list:CreateTexture(nil, "BACKGROUND", nil, -8)
		base:SetAllPoints()
		Look.Paint(base, Look.GROUND, Look.GLASS)
		Look.Edge(list, 3, Look.RIM)
		Look.Edge(list, 0, Look.BRONZE)
		list.Picture = MapPicture(list, base)
		Look.Icon(list, ICON.vendors):SetPoint("CENTER", list, "TOPLEFT", 28, -23)
		list.title = list:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		list.title:SetPoint("LEFT", list, "TOPLEFT", 53, -23)
		list.title:SetTextColor(unpack(Look.GOLD))
		Look.Font(list.title)
		list.title:SetText(L.MAP_LIST)
		local close = CreateFrame("Button", nil, list, "UIPanelCloseButton")
		close:SetSize(20, 20)
		close:SetPoint("TOPRIGHT", -5, -5)
		Look.Close(close, 2)
		close:SetScript("OnClick", function()
			kept = nil
			Open(false)
			List.Refresh()
		end)
		list.menuAt = CreateFrame("Frame", nil, UIParent)
		list.menuAt:SetSize(1, 1)
		list.rows = {}
		list.scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
		list.scroll:SetPoint("TOPLEFT", SIDE, -LIST_TOP - ZONE_H)
		list.scroll:SetPoint("BOTTOMRIGHT", -SIDE, SIDE)
		list.content = CreateFrame("Frame", nil, list.scroll)
		list.content:SetSize(1, 1)
		list.scroll:SetScrollChild(list.content)
		local bar = list.scroll.ScrollBar
		if bar then
			bar:ClearAllPoints()
			bar:SetPoint("TOPRIGHT", list, "TOPRIGHT", -6, -LIST_TOP - 16)
			bar:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -6, SIDE + 16)
		end
		-- the columns' names, over the scrolled part: a row's cells and lines
		local rows = list.rows
		list.rows, list.content = {}, list
		list.head = Row(1)
		list.content = list.scroll:GetScrollChild()
		list.rows = {}
		list.recHead = Row(1)   -- the open zone's: one, wherever it is, for its menu
		list.rows = rows
		list.head:SetPoint("TOPLEFT", SIDE, -LIST_TOP)
		list.head:EnableMouse(false)
		Heads(list.head, zoneSort, { { "name", L.COL_ZONE, L.COL_TIP_ZONE }, { "levels", L.COL_LEVEL, L.COL_TIP_LEVEL } })
		Heads(list.recHead, recSort, { { "name", L.RCOL_RECIPE }, { "prof", L.RCOL_PROF },
			{ "skill", L.RCOL_SKILL, L.RCOL_TIP_SKILL }, { "cost", L.RCOL_COST } })
		ProfArrow(list.recHead.hits[2])
		list.box = CreateFrame("Frame", nil, list.content)
		list.box:SetFrameLevel(list.content:GetFrameLevel() + 5)   -- its lines over the rows
		Look.Edge(list.box, 0, Look.BRONZE)
		list:Hide()
		-- under the menus of the button above the map while they are open
		for _, b in pairs({ button, list.profArrow }) do
			if b.OnMenuOpened and b.OnMenuClosed then
				hooksecurefunc(b, "OnMenuOpened", function()
					list:SetFrameStrata("FULLSCREEN")
					GameTooltip:Hide()
				end)
				hooksecurefunc(b, "OnMenuClosed", function() list:SetFrameStrata("FULLSCREEN_DIALOG") end)
			end
		end
	end

	local function OpenList()
		GameTooltip:Hide()
		if Side() then RecipeAssistant_MapPanelHide() end   -- the drops' list, in that place
		Open(true)
		if not Ticked() then
			-- nobody is on the map: all who sell or teach
			RA.db.mapHide.vendors = nil
			Set("mapHide", "trainers", nil)
		else
			List.Refresh()
		end
	end

	-- Under the coin, or in its place where the zone has no drops.
	local function PlaceNpcTab()
		local coin = _G.RecipeAssistantMapTab
		if not (npcTab and coin) then return end
		-- its strata too, both tabs'
		if not coin:IsShown() or npcTab.raOutside == nil then pcall(RecipeAssistant_PlaceMapTab) end
		npcTab:ClearAllPoints()
		npcTab:SetPoint("TOP", coin, "TOP", 0, coin:IsShown() and -TAB_STEP or 0)
	end
	local function BuildNpcTab()
		local coin = _G.RecipeAssistantMapTab
		if npcTab or not coin then return end
		npcTab = MapTab("RecipeAssistantMapNpcTab", "Interface\\Icons\\INV_Misc_Bag_10", L.MAP_LIST)
		npcTab:SetScript("OnClick", function()
			if RecipeAssistant_SideList() then
				kept = nil
				Open(false)
				List.Refresh()
			else
				OpenList()
			end
		end)
		coin:HookScript("OnShow", PlaceNpcTab)
		coin:HookScript("OnHide", PlaceNpcTab)
	end

	local function BuildOpener()
		if opener then return end
		opener = ns.Look.Button(UIParent, 80, 24, L.MAP_LIST)
		opener:SetFrameStrata("FULLSCREEN_DIALOG")
		opener:SetScript("OnClick", OpenList)
		opener:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText(RA.TITLE, 1, 1, 1)
			GameTooltip:Show()
		end)
		opener:SetScript("OnLeave", function() GameTooltip:Hide() end)
		opener:Hide()
	end

	-- Over the quest log now: Quest Assistant hides what is under it, no tab lit
	function RecipeAssistant_SideList() return list ~= nil and list:IsShown() and list.side or false end
	local wasSide = false
	local function TellTabs()
		local now = RecipeAssistant_SideList()
		if npcTab then npcTab:SetChecked(now) end   -- a click changes it by itself
		if now == wasSide then return end
		wasSide = now
		if QuestAssistant_LogGlass then pcall(QuestAssistant_LogGlass) end
		if QuestAssistant_PaintMapTabs then pcall(QuestAssistant_PaintMapTabs) end
	end

	-- another tab of the map's side was clicked: that place is its
	function List.CloseSide()
		if not sideOn then return end
		sideOn = false
		List.Refresh()
	end

	-- now: the points are drawn anew, on a map that can have them or not.
	function List.Refresh(can)
		if can ~= nil then allowed = can end
		local at = allowed and Place()
		-- nobody on this map: no window, its button pale (user, 2026-12-28); the
		-- list is back by itself where there is someone
		-- emptied by its own menu it stays, till another map
		local some, map = shown[1] ~= nil, WorldMapFrame:GetMapID()
		if list and list:IsShown() and list.profArrow:IsMenuOpen() then kept = map
		elseif some or kept ~= map then kept = nil end
		some = some or kept ~= nil
		local side = at and Side()
		local wanted = RA.db.mapList
		if side then wanted = sideOn end
		local on = at and wanted and Ticked() and some
		if at then BuildOpener() end
		if opener then
			opener:SetShown(at and not on or false)
			opener:SetEnabled(some or not Ticked())
			if at then
				opener:ClearAllPoints()
				opener:SetPoint("TOPRIGHT", at, "TOPRIGHT", -8, -8)
			end
		end
		if side then BuildNpcTab() end
		if npcTab then
			npcTab:SetShown(side and true or false)
			npcTab:SetEnabled(some or not Ticked())   -- pale as the button
			npcTab:SetAlpha((some or not Ticked()) and 1 or 0.5)
			if side then PlaceNpcTab() end
		end
		if not on then
			if list and list:IsShown() then
				list:Hide()
				Unlight()
			end
			TellTabs()
			if QuestAssistant_PlaceMapList then pcall(QuestAssistant_PlaceMapList) end
			return
		end
		Build()
		list:ClearAllPoints()
		list.side = side ~= nil
		list.Picture(not side)   -- beside the map as the other tabs, on it a window
		list:SetFrameLevel(side and 100 or 5)   -- over the lists of the other tabs
		local by = (side or at):GetEffectiveScale() / list:GetEffectiveScale()
		local was, zones = list.openWas, Zones()
		local fits, view, all
		if side then
			list:SetPoint("TOPLEFT", side, "TOPLEFT")
			local h, w = side:GetHeight() * by, side:GetWidth() * by
			fits, view, all = Fill(zones, h, w, true)
			if not fits then fits, view, all = Fill(zones, h, w, true, true) end
		else
			list:SetPoint("TOPRIGHT", at, "TOPRIGHT", -8, -8)
			fits, view, all = Fill(zones, at:GetHeight() * by - 16, at:GetWidth() * by * 0.4)
		end
		list:Show()
		TellTabs()
		-- another zone opened: its head at the top, else out of sight
		if not fits and was ~= open and open then
			list.scroll:UpdateScrollChildRect()
			list.scroll:SetVerticalScroll(math.max(0, math.min(list.openAt or 0, all - view)))
		end
		list.openWas = open
		if QuestAssistant_PlaceMapList then pcall(QuestAssistant_PlaceMapList) end
		-- the mouse still on a line that is another now
		for _, row in ipairs(list.rows) do
			if row:IsShown() and list.scroll:IsMouseOver() and row:IsMouseOver() then LightRow(row) end
		end
	end

	-- Quest Assistant's list of a zone comes to the same corner: left of the
	-- list, under its button (user's picture, 2026-12-28: one lay on the other).
	-- The frame there and the corner of it to hang on.
	function RecipeAssistant_MapCorner()
		if list and list:IsShown() then return list, "TOPLEFT", -4, 0 end
		if opener and opener:IsShown() then return opener, "BOTTOMRIGHT", 0, -6 end
	end

	-- The map opened, closed, made small or large
	function List.Hook()
		local function Again() C_Timer.After(0, function() List.Refresh() end) end
		WorldMapFrame:HookScript("OnShow", Again)
		WorldMapFrame:HookScript("OnHide", function()
			sideOn = false
			List.Refresh()
		end)
		if QuestMapFrame then
			QuestMapFrame:HookScript("OnShow", Again)
			QuestMapFrame:HookScript("OnHide", Again)
			QuestMapFrame:HookScript("OnSizeChanged", Again)
		end
		if WorldMapFrame.ScrollContainer then WorldMapFrame.ScrollContainer:HookScript("OnSizeChanged", Again) end
	end
end

-- ------------------------------------------------------------ mobs to farm
-- The zone's mobs most worth killing for their profession loot (user,
-- 2026-12-13: "the top 10 on the map when you open the zone, so it shows"):
-- a coin at the densest spot of each, what a kill brings under it, green
-- when its loot's price rises, red when it falls. Counted when the map shows
-- the zone, not by itself.
local FARM = "RecipeAssistantFarmPinTemplate"
RecipeAssistantFarmPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}

function RecipeAssistantFarmPinMixin:OnLoad()
	if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
	if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

function RecipeAssistantFarmPinMixin:OnAcquired(mob)
	self.mob = mob
	self:SetPosition(mob.x / 100, mob.y / 100)
	-- under the coin only its loot's price move, no sum (user, 2026-12-13)
	self.Label:SetText(ns.Reagents.TrendText(mob.trend))
end

function RecipeAssistantFarmPinMixin:OnMouseEnter()
	local m, R = self.mob, ns.Reagents
	local tip = GameTooltip
	tip:SetOwner(self, "ANCHOR_RIGHT")
	tip:AddLine(m.name, 1, 0.3, 0.3)
	tip:AddLine((m.lo == m.hi and tostring(m.lo) or (m.lo .. "-" .. m.hi)) .. "  " .. ("(%d)"):format(m.count),
		0.8, 0.8, 0.8)
	tip:Show()
	R.DrawLoot(tip, R.LootTable(m.list, m.perKill))
end

function RecipeAssistantFarmPinMixin:OnMouseLeave() GameTooltip:Hide() end

function RecipeAssistantFarmPinMixin:OnMouseUp(button, upInside)
	if button == "LeftButton" and (upInside or (upInside == nil and self:IsMouseOver())) then
		RA.Waypoint(self.mob.map, self.mob.x, self.mob.y, self.mob.name)
	end
end

local farm = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin)
if farm then
	function farm:RemoveAllData() self:GetMap():RemoveAllPinsByTemplate(FARM) end
	function farm:RefreshAllData()
		self:RemoveAllData()
		if not (RA.db and RA.db.mapPins and ns.Reagents and ns.Reagents.ZoneFarm) then return end
		local map = self:GetMap()
		local mapID = map:GetMapID()
		local info = mapID and C_Map.GetMapInfo(mapID)
		local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
		if not (info and info.mapType == ZONE) then return end
		-- no coins on the map any more (user, 2026-12-13: "take the coins off
		-- the map"): the zone's drops are the list beside it
		local okList, err = pcall(Pins.PanelRefresh, mapID)
		if not okList then geterrorhandler()(err) end
	end
end

-- ------------------------------------------------------------ the map's drop tab
-- A coin button under the map's side tabs; it opens, over the quest log's
-- place, the list of the profession reagents that drop in the zone the map
-- shows: price, move, chance where known, mobs (user, 2026-12-13: "a third
-- tab, the items of this zone as a list"). Pointing at a row puts its mobs
-- on the map. Our own frames over theirs: nothing of the quest log changed.
local panel, tabButton, panelMap
local PANEL_ROW = 16
local BAR = 18   -- a part's bar (the accordion)
local COLS = { { "name" }, { "rate" }, { "price" }, { "trend" }, { "mobs" } }
local GAP = 6

-- Under the second tab from the top, the gap between the first two kept:
-- the tabs taken as they stand on the screen, not by name, since one of the
-- named ones is there but empty on this client (user, 2026-12-13: a gap
-- above the coin, twice).
local QA_TOP, QA_STEP = -34, 46   -- Quest Assistant's map tabs: the first, from the map's top; tab to tab
local function Loaded(name)
	local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return f and f(name)
end

-- Quest Assistant's tabs may start lower, under other addons' buttons down
-- the map's edge (user, 2026-12-15: Spoken's): this one goes with them.
local function QAShift()
	return (QuestAssistant_MapTabShift and QuestAssistant_MapTabShift()) or 0
end

local PlaceTab
function PlaceTab()
	if not tabButton then return end
	-- Outside the map in its own strata, so a window over the map covers the tabs
	-- too (user, 2026-12-30: they lay over the Dungeon Journal); on a map filling
	-- the screen over it. As Quest Assistant's.
	do
		local f = WorldMapFrame.BorderFrame or WorldMapFrame
		local right = f:GetRight()
		local outside = right ~= nil
			and right + 40 <= UIParent:GetRight() * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
		for _, t in pairs({ tabButton, _G.RecipeAssistantMapNpcTab }) do
			if t.raOutside ~= outside then
				t.raOutside = outside
				t:SetFrameStrata(outside and f:GetFrameStrata() or "FULLSCREEN_DIALOG")
				t:SetFrameLevel(50)
			end
		end
	end
	-- Quest Assistant's two tabs are the ones that show on this client: the
	-- third in their row, as they stand (outside the map's right edge, or in
	-- it on a map filling the screen)
	if Loaded("QuestAssistant") then
		-- the border's edge, as Quest Assistant's: it goes out with the wider
		-- quest log
		local f = WorldMapFrame.BorderFrame or WorldMapFrame
		local right = f:GetRight()
		local screen = UIParent:GetRight() * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
		local shift = QAShift()
		tabButton:ClearAllPoints()
		if right and right + 40 <= screen then
			tabButton:SetPoint("TOPLEFT", f, "TOPRIGHT", 1, QA_TOP - shift - 2 * QA_STEP)
		else
			tabButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, QA_TOP - shift - 2 * QA_STEP)
		end
		return
	end
	local q, tabs, seen = QuestMapFrame, {}, {}
	if q then
		for key, t in pairs(q) do
			if type(key) == "string" and key:find("Tab$") and type(t) == "table" and t.GetTop and t ~= tabButton
				and not seen[t] and t:IsShown() and t:GetTop() and t:GetWidth() > 10 then
				seen[t] = true
				tabs[#tabs + 1] = t
			end
		end
	end
	table.sort(tabs, function(a, b) return a:GetTop() > b:GetTop() end)
	tabButton:ClearAllPoints()
	local first, second = tabs[1], tabs[2]
	if second then
		-- the same step, top to top, as from the first to the second
		local step = math.floor(first:GetTop() - second:GetTop() + 0.5)
		tabButton:SetPoint("TOP", second, "TOP", 0, -step)
	elseif first then
		tabButton:SetPoint("TOP", first, "BOTTOM", 0, -2)
	else
		tabButton:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 2, -140)
	end
end
-- Quest Assistant calls it when its tabs move (MapZones.lua)
RecipeAssistant_PlaceMapTab = PlaceTab

local function RowDots(e)
	local R = ns.Reagents
	local dots = {}
	for i, npc in ipairs(e.mobs) do
		local name = R.Get("Npc", "name", npc)
		local color = R.MOB_COLORS and R.MOB_COLORS[((i - 1) % #R.MOB_COLORS) + 1]
		for _, p in ipairs(R.Spawns("Npc", npc)) do
			if not panelMap or p[1] == panelMap then
				dots[#dots + 1] = { p[1], p[2], p[3], name, R.Levels(npc), color }
			end
		end
	end
	return dots
end

-- Rows clicked: their dots stay, each click adding one, a second click on
-- the same row taking it off; the mouse on a row: its dots till it leaves
-- (user, 2026-12-14: "hover shows while held, a click adds, hovered and
-- not clicked: gone"). A right-click on a row lets all of them go (user,
-- 2026-12-14: "how to take the whole bunch off"); so does a right-click on
-- a dot, or other dots put on the map (an Alt-click).
local pinned = {}
local function Pinned() return pinned end
if ns.ReagentMap then
	ns.ReagentMap.OnReplace = function()
		if #pinned == 0 then return end
		pinned = {}
		if panel and panel:IsShown() then pcall(Pins.PanelRefresh) end
	end
end

local function ShowPinned()
	local M, R = ns.ReagentMap, ns.Reagents
	if not (M and M.ShowDots and M.Clear) then return end
	local dots, names = {}, {}
	for _, p in ipairs(pinned) do
		for _, d in ipairs(p.dots) do dots[#dots + 1] = d end
		names[#names + 1] = R.ItemLabel(p.item)
	end
	if #dots == 0 then
		if M.Dots and M.Dots() and not (M.Item and M.Item()) then M.Clear(true) end
		return
	end
	M.ShowDots(table.concat(names, ", "), "drop", dots, true)
end

local function TogglePin(e)
	local list = Pinned()
	for i, p in ipairs(list) do
		if p.item == e.item then
			table.remove(list, i)
			ShowPinned()
			return
		end
	end
	list[#list + 1] = { item = e.item, dots = RowDots(e) }
	ShowPinned()
end

local function IsPinned(item)
	for _, p in ipairs(Pinned()) do if p.item == item then return true end end
	return false
end

-- On a wide panel (Quest Assistant widens the quest log) the rows are higher
-- (user, 2026-12-24), as its own list's on the tab beside, and the texts one
-- size with the quest log's, the heads larger (user, 2026-12-28). On the
-- game's own, 330 wide, the small ones: the columns would leave the names no room.
local WIDE_FROM = 360
local big = false

local function TextSize(f, head)
	local wide = head and "GameFontNormal" or "GameFontHighlight"
	for _, fs in pairs(f.cells) do
		local justify = fs:GetJustifyH()
		fs:SetFontObject(big and (head and ns.Look.HEAD or wide) or wide .. "Small")
		fs:SetJustifyH(justify)
		fs:SetWordWrap(false)
	end
end

local function PanelSize()
	local now = (panel:GetWidth() or 0) >= WIDE_FROM
	if now == big then return end
	big = now
	PANEL_ROW, BAR = big and 20 or 16, big and 24 or 18
	for _, sec in ipairs(panel.parts) do
		sec.bar:SetHeight(BAR)
		sec.head:SetHeight(PANEL_ROW + 2)
		TextSize(sec.head, true)
		for _, row in ipairs(sec.rows) do
			row:SetHeight(PANEL_ROW)
			TextSize(row)
		end
	end
end

-- The table's upright lines on a row or a head: its sides, and one before each
-- column but the name's (LayCells puts those in their places).
local function Uprights(f)
	f.divs = {}
	for i = 1, #COLS + 1 do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetWidth(1)
		t:SetColorTexture(unpack(GRID))
		f.divs[i] = t
	end
	for i, side in ipairs({ "LEFT", "RIGHT" }) do
		f.divs[i]:SetPoint("TOP" .. side)
		f.divs[i]:SetPoint("BOTTOM" .. side)
	end
end

local function PanelRow(sec, i)
	local row = sec.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, sec.content)
	row:SetHeight(PANEL_ROW)
	row.cells = {}
	for _, c in ipairs(COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		row.cells[c[1]] = fs
	end
	TextSize(row)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
	local under = row:CreateTexture(nil, "BORDER")
	under:SetHeight(1)
	under:SetPoint("BOTTOMLEFT")
	under:SetPoint("BOTTOMRIGHT")
	under:SetColorTexture(unpack(GRID))
	Uprights(row)
	local on = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	on:SetAllPoints()
	on:SetColorTexture(0.35, 0.75, 0.85, 0.18)
	on:Hide()
	row.on = on
	row:SetScript("OnEnter", function(self)
		local M, R = ns.ReagentMap, ns.Reagents
		if self.e and M and M.Peek and not IsPinned(self.e.item) then
			M.Peek(R.ItemLabel(self.e.item), "drop", RowDots(self.e))
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.e and GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.e.item) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
	end)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
		if button == "RightButton" then
			pinned = {}
			ShowPinned()
		elseif self.e then
			TogglePin(self.e)
		end
		Pins.PanelRefresh()
	end)
	sec.rows[i] = row
	return row
end

-- each column as wide as its widest text, its head's included; the name
-- takes what is left (user, 2026-12-13: "Chance, Trend, M do not fit")
local function Widths(sec, n, w)
	local widths, used = {}, 0
	for k = 2, #COLS do
		local key, most = COLS[k][1], sec.head.cells[COLS[k][1]]:GetStringWidth() or 0
		for i = 1, n do most = math.max(most, ns.Reagents.CellW(sec.rows[i].cells[key])) end
		widths[key] = math.ceil(most) + GAP
		used = used + widths[key]
	end
	widths.name = math.max(60, w - 8 - used)
	return widths
end

-- Heads and values alike from their column's left (user, 2026-12-28). block: how
-- wide the prices are, their coins under each other.
local function LayCells(row, widths, block)
	local x = 4
	for i, c in ipairs(COLS) do
		local fs, cw = row.cells[c[1]], widths[c[1]]
		if i > 1 then
			local t = row.divs[i + 1]
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", row, "TOPLEFT", x + 1, 0)
			t:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x + 1, 0)
		end
		fs:ClearAllPoints()
		if c[1] ~= "name" then
			local sum = block and c[1] == "price" and ns.Reagents.HasCoins(fs)
			fs:SetPoint("LEFT", row, "LEFT", x + GAP, 0)
			fs:SetWidth(sum and block or cw - GAP)
			fs:SetJustifyH(sum and "RIGHT" or "LEFT")
		else
			fs:SetPoint("LEFT", row, "LEFT", x, 0)
			fs:SetWidth(cw - 4)
		end
		x = x + cw
	end
end

-- A head clicked sorts by its column, again the other way; none: a known
-- chance first, highest down, then price (user, 2026-12-13: "sorting")
local function Sorted(sec, list)
	local R = ns.Reagents
	if R and R.SortItems then R.SortItems(list, sec.sortKey, sec.sortDesc) end
	return list
end

-- One part's rows, w wide; the height they take back
local function Fill(sec, list, w)
	local R = ns.Reagents
	for _, c in ipairs(COLS) do
		local fs = sec.head.cells[c[1]]
		fs:SetTextColor(unpack(sec.sortKey == c[1] and ns.Look.WHITE or ns.Look.GOLD))
	end
	sec.content:SetWidth(w)
	for i, e in ipairs(list) do
		local row = PanelRow(sec, i)
		row.e = e
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(i - 1) * PANEL_ROW)
		row:SetPoint("RIGHT", sec.content, "RIGHT")
		row.on:SetShown(IsPinned(e.item))
		row.cells.name:SetText(R.ItemLabel(e.item))
		row.cells.rate:SetText(e.chance and (R.Percent(e.chance) .. (e.own and "*" or "")) or "-")
		row.cells.price:SetText(e.price and R.Coins(e.price) or "")
		row.cells.trend:SetText(R.TrendText(e.trend))
		row.cells.mobs:SetText(tostring(#e.mobs))
		row:Show()
	end
	local prices = {}
	for i = 1, #list do prices[i] = sec.rows[i].cells.price end
	R.LineCoins(prices)
	local widths = Widths(sec, #list, w)
	LayCells(sec.head, widths)
	local block = SumsWide(prices)
	for i = 1, #list do LayCells(sec.rows[i], widths, block) end
	for i = #list + 1, #sec.rows do sec.rows[i]:Hide() sec.rows[i].e = nil end
	sec.content:SetHeight(math.max(1, #list * PANEL_ROW))
	sec.bar.label:SetText(("%s %s (%d)"):format(sec.open and "-" or "+", sec.title, #list))
	return #list * PANEL_ROW
end

-- The two parts one under the other, each under its bar; a bar clicked
-- opens its part and shuts the other (user, 2026-12-14: an accordion, the
-- profession drops and the rest; 2026-12-28: one open at a time).
-- A part with nothing in this zone is not shown, its bar neither (user,
-- 2026-12-14: "if empty, hide")
local PANEL_TOP = 46   -- under the zone's name
local function Lay(needA, needB, showA, showB)
	local a, b = panel.parts[1], panel.parts[2]
	local around = PANEL_ROW + 2 + 2 + 6   -- its column heads, the gaps
	local bars = (showA and 1 or 0) + (showB and 1 or 0)
	local avail = math.max(0, (panel:GetHeight() or 0) - PANEL_TOP - 8 - bars * (BAR + 2))
	local openA, openB = showA and a.open, showB and b.open
	local hA, hB = 0, 0
	if openA then hA = math.floor(math.min(needA + around, avail)) end
	if openB then hB = math.floor(math.min(needB + around, avail)) end
	a.bar:SetShown(showA)
	a.body:SetShown(openA and true or false)
	a.body:SetHeight(math.max(1, hA))
	b.bar:SetShown(showB)
	b.bar:ClearAllPoints()
	if showA then
		local above = openA and a.body or a.bar
		b.bar:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
		b.bar:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -2)
	else
		b.bar:SetPoint("TOPLEFT", 8, -PANEL_TOP)
		b.bar:SetPoint("TOPRIGHT", -8, -PANEL_TOP)
	end
	b.body:SetShown(openB and true or false)
	b.body:SetHeight(math.max(1, hB))
end

local laying
local SidePanel
-- Nothing drops in the zone (a city): no list, no coin tab; the quest log
-- shows. Both come back on a zone that has drops.
function Pins.PanelRefresh(mapID)
	panelMap = mapID or panelMap
	if laying then return end
	-- the list closed: nothing counted (2026-12-14: counting on every
	-- map open, list shut, is the likely reason Questie's "!" went missing)
	if not (RA.db and RA.db.mapPanel) then
		if tabButton and SidePanel and SidePanel() then tabButton:Show() end
		return
	end
	local R = ns.Reagents
	local la = (R and R.ZoneItems and panelMap) and R.ZoneItems(panelMap) or {}
	local lb = (R and R.ZoneOther and panelMap) and R.ZoneOther(panelMap) or {}
	local ready = R and R.zonesIndexed
	local empty = ready and #la == 0 and #lb == 0
	if tabButton and SidePanel and SidePanel() then tabButton:SetShown(not empty) end
	if not panel then return end
	if empty then
		if panel:IsShown() then panel:Hide() end
		return
	end
	if not panel:IsShown() then
		-- hidden for an empty zone, wanted open: back (its OnShow lays it)
		if RA.db and RA.db.mapPanel and SidePanel and SidePanel() then panel:Show() end
		return
	end
	laying = true
	local ok, err = pcall(function()
		local a, b = panel.parts[1], panel.parts[2]
		PanelSize()
		panel.title:SetText(panelMap and RA.ZoneName(panelMap) or "")
		Sorted(a, la)
		Sorted(b, lb)
		-- the open part; it has nothing in this zone: the other
		local hasA, hasB = #la > 0 or not ready, #lb > 0
		local open = RA.db.mapPart
		if open == nil or open == a.key and not hasA then open = hasA and a.key or b.key end
		if open == b.key and not hasB then open = a.key end
		a.open, b.open = open == a.key, open == b.key
		-- the width it has now; not known on the frame it opens in, so laid
		-- again when its size comes (OnSizeChanged)
		local w = a.scroll:GetWidth() or 0
		if w < 100 then w = math.max(200, (panel:GetWidth() or 0) - 36) end
		Lay(Fill(a, la, w), Fill(b, lb, w), hasA, hasB)
		-- still gathering after the login: said so, not an empty list (user,
		-- 2026-12-13: "one may think it does not work"); filled when done
		panel.loading:SetShown(a.open and #la == 0 and not ready)
	end)
	laying = false
	if not ok then error(err, 0) end
end

-- over the whole side panel, as large as Quest Assistant's list on its tab
-- (user, 2026-12-28: each tab looked its own way)
local function Anchor()
	local host = QuestMapFrame
	panel:ClearAllPoints()
	if not host then
		panel:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", -330, -70)
		panel:SetSize(320, 400)
		return
	end
	panel:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
end

-- the map's side panel open: where our tab and list go
function SidePanel()
	if not (RA.db and RA.db.mapPins) then return false end   -- off in Options: no tab, no list
	local f = QuestMapFrame
	return WorldMapFrame:IsShown() and f and f:IsShown() and f:IsVisible() and (f:GetWidth() or 0) > 100
end

-- A part: its bar (click: fold), and under it the column heads (click:
-- sort) and the rows, scrolled
local function MakePart(key, title, nameWord)
	local sec = { rows = {}, title = title, key = key }   -- .open: PanelRefresh
	RA.db.mapParts = nil   -- each folded by itself, before
	sec.bar = CreateFrame("Button", nil, panel)
	sec.bar:SetHeight(BAR)
	local line = sec.bar:CreateTexture(nil, "BORDER")
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetColorTexture(unpack(GRID))
	local hl = sec.bar:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
	sec.bar.label = sec.bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	ns.Look.Big(sec.bar.label)
	sec.bar.label:SetTextColor(unpack(ns.Look.GOLD))
	sec.bar.label:SetPoint("LEFT", 6, 0)
	sec.bar:SetScript("OnClick", function()
		RA.db.mapPart = not sec.open and key or false
		Pins.PanelRefresh()
	end)
	sec.body = CreateFrame("Frame", nil, panel)
	sec.body:SetPoint("TOPLEFT", sec.bar, "BOTTOMLEFT", 0, -2)
	sec.body:SetPoint("TOPRIGHT", sec.bar, "BOTTOMRIGHT", 0, -2)
	sec.head = CreateFrame("Frame", nil, sec.body)
	sec.head:SetPoint("TOPLEFT", 0, 0)
	sec.head:SetPoint("TOPRIGHT", -18, 0)
	sec.head:SetHeight(PANEL_ROW + 2)
	local under = sec.head:CreateTexture(nil, "BORDER")
	under:SetHeight(1)
	under:SetPoint("BOTTOMLEFT")
	under:SetPoint("BOTTOMRIGHT")
	under:SetColorTexture(unpack(GRID))
	Uprights(sec.head)
	sec.head.cells = {}
	local words = { name = nameWord, rate = L.FCOL_CHANCE, price = L.FCOL_PRICE, trend = L.FCOL_TREND,
		mobs = L.FCOL_MOBS }
	for _, c in ipairs(COLS) do
		local fs = sec.head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetJustifyH("LEFT")   -- at the column's left edge (LayCells)
		fs:SetWordWrap(false)
		fs:SetText(words[c[1]])
		sec.head.cells[c[1]] = fs
		local hit = CreateFrame("Button", nil, sec.head)
		hit:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 2)
		hit:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2)
		hit:SetScript("OnClick", function()
			if sec.sortKey == c[1] then sec.sortDesc = not sec.sortDesc
			else sec.sortKey, sec.sortDesc = c[1], c[1] ~= "name" end
			Pins.PanelRefresh()
		end)
	end
	sec.scroll = CreateFrame("ScrollFrame", nil, sec.body, "UIPanelScrollFrameTemplate")
	sec.scroll:SetPoint("TOPLEFT", sec.head, "BOTTOMLEFT", 0, -2)
	sec.scroll:SetPoint("BOTTOMRIGHT", -18, 4)
	sec.content = CreateFrame("Frame", nil, sec.scroll)
	sec.content:SetSize(1, 1)
	sec.scroll:SetScrollChild(sec.content)
	sec.scroll:SetScript("OnSizeChanged", function()
		if panel:IsShown() then pcall(Pins.PanelRefresh) end
	end)
	return sec
end

-- The panel is see-through: while it is there the quest log under it is
-- unseen, and the map window's own background, a stone picture, ends at it.
-- Quest Assistant has its own things there and does it for both.
local function LogUnder()
	if QuestAssistant_LogGlass then QuestAssistant_LogGlass() return end
	local log, border = QuestMapFrame, WorldMapFrame.BorderFrame
	if not log then return end
	local on = panel:IsShown()
	for _, f in ipairs(log.ContentFrames or { log.QuestsFrame }) do f:SetAlpha(on and 0 or 1) end
	if not (border and border.Bg) then return end
	if on then border.Bg:SetPoint("BOTTOMRIGHT", log, "BOTTOMLEFT", 0, 0)
	else border.Bg:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -2, 2) end
end

local function BuildPanel()
	if panel or not WorldMapFrame then return end
	-- over the quest list only, the search line above it left free, and a
	-- layer above the map's, so nothing of the quest log shows through
	-- (user, 2026-12-13: the list lay under the quests)
	-- UIParent's, as Quest Assistant's list: a child of the world map
	-- taints it; shown only with the map
	panel = CreateFrame("Frame", "RecipeAssistantMapPanel", UIParent)
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	panel:SetFrameLevel(60)
	panel:EnableMouse(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	ns.Look.Paint(bg, ns.Look.GROUND)   -- solid, as the lists on the other tabs (user, 2026-12-28)
	local Picture = MapPicture(panel, bg)
	panel:HookScript("OnShow", function() Picture() end)
	Picture()
	ns.Look.Edge(panel, 3, ns.Look.RIM)
	ns.Look.Edge(panel, 0, ns.Look.BRONZE)
	panel.parts = {
		MakePart("prof", L.MAP_PART_PROF, L.FCOL_REAGENT),
		MakePart("other", L.MAP_PART_OTHER, L.FCOL_ITEM),
	}
	local a = panel.parts[1]
	a.bar:SetPoint("TOPLEFT", 8, -PANEL_TOP)
	a.bar:SetPoint("TOPRIGHT", -8, -PANEL_TOP)
	-- a round icon and the zone's name, as Quest Assistant's list
	ns.Look.Icon(panel, "Interface\\Icons\\INV_Misc_Coin_01"):SetPoint("CENTER", panel, "TOPLEFT", 28, -23)
	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	panel.title:SetPoint("LEFT", panel, "TOPLEFT", 53, -23)
	panel.title:SetTextColor(unpack(ns.Look.GOLD))
	ns.Look.Font(panel.title)
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetSize(20, 20)
	close:SetPoint("TOPRIGHT", -5, -5)
	ns.Look.Close(close, 2)
	close:SetScript("OnClick", function() RecipeAssistant_MapPanelHide() end)
	panel.loading = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.loading:SetPoint("TOP", a.head, "BOTTOM", 0, -12)
	panel.loading:SetText(L.LOADING)
	panel.loading:Hide()
	panel:SetScript("OnSizeChanged", function()
		if panel:IsShown() then pcall(Pins.PanelRefresh) end
	end)
	panel:SetScript("OnShow", function()
		Anchor()
		pcall(LogUnder)
		Pins.PanelRefresh()
		if tabButton then tabButton:SetChecked(true) end
		if QuestAssistant_PaintMapTabs then pcall(QuestAssistant_PaintMapTabs) end
	end)
	panel:SetScript("OnHide", function()
		pcall(LogUnder)
		if tabButton then tabButton:SetChecked(false) end
		if QuestAssistant_PaintMapTabs then pcall(QuestAssistant_PaintMapTabs) end
		local M = ns.ReagentMap
		if M and M.Unpeek then M.Unpeek() end
	end)
	-- an item of the list came from the game, maybe a grey one: drawn again,
	-- once for all that come within a moment
	local soon
	pcall(panel.RegisterEvent, panel, "GET_ITEM_INFO_RECEIVED")
	panel:SetScript("OnEvent", function(_, _, item)
		local R = ns.Reagents
		if not (R and R.CameForList and R.CameForList(item)) or soon then return end
		soon = true
		C_Timer.After(0.3, function()
			soon = nil
			if panel:IsShown() then pcall(Pins.PanelRefresh) end
		end)
	end)
	panel:Hide()
end

local function ShowTab()
	if not tabButton then return end
	local show = SidePanel() and true or false
	tabButton:SetShown(show)
	if show then
		PlaceTab()
		if RA.db and RA.db.mapPanel then
			BuildPanel()
			panel:Show()
		end
		Pins.PanelRefresh(WorldMapFrame:GetMapID())
	elseif panel then
		panel:Hide()
	end
end

-- Quest Assistant's tabs put the list away (it calls this when it is there)
RecipeAssistant_MapPanelHide = function()
	if List.CloseSide then List.CloseSide() end
	if panel and panel:IsShown() then
		panel:Hide()
		RA.db.mapPanel = false
	end
end

local function BuildTab()
	if tabButton or not WorldMapFrame then return end
	tabButton = MapTab("RecipeAssistantMapTab", "Interface\\Icons\\INV_Misc_Coin_01", L.MAP_TAB)
	tabButton:SetScript("OnClick", function(self)
		if not pcall(BuildPanel) or not panel then return end
		List.CloseSide()
		local open = not panel:IsShown()
		panel:SetShown(open)
		self:SetChecked(open)
		RA.db.mapPanel = open
		if open then Pins.PanelRefresh(WorldMapFrame:GetMapID()) end
	end)
	-- nothing here may stop the map's other handlers: an error of ours took
	-- the coins with it once
	local function Safe()
		local ok, err = pcall(ShowTab)
		if not ok then geterrorhandler()(err) end
		C_Timer.After(0, function() pcall(ShowTab) end)
	end
	WorldMapFrame:HookScript("OnShow", Safe)
	WorldMapFrame:HookScript("OnHide", function()
		if tabButton then tabButton:Hide() end
		if panel then panel:Hide() end
	end)
	if QuestMapFrame then
		QuestMapFrame:HookScript("OnShow", Safe)
		QuestMapFrame:HookScript("OnHide", Safe)
	end
end

-- Drops are put into zones some seconds after the login: a map open by
-- then gets its coins and list once that is done (once; nothing kept
-- redrawing)
function Pins.AfterIndex()
	wipe(points)
	if WorldMapFrame and WorldMapFrame:IsShown() then
		pcall(Pins.PanelRefresh)
		if RA.db and Shows("drops") then pcall(Redraw) end
	end
end

local added
function Pins.Refresh()
	if not farm or not WorldMapFrame then return end
	if not added then
		if not (RA.db and RA.db.mapPins) then pcall(ShowTab) return end
		added = true
		if not pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, farm) then farm = nil return end
	end
	if WorldMapFrame:IsShown() then farm:RefreshAllData() end
	pcall(ShowTab)   -- the tab goes or comes with the option
end

RA.OnChange(function(event)
	if event == "PLAYER_LOGIN" then
		Pins.Refresh()
		pcall(BuildTab)
		-- the points: whether the drop tab is on or not
		if provider and WorldMapFrame and pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, provider) then
			local ok, err = pcall(BuildButton)
			if ok then ok, err = pcall(List.Hook) end
			if not ok then geterrorhandler()(err) end
		end
	elseif event == "SKILL_LINES_CHANGED" or event == "SPELLS_CHANGED" or event == "NEW_RECIPE_LEARNED"
		or event == "LEARNED_SPELL_IN_SKILL_LINE" then
		wipe(points)
		if WorldMapFrame and WorldMapFrame:IsShown() then Redraw() end
	end
end)
