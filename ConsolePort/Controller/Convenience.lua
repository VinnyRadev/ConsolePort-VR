---------------------------------------------------------------
-- Convenience UI modifications and hacks
---------------------------------------------------------------
local _, db, L = ...; L = db.Locale;

local previousPropagation = {}
local function RestorePointerPropagation(frame)
	local previous = previousPropagation[frame]
	if previous == nil then return end
	if InCombatLockdown() then
		db:RunSafeKey(frame, RestorePointerPropagation, frame)
		return
	end
	previousPropagation[frame] = nil
	if frame:GetPropagateKeyboardInput() then frame:SetPropagateKeyboardInput(previous) end
end

local function AllowPropagation(frame)
	if not InCombatLockdown() and previousPropagation[frame] == nil then
		previousPropagation[frame] = frame:GetPropagateKeyboardInput()
		frame:SetPropagateKeyboardInput(true)
	end
end

local function ForwardPointerClick(frame, button)
	if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and db.Gamepad.IsPointerClickChord and db.Gamepad:IsPointerClickChord(button) then
		AllowPropagation(frame)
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
		local binding = GetBindingFromClick(button)
		if self == CinematicFrame then
			if CinematicFrame_OnGamePadButtonDown then
				if InputUtil and InputUtil.IsGamepadUIEnabled() then
					if GamepadMode.IsBindingGroupActive(self.binding) or button == GAMEPAD_MENU_RIGHT or button == GAMEPAD_FACE_RIGHT then return end
				elseif binding == 'TOGGLEGAMEMENU' then
					return
				end
			end
			if not self.isRealCinematic then
				if IsInCinematicScene() then
					if not CanCancelScene() then return end
				elseif not CanExitVehicle() then return end
			end
		end
		if controls.PAD1 and controls.PAD2 then
			controls.PAD1:SetText(('%s %s'):format(GetBindingText('PAD1', '_ABBR'), YES))
			controls.PAD2:SetText(('%s %s'):format(GetBindingText('PAD2', '_ABBR'), NO))
		end

		if controls[button] then
			if not controls[button]:IsVisible() then
				(self.CloseDialog or self.closeDialog):Show()
				return
			end
			if self == CinematicFrame then
				CPAPI.LastCinematicPad = { at = GetTime(), button = button, confirmVisible = controls[button]:IsVisible() }
			end
			controls[button]:Click()
		elseif ( binding == 'SCREENSHOT' or binding == 'TOGGLEMUSIC' or binding == 'TOGGLESOUND' ) then
			AllowPropagation(self)
		else
			(self.CloseDialog or self.closeDialog):Show()
		end
	end

	for frame, controls in pairs(MovieControls) do
		if frame then
			frame:HookScript('OnGamePadButtonDown', GenerateClosure(MovieOnGamePadButtonDown, controls))
			frame:HookScript('OnHide', RestorePointerPropagation)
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
	'MERCHANT_UPDATE';
	'MERCHANT_CLOSED';
	'QUEST_AUTOCOMPLETE';
	'TRADE_SHOW';
	'TRADE_CLOSED';
})

-- One transaction per merchant visit. Never retry a dispatched stack.
local sale,visited,window
function CPAPI.MerchantSalePending() return sale~=nil or window and window.waiting end
local saleEvents={'BAG_UPDATE_DELAYED','PLAYER_MONEY','ITEM_LOCK_CHANGED','GET_ITEM_INFO_RECEIVED','PLAYER_REGEN_DISABLED','PLAYER_LEAVING_WORLD'}
local function saleNote(key,phase,a,b,extra)
	if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,key,phase,a,b,extra) end
end
local function vendor()
	return CPAPI.IsMerchantAvailable and db('autoSellJunk') and not InCombatLockdown()
		and not GetCursorInfo() and not (CPAPI.ServiceOnly and CPAPI.ServiceOnly('Vendor'))
		and MerchantFrame and MerchantFrame:IsShown() and (not MerchantFrame.selectedTab or MerchantFrame.selectedTab==1)
		and (not InRepairMode or not InRepairMode())
end
local function excluded(bag)
	local api=C_Container
	if bag==0 then return api.GetBackpackSellJunkDisabled and api.GetBackpackSellJunkDisabled() end
	local flag=Enum.BagSlotFlags and Enum.BagSlotFlags.ExcludeJunkSell
	return flag and api.GetBagSlotFlag and api.GetBagSlotFlag(bag,flag)
end
local function identity(bag,slot)
	return CPAPI.Scrub(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag,slot)))
end
local function eligible(bag,slot,info)
	if not info or info.hasNoValue or info.quality~=Enum.ItemQuality.Poor or excluded(bag) then return end
	local link=info.hyperlink
	if info.isLocked or not link then return nil,true end
	local name,_,_,_,_,_,_,_,_,_,price=C_Item.GetItemInfo(link)
	if not name then return nil,true end
	if CPAPI.ProtectCleanupItem(bag,slot,info) then return end
	if UnitLevel('player')<db('autoSellJunkLevelLimit') and C_Item.IsEquippableItem(link) then return end
	price=CPAPI.Scrub(price)
	if price and price>0 then return price end
end
local function inventory(fn)
	for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
		for slot=1,C_Container.GetContainerNumSlots(bag) do
			local info=C_Container.GetContainerItemInfo(bag,slot)
			if info then fn(bag,slot,info) end
		end
	end
end
local function finishSale(reason)
	local s=sale
	if not s then return end
	sale=nil
	if CPAPI.AfterMerchantSale and reason~='closed' and reason~='interrupted' then local owner=window;RunNextFrame(function() if owner and owner==window then CPAPI.AfterMerchantSale() end end) end
	if s.timer then s.timer:Cancel() end
	for _,event in ipairs(saleEvents) do Handler:UnregisterEvent(event) end
	local verified=s.sent>0 and s.sent==s.gone and s.gold==GetMoney()-s.start and not s.bulk and (not reason or reason=='skipped')
	local status=verified and 'observed' or reason or 'unverified'
	if s.bulk or s.sent>(s.nativeCount or 0) then
		saleNote(s.bulk and 'junkNative' or 'junkCustom',status,s.sent-(s.nativeCount or 0),s.gone-(s.nativeCount or 0),'visit ended')
	end
	saleNote('junkResult',status,s.sent,s.gone,('units=%d copper=%s excluded=%d'):format(s.units,verified and s.gold or '?',s.skip))
	if verified then
		print(('ConsolePort VR • Sold %d junk items for %s.'):format(s.units,GetMoneyString(s.gold)))
	elseif s.sent>0 then
		print('ConsolePort VR • Junk sale incomplete or unverified. Check your bags and buyback.')
	end
end
local function request(s,t)
	t.sent=true
	s.offered[t.guid]=true
	s.sent=s.sent+1
	if CPAPI.JournalHealth then pcall(CPAPI.JournalHealth.Attempt,'junk',t.bag,t.slot,t.id) end
end
-- The native operation cannot exclude individual stacks. Vet the entire
-- batch against the existing protections before authorizing a bulk sale.
local function collectSale(s,native)
	local units=0
	inventory(function(bag,slot,info)
		if info.quality==nil then native=false end
		if info.quality~=Enum.ItemQuality.Poor or info.hasNoValue then return end
		local guid=identity(bag,slot)
		local price,loading=eligible(bag,slot,info)
		if not guid or not info.itemID or not info.stackCount or not (price or loading) then
			native=false;s.skip=s.skip+1;return
		end
		if loading then native=false end
		units=units+info.stackCount
		if s.offered[guid] then return end
		s.ids[info.itemID]=true
		s.items[#s.items+1]={bag=bag,slot=slot,id=info.itemID,guid=guid,count=info.stackCount,price=price}
	end)
	local total=native and C_MerchantFrame.GetNumJunkItems()
	return native and #s.items>0 and (total==#s.items or total==units)
end
local function dispatchJunk(s,api)
	local click,confirmed=MerchantFrame_OnSellAllJunkButtonClicked,MerchantFrame_OnSellAllJunkButtonConfirmed
	if click and confirmed and StaticPopup_FindVisible and StaticPopup_Visible and SELL_ALL_JUNK_ITEMS_POPUP then
		local popup='GENERIC_CONFIRMATION'
		-- Generic confirmations allow multiple instances. A lookup without
		-- data ignores them. Check for an existing owner before opening one.
		local _,existing=StaticPopup_Visible(popup)
		if existing then return false,'another confirmation open' end
		click()
		local _,dialog=StaticPopup_Visible(popup)
		if not dialog or dialog:IsForbidden() or not dialog:IsShown() or dialog.which~=popup then return false,'no owned dialog' end
		local data=dialog.data
		local button=dialog.GetButton1 and dialog:GetButton1()
		if type(data)~='table' or data.callback~=confirmed or data.text~=SELL_ALL_JUNK_ITEMS_POPUP
			or not button or button:IsForbidden() or button:IsProtected() or not button:IsVisible() or not button:IsEnabled()
			or not button.Click or not vendor() or sale~=s or dialog.data~=data or StaticPopup_FindVisible(popup,data)~=dialog then
			return false,'unrelated or unavailable confirmation'
		end
		saleNote('junkConfirmation','requested',#s.items,nil,'verified native dialog')
		for _,t in ipairs(s.items) do request(s,t) end
		-- Dispatch the exact displayed native dialog, never a generic simulated button.
		if StaticPopup_OnClick then StaticPopup_OnClick(dialog,1) else button:Click('LeftButton') end
		saleNote('junkConfirmation',dialog:IsShown() and 'unverified' or 'observed',#s.items,nil,'dialog visibility only')
	else
		saleNote('junkConfirmation','unverified',#s.items,nil,'direct native API without popup')
		for _,t in ipairs(s.items) do request(s,t) end
		api.SellAllJunkItems()
	end
	return true
end
local function processSale(s)
	if sale~=s then return end
	if not vendor() then return finishSale('interrupted') end
	local wait=false
	for _,t in ipairs(s.items) do
		if not t.sent and not t.skip then
			local info=C_Container.GetContainerItemInfo(t.bag,t.slot)
			if info and info.itemID==t.id and info.stackCount==t.count and identity(t.bag,t.slot)==t.guid then
				local price,loading=eligible(t.bag,t.slot,info)
				if loading then wait=true
				elseif price and (not t.price or price==t.price) then
					if not vendor() or sale~=s then return finishSale('interrupted') end
					t.price=price
					request(s,t)
					local ok=pcall(C_Container.UseContainerItem,t.bag,t.slot)
					if s.sent==(s.nativeCount or 0)+1 then saleNote('junkCustom','requested',t.id,nil,'individual, awaiting bags and money') end
					if not ok then saleNote('junkRoute','rejected',t.id,nil,'single');return finishSale('rejected') end
				else t.skip=true end
			else t.skip=true end
			if t.skip then s.skip=s.skip+1 end
		end
	end
	if s.sent>0 then
		local still={}
		inventory(function(bag,slot,info)
			if s.ids[info.itemID] then
				local guid=identity(bag,slot)
				if guid then still[guid]=true else still.unknown=true end
			end
		end)
		if still.unknown then return end
		s.gone,s.gold,s.units=0,0,0
		for _,t in ipairs(s.items) do
			if t.sent and not still[t.guid] then
				s.gone,s.gold,s.units=s.gone+1,s.gold+t.price*t.count,s.units+t.count
			end
		end
		if s.sent~=s.gone or s.gold~=GetMoney()-s.start then return end
		if s.bulk then
			s.bulk=false
			s.nativeCount=s.sent
			saleNote('junkNative','observed',s.sent,s.gone,'all batch GUIDs absent and exact proceeds')
			-- One fresh eligibility pass, after both receipts. Keep the original
			-- identities so a moved or already requested stack cannot be sold twice.
			collectSale(s,false)
			local remaining=#s.items-s.nativeCount
			saleNote('junkRemaining','observed',remaining,s.skip,'candidates before final slot check')
			if remaining>0 then return processSale(s) end
		end
	end
	if not wait then finishSale('skipped') end
end
local function reconcile()
	local s=sale
	if not s or s.queued then return end
	s.queued=true
	RunNextFrame(function()
		s.queued=nil
		if s==sale and not pcall(processSale,s) then finishSale('incomplete') end
	end)
end
Handler.BAG_UPDATE_DELAYED=reconcile
local function individualChanged()
	if sale and not sale.bulk then reconcile() end
end
Handler.GET_ITEM_INFO_RECEIVED=individualChanged
Handler.PLAYER_MONEY=reconcile
Handler.ITEM_LOCK_CHANGED=individualChanged
function Handler:PLAYER_REGEN_DISABLED() finishSale('interrupted') end
function Handler:PLAYER_LEAVING_WORLD() self:MERCHANT_CLOSED() end
function Handler:MERCHANT_CLOSED()
	CPAPI.IsMerchantAvailable,visited,window=nil,nil,nil
	finishSale('closed')
end
local function startSale()
	if visited or not vendor() then return end
	visited=true
	local s={items={},ids={},offered={},skip=0,sent=0,gone=0,units=0,gold=0,start=GetMoney()}
	local api=C_MerchantFrame
	local available=api and api.IsSellAllJunkEnabled and api.GetNumJunkItems and api.SellAllJunkItems and api.IsSellAllJunkEnabled()
	s.bulk=collectSale(s,available)
	saleNote('junkRoute',s.bulk and 'native' or 'individual',#s.items,s.skip,available and 'bulk available, checked safeguards' or 'native unavailable')
	if #s.items==0 then saleNote('junkResult','ineligible',0,s.skip,'no eligible stacks');return end
 if not vendor() then saleNote('junkResult','unverified',#s.items,nil,'merchant changed');return end
	sale=s
	for _,event in ipairs(saleEvents) do if CPAPI.IsEventValid(event) then Handler:RegisterEvent(event) end end
	s.timer=C_Timer.NewTimer(5,function() if s==sale then finishSale('incomplete') end end)
	if s.bulk then
		local ok,sent,reason=pcall(dispatchJunk,s,api)
		if s~=sale then return end
		if not ok or not sent then
			saleNote('junkConfirmation','rejected',s.sent,nil,reason or 'native call failed')
			return finishSale('rejected')
		end
		saleNote('junkNative','requested',s.sent,nil,'awaiting bags and money')
	else
		processSale(s)
	end
end
function Handler:MERCHANT_SHOW()
 CPAPI.IsMerchantAvailable=true
 if not MerchantFrame then return end
 if not window then window={} end
 if visited or sale then return end
 if not MerchantFrame:IsShown() then
  if not window.checked then
   local visit=window
   visit.checked,visit.waiting=true,true
   RunNextFrame(function()
    if window~=visit or not visit.waiting then return end
    if MerchantFrame:IsShown() then
     self:MERCHANT_SHOW()
    elseif db('autoSellJunk') then saleNote('junkRoute','unverified',nil,nil,'waiting for merchant') end
   end)
  end
  return
 end
 local delayed=window.waiting and window
 window.waiting=nil
 if CPAPI.MerchantWindowReady and not CPAPI.MerchantWindowReady() then return end
 if CPAPI.ServiceOnly and CPAPI.ServiceOnly('Vendor') then return end
	if not pcall(startSale) then
		saleNote('junkRoute','rejected',nil,nil,'inventory or merchant unavailable')
		finishSale('incomplete')
	end
 if delayed and delayed==window and not sale and CPAPI.AfterMerchantSale then CPAPI.AfterMerchantSale() end
end

function Handler:MERCHANT_UPDATE()
	if CPAPI.IsMerchantAvailable and not visited and not sale then self:MERCHANT_SHOW() end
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


if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and ToggleAllBags and OpenBag and IsBagOpen
	and Enum and Enum.BagIndex and C_Container and C_Container.GetContainerNumSlots then
	local function openReagentBag()
		local reagentBag = Enum.BagIndex.ReagentBag
		if not InCombatLockdown() and reagentBag and (not CPAPI.IsCamelotVersion or reagentBag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or -1))
			and IsBagOpen(0) and not IsBagOpen(reagentBag)
			and C_Container.GetContainerNumSlots(reagentBag) > 0 then
			OpenBag(reagentBag)
		end
	end
	if OpenAllBags then hooksecurefunc('OpenAllBags', openReagentBag) end
end

if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and IsBagOpen and OpenBag and CloseAllBags and (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS) then
	local combatBags = CreateFrame('Frame')
	local interrupted, internal
	local function observeBags(bags,open)
		if not CPAPI.JournalCheckpoint then return end
		local expected=open and 'previously open bags' or 'closed bags'
		for _,bag in ipairs(bags) do
			if (not not IsBagOpen(bag))~=open then
				return CPAPI.JournalCheckpoint('combatBags','incomplete',expected,bag)
			end
		end
		CPAPI.JournalCheckpoint('combatBags','observed',expected,#bags)
	end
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
				observeBags(bags,false)
			end
		elseif event=='PLAYER_REGEN_ENABLED' then
			local bags=interrupted
			interrupted=nil
			if not bags or InCombatLockdown() or UnitIsDeadOrGhost('player') or GameMenuFrame:IsShown()
				or GetUIPanel and (GetUIPanel('center') or GetUIPanel('left') or GetUIPanel('doublewide')) then return end
			for _,bag in ipairs(bags) do if not IsBagOpen(bag) then OpenBag(bag) end end
			observeBags(bags,true)
		else interrupted=nil end
	end)
end

-- Learned ranks. A book refresh alone never authorizes assignment changes.
if CPAPI.IsCamelotVersion and C_SpellBook and C_SpellBook.IsSpellBookItemLowRank and
	C_ActionBar and C_ActionBar.IsHighestSpellRank and C_ActionBar.FindSpellActionButtons and
	C_Spell and C_Spell.PickupSpell and PlaceAction and GetActionInfo then
	local book,bar=C_SpellBook,C_ActionBar
	local player=Enum.SpellBookSpellBank.Player
	local enabled,known,batch,scheduled,expiry
	local function note(key,state,a,b,extra)
		if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,key,state,a,b,extra) end
	end
	local function readBook()
		local index={top={},byID={}}
		for line=1,book.GetNumSpellBookSkillLines() do
			local skill=book.GetSpellBookSkillLineInfo(line)
			if skill and not skill.isGuild and (skill.offSpecID or 0)==0 then
				for pos=skill.itemIndexOffset+1,skill.itemIndexOffset+skill.numSpellBookItems do
					local s=book.GetSpellBookItemInfo(pos,player)
					if s and s.itemType==Enum.SpellBookItemType.Spell and not s.isPassive and not s.isOffSpec
						and s.actionID==s.spellID and s.iconID and s.iconID>0 and s.name and s.name~='' then
						local id=s.actionID
						local rank=tonumber((s.subName or ''):match('^%D*(%d+)%D*$'))
						if not rank and (s.subName or '')=='' then index.incomplete=true end
						if rank and book.IsSpellKnown(id,player) then
							local key=line..':'..s.iconID..':'..s.name
							local item={line=line,id=id,key=key,rank=rank,low=book.IsSpellBookItemLowRank(pos,player)}
							index.byID[id]=item
							if item.low==false and bar.IsHighestSpellRank(id) then
								if index.top[key]~=nil then index.top[key]=false else index.top[key]=item end
							end
						end
					end
				end
			end
		end
		return index
	end
	local function assigned(slot,id)
		local kind,current=CPAPI.Scrub(GetActionInfo(slot))
		return kind=='spell' and current==id
	end
	local function snapshot(previous)
		local targets={}
		-- Snapshot the ordinary spell slots once per learned batch. The indexed lookup
	-- can omit inactive native pages during the spellbook refresh.
	local limit=NUM_ACTIONBAR_PAGES and NUM_ACTIONBAR_BUTTONS and NUM_ACTIONBAR_PAGES*NUM_ACTIONBAR_BUTTONS or 0
	if limit>0 then
		local pages=math.max(limit,8*NUM_ACTIONBAR_BUTTONS)
		for slot=1,pages do
			local kind,id=CPAPI.Scrub(GetActionInfo(slot))
			local rank=kind=='spell' and previous.byID[id]
			if rank and previous.top[rank.key]==rank then targets[slot]={id=id,slot=slot} end
		end
	end
		for _,old in pairs(previous.top) do
			if old then
				for _,slot in ipairs(bar.FindSpellActionButtons(old.id) or {}) do
					if not targets[slot] and assigned(slot,old.id) then targets[slot]={id=old.id,slot=slot} end
				end
			end
		end
		if CPAPI.RankSets then
			local data,shared=CPAPI.RankSets()
			local function capture(sets)
				for k,set in pairs(sets or {}) do
					for i,entry in ipairs(set) do
						local id=entry.type=='spell' and tonumber(entry.spell)
						if id and previous.byID[id] then
							targets[entry]={id=id,entry=entry,set=set,key=k,index=i,sets=sets,link=entry.link}
						end
					end
				end
			end
			capture(data);capture(shared)
		end
		return targets
	end
	local function place(t,id)
		local function swap()
			C_Spell.PickupSpell(id)
			local kind,_,_,held=GetCursorInfo()
			if kind=='spell' and held==id and not InCombatLockdown() and assigned(t.slot,t.id) then
				PlaceAction(t.slot)
			end
		end
		if GetCursorInfo() or not assigned(t.slot,t.id) then return end
		local ok=pcall(swap)
		local kind,_,_,held=GetCursorInfo()
		if kind=='spell' and (held==id or held==t.id) then ClearCursor() end
		local updated=assigned(t.slot,id)
		note('rankApply',updated and 'observed' or ok and 'mismatch' or 'rejected',t.id,id,'slot '..t.slot)
		return updated
	end
	local function update()
		if not enabled then return end
		if batch and (InCombatLockdown() or GetCursorInfo()) then
			note('rankApply','deferred',nil,nil,'combat or cursor')
			return
		end
		local now=readBook()
		if not batch then known=now;return end
		local pending=batch
		local count,rings,waiting=0,0,false
		for id,line in pairs(pending.ids) do
			local new=now.byID[id]
			local old=new and known.top[new.key]
			local prev=old and now.byID[old.id]
			if not new or old and not prev then
				waiting=true
			elseif new.line==line and old and not known.byID[id] and now.top[new.key]==new
				and prev.key==new.key and prev.rank==old.rank and prev.low==true and new.rank>old.rank then
				note('rankBook','learned',old.id,id,'previous highest only')
				for key,t in pairs(pending.targets) do
					if t.id==old.id then
						pending.targets[key]=nil
						if t.slot then
							if assigned(t.slot,id) then note('rankApply','native',old.id,id,t.slot)
							elseif not assigned(t.slot,old.id) then note('rankApply','edited',old.id,id,t.slot)
							elseif place(t,id) then count=count+1 end
						elseif CPAPI.RankSets then
							local data,shared=CPAPI.RankSets()
							local e=t.entry
							if (data==t.sets or shared==t.sets) and t.sets[t.key]==t.set and t.set[t.index]==e
								and e.type=='spell' and tonumber(e.spell)==old.id and e.link==t.link then
								e.spell,e.link=id,C_Spell.GetSpellLink(id)
								if t.set[t.index].spell==id then rings=rings+1 end
							else note('rankApply','edited',old.id,id,'ring') end
						end
					end
				end
				pending.ids[id]=nil
			else
				note('rankBook','preserved',old and old.id,id,'first, lower, ambiguous or superseded')
				pending.ids[id]=nil
			end
		end
		if not waiting then known,batch=now,nil
		else
			note('rankBook','unverified',nil,nil,'awaiting native metadata')
			if not expiry then expiry=C_Timer.NewTimer(30,function()
				expiry=nil
				if batch==pending and not InCombatLockdown() and not GetCursorInfo() then
					batch,known=nil,now;note('rankBook','incomplete',nil,nil,'metadata expired')
				end
			end) end
		end
		if rings>0 then
			CPAPI.RankSets(true)
			note('rankApply','stored',rings,nil,'ring entries read back, secure refresh requested')
		end
		if count+rings>0 then print(('ConsolePort VR • Spell ranks upgraded in %d action slots and %d ring entries.'):format(count,rings)) end
	end
	local function cancel()
		if expiry then expiry:Cancel();expiry=nil end
	end
	local function queue()
		if not enabled or scheduled then return end
		scheduled=true
		RunNextFrame(function()
			scheduled=nil
			if not pcall(update) then batch,known=nil,nil;note('rankApply','rejected',nil,nil,'refresh stopped') end
			if not batch then cancel() end
		end)
	end
	function Handler:LEARNED_SPELL_IN_SKILL_LINE(id,line,guild)
		if guild or not enabled or not known or not id or not line or known.byID[id] then return end
		if not batch then
			local ok,targets=pcall(snapshot,known)
			if not ok then note('rankBook','unverified',id,nil,'slot snapshot unavailable');return end
			batch={ids={},targets=targets}
			note('rankBook','snapshot',id,line,'lower assignments excluded')
		end
		batch.ids[id]=line
		note('rankBook','requested',id,line,'learning event')
		queue()
	end
	Handler.SPELLS_CHANGED=queue
	function Handler:SPELL_TEXT_UPDATE() if batch or not known or known.incomplete then queue() end end
	function Handler:CURSOR_CHANGED() if batch and not GetCursorInfo() then queue() end end
	function Handler:PLAYER_REGEN_ENABLED() if batch then queue() end end
	function Handler:PLAYER_ENTERING_WORLD() cancel();batch,known=nil,nil;queue() end
	local function configure()
		cancel()
		enabled=db('autoUpgradeSpellRanks')
		batch,known=nil,nil
		for _,event in ipairs({'LEARNED_SPELL_IN_SKILL_LINE','SPELLS_CHANGED','SPELL_TEXT_UPDATE','CURSOR_CHANGED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD'}) do
			if CPAPI.IsEventValid(event) then
				if enabled then Handler:RegisterEvent(event) else Handler:UnregisterEvent(event) end
			end
		end
		queue()
	end
	db:RegisterCallback('OnDataLoaded',configure)
	db:RegisterCallback('Settings/autoUpgradeSpellRanks',configure)
end
