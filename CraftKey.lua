-- One key for the profession window's Enchant (or Create) button and for Yes on
-- the game's "Do you want to replace" (user, 2026-12-28: not to click both for
-- every enchant). Each press is one click on one of them, the game's own
-- buttons. It works only while that window is open and out of combat: an
-- override of the game, nothing written to its key bindings.
-- Yes only where the same enchant is replaced: another one, by the mouse.
local _, ns = ...
local RA, L = ns.RA, ns.L

local NAME = "RecipeAssistantCraftKey"
local PROMPTS = { "REPLACE_TRADESKILL_ENCHANT", "REPLACE_ENCHANT" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true }
local GAP, PAD, LEAST = 4, 8, 28

local page, press, cap   -- the crafting page; what the key clicks; the key's button
local spot               -- where the game puts the number to craft
local listening
local same = {}          -- prompt -> the enchant on the item is the one going on

-- What a press clicks now: Yes, Enchant, or nothing.
local function Target()
	for _, which in ipairs(PROMPTS) do
		local _, dialog = StaticPopup_Visible(which)
		if dialog then
			local yes = same[which] and dialog.GetButton1 and dialog:GetButton1()
			return yes and yes:IsEnabled() and yes or nil
		end
	end
	local make = page.CreateButton
	return make:IsVisible() and make:IsEnabled() and make or nil
end

local function Bind()
	if InCombatLockdown() then return end
	ClearOverrideBindings(press)
	local key = RA.db.craftKey
	if key and not listening and page:IsVisible() then
		SetOverrideBindingClick(press, true, key, NAME, "LeftButton")
	end
end

-- The key on its button, as wide as it is. Where that is more than the room up
-- to the number's arrow, the number moves left, no further than Create All.
local function Show()
	local key = RA.db.craftKey
	cap:SetText(listening and "..." or key and (GetBindingText(key, 1):gsub("Spacebar", "Space")) or L.CRAFT_KEY)
	local text = cap:GetFontString()
	local width = math.max(LEAST, math.ceil(text and text:GetUnboundedStringWidth() or 0) + 2 * PAD)
	local more = page.CreateMultipleInputBox
	if more and more:IsShown() and spot then
		more:SetPoint(unpack(spot))
		local from, to = more.IncrementButton:GetRight(), page.CreateButton:GetLeft()
		local all, less = page.CreateAllButton:GetRight(), more.DecrementButton:GetLeft()
		if from and to and all and less then
			local room = math.floor(to - from) - GAP - 2
			local move = math.max(0, math.min(width - room, math.floor(less - all) - GAP))
			if move > 0 then more:SetPoint(spot[1], spot[2], spot[3], spot[4] - move, spot[5]) end
			width = math.min(width, math.max(LEAST, room + move))
		end
	end
	cap:SetWidth(width)
	if text then   -- a longer name is cut, not over the arrow
		text:SetWordWrap(false)
		text:SetWidth(width - PAD)
	end
end

local function Tip(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	local key = RA.db.craftKey
	GameTooltip:SetText(key and L.CRAFT_KEY_IS:format(GetBindingText(key)) or L.CRAFT_KEY_NONE, 1, 0.82, 0)
	GameTooltip:AddLine(L.CRAFT_KEY_DOES, 1, 1, 1)
	GameTooltip:AddLine(key and L.CRAFT_KEY_CHANGE or L.CRAFT_KEY_SET, 0.5, 0.8, 1)
	GameTooltip:Show()
end

local function Listen(on)
	listening = on or nil
	cap:EnableKeyboard(on)
	Bind()
	Show()
	if GameTooltip:IsOwned(cap) then Tip(cap) end
end

local function OnKey(_, key)
	if not listening or MODIFIERS[key] then return end
	if key ~= "ESCAPE" then
		RA.db.craftKey = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
			.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
	end
	Listen(false)
end

local function Attach()
	page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	if not (page and page.CreateButton and SetOverrideBindingClick and StaticPopup_Visible) then return end

	-- the game's button has no name for a key to click: this one has, and
	-- passes the click on, as the game's own code
	press = CreateFrame("Button", NAME, UIParent, "SecureActionButtonTemplate")
	press:RegisterForClicks("AnyDown")
	press:SetAttribute("useOnKeyDown", true)
	press:SetAttribute("type", "click")
	press:SetScript("PreClick", function(self)
		if not InCombatLockdown() then self:SetAttribute("clickbutton", Target()) end
	end)
	for _, which in ipairs(PROMPTS) do pcall(press.RegisterEvent, press, which) end
	press:RegisterEvent("PLAYER_REGEN_DISABLED")
	press:RegisterEvent("PLAYER_REGEN_ENABLED")
	press:SetScript("OnEvent", function(self, event, old, new)
		if event == "PLAYER_REGEN_DISABLED" then
			if listening then Listen(false) end
			ClearOverrideBindings(self)
		elseif event == "PLAYER_REGEN_ENABLED" then Bind()
		else same[event] = old ~= nil and old == new end
	end)

	-- shown with Enchant, at its left
	cap = CreateFrame("Button", nil, page.CreateButton, page.GetButtonTemplate and page:GetButtonTemplate()
		or "UIPanelButtonTemplate")
	cap:SetHeight(page.CreateButton:GetHeight())
	if ns.SkinButton then ns.SkinButton(cap) end   -- as the window's others (ReagentCost.lua)
	cap:SetPoint("RIGHT", page.CreateButton, "LEFT", -GAP, 0)
	cap:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cap:SetScript("OnKeyDown", OnKey)
	cap:EnableKeyboard(false)   -- after the script: setting it turns the keyboard on, and Esc is lost
	cap:SetScript("OnClick", function(_, button)
		if InCombatLockdown() then return end
		if button == "RightButton" then
			RA.db.craftKey = nil
			Listen(false)
			return
		end
		local typing = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
		if typing then typing:ClearFocus() end
		Listen(not listening)
	end)
	cap:SetScript("OnEnter", Tip)
	cap:SetScript("OnLeave", GameTooltip_Hide)
	cap:SetScript("OnHide", function() if listening then Listen(false) end end)

	local more = page.CreateMultipleInputBox
	if more and more:GetNumPoints() == 1 then spot = { more:GetPoint(1) } end

	page:HookScript("OnShow", Bind)
	page:HookScript("OnHide", Bind)
	hooksecurefunc(page, "ValidateControls", Show)   -- the number beside it comes and goes
	Bind()
	Show()
end

-- Not reached with the addon turned off in its options (Core.lua).
RA.OnChange(function(event)
	if event ~= "PLAYER_LOGIN" then return end
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Attach)
	end
end)
