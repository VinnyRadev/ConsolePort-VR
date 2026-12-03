local env, db = CPAPI.GetEnv(...)
local UIHandle, Input, FadeIn = db.UIHandle, db.Input, db.Alpha.FadeIn;
local LootFrame = Mixin(CPAPI.EventHandler(ConsolePortLootFrame, {
	'LOOT_OPENED';
	'LOOT_CLOSED';
	'LOOT_READY';
	'LOOT_SLOT_CLEARED';
	'LOOT_SLOT_CHANGED';
	'OPEN_MASTER_LOOT_LIST';
	'UPDATE_MASTER_LOOT_LIST';
	'PLAYER_REGEN_DISABLED';
}), CPFocusPoolMixin, CPPropagationMixin)

---------------------------------------------------------------
-- Events
---------------------------------------------------------------
function LootFrame:LOOT_SLOT_CLEARED(slot)
	if self.requests then self.requests[slot]=nil end
	if self.capacityRetries then self.capacityRetries[slot]=nil end
	if self:IsShown() then
		self:UpdateItems(false, slot)
	end
end

function LootFrame:LOOT_SLOT_CHANGED()
	if self:IsShown() then
		self:UpdateItems(false)
	end
end

function LootFrame:LOOT_READY(autoLoot)
	if (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.retailFastLoot) and autoLoot and db('retailFastLoot') and not self.fastLootAttempted
		and not InCombatLockdown() and not env.nativeLootFallback and GetNumLootItems() > 0 then
		self.fastLootAttempted = true
		local visit = self.lootRevision
		self:LootAllItems()
		if visit ~= self.lootRevision then return end
	end
	self:LOOT_SLOT_CHANGED()
end

-- A wrapped reward hover can stop the native outro without a matching leave.
-- Check once per pooled display. Real hover and container-managed outros
-- remain under Blizzard control, including the native release/queue callback.
if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and AlertFrame_ShowNewAlert and AlertFrame_ResumeOutAnimation then
	local tickets = setmetatable({}, {__mode = 'k'})
	hooksecurefunc('AlertFrame_ShowNewAlert', function(alert)
		db.Alpha.AdaptRewardDuration(alert)
		if not CPAPI.IsRetailVersion then return end
		local ticket = (tickets[alert] or 0) + 1
		tickets[alert] = ticket
		if not alert.queue or not alert.waitAndAnimOut or not alert:ManagesOwnOutroAnimation() then return end
		C_Timer.After(math.max(12, (alert.duration or 4) + 2), function()
			if tickets[alert] == ticket and alert:IsVisible() and not alert:IsMouseOver()
				and alert:ManagesOwnOutroAnimation() and not alert.waitAndAnimOut:IsPlaying() then
				AlertFrame_ResumeOutAnimation(alert)
			end
		end)
	end)
end

function LootFrame:LOOT_OPENED(autoLoot, isFromItem)
	local visit = self.lootRevision
	if autoLoot and not self.fastLootAttempted and not InCombatLockdown() and not env.nativeLootFallback then
		if (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.retailFastLoot) and GetNumLootItems() > 0 then self.fastLootAttempted = true end
		self:LootAllItems()
		if visit ~= self.lootRevision then return end
	end
	if isFromItem then
		PlaySound(SOUNDKIT.UI_CONTAINER_ITEM_OPEN)
	end
	if self:UpdateItems(true) then
		self:Show()
	elseif not InCombatLockdown() and not env.nativeLootFallback then
		CloseLoot()
	end
end

function LootFrame:LOOT_CLOSED()
	self.lootRevision = (self.lootRevision or 0) + 1
	self.fastLootAttempted, self.requests, self.capacityRetries = nil, nil, nil
	self:Hide()
end

function LootFrame:OPEN_MASTER_LOOT_LIST()
	MasterLooterFrame_Show(self.focusIndex)
end

function LootFrame:UPDATE_MASTER_LOOT_LIST()
	MasterLooterFrame_UpdatePlayers()
end

function LootFrame:PLAYER_REGEN_DISABLED()
	self:SetPropagation(false)
end

---------------------------------------------------------------
-- Script handlers
---------------------------------------------------------------
function LootFrame:OnLoad()
	CPFocusPoolMixin.OnLoad(self)
	self:CreateFramePool('Button', 'CPWorldButtonTemplate', env.LootButtonMixin)
	self:SetScript('OnGamePadButtonDown', self.OnGamePadButtonDown)

	self:SetClampedToScreen(true)
	self:EnableMouseWheel(true)
	self:SetScript('OnMouseWheel',function(frame,delta) frame:UpdateFocus((frame.focusIndex or 1)-delta) end)
	self.Header.Text:SetText(LOOT)
	self.Header:SetDurationMultiplier(.5)
end

function LootFrame:OnShow()
	self.Header.HeaderOpenAnim:Stop()
	self.Header.HeaderOpenAnim:Play()

	if InCombatLockdown() then
		-- Use the dedicated loot controls while the interface cursor is combat-locked.
		self.openedInCombat = true;
		ConsolePort:SetCursorObstructor(self, true)
		self:SetHints()
	elseif ConsolePort:IsCursorActive() then
		ConsolePort:AddInterfaceCursorFrame(self)
		ConsolePort:SetCursorNode(self:GetFocusWidget())
	else
		self:SetHints()
	end
end

function LootFrame:OnHide()
	self.firstRow = nil
	self:ReleaseAll()
	self.Header.HeaderOpenAnim:Finish()
	self:ClearHints()
	ConsolePort:RemoveInterfaceCursorFrame(self)
	if self.openedInCombat then
		self.openedInCombat = nil;
		ConsolePort:SetCursorObstructor(self, false)
	end
end

local suspendedEvents
function LootFrame:OnDataLoaded()
	local native = _G.LootFrame
	if db('useCustomLootFrame') and not env.nativeLootFallback and not CPAPI.IsNativeNavigationActive() then
		if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and not suspendedEvents then
			-- Mainline manages its slot events itself when the window shows or hides.
			suspendedEvents = {}
			for _, event in ipairs({'LOOT_OPENED', 'LOOT_CLOSED'}) do
				if native:IsEventRegistered(event) then
					suspendedEvents[#suspendedEvents+1] = event
					native:UnregisterEvent(event)
				end
			end
		end
		CPAPI.DisableFrame(native, not (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion))
		CPAPI.RegisterFrameForEvents(self, self.Events)
	else
		self:Hide()
		local restoreEvents = self.Events
		if CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion then restoreEvents = suspendedEvents end
		CPAPI.EnableFrame(native, restoreEvents)
		suspendedEvents = nil
		self:UnregisterAllEvents()
	end
	return CPAPI.KeepMeForLater;
end

function LootFrame:SetHints()
	UIHandle:SetHintFocus(self)
	UIHandle:AddHint('PAD1', LOOT)
	UIHandle:AddHint('PAD3', ALL)
	UIHandle:AddHint('PAD2', CLOSE)
end

function LootFrame:ClearHints()
	if UIHandle:IsHintFocus(self) then
		UIHandle:HideHintBar()
	end
	UIHandle:ClearHintsForFrame(self)
end

function LootFrame:OnCursorShow()
	if not self:IsShown() then return end;
	ConsolePort:AddInterfaceCursorFrame(self)
	self:ClearHints()
end

function LootFrame:OnCursorHide()
	if not self:IsShown() then return end;
	self:SetHints()
end

function LootFrame:OnGamePadButtonDown(button)
	if CPAPI.IsRetailVersion and db.Gamepad:IsPointerClickChord(button) then
		return self:SetPropagation(true)
	end
	if env.HandleCleanupButton and env:HandleCleanupButton(button) then
		self:SetPropagation(false)
		return
	end
	if Input:IsOverrideActive(CPAPI.CreateKeyChord(button)) then
		return self:SetPropagation(true)
	end
	self:SetPropagation(false)

	if (button == 'PAD1') then
		local lootSlot = self:GetFocusWidget()
		if lootSlot then
			lootSlot:OnClick()
		end
	elseif (button == 'PAD3') then
		self:LootAllItems()
	elseif (button == 'PADDDOWN') then
		self:UpdateFocus((self.focusIndex or 1) + 1)
	elseif (button == 'PADDUP') then
		self:UpdateFocus((self.focusIndex or 1) - 1)
	elseif (self.CloseOnButton[button]) then
		self:Close()
	end
end

CPAPI.Specialize(LootFrame, {
	focusIndex = 1;
	CloseOnButton = {
		PAD2 = true;
		PADBACK = true;
		PADSYSTEM = true;
		PADSOCIAL = true;
		PADFORWARD = true;
	};
})

db:RegisterCallback('OnCursorShow', LootFrame.OnCursorShow, LootFrame)
db:RegisterCallback('OnCursorHide', LootFrame.OnCursorHide, LootFrame)
if CPAPI.IsCamelotVersion then db:RegisterSafeCallback('OnNativeNavigationChanged', LootFrame.OnDataLoaded, LootFrame) end
db:RegisterSafeCallback('Settings/useCustomLootFrame', LootFrame.OnDataLoaded, LootFrame)

if CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion then
	local guard = CreateFrame('Frame')
	local fallbackPending
	local function restoreFallback()
		if fallbackPending and not InCombatLockdown() then
			fallbackPending = nil
			LootFrame:OnDataLoaded()
		end
	end
	local function blocked(_, event, addon, action)
		if event == 'PLAYER_REGEN_ENABLED' then
			if env.nativeLootFallback then
				restoreFallback()
			elseif LootFrame.openedInCombat and not InCombatLockdown() then
				LootFrame.openedInCombat = nil
				ConsolePort:SetCursorObstructor(LootFrame, false)
				if LootFrame:IsShown() then ConsolePort:AddInterfaceCursorFrame(LootFrame) end
			end
			return
		end
		addon, action = CPAPI.Scrub(addon), CPAPI.Scrub(action)
		if env.nativeLootFallback or type(addon) ~= 'string' or not addon:match('^ConsolePort')
			or type(action) ~= 'string' or not (action:find('LootSlot', 1, true) or action:find('CloseLoot', 1, true)) then return end
		env.nativeLootFallback = true
		fallbackPending = true
		print('ConsolePort VR: WoW blocked a loot action. Using the Blizzard loot window for this session.')
		RunNextFrame(restoreFallback)
	end
	guard:SetScript('OnEvent', blocked)
	for _, event in ipairs({'ADDON_ACTION_BLOCKED','ADDON_ACTION_FORBIDDEN','PLAYER_REGEN_ENABLED'}) do
		if CPAPI.IsEventValid(event) then guard:RegisterEvent(event) end
	end
end

---------------------------------------------------------------
-- Content handling
---------------------------------------------------------------
function LootFrame:UpdateItems(fadeOnShow, clearedSlot)
	self.layoutCount=nil
	self:ReleaseAll()

	local count = 1;
	for i = 1, GetNumLootItems() do
		if i ~= clearedSlot and LootSlotHasItem(i) then
			local button, newObj = self:TryAcquireRegistered(count)
			if newObj then
				button:OnLoad()
			end

			button:SetID(i)
			button:Show()
			button:Update()

			if fadeOnShow then
				FadeIn(button, 0.3, 0, 1)
			end

			button.listIndex=count
			count=count+1
		end
	end

	local numActive = self:GetNumActive()
	if ( numActive < 1 ) then
		self:Hide()
		return false;
	end

	-- UpdateFocus lays out the visible window.
	self:UpdateFocus(self.focusIndex)
	return true;
end

function LootFrame:Close()
	self:Hide()
	CloseLoot()
end

function LootFrame:LayoutRows(selected, peek)
	local limit = math.max(1, math.min(9, math.floor((UIParent:GetHeight()-150)/52)))
	local total = self:GetNumActive()
	local first = Clamp(self.firstRow or 1, math.max(1,selected-limit+1),math.min(selected,math.max(1,total-limit+1)))
	if peek and limit>2 then
		if selected==first and first>1 then first=first-1
		elseif selected==first+limit-1 and selected<total then first=first+1 end
	end
	if self.firstRow==first and self.layoutCount==total and self.layoutLimit==limit then return end
	self.firstRow,self.layoutCount,self.layoutLimit=first,total,limit
	local previous
	for i=1,total do
		local row=self:GetObjectByIndex(i)
		local visible=i>=first and i<first+limit
		row:SetShown(visible)
		if visible then
			row:ClearAllPoints()
			if previous then row:SetPoint('TOPRIGHT',previous.NameFrame,'BOTTOMLEFT',36,-4)
			else row:SetPoint('TOPLEFT',0,-8) end
			previous=row
		end
	end
	local height=math.min(total,limit)*52
	if self.targetHeight~=height then self.targetHeight=height;self:AdjustHeight(height) end
end

function LootFrame:UpdateFocus(index)
	local selected = Clamp(index or 1, 1, self:GetNumActive())
	self:LayoutRows(selected)
	local newObj, oldObj = self:SetFocusByIndex(selected)
	if oldObj then oldObj:OnLeave() end
	if newObj then newObj:OnEnter() end
end

function LootFrame:AdjustHeight(newHeight)
	self:SetScript('OnUpdate', function(self)
		local height = self:GetHeight() or 0;
		local diff = newHeight - height;
		if abs(newHeight - height) < 0.5 then
			self:SetHeight(newHeight)
			self:SetScript('OnUpdate', nil)
		else
			self:SetHeight(height + ( diff / 5 ) )
		end
	end)
end

function LootFrame:LootAllItems(allFit)
	if InCombatLockdown() or env.nativeLootFallback then return end
	local visit = self.lootRevision
	if (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.retailFastLoot) and env.BagReservation then
		local entries, reserve = {}, nil
		self.awaitLootData=nil
		self.requests = self.requests or {}
		for slot=1,GetNumLootItems() do
			local kind=GetLootSlotType(slot)
			local _,_,count,_,quality,locked,quest,questID=GetLootSlotInfo(slot)
			if not locked and (kind==Enum.LootSlotType.Money or kind==Enum.LootSlotType.Currency or LootSlotHasItem(slot)) then
				local link=GetLootSlotLink(slot)
				local rank
				if kind==Enum.LootSlotType.Item and link and (not quality or quality<0) then
					quality=select(3,C_Item.GetItemInfo(link))
				end
				if kind==Enum.LootSlotType.Money then rank=0
				elseif kind==Enum.LootSlotType.Currency then rank=1
				elseif link and (quest or questID and questID>0) then rank=2
				elseif link and quality and quality>=0 then rank=quality>=6 and 3 or 9-quality end
				if not rank and kind==Enum.LootSlotType.Item then
					self.awaitLootData=true
				end
				if rank then entries[#entries+1]={slot=slot,kind=kind,rank=rank,link=link,count=count,key=(link or tostring(kind))..':'..tostring(count)} end
			end
		end
		table.sort(entries,function(a,b) if a.rank==b.rank then return a.slot<b.slot end return a.rank<b.rank end)
		local sent=0
		for _,e in ipairs(entries) do
			if self.lootRevision~=visit or env.nativeLootFallback or InCombatLockdown() then break end
			-- Area loot may clear or replace a different slot while earlier requests run.
			if e.slot<=GetNumLootItems() and GetLootSlotType(e.slot)==e.kind and GetLootSlotLink(e.slot)==e.link then
				local _,_,count,_,_,locked=GetLootSlotInfo(e.slot)
				if not locked and count==e.count then
					local fits=true
					if e.rank>=2 and not allFit then
						reserve=reserve or env:BagReservation()
						fits=reserve(e.link,e.count)
						if fits==nil then self.awaitLootData=true end
					end
					if fits and self.requests[e.slot]~=e.key then
						self.requests[e.slot]=e.key
						sent=sent+1
						if CPAPI.JournalHealth then CPAPI.JournalHealth.Attempt('loot',e.slot) end
						LootSlot(e.slot)
					end
				end
			end
		end
		return sent
	end
	for i = GetNumLootItems(), 1, -1 do
		if self.lootRevision ~= visit or env.nativeLootFallback or InCombatLockdown() then break end
		if CPAPI.JournalHealth then CPAPI.JournalHealth.Attempt('loot',i) end
		LootSlot(i)
	end
end

-- The custom frame unregisters its events while Blizzard owns the loot window.
if (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.retailFastLoot) then
	local listener = CreateFrame('Frame')
	local function configure()
		listener:UnregisterAllEvents()
		listener:RegisterEvent('LOOT_CLOSED')
		if db('retailFastLoot') then
			listener:RegisterEvent('LOOT_READY')
			listener:RegisterEvent('LOOT_OPENED')
		end
	end
	listener:SetScript('OnEvent', function(_, event, autoLoot)
		if LootFrame:IsEventRegistered('LOOT_READY') then return end
		if event == 'LOOT_CLOSED' then
			LootFrame.fastLootAttempted, LootFrame.requests = nil, nil
			LootFrame.lootRevision = (LootFrame.lootRevision or 0) + 1
			return
		end
		if LootFrame.fastLootAttempted or not autoLoot or env.nativeLootFallback or InCombatLockdown()
			or GetNumLootItems() == 0 then return end
		LootFrame.fastLootAttempted = true
		LootFrame:LootAllItems()
	end)
	db:RegisterCallback('Settings/retailFastLoot', configure, listener)
	db:RegisterCallback('OnDataLoaded', configure, listener)
	configure()
end
