---------------------------------------------------------------
-- Convenience UI modifications and hacks
---------------------------------------------------------------
local _, db, L = ...; L = db.Locale;

local function RestorePointerPropagation(frame)
	if frame.cpPointerPropagation ~= nil and not InCombatLockdown() then
		frame:SetPropagateKeyboardInput(frame.cpPointerPropagation)
		frame.cpPointerPropagation = nil
	end
end

local function ForwardPointerClick(frame, button)
	if not CPAPI.IsRetailVersion then return end
	if db.Gamepad:IsPointerClickChord(button) then
		if not InCombatLockdown() and frame.cpPointerPropagation == nil then
			frame.cpPointerPropagation = frame:GetPropagateKeyboardInput()
			frame:SetPropagateKeyboardInput(true)
		end
		return true
	end
	RestorePointerPropagation(frame)
end

-- Remove the need to type 'DELETE' when removing rare or better quality items
do  local DELETE_ITEM = CopyTable(StaticPopupDialogs.DELETE_ITEM);
	DELETE_ITEM.timeout = 5; -- also add a timeout
	StaticPopupDialogs.DELETE_GOOD_ITEM = DELETE_ITEM;

	local DELETE_QUEST_ITEM = CopyTable(StaticPopupDialogs.DELETE_QUEST_ITEM);
	DELETE_QUEST_ITEM.timeout = 5; -- also add a timeout
	StaticPopupDialogs.DELETE_GOOD_QUEST_ITEM = DELETE_QUEST_ITEM;
end

-- Add reload option to addon action forbidden
do local ADDON_ACTION_FORBIDDEN = StaticPopupDialogs.ADDON_ACTION_FORBIDDEN;
	ADDON_ACTION_FORBIDDEN.button3 = L'Reload';
	ADDON_ACTION_FORBIDDEN.OnAlt = ReloadUI;
end

-- Remove experimental cvar confirmation:
-- This event shows an annoying popup on login/modifications to things
-- like the action camera settings. Handled by UIParent on older
-- flavors, by the internal event router on Mainline.
UIParent:UnregisterEvent('EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED')
if ( GameEvent and GameEvent.UnregisterInternalEvent ) then
	GameEvent.UnregisterInternalEvent('EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED')
end

-- Cancel cinematics
do local MovieControls = {
		[MovieFrame] = {
			PAD1 = MovieFrame.CloseDialog.Buttons and MovieFrame.CloseDialog.Buttons.ConfirmButton or MovieFrame.CloseDialog.ConfirmButton;
			PAD2 = MovieFrame.CloseDialog.Buttons and MovieFrame.CloseDialog.Buttons.ResumeButton or MovieFrame.CloseDialog.ResumeButton;
		};
		[CinematicFrame] = {
			PAD1 = CinematicFrameCloseDialogConfirmButton;
			PAD2 = CinematicFrameCloseDialogResumeButton;
		};
	};

	local function MovieOnGamePadButtonDown(controls, self, button)
		if ForwardPointerClick(self, button) then return end
		if controls.PAD1 and controls.PAD2 then
			controls.PAD1:SetText(('%s %s'):format(GetBindingText('PAD1', '_ABBR'), YES))
			controls.PAD2:SetText(('%s %s'):format(GetBindingText('PAD2', '_ABBR'), NO))
		end

		local binding = GetBindingFromClick(button)
		if controls[button] then
			controls[button]:Click()
		elseif ( binding == 'SCREENSHOT' or binding == 'TOGGLEMUSIC' or binding == 'TOGGLESOUND' ) then
			self:SetPropagateKeyboardInput(true)
		else
			(self.CloseDialog or self.closeDialog):Show()
		end
	end

	for frame, controls in pairs(MovieControls) do
		if frame then
			frame:HookScript('OnGamePadButtonDown', GenerateClosure(MovieOnGamePadButtonDown, controls))
			if CPAPI.IsRetailVersion then frame:HookScript('OnHide', RestorePointerPropagation) end
		end
	end
end

-- Use color picker frame with sticks
if ColorPickerFrame then
	local OkayButton   = ColorPickerOkayButton or ColorPickerFrame.Footer.OkayButton;
	local CancelButton = ColorPickerCancelButton or ColorPickerFrame.Footer.CancelButton;

	local controls = {
		PAD1 = OkayButton;
		PAD2 = CancelButton;
	};
	local tooltipLines = {
		PADLSTICKUP    = CreateColor(CPAPI.HSV2RGB(270, 0.5, 1)):WrapTextInColorCode(L'Purple');
		PADLSTICKDOWN  = CreateColor(CPAPI.HSV2RGB(090, 0.5, 1)):WrapTextInColorCode(L'Green');
		PADLSTICKLEFT  = CreateColor(CPAPI.HSV2RGB(000, 0.5, 1)):WrapTextInColorCode(L'Red');
		PADLSTICKRIGHT = CreateColor(CPAPI.HSV2RGB(180, 0.5, 1)):WrapTextInColorCode(L'Cyan');
		PADRSTICKUP    = L'Increase lightness';
		PADRSTICKDOWN  = L'Decrease lightness';
		PADRSTICKLEFT  = L'Decrease opacity';
		PADRSTICKRIGHT = L'Increase opacity';
	}
	for button, control in pairs(controls) do
		control:SetText(('%s %s'):format(GetBindingText(button, '_ABBR'), control:GetText()))
	end

	-- Handle color change
	local delta, lightness, opacityInversion, oldNode = 40, 1, ColorPickerFrameMixin and 1 or -1;

	local SetColorRGB, GetColorRGB, SetOpacity, GetOpacity;
	if ColorPickerFrame.Content then
		SetColorRGB = GenerateClosure(ColorPickerFrame.Content.ColorPicker.SetColorRGB,   ColorPickerFrame.Content.ColorPicker)
		GetColorRGB = GenerateClosure(ColorPickerFrame.Content.ColorPicker.GetColorRGB,   ColorPickerFrame.Content.ColorPicker)
		SetOpacity  = GenerateClosure(ColorPickerFrame.Content.ColorPicker.SetColorAlpha, ColorPickerFrame.Content.ColorPicker)
		GetOpacity  = GenerateClosure(ColorPickerFrame.Content.ColorPicker.GetColorAlpha, ColorPickerFrame.Content.ColorPicker)
	else
		SetColorRGB = GenerateClosure(ColorPickerFrame.SetColorRGB, ColorPickerFrame)
		GetColorRGB = GenerateClosure(ColorPickerFrame.GetColorRGB, ColorPickerFrame)
		SetOpacity  = GenerateClosure(OpacitySliderFrame.SetValue,  OpacitySliderFrame)
		GetOpacity  = GenerateClosure(OpacitySliderFrame.GetValue,  OpacitySliderFrame)
	end


	local function ColorPickerStickToRGB(x, y)
		local radius, theta = CPAPI.XY2Polar(x, y)
		local deg = CPAPI.Rad2Deg(theta)
		local r, g, b = CPAPI.HSV2RGB(deg, radius, lightness)
		SetColorRGB(r, g, b)
	end

	local function ColorPickerStickSaturation(y)
		local r, g, b = GetColorRGB()
		lightness = Clamp(lightness + y / delta, 0, 1);
		-- Handle case where we're picking a shade of gray
		if (r == g and g == b) then
			SetColorRGB(lightness, lightness, lightness)
		end
	end

	local function OpacitySliderStickValue(x)
		local opacityDelta = x * opacityInversion / delta;
		local a = GetOpacity()
		SetOpacity(a + opacityDelta)
	end

	-- Scripts
	ColorPickerFrame:SetScript('OnGamePadStick', function(self, stick, x, y, len)
		if ( stick == 'Left' ) then
			ColorPickerStickToRGB(x, y)
		elseif ( stick == 'Right' and len > .1 ) then
			if (math.abs(x) > math.abs(y)) then
				OpacitySliderStickValue(x)
			else
				ColorPickerStickSaturation(y)
			end
		end
	end)
	ColorPickerFrame:SetScript('OnGamePadButtonDown', function(self, button)
		if ForwardPointerClick(self, button) then return end
		if controls[button] then
			controls[button]:Click()
		end
	end)
	ColorPickerFrame:HookScript('OnShow', function(self)
		db.Radial:ToggleFocusFrame(self, true)
		oldNode = ConsolePort:GetCursorNode()
		ConsolePort:SetCursorNodeIfActive(OkayButton, true)

		local device = db('Gamepad/Active')
		if device then
			GameTooltip:SetOwner(self, 'ANCHOR_NONE')
			GameTooltip:SetPoint('TOPLEFT', self, 'TOPRIGHT')
			GameTooltip:SetText(COLOR_PICKER)
			for button, line in db.table.spairs(tooltipLines) do
				GameTooltip:AddLine(device:GetTooltipButtonPrompt(button, line))
			end
		end
	end)
	ColorPickerFrame:HookScript('OnHide', function(self)
		RestorePointerPropagation(self)
		db.Radial:ToggleFocusFrame(self, false)
		if oldNode then
			ConsolePort:SetCursorNode(oldNode)
			oldNode = nil;
		end
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)
end

---------------------------------------------------------------
-- Convenience handler
---------------------------------------------------------------
local Handler = CPAPI.CreateEventHandler({'Frame', '$parentConvenienceHandler', ConsolePort}, {
	'MERCHANT_SHOW';
	'MERCHANT_CLOSED';
	'QUEST_AUTOCOMPLETE';
	'TRADE_SHOW';
	'TRADE_CLOSED';
})

Handler.SellJunkHelper = function(item)
	local bag, slot = item:GetBagAndSlot()
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info or info.isLocked or info.hasNoValue or info.quality ~= Enum.ItemQuality.Poor then return end
	if CPAPI.ProtectCleanupItem(bag,slot,info) then return end
	if Handler.autoSellUnlimited or (info.hyperlink and not C_Item.IsEquippableItem(info.hyperlink)) then
		if CPAPI.JournalHealth then CPAPI.JournalHealth.Attempt('junk',bag,slot,info.itemID) end
		C_Container.UseContainerItem(bag, slot)
	end
end

function Handler:MERCHANT_CLOSED()
	CPAPI.IsMerchantAvailable = nil;
end

function Handler:MERCHANT_SHOW()
	CPAPI.IsMerchantAvailable = true;
	if not db('autoSellJunk') or InCombatLockdown() or GetCursorInfo() then return end
	self.autoSellUnlimited = UnitLevel('player') >= db('autoSellJunkLevelLimit')
	CPAPI.IteratePlayerInventory(self.SellJunkHelper)
end

function Handler:TRADE_SHOW()
	CPAPI.IsTradeAvailable = true;
end

function Handler:TRADE_CLOSED()
	CPAPI.IsTradeAvailable = nil;
end

function Handler:QUEST_AUTOCOMPLETE(...)
	-- automatically show autocomplete quests
	ShowQuestComplete(...)
end


if CPAPI.IsRetailVersion and ToggleAllBags and OpenBag then
	local function openReagentBag()
		local reagentBag = Enum.BagIndex.ReagentBag
		if not InCombatLockdown() and reagentBag and IsBagOpen(0) and not IsBagOpen(reagentBag)
			and C_Container.GetContainerNumSlots(reagentBag) > 0 then
			OpenBag(reagentBag)
		end
	end
	if OpenAllBags then hooksecurefunc('OpenAllBags', openReagentBag) end
end

if CPAPI.IsRetailVersion and IsBagOpen and OpenBag and CloseAllBags then
	local combatBags = CreateFrame('Frame')
	local interrupted, internal
	local function abandon() if not internal then interrupted = nil end end
	for _, name in ipairs({'ToggleAllBags','ToggleBag','OpenBag','OpenAllBags','CloseBag','CloseAllBags','ToggleBackpack','OpenBackpack','CloseBackpack'}) do
		if type(_G[name])=='function' then hooksecurefunc(name, abandon) end
	end
	for _,event in ipairs({'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_LEAVING_WORLD','PLAYER_DEAD','BANKFRAME_OPENED','MERCHANT_SHOW'}) do combatBags:RegisterEvent(event) end
	combatBags:SetScript('OnEvent',function(_,event)
		if event=='PLAYER_REGEN_DISABLED' then
			local bags={}
			for bag=0,NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
				if IsBagOpen(bag) then bags[#bags+1]=bag end
			end
			if #bags>0 then
				internal=true
				CloseAllBags()
				internal=nil
				interrupted=bags
			end
		elseif event=='PLAYER_REGEN_ENABLED' then
			local bags=interrupted
			interrupted=nil
			if not bags or InCombatLockdown() or UnitIsDeadOrGhost('player') or GameMenuFrame:IsShown()
				or GetUIPanel and (GetUIPanel('center') or GetUIPanel('left') or GetUIPanel('doublewide')) then return end
			for _,bag in ipairs(bags) do if not IsBagOpen(bag) then OpenBag(bag) end end
		else interrupted=nil end
	end)
end
