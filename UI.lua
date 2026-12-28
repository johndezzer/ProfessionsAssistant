-- Professions Assistant: the windows. The zone table (as Quest Assistant's zone
-- table: your zone first, then the nearest), and beside it the vendors of the
-- zone picked, each with the recipes it sells for you.
local _, ns = ...
local RA, L = ns.RA, ns.L
local UI = {}
ns.UI = UI

-- its own sign, not Quest Assistant's scroll (user, 2026-12-13): an anvil
local ICON = "Interface\\Icons\\Trade_BlackSmithing"
-- Drawn as all of John Dezzer's windows (user, 2026-12-28; ns.Look in
-- Options.lua, there once a window is made): a dark ground in a thin double
-- frame, a round icon, words for tabs, thin lines.
local Look
local MID = { 0.40, 0.26, 0.08 }   -- a quieter frame: tiles, the search
-- Rows 12, the heads over them 14 (Look.HEAD; user, 2026-12-28).
local ROW_H = 18
local MAIN_W, MAIN_H, LIST_W = 520, 590, 540
local EDGE = 10   -- from a window's edge to all that is in it, left and right alike (user, 2026-12-28)
-- The main window grows to its widest table, names and trainers whole
-- (user, 2026-12-13: "the names don't fit"): innerW is its tables' width now,
-- needW the widest one asked for while filling.
local innerW, needW = MAIN_W - 2 * EDGE, 0
local measuring = false                         -- filled for the widths alone (Measure)
local function Need(w) if w and w > needW then needW = w end end
local HEAD_Y, CAPS_Y, TABS_TOP = 23, 49, 58     -- the middle of the head, of the tabs' captions; the tabs
local SEARCH_TOP, TOP = 144, 170                -- the search; the table's header line, from the top

-- Columns of the zone table: key, title, width, right-aligned.
local COLUMNS = {
	{ key = "zone", title = L.COL_ZONE, tip = L.COL_TIP_ZONE, w = 156 },
	{ key = "level", title = L.COL_LEVEL, tip = L.COL_TIP_LEVEL, w = 50 },
	{ key = "vendors", title = L.COL_VENDORS, tip = L.COL_TIP_VENDORS, w = 52 },
	{ key = "now", title = L.COL_NOW, tip = L.COL_TIP_NOW, w = 46 },
	{ key = "later", title = L.COL_LATER, tip = L.COL_TIP_LATER, w = 48 },
	{ key = "known", title = L.COL_KNOWN, tip = L.COL_TIP_KNOWN, w = 52 },
	{ key = "dist", title = L.COL_DIST, tip = L.COL_TIP_DIST, w = 74 },
}

local main, list

local zones, selected = {}, nil

-- ------------------------------------------------------------ frames
local function Font(parent, template, r, g, b)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetWordWrap(false)
	fs:SetJustifyH("LEFT")   -- a text held at both sides would sit in the middle
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

local function TextW(fs)
	if not fs then return 0 end
	local t = fs:GetText()
	if not t or t == "" then return 0 end
	local w = ns.Reagents.HasCoins(fs) and ns.Reagents.CellW(fs)
		or fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	return tonumber(w) or 0
end

local function Movable(f, key)
	key = key or "pos"
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		RA.db[key] = { p, rp, x, y }
	end)
end

-- A window of ours: its name at the left, by the round icon if it has one.
local function Window(name, w, h, icon)
	Look = ns.Look
	local f = CreateFrame("Frame", name, UIParent)
	Look.Box(f, true)
	f:SetSize(w, h)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	local title = Font(f, "GameFontNormalLarge", unpack(Look.GOLD))
	if icon then
		local pic = Look.Icon(f, icon)
		pic:SetPoint("CENTER", f, "TOPLEFT", 28, -HEAD_Y)
		title:SetPoint("LEFT", pic, "CENTER", 25, 0)
	else
		title:SetPoint("LEFT", f, "TOPLEFT", 16, -20)
	end
	Look.Font(title)
	f.titleText = title
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetSize(24, 24)
	close:SetPoint("TOPRIGHT", -7, -7)
	Look.Close(close)
	close:SetScript("OnClick", function() f:Hide() end)
	f.CloseButton = close
	f:Hide()
	-- all in one layer, the one opened last over the others (user, 2026-12-28);
	-- a click on one brings it up (toplevel)
	f:SetScript("OnShow", f.Raise)
	return f
end

-- What scrolls in a window, from edge to edge as all the rest. Its bar is a thin
-- one over its right end, as the parts' (PartBars), there only when not all fits:
-- the game's own took 20 off the right side alone (user, 2026-12-28).
local function ScrollArea(f, top, bottom)
	local scroll = CreateFrame("ScrollFrame", nil, f)
	scroll:SetPoint("TOPLEFT", EDGE, -top)
	scroll:SetPoint("BOTTOMRIGHT", -EDGE, bottom or 10)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	local bar = CreateFrame("Frame", nil, scroll)
	bar:SetWidth(4)
	bar:SetPoint("TOPRIGHT", -1, 0)
	bar:SetPoint("BOTTOMRIGHT", -1, 0)
	bar:SetFrameLevel(scroll:GetFrameLevel() + 40)   -- over the rows and the parts' bars
	bar:SetHitRectInsets(-3, -4, 0, 0)
	bar:EnableMouse(true)
	bar:Hide()
	local track = bar:CreateTexture(nil, "OVERLAY")
	track:SetAllPoints()
	track:SetColorTexture(unpack(Look.WELL))
	local thumb = bar:CreateTexture(nil, "OVERLAY", nil, 1)
	thumb:SetColorTexture(unpack(Look.BRONZE))
	thumb:SetWidth(4)
	local function Sizes()
		local range, h = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
		return range, h, math.min(h, math.max(20, h * h / math.max(1, h + range)))
	end
	local function Lay()
		local range, h, th = Sizes()
		bar:SetShown(range > 0.5)
		if range <= 0.5 then return end
		thumb:SetHeight(th)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", 0, -(h - th) * math.min(1, scroll:GetVerticalScroll() / range))
	end
	local function To(at)
		scroll:SetVerticalScroll(math.min(math.max(at, 0), scroll:GetVerticalScrollRange() or 0))
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta) To(self:GetVerticalScroll() - delta * 3 * ROW_H) end)
	scroll:SetScript("OnVerticalScroll", Lay)
	scroll:SetScript("OnScrollRangeChanged", function(self)
		To(self:GetVerticalScroll())   -- fewer rows now: not past the last
		Lay()
	end)
	scroll:SetScript("OnSizeChanged", function(_, w)
		content:SetWidth(w)
		Lay()
	end)
	-- held: the thumb's middle goes with the mouse
	local function Drag()
		if not IsMouseButtonDown("LeftButton") then bar:SetScript("OnUpdate", nil) return end
		local range, h, th = Sizes()
		local _, y = GetCursorPosition()
		local down = (bar:GetTop() or 0) - y / bar:GetEffectiveScale() - th / 2
		if h > th then To(down / (h - th) * range) end
	end
	bar:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then bar:SetScript("OnUpdate", Drag) end
	end)
	bar:SetScript("OnHide", function() bar:SetScript("OnUpdate", nil) end)
	f.scroll, f.content, f.rows = scroll, content, {}
	return scroll, content
end

local function Row(f, i)
	local row = f.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, f.content)
	row:SetHeight(ROW_H)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
	local sel = row:CreateTexture(nil, "BACKGROUND")
	sel:SetAllPoints()
	sel:SetColorTexture(0.35, 0.75, 0.85, 0.18)
	sel:Hide()
	row.sel = sel
	row.cells = {}
	f.rows[i] = row
	return row
end

local function HideRowsFrom(f, n)
	for i = n, #f.rows do f.rows[i]:Hide() end
end

-- The main table's rows: one set for each view, the other's hidden.
local function UsePool(kind)
	local pools = main.pools
	for k, pool in pairs(pools) do
		if k ~= kind then for _, row in ipairs(pool) do row:Hide() end end
	end
	main.rows = pools[kind]
	for _, bar in ipairs(main.partBars or {}) do bar:Hide() end
end

local VIEWS = { recipes = true, zones = true, farm = true, craft = true }
local function View() return VIEWS[RA.db.view] and RA.db.view or "recipes" end
local ITEM_VIEW = { farm = true, craft = true }
-- Farm and Craft keep their own tile: none chosen, every profession of
-- theirs. Craft is the crafting professions', Farm the gathering ones'
-- (user, 2026-12-13; Sell was the two over again, taken away)
local GATHERING = { [182] = true, [186] = true, [393] = true, [356] = true }
local function Chosen()
	if ITEM_VIEW[View()] then return RA.db.itemProf end
	return RA.db.prof
end

-- ------------------------------------------------------------ options
local function Options()
	local db = RA.db
	local skills = RA.Skills()
	local none = next(skills) == nil
	return {
		all = db.all or none,
		hideKnown = db.hideKnown,
		search = main and main.search and strtrim(main.search:GetText() or ""):lower() or nil,
	}, none
end
UI.Options = Options

-- ------------------------------------------------------------ sorting
-- By the column chosen; at first the zones with most recipes to learn now
-- (user, 2026-12-13). Even: more for later, then the nearer, then by name.
-- The order: most to learn now first, then most for later (user,
-- 2026-12-13). A click on a column's head sorts by it until you log out;
-- it is not kept, so the order is this one every time you come back.
local sortBy = { key = "now", desc = true }
local function SortZones()
	local s = sortBy
	local key, desc = s.key, s.desc
	local function v(z)
		if key == "zone" then return z.name end
		if key == "vendors" then return #z.vendors end
		if key == "dist" then return z.yards or math.huge end
		if key == "level" then return z.minLevel or (desc and -1 or math.huge) end
		return z[key] or 0
	end
	table.sort(zones, function(a, b)
		local va, vb = v(a), v(b)
		if va ~= vb then
			if desc then return va > vb end
			return va < vb
		end
		if key ~= "later" and a.later ~= b.later then return a.later > b.later end
		local da, db = a.yards or math.huge, b.yards or math.huge
		if da ~= db then return da < db end
		return a.name < b.name
	end)
end

-- A row's tooltip against its window's right edge, level with the row
-- (user, 2026-12-20: on the row's right it lay over the scroll bar).
local function RowTip(row)
	local win = row
	while win:GetParent() and win:GetParent() ~= UIParent do win = win:GetParent() end
	GameTooltip:SetOwner(row, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	local top, wtop = row:GetTop(), win:GetTop()
	local dy = (top and wtop) and (top - wtop) or 0
	local k = win:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
	GameTooltip:SetPoint("TOPLEFT", win, "TOPRIGHT", 2 * k, dy * k)
end

-- A profession's or a rank's words in a small window of ours (user, 2026-12-28:
-- in the game's tooltip they ran into one another): blocks with a line between
-- them, each a gold head and rows of a name and a value.
local pop = {}
local POP_PAD, POP_ROW, POP_GAP = 12, 17, 16
local function PopStart()
	if not pop.f then
		local f = CreateFrame("Frame", nil, UIParent)
		f:SetFrameStrata("TOOLTIP")
		f:SetClampedToScreen(true)
		local ground = f:CreateTexture(nil, "BACKGROUND", nil, -1)
		ground:SetAllPoints()
		ground:SetColorTexture(unpack(Look.GROUND))   -- not see-through
		Look.Box(f, true)
		f:Hide()
		pop.f, pop.words, pop.lines = f, {}, {}
	end
	pop.f:Hide()
	for _, fs in ipairs(pop.words) do fs:Hide() end
	for _, t in ipairs(pop.lines) do t:Hide() end
	pop.used, pop.ruled, pop.rows, pop.y = 0, 0, {}, POP_PAD
end
local function PopWord(text, font, color)
	pop.used = pop.used + 1
	local fs = pop.words[pop.used]
	if not fs then
		fs = Font(pop.f)
		pop.words[pop.used] = fs
	end
	fs:SetFontObject(font)
	fs:SetText(text)
	fs:SetTextColor(color[1], color[2], color[3])
	fs:ClearAllPoints()
	fs:Show()
	return fs
end
-- A row: its name, its value beside it if any; head: a block's.
local function PopRow(name, value, color, head)
	pop.rows[#pop.rows + 1] = { y = pop.y, head = head,
		PopWord(name, head and Look.HEAD or "GameFontHighlight", head and Look.GOLD or Look.GREY),
		value and PopWord(value, "GameFontHighlight", color or Look.WHITE) or nil }
	pop.y = pop.y + POP_ROW + (head and 2 or 0)
end
local function PopLine()
	pop.ruled = pop.ruled + 1
	local t = pop.lines[pop.ruled]
	if not t then
		t = pop.f:CreateTexture(nil, "ARTWORK")
		t:SetHeight(1)
		t:SetColorTexture(unpack(Look.DIM))
		pop.lines[pop.ruled] = t
	end
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", POP_PAD, -pop.y - 4)
	t:SetPoint("TOPRIGHT", -POP_PAD, -pop.y - 4)
	t:Show()
	pop.y = pop.y + 11
end
-- The values one under another, right of the widest name.
local function PopShow(owner)
	local names, wide = 0, 0
	for _, r in ipairs(pop.rows) do if not r.head and r[2] then names = math.max(names, TextW(r[1])) end end
	for _, r in ipairs(pop.rows) do
		local at = r[2] and not r.head and names + POP_GAP or TextW(r[1]) + (r[2] and POP_GAP or 0)
		wide = math.max(wide, at + (r[2] and TextW(r[2]) or 0))
		r[1]:SetPoint("LEFT", pop.f, "TOPLEFT", POP_PAD, -r.y - POP_ROW / 2)
		if r[2] and r.head then r[2]:SetPoint("RIGHT", pop.f, "TOPRIGHT", -POP_PAD, -r.y - POP_ROW / 2)
		elseif r[2] then r[2]:SetPoint("LEFT", pop.f, "TOPLEFT", POP_PAD + at, -r.y - POP_ROW / 2) end
	end
	pop.f:SetSize(math.ceil(wide) + 2 * POP_PAD, pop.y + POP_PAD)
	pop.f:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	pop.f:ClearAllPoints()
	pop.owner = owner
	pop.f:Show()
end
local function PopHide()
	pop.owner = nil
	if pop.f then pop.f:Hide() end
end

-- ------------------------------------------------------------ the list beside
local function RecipeTip(row)
	local r = row.recipe
	RowTip(row)
	if r.recipe.teach then GameTooltip:SetItemByID(r.recipe.teach) else GameTooltip:SetSpellByID(r.spell) end
	local c = RA.STATUS_COLOR[r.status]
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(RA.StatusText(r), c[1], c[2], c[3], true)
	local copper, _, favor, goods = RA.Price(r.recipe, row.seller)
	if favor then
		GameTooltip:AddLine(L.COST_FAVOR:format(favor, RA.Label("MERCHANTS_FAVOR")), 1, 1, 1)
	elseif goods then
		GameTooltip:AddLine(L.COST_LINE:format(RA.GoodsText(goods, true) .. (copper and " + " .. UI.Money(copper) or "")), 1, 1, 1)
	elseif copper then
		GameTooltip:AddLine(L.COST_LINE:format(UI.Money(copper)), 1, 1, 1)
	end
	GameTooltip:AddLine(L.RECIPE_SHIFT, 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function LinkRecipe(r)
	local link
	local teach = r.recipe.teach
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if teach and getInfo then link = select(2, getInfo(teach)) end
	if not link then
		link = (C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(r.spell))
			or (GetSpellLink and GetSpellLink(r.spell))
	end
	ns.Reagents.Link(link, r.name)
end

local function VendorTip(row)
	local v = row.vendor
	RowTip(row)
	GameTooltip:AddLine(v.name, 1, 0.82, 0)
	GameTooltip:AddLine(("%s %.1f, %.1f"):format(v.area or RA.ZoneName(v.map) or "", v.x, v.y), 1, 1, 1)
	if v.yards then GameTooltip:AddLine(RA.Distance(v.yards), 0.8, 0.8, 0.8) end
	GameTooltip:AddLine(L.VENDOR_CLICK, 0.5, 0.8, 1)
	GameTooltip:Show()
end

-- ------------------------------------------------------------ ranks
local ORANGE = { 1, 0.6, 0.2 }

-- What gives the rank, and who has it, apart (user, 2026-12-28: the seller's name
-- was taken for the book's): "Book: Expert Cookbook", "Shandrina"; a quest and
-- its giver; a trainer.
local function RankFrom(rank)
	local who, id = rank.where and rank.where.name, rank.recipe and rank.recipe.teach
	if rank.kind == "quest" then return L.RANK_QUEST_FROM:format(rank.quest or "?"), who end
	if rank.kind ~= "vendor" then return L.RANK_TRAINER, who end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local book = id and getInfo and getInfo(id)
	return book and L.RANK_BOOK_FROM:format(book) or L.RANK_VENDOR, who
end

-- The rank's block in the small window: what it takes, who gives it and where.
local GREEN, RED = { 0.25, 1, 0.25 }, { 1, 0.25, 0.25 }
local function RankPop(rank, prof)
	PopRow(L.RANK_NEXT, rank.name, rank.capped and ORANGE, true)
	PopRow(L.RCOL_UPTO, tostring(rank.cap))
	local skill, need = RA.Skills()[prof], rank.recipe.skill or 0
	if need > 0 then PopRow(L.RCOL_SKILL, tostring(need), need > (skill and skill.rank or 0) and RED or GREEN) end
	-- a level only while it is missing (user, 2026-12-13: no "level 0")
	local level = rank.recipe.level or 0
	if level > (UnitLevel("player") or 0) then PopRow(L.RCOL_LEVEL, tostring(level), RED) end
	local from, who = RankFrom(rank)
	if from == L.RANK_TRAINER then
		if who then PopRow(from, who) end
	else   -- "Quest", "Book" and its name; then who has it
		local kind, name = from:match("^(.-): (.+)$")
		if kind then PopRow(kind, name) end
		if who then PopRow(L.RCOL_WHO, who) end
	end
	local w = rank.where
	if not w then return end
	if w.zone then PopRow(L.COL_ZONE, w.zone) end
	if w.x then
		if w.entrance then PopRow(L.ENTRANCE, RA.ZoneName(w.map) or "") end
		PopRow(L.LIST_COL_WHERE, ("%.1f, %.1f"):format(w.x, w.y))
		local far = w.yards and RA.Distance(w.yards) or w.continent
		if far then PopRow(L.LIST_COL_DIST, far) end
	end
end

local function RankWaypoint(rank)
	local w = rank and rank.where
	if not (w and w.x) then return end
	-- in a dungeon: the way in, and the mark says so
	RA.Waypoint(w.map, w.x, w.y, w.entrance and L.ENTRANCE_TO:format(w.name, w.zone or "?") or w.name)
end
ns.RankFrom, ns.RankWaypoint = RankFrom, RankWaypoint   -- the profession window's Recommended (SkillFilter.lua)

-- ------------------------------------------------------------ the grid
-- Quest Assistant's table look (user, 2026-12-13, its "Quests for you"
-- shown): a line under each row, lines on the column borders, every other
-- row a shade lighter, the head a darker band.
local LINE = { 0.12, 0.22, 0.25, 0.9 }
local HEAD_LINE = { 0.12, 0.22, 0.25, 0.8 }   -- under a head: as Damage Assistant's (user, 2026-12-28)
local HEAD_BG = { 0.060, 0.125, 0.160, 1 }
local BAND_BG = { 0.045, 0.108, 0.140, 1 }

-- Lines on a row (or head) at these x (from its left) and its right edge,
-- one under it; made once, moved each fill. gold: { [x] = true }, the lines there
-- in the frame's gold, between groups of columns.
local function Grid(f, xs, gold)
	if type(f.lines) ~= "table" then
		f.under = f:CreateTexture(nil, "BORDER")
		f.under:SetHeight(1)
		f.under:SetPoint("BOTTOMLEFT")
		f.under:SetPoint("BOTTOMRIGHT")
		f.edge = f:CreateTexture(nil, "BORDER")
		f.edge:SetColorTexture(unpack(LINE))
		f.edge:SetWidth(1)
		f.edge:SetPoint("TOPRIGHT")
		f.edge:SetPoint("BOTTOMRIGHT")
		f.lines = {}
	end
	f.under:SetColorTexture(unpack(f.head and HEAD_LINE or LINE))
	for i, x in ipairs(xs) do
		local l = f.lines[i]
		if not l then
			l = f:CreateTexture(nil, "BORDER")
			l:SetWidth(1)
			f.lines[i] = l
		end
		local rim = gold and gold[x]
		l:SetColorTexture(unpack(rim and Look.RIM or LINE))
		l:SetDrawLayer("BORDER", rim and 1 or 0)   -- not cut by the rows' lines
		l:ClearAllPoints()
		l:SetPoint("TOPLEFT", x, 0)
		l:SetPoint("BOTTOMLEFT", x, 0)
		l:Show()
	end
	for i = #xs + 1, #f.lines do f.lines[i]:Hide() end
end

-- A row's lighter shade (every other row) and its band (a section's head).
local function Shade(row, stripe, band)
	if type(row.bandBg) ~= "table" then
		row.stripe = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.stripe:SetAllPoints()
		row.stripe:SetColorTexture(0.5, 0.8, 0.9, 0.04)
		row.bandBg = row:CreateTexture(nil, "BACKGROUND", nil, 2)
		row.bandBg:SetAllPoints()
		row.bandBg:SetColorTexture(unpack(BAND_BG))
	end
	row.bandBg:SetColorTexture(unpack(band == "head" and HEAD_BG or BAND_BG))
	row.stripe:SetShown(stripe and not band)
	row.bandBg:SetShown(band and true or false)
end

-- ------------------------------------------------------------ fitted columns
-- Each column as wide as its widest text, its head's included (user,
-- 2026-12-13: "no empty canvases"); what is left of the width to fill goes
-- to the first column, the names. Every text starts PAD into its column,
-- left-aligned, its head above it.
local PAD = 6
-- Free text (names, who gives a rank) starts at the column's left; the
-- columns of short, same-shaped values (levels, skills, counts, coordinates,
-- distances) hold them in their middle, their heads too (user, 2026-12-13:
-- digits at the left of a wide column look like a hole).
-- How many are on sale at a price stands right after that price.
local LEFT_KEYS = { from = true, who = true, zone = true, nLow = true, nMedian = true }
-- Sums of money end at the column's right, their heads too (user, 2026-12-28).
local RIGHT_KEYS = { cost = true, make = true, price = true, low = true, median = true, profit = true, profitMedian = true, total = true }
local function Centred(i, key) return i > 1 and not LEFT_KEYS[key] and not RIGHT_KEYS[key] end

local function Cell(row, key)
	local fs = row.cells[key]
	if not fs then
		fs = Font(row, "GameFontHighlight")
		row.cells[key] = fs
	end
	return fs
end

-- A row made empty for the next fill.
local function Reset(row)
	for _, fs in pairs(row.cells) do
		fs:SetFontObject("GameFontHighlight")
		fs:SetText("")
		fs:SetTextColor(0.85, 0.85, 0.85)
		fs:SetWidth(0)
	end
	if type(row.ico) == "table" then row.ico:Hide() end
	row.indent, row.span, row.head = PAD, nil, nil
end

local function Put(row, key, text, font, r, g, b)
	local fs = Cell(row, key)
	if font then fs:SetFontObject(font) end
	fs:SetText(text or "")
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

-- An icon at x; the name starts after it.
local function Icon(row, tex, x, size)
	if type(row.ico) ~= "table" then row.ico = row:CreateTexture(nil, "ARTWORK") end
	row.ico:ClearAllPoints()
	row.ico:SetSize(size, size)
	row.ico:SetPoint("LEFT", x, 0)
	row.ico:SetTexture(tex)
	row.ico:Show()
	row.indent = x + size + 5
end

-- The coins of a column under each other (Reagents.lua)
local function LineCoins(rows, key)
	local cells = {}
	for _, row in ipairs(rows) do
		if not row.head and not row.span and row.cells[key] then cells[#cells + 1] = row.cells[key] end
	end
	ns.Reagents.LineCoins(cells)
end

-- Lays out rows of one column set: keys, in order (the first the names); to
-- fill total (nil: as wide as the texts). A row with span set is one text
-- across. extra: key -> a head's text, measured only. Returns the width,
-- each column's x (in order and by key) and width.
local SHRINK_MIN = 60
-- keep: a column that stays with nothing but its head.
local function Fit(rows, keys, total, extra, keep)
	-- a column with nothing in it but its head goes (user, 2026-12-13: an
	-- empty Where pushed Distance out of the table)
	local all = keys
	keys = {}
	for i, key in ipairs(all) do
		local filled = i == 1 or key == keep or (extra and #rows == 0)
		for _, row in ipairs(rows) do
			if filled then break end
			if not row.head and not row.span and TextW(row.cells[key]) > 0 then filled = true end
		end
		if filled then keys[#keys + 1] = key end
		if filled and RIGHT_KEYS[key] then LineCoins(rows, key) end
	end
	local w = {}
	for i, key in ipairs(keys) do
		local m = extra and extra[key] and (TextW(extra[key]) + 2 * PAD) or 0
		for _, row in ipairs(rows) do
			if not row.span then
				local tw = TextW(row.cells[key])
				if tw > 0 then m = math.max(m, tw + (i == 1 and row.indent or PAD) + PAD) end
			end
		end
		w[key] = math.ceil(math.max(m, 2 * PAD))
	end
	local sum, spanW = 0, 0
	for _, key in ipairs(keys) do sum = sum + w[key] end
	-- too wide for the table: the free text gives way (who gives a rank,
	-- then the names), cut short with dots
	if total and sum > total then
		for _, key in ipairs({ "from", keys[1] }) do
			if w[key] and sum > total then
				local give = math.min(sum - total, w[key] - SHRINK_MIN)
				if give > 0 then w[key], sum = w[key] - give, sum - give end
			end
		end
	end
	for _, row in ipairs(rows) do
		if row.span then spanW = math.max(spanW, math.ceil(TextW(row.cells[keys[1]]) + row.indent + PAD)) end
	end
	local want = math.max(total or 0, spanW)
	-- room to spare: shared by every column alike, not all to the first
	-- (user, 2026-12-13: the Rank and Recipe columns stretched "like
	-- sausages")
	if want > sum then
		local spare, n = want - sum, #keys
		local each = math.floor(spare / n)
		for i, key in ipairs(keys) do
			w[key] = w[key] + each + (i == 1 and (spare - each * n) or 0)
		end
		sum = want
	end
	local xs, at, x = {}, {}, 0
	for i, key in ipairs(keys) do
		xs[i], at[key] = x, x
		x = x + w[key]
	end
	-- the lowest price with its own numbers, the median with its own: a gold line
	-- before each of the two and after the second (user, 2026-12-28)
	local gold
	if at.low and at.median then
		gold = { [at.low] = true, [at.median] = true }
		for i, key in ipairs(keys) do
			if (key == "median" or key == "nMedian" or key == "profitMedian") and xs[i + 1] then
				gold[xs[i + 1]] = keys[i + 1] ~= "nMedian" and keys[i + 1] ~= "profitMedian" or nil
			end
		end
	end
	for _, row in ipairs(rows) do
		local used = {}
		for i, key in ipairs(keys) do
			local fs = row.cells[key]
			if fs then
				used[key] = true
				fs:ClearAllPoints()
				-- held at both edges: held at one point, this client ignores the
				-- justification (user, 2026-12-13: centred counts sat on the line)
				if i == 1 then
					fs:SetPoint("LEFT", row, "LEFT", row.indent, 0)
					fs:SetPoint("RIGHT", row, "LEFT", row.span and (sum - PAD) or (w[key] - 2), 0)
					fs:SetJustifyH("LEFT")
					fs:Show()
				elseif Centred(i, key) then
					fs:SetPoint("LEFT", row, "LEFT", at[key] + 2, 0)
					fs:SetPoint("RIGHT", row, "LEFT", at[key] + w[key] - 2, 0)
					fs:SetJustifyH("CENTER")
					fs:SetShown(not row.span)
				elseif RIGHT_KEYS[key] then
					fs:SetPoint("LEFT", row, "LEFT", at[key] + 2, 0)
					fs:SetPoint("RIGHT", row, "LEFT", at[key] + w[key] - PAD, 0)
					fs:SetJustifyH("RIGHT")
					fs:SetShown(not row.span)
				else
					fs:SetPoint("LEFT", row, "LEFT", at[key] + PAD, 0)
					fs:SetPoint("RIGHT", row, "LEFT", at[key] + w[key] - 2, 0)
					fs:SetJustifyH("LEFT")
					fs:SetShown(not row.span)
				end
			end
		end
		for key, fs in pairs(row.cells) do
			if not used[key] then fs:Hide() end
		end
		if row.span then Grid(row, {}) else Grid(row, xs, gold) end
	end
	return sum, xs, at, w, keys
end

local function Coords(x, y) return ("%.1f, %.1f"):format(x, y) end

-- copper with the coins' icons, as the game's tooltips (user, 2026-12-13)
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local function Money(c)
	local g, sv, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. COIN:format("Gold") end
	if sv > 0 then parts[#parts + 1] = sv .. COIN:format("Silver") end
	if cu > 0 or #parts == 0 then parts[#parts + 1] = cu .. COIN:format("Copper") end
	return table.concat(parts, " ")
end
UI.Money = Money

-- goods (RA.Price, RA.CraftCost), then coins, if any
local function WithGoods(goods, copper)
	return RA.GoodsText(goods) .. (copper and " + " .. Money(copper) or "")
end

-- A recipe's cost for its cell: in coins, in Merchant's Favor, or in the items
-- its vendor (seller; none: any) asks for it.
local function PutCost(row, key, recipe, seller)
	local copper, _, favor, goods = RA.Price(recipe, seller)
	if favor then Put(row, key, L.COST_FAVOR_SHORT:format(favor), nil, 0.6, 0.8, 1)
	elseif goods then Put(row, key, WithGoods(goods, copper), nil, 1, 1, 1)
	elseif copper then Put(row, key, Money(copper), nil, 1, 1, 1) end
end

-- What one craft of it costs, as in the profession window (user, 2026-12-28:
-- to know what the things ahead will cost to make). A reagent no price is known
-- for stands before the sum of the rest, how many and its icon: it always takes
-- something (user, 2026-12-28: not a dash).
local function PutMake(row, recipe)
	local copper, unknown, rest, without = RA.CraftCost(recipe.spell)
	if copper then Put(row, "make", Money(copper), nil, 1, 1, 1)
	elseif without and without[1] then Put(row, "make", WithGoods(without, rest), nil, 1, 1, 1)
	elseif unknown then Put(row, "make", "-", nil, 0.5, 0.5, 0.5) end
end

-- The distance; else, dim, the continent's name (dash: a dash instead, where
-- it would stand on many rows: user, 2026-12-13, "not Kalimdor ten times").
local function PutDist(row, key, yards, continent, dash)
	if yards then
		Put(row, key, RA.Distance(yards), nil, 1, 1, 1)
	elseif continent then
		-- the continent's name, not a dash (user, 2026-12-13: "write its name at least")
		Put(row, key, continent, nil, 0.6, 0.6, 0.6)
	end
end

-- A recipe's name and the skill it needs, each in its colour (Core.lua).
local function PutRecipe(row, r)
	local name, skill = RA.RecipeColor(r), RA.SkillColor(r.spell, r.recipe, r.prof)
	Put(row, "name", r.name, nil, name[1], name[2], name[3])
	Put(row, "skill", r.recipe.skill or "", nil, skill[1], skill[2], skill[3])
end

-- The level a recipe asks for (RA.UseLevel), in its colour for yours (user,
-- 2026-12-13: a skill is one thing, the character's level another).
local function PutLevel(row, key, recipe)
	local lvl = RA.UseLevel(recipe)
	if not lvl then return end
	local c = RA.LevelColor(lvl)
	Put(row, key, lvl, nil, c[1], c[2], c[3])
end

local function LevelText(z)
	if not z.minLevel then return "" end
	return z.minLevel == z.maxLevel and tostring(z.minLevel) or (z.minLevel .. "-" .. z.maxLevel)
end

-- your level against the zone's: red above you, grey below, else yellow
local function LevelColor(z)
	local lvl = UnitLevel("player") or 0
	if lvl < z.minLevel then return 1, 0.25, 0.25 end
	if lvl > z.maxLevel then return 0.55, 0.55, 0.55 end
	return 1, 1, 0.3
end

-- ------------------------------------------------------------ the list
-- Beside the table. By zone: a section per profession (user, 2026-12-13:
-- "not a heap"): its next rank, its vendors and their recipes. By recipe:
-- its zones under their continents, and their vendors. Each column holds one
-- kind of thing only, so the eye runs down it.
local LIST_TOP, LIST_HEAD = 38, 20
local byRecipe = false

-- The list's column names: by zone, by a bought recipe, by a dropped one.
local LIST_HEADS = {
	zone = { keys = { "name", "skill", "lvl", "cost", "where", "dist" },
		words = { name = "LIST_COL_NAME", skill = "LIST_COL_SKILL", lvl = "RCOL_LEVEL", cost = "RCOL_COST", where = "LIST_COL_WHERE",
			dist = "LIST_COL_DIST" } },
	vendor = { keys = { "name", "lvl", "where", "dist" },
		words = { name = "LIST_COL_VENDOR", lvl = "LIST_COL_ZONE_LEVEL", where = "LIST_COL_WHERE", dist = "LIST_COL_DIST" } },
	drop = { keys = { "name", "lvl", "rate", "where", "dist" },
		words = { name = "LIST_COL_MOB", lvl = "RCOL_LEVEL", rate = "RCOL_CHANCE",
			where = "LIST_COL_WHERE", dist = "LIST_COL_DIST" } },
}
local function ListWords(kind)
	if not (list and list.headBand) then return end
	local h, def = list.headBand, LIST_HEADS[kind]
	Reset(h)
	list.keys = def.keys
	for key, word in pairs(def.words) do Put(h, key, L[word], Look.HEAD, 1, 0.80, 0.39) end
	h.head = true
end


local function NextRow(n, y, h, band, f)
	f = f or list
	local row = Row(f, n)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", f.content, "RIGHT")
	row:SetHeight(h)
	row.sel:Hide()
	row.vendor, row.recipe, row.seller = nil, nil, nil
	row:SetScript("OnEnter", nil)
	row:SetScript("OnLeave", nil)
	row:SetScript("OnClick", nil)
	Reset(row)
	Shade(row, n % 2 == 0, band)
	row:Show()
	return row
end

-- The list as wide as its columns (its head's words included).
local function FitList(n, y)
	local rows = { list.headBand }
	for i = 1, n do rows[#rows + 1] = list.rows[i] end
	local sum = Fit(rows, list.keys)
	-- narrower than the window's least, its name and the close button: the
	-- columns share the room, no bare band beside them (user, 2026-12-13:
	-- "what is this emptiness")
	local least = math.max(240, math.ceil(TextW(list.titleText)) + 56)
	if sum + 2 * EDGE < least then sum = Fit(rows, list.keys, least - 2 * EDGE) end
	list.headBand:SetWidth(sum)
	list:SetWidth(math.max(sum + 2 * EDGE, least))
	HideRowsFrom(list, n + 1)
	list.content:SetHeight(math.max(1, y))
	local h = LIST_TOP + LIST_HEAD + math.max(1, y) + 12   -- as high as its rows
	list:SetHeight(math.min(MAIN_H, h))
end

-- The zone's recipes by profession: { { prof, name, vendors = { { v, recipes } } } },
-- your professions first, then by name.
local function Sections(zone)
	local byProf, out = {}, {}
	for _, v in ipairs(zone.vendors) do
		local mine = {}
		for _, r in ipairs(v.recipes) do
			local sec = byProf[r.prof]
			if not sec then
				sec = { prof = r.prof, name = RA.ProfessionName(r.prof), vendors = {} }
				byProf[r.prof] = sec
				out[#out + 1] = sec
			end
			if not mine[r.prof] then
				mine[r.prof] = { v = v, recipes = {} }
				sec.vendors[#sec.vendors + 1] = mine[r.prof]
			end
			table.insert(mine[r.prof].recipes, r)
		end
	end
	local skills = RA.Skills()
	table.sort(out, function(a, b)
		local ka, kb = skills[a.prof] ~= nil, skills[b.prof] ~= nil
		if ka ~= kb then return ka end
		return a.name < b.name
	end)
	return out
end

local function VendorRow(n, y, v, zoneName, indent, continent)
	local row = NextRow(n, y, ROW_H)
	row.indent = indent
	local name = v.name
	if v.area and v.area ~= zoneName then name = name .. "  |cff999999" .. v.area .. "|r" end
	Put(row, "name", name, "GameFontNormal", 1, 0.80, 0.39)
	Put(row, "where", Coords(v.x, v.y))
	PutDist(row, "dist", v.yards, continent)   -- another continent: its name (user, 2026-12-13)
	row.vendor = v
	row:SetScript("OnEnter", VendorTip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function() RA.Waypoint(v.map, v.x, v.y, v.name) end)
	return row
end

local function FillList()
	if not list then return end
	local zone
	for _, z in ipairs(zones) do if z.map == selected then zone = z break end end
	list.titleText:SetText(zone and zone.name or "")
	local n, y = 0, 0
	if zone then
		for _, sec in ipairs(Sections(zone)) do
			-- the profession: a band; only recipes here, the ranks are in the
			-- main window (user, 2026-12-13)
			n = n + 1
			local head = NextRow(n, y, ROW_H, true)
			Icon(head, RA.ProfessionIcon(sec.prof), 4, 16)
			Put(head, "name", sec.name, Look.HEAD, 1, 1, 1)
			y = y + ROW_H
			for _, entry in ipairs(sec.vendors) do
				-- the vendor: where it stands
				n = n + 1
				VendorRow(n, y, entry.v, zone.name, 10, zone.continent)
				y = y + ROW_H
				-- its recipes of this profession: the skill each needs
				for _, r in ipairs(entry.recipes) do
					n = n + 1
					local rr = NextRow(n, y, ROW_H)
					Icon(rr, RA.RecipeIcon(r), 22, 14)
					PutRecipe(rr, r)
					PutLevel(rr, "lvl", r.recipe)
					PutCost(rr, "cost", r.recipe, entry.v.seller)   -- (user, 2026-12-28)
					rr.recipe, rr.seller = r, entry.v.seller
					rr:SetScript("OnEnter", RecipeTip)
					rr:SetScript("OnLeave", GameTooltip_Hide)
					rr:SetScript("OnClick", function(self)
						if IsShiftKeyDown() then LinkRecipe(self.recipe) end
					end)
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(zone ~= nil)
end

-- ------------------------------------------------------------ the zones table
local function ZoneKeys()
	local keys = {}
	for _, col in ipairs(COLUMNS) do
		-- Known away while known recipes are hidden: it is always empty then
		if not (col.key == "known" and RA.db.hideKnown) then keys[#keys + 1] = col.key end
	end
	return keys
end

local function Select(map)
	selected = map
	for _, row in ipairs(main.rows) do
		row.sel:SetShown(row:IsShown() and type(row.zone) == "table" and map ~= nil and row.zone.map == map or false)
	end
	FillList()
end

-- The heads over a table w wide: on the band, each over its column, the one it
-- is sorted by white.
local function PlaceHeads(band, xs, at, w, used, width)
	band:SetWidth(width)
	for _, head in pairs(band.heads) do head:Hide() end
	for i, key in ipairs(used) do
		local head = band.heads[key]
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", band, "TOPLEFT", at[key], 0)
		head:SetWidth(w[key])
		head.fs:SetTextColor(unpack(sortBy.key == key and Look.WHITE or Look.GOLD))
		head.fs:ClearAllPoints()
		head.fs:SetPoint("RIGHT", -2, 0)
		if Centred(i, key) then
			head.fs:SetPoint("LEFT", 2, 0)
			head.fs:SetJustifyH("CENTER")
		else
			head.fs:SetPoint("LEFT", PAD, 0)
			head.fs:SetJustifyH("LEFT")
		end
		head:Show()
	end
	Grid(band, xs)
end

-- The Zones tab's two parts, the trainer and the zones: one open at a time, as
-- in Recipes (user, 2026-12-28: "two of them, so an accordion"). The zones' bar
-- is over their columns' heads, which sort. No trainer ahead: no bar.
local zoneOpen = "zones"   -- "ranks", "zones" or false; set by RefreshOnce
local function ZoneBar()
	local bar = main.zoneBar
	if not bar then return end
	Put(bar, "name", ("%s %s (%d)"):format(zoneOpen == "zones" and "-" or "+", L.TAB_ZONES, #zones),
		Look.HEAD, unpack(Look.GOLD))
	Fit({ bar }, { "name" }, innerW)
end

-- Where the width holds the table twice, its second half stands right of the
-- first, as in Farm (user, 2026-12-28).
local HALF_GAP = 10
local function FillTable()
	UsePool("zones")
	local keys = ZoneKeys()
	local rows = {}
	for i, zone in ipairs(zones) do
		local row = Row(main, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		row:SetPoint("RIGHT", main.content, "RIGHT")
		row:SetHeight(ROW_H)
		row.rec = nil
		Reset(row)
		Shade(row, i % 2 == 0)
		Put(row, "zone", zone.name, nil, unpack(Look.WHITE))
		if zone.minLevel then Put(row, "level", LevelText(zone), nil, LevelColor(zone)) end
		Put(row, "vendors", #zone.vendors)
		Put(row, "now", zone.now > 0 and zone.now or "", nil, 0.25, 1, 0.25)
		Put(row, "later", zone.later > 0 and zone.later or "", nil, 1, 0.25, 0.25)
		Put(row, "known", zone.known > 0 and zone.known or "", nil, 0.6, 0.6, 0.6)
		PutDist(row, "dist", zone.yards, zone.continent, true)
		row.zone = zone
		row:SetScript("OnClick", function(self) Select(self.zone.map) end)
		if not zone.yards and zone.continent then
			row:SetScript("OnEnter", function(self)
				RowTip(self)
				GameTooltip:AddLine(self.zone.name, 1, 0.82, 0)
				GameTooltip:AddLine(L.ON_CONTINENT_ZONE:format(self.zone.continent), 0.8, 0.8, 0.8)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
		else
			row:SetScript("OnEnter", nil)
			row:SetScript("OnLeave", nil)
		end
		row:Show()
		rows[i] = row
	end
	HideRowsFrom(main, #rows + 1)
	local heads = {}
	for key, head in pairs(main.headBand.heads) do heads[key] = head.fs end
	local need = Fit(rows, keys, nil, heads)
	Need(need)
	local half = math.floor((innerW - HALF_GAP) / 2)
	local two = need <= half and #rows > 1
	local width, lines = two and half or innerW, #rows
	if two then
		lines = math.ceil(#rows / 2)
		for i, row in ipairs(rows) do
			local right = i > lines
			local line = right and i - lines or i
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", right and innerW - half or 0, -(line - 1) * ROW_H)
			row:SetWidth(half)
			Shade(row, line % 2 == 0)
		end
	end
	local _, xs, at, w, used = Fit(rows, keys, width, heads)
	PlaceHeads(main.headBand, xs, at, w, used, width)
	local second = main.headBand.second
	second:SetShown(two)
	if two then
		second:SetPoint("TOPLEFT", main.headBand, "TOPLEFT", innerW - half, 0)
		PlaceHeads(second, xs, at, w, used, width)
	end
	main.content:SetHeight(math.max(1, lines * ROW_H))
	main.empty:ClearAllPoints()
	-- under the heads, wherever the trainers' table above put them (user,
	-- 2026-12-24: it was drawn over that table's row)
	main.empty:SetPoint("TOP", main.scroll, "TOP", 0, -16)
	main.empty:SetText(L.NOTHING)
	main.empty:SetShown(#rows == 0)
	ZoneBar()
	if zoneOpen ~= "zones" and not measuring then
		HideRowsFrom(main, 1)
		main.headBand:Hide()
		main.empty:Hide()
		main.content:SetHeight(1)
	end
end

-- ------------------------------------------------------------ the recipes view
-- One profession: its ranks still ahead, all of them, with who gives each
-- (user, 2026-12-13: "a rank is no recipe: a head of its own"); then its
-- recipes, each once, from the lowest skill to the highest. A click on a
-- recipe: the vendors who sell it, beside. Each part with its own head, in
-- the head's larger font, and its own columns.
local RANK_KEYS = { "name", "skill", "up", "from", "who", "zone", "where", "dist" }
local RECIPE_KEYS = { "name", "skill", "lvl", "cost", "make", "zone", "vendors", "where", "dist" }
local DROP_KEYS = { "name", "skill", "make", "lvl", "mobs" }
local QUEST_KEYS = { "name", "skill", "make", "lvl", "from", "who", "zone", "where", "dist" }
local RANK_WORD = { [1] = "ELITE", [2] = "RARE_ELITE", [3] = "BOSS", [4] = "RARE" }

-- a mob's levels against yours: red well above you, grey well below
local function MobLevelColor(lo, hi)
	local lvl = UnitLevel("player") or 0
	if lo > lvl + 2 then return 1, 0.25, 0.25 end
	if hi < lvl - 5 then return 0.55, 0.55, 0.55 end
	return 1, 1, 0.3
end

local recipes, chosenRecipe = {}, nil
local dropRecs, chosenDrop = {}, false   -- the recipes that drop; the chosen one is one of them
local FillRecipeList

local function MainRow(i, y, h, stripe, band)
	local row = Row(main, i)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", main.content, "RIGHT")
	row:SetHeight(h)
	row.sel:Hide()
	if row.skillHit then row.skillHit:Hide() end
	row.zone, row.rec, row.recipe, row.isDrop, row.out = nil, nil, nil, nil, nil
	row:EnableMouseWheel(false)
	row:SetScript("OnMouseWheel", nil)
	row:SetScript("OnEnter", nil)
	row:SetScript("OnLeave", nil)
	row:SetScript("OnClick", nil)
	Reset(row)
	Shade(row, stripe, band)
	row:Show()
	return row
end

local function HeadRow(i, y, words)
	local row = MainRow(i, y, ROW_H + 2, false, "head")
	row.head = true
	for key, word in pairs(words) do Put(row, key, word, Look.HEAD, 1, 0.80, 0.39) end
	return row
end

-- ------------------------------------------------------------ Farm, Craft
-- An item per row (user, 2026-12-13): what your gathering professions bring
-- in (Farm), your recipes by what they gain (Craft); each with how many
-- you have; prices from Auctionator, moves from Auction House Assistant,
-- each when that addon is on.
local FARM_KEYS = { "name", "price", "trend", "have", "mobs" }
-- each price with its profit right after it (user, 2026-12-28)
local CRAFT_KEYS = { "name", "skill", "cost", "low", "nLow", "profit", "median", "nMedian", "profitMedian", "trend", "have" }

-- Measuring only: the rows with the longest texts of each column will do, not
-- the several hundred of every profession.
local LONGEST = 12
-- a row's icon and name: the item's; an enchant makes none, the spell's
function UI.RowName(e)
	if e.item then return ns.Reagents.ItemLabel(e.item) end
	local icon = RA.RecipeIcon(e.rec)
	return (icon and ("|T" .. icon .. ":14|t ") or "") .. "|cffffffff" .. e.rec.name .. "|r"
end
local function Longest(list, keys, cells)
	if #list <= LONGEST * 4 then return list end
	local len, keep, out = {}, {}, {}
	local function Len(text)
		return #(text:gsub("|T.-|t", "##"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	for i, e in ipairs(list) do
		local row = { name = Len(UI.RowName(e)) }
		for key, cell in pairs(cells(e)) do row[key] = Len(type(cell) == "table" and tostring(cell[1]) or cell) end
		len[i] = row
	end
	for _, key in ipairs(keys) do
		local order = {}
		for i = 1, #list do order[i] = i end
		table.sort(order, function(a, b)
			local x, y = len[a][key] or 0, len[b][key] or 0
			if x ~= y then return x > y end
			return a < b
		end)
		for k = 1, LONGEST do keep[order[k]] = true end
	end
	for i, e in ipairs(list) do if keep[i] then out[#out + 1] = e end end
	return out
end

-- sort: { key = the column sorted by, set = fn(key) } makes the heads
-- clickable, the sorted one white
-- halves: where the width holds the table twice, the list's second half stands
-- right of the first (user, 2026-12-28: five short columns over the whole
-- width were mostly holes). It never asks for a wider window.
local function FillItems(kind, keys, heads, list, cells, click, sort, halves)
	UsePool(kind)
	if measuring then list = Longest(list, keys, cells) end
	local n, y, rows = 0, 0, {}
	local function Head(i)
		local head = HeadRow(i, 0, heads)
		rows[#rows + 1] = head
		if sort then
			if sort.key then Put(head, sort.key, heads[sort.key], Look.HEAD, 1, 1, 1) end
			-- the column under the cursor: the last whose left edge is left of it
			head:SetScript("OnClick", function(self)
				local x = GetCursorPosition() / self:GetEffectiveScale()
				local pick, at
				for _, key in ipairs(keys) do
					local left = Cell(self, key):GetLeft()
					if left and left - 4 <= x and (not at or left > at) then pick, at = key, left end
				end
				if pick then sort.set(pick) end
			end)
		end
		return head
	end
	if #list > 0 then
		n = 1
		Head(n)
		y = y + ROW_H + 2
	end
	local R = ns.Reagents
	for k, e in ipairs(list) do
		n = n + 1
		local row = MainRow(n, y, ROW_H, k % 2 == 0)
		Put(row, "name", R.ItemLabel(e.item))
		for key, cell in pairs(cells(e)) do
			if type(cell) == "table" then Put(row, key, cell[1], nil, cell[2], cell[3], cell[4])
			elseif cell ~= "" then Put(row, key, cell) end
		end
		row:SetScript("OnEnter", function(self)
			RowTip(self)
			if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.item) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		if click then row:SetScript("OnClick", function() click(e) end) end
		rows[#rows + 1] = row
		y = y + ROW_H
	end
	if #rows > 0 then
		local w = Fit(rows, keys)
		Need(w)
		local half = math.floor((innerW - HALF_GAP) / 2)
		if halves and w <= half then
			local left = math.ceil(#list / 2)
			local function Place(row, right, top)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", right and innerW - half or 0, -top)
				row:SetWidth(half)
			end
			Place(rows[1], false, 0)
			for k = 1, #list do
				local right = k > left
				local line = right and k - left or k
				Place(rows[k + 1], right, ROW_H + 2 + (line - 1) * ROW_H)
				Shade(rows[k + 1], line % 2 == 0)
			end
			if #list > left then
				n = n + 1
				Place(Head(n), true, 0)
			end
			y = ROW_H + 2 + left * ROW_H
			Fit(rows, keys, half)
		else
			Fit(rows, keys, innerW)
		end
	end
	HideRowsFrom(main, n + 1)
	main.content:SetHeight(math.max(1, y))
	main.empty:ClearAllPoints()
	main.empty:SetPoint("TOP", 0, -TOP - 40)
	-- nothing to list: nothing said (no line of ours unasked)
	main.empty:Hide()
end

-- to the copper, also from a gold on: a 0 there is a 0 (LineCoins)
local function Money(v) return v and UI.Money(math.floor(v + 0.5)) or "" end
local function Many(n) return n and { "\195\151" .. n, 0.6, 0.6, 0.6 } or "" end
local function Gain(v)
	if not v then return "" end
	if v >= 0 then return { Money(v), 0.25, 1, 0.25 } end
	return { "-" .. Money(-v), 1, 0.4, 0.4 }
end

-- the Farm tab's column, as on the map's list: a click sorts, again the
-- other way; numbers start high, names at A
local farmSort = {}
local function FillFarm()
	local R = ns.Reagents
	local list = R and R.FarmList and R.FarmList(RA.db.itemProf, RA.db.future) or {}
	if R and R.SortItems then R.SortItems(list, farmSort.key, farmSort.desc) end
	FillItems("farm", FARM_KEYS, { name = L.FCOL_REAGENT, price = L.FCOL_PRICE, trend = L.FCOL_TREND,
		have = L.SCOL_HAVE, mobs = L.FCOL_MOBS }, list, function(e)
		return { price = Money(e.price), trend = R.TrendText(e.trend), have = e.have > 0 and tostring(e.have) or "",
			mobs = #e.mobs > 0 and tostring(#e.mobs) or "" }
	end, function(e) R.Go(e.item) end, { key = farmSort.key, set = function(key)
		if farmSort.key == key then farmSort.desc = not farmSort.desc
		else farmSort.key, farmSort.desc = key, key ~= "name" end
		UI.Refresh()
	end }, true)
end

-- A craft's numbers as cells, one row's in Craft and in an item's own window.
local function CraftCells(e)
	local none = AuctionHouseAssistant_Price and { "-", 0.6, 0.6, 0.6 } or ""
	return { cost = Money(e.cost), low = e.low and Money(e.low) or none, nLow = e.nLow and Many(e.nLow) or none,
		-- none known yet: a dash, the column stays (user, 2026-12-28)
		median = e.median and Money(e.median) or none,
		nMedian = e.nMedian and Many(e.nMedian) or none, profitMedian = e.profitMedian and Gain(e.profitMedian) or none,
		profit = e.profit and Gain(e.profit) or none, trend = ns.Reagents.TrendText(e.trend), have = (e.have or 0) > 0 and tostring(e.have) or "" }
end
local function PutCells(row, cells)
	for key, cell in pairs(cells) do
		if type(cell) == "table" then Put(row, key, cell[1], nil, cell[2], cell[3], cell[4])
		elseif cell ~= "" then Put(row, key, cell) end
	end
end

local function ChooseRecipe(spell, isDrop)
	chosenRecipe, chosenDrop = spell, isDrop and true or false
	for _, row in ipairs(main.rows) do
		-- also on one scrolled out of its part: it is only shown again then
		row.sel:SetShown((row:IsShown() or row.out) and type(row.rec) == "table" and spell ~= nil and row.rec.spell == spell
			and (row.isDrop or false) == chosenDrop or false)
	end
	FillRecipeList()
end

-- The window beside opens only on a click on a row (user, 2026-12-24: it came
-- up by itself in Recipes and in Zones). Nothing chosen: it is closed, and no
-- refresh opens it. So on opening, on another tab or profession, on its cross.
local function Unchoose()
	selected, chosenRecipe, chosenDrop = nil, nil, false
	if list then list:Hide() end
	for _, row in ipairs(main and main.rows or {}) do if row.sel then row.sel:Hide() end end
end

-- ------------------------------------------------------------ parts that scroll
-- The Recipes tab's parts (Trainer, Recipe, Quest, Drop): one open at a time,
-- a click on another's head opens that one instead (user, 2026-12-28: all open
-- at once was too much to take in). It shows as many rows as the window holds
-- (partRows); the wheel over one moves its rows, at its end the window (user,
-- 2026-12-21). The trainer in the Zones tab: BOX_ROWS.
local PART_STEP, BOX_ROWS = 3, 16
local PART_GAP = 8
local partRows, openPart = 10, nil   -- both set by FillRecipes
local function TogglePart(name)
	-- false: all closed by you; nil: never chosen, the recipes
	RA.db.openPart = openPart ~= name and name or false
	Unchoose()
	UI.Refresh()
end
local function ToggleZonePart(name)
	RA.db.zonePart = zoneOpen ~= name and name or false
	Unchoose()
	UI.Refresh()
end
local partOff = {}
local PartWheel -- below FillRecipes

-- A part of count rows from y = top, most of them shown at once.
local function NewPart(key, count, top, most)
	local over = math.max(0, count - most)
	local off = math.min(math.max(partOff[key] or 0, 0), over)
	partOff[key] = off
	local pt = { key = key, count = count, off = off, over = over, top = top, most = most, rows = {} }
	return pt
end
local function Shown(pt, k) return k > pt.off and k <= pt.off + pt.most end
local function RowY(pt, k) return pt.top + (Shown(pt, k) and (k - pt.off - 1) or 0) * ROW_H end
local function Wheel(pt, row)
	if pt.over == 0 then return end
	row:EnableMouseWheel(true)
	row:SetScript("OnMouseWheel", function(_, delta) PartWheel(pt, delta) end)
end
local function AddRow(pt, row, k)
	row.out = not Shown(pt, k)
	pt.rows[k] = row
	Wheel(pt, row)
end
local function Bottom(pt) return pt.top + math.min(pt.count, pt.most) * ROW_H end

local function PlaceThumb(pt)
	local h = pt.most * ROW_H
	local th = math.max(10, math.floor(h * pt.most / pt.count))
	local ty = math.floor((h - th) * pt.off / pt.over)
	pt.thumb:ClearAllPoints()
	pt.thumb:SetPoint("TOPLEFT", 0, -ty)
	pt.thumb:SetPoint("TOPRIGHT", 0, -ty)
	pt.thumb:SetHeight(th)
end
-- The part scrolled to off: its rows are all filled already, those that come
-- into it are put in place, the others hidden. Nothing is filled again (user,
-- 2026-12-28: the game stuttered, every row was at each move of the wheel).
local function Slide(pt, off)
	local before = pt.off
	pt.off, partOff[pt.key] = off, off
	for k = before + 1, before + pt.most do
		local row = pt.rows[k]
		if row and not Shown(pt, k) then
			row.out = true
			row:Hide()
		end
	end
	for k = off + 1, off + pt.most do
		local row = pt.rows[k]
		if row then
			row.out = false
			row:SetPoint("TOPLEFT", 0, -RowY(pt, k))
			row:Show()
		end
	end
	if pt.thumb then PlaceThumb(pt) end
end

-- A thin bar at a part's right edge: where its rows shown stand among all.
-- owner: whose content the rows are on (the window, the zones view's box).
local function PartBars(parts, owner)
	owner.partBars = owner.partBars or {}
	local used = 0
	for _, pt in ipairs(parts) do
		if pt.over > 0 then
			used = used + 1
			local bar = owner.partBars[used]
			if not bar then
				bar = CreateFrame("Frame", nil, owner.content)
				bar:SetWidth(4)
				bar.track = bar:CreateTexture(nil, "OVERLAY")
				bar.track:SetAllPoints()
				bar.track:SetColorTexture(unpack(Look.WELL))
				bar.thumb = bar:CreateTexture(nil, "OVERLAY", nil, 1)
				bar.thumb:SetColorTexture(unpack(Look.BRONZE))
				owner.partBars[used] = bar
			end
			bar:SetFrameLevel(owner.content:GetFrameLevel() + 20) -- over the rows
			bar:ClearAllPoints()
			bar:SetPoint("TOPRIGHT", owner.content, "TOPRIGHT", -1, -pt.top)
			bar:SetHeight(pt.most * ROW_H)
			pt.thumb = bar.thumb
			PlaceThumb(pt)
			bar:Show()
		end
	end
	for i = used + 1, #owner.partBars do owner.partBars[i]:Hide() end
end

-- The profession's ranks still ahead: a head, then a row for each one who
-- gives it, the nearest first: the zone, where there and how far (user,
-- 2026-12-13). make(i, y, h, stripe, band) gives a row; in both views.
-- Its head folds it on a click (user, 2026-12-21: every part there). recipesTab:
-- the Recipes tab's part, else the Zones tab's. Ranks only: the trainers' recipes
-- are among the others, their number not here either (user, 2026-12-28).
-- Returns the last row's number, the y under it, the rows, the ranks, the part.
local function RankRows(make, prof, n, y, recipesTab)
	local rows = {}
	local ranks = prof and RA.Ranks(prof) or {}
	if #ranks == 0 then return n, y, rows, ranks end
	n = n + 1
	local head = make(n, y, ROW_H + 2, false, "head")
	head.head = true
	local shut
	if recipesTab then shut = openPart ~= "ranks"
	else shut = zoneOpen ~= "ranks" and not measuring end   -- the width is that of its rows, open or not
	local title = (shut and "+ " or "- ") .. L.RHEAD_RANKS
	for key, word in pairs({ name = title, up = L.RCOL_UPTO, skill = L.RCOL_SKILL, from = L.RCOL_FROM, who = L.RCOL_WHO,
		zone = L.COL_ZONE, where = L.LIST_COL_WHERE, dist = L.LIST_COL_DIST }) do
		Put(head, key, word, Look.HEAD, 1, 0.80, 0.39)
	end
	head:SetScript("OnClick", function() (recipesTab and TogglePart or ToggleZonePart)("ranks") end)
	rows[#rows + 1] = head
	y = y + ROW_H + 2
	-- only trainers: the head says so, no column of the same word
	local lines, mixed = {}, false
	for _, rank in ipairs(ranks) do mixed = mixed or rank.kind ~= "trainer" end
	for _, rank in ipairs(shut and {} or ranks) do
		local sources = RA.RankSources(rank)
		for i = 1, math.max(1, #sources) do   -- nobody known: the rank alone
			lines[#lines + 1] = setmetatable({ where = sources[i] }, { __index = rank })
		end
	end
	local pt = NewPart((recipesTab and "ranks:" or "box:") .. tostring(prof), #lines, y, recipesTab and partRows or BOX_ROWS)
	Wheel(pt, head)
	for k, rank in ipairs(lines) do
		n = n + 1
		local row = make(n, RowY(pt, k), ROW_H, k % 2 == 0)
		AddRow(pt, row, k)
		local col = rank.capped and ORANGE or { 1, 1, 1 }
		Put(row, "name", rank.name, nil, col[1], col[2], col[3])
		Put(row, "up", rank.cap)
		Put(row, "skill", rank.recipe.skill or "")
		if rank.ready then row.cells.skill:SetTextColor(0.25, 1, 0.25) else row.cells.skill:SetTextColor(1, 0.25, 0.25) end
		local from, who = RankFrom(rank)
		if mixed then Put(row, "from", from) end
		Put(row, "who", who)
		local w = rank.where
		if w then
			if w.zone then Put(row, "zone", w.zone) end
			if w.x then Put(row, "where", (w.entrance and L.ENTRANCE .. " " or "") .. Coords(w.x, w.y)) end
			PutDist(row, "dist", w.yards, w.continent, true)
		end
		row:SetScript("OnEnter", function(self)
			PopStart()
			RankPop(rank, prof)
			if w and w.x then
				PopLine()
				PopRow(L.RANK_CLICK)
			end
			PopShow(self)
			local win = main
			pop.f:SetPoint("TOPLEFT", win, "TOPRIGHT", 3, (self:GetTop() or 0) - (win:GetTop() or 0))
		end)
		row:SetScript("OnLeave", PopHide)
		row:SetScript("OnClick", function() RankWaypoint(rank) end)
		rows[#rows + 1] = row
	end
	return n, Bottom(pt), rows, ranks, pt
end

-- The zones view: the ranks over the zones table and the zones' bar, in a box
-- of their own (the table's heads stay fixed under it). Returns its height.
local FillRankBox
function FillRankBox(prof)
	local box = main.rankBox
	for _, bar in ipairs(box.partBars or {}) do bar:Hide() end
	local function make(i, y, h, stripe, band)
		local row = Row(box, i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetPoint("RIGHT", box, "RIGHT")
		row:SetHeight(h)
		row.sel:Hide()
		row.zone, row.rec, row.recipe, row.isDrop, row.out = nil, nil, nil, nil, nil
		row:EnableMouseWheel(false)
		row:SetScript("OnMouseWheel", nil)
		row:SetScript("OnEnter", nil)
		row:SetScript("OnLeave", nil)
		row:SetScript("OnClick", nil)
		Reset(row)
		Shade(row, stripe, band)
		row:Show()
		return row
	end
	local n, y, rows, _, pt = RankRows(make, prof, 0, 0)
	HideRowsFrom(box, n + 1)
	main.zoneBar = nil
	if #rows == 0 then
		zoneOpen = "zones"   -- alone: always open
		box:Hide()
		return 0
	end
	Need((Fit(rows, RANK_KEYS)))
	Fit(rows, RANK_KEYS, innerW)
	for _, row in ipairs(rows) do
		if row.out then row:Hide() end
	end
	PartBars({ pt }, box)
	y = y + PART_GAP
	main.zoneBar = make(n + 1, y, ROW_H + 2, false, "head")
	main.zoneBar.head = true
	main.zoneBar:SetScript("OnClick", function() ToggleZonePart("zones") end)
	ZoneBar()
	y = y + ROW_H + 2
	box:SetHeight(y)
	box:Show()
	return y + 2
end

-- ------------------------------------------------------------ by colour
-- The Recipes tab's colours (user, 2026-12-28): a square for each right of the
-- search, with how many recipes have it in all the parts; those clicked are the
-- ones listed, none: all. Kept for the character. A recipe whose colour is not
-- known (white) stays. A click on the word Skill sorts by colour, the best for
-- your skill first; until you log out, as the other tables' sorting.
do   -- a block: a file holds 200 locals
local COLORS = { "grey", "green", "yellow", "orange", "red" }   -- the squares, from the easiest (user, 2026-12-28)
local SORTED = { "orange", "yellow", "green", "grey", "red" }   -- the list, by a click on Skill
local PLACE = { orange = 1, yellow = 2, green = 3, grey = 4, white = 5, red = 6 }
local byColor = false
local function Hue(name) return RA.HUE[name] or RA.STATUS_COLOR.skill end   -- red is a status
local function Ticked()
	-- at first all but green and grey (user, 2026-12-28)
	if type(RA.db.listColors) ~= "table" then RA.db.listColors = { orange = true, yellow = true, red = true } end
	return RA.db.listColors
end
function UI.AnyColor() return next(Ticked()) ~= nil end

-- The recipes of a part that are listed, in their order; each colour's number
-- is added to counts. The widths are measured by all of them.
function UI.Pick(recs, counts)
	if not recs or measuring then return recs end
	local ticked, any, out, place = Ticked(), UI.AnyColor(), {}, {}
	for i, rec in ipairs(recs) do
		local hue = RA.RecipeHue(rec)
		counts[hue] = (counts[hue] or 0) + 1
		if not any or hue == "white" or ticked[hue] then
			out[#out + 1] = rec
			place[rec] = PLACE[hue] * 100000 + i   -- of one colour: as they came, by skill
		end
	end
	if byColor then table.sort(out, function(a, b) return place[a] < place[b] end) end
	return out
end

-- The word Skill in an open part's head: a button of its own, the rest of the
-- head folds the part. Sorted by colour: white, the colours in a line under it.
function UI.SkillHead(head, open)
	local cell, hit = head.cells.skill, head.skillHit
	if not (open and cell and cell:IsShown()) then return end
	if not hit then
		hit = CreateFrame("Button", nil, head)
		hit:SetHeight(ROW_H + 2)
		Look.Hover(hit)
		hit.line = {}
		for i, name in ipairs(SORTED) do
			hit.line[i] = hit:CreateTexture(nil, "ARTWORK")
			hit.line[i]:SetHeight(2)
			Look.Paint(hit.line[i], Hue(name))
		end
		hit:SetScript("OnClick", function()
			byColor = not byColor
			wipe(partOff)   -- from the top
			UI.Refresh()
		end)
		hit:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L.RCOL_SKILL, 1, 0.82, 0)
			GameTooltip:AddLine(L.COLOR_SORT_TIP, 0.5, 0.8, 1, true)
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", GameTooltip_Hide)
		head.skillHit = hit
	end
	hit:ClearAllPoints()
	hit:SetPoint("LEFT", cell, "LEFT", -2, 0)
	hit:SetPoint("RIGHT", cell, "RIGHT", 2, 0)
	local w = math.max(4, math.floor(TextW(cell) / #COLORS))
	for i, t in ipairs(hit.line) do
		t:SetWidth(w)
		t:ClearAllPoints()
		t:SetPoint("BOTTOM", hit, "BOTTOM", (i - (#COLORS + 1) / 2) * w, 1)
		t:SetShown(byColor)
	end
	cell:SetTextColor(unpack(byColor and Look.WHITE or Look.GOLD))
	hit:Show()
end

-- The squares, made once with the window.
function UI.ColorButtons(search)
	local W, H, GAP, AWAY = 52, 20, 4, 8   -- W: a number of three digits whole
	local box = CreateFrame("Frame", nil, main)
	box:SetSize(#COLORS * (W + GAP) - GAP, H)
	box:SetPoint("LEFT", search, "RIGHT", AWAY, 0)
	local buttons = {}
	for i, name in ipairs(COLORS) do
		local b = CreateFrame("Button", nil, box)
		b:SetSize(W, H)
		b:SetPoint("LEFT", (i - 1) * (W + GAP), 0)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.Edge = Look.Edge(b, 0, MID)
		b.square = b:CreateTexture(nil, "ARTWORK")
		b.square:SetSize(10, 10)
		b.square:SetPoint("LEFT", 6, 0)
		Look.Paint(b.square, Hue(name))
		b.count = Font(b, "GameFontHighlight")
		b.count:SetPoint("LEFT", b.square, "RIGHT", 2, 0)
		b.count:SetPoint("RIGHT", -3, 0)
		b.count:SetJustifyH("CENTER")
		Look.Hover(b, 0.15)
		b:SetScript("OnClick", function()
			Ticked()[name] = not Ticked()[name] or nil
			wipe(partOff)
			UI.Refresh()
		end)
		b:SetScript("OnEnter", function(self)
			local c = Hue(name)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L.COLOR_NAMES[name], c[1], c[2], c[3])
			GameTooltip:AddLine(L.COLOR_TIPS[name], 1, 1, 1, true)
			GameTooltip:AddLine(L.COLOR_CLICK, 0.5, 0.8, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		buttons[name] = b
	end
	function box.Set(_, counts)
		local any = UI.AnyColor()
		for name, b in pairs(buttons) do
			local on, n = Ticked()[name], counts[name] or 0
			b.count:SetText(n)
			b.count:SetTextColor(unpack((on or not any and n > 0) and Look.WHITE or Look.GREY))
			b.square:SetAlpha((on or not any) and 1 or 0.35)
			Look.Paint(b.bg, on and Look.PICKED or Look.BUTTON)
			b.Edge(on and Look.GOLD or MID)
		end
	end
	main.colors = box
	main.colorsW = AWAY + box:GetWidth()   -- what the search gives up for them
end
end

local function FillRecipes(prof, drops, quests)
	UsePool("recipes")
	local n, y = 0, 0
	local rankRows, recipeRows, dropRows, questRows = {}, {}, {}, {}
	-- Trainer, Recipe, Quest, Drop: at most partRows rows, the rest
	-- scrolled to inside the part (user, 2026-12-21); the column widths go by all.
	local parts = {}
	local function Part(name, count, top)
		local pt = NewPart(tostring(prof) .. ":" .. name, count, top, partRows)
		parts[#parts + 1] = pt
		return pt
	end
	-- the open part; it has nothing for this profession: the first that has
	local ahead = prof and #RA.Ranks(prof) or 0
	local has = { ranks = ahead > 0, recipes = #recipes > 0, quests = quests and #quests > 0 or false,
		drops = drops and #drops > 0 or false }
	openPart = RA.db.openPart
	if openPart == nil then openPart = "recipes" end
	if openPart and not has[openPart] then
		openPart = nil
		for _, name in ipairs({ "recipes", "quests", "drops", "ranks" }) do
			if has[name] then openPart = name break end
		end
	end
	local heads = ahead > 0 and 1 or 0
	for name, any in pairs(has) do if any and name ~= "ranks" then heads = heads + 1 end end
	partRows = math.max(5, math.floor((MAIN_H - TOP - 12 - heads * (ROW_H + 2 + PART_GAP)) / ROW_H))
	local ranks
	n, y, rankRows, ranks, parts[1] = RankRows(MainRow, prof, n, y, true)
	if #rankRows > 0 then y = y + PART_GAP end
	local recipeShut = openPart ~= "recipes"
	if #recipes > 0 then
		n = n + 1
		local head = HeadRow(n, y, { name = (recipeShut and "+ " or "- ") .. L.RHEAD_RECIPE_N:format(#recipes),
			skill = L.RCOL_SKILL, lvl = L.RCOL_LEVEL, cost = L.RCOL_COST, make = L.CCOL_COST,
			zone = L.RCOL_NEAREST_ZONE, vendors = L.RCOL_VENDORS, where = L.LIST_COL_WHERE, dist = L.RCOL_NEAREST })
		head:SetScript("OnClick", function() TogglePart("recipes") end)
		recipeRows[#recipeRows + 1] = head
		y = y + ROW_H + 2
	end
	local rp = Part("recipes", recipeShut and 0 or #recipes, y)
	if recipeRows[1] then Wheel(rp, recipeRows[1]) end
	for k, rec in ipairs(recipeShut and {} or recipes) do
		n = n + 1
		local row = MainRow(n, RowY(rp, k), ROW_H, k % 2 == 0)
		AddRow(rp, row, k)
		Icon(row, RA.RecipeIcon(rec), 4, 14)
		PutRecipe(row, rec)
		PutLevel(row, "lvl", rec.recipe)
		PutCost(row, "cost", rec.recipe)
		PutMake(row, rec.recipe)
		Put(row, "vendors", rec.count)
		-- the nearest vendor's zone and place, on another continent too (user,
		-- 2026-12-13: "coordinates everywhere"); the zones come nearest first
		local nearZ = rec.zones and rec.zones[1]
		local nearV = rec.nearV or (nearZ and nearZ.vendors[1])
		if nearZ then Put(row, "zone", nearZ.name) end
		if nearV and nearV.x then Put(row, "where", Coords(nearV.x, nearV.y)) end
		PutDist(row, "dist", rec.yards, rec.continent, true)
		row.rec = rec
		row.recipe = rec
		row:SetScript("OnEnter", function(self)
			RecipeTip(self)
			if not self.rec.yards and self.rec.continent then
				GameTooltip:AddLine(L.ON_CONTINENT:format(self.rec.continent), 0.8, 0.8, 0.8)
			end
			GameTooltip:AddLine(L.RECIPE_CLICK, 0.5, 0.8, 1)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row:SetScript("OnClick", function(self)
			if IsShiftKeyDown() then LinkRecipe(self.rec) return end
			ChooseRecipe(self.rec.spell)
		end)
		recipeRows[#recipeRows + 1] = row
	end
	y = Bottom(rp)
	local emptyY = y
	-- the recipes only a quest gives (user, 2026-12-21: they were nowhere),
	-- a part that folds as the drops; the quest and who gives it, where;
	-- a click puts a waypoint on the giver
	if quests and #quests > 0 then
		local shut = openPart ~= "quests"
		if #recipeRows > 0 or #rankRows > 0 then y = y + PART_GAP end
		n = n + 1
		local head = HeadRow(n, y, { name = (shut and "+ " or "- ") .. L.RHEAD_QUEST:format(#quests),
			skill = L.RCOL_SKILL, make = L.CCOL_COST, lvl = L.RCOL_LEVEL, from = L.RANK_QUEST, who = L.RCOL_WHO, zone = L.COL_ZONE,
			where = L.LIST_COL_WHERE, dist = L.LIST_COL_DIST })
		head:SetScript("OnClick", function() TogglePart("quests") end)
		questRows[#questRows + 1] = head
		y = y + ROW_H + 2
		local qp = Part("quests", shut and 0 or #quests, y)
		Wheel(qp, head)
		for k, rec in ipairs(shut and {} or quests) do
			n = n + 1
			local row = MainRow(n, RowY(qp, k), ROW_H, k % 2 == 0)
			AddRow(qp, row, k)
			Icon(row, RA.RecipeIcon(rec), 4, 14)
			PutRecipe(row, rec)
			PutMake(row, rec.recipe)
			-- the level you need: to take the quest, or to use what it makes
			local lvl = math.max(RA.UseLevel(rec.recipe) or 0, rec.level or 0)
			if lvl > 1 then
				local c = RA.LevelColor(lvl)
				Put(row, "lvl", lvl, nil, c[1], c[2], c[3])
			end
			Put(row, "from", rec.quest)
			Put(row, "who", rec.where and rec.where.name)
			local w = rec.where
			if w then
				if w.zone then Put(row, "zone", w.zone) end
				Put(row, "where", Coords(w.x, w.y))
				PutDist(row, "dist", w.yards, w.continent, true)
			end
			row.rec, row.recipe, row.isDrop = rec, rec, "quest"
			row:SetScript("OnEnter", function(self)
				RecipeTip(self)
				if self.rec.where then GameTooltip:AddLine(L.RANK_CLICK, 0.5, 0.8, 1) end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
			row:SetScript("OnClick", function(self)
				if IsShiftKeyDown() then LinkRecipe(self.recipe) return end
				RankWaypoint(self.rec)
			end)
			questRows[#questRows + 1] = row
		end
		y = Bottom(qp)
	end
	-- the recipes that drop (from Questie, when it is installed), a part that
	-- folds at its head; a click on one shows beside the zones it drops in
	-- and their mobs, as a bought recipe shows its vendors (user, 2026-12-13)
	if drops and #drops > 0 then
		local shut = openPart ~= "drops"
		if #recipeRows > 0 or #rankRows > 0 or #questRows > 0 then y = y + PART_GAP end
		n = n + 1
		local head = HeadRow(n, y, { name = (shut and "+ " or "- ") .. L.RHEAD_DROP:format(#drops), skill = L.RCOL_SKILL,
			make = L.CCOL_COST, lvl = L.RCOL_LEVEL,
			mobs = L.RCOL_MOBS })
		head:SetScript("OnClick", function() TogglePart("drops") end)
		dropRows[#dropRows + 1] = head
		y = y + ROW_H + 2
		local dp = Part("drops", shut and 0 or #drops, y)
		Wheel(dp, head)
		for k, rec in ipairs(shut and {} or drops) do
			n = n + 1
			local row = MainRow(n, RowY(dp, k), ROW_H, k % 2 == 0)
			AddRow(dp, row, k)
			Icon(row, RA.RecipeIcon(rec), 4, 14)
			PutRecipe(row, rec)
			PutMake(row, rec.recipe)
			PutLevel(row, "lvl", rec.recipe)
			Put(row, "mobs", rec.mobs)
			row.rec, row.recipe, row.isDrop = rec, rec, true
			row:SetScript("OnEnter", function(self)
				RecipeTip(self)
				GameTooltip:AddLine(L.DROP_CLICK, 0.5, 0.8, 1)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
			row:SetScript("OnClick", function(self)
				if IsShiftKeyDown() then LinkRecipe(self.recipe) return end
				ChooseRecipe(self.rec.spell, true)
			end)
			dropRows[#dropRows + 1] = row
		end
		y = Bottom(dp)
	end
	if #rankRows > 0 then Need((Fit(rankRows, RANK_KEYS))) Fit(rankRows, RANK_KEYS, innerW) end
	if #recipeRows > 0 then Need((Fit(recipeRows, RECIPE_KEYS))) Fit(recipeRows, RECIPE_KEYS, innerW) end
	if #dropRows > 0 then Need((Fit(dropRows, DROP_KEYS))) Fit(dropRows, DROP_KEYS, innerW) end
	if #questRows > 0 then Need((Fit(questRows, QUEST_KEYS))) Fit(questRows, QUEST_KEYS, innerW) end
	for name, rows in pairs({ recipes = recipeRows, quests = questRows, drops = dropRows }) do
		if rows[1] then UI.SkillHead(rows[1], openPart == name) end
	end
	HideRowsFrom(main, n + 1)
	for i = 1, n do
		local row = main.rows[i]
		if row and row.out then row:Hide() end
	end
	PartBars(parts, main)
	main.content:SetHeight(math.max(1, y))
	main.empty:ClearAllPoints()
	main.empty:SetPoint("TOP", 0, -(TOP + emptyY + 16))
	main.empty:SetText(UI.AnyColor() and L.COLORS_NONE or #ranks > 0 and L.TILE_NONE or L.NOTHING)
	main.empty:SetShown(#recipes == 0 and not (drops and #drops > 0) and not (quests and #quests > 0))
end

function PartWheel(pt, delta)
	local off = math.min(math.max(pt.off - delta * PART_STEP, 0), pt.over)
	if off == pt.off then
		-- at its end: the window goes on
		local sc = (pt.owner or main).scroll
		local fn = sc and sc:GetScript("OnMouseWheel")
		if fn then
			fn(sc, delta)
		elseif sc then
			local range = sc:GetVerticalScrollRange() or 0
			sc:SetVerticalScroll(math.min(math.max(sc:GetVerticalScroll() - delta * 3 * ROW_H, 0), range))
		end
		return
	end
	Slide(pt, off)
end

-- Craft: the recipes of the Recipes tab in the same parts, with the same counts
-- (user, 2026-12-28: "not the same number, and not by where the recipe is
-- from"), and before them the learned ones; in each the best profit first. An
-- enchant makes nothing to sell: only what it costs. One part open at a time.
local FillCraft
do   -- a block: a file holds 200 locals
local craftOf = {}   -- [profession] = its parts, found once for each gen
local craftParts, craftOpen = {}, nil
local CRAFT_HEADS = { learned = "CHEAD_LEARNED", recipes = "RHEAD_RECIPE_N", quests = "RHEAD_QUEST",
	drops = "RHEAD_DROP", other = "CHEAD_OTHER" }
local CRAFT_ORDER = { "learned", "recipes", "quests", "drops", "other" }
local function CraftRecipes(prof, gen)
	local kept = craftOf[prof]
	if kept and kept.gen == gen then return kept end
	local opts = { prof = prof, hideKnown = true }
	local found = { gen = gen, learned = {}, recipes = RA.RecipesFrom(RA.BuildZones(opts)),
		quests = RA.QuestRecipes(opts), drops = RA.DropRecipes(opts) or {}, other = {} }
	local listed, bySpell = {}, {}
	for _, key in ipairs({ "recipes", "quests", "drops" }) do
		for _, rec in ipairs(found[key]) do listed[rec.spell] = true end
	end
	for _, recipe in ipairs((ns.Catalog or {})[prof] or {}) do
		bySpell[recipe.spell] = recipe
		if not recipe.rank and RA.Known(recipe.spell) then
			found.learned[#found.learned + 1] = { spell = recipe.spell, recipe = recipe, prof = prof,
				name = RA.SpellName(recipe.spell) or ("#" .. recipe.spell), status = "known" }
		end
	end
	for _, f in ipairs((RA.FutureRecipes(prof))) do
		if not listed[f.spell] then
			found.other[#found.other + 1] = { spell = f.spell, recipe = bySpell[f.spell], prof = prof,
				name = RA.SpellName(f.spell) or ("#" .. f.spell), status = f.status }
		end
	end
	craftOf[prof] = found
	return found
end
local function CraftRow(e)
	local cells = CraftCells(e)
	-- one not learned yet: the skill it needs
	local c = e.rec.status ~= "known" and RA.SkillColor(e.rec.spell, e.rec.recipe, e.rec.prof)
	cells.skill = c and { e.rec.recipe.skill or "", c[1], c[2], c[3] } or ""
	return cells
end
local function CraftHeads(title)
	return { name = title, skill = L.RCOL_SKILL, cost = L.CCOL_COST, low = L.CCOL_LOW, median = L.CCOL_MEDIAN,
		nLow = L.CCOL_QTY, nMedian = L.CCOL_QTY, profit = L.CCOL_PROFIT, profitMedian = L.CCOL_PROFIT,
		trend = L.FCOL_TREND, have = L.SCOL_HAVE }
end
local function DrawCraft()
	UsePool("craft")
	local n, y, open, bars = 0, 0, {}, {}
	local room = math.max(5, math.floor((MAIN_H - main.tableTop - 12 - #craftParts * (ROW_H + 2 + PART_GAP)) / ROW_H))
	for i, part in ipairs(craftParts) do
		if i > 1 then y = y + PART_GAP end
		n = n + 1
		local shut = craftOpen ~= part.key
		local title = (shut and "+ " or "- ") .. L[CRAFT_HEADS[part.key]]:format(#part.list)
		local head = HeadRow(n, y, shut and { name = title } or CraftHeads(title))
		head:SetScript("OnClick", function()
			-- false: closed by you; nil: never chosen, the first
			RA.db.craftPart = shut and part.key or false
			UI.Refresh()
		end)
		y = y + ROW_H + 2
		if shut then
			Fit({ head }, { "name" }, innerW)
		else
			open[1] = head
			local pt = NewPart("craft:" .. tostring(RA.db.itemProf) .. ":" .. part.key, #part.list, y, room)
			bars[1] = pt
			Wheel(pt, head)
			for k, e in ipairs(part.list) do
				n = n + 1
				local row = MainRow(n, RowY(pt, k), ROW_H, k % 2 == 0)
				AddRow(pt, row, k)
				Put(row, "name", UI.RowName(e))
				PutCells(row, CraftRow(e))
				if not e.item then row.recipe = e.rec end
				row:SetScript("OnEnter", function(self)
					if not e.item then return RecipeTip(self) end
					RowTip(self)
					if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.item) end
					GameTooltip:Show()
				end)
				row:SetScript("OnLeave", GameTooltip_Hide)
				open[#open + 1] = row
			end
			y = Bottom(pt)
		end
	end
	if open[1] then Fit(open, CRAFT_KEYS, innerW) end
	for _, row in ipairs(open) do if row.out then row:Hide() end end
	HideRowsFrom(main, n + 1)
	PartBars(bars, main)
	main.content:SetHeight(math.max(1, y))
	main.empty:Hide()   -- nothing to list: nothing said
end
function FillCraft(gen)
	local R = ns.Reagents
	if not R then return end
	local lists, have = {}, R.Bags()
	for _, key in ipairs(CRAFT_ORDER) do lists[key] = {} end
	for prof in pairs(RA.Skills()) do
		if not GATHERING[prof] and (not RA.db.itemProf or RA.db.itemProf == prof) then
			local found = CraftRecipes(prof, gen)
			for _, key in ipairs(CRAFT_ORDER) do
				for _, rec in ipairs((key == "learned" or RA.db.future) and found[key] or {}) do
					local e = R.CraftOf(rec.spell, rec.recipe.creates, have)
					e.rec = rec
					table.insert(lists[key], e)
				end
			end
		end
	end
	if measuring then
		-- the width is that of all the parts, open or not
		local all = {}
		for _, key in ipairs(CRAFT_ORDER) do for _, e in ipairs(lists[key]) do all[#all + 1] = e end end
		UsePool("craft")
		local rows = { HeadRow(1, 0, CraftHeads(L.RCOL_RECIPE)) }
		for k, e in ipairs(Longest(all, CRAFT_KEYS, CraftRow)) do
			local row = MainRow(k + 1, k * ROW_H, ROW_H)
			Put(row, "name", UI.RowName(e))
			PutCells(row, CraftRow(e))
			rows[#rows + 1] = row
		end
		Need((Fit(rows, CRAFT_KEYS)))
		return HideRowsFrom(main, #rows + 1)
	end
	craftParts, craftOpen = {}, nil
	for _, key in ipairs(CRAFT_ORDER) do
		if #lists[key] > 0 then
			table.sort(lists[key], function(a, b)
				if a.profit ~= b.profit then return (a.profit or -math.huge) > (b.profit or -math.huge) end
				local x, y = a.rec.recipe.skill or 0, b.rec.recipe.skill or 0
				if x ~= y then return x < y end
				return a.rec.spell < b.rec.spell
			end)
			craftParts[#craftParts + 1] = { key = key, list = lists[key] }
			if RA.db.craftPart == key then craftOpen = key end
		end
	end
	if not craftOpen and RA.db.craftPart ~= false and craftParts[1] then craftOpen = craftParts[1].key end
	-- their medians, looked for while the auction house is open: the open part's first
	if AuctionHouseAssistant_Search then
		local ids, seen = {}, {}
		for pass = 1, 2 do
			for _, part in ipairs(craftParts) do
				for _, e in ipairs((part.key == craftOpen) == (pass == 1) and part.list or {}) do
					if e.item and not seen[e.item] then
						seen[e.item] = true
						ids[#ids + 1] = e.item
					end
				end
			end
		end
		AuctionHouseAssistant_Search(ids, function() return main:IsVisible() and View() == "craft" end)
	end
	DrawCraft()
end
end

-- Beside: the chosen recipe, then by continent (yours first) each zone that
-- sells it (its levels, how far) and there its vendors (where each stands).
local FillDropList
function FillRecipeList()
	if not list then return end
	if chosenDrop then return FillDropList() end
	ListWords("vendor")
	local rec
	for _, r in ipairs(recipes) do if r.spell == chosenRecipe then rec = r break end end
	list.titleText:SetText(rec and rec.name or "")
	local n, y = 0, 0
	if rec then
		n = n + 1
		local head = NextRow(n, y, ROW_H, true)
		Icon(head, RA.RecipeIcon(rec), 4, 16)
		local col = RA.RecipeColor(rec)
		head.span = true
		Put(head, "name", rec.name, Look.HEAD, col[1], col[2], col[3])
		head.recipe = rec
		head:SetScript("OnEnter", RecipeTip)
		head:SetScript("OnLeave", GameTooltip_Hide)
		head:SetScript("OnClick", function(self) if IsShiftKeyDown() then LinkRecipe(self.recipe) end end)
		y = y + ROW_H
		-- by continent, each named once with its zones under it (user,
		-- 2026-12-13): yours first (its zones nearest first), then the others
		local groups, order = {}, {}
		local mine = RA.ContinentName and RA.PlayerZone() and RA.ContinentName(RA.PlayerZone())
		for _, z in ipairs(rec.zones) do
			local k = z.zone.continent or (z.yards and mine) or "?"
			if not groups[k] then
				groups[k] = { here = false, zones = {} }
				order[#order + 1] = k
			end
			if z.yards then groups[k].here = true end
			table.insert(groups[k].zones, z)
		end
		local at = {}
		for i, k in ipairs(order) do at[k] = i end
		table.sort(order, function(a, b)
			if groups[a].here ~= groups[b].here then return groups[a].here end
			return at[a] < at[b]
		end)
		for _, k in ipairs(order) do
			n = n + 1
			local cr = NextRow(n, y, ROW_H)
			cr.span = true
			Put(cr, "name", k ~= "?" and k or L.ELSEWHERE, "GameFontHighlight", 0.55, 0.75, 1)
			y = y + ROW_H
			for _, z in ipairs(groups[k].zones) do
				local zone = z.zone
				n = n + 1
				local zr = NextRow(n, y, ROW_H)
				zr.indent = 18
				Put(zr, "name", zone.name, nil, 1, 1, 1)
				if zone.minLevel then Put(zr, "lvl", LevelText(zone), nil, LevelColor(zone)) end
				PutDist(zr, "dist", z.yards, zone.continent)
				y = y + ROW_H
				for _, v in ipairs(z.vendors) do
					n = n + 1
					VendorRow(n, y, v, zone.name, 30, zone.continent)
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(rec ~= nil)
end


-- A dropped recipe's mobs on the map: where each spawns, every point, not
-- one (user, 2026-12-13: "an area, if Questie has an area"); the waypoint
-- at the nearest. dungeon: its name, they are inside: only the way in.
local function ShowMobs(title, mobs, map, x, y, name, dungeon)
	if dungeon then
		RA.Waypoint(map, x, y, L.ENTRANCE_TO:format(name, dungeon))
		return
	end
	local dots = {}
	for _, mob in ipairs(mobs) do
		local lv = mob.lo > 0 and (mob.lo == mob.hi and tostring(mob.lo) or (mob.lo .. "-" .. mob.hi)) or nil
		for _, p in ipairs(mob.spawns or {}) do dots[#dots + 1] = { p[1], p[2], p[3], mob.name, lv } end
	end
	if ns.ReagentMap and ns.ReagentMap.ShowDots then ns.ReagentMap.ShowDots(title, "drop", dots) end
	RA.Waypoint(map, x, y, name, true)
end

-- Beside, for a recipe that drops: by continent (yours first) the zones it
-- drops in (their levels, how many kinds of mob, how far), and under each
-- its mobs (levels, the chance where known, the nearest spawn).
function FillDropList()
	ListWords("drop")
	local rec
	for _, r in ipairs(dropRecs) do if r.spell == chosenRecipe then rec = r break end end
	list.titleText:SetText(rec and rec.name or "")
	local n, y = 0, 0
	if rec then
		n = n + 1
		local head = NextRow(n, y, ROW_H, true)
		Icon(head, RA.RecipeIcon(rec), 4, 16)
		local col = RA.RecipeColor(rec)
		head.span = true
		Put(head, "name", rec.name, Look.HEAD, col[1], col[2], col[3])
		head.recipe = rec
		head:SetScript("OnEnter", RecipeTip)
		head:SetScript("OnLeave", GameTooltip_Hide)
		head:SetScript("OnClick", function(self) if IsShiftKeyDown() then LinkRecipe(self.recipe) end end)
		y = y + ROW_H
		local groups, order = {}, {}
		local mine = RA.ContinentName and RA.PlayerZone() and RA.ContinentName(RA.PlayerZone())
		for _, zone in ipairs(RA.DropPlaces(rec.recipe.teach)) do
			local k = zone.continent or (zone.yards and mine) or "?"
			if not groups[k] then
				groups[k] = { here = false, zones = {} }
				order[#order + 1] = k
			end
			if zone.yards then groups[k].here = true end
			table.insert(groups[k].zones, zone)
		end
		local at = {}
		for i, k in ipairs(order) do at[k] = i end
		table.sort(order, function(a, b)
			if groups[a].here ~= groups[b].here then return groups[a].here end
			return at[a] < at[b]
		end)
		for _, k in ipairs(order) do
			n = n + 1
			local cr = NextRow(n, y, ROW_H)
			cr.span = true
			Put(cr, "name", k ~= "?" and k or L.ELSEWHERE, "GameFontHighlight", 0.55, 0.75, 1)
			y = y + ROW_H
			for _, zone in ipairs(groups[k].zones) do
				n = n + 1
				local zr = NextRow(n, y, ROW_H)
				zr.indent = 18
				Put(zr, "name", zone.name, nil, 1, 1, 1)
				if zone.minLevel then Put(zr, "lvl", LevelText(zone), nil, LevelColor(zone)) end
				-- another continent: its name, as the vendors' (user, 2026-12-28: these were empty)
				if zone.entrance then Put(zr, "where", L.ENTRANCE) end
				PutDist(zr, "dist", zone.yards, zone.continent)
				local inside = zone.entrance and zone.name or nil
				local first = zone.mobs[1]
				if first and first.map then
					zr:SetScript("OnClick", function()
						ShowMobs(rec.name, zone.mobs, first.map, first.x, first.y, first.name, inside)
					end)
				end
				y = y + ROW_H
				for _, mob in ipairs(zone.mobs) do
					n = n + 1
					local mr = NextRow(n, y, ROW_H)
					mr.indent = 30
					local word = RANK_WORD[mob.rank]
					local name = word and (mob.name .. "  |cff999999(" .. L["MOB_" .. word] .. ")|r") or mob.name
					Put(mr, "name", name, "GameFontNormal", 1, 0.45, 0.35)
					if mob.lo > 0 then
						Put(mr, "lvl", mob.lo == mob.hi and tostring(mob.lo) or (mob.lo .. "-" .. mob.hi), nil,
							MobLevelColor(mob.lo, mob.hi))
					else
						Put(mr, "lvl", "?", nil, 0.6, 0.6, 0.6)   -- QuestieDB has no level for it
					end
					if mob.rate then Put(mr, "rate", ns.Reagents.Percent(mob.rate)) end
					if mob.x then Put(mr, "where", Coords(mob.x, mob.y)) end
					PutDist(mr, "dist", mob.yards, zone.continent)
					if mob.map then
						mr:SetScript("OnClick", function() ShowMobs(rec.name, { mob }, mob.map, mob.x, mob.y, mob.name, inside) end)
					end
					y = y + ROW_H
				end
			end
		end
	end
	FitList(n, y)
	list:SetShown(rec ~= nil)
end

-- ------------------------------------------------------------ an item's recipes
-- A window of its own on a Ctrl-click on an item (user, 2026-12-28): on top how
-- it is made, then what it goes into, a fold for each profession, yours open;
-- as you left them until you log out. Of a profession's recipes the ten that
-- gain most, the rest under the wheel: the next professions are to be seen
-- (user, 2026-12-28).
local used, folds = nil, {}
local USED_MOST = 10
local USED_TOP = 38
local function UsedWindow()
	used = Window("RecipeAssistantUsed", 300, 200)
	Movable(used, "usedPos")
	used:HookScript("OnDragStop", function() used:Pin() end)
	-- held by its top: it grows down
	function used:Pin()
		local x, y = self:GetLeft(), self:GetTop()
		if not (x and y) then return end
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
		RA.db.usedPos = { "TOPLEFT", "BOTTOMLEFT", x, y }
	end
	local pos = RA.db.usedPos
	if type(pos) == "table" then used:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else used:SetPoint("TOPLEFT", UIParent, "CENTER", -150, 240) end
	tinsert(UISpecialFrames, "RecipeAssistantUsed")
	ScrollArea(used, USED_TOP, 12)
end

local FillUsed
-- again: only moved or folded, the numbers as they were
function FillUsed(again)
	local item, R = used.item, ns.Reagents
	if not again then used.gains = {} end
	local gains, parts = used.gains, {}
	used.titleText:SetText(R.ItemLabel(item))
	local n, y = 0, 0
	local function Line(at, band)
		n = n + 1
		local row = NextRow(n, at, band == "head" and ROW_H + 2 or ROW_H, band, used)
		row.head, row.out = band == "head", nil
		row:EnableMouseWheel(false)
		row:SetScript("OnMouseWheel", nil)
		return row
	end
	local function Next(band)
		local row = Line(y, band)
		y = y + row:GetHeight()
		return row
	end
	local function Head(name, words)
		local row = Next("head")
		Put(row, "name", name, Look.HEAD, unpack(Look.GOLD))
		for key, word in pairs(words) do Put(row, key, word, Look.HEAD, unpack(Look.GOLD)) end
		return row
	end
	local made, goes, have = {}, {}, R.Bags()
	local how = R.HowMade(item)
	if how then
		-- the profession and its level, a column each (user, 2026-12-28)
		local head = Head(RA.ProfessionName(how.prof), { skill = how.skill and RA.LevelText(how.prof, how.skill, L.USED_LEVEL .. " " .. how.skill) or "",
			count = L.USED_QTY, price = L.USED_PRICE,
			total = L.SCOL_TOTAL, trend = L.FCOL_TREND, have = L.SCOL_HAVE })
		made[1] = head
		for _, r in ipairs(how.reagents) do
			local row = Next()
			made[#made + 1] = row
			Put(row, "name", R.ItemLabel(r.item))
			Put(row, "count", r.count)
			PutCells(row, { price = Money(r.price), total = Money(r.price and r.price * r.count), trend = R.TrendText(R.AhTrend(r.item)),
				have = have[r.item] and tostring(have[r.item]) or "" })
			row:SetScript("OnEnter", function(self)
				RowTip(self)
				GameTooltip:SetItemByID(r.item)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", GameTooltip_Hide)
		end
	end
	local groups = R.UsedIn(item)
	if groups then
		if how then y = y + 8 end
		-- and all that Craft says of each (user, 2026-12-28)
		goes[1] = Head(L.USED_IN, { skill = L.USED_LEVEL, count = L.USED_QTY, cost = L.CCOL_COST, low = L.CCOL_LOW,
			median = L.CCOL_MEDIAN, nLow = L.CCOL_QTY, nMedian = L.CCOL_QTY, profit = L.CCOL_PROFIT, profitMedian = L.CCOL_PROFIT, trend = L.FCOL_TREND, have = L.SCOL_HAVE })
		for _, g in ipairs(groups) do
			local open = folds[g.prof]
			if open == nil then open = g.mine end
			local band = Next(true)
			goes[#goes + 1] = band
			Icon(band, RA.ProfessionIcon(g.prof), 4, 14)
			Put(band, "name", ("%s %s (%d)"):format(open and "-" or "+", RA.ProfessionName(g.prof), #g.recipes),
				Look.HEAD, 1, 1, 1)
			Put(band, "skill", R.Range(g), nil, 1, 1, 1)
			band:SetScript("OnClick", function()
				folds[g.prof] = not open
				FillUsed(true)
			end)
			for _, u in ipairs(open and g.recipes or {}) do
				gains[u.spell] = gains[u.spell] or R.CraftOf(u.spell, u.recipe.creates, have)
			end
			if open then
				-- no gain known: after the others, by the skill they need
				local at = {}
				for k, u in ipairs(g.recipes) do at[u] = k end
				table.sort(g.recipes, function(a, b)
					local x, z = gains[a.spell].profit or -math.huge, gains[b.spell].profit or -math.huge
					if x ~= z then return x > z end
					return at[a] < at[b]
				end)
			end
			local pt = NewPart("used" .. g.prof, open and #g.recipes or 0, y, USED_MOST)
			pt.owner = used
			parts[#parts + 1] = pt
			for k, u in ipairs(open and g.recipes or {}) do
				local r = { spell = u.spell, recipe = u.recipe, prof = g.prof, name = RA.SpellName(u.spell) or "?",
					status = RA.Status(u.recipe, g.prof) }
				local row = Line(RowY(pt, k))
				Shade(row, k % 2 == 0)
				AddRow(pt, row, k)
				goes[#goes + 1] = row
				Icon(row, RA.RecipeIcon(r), 22, 14)
				PutRecipe(row, r)
				Put(row, "count", u.count)
				PutCells(row, CraftCells(gains[u.spell]))
				row.recipe = r
				row:SetScript("OnEnter", RecipeTip)
				row:SetScript("OnLeave", GameTooltip_Hide)
				row:SetScript("OnClick", function(self) if IsShiftKeyDown() then LinkRecipe(self.recipe) end end)
			end
			y = Bottom(pt)
		end
	end
	if n == 0 then used:Hide() return end
	HideRowsFrom(used, n + 1)
	-- both tables as wide as the wider one, and never narrower than they were:
	-- a fold must not move the window's edge
	local MADE = { "name", "skill", "count", "price", "total", "trend", "have" }
	local GOES = { "name", "skill", "count", "cost", "low", "nLow", "profit", "median", "nMedian", "profitMedian", "trend", "have" }
	local w = math.max(200, used.wide or 0, math.ceil(TextW(used.titleText)) + 40)
	if made[1] then w = math.max(w, (Fit(made, MADE, nil, nil, "skill"))) end
	if goes[1] then w = math.max(w, (Fit(goes, GOES))) end
	used.wide = w
	if made[1] then Fit(made, MADE, w, nil, "skill") end
	if goes[1] then Fit(goes, GOES, w) end
	for _, row in ipairs(goes) do if row.out then row:Hide() end end
	PartBars(parts, used)
	-- as high as its rows; a scroll bar only when they don't fit
	local room = MAIN_H - USED_TOP - 12
	used.content:SetSize(w, y)
	used:SetSize(w + 2 * EDGE, USED_TOP + math.min(y, room) + 12)
end

function UI.ShowUsed(item)
	local R = ns.Reagents
	if not (R.HowMade(item) or R.IsUsed(item)) then return end
	if not used then UsedWindow() end
	if used.item ~= item then
		used.item, used.wide = item, nil
		for key in pairs(partOff) do if key:find("^used") then partOff[key] = nil end end
		used.scroll:SetVerticalScroll(0)
	end
	FillUsed()
	used:Show()
	used:Raise()
	-- the click that opened it brings its own window up too, maybe after this
	C_Timer.After(0, function() if used:IsShown() then used:Raise() end end)
end

-- ------------------------------------------------------------ profession tiles
-- Your professions as tiles above the table (user, 2026-12-13): the first
-- row your main ones (two at most), the second the three secondary ones.
-- Each: icon, name, your skill; how many recipes to learn now and later only
-- in its tooltip (user, 2026-12-28). A click shows only that profession in the
-- table and the list; a click on the chosen one shows all of them again.
local SECONDARY = { 185, 129, 356 }   -- Cooking, First Aid, Fishing
local IS_SECONDARY = RA.IS_SECONDARY
local TILE_H, TILE_GAP = 46, 6
local TILE_ICON = 30
local TILES_TOP = 90
local tiles = {}

-- recipes to learn now / later by profession, each recipe once
local function TileStats(all)
	local stats, seen = {}, {}
	for _, zone in ipairs(all) do
		for _, v in ipairs(zone.vendors) do
			for _, r in ipairs(v.recipes) do
				if not seen[r.spell] and r.status ~= "known" then
					seen[r.spell] = true
					local s = stats[r.prof] or { now = 0, later = 0 }
					stats[r.prof] = s
					if r.status == "now" then s.now = s.now + 1 else s.later = s.later + 1 end
				end
			end
		end
	end
	return stats
end

-- Can the tile be chosen: recipes to buy, or a rank to learn, in every view
-- (user, 2026-12-13: Herbalism and Fishing were grey in Zones, though
-- Journeyman and Expert are still to learn there)
local function TileLive(prof, stats)
	if not prof then return false end
	-- Farm: your gathering professions, with the tick all, for what their
	-- recipes ahead take; Craft: the others you have
	if ITEM_VIEW[View()] then
		return RA.Skills()[prof] ~= nil and ((GATHERING[prof] or false) == (View() == "farm")
			or View() == "farm" and RA.db.future or false)
	end
	local s = stats[prof]
	if s and s.now + s.later > 0 then return true end
	return RA.NextRank(prof) ~= nil
end

-- your main professions, by name, two at most
local function Primaries()
	local out = {}
	for id in pairs(RA.Skills()) do
		if not IS_SECONDARY[id] then out[#out + 1] = id end
	end
	table.sort(out, function(a, b) return RA.ProfessionName(a) < RA.ProfessionName(b) end)
	while #out > 2 do table.remove(out) end
	return out
end

local function TileTip(self)
	PopStart()
	local skill = self.prof and RA.Skills()[self.prof]
	PopRow(self.prof and RA.ProfessionName(self.prof) or L.PROF_NONE,
		self.prof and (skill and ("%d / %d"):format(skill.rank, skill.maxRank) or L.PROF_NONE),
		self.rank and self.rank.capped and ORANGE, true)
	if self.prof then
		local s = self.stats
		if s and s.now + s.later > 0 and not ITEM_VIEW[View()] then
			-- what the numbers count, said (user, 2026-12-13: "4 — of what?")
			PopLine()
			PopRow(L.TAB_RECIPES, nil, nil, true)
			if s.now > 0 then PopRow(L.TIP_NOW, tostring(s.now), GREEN) end
			if s.later > 0 then PopRow(L.TIP_LATER, tostring(s.later), RED) end
		end
		if self.rank then
			PopLine()
			RankPop(self.rank, self.prof)
		end
		if self.live and not (View() == "recipes" and RA.db.prof == self.prof) then
			PopLine()
			PopRow(View() == "zones" and RA.db.prof == self.prof and L.TILE_CLICK_ALL or L.TILE_CLICK)
		end
	end
	PopShow(self)
	pop.f:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -4)
end

local function Tile(i)
	local t = tiles[i]
	if t then return t end
	t = CreateFrame("Button", nil, main)
	t:SetHeight(TILE_H)
	local bg = t:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(unpack(Look.CARD))
	t.Edge = Look.Edge(t, 0, MID)
	local hl = t:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
	t.hl = hl
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(TILE_ICON, TILE_ICON)
	t.icon:SetPoint("LEFT", 5, 0)
	t.name = Look.Big(Font(t, "GameFontNormal"))
	t.name:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 7, 3)   -- a gap between the two (user, 2026-12-28)
	t.skill = Font(t, "GameFontHighlight", 0.75, 0.75, 0.75)
	t.skill:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 7, -3)
	t.name:SetPoint("RIGHT", -6, 0)
	t:SetScript("OnEnter", TileTip)
	t:SetScript("OnLeave", PopHide)
	t:SetScript("OnClick", function(self)
		if not (self.prof and self.live) then return end
		Unchoose()
		if View() == "recipes" then RA.db.prof = self.prof
		elseif ITEM_VIEW[View()] then RA.db.itemProf = (RA.db.itemProf ~= self.prof) and self.prof or nil
		else RA.db.prof = (RA.db.prof ~= self.prof) and self.prof or nil end
		UI.Refresh()
		if pop.owner == self then TileTip(self) end
	end)
	tiles[i] = t
	return t
end

-- All in one row, the main professions first (user, 2026-12-13: "not these
-- stretched sausages, all five in one row"), from edge to edge as the search
-- under them (user, 2026-12-28: no empty sides).
local TILE_SIDE = 10
local function FillTiles(stats)
	local skills = RA.Skills()
	local ids = {}
	for _, id in ipairs(Primaries()) do ids[#ids + 1] = id end
	if #ids == 0 then ids[1] = false end   -- no main profession: one empty tile
	for _, id in ipairs(SECONDARY) do ids[#ids + 1] = id end
	local function TW(fs)
		local v = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
		return tonumber(v) or 0
	end
	-- the texts first: the widest decides for all the tiles
	local titleW = 0
	for i, prof in ipairs(ids) do
		local t = Tile(i)
		t.prof = prof or nil
		local s = prof and stats[prof] or { now = 0, later = 0 }
		t.stats = s
		local skill = prof and skills[prof]
		local chosen = prof and Chosen() == prof
		t.icon:SetTexture(prof and RA.ProfessionIcon(prof) or nil)
		t.icon:SetShown(prof and true or false)
		t.name:SetText(prof and RA.ProfessionName(prof) or L.PROF_NONE)
		t.skill:SetText(skill and ("%d / %d"):format(skill.rank, skill.maxRank) or (prof and L.PROF_NONE or ""))
		local rank = prof and RA.NextRank(prof)
		t.rank = rank
		if rank and rank.capped then t.skill:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
		else t.skill:SetTextColor(0.75, 0.75, 0.75) end
		titleW = math.max(titleW, TW(t.name), TW(t.skill))
		-- no recipe to buy: a dim tile that takes no click (user, 2026-12-13:
		-- "an empty list makes no sense"); its tooltip still tells the rank
		local live = TileLive(prof, stats)
		t.live = live
		t.hl:SetShown(live)
		t:SetAlpha(live and 1 or 0.45)
		t.name:SetTextColor(unpack(chosen and Look.GOLD or Look.WHITE))
		-- the chosen one with a gold edge, its words readable (user,
		-- 2026-12-13: a gold fill made them unreadable)
		t.Edge(chosen and Look.GOLD or MID)
		t:Show()
	end
	local w = math.ceil(TILE_ICON + 7 + titleW) + 2 * TILE_SIDE
	local gaps = TILE_GAP * (#ids - 1)
	Need(#ids * w + gaps)
	-- not rounded: all the same, the last one ends where the tables do
	w = math.max(w, (innerW - gaps) / #ids)
	for i = 1, #ids do
		local t = tiles[i]
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", EDGE + (i - 1) * (w + TILE_GAP), -TILES_TOP)
		t:SetWidth(w)
		-- the icon with its two lines in the tile's middle (user, 2026-12-13:
		-- "centre the texts")
		local x = math.floor((w - TILE_ICON - 7 - math.max(TW(t.name), TW(t.skill))) / 2)
		t.icon:ClearAllPoints()
		t.icon:SetPoint("LEFT", x, 0)
	end
	for j = #ids + 1, #tiles do tiles[j]:Hide() end
end

-- The tables' width set to what they asked for (not narrower than the
-- window was made, nor wider than the screen leaves beside the list):
-- true when it changed.
local function Widen(need)
	local most = (UIParent and UIParent:GetWidth() or 1600) - ((list and list:GetWidth()) or LIST_W) - 120
	local w = math.floor(math.max(MAIN_W - 2 * EDGE, math.min(need, math.max(MAIN_W - 2 * EDGE, most))) + 0.5)
	if w == innerW then return false end
	innerW = w
	main:SetWidth(w + 2 * EDGE)
	main.headBand:SetWidth(w)
	main.rankBox:SetWidth(w)
	main.LayTabs()
	return true
end

-- The window as high as what it holds, up to MAIN_H, then it scrolls (user,
-- 2026-12-28: a third of it stood empty). Held by its top (Pin): only its lower
-- edge moves.
local function Tall()
	if not main.pinned then main:Pin() end
	if not main.pinned then return end
	local h = math.ceil(main.tableTop + main.content:GetHeight() + (main.empty:IsShown() and 40 or 0) + 12)
	main:SetHeight(math.min(MAIN_H, h))
end

-- The width is the widest of every profession's tables in the tab, so
-- it does not jump from tile to tile (user, 2026-12-13), nor from tab to tab:
-- the widest tab's for all four (user, 2026-12-28). Measuring fills the tables
-- only. The tab you look at alone, and once: again when your recipes or skills
-- change, not at each opening (user, 2026-12-28: all four tabs filled for every
-- profession at once, and the game stood still a moment). The other tabs' widths
-- are kept from the last time (RA.db.tabWide), measured only if never yet. While
-- you play the window only grows.
local RefreshOnce
local widestFor, wide = {}, 0
local wideGen = 0   -- one more when what the tables hold changes
local gen, statsFor, statsNow = 0, nil, nil   -- gen: one more at each change of the data
local function Measure(view)
	local key = wideGen .. "|" .. tostring(RA.db.all) .. "|" .. tostring(ITEM_VIEW[view] and RA.db.future)
	if widestFor[view] == key then return end
	widestFor[view] = key
	local keepView, keepProf, keepItem = RA.db.view, RA.db.prof, RA.db.itemProf
	RA.db.view = view
	measuring = true
	needW = 0
	if ITEM_VIEW[view] then
		RA.db.itemProf = nil   -- all of its professions
		pcall(RefreshOnce)
	else
		local profs = {}
		for _, id in ipairs(Primaries()) do profs[#profs + 1] = id end
		for _, id in ipairs(SECONDARY) do profs[#profs + 1] = id end
		for _, id in ipairs(profs) do
			RA.db.prof = id
			pcall(RefreshOnce)
		end
		if view == "zones" then RA.db.prof = nil pcall(RefreshOnce) end
	end
	RA.db.tabWide[view] = needW
	measuring = false
	RA.db.view, RA.db.prof, RA.db.itemProf = keepView, keepProf, keepItem
end

local perf   -- "/recipes perf": each refresh's time and memory, in the chat
function UI.Refresh()
	if not (main and main:IsShown()) then return end
	local t0, m0 = perf and debugprofilestop(), perf and collectgarbage("count")
	UI.RefreshNow()
	if perf then
		print(("|cffffd100Professions Assistant|r refresh %.1f ms, %.0f KB"):format(debugprofilestop() - t0,
			collectgarbage("count") - m0))
	end
end
function UI.TogglePerf() perf = not perf return perf end
function UI.RefreshNow()
	-- widths kept from when the rows were smaller: measured anew, once
	if RA.db.tabWideFont ~= 12 then RA.db.tabWide, RA.db.tabWideFont = nil, 12 end
	RA.db.tabWide = RA.db.tabWide or {}
	for view in pairs(VIEWS) do
		if not RA.db.tabWide[view] or view == View() then Measure(view) end
	end
	for _, w in pairs(RA.db.tabWide) do wide = math.max(wide, w) end
	-- the width first, so that the table is filled once
	Widen(wide)
	needW = 0
	RefreshOnce()
	-- grown: once more, everything laid out at the new width
	wide = math.max(wide, needW)
	if Widen(wide) then
		needW = 0
		RefreshOnce()
	end
	Tall()
end
function UI.Remeasure() wideGen = wideGen + 1 end

function RefreshOnce()
	if not (main and main:IsShown()) then return end
	local opts, none = Options()
	if measuring then opts.search = nil end   -- the width is that of all
	local view = View()
	for k, tab in pairs(main.tabs) do tab:SetOn(k == view) end
	UI.ListHead(view)
	main.headBand:SetShown(view == "zones")
	zoneOpen = RA.db.zonePart
	if zoneOpen == nil or opts.search and opts.search ~= "" then zoneOpen = "zones" end
	local boxH = view == "zones" and FillRankBox(RA.db.prof) or 0
	if view ~= "zones" then main.rankBox:Hide() end
	main.headBand:ClearAllPoints()
	main.headBand:SetPoint("TOPLEFT", EDGE, -TOP - boxH + 1)
	main.tableTop = view == "zones" and TOP + boxH + (zoneOpen == "zones" and 22 or 0)
		or TOP
	main.scroll:SetPoint("TOPLEFT", EDGE, -main.tableTop)
	-- the tiles count every profession's recipes, learned or not: counted
	-- again only when the data or the search changed, not on each move
	local statsKey = gen .. "|" .. (opts.search or "")
	if statsKey ~= statsFor then
		statsFor = statsKey
		statsNow = TileStats(RA.BuildZones({ all = true, hideKnown = true, search = opts.search }))
	end
	local stats = statsNow
	local s = RA.db.prof and stats[RA.db.prof]
	if not ITEM_VIEW[view] and RA.db.prof and not TileLive(RA.db.prof, stats) then RA.db.prof = nil end
	if ITEM_VIEW[view] and RA.db.itemProf and not TileLive(RA.db.itemProf, stats) then RA.db.itemProf = nil end
	-- the recipes view always shows one profession: the first with recipes
	if view == "recipes" and not RA.db.prof then
		local order = {}
		for _, id in ipairs(Primaries()) do order[#order + 1] = id end
		for _, id in ipairs(SECONDARY) do order[#order + 1] = id end
		for _, id in ipairs(order) do
			local st = stats[id]
			if st and st.now + st.later > 0 then RA.db.prof = id break end
		end
		if not RA.db.prof then
			for _, id in ipairs(order) do if TileLive(id, stats) then RA.db.prof = id break end end
		end
	end
	FillTiles(stats)
	main.future:SetShown(ITEM_VIEW[view] or false)
	main.colors:SetShown(view == "recipes")
	main.search:SetPoint("RIGHT", -EDGE - (ITEM_VIEW[view] and main.futureW or view == "recipes" and main.colorsW or 0), 0)
	if view == "farm" or view == "craft" then
		if list then list:Hide() end
		if view == "farm" then FillFarm() else FillCraft(gen) end
		return
	end
	local prof = RA.db.prof
	if view == "recipes" then
		zones = prof and RA.BuildZones({ all = opts.all or not RA.Skills()[prof], hideKnown = opts.hideKnown,
			search = opts.search, prof = prof }) or {}
		local counts = {}   -- how many of each colour, in all the parts
		recipes = UI.Pick(RA.RecipesFrom(zones), counts)
		local drops = UI.Pick(prof and RA.DropRecipes({ prof = prof, hideKnown = opts.hideKnown, search = opts.search }), counts)
		dropRecs = drops or {}
		local quests = UI.Pick(prof and RA.QuestRecipes({ prof = prof, hideKnown = opts.hideKnown, search = opts.search }), counts)
		if not measuring then main.colors:Set(counts) end
		FillRecipes(prof, drops, quests)
		if measuring then return end
		-- the one you clicked no longer listed: none
		local found
		for _, r in ipairs(chosenDrop and dropRecs or recipes) do
			if r.spell == chosenRecipe then found = true end
		end
		if not found then chosenRecipe, chosenDrop = nil, false end
		ChooseRecipe(chosenRecipe, chosenDrop)
		if ns.Pins then ns.Pins.Refresh() end
		return
	end
	if prof then
		local one = { all = opts.all or not RA.Skills()[prof], hideKnown = opts.hideKnown,
			search = opts.search, prof = prof }
		zones = RA.BuildZones(one)
	else
		zones = RA.BuildZones(opts)
	end
	SortZones()
	FillTable()
	if measuring then return end
	local found
	for _, z in ipairs(zones) do if z.map == selected then found = true break end end
	if not found then selected = nil end
	Select(selected)
	if ns.Pins then ns.Pins.Refresh() end
end

-- The list's column names: by zone (vendor, recipe / skill / where) or by
-- recipe (vendor / the zone's level / where).
function UI.ListHead(view)
	byRecipe = view == "recipes"
	ListWords(byRecipe and "vendor" or "zone")
end

-- ------------------------------------------------------------ options, from here and the Options page
local optionListeners = {}
function UI.OnOption(fn) optionListeners[#optionListeners + 1] = fn end

function UI.SetOption(key, value)
	RA.db[key] = value
	for _, fn in ipairs(optionListeners) do fn(key, value) end
	if key == "mapPins" then
		if ns.Pins then ns.Pins.Refresh() end
	elseif key ~= "hideMinimap" then
		UI.Refresh()
	end
end

function UI.ResetPosition()
	RA.db.pos = nil
	if main then
		main:ClearAllPoints()
		main:SetHeight(MAIN_H)
		main:SetPoint("CENTER", -LIST_W / 2, 40)
		main.pinned = nil
		UI.Refresh()
	end
end

-- Auction House Assistant's word on the median (AuctionHouseAssistant_ScanState).
function UI.ScanText()
	if not AuctionHouseAssistant_ScanState then return "" end
	local ok, what, value, all = pcall(AuctionHouseAssistant_ScanState)
	local text = ok and what and L.SCAN[what]
	if not text then return "" end
	if what == "closed" then return text end
	if what == "searching" then return text:format(value, all) end
	if what == "reading" then return text:format(math.floor((value or 0) * 100)) end
	if what == "kept" then return text:format(date("%d %b %H:%M", value)) end
	value = math.floor(value or 0)
	return text:format(("%d:%02d"):format(math.floor(value / 60), value % 60))
end

-- ------------------------------------------------------------ building
local function Build()
	main = Window("RecipeAssistantFrame", MAIN_W, MAIN_H, ICON)
	main.titleText:SetText(RA.TITLE)
	Movable(main)
	-- held by its top left corner: it grows down
	function main:Pin()
		local x, y = self:GetLeft(), self:GetTop()
		if not (x and y) then return end
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
		self.pinned = true
		return x, y
	end
	main:HookScript("OnDragStop", function(self)
		local x, y = self:Pin()
		if x then RA.db.pos = { "TOPLEFT", "BOTTOMLEFT", x, y } end
	end)
	local pos = RA.db.pos
	if type(pos) == "table" then main:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else main:SetPoint("CENTER", -LIST_W / 2, 40) end
	tinsert(UISpecialFrames, "RecipeAssistantFrame")

	-- the gear: the Options page
	-- the brown cogwheel, as Quest Assistant's (user, 2026-12-13: not the
	-- yellow one)
	local gear = CreateFrame("Button", nil, main)
	gear:SetSize(16, 16)
	gear:SetPoint("RIGHT", main.CloseButton, "LEFT", -4, 0)
	local gi = gear:CreateTexture(nil, "ARTWORK")
	gi:SetAllPoints(gear)
	if not (gi.SetAtlas and pcall(gi.SetAtlas, gi, "OptionsIcon-Brown", false)) then
		gi:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	end
	gi:SetAlpha(0.8)
	gear:SetScript("OnClick", function() if ns.Options then ns.Options.Open() end end)
	gear:SetScript("OnEnter", function(self)
		gi:SetAlpha(1)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(SETTINGS or "Settings", 1, 1, 1)
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function() gi:SetAlpha(0.8) GameTooltip:Hide() end)

	-- Farm and Craft: how old the median is, or how far the request for it is
	-- (user, 2026-12-28)
	local state = Font(main, "GameFontHighlight", unpack(Look.GREY))
	state:SetPoint("RIGHT", gear, "LEFT", -10, 0)
	main.state = state
	local shownFor = 1
	main:HookScript("OnUpdate", function(_, elapsed)
		shownFor = shownFor + elapsed
		if shownFor < 0.5 then return end
		shownFor = 0
		state:SetText(ITEM_VIEW[View()] and UI.ScanText() or "")
	end)

	-- no subtitle, no boxes here: the boxes are on the Options page, and
	-- they ran into the tabs (user, 2026-12-13)

	local ok, search = pcall(CreateFrame, "EditBox", nil, main, "SearchBoxTemplate")
	if not ok then search = CreateFrame("EditBox", nil, main, "InputBoxTemplate") end
	search:SetHeight(20)
	search:SetPoint("TOPLEFT", 15, -SEARCH_TOP)
	search:SetPoint("RIGHT", -EDGE, 0)
	-- a dark field in a thin frame in place of the game's
	for _, side in ipairs({ "Left", "Middle", "Right" }) do
		if type(search[side]) == "table" then search[side]:SetAlpha(0) end
	end
	for i, c in ipairs({ MID, Look.WELL }) do   -- the frame's colour, the dark over it
		local t = search:CreateTexture(nil, "BACKGROUND", nil, i - 9)
		t:SetPoint("TOPLEFT", i - 6, 1 - i)
		t:SetPoint("BOTTOMRIGHT", 1 - i, i - 1)
		t:SetColorTexture(c[1], c[2], c[3], 1)
	end
	search:SetAutoFocus(false)
	search:HookScript("OnTextChanged", function() UI.Refresh() end)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	main.search = search

	-- the zones table's heads, on their band: click to sort
	-- a second one for its right half (FillTable)
	local function HeadBand(parent)
		local band = CreateFrame("Frame", nil, parent)
		band:SetSize(MAIN_W - 2 * EDGE, 20)
		local bandBg = band:CreateTexture(nil, "BACKGROUND")
		bandBg:SetAllPoints()
		bandBg:SetColorTexture(unpack(HEAD_BG))
		band.head, band.heads = true, {}
		return band
	end
	local band = HeadBand(main)
	band:SetPoint("TOPLEFT", EDGE, -TOP + 1)
	band.second = HeadBand(band)
	band.second:Hide()
	main.headBand = band
	-- the ranks over the zones table (FillRankBox)
	local rankBox = CreateFrame("Frame", nil, main)
	rankBox:SetSize(MAIN_W - 2 * EDGE, 1)
	rankBox:SetPoint("TOPLEFT", EDGE, -TOP + 1)
	rankBox.content, rankBox.rows = rankBox, {}
	rankBox:Hide()
	main.rankBox = rankBox
	for _, on in ipairs({ band, band.second }) do
		for _, col in ipairs(COLUMNS) do
			local head = CreateFrame("Button", nil, on)
			head:SetHeight(20)
			local fs = Look.Big(Font(head, "GameFontNormal", unpack(Look.GOLD)))
			fs:SetPoint("LEFT", PAD, 0)
			fs:SetText(col.title)
			head.fs = fs
			on.heads[col.key] = head
			local hl = head:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(0.35, 0.75, 0.85, 0.10)
			head:SetScript("OnClick", function()
				local s = sortBy
				if s.key == col.key then s.desc = not s.desc
				else s.key, s.desc = col.key, (col.key ~= "zone" and col.key ~= "dist" and col.key ~= "level") end
				UI.Refresh()
			end)
			head:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(col.title, 1, 0.82, 0)
				if col.tip then GameTooltip:AddLine(col.tip, 1, 1, 1, true) end
				GameTooltip:AddLine(L.SORT_TIP, 0.5, 0.8, 1, true)
				GameTooltip:Show()
			end)
			head:SetScript("OnLeave", GameTooltip_Hide)
		end
	end

	-- the tabs: buttons as the tiles under them, the chosen one with a gold
	-- edge, from edge to edge as the tiles (user, 2026-12-28: no empty sides).
	-- In two pairs (user, 2026-12-20: easy to mix up): Recipes, Zones (which
	-- recipes, where to buy them) and Farm, Craft (what is worth gathering or
	-- making for gold). Each pair under its caption, with a line over the pair
	-- (user, 2026-12-28: beside the tabs nobody knew what the words were);
	-- small and grey, not to be taken for buttons.
	main.tabs = {}
	local TAB_H, GROUP_GAP, TAB_GAP = 24, 20, 4
	local GROUPS = {
		{ L.TABS_LEARN, { { "recipes", L.TAB_RECIPES }, { "zones", L.TAB_ZONES } } },
		{ L.TABS_EARN, { { "farm", L.TAB_FARM }, { "craft", L.TAB_CRAFT } } },
	}
	for _, g in ipairs(GROUPS) do
		g.cap = Font(main, "GameFontHighlightSmall", unpack(Look.GREY))
		g.cap:SetText(g[1])
		g.lines = {}
		for i = 1, 2 do
			local line = main:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(unpack(Look.DIM))
			line:SetHeight(1)
			g.lines[i] = line
		end
		for _, t in ipairs(g[2]) do
			local tab = CreateFrame("Button", nil, main)
			tab:SetHeight(TAB_H)
			local fs = Look.Big(Font(tab, "GameFontNormal"))
			fs:SetPoint("CENTER")
			Look.Font(fs)
			fs:SetText(t[2])
			local bg = tab:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(unpack(Look.BUTTON))
			local Edge = Look.Edge(tab, 0, MID)
			local hl = tab:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(0.35, 0.75, 0.85, 0.15)
			function tab.SetOn(_, on)
				fs:SetTextColor(unpack(on and Look.GOLD or Look.WHITE))
				bg:SetColorTexture(unpack(on and Look.PICKED or Look.BUTTON))
				Edge(on and Look.GOLD or MID)
			end
			tab:SetScript("OnClick", function()
				Unchoose()
				RA.db.view = t[1]
				UI.Refresh()
			end)
			main.tabs[t[1]] = tab
		end
	end
	-- laid out at the window's width, again when it changes (Widen)
	function main.LayTabs()
		local half = (innerW - GROUP_GAP) / 2   -- not rounded, as the tiles
		for gi, g in ipairs(GROUPS) do
			local left = EDGE + (gi - 1) * (half + GROUP_GAP)
			g.cap:ClearAllPoints()
			g.cap:SetPoint("CENTER", main, "TOPLEFT", left + math.floor(half / 2), -CAPS_Y)
			for _, line in ipairs(g.lines) do line:ClearAllPoints() end
			g.lines[1]:SetPoint("LEFT", main, "TOPLEFT", left, -CAPS_Y)
			g.lines[1]:SetPoint("RIGHT", g.cap, "LEFT", -8, 0)
			g.lines[2]:SetPoint("LEFT", g.cap, "RIGHT", 8, 0)
			g.lines[2]:SetPoint("RIGHT", main, "TOPLEFT", left + half, -CAPS_Y)
			local w = (half - TAB_GAP * (#g[2] - 1)) / #g[2]
			for ti, t in ipairs(g[2]) do
				local tab = main.tabs[t[1]]
				tab:ClearAllPoints()
				tab:SetPoint("TOPLEFT", left + (ti - 1) * (w + TAB_GAP), -TABS_TOP)
				tab:SetWidth(w)
			end
		end
	end
	main.LayTabs()

	-- right of the search, in Farm and Craft alone: the recipes not learned yet
	-- too (user, 2026-12-28: what they will bring)
	local TICK = 14
	local future = Look.Check(main, TICK)
	local word = Font(future, "GameFontNormal", unpack(Look.GOLD))
	word:SetPoint("LEFT", future, "RIGHT", 6, 0)
	word:SetText(L.FUTURE)
	local wordW = math.ceil(word:GetStringWidth())
	future:SetPoint("LEFT", search, "RIGHT", 14, 0)
	future:SetHitRectInsets(-4, -6 - wordW, -5, -5)
	future:SetChecked(RA.db.future)
	future:SetScript("OnClick", function(self)
		RA.db.future = self:GetChecked() and true or nil
		Unchoose()
		UI.Refresh()
	end)
	main.future = future
	main.futureW = 14 + TICK + 6 + wordW   -- what the search gives up for it
	UI.ColorButtons(search)   -- there too, in Recipes

	ScrollArea(main, TOP + 22, 12)
	main.pools = { zones = main.rows, recipes = {}, farm = {}, craft = {} }
	local empty = Font(main, "GameFontDisable")
	empty:SetPoint("TOP", 0, -TOP - 40)
	empty:SetText(L.NOTHING)
	empty:Hide()
	main.empty = empty

	list = Window("RecipeAssistantList", LIST_W, MAIN_H)
	list:SetPoint("TOPLEFT", main, "TOPRIGHT", 3, 0)
	list:SetFrameStrata("HIGH")
	list:EnableMouse(true)
	local lh = CreateFrame("Frame", nil, list)
	lh:SetSize(LIST_W - 2 * EDGE, LIST_HEAD)
	lh:SetPoint("TOPLEFT", EDGE, -LIST_TOP)
	local lhBg = lh:CreateTexture(nil, "BACKGROUND")
	lhBg:SetAllPoints()
	lhBg:SetColorTexture(unpack(HEAD_BG))
	lh.cells = {}
	list.headBand = lh
	ScrollArea(list, LIST_TOP + LIST_HEAD, 12)
	list.CloseButton:SetScript("OnClick", Unchoose)

	main:HookScript("OnShow", function()
		Unchoose()
		UI.Refresh()
	end)
	main:SetScript("OnHide", function()
		if list then list:Hide() end
		PopHide()
	end)

	-- the distances as they were when opened: nothing counted anew by itself;
	-- opened again, they are again (user, 2026-12-13)
end

function UI.Toggle()
	if ns.turnedOff then ns.Options.Open() return end -- turned off: where to turn it on
	if not main then Build() end
	if main:IsShown() then main:Hide() else main:Show() end
end

-- the data changed (skills, recipes, zone): again, a moment later
local pending, wider
RA.OnChange(function(event)
	-- an item's data come: the open window left as drawn; it is there when
	-- the window opens next (user, 2026-12-13: "show once, then hang still")
	if event == "GET_ITEM_INFO_RECEIVED" then return end
	-- another zone changes the distances, not the widths
	if event ~= "ZONE_CHANGED_NEW_AREA" then wider = true end
	if pending then return end
	pending = true
	C_Timer.After(0.3, function()
		pending = nil
		if wider then UI.Remeasure() end
		wider = nil
		gen = gen + 1
		UI.Refresh()
		if used and used:IsShown() then FillUsed() end
		if ns.Pins then ns.Pins.Refresh() end
	end)
end)

function UI.IsShown() return main and main:IsShown() or false end

-- The key binding (Bindings.xml) calls this.
function RecipeAssistant_Toggle() UI.Toggle() end

-- Auction House Assistant has new prices.
function RecipeAssistant_PricesChanged()
	UI.Remeasure()
	UI.Refresh()
	if ns.SaleAgain then ns.SaleAgain() end
end

-- "/recipes" or "/professions": the window; "/recipes options": the Options page.
SLASH_RECIPEASSISTANT1 = "/recipes"
SLASH_RECIPEASSISTANT2 = "/recipeassistant"
SLASH_RECIPEASSISTANT3 = "/professions"
SLASH_RECIPEASSISTANT4 = "/professionsassistant"
SlashCmdList.RECIPEASSISTANT = function(msg)
	msg = strtrim(msg or ""):lower()
	if (msg == "options" or msg == "config" or msg == "settings") and ns.Options then
		ns.Options.Open()
	elseif msg == "perf" then
		print("|cffffd100Professions Assistant|r perf " .. (UI.TogglePerf() and "on" or "off"))
	else
		UI.Toggle()
	end
end
