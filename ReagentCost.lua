-- Professions Assistant: prices in the profession window (user, 2026-12-26).
-- Right of the reagents a table, its borders back for a try (BORDERS), what
-- each adds to the cost of a craft: one's price and that of all it takes (how
-- many, the game says beside its name: user, 2026-12-26), and under them the
-- sum. Priced by Auctionator's To Craft rule, whose line it replaces. No price
-- known (To Craft counts it as nothing): grey dashes. Under the icon of what
-- is made: what a vendor pays for it, and the auction's prices, as the item's
-- tooltip has them, each with its profit; and when the auction house was last
-- scanned. In the list
-- of recipes, at the right of each: what one craft costs, the same sum, or
-- what it brings (the Filter menu's choice); by the skill they need (sorted
-- from SkillFilter.lua, each time the game has built its list). Under a
-- recipe's reagents and a line: where to get it.
local _, ns = ...
local RA, L = ns.RA, ns.L

local CALLER = "ProfessionsAssistant"
local DASH = "|cff808080-|r"
-- one size with our windows, the heads larger (user, 2026-12-28)
local ROW, HEAD = "GameFontHighlight", "GameFontNormal"   -- HEAD: made one by ns.Look.Big

local function Api() return Auctionator and Auctionator.API and Auctionator.API.v1 end

-- Down to the copper; its cell goes through LineCoins, for the coins to stand under
-- each other, and is measured by CellW.
local function Money(copper) return ns.Reagents.Coins(copper, true) end
local function LineCoins(cells, alone) ns.Reagents.LineCoins(cells, nil, alone) end
local function CellW(cell) return ns.Reagents.CellW(cell) end
-- For the two tables of the page: 0s in place of gaps, then coins under coins.
local function Full(cells) ns.Reagents.Zeros(cells) LineCoins(cells) end

-- What is left of a price when the cost is paid: a loss always with its minus.
local function Signed(value, plus)
	local loss = value <= -0.5
	return (loss and "-" or value >= 0.5 and plus or "") .. Money(math.abs(value))
end

-- To Craft's rule (Auctionator, CraftingInfo): what a vendor asks, if one is
-- known to sell it, unless the auction is cheaper; else the auction's price.
-- The profession window goes by the prices kept in snap: taken anew once each time
-- you come to the auction house (Visit), and then they stand (user, 2026-12-28: "in
-- to the auction, once, and stop"). One not known then is filled in when it is.
local snap = {}
local seen = snap   -- where One keeps them: also our window's (once), or nowhere (nil)
local function One(api, item)
	if seen and seen[item] then return seen[item] end
	local okV, vendor = pcall(api.GetVendorPriceByItemID, CALLER, item)
	local okA, auction = pcall(api.GetAuctionPriceByItemID, CALLER, item)
	vendor, auction = okV and vendor or nil, okA and auction or nil
	local price = vendor or auction
	if vendor and auction and vendor > auction then price = auction end
	if seen then seen[item] = price end
	return price
end

-- For a reagent's tooltip (Reagents.lua); nil: no price known, no Auctionator.
function RA.ReagentPrice(item)
	local api = Api()
	seen = nil   -- as it is now
	local price = api and One(api, item)
	seen = snap
	return price and price > 0 and price or nil
end

-- Of several items that will do, the cheapest one's price; nil: none known.
local function Cheapest(api, schematic)
	local best
	for _, reagent in ipairs(schematic.reagents) do
		local price = reagent.itemID and One(api, reagent.itemID)
		if price and price > 0 and (not best or price < best) then best = price end
	end
	return best
end

-- A slot that takes any of several items: the one put in it, else the cheapest.
local function SlotPrice(api, slot, schematic)
	local put = slot.GetReagent and slot:GetReagent()
	if put and put.itemID then return One(api, put.itemID) end
	return Cheapest(api, schematic)
end

-- A table of texts, made as they are needed and used again: cell(row, column).
local function Cells(form)
	local all = {}
	local function Cell(row, column, font, text)
		local key = row * 10 + column
		local cell = all[key]
		if not cell then
			cell = form:CreateFontString(nil, "ARTWORK", font)
			cell:SetWordWrap(false)
			if font == HEAD then ns.Look.Big(cell):SetTextColor(1, 0.80, 0.39) end
			all[key] = cell
		end
		cell:SetTextScale(1)
		cell:SetText(text)
		cell:ClearAllPoints()
		cell:Show()
		return cell
	end
	return Cell, function() for _, cell in pairs(all) do cell:Hide() end end
end

-- The game puts up to four reagents under each other, more into two columns,
-- the second where this table goes: all in one column then (Arrange).
local ROWS = 4
local RIGHT = 321              -- the table's right edge, from a reagent row's left one
local NAME, NAME_W = 46, 108   -- a reagent's name in its row: from, and how wide the game has it
local PAD = 5                  -- from a column's edge to its text
local OVER = 2.5               -- the game's reagent rows overlap by twice this
local BETWEEN = 2 * PAD        -- between the table's two columns: each cell PAD at both sides (user, 2026-12-28)
local PLACES = 3               -- where to get it: so many places,
local PLACE_H, UNDER = 20, 10  -- a row of them; over the line and under it
local GAP = 2 * UNDER          -- between the page's blocks, all of them (user, 2026-12-28)
local BAND_AT = 20 + OVER - PLACE_H  -- the reagents' table: its top under the top of the game's frame for them
local BUTTON_H = 22            -- Auctionator's Search button, with the space over it

-- Auctionator's To Craft line: gone when the table says the sum, else as
-- Auctionator wrote it. Its Search button, there with the auction house open,
-- goes under the table's foot. No profit anywhere here, so its Profit
-- line is out too (user, 2026-12-26).
local written        -- its lines, as it wrote them, without Profit
local function Read(frame)
	local text, profit = frame.Total:GetText(), AUCTIONATOR_L_PROFIT_COLON
	if type(text) ~= "string" or type(profit) ~= "string" then return text end
	local lines = {}
	for line in text:gmatch("[^\n]+") do
		if line:sub(1, #profit) ~= profit then lines[#lines + 1] = line end
	end
	return table.concat(lines, "\n")
end
local summed         -- the table shown has the sum
local many = 1       -- for how many things the page reckons (user, 2026-12-28): the field in Total
local madeBox        -- what it sells for: its frame (Made)
local box            -- the table's frame
-- What the game has under the reagents, an enchantment's item: its frame.
local function Extra(form)
	local extra = form.OptionalReagents
	return extra and extra:IsShown() and extra or nil
end
local function ToCraft(frame)
	local words = AUCTIONATOR_L_TO_CRAFT_COLON
	if type(written) == "string" then
		local out = summed and type(words) == "string" and written:sub(1, #words) == words
		-- what else it says stays where it was, a line lower
		local rest = written:match("\n.*")
		frame.Total:SetText(out and (rest and " " .. rest or "") or written)
	end
	if frame.SearchButton then
		frame.SearchButton:ClearAllPoints()
		if summed then   -- the table can be longer than the game's rows
			-- as far under it as over what comes next (user, 2026-12-28): what it sells
			-- for (Made), else the line over where it comes from; an enchantment's
			-- item has the game's own place, no room made there (Below)
			local room = BUTTON_H + (madeBox and madeBox:IsShown() and GAP or UNDER)
			local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
			local down = form and Extra(form) and 4 or (room - frame.SearchButton:GetHeight()) / 2
			frame.SearchButton:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -down)
		else
			frame.SearchButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 6)
		end
	end
end

local hooked
local function CraftFrame()
	local frame = AuctionatorCraftingInfoProfessionsFrame
	if not (frame and frame.Total and frame.UpdateTotal) then return end
	if not hooked then
		hooked = true
		written = Read(frame)
		hooksecurefunc(frame, "UpdateTotal", function()
			written = Read(frame)
			ToCraft(frame)
		end)
	end
	return frame
end

-- When Auctionator last scanned the whole auction house, as text; nil: never.
-- It keeps the time of each of its ways to scan.
local function LastScan()
	if snap.scan then return snap.scan end   -- of the prices that stand here
	local saved, last = Auctionator.SavedState, 0
	for _, way in ipairs({ "TimeOfLastBrowseScan", "TimeOfLastReplicateScan", "TimeOfLastGetAllScan" }) do
		local at = type(saved) == "table" and saved[way]
		if type(at) == "number" then last = math.max(last, at) end
	end
	snap.scan = last > 0 and date("%d %b %H:%M", last) or nil
	return snap.scan
end

-- What one craft takes, at the prices over it; those not known are left out.
local function Sum(api, form)
	local slots, sum = form.reagentSlots and form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic), nil
	for _, slot in ipairs(slots or {}) do
		local schematic = slot:GetReagentSlotSchematic()
		local need = schematic and schematic.quantityRequired or 0
		local one = need > 0 and SlotPrice(api, slot, schematic)
		if one then sum = (sum or 0) + one * need end
	end
	return sum
end
-- Whether all its reagents have a price: else the sum is too low to reckon with.
local function Known(api, form)
	local slots = form.reagentSlots and form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	for _, slot in ipairs(slots or {}) do
		local schematic = slot:GetReagentSlotSchematic()
		if schematic and (schematic.quantityRequired or 0) > 0 and not SlotPrice(api, slot, schematic) then return false end
	end
	return slots ~= nil and slots[1] ~= nil
end

-- All the reagents in one column, the table right of them (user, 2026-12-26:
-- "the Silver Bar below the fourth"), and all of the page over its Track
-- Recipe: more than four rows are made smaller, down to MANY while all the
-- places to get it are to fit, down to LEAST for one of them.
local MANY, LEAST = 0.8, 0.6
local ROOM = 318               -- from the first row to Track Recipe, as a rule
local size = 1                 -- the rows'
local lowest                   -- the first column's last row
local foot = 0                 -- how high the sum under them is
local free                     -- how high the places to get it can be, with their line
local sized = setmetatable({}, { __mode = "k" })
local function Arrange(form, slots)
	size, lowest, free, foot = 1, nil, nil, 0
	local info = form:GetRecipeInfo()
	local n = slots and #slots or 0
	if n == 0 or not info then return end
	local movable = Api() and not info.isRecraft and form.Reagents
		and not (form.salvageSlot and form.salvageSlot:IsShown())
	lowest = slots[movable and n or math.min(ROWS, n)]
	if Api() and lowest == slots[n] then foot = PLACE_H end
	local function Under()   -- what the game has under them
		if not form.OptionalReagents then return end
		form.OptionalReagents:ClearAllPoints()
		form.OptionalReagents:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", -1, OVER * size - foot - GAP + 5)   -- 5: to its letters
	end

	local track, from = form.TrackRecipeCheckbox, form.Reagents and form.Reagents:GetTop()
	local to = track and track:IsShown() and track:GetTop()
	local room = from and to and from - 20 - to or ROOM
	local extra, craft = Extra(form), AuctionatorCraftingInfoProfessionsFrame
	if madeBox and madeBox:IsShown() then room = room - GAP - madeBox:GetHeight() end
	room = room - foot - 2 * OVER - (extra and GAP - BAND_AT - OVER + extra:GetHeight() or -OVER)
	if not extra and craft and craft.SearchButton and craft:IsShown() and craft.SearchButton:IsShown() then room = room - BUTTON_H end
	local pitch = slots[1]:GetHeight() - 2 * OVER
	if not movable then
		free = room - math.min(ROWS, n) * pitch
		if foot > 0 then Under() end
		return
	end

	local list = not info.learned and RA.WhereFrom(info.recipeID, PLACES)   -- a known one's are not shown (Where)
	local places = list and list[1].zone and #list or 0
	local under = list and 2 * UNDER + PLACE_H or 0
	local function For(count) return (room - under - count * PLACE_H) / (n * pitch) end
	size = math.min(1, math.max(For(places), n > ROWS and MANY or 1))
	size = math.max(LEAST, math.min(size, For(math.min(places, 1))))
	free = room - n * pitch * size
	for i, slot in ipairs(slots) do
		if not sized[slot] then   -- the game uses it again: as it was
			sized[slot] = true
			hooksecurefunc(slot, "Init", function(self)
				self:SetScale(1)
				self.Name:SetWidth(NAME_W)
			end)
		end
		slot:SetScale(size)
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", form.Reagents, "TOPLEFT", 1 / size, -(20 + OVER * (1 - size)) / size - (i - 1) * pitch)
	end
	Under()
end

-- Behind the page's tables, barely darker than it (user, 2026-12-26).
local SHADE = 0.05
local function Shade(frame)
	local shade = frame:CreateTexture(nil, "BACKGROUND")
	shade:SetColorTexture(0, 0, 0, SHADE)
	return shade
end
local function Rule(frame)   -- a thin line across
	local line = frame:CreateTexture(nil, "BORDER")
	line:SetColorTexture(0.12, 0.22, 0.25)
	PixelUtil.SetHeight(line, 1, 1)
	return line
end

-- The tables' borders: too much once, back for a try (user, 2026-12-26);
-- false: without them again. Lines made as they are needed, used again.
local BORDERS = true
local function Borders(frame)
	local lines, used, grid = {}, 0, {}
	local function Line()
		used = used + 1
		local line = lines[used]
		if not line then
			line = Rule(frame)
			lines[used] = line
		end
		line:ClearAllPoints()
		line:Show()
		return line
	end
	function grid.Clear()
		for _, line in ipairs(lines) do line:Hide() end
		used = 0
	end
	function grid.Across(to, point, x1, x2, y)
		if not BORDERS then return end
		local line = Line()
		PixelUtil.SetHeight(line, 1, 1)
		line:SetPoint("LEFT", to, point, x1, y)
		line:SetPoint("RIGHT", to, point, x2, y)
	end
	function grid.Down(x, top, bottom)
		if not BORDERS then return end
		local line = Line()
		PixelUtil.SetWidth(line, 1, 1)
		line:SetPoint("TOP", frame, "TOPLEFT", x, top)
		line:SetPoint("BOTTOM", frame, "BOTTOMLEFT", x, bottom)
	end
	return grid
end

-- What the game says of an item, kept: it forgets items again while it loads others,
-- and prices came and went (user, 2026-12-28). What a vendor pays also from one
-- session to the next, till the game's next version. key: a link or an item's number.
local infos = {}
local function Info(key)
	if infos[key] then return infos[key] end
	local info = { C_Item.GetItemInfo(key) }
	if not info[1] then return end
	infos[key] = info
	return info
end
local function Sells(item)   -- 0: no vendor takes it; nil: not known yet
	local build = select(4, GetBuildInfo())
	if type(RA.db.sells) ~= "table" or RA.db.sells.build ~= build then RA.db.sells = { build = build } end
	local info = not RA.db.sells[item] and Info(item)
	if info and type(info[11]) == "number" then RA.db.sells[item] = info[11] end
	return RA.db.sells[item]
end

-- What is made: the vendor's price; the auction's lowest, then the median.
-- With Auction House Assistant the two are of your last look in its Sell,
-- each less 1 copper, as in its tooltips; without it, or never looked at
-- there, the lowest of Auctionator's scan.
local function Prices(api, link)
	local info, id = Info(link), tonumber(link:match("item:(%d+)"))
	local U = Auctionator.Utilities
	local vendor = info and info[11] or not info and id and Sells(id)
	if not (type(vendor) == "number" and vendor > 0) then vendor = nil end
	-- bound when picked up, as the runed rods: never on the auction house. Said
	-- as the last value (user, 2026-12-28: a dash there looked like a price missing)
	if info and U and U.IsBound and U.IsBound(info) then return vendor, nil, nil, nil, nil, true end
	local key = "of" .. link
	local kept = snap[key] or {}
	if kept.low and (kept.median or not AuctionHouseAssistant_Price) then
		return vendor, kept.low, kept.median, kept.nLow, kept.nMedian
	end
	local ours, ok, median, low, _, nLow, nMedian = AuctionHouseAssistant_Price ~= nil, nil, nil, nil, nil, nil, nil
	if ours then ok, median, low, _, nLow, nMedian = pcall(AuctionHouseAssistant_Price, nil, link) end
	if not ok then median, low, nLow, nMedian = nil, nil, nil, nil end
	if not low then
		local okA, scanned = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
		if okA and type(scanned) == "number" and scanned > 0 then
			low = ours and math.max(1, scanned - 1) or scanned
		end
	end
	if kept.low then low, nLow = kept.low, kept.nLow end
	if kept.median then median, nMedian = kept.median, kept.nMedian end
	snap[key] = { low = low, median = median, nLow = nLow, nMedian = nMedian }
	return vendor, low, median, nLow, nMedian   -- how many are on sale at each
end

local function Word(key, english)
	local apply = Auctionator.Locales and Auctionator.Locales.Apply
	return apply and apply(key) or english
end

-- The page as near its frame at the left as it is at the right (user, 2026-12-28): the
-- game leaves 28 there. The made item's ring in line with the tables, what hangs on
-- the item's picture that much further left. The game puts them back with each recipe.
local GAME_LEFT, RING = 28, 6   -- where the game has the picture; its ring over its edge
local nearer = 0                -- the tables this much to the left (Widen)
local function Left(form)
	local icon = form.OutputIcon
	if nearer == 0 or not icon then return end
	local p, r, rp, x, y = icon:GetPoint(1)
	-- not "is 28": the game gives back 28 and a hair (2026-12-28: the page stayed, its
	-- table ran out at the right)
	if p == "TOPLEFT" and x > GAME_LEFT - 1 then icon:SetPoint(p, r, rp, x - nearer + RING, y) end
	for _, f in ipairs({ form.Description, form.Cooldown }) do   -- the one that comes first
		p, r, rp, x, y = f:GetPoint(1)
		if p and r == icon and x > -RING then f:SetPoint(p, r, rp, x - RING, y) end
	end
end

-- The recipe's description and, hanging under it, the rest: as far under the icon
-- as the page's tables are from each other.
-- bottom: the icon's, or of the words beside it; nil: back where the game has it.
local descAt   -- the game's place for it, and how far down ours was
local function Description(form, bottom)
	local d = form.Description
	if not (d and d.GetPoint) then return end
	local p, r, rp, x, y = d:GetPoint(1)
	if not p then return end
	x, y = x or 0, y or 0
	-- not where we left it: the game has placed it anew
	if not (descAt and descAt.r == r and math.abs(y - descAt.ours) < 0.01) then
		descAt = { p = p, r = r, rp = rp, x = x, y = y, ours = y }
	end
	local at = descAt
	local function Put(down)
		at.ours = at.y - down
		d:ClearAllPoints()
		d:SetPoint(at.p, at.r, at.rp, at.x, at.ours)
	end
	if at.ours ~= at.y then Put(0) end
	local top = d:GetTop()
	if not (top and bottom) then return end
	local words = (d:GetText() or "") ~= ""
	local button = form.RecipeSourceButton and form.RecipeSourceButton:IsShown() and form.RecipeSourceButton
		or form.FirstCraftBonus and form.FirstCraftBonus:IsShown() and form.FirstCraftBonus
	local reagents = form.Reagents and form.Reagents:IsShown() and form.Reagents
	-- without a text it is one line of nothing: what comes under it counts
	if not words then
		local at = button and button:GetTop()
		if at then top = at - 2   -- its letters
		elseif reagents and reagents:GetTop() then top = reagents:GetTop() - BAND_AT end
	end
	Put(top - bottom + GAP)
	-- the reagents as far from the words or the button
	if reagents and (words or button) and select(2, reagents:GetPoint(1)) == d then
		local low, from = button and button:GetBottom(), d:GetBottom()
		reagents:ClearAllPoints()
		reagents:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, (low and from and low + 2 - from or 0) - GAP + BAND_AT)
	end
end
local function CooldownShown(form)
	local c = form.Cooldown
	return c and c:IsShown() and (c:GetText() or "") ~= "" and c or nil
end

-- What selling it brings, under the reagents (user, 2026-12-28): to a vendor, on
-- the auction; all that one craft makes. The two columns are the reagents' own
-- (Table): the price, then what is left of it when their Total is paid, the
-- auction house's 5% taken (user, 2026-12-28: the price before the profit).
local AH_CUT = 0.95
local Takes          -- below
-- The item a recipe makes; nil: none, an enchantment. Nothing to sell then: no
-- price of it, no profit, no dashes for them either (user, 2026-12-28).
local function Makes(recipeID)
	local item = (Takes(recipeID) or {}).item
	if not item or item == 0 then
		local recipe = RA.RecipeDetails(recipeID)
		item = recipe and recipe.creates
	end
	return item ~= 0 and item or nil
end
-- How many crafts make that many: some recipes make several at once.
local function Crafts(form)
	local info = many > 1 and form:GetRecipeInfo()
	local slots = info and Takes(info.recipeID)
	return math.max(1, math.ceil(many / math.max(1, slots and slots.made or 1)))
end
-- How wide a column's prices are, without the head. No gaps in them for the coins to
-- stand under each other: 0s (Full; user, 2026-12-29: "I didn't ask to stretch it").
local function Block(cells)
	local wide = 0
	for _, cell in ipairs(cells) do wide = math.max(wide, CellW(cell)) end
	return wide
end
-- The widest in a column, its head or its prices, in the column's middle, the rest
-- from the widest's left (user, 2026-12-28): that far in from where the column begins.
local function Middle(column, widest) return math.max(0, math.floor((column - widest) / 2)) end
local madeCell, hideMade, madeLines
local madeRows
local iconDown       -- how far under the icon its ring or the words beside it reach
-- one, all: how wide the two columns are
local function PlaceMade(one, all)
	local mid = RIGHT - PAD - all - BETWEEN / 2
	local left = RIGHT - 2 * PAD - one - BETWEEN - all
	local second = left + PAD + Middle(one, madeBox.wide[1])   -- where the two begin
	local third = RIGHT - PAD - all + Middle(all, madeBox.wide[2])
	madeLines.Clear()
	for r, row in ipairs(madeRows) do
		local y = -(r - 0.5) * PLACE_H
		row[1]:SetPoint("LEFT", madeBox, "TOPLEFT", PAD, y)
		if r == 1 then   -- the heads at their block's left (user, 2026-12-28)
			row[2]:SetPoint("LEFT", madeBox, "TOPLEFT", second, y)
			row[3]:SetPoint("LEFT", madeBox, "TOPLEFT", third, y)
		else
			row[2]:SetPoint("RIGHT", madeBox, "TOPLEFT", second + madeBox.block[1], y)
			row[3]:SetPoint("RIGHT", madeBox, "TOPLEFT", third + madeBox.block[2], y)
		end
		-- which price
		if row.at then row.at:SetPoint("LEFT", madeBox, "TOPLEFT", PAD + row[1]:GetStringWidth() + 6, y) end
	end
	for r = 0, #madeRows do madeLines.Across(madeBox, "TOPLEFT", 0, RIGHT, -r * PLACE_H) end
	for _, x in ipairs({ 0, left, mid, RIGHT }) do madeLines.Down(x, 0, 0) end
end
local function Made(form)
	if not madeCell then
		madeBox = CreateFrame("Frame", nil, form)
		ns.madeBox = madeBox
		madeCell, hideMade = Cells(madeBox)
		madeLines = Borders(madeBox)
		Shade(madeBox):SetAllPoints()
		local band = madeBox:CreateTexture(nil, "BACKGROUND", nil, 1)
		band:SetColorTexture(0.060, 0.125, 0.160, 1)
		band:SetPoint("TOPLEFT")
		band:SetPoint("TOPRIGHT")
		band:SetHeight(PLACE_H)
	end
	hideMade()
	madeLines.Clear()
	madeBox:Hide()
	iconDown = nil
	pcall(Left, form)
	pcall(Description, form)
	local api = Api()
	if not (api and form.transaction and form:GetRecipeInfo() and form.OutputText:IsShown()) then return end
	local recipe = form.transaction:GetRecipeID()
	local made = C_TradeSkillUI.GetRecipeOutputItemData(recipe,
		form.transaction:CreateCraftingReagentInfoTbl(), form.transaction:GetAllocationItemGUID())
	local vendor, low, median, nLow, nMedian, bound
	if made and made.hyperlink then
		vendor, low, median, nLow, nMedian, bound = Prices(api, made.hyperlink)
		-- its median, looked for before all others while the auction house is open
		local id = tonumber(made.hyperlink:match("item:(%d+)"))
		if id and AuctionHouseAssistant_Search then
			AuctionHouseAssistant_Search({ id }, function() return form:IsVisible() end, true)
		end
	end
	local cost = Known(api, form) and Sum(api, form) or nil
	local slots = Takes(recipe)
	local crafts = Crafts(form)
	local count = (slots and slots.made or 1) * crafts
	cost = cost and cost * crafts

	madeRows = { { madeCell(1, 1, HEAD, L.SALE), madeCell(1, 2, HEAD, L.FCOL_PRICE), madeCell(1, 3, HEAD, L.CCOL_PROFIT) } }
	local function Row(name, price, part, note)
		local r = #madeRows + 1
		local left = price and cost and price * count * part - cost
		local profit = madeCell(r, 3, ROW, left and Signed(left, "+") or DASH)
		if not left then profit:SetTextColor(1, 1, 1)
		elseif left < 0 then profit:SetTextColor(1, 0.4, 0.4)
		else profit:SetTextColor(0.25, 1, 0.25) end
		madeRows[r] = { madeCell(r, 1, ROW, name .. (count ~= 1 and (" x%g"):format(count) or "")),
			madeCell(r, 2, ROW, price and Money(price * count) or DASH), profit,
			at = note and madeCell(r, 4, "GameFontDisableSmall", note) }
	end
	if vendor then Row(Word("VENDOR", "Vendor"), vendor, 1) end
	local auction = Word("AUCTION", "Auction")
	local function At(word, n) return n and word .. " \195\151" .. n or word end
	if low then Row(auction, low, AH_CUT, At(L.LOWEST, nLow))
	elseif LastScan() and Makes(recipe) and not bound then Row(auction, nil, AH_CUT) end
	-- none known yet: a dash, the row stays, as in Craft (user, 2026-12-28);
	-- Auctionator alone has no median
	if median or low and AuctionHouseAssistant_Price then Row(auction, median, AH_CUT, At(L.MEDIAN, nMedian)) end
	local wide = { 0, 0 }
	madeBox.block = {}
	for c = 1, 2 do
		local cells = {}
		for r = 2, #madeRows do cells[r - 1] = madeRows[r][c + 1] end
		Full(cells)
		madeBox.block[c] = Block(cells)
		for _, row in ipairs(madeRows) do wide[c] = math.max(wide[c], CellW(row[c + 1])) end
	end
	madeBox.wide = wide
	if #madeRows > 1 then
		madeBox:SetSize(RIGHT, #madeRows * PLACE_H)
		madeBox:Show()
		PlaceMade(wide[1], wide[2])   -- the reagents' table moves the two (Table)
	else
		hideMade()
	end

	-- under the icon, or under what the recipe requires (an anvil) or its
	-- cooldown, where that reaches lower
	local icon, down = form.OutputIcon, 4   -- its ring, over its edge
	local bottom = icon:GetBottom()
	for _, text in ipairs({ form.RequiredTools:IsShown() and form.RequiredTools or form.OutputText, CooldownShown(form) or nil }) do
		local low = text:GetBottom()
		if low and bottom then down = math.max(down, bottom - low) end
	end
	iconDown = down
	if bottom then pcall(Description, form, bottom - down) end
end

-- What the next table goes under, and how far (without UNDER, half the gap).
local function Below(form)
	-- under the first column's last reagent, the end of the price table, or what
	-- the game has under them, and under Auctionator's button or line where one
	-- is there
	local extra = Extra(form)
	-- an enchantment's item slot hangs below the frame it is in (user,
	-- 2026-12-27: "Select Item to Enchant" under the table): the lowest of
	-- what shows in it
	if extra then
		local bottom = extra:GetBottom()
		for _, c in ipairs({ extra:GetChildren() }) do
			local b = c:IsVisible() and c:GetBottom()
			if b and bottom and b < bottom then extra, bottom = c, b end
		end
	end
	local last = extra or lowest
	local top = -UNDER + (last and not extra and OVER * size - foot or 0)
	local d = form.Description
	if not last then   -- no reagents: under the recipe's words, or what it brings
		last = d and (d:GetText() or "") ~= "" and d
		if not last then
			top = top - (iconDown or 65)
			last = form.OutputIcon
		end
	end
	local craft = AuctionatorCraftingInfoProfessionsFrame
	if craft and craft.SearchButton and craft:IsShown() and (not summed or craft.SearchButton:IsShown() and not extra) then top = top - BUTTON_H end
	return last, top, last == form.OutputIcon and nearer > 0 and -RING or 0   -- in line with the picture's ring
end
-- where the prices go, the reagents' table being there
local function UnderReagents(form)
	if not (madeBox and madeBox:IsShown()) then return end
	local last, top, x = Below(form)
	madeBox:ClearAllPoints()
	madeBox:SetPoint("TOPLEFT", last, "BOTTOMLEFT", x, top - UNDER)
end

local costCell, hideCosts, costLines
local function Box(form)
	box = CreateFrame("Frame", nil, form)
	box:Hide()
	costCell, hideCosts = Cells(box)
	costLines = Borders(box)
	Shade(box):SetAllPoints()
	for _, side in ipairs({ "TOP", "BOTTOM" }) do   -- the head, the total
		local band = box:CreateTexture(nil, "BACKGROUND", nil, 1)
		band:SetColorTexture(0.060, 0.125, 0.160, 1)
		band:SetPoint(side .. "LEFT")
		band:SetPoint(side .. "RIGHT")
		band:SetHeight(PLACE_H)
	end
end

-- The game's words beside a reagent, "3/2 Bolt of Silk Cloth": what it takes for as
-- many as the field says, grey when you have too few. One craft: as the game has them.
local counted = setmetatable({}, { __mode = "k" })
local Room       -- below
local times = 1   -- the crafts the table was made for
local function Count(slot)
	local text, schematic = slot.nameText, slot:GetReagentSlotSchematic()
	if not (text and schematic and slot.Name:IsShown()) then return end
	local color, need = slot:GetNameColor(), schematic.quantityRequired or 0
	if times > 1 and need > 0 and schematic.reagentType == Enum.CraftingReagentType.Basic then
		local have, takes, name = text:match("^(.-)/%s*(%d+)(%s.+)$")
		if tonumber(takes) == need then
			text = have .. "/" .. need * times .. name
			if (tonumber(have) or math.huge) < need * times then color = DISABLED_REAGENT_COLOR or GRAY_FONT_COLOR end
		end
	end
	slot.Name:SetText(color:WrapTextInColorCode(text))
end
local function Counts(form, slots)
	local crafts = Crafts(form)
	local ours = crafts > 1 or times > 1   -- else nothing of ours there
	times = crafts
	for _, slot in ipairs(slots) do
		if not counted[slot] then   -- the game writes them again when your bags change
			counted[slot] = true
			hooksecurefunc(slot, "Update", function(self)
				if times > 1 then Count(self) end
				Room(self)
			end)
		end
		if ours then Count(slot) end
	end
end

-- What the reagents you lack are made of, if you can make them (user, 2026-12-28: how
-- much cloth for the bolts): at the right of the name its icon, how many you have and
-- how many that takes. A click: that recipe, for as many as you lack.
local PARTS, PART_H, PART_ICON = 2, 17, 14   -- so many of them, the rest under the mouse
local hints = {}     -- a slot's button
local wanted         -- the recipe a click opened, and how many of it
local WAIT = 3       -- seconds the game may take to open it
local MOST = 999     -- the field takes no more
local function InHand(item)
	if ItemUtil and ItemUtil.GetCraftingReagentCount then return ItemUtil.GetCraftingReagentCount(item) or 0 end
	return C_Item.GetItemCount(item, true) or 0
end
local function HintTip(b)
	local e, parts, api = b.need, {}, Api()
	for i, r in ipairs(e.parts) do
		local need, one = e.crafts * r.count, api and One(api, r.item)
		if one and one <= 0 then one = nil end
		parts[i] = { name = ns.Reagents.ItemLabel(r.item), each = r.count, need = need, have = InHand(r.item),
			price = one and Money(one) or DASH, total = one and Money(one * need) or DASH }
	end
	ns.PartsCard(b, ns.Reagents.ItemLabel(e.item), math.min(MOST, e.lacks), parts, api and LastScan()):SetPoint("BOTTOM", b, "TOP", 0, 4)
end
local function HintButton(slot)
	local b = CreateFrame("Button", nil, box)
	b.lines = {}
	for i = 1, PARTS do
		local text = b:CreateFontString(nil, "ARTWORK", ROW)
		text:SetWordWrap(false)
		b.lines[i] = { text = text, icon = b:CreateTexture(nil, "ARTWORK") }
		b.lines[i].icon:SetSize(PART_ICON, PART_ICON)
	end
	ns.Look.Hover(b, 0.15)
	b:SetScript("OnEnter", HintTip)
	b:SetScript("OnLeave", ns.CardHide)
	b:SetScript("OnClick", function(self)
		local e = self.need
		wanted = { recipe = e.spell, many = math.min(MOST, e.lacks), crafts = e.crafts, till = GetTime() + WAIT }
		C_TradeSkillUI.OpenRecipe(e.spell)
	end)
	hints[slot] = b
	return b
end
-- What a slot takes, and how many of it you lack; nil: not known.
local function Short(slot)
	local schematic = slot:GetReagentSlotSchematic()
	local put = slot.GetReagent and slot:GetReagent()
	local item = put and put.itemID or schematic and schematic.reagents and schematic.reagents[1] and schematic.reagents[1].itemID
	local have = tonumber((slot.nameText or ""):match("^(%d+)/"))
	return item, have and schematic and math.max(0, (schematic.quantityRequired or 0) * times - have)
end
-- Auctionator's Search for the reagents, each with as many as you lack (user,
-- 2026-12-28: it was given all that the recipe takes, also what is in your bags);
-- that number then stands in its buying window. One you have enough of: no number.
-- true: looked for.
local function SearchLacks(form)
	local api = Api()
	local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	if not (api and api.MultiSearchAdvanced and slots and slots[1]) then return end
	local terms = {}
	local made = Makes(form:GetRecipeInfo().recipeID)
	if made then   -- the thing itself too, as Auctionator does; not one bound when picked up
		local info = Info(made)
		if info and info[14] ~= 1 then terms[1] = { searchString = info[1], isExact = true } end
	end
	for _, slot in ipairs(slots) do
		local item, lacks = Short(slot)
		local name = item and (Info(item) or {})[1]
		if not (name and lacks) then return end   -- not all known: Auctionator's own way
		terms[#terms + 1] = { searchString = name, isExact = true, quantity = lacks > 0 and lacks or nil }
	end
	return (pcall(api.MultiSearchAdvanced, AUCTIONATOR_L_REAGENT_SEARCH or CALLER, terms))
end
-- What a slot lacks that you can make; nil: nothing.
local function Lacks(slot)
	local item, lacks = Short(slot)
	if not lacks or lacks <= 0 then return end
	local how = item and ns.Reagents.HowMade(item)
	if not (how and how.reagents[1] and RA.Known(how.spell)) then return end
	local slots = Takes(how.spell)
	return { item = item, lacks = lacks, spell = how.spell, parts = how.reagents,
		crafts = math.ceil(lacks / math.max(1, slots and slots.made or 1)) }
end
-- Puts it there; gives how much of the name's room it takes.
local function Hint(slot, left)
	local e = Lacks(slot)
	local b = hints[slot] or e and HintButton(slot)
	if not e then
		if b then b:Hide() end
		return 0
	end
	b.need = e
	local n, wide = math.min(PARTS, #e.parts), 0
	for i, line in ipairs(b.lines) do
		local r = e.parts[i]
		line.icon:SetShown(r ~= nil)
		line.text:SetShown(r ~= nil)
		if r then
			local have, need = InHand(r.item), e.crafts * r.count
			line.icon:SetTexture(C_Item.GetItemIconByID(r.item))
			line.text:SetText(have .. "/" .. need)
			local grey = have < need and 0.5 or 1
			line.text:SetTextColor(grey, grey, grey)
			wide = math.max(wide, line.text:GetStringWidth())
		end
	end
	for i, line in ipairs(b.lines) do
		local y = ((n + 1) / 2 - i) * PART_H
		line.text:ClearAllPoints()
		line.text:SetPoint("RIGHT", b, "RIGHT", 0, y)
		line.icon:ClearAllPoints()
		line.icon:SetPoint("RIGHT", b, "RIGHT", -wide - 4, y)
	end
	wide = wide + 4 + PART_ICON
	b:SetSize(wide, n * PART_H)
	b:ClearAllPoints()
	b:SetPoint("RIGHT", slot, "LEFT", left - PAD, 0)
	b:SetFrameLevel(slot:GetFrameLevel() + 5)
	b:Show()
	return wide + PAD
end
local lefts = {}   -- the table's slots: how wide the column of their names is
function Room(slot)
	local left = lefts[slot]
	if not left then return end
	slot.Name:SetWidth(math.min(NAME_W, (left - Hint(slot, left)) / size - NAME - (BORDERS and 3 or 0)))
end

-- The field between Total and the sum: for how many; 1 with each recipe.
local field
local FIELD_W = 44   -- at least
local function ManyField(form, Changed)
	field = CreateFrame("EditBox", nil, form)   -- not the table's: hidden for a moment it would lose the cursor
	field:SetSize(FIELD_W, PLACE_H - 4)
	field:SetAutoFocus(false)
	field:SetNumeric(true)
	field:SetMaxLetters(3)
	field:SetFontObject("GameFontHighlight")
	field:SetJustifyH("CENTER")
	local well = field:CreateTexture(nil, "BACKGROUND")
	well:SetAllPoints()
	ns.Look.Paint(well, ns.Look.WELL)
	ns.Look.Edge(field, 0, ns.Look.BRONZE)
	field:SetNumber(many)
	local function Take(n)
		n = math.max(1, math.min(999, n))
		if n == many then return end
		many = n
		Changed()
	end
	field:SetScript("OnTextChanged", function(self, typed) if typed then Take(self:GetNumber()) end end)
	local function Leave(self) self:ClearFocus() end
	field:SetScript("OnEnterPressed", Leave)
	field:SetScript("OnEscapePressed", Leave)
	field:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	field:SetScript("OnEditFocusLost", function(self)
		self:HighlightText(0, 0)
		self:SetNumber(many)
	end)
	field:EnableMouseWheel(true)
	field:SetScript("OnMouseWheel", function(self, by)
		Take(many + by)
		self:SetNumber(many)
	end)
	field:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L.FOR_MANY, 1, 0.82, 0)
		GameTooltip:AddLine(L.FOR_MANY_YES, 1, 1, 1)
		GameTooltip:Show()
	end)
	field:SetScript("OnLeave", GameTooltip_Hide)
	field:Hide()
end
local function Anew()
	many = 1
	if field then
		field:ClearFocus()
		field:SetNumber(1)
	end
end

local function Table(form)
	if not box then Box(form) end
	box:Hide()
	wipe(lefts)
	for _, b in pairs(hints) do b:Hide() end
	local label = form.Reagents and form.Reagents.Label
	if label then label:SetAlpha(1) end
	local api = Api()
	if not (api and form.reagentSlots and form:GetRecipeInfo()) then return end
	local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic)
	if not slots or #slots == 0 or lowest ~= slots[#slots] then return end
	local OVER = OVER * size

	hideCosts()
	costLines.Clear()
	local first, last = slots[1], slots[#slots]
	local rows, known, crafts = {}, nil, Crafts(form)
	Counts(form, slots)
	for i, slot in ipairs(slots) do
		local schematic = slot:GetReagentSlotSchematic()
		local need = schematic and schematic.quantityRequired or 0
		if need > 0 then
			local one = SlotPrice(api, slot, schematic)
			known = known or one
			rows[#rows + 1] = {
				costCell(i, 1, ROW, one and Money(one) or DASH),
				costCell(i, 2, ROW, one and Money(one * need * crafts) or DASH),
				to = slot, point = "LEFT", y = 0,
			}
		end
	end
	if #rows == 0 then
		foot = 0
		return
	end
	local sum = Sum(api, form)
	-- the game's word for them, on the band as the other tables' names
	local word = label and (label:GetText() or ""):gsub("%s*:%s*$", "") or ""
	costCell(98, 1, HEAD, word):SetPoint("LEFT", first, "TOPLEFT", PAD, PLACE_H / 2 - OVER)
	-- the price of one, and of all it takes (user, 2026-12-28)
	local heads = { costCell(98, 2, HEAD, L.PER_UNIT), costCell(98, 3, HEAD, L.ALL_UNITS) }   -- not "Total": that is the sum's row

	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", first, "TOPLEFT", 0, PLACE_H - OVER)
	box:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", RIGHT, OVER - PLACE_H)
	-- over its right end: when the auction house was last scanned (user, 2026-12-28)
	local scan = LastScan()
	if scan then costCell(97, 1, "GameFontDisableSmall", L.LAST_SCAN:format(scan))
		:SetPoint("RIGHT", box, "TOPLEFT", RIGHT - PAD, PLACE_H / 2) end
	-- the sum under them (user, 2026-12-28: "the total back down")
	costCell(99, 1, HEAD, L.SCOL_TOTAL):SetPoint("LEFT", box, "BOTTOMLEFT", PAD, PLACE_H / 2)
	local all = costCell(99, 2, ROW, known and sum and Money(sum * crafts) or DASH)

	-- each column as wide as its prices, side by side at the table's right; words
	-- at the table's left. Never made smaller, so that the words are the same with
	-- every recipe (user, 2026-12-26): it grows to the left instead, and names it
	-- would run into get narrower. The same two columns as the prices over it.
	local over = madeBox and madeBox:IsShown() and madeBox.wide
	local block = {}
	for c = 1, 2 do
		local cells = { c == 2 and all or nil }
		for _, row in ipairs(rows) do cells[#cells + 1] = row[c] end
		Full(cells)
		block[c] = Block(cells)
	end
	local wide = { math.max(over and over[1] or 0, field and FIELD_W or 0), math.max(over and over[2] or 0, CellW(all)) }
	for c = 1, 2 do
		wide[c] = math.max(wide[c], CellW(heads[c]))
		for _, row in ipairs(rows) do wide[c] = math.max(wide[c], CellW(row[c])) end
	end
	local left = RIGHT - 2 * PAD - wide[1] - BETWEEN - wide[2]
	-- half of the table for them, as wide as each other (user, 2026-12-29: they were
	-- squeezed beside all that empty room; a name may go on in a second line). Only the
	-- sale's words, of one line, keep what they need.
	local names = math.floor(RIGHT / 2)
	for _, row in ipairs(over and madeRows or {}) do
		names = math.max(names, math.ceil(2 * PAD + CellW(row[1]) + (row.at and 6 + CellW(row.at) or 0)))
	end
	if names < left then
		local both = RIGHT - 2 * PAD - BETWEEN - names
		wide[1] = math.max(wide[1], math.min(math.floor(both / 2), both - wide[2]))
		wide[2], left = both - wide[1], names
	end
	if over then PlaceMade(wide[1], wide[2]) end
	local at = { left + PAD, RIGHT - PAD - wide[2] }   -- where the two begin
	for c = 1, 2 do
		local widest = math.max(CellW(heads[c]), block[c], c == 1 and field and FIELD_W or 0)
		at[c] = at[c] + Middle(wide[c], widest)
		if c == 1 and field then field:SetWidth(widest) end   -- as wide as what is over it (user, 2026-12-28)
		heads[c]:SetPoint("LEFT", first, "TOPLEFT", at[c], PLACE_H / 2 - OVER)
		for _, row in ipairs(rows) do row[c]:SetPoint("RIGHT", row.to, row.point, at[c] + block[c], row.y) end
	end
	all:SetPoint("RIGHT", box, "BOTTOMLEFT", at[2] + block[2], PLACE_H / 2)
	for _, slot in ipairs(slots) do
		lefts[slot] = left
		Room(slot)
	end

	if field then field:SetPoint("LEFT", box, "BOTTOMLEFT", at[1], PLACE_H / 2) end

	costLines.Across(box, "TOPLEFT", 0, RIGHT, 0)
	for _, slot in ipairs(slots) do costLines.Across(slot, "TOPLEFT", 0, RIGHT, -OVER) end
	costLines.Across(last, "BOTTOMLEFT", 0, RIGHT, OVER)
	costLines.Across(box, "BOTTOMLEFT", 0, RIGHT, 0)
	costLines.Down(0, 0, 0)
	costLines.Down(left, 0, PLACE_H)
	costLines.Down(RIGHT - PAD - wide[2] - BETWEEN / 2, 0, 0)
	costLines.Down(RIGHT, 0, 0)
	if label then label:SetAlpha(0) end
	box:Show()
	summed = sum ~= nil
end

local costsAt   -- where the reagents were then
local costsFor  -- and how large the prices' table
local function MadeKey()
	if not (madeBox and madeBox:IsShown()) then return "" end
	return ("%.1f %.1f %.1f"):format(madeBox:GetHeight(), madeBox.wide[1], madeBox.wide[2])
end
local function ReagentsAt(form) return form.Reagents and form.Reagents:GetTop() or 0 end
local function Costs(form)
	summed = false
	costsAt = ReagentsAt(form)
	Arrange(form, form.reagentSlots and form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic))
	Table(form)
	if field then
		field:SetFrameLevel(box:GetFrameLevel() + 2)
		field:SetShown(box:IsShown())
	end
	local frame = CraftFrame()
	if frame then ToCraft(frame) end
	UnderReagents(form)
	costsFor = MadeKey()
end

-- Where a recipe still to learn comes from, a known one's not (user,
-- 2026-12-28: "they are known already"): under the reagents a line, then a table as the
-- one for prices, the nearest three. A click on one: a waypoint there. With no
-- place to name (it comes with the profession), only a line of text.
local SMALLEST = 0.8   -- of the texts' size; what is wider still is cut short
local where, whereCell, hideWhere, whereLines
-- A recipe to buy on the auction house (user, 2026-12-27: "a small button to
-- buy the recipe on the auction"): its item looked for there, with
-- Auctionator's search when it is in, else the auction house's own. With the
-- auction house closed, looked for when it opens. The buying is yours.
local AH_W = 18
local pendingAH
local function SearchAH(name)
	local A = Api()
	if A and A.MultiSearchExact and pcall(A.MultiSearchExact, CALLER, { name }) then return true end
	local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
	if bar and bar.SearchBox then
		bar.SearchBox:SetText(name)
		if bar.StartSearch then pcall(bar.StartSearch, bar) end
		return true
	end
end
local function LookOnAH(itemID)
	if not (itemID and Item and Item.CreateFromItemID) then return end
	local item = Item:CreateFromItemID(itemID)
	item:ContinueOnItemLoad(function()
		local name = item:GetItemName()
		if not name then return end
		if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
			SearchAH(name)
		else
			pendingAH = name
			print("|cffffd100Professions Assistant:|r " .. L.AH_LATER:format(name))
		end
	end)
end
do
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("AUCTION_HOUSE_SHOW")
	ev:SetScript("OnEvent", function()
		if not pendingAH then return end
		local name = pendingAH
		pendingAH = nil
		-- a moment for the auction house (and Auctionator's tabs) to be set up
		C_Timer.After(0.5, function() SearchAH(name) end)
	end)
end

local function WhereBox(form)
	where = CreateFrame("Frame", nil, form)
	whereCell, hideWhere = Cells(where)
	whereLines = Borders(where)
	where.rows = {}
	where.shade = Shade(where)
	where.shade:SetPoint("TOPLEFT", 0, -UNDER)
	where.shade:SetPoint("BOTTOMRIGHT")
	-- the head: a dark band, a thin line under it, as all our tables
	where.band = where:CreateTexture(nil, "BACKGROUND", nil, 1)
	where.band:SetColorTexture(0.060, 0.125, 0.160)
	where.band:SetPoint("TOPLEFT", 0, -UNDER)
	where.band:SetPoint("TOPRIGHT", 0, -UNDER)
	where.band:SetHeight(PLACE_H)
	where.under = where:CreateTexture(nil, "ARTWORK")
	where.under:SetColorTexture(0.12, 0.22, 0.25)
	where.under:SetPoint("LEFT", where, "TOPLEFT", 0, -UNDER - PLACE_H)
	where.under:SetPoint("RIGHT", where, "TOPRIGHT", 0, -UNDER - PLACE_H)
	PixelUtil.SetHeight(where.under, 1, 1)
	local line = Rule(where)   -- between the reagents and this
	line:SetPoint("TOPLEFT")
	line:SetPoint("TOPRIGHT")
	local ah = CreateFrame("Button", nil, where)
	ah:SetSize(AH_W - 4, AH_W - 4)
	ah:SetFrameLevel(where:GetFrameLevel() + 5)
	ah:SetNormalTexture("Interface\\Minimap\\Tracking\\Auctioneer")
	ah:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	ah:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L.AH_BUY, 1, 0.82, 0)
		GameTooltip:AddLine(L.AH_BUY_HOW, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	ah:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ah:SetScript("OnClick", function(self) LookOnAH(self.item) end)
	ah:Hide()
	where.ah = ah
	where.line = line
	for i = 1, PLACES do
		local row = CreateFrame("Button", nil, where)
		row:SetHeight(PLACE_H)
		local light = row:CreateTexture(nil, "HIGHLIGHT")
		light:SetAllPoints()
		light:SetColorTexture(0.35, 0.75, 0.85, 0.15)
		row:SetScript("OnEnter", function(self)
			local p = self.place
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(p.name, 1, 0.82, 0)
			if p.zone then GameTooltip:AddLine(p.zone, 1, 1, 1) end
			if p.x then GameTooltip:AddLine(L.VENDOR_CLICK, 0.5, 0.8, 1) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:SetScript("OnClick", function(self)
			local p = self.place
			-- in a dungeon: the way in, and the mark says so
			if p.x then RA.Waypoint(p.map, p.x, p.y, p.entrance and L.ENTRANCE_TO:format(p.name, p.zone or "?") or p.name) end
		end)
		where.rows[i] = row
	end
end

-- What it asks: a vendor's or trainer's price, a drop's chance.
local function Asks(place, recipe)
	if place.kind == "drop" then return place.rate and ns.Reagents.Percent(place.rate) or DASH end
	if place.kind ~= "vendor" and place.kind ~= "trainer" then return DASH end
	local copper, _, favor, goods = RA.Price(recipe, place.seller)
	if favor then return "|cff99ccff" .. L.COST_FAVOR_SHORT:format(favor) .. "|r" end
	if goods then return RA.GoodsText(goods) .. (copper and " + " .. ns.UI.Money(copper) or "") end
	return copper and copper > 0 and ns.UI.Money(copper) or DASH
end

-- The columns as wide as their texts at this scale, each with 2 to spare, and
-- all of them together. A font comes in whole sizes, so a text scaled down is
-- not always as much narrower: measured at its scale (user, 2026-12-26: "Comes
-- with the professi..."). plain: how wide each is at 1.
local function Widths(cells, scale, plain)
	local wide, all = {}, 0
	for r, row in ipairs(cells) do
		for c, cell in ipairs(row) do
			cell:SetTextScale(scale)
			local w = plain and plain[r][c] * scale * 1.05 or CellW(cell)
			wide[c] = math.max(wide[c] or 0, math.ceil(w) + 2)
		end
	end
	for _, w in ipairs(wide) do all = all + w end
	return wide, all
end

local function Where(form)
	if where then where:Hide() end
	local info = form:GetRecipeInfo()
	local recipe = info and not ProfessionsUtil.IsCraftingMinimized()
		and Professions.InLocalCraftingMode() and (RA.RecipeDetails(info.recipeID) or {})
	if not recipe or info.learned then return end
	local list = {}
	for i, place in ipairs(RA.WhereFrom(info.recipeID, PLACES)) do   -- as many as there is room for
		if i > 1 and free and 2 * UNDER + (1 + i) * PLACE_H > free then break end
		list[i] = place
	end
	-- seven reagents or more: not over Track Recipe (0.5: free is made to fit one)
	if free and list[1] and list[1].zone and 2 * UNDER + 2 * PLACE_H > free + 0.5 then return end
	if not where then WhereBox(form) end
	hideWhere()
	whereLines.Clear()
	-- a recipe still to learn that comes as an item: the button to look for
	-- it, at the right of the table's head
	local buy = recipe.teach or nil
	where.ah.item = buy
	where.ah:SetShown(buy ~= nil)
	where.ah:ClearAllPoints()
	where.ah:SetPoint("RIGHT", where, "TOPRIGHT", -3, -UNDER - PLACE_H / 2)

	-- the first column's name says who they are, when they all are the same
	local kinds, same, drops, placed = L.FROM_KINDS, true, true, false
	for _, place in ipairs(list) do
		placed = placed or place.zone ~= nil or place.x ~= nil
		same = same and place.kind == list[1].kind
		drops = drops and place.kind == "drop"
	end
	local texts = { { same and list[1].name and kinds[list[1].kind] or L.RCOL_FROM, drops and L.RCOL_CHANCE or L.RCOL_COST,
		L.COL_ZONE } }   -- no coordinates, no distance (user, 2026-12-26)
	for i, place in ipairs(list) do
		local kind = kinds[place.kind] or place.kind
		texts[i + 1] = { not place.name and kind or same and place.name or kind .. ": " .. place.name, Asks(place, recipe),
			place.zone or DASH }
	end
	if not placed then   -- all in one text, no table
		local words = {}
		for i, place in ipairs(list) do
			words[i] = (kinds[place.kind] or place.kind) .. (place.name and ": " .. place.name or "")
		end
		texts = {}
		local cell = whereCell(1, 1, ROW, table.concat(words, ", "))
		cell:SetJustifyH("LEFT")
		cell:SetWidth(RIGHT - (buy and AH_W or 0))
		cell:SetPoint("LEFT", where, "TOPLEFT", 0, -UNDER - PLACE_H / 2)
	end
	-- a column with nothing in it is left out (user, 2026-12-26); the names stay
	local cols, zone = {}, nil
	for c = 1, 3 do
		local filled = c == 1
		for r = 2, #texts do filled = filled or texts[r][c] ~= DASH end
		if filled then
			cols[#cols + 1] = c
			if c == 3 then zone = #cols end
		end
	end
	for r, row in ipairs(texts) do
		local kept = {}
		for i, c in ipairs(cols) do kept[i] = row[c] end
		texts[r] = kept
	end
	local cells, plain = {}, {}
	for r, row in ipairs(texts) do
		cells[r], plain[r] = {}, {}
		for c = 1, #cols do
			local cell = whereCell(r, c, r == 1 and HEAD or ROW, row[c])
			cell:SetWidth(0)
			cell:SetJustifyH("LEFT")
			cells[r][c] = cell
		end
	end
	-- what it costs: the coins under each other, all from the left as the head (user, 2026-12-28)
	for i, c in ipairs(cols) do
		if c == 2 and not drops then
			local costs = {}
			for r = 2, #texts do costs[r - 1] = cells[r][i] end
			LineCoins(costs)
		end
	end
	for r, row in ipairs(cells) do
		for c, cell in ipairs(row) do plain[r][c] = CellW(cell) end
	end
	-- where the client doesn't count the scale in a text's width, we do
	local first = cells[1] and cells[1][1]
	if first then
		first:SetTextScale(0.5)
		if first:GetStringWidth() < plain[1][1] * 0.8 then plain = nil end
	end
	local costs   -- the prices' column
	for i, c in ipairs(cols) do if c == 2 and not drops then costs = i end end
	local room, scale = RIGHT - 2 * #cols * PAD - (buy and AH_W or 0), 1
	local wide, all = Widths(cells, scale, plain)
	while all > room and scale > SMALLEST do
		scale = math.max(SMALLEST, scale - 0.02)
		wide, all = Widths(cells, scale, plain)
	end
	-- too wide even so: names and zones give way, each by its part of the two
	local over = math.max(0, all - room)
	if over > 0 then
		local names = wide[1] + (zone and wide[zone] or 0)
		wide[1] = wide[1] - over * wide[1] / names
		if zone then wide[zone] = wide[zone] - over * wide[zone] / names end
	end
	local more = math.max(0, room - all) / #cols

	local last, top, x = Below(form)
	if madeBox and madeBox:IsShown() then last, top, x = madeBox, -UNDER, 0 end
	where:ClearAllPoints()
	where:SetPoint("TOPLEFT", last, "BOTTOMLEFT", x, top)
	where:SetSize(RIGHT, UNDER + math.max(1, #texts) * PLACE_H)
	where.shade:SetShown(placed)
	where.band:SetShown(placed)
	where.under:SetShown(placed)
	where.line:SetShown(not (BORDERS and placed))   -- the table's own upper border instead
	for i, row in ipairs(where.rows) do
		row.place = list[i]
		row:SetShown(placed and list[i] ~= nil and list[i].name ~= nil)
		row:SetPoint("TOPLEFT", 0, -UNDER - i * PLACE_H)
		row:SetPoint("TOPRIGHT", 0, -UNDER - i * PLACE_H)
	end
	where:Show()
	if not placed then return end
	for r = 0, #texts do whereLines.Across(where, "TOPLEFT", 0, RIGHT, -UNDER - r * PLACE_H) end
	whereLines.Down(0, -UNDER, 0)
	local prices = {}
	for r = 2, costs and #texts or 0 do prices[r - 1] = cells[r][costs] end
	local room = ns.Reagents.SumRoom(prices)
	local x = 0
	for c = 1, #cols do
		for r = 1, #texts do
			local cell, w = cells[r][c], wide[c] + more
			local sum = c == costs and room[cell]
			cell:SetJustifyH(sum and "RIGHT" or "LEFT")
			cell:SetWidth(sum and math.min(w, sum + 1) or w)
			cell:SetPoint("LEFT", where, "TOPLEFT", x + PAD, -UNDER - (r - 0.5) * PLACE_H)
		end
		x = x + wide[c] + more + 2 * PAD
		whereLines.Down(c < #cols and x or RIGHT, -UNDER, 0)
	end
end

-- What a recipe not opened takes: its reagents' slots, kept; nil: not known.
-- With what it makes: item, and how many.
local taken = {}
function Takes(recipe)
	local slots = taken[recipe]
	if slots then return slots end
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipe, false)
	if not (ok and type(schematic) == "table") then return end
	slots = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		if slot.reagentType == Enum.CraftingReagentType.Basic and (slot.quantityRequired or 0) > 0 then
			slots[#slots + 1] = slot
		end
	end
	local least = schematic.quantityMin or 1
	slots.item, slots.made = schematic.outputItemID, (least + (schematic.quantityMax or least)) / 2
	if slots[1] then taken[recipe] = slots end   -- none: maybe not there yet, asked again
	return slots
end

-- What one craft of it costs; nil: it takes nothing, or (second value) a
-- reagent has no price, and the sum would be too low.
local function CraftCost(api, info)
	if info.isRecraft then return end
	local best = Professions.GetHighestLearnedRecipe(info) or info   -- the one the list names
	local sum
	for _, slot in ipairs(Takes(best.recipeID) or {}) do
		local one = Cheapest(api, slot)
		if not one then return nil, true end
		sum = (sum or 0) + one * slot.quantityRequired
	end
	return sum
end

-- The same for a recipe by its spell, not learned ones too, for our window's
-- lists (UI.lua). A price is asked for once in a frame: they are hundreds. With
-- unknown: what the rest costs, and { { reagent, how many } } that have no price.
local once, at
function RA.CraftCost(spell)
	local api = Api()
	local slots = api and Takes(spell)
	if not slots then return end
	if at ~= GetTime() then once, at = {}, GetTime() end
	local keep, sum, without = seen, nil, nil
	seen = once
	for _, slot in ipairs(slots) do
		local one = Cheapest(api, slot)
		if one then
			sum = (sum or 0) + one * slot.quantityRequired
		else
			without = without or {}
			local first = slot.reagents[1]
			if first and first.itemID then without[#without + 1] = { first.itemID, slot.quantityRequired } end
		end
	end
	seen = keep
	sum = sum and math.floor(sum + 0.5)
	if without then return nil, true, sum, without end
	return sum
end

-- What the list says at a recipe's right (user, 2026-12-26: "how much to craft,
-- how much you earn at the vendor, how much at the auction"), chosen in the
-- Filter menu (SkillFilter.lua): its cost; or what is left of it when all it
-- makes is sold, at the prices under its name, the auction house's 5% taken.
-- nil: nothing to say, or (second value) a price is not known, or nobody buys
-- it. Third: the cost.
-- Items the game doesn't know yet: asked for, three times at most.
local asked, tries, waiting = {}, {}, 0
local Loaded         -- the list anew when all of them are there
local function Ask(item)
	if asked[item] or (tries[item] or 0) >= 3 or not (Item and Item.CreateFromItemID) then return end
	asked[item], tries[item], waiting = true, (tries[item] or 0) + 1, waiting + 1
	Item:CreateFromItemID(item):ContinueOnItemLoad(function()
		asked[item], waiting = nil, waiting - 1
		Sells(item)   -- at once: it may be forgotten a moment later
		Info(item)
		if Loaded then Loaded() end
	end)
end
-- What all that one craft makes sells for: to a vendor, or on the auction, its
-- 5% taken; nil: nobody buys it, or not known.
local function Sale(api, info, what)
	local best = Professions.GetHighestLearnedRecipe(info) or info
	local slots, item = Takes(best.recipeID), Makes(best.recipeID)
	if not (slots and item) then return end   -- none: an enchantment
	if what == "vendor" then
		local one = Sells(item)
		if not one then Ask(item) end
		return one and one > 0 and one * slots.made or nil
	end
	local link = (Info(item) or {})[2]
	if not link then return Ask(item) end
	local _, auction, _, _, _, bound = Prices(api, link)
	return auction and auction * AH_CUT * slots.made or nil, bound
end
local function Value(api, info)
	local cost, unknown = CraftCost(api, info)
	local what = RA.db.listPrice
	if not cost or what ~= "vendor" and what ~= "auction" then return cost, unknown, cost end
	local sale = Sale(api, info, what)
	if not sale then return nil, true, cost end
	return sale - cost, nil, cost
end

-- A recipe for the list's Recommended (SkillFilter.lua). value: what the list
-- says at its right, by the menu's choice, the same as under its heading (user,
-- 2026-12-28); by: its place, the cheapest or most profitable first, those
-- without a value last. No chance of a skill-up in it: a guess (user,
-- 2026-12-28). For its tooltip: cost, sale and where (what), and the recipe's
-- own price of one still to be learned (lesson). nil: a price is not known, the
-- recipe's own too.
function ns.NetCost(info, recipe)
	local api = Api()
	if not api then return end
	local value, _, cost = Value(api, info)
	local lesson
	if cost and recipe then
		local facts = recipe.source or {}
		local vendor, trainer
		for _, from in ipairs(facts) do
			vendor, trainer = vendor or from == "vendor", trainer or from == "trainer"
		end
		if trainer then lesson = recipe.cost
		elseif vendor then lesson = (RA.Price(recipe)) end
		local auction = recipe.teach and One(api, recipe.teach)
		if auction and auction > 0 and (not lesson or auction < lesson) then lesson = auction end
	end
	if not cost or recipe and not lesson then return end
	local what = RA.db.listPrice == "auction" and "auction" or "vendor"
	local dear = RA.db.listPrice == "vendor" or RA.db.listPrice == "auction"
	local sale, bound = Sale(api, info, what)
	return { value = value, by = not value and 1e12 + cost or dear and -value or value,
		cost = cost, sale = sale, what = what, lesson = lesson,
		sells = not (bound and what == "auction")
			and Makes((Professions.GetHighestLearnedRecipe(info) or info).recipeID) ~= nil }
end

-- The same as the table of the item tooltips, in the words our tables have
-- (user, 2026-12-28). The recipe's own price in the last column, not in the total.
local function NetTable(e)
	local Coins = ns.Reagents.Coins
	local auction = e.what == "auction"
	local heads = { { "craft", L.CCOL_COST } }
	if e.sells then
		heads[2] = { "vendor", auction and Word("AUCTION", "Auction") or L.FROM_KINDS.vendor }
		heads[3] = { "total", L.CCOL_PROFIT }
	end
	if e.lesson then heads[#heads + 1] = { "recipe", L.RCOL_RECIPE } end
	-- a loss with its minus, as in the list (user, 2026-12-28)
	local left, total = e.sale and e.sale - e.cost, DASH
	if left then total = left < 0 and "|cffff6666-" .. Coins(-left) .. "|r" or "|cff40ff40" .. Coins(left) .. "|r" end
	return { heads = heads, rows = { { craft = Coins(e.cost),
		vendor = e.sale and Coins(auction and e.sale / AH_CUT or e.sale) or DASH,
		total = total, recipe = e.lesson and Coins(e.lesson) } } }
end

-- How wide the list's prices are, all of them, so that their column is the same
-- under every heading; nil: no prices. Measured by the longest, its digits all
-- wide ones.
local priceWide, measure, Paint
local loss, gain   -- the greatest of the values, while the list is sorted
local function Wide()
	if RA.db.hidePrices or not (measure and (loss or gain)) then return end
	local wide = 0
	for sign, value in pairs({ ["-"] = loss, [""] = gain }) do
		local digits = ("%.0f"):format(math.floor(math.abs(value) + 0.5)):gsub("%d", "8")
		measure:SetText(sign .. Money(tonumber(digits)))
		LineCoins({ measure }, true)
		wide = math.max(wide, CellW(measure))
	end
	return math.ceil(wide)
end

-- The list's tree (user, 2026-12-26): the recipes under a heading by the skill
-- they need, the hardest first (user, 2026-12-27); of the same the cheapest craft,
-- or the one that brings the most, as the list says;
-- the headings by the cheapest craft under each. Unknown skills and costs
-- last. What the game keeps apart stays apart and in its order: favourites,
-- spacing rows. The recipes to be learned (SkillFilter.lua) go among the known
-- ones. Returns whether anything moved.
-- A click on a word over the list (user, 2026-12-28) sorts the recipes under
-- each heading by that column, again the other way: RA.db.listSort.
local function SortNode(api, node)
	local by, back = "level", false
	local chosen = RA.db.listSort
	if chosen and (api or chosen.key ~= "price") then by, back = chosen.key, chosen.back end
	local children, key, part, moved = node:GetNodes(), {}, 0, false
	local least, last = math.huge, nil
	for i, child in ipairs(children) do
		local data, cost, kind, skill, value, name = child:GetData(), nil, i, 0, nil, nil
		if data.recipeInfo then
			kind = "recipe"
			if api then
				local _
				value, _, cost = Value(api, data.recipeInfo)
				if value and value < 0 then loss = math.min(loss or 0, value)
				elseif value then gain = math.max(gain or 0, value) end
				if value and (RA.db.listPrice or "cost") ~= "cost" then value = -value end
			end
			local recipe = RA.RecipeDetails(data.recipeInfo.recipeID)
			skill = recipe and recipe.skill and -recipe.skill or math.huge   -- the hardest first
			name = by == "name" and (data.recipeInfo.name or ""):lower() or nil
			if back and by == "level" and skill < 0 then skill = -skill end
			if back and by == "price" and value then value = -value end   -- the unknown last all the same
		elseif data.best then   -- Recommended: in its own order, the cheapest first
			kind = "best"
			for _, e in ipairs(data.best) do
				if e.value and e.value < 0 then loss = math.min(loss or 0, e.value)
				elseif e.value then gain = math.max(gain or 0, e.value) end
			end
		elseif data.categoryInfo or data.flat then   -- flat: all of them under no heading (SkillFilter.lua)
			local inside
			cost, inside = SortNode(api, child)
			value = cost
			moved, kind = moved or inside, "heading" .. tostring(data.group)
		end
		if kind ~= last then part, last = part + 1, kind end
		value = value or math.huge
		if name then key[child] = { part, name, skill, i }
		elseif kind == "recipe" and by == "price" then key[child] = { part, value, skill, i }
		else key[child] = { part, skill, value, i } end
		least = math.min(least, cost or math.huge)
	end
	table.sort(children, function(a, b)
		a, b = key[a], key[b]
		for n = 1, 4 do
			if a[n] ~= b[n] then
				if back and type(a[n]) == "string" then return a[n] > b[n] end
				return a[n] < b[n]
			end
		end
		return false
	end)
	for i, child in ipairs(children) do
		if key[child][4] ~= i then moved = true end
	end
	return least, moved
end
function ns.SortList(root)
	local api = Api()   -- none without Auctionator: no costs, by skill all the same
	if not (Professions and Professions.GetHighestLearnedRecipe) then return false end
	loss, gain = nil, nil
	local ok, _, moved = pcall(SortNode, api, root)
	local wide = Wide()
	if wide ~= priceWide then
		priceWide = wide
		if Paint then Paint() end
	end
	if not ok then geterrorhandler()(_) end
	return ok and moved
end

-- The list's rows, used again for other recipes as it scrolls: columns, the
-- same under every heading: the skill with the arrow (SkillFilter.lua), the
-- name, the price. The name is cut short at the column's end, as the game cuts
-- it.
local prices = setmetatable({}, { __mode = "k" })
local LABEL, INSIDE = 34, 4    -- the name itself; from a text to its column's end
local function Fit(row)
	local price = prices[row]
	if not price then return end
	local edge = priceWide and priceWide + 2 * INSIDE or 0
	price:ClearAllPoints()
	price:SetPoint("RIGHT", -INSIDE, 0)
	local lock = 0
	if row.LockedIcon:IsShown() then   -- the game's lock at the row's end: at the name's
		lock = row.LockedIcon:GetWidth()
		row.LockedIcon:ClearAllPoints()
		row.LockedIcon:SetPoint("RIGHT", -edge, 0)
	end
	local count = row.Count:IsShown() and row.Count:GetStringWidth() or 0
	local left = LABEL - (ns.ListShift and ns.ListShift() or 0)
	row.Label:ClearAllPoints()
	row.Label:SetPoint("LEFT", left, 0)
	local room = row:GetWidth() - left - count - lock - edge - INSIDE
	row.Label:SetWidth(0)   -- its whole width, to measure
	row.Label:SetWidth(math.max(1, math.min(room, row.Label:GetStringWidth())))
end

local function RowPrice(row, node)
	local info = node and node.GetData and node:GetData().recipeInfo
	if not (info and row.Label and row.Count and row.LockedIcon) then return end
	local price = prices[row]
	if not price then
		price = row:CreateFontString(nil, "OVERLAY", ROW)
		price:SetDrawLayer("OVERLAY", 7)
		prices[row] = price
		if row.SetCraftableCount then hooksecurefunc(row, "SetCraftableCount", Fit) end
	end
	local api = Api()
	local value, unknown
	if api then value, unknown = Value(api, info) end
	local gain = (RA.db.listPrice or "cost") ~= "cost"
	price:SetText(value and Signed(value) or unknown and DASH or "")
	LineCoins({ price }, true)   -- a row by itself: the list makes them as it scrolls
	if not (value and gain) then price:SetTextColor(1, 1, 1)
	elseif value < 0 then price:SetTextColor(1, 0.4, 0.4)
	else price:SetTextColor(0.25, 1, 0.25) end
	price:SetShown(not RA.db.hidePrices and (value ~= nil or unknown == true))
	Fit(row)
end

-- Two ticks between the search and the list, over what each shows or hides
-- (user, 2026-12-28): the skill on the left, the prices on the right; kept for
-- all professions. The list starts a little lower, to make room.
-- Their words, and Name between them, sort the list (user, 2026-12-28): a click,
-- and again the other way; an arrow by the one it is sorted by, as in the
-- auction house up for the least first.
-- The search ends at 28, the first heading starts 5 under the list's top: 8 over
-- the ticks and 8 under them, as over the search (user, 2026-12-28).
local TICK, BOX, TICK_Y, LIST_Y = 18, 12, -42, -51
local function Ticks(list, box, again)
	local words = {}
	local function Arrows()
		local chosen = RA.db.listSort
		local by, back = "level", false
		if chosen and (Api() or chosen.key ~= "price") then by, back = chosen.key, chosen.back end
		for key, w in pairs(words) do
			-- a gain: the greatest first, till clicked again
			local down = key == "level" or key == "price" and (RA.db.listPrice or "cost") ~= "cost"
			if back then down = not down end
			if down then w.arrow:SetTexCoord(0, 1, 0, 1) else w.arrow:SetTexCoord(0, 1, 1, 0) end
			w.arrow:SetShown(key == by)
		end
	end
	local function Word(key, text)
		local w = CreateFrame("Button", nil, list)
		w.words = ns.Look.Big(w:CreateFontString(nil, "OVERLAY", "GameFontNormal"))
		w.words:SetPoint("LEFT", 0, 0)
		w.words:SetTextColor(1, 0.80, 0.39)
		w.words:SetText(text)
		w:SetSize(math.ceil(w.words:GetStringWidth()), TICK)
		w.arrow = w:CreateTexture(nil, "OVERLAY")
		w.arrow:SetAtlas("auctionhouse-ui-sortarrow", true)
		w.arrow:SetPoint("LEFT", w, "RIGHT", 1, 0)
		w:SetScript("OnEnter", function() w.words:SetTextColor(1, 1, 1) end)
		w:SetScript("OnLeave", function() w.words:SetTextColor(1, 0.80, 0.39) end)
		w:SetScript("OnClick", function()
			local chosen = RA.db.listSort or { key = "level" }
			RA.db.listSort = { key = key, back = chosen.key == key and not chosen.back or nil }
			Arrows()
			again()
			if box.ScrollToBegin then box:ScrollToBegin() end
		end)
		words[key] = w
		return w
	end
	local function Tick(key, word, clicked)
		local c = ns.Look.Check(list, BOX)
		word:SetPoint("LEFT", c, "RIGHT", 4, 0)
		c:SetHitRectInsets(-3, -3, -3, -3)
		c:SetChecked(not RA.db[key])
		c:SetScript("OnClick", function(self)
			RA.db[key] = not self:GetChecked() or nil
			clicked()
		end)
		c.words = word.words
		return c
	end
	local level = Tick("hideLevels", Word("level", L.LIST_LEVEL), function()
		if ns.PaintLevels then ns.PaintLevels() end
		Paint()
	end)
	level:SetPoint("LEFT", list, "TOPLEFT", 9, TICK_Y)
	Word("name", L.LIST_NAME):SetPoint("LEFT", words.level, "RIGHT", 14, 0)
	local price = Tick("hidePrices", Word("price", L.FILTER_PRICE), again)
	price:SetPoint("RIGHT", list, "TOPRIGHT", -31 - price.words:GetStringWidth(), TICK_Y)
	-- no prices without Auctionator, so no tick for them
	local function Shown()
		price:SetShown(Api() ~= nil)
		words.price:SetShown(Api() ~= nil)
		Arrows()
	end
	list:HookScript("OnShow", Shown)
	Shown()
	box:SetPoint("TOPLEFT", list, "TOPLEFT", 8, LIST_Y)
	return price, Arrows
end

local function AttachList()
	local box = ProfessionsFrame.CraftingPage.RecipeList and ProfessionsFrame.CraftingPage.RecipeList.ScrollBox
	if not (box and box.ForEachFrame and ScrollUtil and ScrollUtil.AddInitializedFrameCallback
		and Professions and Professions.GetHighestLearnedRecipe) then return end
	measure = box:CreateFontString(nil, "OVERLAY", ROW)
	measure:Hide()
	function Paint() box:ForEachFrame(function(row, node) RowPrice(row, node) end) end
	local function All()
		local provider = box:GetDataProvider()
		if provider and provider.GetRootNode then
			local anew = ns.Recommend and ns.Recommend(provider)   -- by the prices of now
			if ns.SortList(provider:GetRootNode()) or anew then provider:Invalidate() end
			if anew then ns.KeepChosen() end
		end
		Paint()
	end
	ScrollUtil.AddInitializedFrameCallback(box, function(_, row, node) RowPrice(row, node) end, prices)
	-- how a recommended one's price came about
	if EventRegistry then
		EventRegistry:RegisterCallback("Professions.RecipeListOnEnter", function(_, row, data)
			local e = data and data.bestOf
			-- in its colour like the others, but no skill will do: why you can't learn it yet
			local wait = data and data.future
			if not e and wait and wait.status ~= "now" and wait.status ~= "skill" then
				local recipe, prof = RA.RecipeDetails(wait.spell)
				local why = recipe and RA.StatusText({ status = wait.status, recipe = recipe, prof = prof })
				if not why then return end
				GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
				GameTooltip:AddLine(data.recipeInfo.name, 1, 0.82, 0)
				GameTooltip:AddLine(why, 1, 0.25, 0.25, true)
				GameTooltip:Show()
			end
			if not e then return end
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			GameTooltip:AddLine(data.recipeInfo.name, 1, 0.82, 0)
			GameTooltip:Show()
			ns.Reagents.DrawLoot(GameTooltip, NetTable(e))
		end, prices)
	end
	if box:GetView() then All() end
	local function Again() if box:IsVisible() then All() end end
	local tick, Arrows = Ticks(ProfessionsFrame.CraftingPage.RecipeList, box, Again)
	-- the menu's choice (SkillFilter.lua): "cost", "vendor", "auction"; nil
	-- without Auctionator, there is nothing to choose then
	function ns.ListPrice(what)
		if what then
			RA.db.listPrice = what
			RA.db.hidePrices = nil   -- one chosen: to be seen
			tick:SetChecked(true)
			Arrows()
			Again()
		end
		return Api() and (RA.db.listPrice or "cost") or nil
	end
	-- They come one by one: the list once, with the last of them; when one doesn't
	-- come, once with those that did.
	local soon, late
	function Loaded()
		if waiting > 0 then
			if late then return end
			late = true
			C_Timer.After(5, function() if waiting > 0 then Again() end end)
		elseif not soon then
			soon = true
			C_Timer.After(0.3, function()
				soon = false
				if waiting > 0 then return end
				late = false
				Again()
				if ns.PageAgain then ns.PageAgain() end
			end)
		end
	end
	return Again
end

-- Shift-click on the open recipe's icon or name: a link to it (user, 2026-12-28).
-- The game has only the icon for it, and that only for what makes an item: an
-- enchant gave nothing. The other keys (Ctrl: try it on) as the game has them.
local function LinkRecipe(form)
	local info = form:GetRecipeInfo()
	if not info then return end
	local id, link = info.recipeID, nil
	if form.transaction then
		local ok, made = pcall(C_TradeSkillUI.GetRecipeOutputItemData, id, form.transaction:CreateCraftingReagentInfoTbl(),
			form.transaction:GetAllocationItemGUID(), form.GetOutputOverrideQualityID and form:GetOutputOverrideQualityID())
		link = ok and made and made.hyperlink
	end
	link = link or C_TradeSkillUI.GetRecipeLink(id) or C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(id)
	if link and HandleModifiedItemClick(link) then return end
	if IsModifiedClick("CHATLINK") then ns.Reagents.Link(link, info.name, true) end
end
local function Linked(form)
	local name = CreateFrame("Button", nil, form)
	name:SetAllPoints(form.OutputText)
	name:SetScript("OnClick", function() LinkRecipe(form) end)
	local function Set()
		name:SetShown(form.OutputText:IsShown())
		-- the game sets its own with each recipe
		if form.OutputIcon then form.OutputIcon:SetScript("OnClick", function() LinkRecipe(form) end) end
	end
	hooksecurefunc(form, "Init", Set)
	Set()
end

local function Attach()
	local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
	if not (form and form.Init and form.GetSlotsByReagentType and form.RegisterCallback) then return end
	if form.OutputText then Linked(form) end
	local button
	local function Again()
		Made(form)   -- first: it may move the reagents down
		Costs(form)
		Where(form)
		-- Auctionator's Search button comes and goes with the auction house
		local craft = AuctionatorCraftingInfoProfessionsFrame
		if not button and craft and craft.SearchButton then
			button = craft.SearchButton
			ns.SkinButton(button)
			-- it looks for all that one craft takes: for what you lack, for as many as
			-- the field says
			local search = craft.SearchButtonClicked
			if search and craft.QuantitySearchButtonClicked then
				function craft:SearchButtonClicked(click, ...)
					local crafts = Crafts(form)
					if click ~= "RightButton" and SearchLacks(form) then return end
					if click == "RightButton" or crafts == 1 then return search(self, click, ...) end
					self:QuantitySearchButtonClicked(crafts)
				end
			end
			local function Room() Costs(form) Where(form) end
			button:HookScript("OnShow", Room)
			button:HookScript("OnHide", Room)
		end
	end
	ManyField(form, Again)
	local recipe
	hooksecurefunc(form, "Init", function()
		local info = form:GetRecipeInfo()
		if (info and info.recipeID) ~= recipe then   -- made one, the same is shown again: the number stays
			recipe = info and info.recipeID
			Anew()
			if wanted and wanted.recipe == recipe and GetTime() < wanted.till then   -- by a click on what it is made of
				many = wanted.many
				field:SetNumber(many)
			elseif wanted and GetTime() >= wanted.till then
				wanted = nil
			end
		end
		Again()
	end)
	-- The game's own number, beside Create: as many too, or what your bags are enough
	-- for. The game sets it to 1 with every change in them: again, until you make them or
	-- set another.
	local page = ProfessionsFrame.CraftingPage
	local input = page.CreateMultipleInputBox
	if input and input.SetValue and page.SetupMultipleInputBox and page.CreateInternal then
		hooksecurefunc(page, "SetupMultipleInputBox", function(_, count, most)
			if not (wanted and count > 0 and most > 0 and wanted.recipe == recipe) then return end
			if C_TradeSkillUI.GetRemainingRecasts and C_TradeSkillUI.GetRemainingRecasts() > 0 then return end
			input:SetValue(math.min(wanted.crafts, most))
		end)
		local function Yours() wanted = nil end
		hooksecurefunc(page, "CreateInternal", Yours)
		input:HookScript("OnTextChanged", function(_, typed) if typed then Yours() end end)
		for _, key in ipairs({ "IncrementButton", "DecrementButton" }) do
			if input[key] then input[key]:HookScript("OnMouseDown", Yours) end
		end
	end
	form:HookScript("OnShow", function()   -- opened anew
		if many == 1 or wanted and GetTime() < wanted.till then return end
		Anew()
		Again()
	end)
	function ns.PageAgain() if form:IsVisible() then Again() end end
	-- the made item's name and data came later than the recipe
	if form.UpdateOutputItem then hooksecurefunc(form, "UpdateOutputItem", function()
		Made(form)
		-- the description came later too, and moved the reagents: the room for
		-- the tables is another
		C_Timer.After(0, function()
			if form:IsVisible() and (math.abs(ReagentsAt(form) - (costsAt or 0)) > 0.5 or MadeKey() ~= costsFor) then
				Costs(form)
				Where(form)
			end
		end)
	end) end
	form:RegisterCallback(ProfessionsRecipeSchematicFormMixin.Event.AllocationsModified, function()
		Made(form)   -- its profit hangs on what is put in
		Costs(form)
	end, ns)
	-- Prices anew once in a visit to the auction house: with the first new ones there,
	-- when no more come for 2 seconds; after half a minute, or as you leave, at the latest.
	local ListAgain = AttachList()
	local due, visit, news = false, 0, 0
	local function Visit()
		if not due then return end
		due = false
		wipe(snap)
		if ListAgain then ListAgain() end
		ns.PageAgain()
	end
	local ah = CreateFrame("Frame")
	ah:RegisterEvent("AUCTION_HOUSE_SHOW")
	ah:RegisterEvent("AUCTION_HOUSE_CLOSED")
	local function Come(_, event)
		if event == "AUCTION_HOUSE_CLOSED" then return Visit() end
		due, visit = true, visit + 1
		local this = visit
		C_Timer.After(30, function() if this == visit then Visit() end end)
	end
	ah:SetScript("OnEvent", Come)
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then Come() end   -- there already as this window first opens
	-- new prices, Auctionator's or Auction House Assistant's (UI.lua); with none due
	-- the open recipe's page gets those it had none of, the others stand
	function ns.SaleAgain()
		if not due then return ns.PageAgain() end
		news = news + 1
		local this = news
		C_Timer.After(2, function() if this == news then Visit() end end)
	end
	local api = Api()
	if api and api.RegisterForDBUpdate then pcall(api.RegisterForDBUpdate, CALLER, function() ns.SaleAgain() end) end
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)

-- ------------------------------------------------------------ the window's width
-- Wider than the game's (user, 2026-12-28: "so that both fit"): the list, for
-- whole names beside the prices, and the recipe's page, for the prices of what
-- is made up to when they were scanned. The game's other page in this window
-- (all your professions) keeps the game's width.
local LIST_MORE, PAGE_MORE = 80, 70
local NEARER = 20   -- the page's own room at the left, given to the names; no wider for it
local function Widen()
	local frame = ProfessionsFrame
	local page = frame and frame.CraftingPage
	local list, form = page and page.RecipeList, page and page.SchematicForm
	if not (list and form) or frame.MaximizeMinimize then return end   -- a window made small too: not this game's
	nearer = NEARER
	RIGHT, NAME_W = RIGHT + PAGE_MORE + NEARER, NAME_W + 40 + NEARER
	list:SetWidth(list:GetWidth() + LIST_MORE)

	local busy
	-- the game sets a width: that, and ours over it
	local formWas, frameWas = form:GetWidth(), frame:GetWidth()
	local function Set(f, width)
		busy = true
		f:SetWidth(width)
		busy = false
	end
	local function Page() Set(form, formWas + PAGE_MORE) end
	local function Window()
		Set(frame, frameWas + (page:IsShown() and LIST_MORE + PAGE_MORE or 0))
	end
	hooksecurefunc(form, "SetWidth", function(_, width)
		if busy then return end
		formWas = width
		Page()
	end)
	hooksecurefunc(frame, "SetWidth", function(_, width)
		if busy then return end
		frameWas = width
		Window()
	end)
	-- from one page to the other, the windows beside it move along
	local function Turned()
		local before = frame:GetWidth()
		Window()
		if frame:IsShown() and math.abs(frame:GetWidth() - before) > 0.5 and UpdateUIPanelPositions
			and not InCombatLockdown() then UpdateUIPanelPositions(frame) end
	end
	page:HookScript("OnShow", Turned)
	page:HookScript("OnHide", Turned)
	Page()
	Window()

	-- it hangs on the window's right edge: under the page's left one, as it was
	local all = page.CreateAllButton
	if all and all:GetNumPoints() == 1 then
		local point, to, at, x, y = all:GetPoint(1)
		if at == "BOTTOMRIGHT" then all:SetPoint(point, to, at, x - PAGE_MORE, y) end
	end
end

-- ------------------------------------------------------------ the window's look
-- The game's profession window as all our windows (user, 2026-12-28): the deep
-- blue ground, the bronze and gold frame, a round icon and a large gold name on
-- top. Its own pictures are only unseen under ours (the game may set and show
-- them as it likes), nothing it does is changed. In this file, not in one of its
-- own: a new file is not there until the game is started anew.
local HEAD_AT = 19   -- the head's middle, from the top
local function Unseen(...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r and r.SetAlpha then r:SetAlpha(0) end
	end
end
-- all the pictures f has itself
local function Bare(f)
	for _, r in ipairs({ f:GetRegions() }) do
		if r:IsObjectType("Texture") then r:SetAlpha(0) end
	end
end
-- a ground and a frame around it on f, that far out of f's edges
local function Field(f, color, frame, left, top, right, bottom)
	local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetPoint("TOPLEFT", -(left or 0), top or 0)
	bg:SetPoint("BOTTOMRIGHT", right or 0, -(bottom or 0))
	ns.Look.Paint(bg, color)
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local line = f:CreateTexture(nil, "BORDER")
		ns.Look.Paint(line, frame)
		local flat = side == "TOP" or side == "BOTTOM"
		if flat then line:SetHeight(1) else line:SetWidth(1) end
		line:SetPoint(flat and side .. "LEFT" or "TOP" .. side, bg)
		line:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side, bg)
	end
	return bg
end

-- A red button of the game's: ours, with white words. For CraftKey.lua too.
local skinned = setmetatable({}, { __mode = "k" })
function ns.SkinButton(b)
	local middle = b and (b.Center or b.Middle)   -- the game has two kinds
	if not (middle and b.Left and b.Right) or skinned[b] then return end
	skinned[b] = true
	Unseen(b.Left, middle, b.Right, b:GetHighlightTexture())
	Field(b, ns.Look.BUTTON, ns.Look.BRONZE)
	ns.Look.Edge(b, 2, ns.Look.MID)
	ns.Look.Hover(b, 0.15)
	b:SetNormalFontObject("GameFontHighlight")
end

local function SkinWindow(frame, page)
	local Look = ns.Look
	Unseen(frame.NineSlice, frame.Bg, frame.TopTileStreaks, frame.PortraitContainer)
	Bare(page)
	local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints(frame)
	Look.Paint(bg, Look.GROUND, Look.GLASS)

	-- over the pages: the frame, the icon
	local head = CreateFrame("Frame", nil, frame)
	head:SetAllPoints(frame)
	head:SetFrameLevel(math.max(1, frame.TitleContainer:GetFrameLevel() - 1))
	Look.Edge(head, 3, Look.RIM)
	Look.Edge(head, 0, Look.BRONZE)
	local icon = Look.Icon(head, frame.PortraitContainer.portrait:GetTexture())
	icon:SetPoint("CENTER", head, "TOPLEFT", 24, -HEAD_AT)
	hooksecurefunc(frame, "SetPortraitToAsset", function(_, file) icon:SetTexture(file) end)
	local title = frame.TitleContainer.TitleText
	title:SetFontObject("GameFontNormalLarge")
	Look.Font(title)
	title:SetTextColor(unpack(Look.GOLD))
	title:SetJustifyH("LEFT")
	title:ClearAllPoints()
	title:SetPoint("LEFT", head, "TOPLEFT", 46, -HEAD_AT)
	title:SetPoint("RIGHT", head, "TOPRIGHT", -40, -HEAD_AT)
	local close = frame.CloseButton
	if close then
		close:SetSize(24, 24)
		close:ClearAllPoints()
		close:SetPoint("CENTER", frame, "TOPRIGHT", -HEAD_AT, -HEAD_AT)
		Look.Close(close)
	end
end

local function SkinBar(bar)
	Unseen(bar.Background, bar.Border)
	local bed = Field(bar, ns.Look.WELL, ns.Look.MID)
	bed:ClearAllPoints()
	bed:SetPoint("TOPLEFT", bar.Fill, -1, 1)
	bed:SetPoint("BOTTOMRIGHT", bar.Fill, 1, -1)
end

-- The favourite's star at the page's right, as far from its frame as the made
-- item's ring is from it at the left (user, 2026-12-28); level with the name,
-- as the game has it. The game puts it back with each recipe.
local PANE_L, PANE_R = 2, 5   -- the page's frame, in from the page's edges
local STAR_PAD = 2            -- the star within its button
local function Star(form)
	local star, name, icon = form.FavoriteButton, form.OutputText, form.OutputIcon
	if not (star and name and icon and star:IsShown()) then return end
	pcall(Left, form)   -- by the picture's place, that one first
	local _, to = star:GetPoint(1)
	if to ~= name then return end   -- the small window's own place
	local _, _, _, left, top = icon:GetPoint(1)
	local _, _, _, _, up = name:GetPoint(1)
	if not (left and top and up) then return end
	local margin = left - RING - PANE_L
	-- on the page's own edge, not by its width: the game shows the recipe first
	-- and sets the width after it (user, 2026-12-28: the star outside the window)
	star:ClearAllPoints()
	star:SetPoint("RIGHT", form, "TOPRIGHT", STAR_PAD - PANE_R - margin, top - icon:GetHeight() / 2 + up + 1)
end

-- the list and the recipe's page: a quiet frame around each
local function SkinPane(f, left, right, bottom)
	local pane = CreateFrame("Frame", nil, f)
	pane:SetPoint("TOPLEFT", left, 0)
	pane:SetPoint("BOTTOMRIGHT", -right, bottom)
	ns.Look.Edge(pane, 0, ns.Look.MID)
end

local function SkinInput(box, right)
	for _, r in ipairs({ box:GetRegions() }) do
		if r:IsObjectType("Texture") and r:GetDrawLayer() == "BACKGROUND" then r:SetAlpha(0) end
	end
	Field(box, ns.Look.WELL, ns.Look.MID, 5, 0, right or 0, 0)
end

local function SkinFilter(d)
	Unseen(d.Background)
	Field(d, ns.Look.BUTTON, ns.Look.BRONZE, 0, 1, 0, 1)
	ns.Look.Hover(d, 0.15)
	local arrow = d:CreateTexture(nil, "ARTWORK")   -- the game's was in its picture
	arrow:SetSize(14, 14)
	arrow:SetPoint("RIGHT", -3, 0)
	arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
end

local function SkinTick(c)
	Unseen(c:GetNormalTexture(), c:GetPushedTexture(), c:GetHighlightTexture())
	local box = c:CreateTexture(nil, "BACKGROUND")
	box:SetSize(16, 16)
	box:SetPoint("CENTER")
	ns.Look.Paint(box, ns.Look.BRONZE)
	local well = c:CreateTexture(nil, "BORDER")
	well:SetSize(14, 14)
	well:SetPoint("CENTER")
	ns.Look.Paint(well, ns.Look.WELL)
end

-- The list's rows, used again as it scrolls: a heading a band in a quiet frame,
-- its name in our gold; the line over what isn't learned a quiet one.
local function SkinRow(row)
	if skinned[row] then return end
	if row.CollapseButton and row.GetNormalTexture then
		skinned[row] = true
		Unseen(row:GetNormalTexture(), row:GetHighlightTexture())
		local bg = Field(row, ns.Look.CARD, ns.Look.MID)
		bg:SetDrawLayer("BACKGROUND", -8)
		ns.Look.Hover(row, 0.1)
		local function Gold(self)
			local text = self.ButtonText
			local r, g, b = text:GetTextColor()
			if r > 0.95 and g > 0.7 and g < 0.9 and b < 0.1 then text:SetTextColor(unpack(ns.Look.GOLD)) end
		end
		if row.CheckHighlightTitle and row.ButtonText then
			-- larger than the recipes under it (user, 2026-12-28)
			local r, g, b = row.ButtonText:GetTextColor()
			row:SetNormalFontObject(ns.Look.HEAD)
			row:SetHighlightFontObject(ns.Look.HEAD)
			row.ButtonText:SetTextColor(r, g, b)
			hooksecurefunc(row, "CheckHighlightTitle", Gold)
			Gold(row)
		end
	elseif row.Label and not row.SkillUps then
		skinned[row] = true
		Bare(row)
		local line = row:CreateTexture(nil, "ARTWORK")
		ns.Look.Paint(line, ns.Look.DIM)
		line:SetHeight(1)
		line:SetPoint("BOTTOMLEFT", 5, 5)
		line:SetPoint("BOTTOMRIGHT", -5, 5)
	end
end

-- Recommended's and the favourites' headings told from the others (user,
-- 2026-12-28): a warm ground, fading to the right, in a gold frame. The row is
-- used again for the others.
local FAVORITES = -1   -- the category the game puts them under
local WARM = { 0.40, 0.25, 0.06 }
local warm = setmetatable({}, { __mode = "k" })
local function SkinBest(row, node)
	if not (row.CollapseButton and row.GetNormalTexture) then return end
	local data = node and node.GetData and node:GetData()
	local category = data and data.categoryInfo
	local on = data ~= nil and (data.best ~= nil or category ~= nil and category.categoryID == FAVORITES)
	local own = warm[row]
	if on and not own then
		local fill = row:CreateTexture(nil, "BACKGROUND", nil, -7)
		fill:SetAllPoints()
		if fill.SetGradient and CreateColor then
			fill:SetColorTexture(1, 1, 1)
			fill:SetGradient("HORIZONTAL", CreateColor(WARM[1], WARM[2], WARM[3], 1), CreateColor(WARM[1], WARM[2], WARM[3], 0.15))
		else
			ns.Look.Paint(fill, WARM, 0.6)
		end
		local edge = CreateFrame("Frame", nil, row)   -- over the quiet frame all have
		edge:SetAllPoints()
		ns.Look.Edge(edge, 0, ns.Look.RIM)
		own = { fill, edge }
		warm[row] = own
	end
	for _, part in ipairs(own or {}) do part:SetShown(on) end
end

-- The professions at the window's side (user, 2026-12-28): square pictures in a
-- bronze frame, the open one's a double one of gold. The frame hangs on the
-- picture, which the game moves a little when pressed.
local function SkinTab(tab)
	if skinned[tab] then return end
	skinned[tab] = true
	Unseen(tab.Background, tab.SelectedTexture, tab.HighlightTexture)
	if tab.Mask and tab.Icon.RemoveMaskTexture then tab.Icon:RemoveMaskTexture(tab.Mask) end
	local over = CreateFrame("Frame", nil, tab)
	over:SetPoint("TOPLEFT", tab.Icon, -1, 1)
	over:SetPoint("BOTTOMRIGHT", tab.Icon, 1, -1)
	local outer = ns.Look.Edge(over, 0, ns.Look.BRONZE)
	local inner = CreateFrame("Frame", nil, over)
	inner:SetAllPoints(over)
	ns.Look.Edge(inner, 1, ns.Look.GOLD)
	local light = tab:CreateTexture(nil, "HIGHLIGHT")
	light:SetAllPoints(tab.Icon)
	ns.Look.Paint(light, ns.Look.LIGHT, 0.2)
	local function Chosen()
		local on = tab.SelectedTexture:IsShown()
		inner:SetShown(on)
		outer(on and ns.Look.GOLD or ns.Look.BRONZE)
	end
	hooksecurefunc(tab, "SetChecked", Chosen)
	Chosen()
end
-- all there are, those other addons hang there too (What's Training?), which may come later
local function SkinTabs(frame)
	for _, f in ipairs({ frame:GetChildren() }) do
		if f.Icon and f.Background and f.SelectedTexture and f.TabGlow and f.SetChecked then SkinTab(f) end
	end
end

-- The list's scroll bar: a dark bed, a bronze bar that is brighter under the
-- mouse, gold arrows.
local function SkinScroll(bar)
	local Look, track = ns.Look, bar.Track
	local thumb = track.Thumb
	Unseen(track.Begin, track.Middle, track.End, thumb.Begin, thumb.Middle, thumb.End)
	Field(track, Look.WELL, Look.DIM)
	for layer, color in pairs({ ARTWORK = Look.BRONZE, HIGHLIGHT = Look.RIM }) do
		local t = thumb:CreateTexture(nil, layer)
		t:SetPoint("TOPLEFT", 1, -1)
		t:SetPoint("BOTTOMRIGHT", -1, 1)
		Look.Paint(t, color)
	end
	for _, arrow in ipairs({ bar.Back, bar.Forward }) do
		if arrow.Texture then arrow.Texture:SetVertexColor(unpack(Look.GOLD)) end
	end
end

-- Dragged by its head (user, 2026-12-28), as our windows and the auction house:
-- the game puts it in place at each opening, the place kept is put back right
-- after. A right click there: the game's own place again.
local function Drag(frame)
	local function Locked() return InCombatLockdown() and frame:IsProtected() end
	local function Apply()
		local p = RA.db.profPos
		if not p or not frame:IsShown() or Locked() then return end
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	end
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	local head, moving = CreateFrame("Frame", nil, frame), false
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT", -2 * HEAD_AT, 0)   -- short of the cross
	head:SetHeight(2 * HEAD_AT)
	head:SetFrameLevel(frame:GetFrameLevel() + 30)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function()
		if Locked() then return end
		moving = true
		frame:StartMoving()
	end)
	head:SetScript("OnDragStop", function()
		if not moving then return end
		moving = false
		frame:StopMovingOrSizing()
		frame:SetUserPlaced(false)   -- ours to keep, not the game's layout file
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then RA.db.profPos = { left, top } end
		Apply()
	end)
	head:SetScript("OnMouseUp", function(_, button)
		if button ~= "RightButton" or not RA.db.profPos then return end
		RA.db.profPos = nil
		if UpdateUIPanelPositions and not InCombatLockdown() then UpdateUIPanelPositions(frame) end
	end)
	frame:HookScript("OnShow", function()
		Apply()
		C_Timer.After(0, Apply)
	end)
	if UpdateUIPanelPositions then
		hooksecurefunc("UpdateUIPanelPositions", function() if not moving then Apply() end end)
	end
	Apply()
end

-- Over the world map while both are open (user, 2026-12-30: the quest log showed
-- through the window). The game keeps the map's border and quest log in HIGH, one
-- strata over its windows (MEDIUM), so this one lay over the map but under the log.
-- All of it goes to HIGH then, in front there, and back when either shuts.
local function OverMap(frame)
	local UNDER = { BACKGROUND = true, LOW = true, MEDIUM = true }
	local was   -- each frame's own strata, while the window is up there
	local function Each(f, fn)
		if f.IsForbidden and f:IsForbidden() then return end
		fn(f)
		for _, c in ipairs({ f:GetChildren() }) do Each(c, fn) end
	end
	local function Put(f, strata)
		if f:GetFrameStrata() ~= strata then f:SetFrameStrata(strata) end
	end
	local function Fit()
		if InCombatLockdown() then return end   -- after the fight
		local both = frame:IsShown() and WorldMapFrame:IsShown()
		if both and not was then
			if not UNDER[frame:GetFrameStrata()] then return end
			-- all read first: a child may follow its parent's new strata
			local own = {}
			Each(frame, function(f) own[f] = f:GetFrameStrata() end)
			was = own
			Each(frame, function(f) Put(f, UNDER[own[f]] and "HIGH" or own[f]) end)
			frame:Raise()
		elseif was and not both then
			local own = was
			was = nil
			-- made meanwhile (rows of the list): as the window
			Each(frame, function(f) Put(f, own[f] or own[frame]) end)
		end
	end
	local function Soon()
		C_Timer.After(0, function() xpcall(Fit, geterrorhandler()) end)
	end
	for _, f in ipairs({ frame, WorldMapFrame }) do
		f:HookScript("OnShow", Soon)
		f:HookScript("OnHide", Soon)
	end
	local fight = CreateFrame("Frame")
	fight:RegisterEvent("PLAYER_REGEN_ENABLED")
	fight:SetScript("OnEvent", Soon)
	-- the choice of an item for a slot: the game puts it in HIGH, over the window
	if OpenProfessionsItemFlyout then
		hooksecurefunc("OpenProfessionsItemFlyout", function(at, owner)
			if not (was and owner) then return end
			for _, c in ipairs({ owner:GetChildren() }) do
				local _, to = c:GetPoint(1)
				if to == at and c:IsShown() and c:GetFrameStrata() == "HIGH" then c:SetFrameStrata("DIALOG") end
			end
		end)
	end
	Soon()
end

local function Skin()
	local frame = ProfessionsFrame
	local page = frame and frame.CraftingPage
	if not (page and ns.Look) then return end
	-- one piece that is not as we know it leaves the others be
	local function Piece(fn, f, ...)
		if f then xpcall(fn, geterrorhandler(), f, ...) end
	end
	Piece(SkinWindow, frame, page)
	Piece(Drag, frame)
	if WorldMapFrame then Piece(OverMap, frame) end
	Piece(SkinBar, page.RankBar)
	Piece(SkinTabs, frame)
	-- the others make theirs as the window opens
	frame:HookScript("OnShow", function() C_Timer.After(0, function() Piece(SkinTabs, frame) end) end)
	local list, form = page.RecipeList, page.SchematicForm
	if list then
		Unseen(list.Background, list.BackgroundNineSlice)
		Piece(SkinPane, list, 3, 0, 3)
		Piece(SkinInput, list.SearchBox)
		Piece(SkinFilter, list.FilterDropdown)
		Piece(SkinScroll, list.ScrollBar)
		local box = list.ScrollBox
		if box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
			local function Paint(row, node)
				Piece(SkinRow, row)
				Piece(SkinBest, row, node)
			end
			ScrollUtil.AddInitializedFrameCallback(box, function(_, row, node) Paint(row, node) end, skinned)
			if box:GetView() then box:ForEachFrame(Paint) end
		end
	end
	if form then
		Unseen(form.Background, form.MinimalBackground, form.NineSlice)
		for _, r in ipairs({ form:GetRegions() }) do
			if r:IsObjectType("Texture") and r.GetAtlas and r:GetAtlas() == "common-insideframe" then r:SetAlpha(0) end
		end
		Piece(SkinPane, form, PANE_L, PANE_R, 0)
		if form.FavoriteButton then
			hooksecurefunc(form, "Init", function() Star(form) end)
			Star(form)
		end
		Piece(SkinTick, form.TrackRecipeCheckbox)
	end
	for _, key in ipairs({ "CreateAllButton", "CreateButton", "ViewGuildCraftersButton" }) do Piece(ns.SkinButton, page[key]) end
	Piece(function(box)
		SkinInput(box)
		-- its number in the middle of what is seen, 5 further left than the field
		-- itself (user, 2026-12-28); as in our two other fields for how many
		box:SetJustifyH("CENTER")
		box:SetTextInsets(0, 5, 0, 0)
	end, page.CreateMultipleInputBox)
end

RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", function()
			xpcall(Widen, geterrorhandler())
			Skin()
		end)
	end
end)
