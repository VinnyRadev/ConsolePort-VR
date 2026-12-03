local env, db = CPAPI.GetEnv(...)
---------------------------------------------------------------
local Secure = Mixin(env.Frame, CPAPI.AdvancedSecureMixin)
---------------------------------------------------------------
Secure:SetAttribute(CPAPI.ActionPressAndHold, true)
Secure:Execute(([[
	DATA = newtable()
	META = newtable()
	SWAP = newtable()
	TYPE = '%s';
]]):format(CPAPI.ActionTypeRelease))

---------------------------------------------------------------
-- Ring environment
---------------------------------------------------------------
Secure:CreateEnvironment({
	-----------------------------------------------------------
	-- Draw current ring
	-----------------------------------------------------------
	DrawSelectedRing = ([[
		local set = ...;
		self:::DismissNestedPreview()
		RING, INFO = DATA[set], META[set];
		if not RING then
			return
		end

		local numActive = #RING;
		local radius, itemSize = self::SetDynamicRadius(numActive)
		local invertY = self:GetAttribute('axisInversion')

		local trigger
		if LAST ~= 'ContextEmotes' and set ~= 'Smart' and not self::GetContextAttribute('state', true) then trigger = self::GetButtonsHeld() end
		self:SetAttribute(%q, trigger)
		self:SetAttribute('state', set)

		local itemScale = itemSize / 64;
		for i, action in ipairs(RING) do
			local x, y = radial::GetPointForIndex(i, numActive, radius)
			local widget = self:GetFrameRef(self::GetButtonRef(set, i))

			control:RunFor(widget, widget:GetAttribute('UpdateState'), set)
			widget:::UpdateAction(true)
			widget:::SetRotation(-math.atan2(x, y))
			widget:Show()
			widget:ClearAllPoints()
			widget:SetScale(itemScale)
			widget:SetPoint('CENTER', '$parent', 'CENTER', x / itemScale, invertY * y / itemScale)
		end
		for i=numActive+1, self:GetAttribute('numButtons') do
			self:GetFrameRef(tostring(i)):Hide()
		end
		self:SetAttribute('size', numActive)
		if set=='Addons' then
			local name=self:GetName()
			layers::Claim(name,'MODAL','PAD1','click',name,'AddonPrimary')
			layers::Claim(name,'MODAL','PAD4','click',name,'AddonSecondary')
			layers::Claim(name,'MODAL','PAD2','click',name,'AddonBack')
		end
	]]):format(env.Attributes.TriggerButton);
	SelectionIndex = [[
		local previous=...
		local stick=SWAP.selectionStick or self:GetAttribute('mainStick')
		return radial::GetIndexForStickPosition(stick,self:GetAttribute('size'),true,previous)
	]];
	CommitAction = [[
		local index, explicit = ...;
		if not RING or not index or not RING[index] then
			self:::ClearInstantly()
			return false
		end

		self:::OnSelection(true)
		self:::OnSelectionAttributeAdded('index', index)

		local slot = RING[index];
		if explicit and slot.ring and META[slot.ring] and META[slot.ring].singleAction then
			local child = DATA[slot.ring]
			if child and #child==1 then
				if child[1].type=='spell' then slot=child[1]
				elseif child[1].randomFavorite or child[1].battlePet then
					self:::ActivateSingleCompanion(slot.ring)
					self:::OnSelection(false)
					return false
				end
			end
		end
		if slot.ring then
			local switched = self::SwitchRing(slot.ring)
			self:::OnSelection(false)
			return switched
		elseif slot.func then
			self:::CallCustom(index, slot.func)
			self:::OnSelection(false)
			return false;
		end

		for attribute, value in pairs(slot) do
			local convertedAttribute = self::ConvertAttribute(attribute)
			self:SetAttribute(convertedAttribute, value)
			self:::OnSelectionAttributeAdded(convertedAttribute, value)
		end
		self:::OnSelection(false)
	]];
	-- Attribute conversion wrapper:
	-- If the attribute is 'type', it should be mapped to the press type currently
	-- used by the ring. Otherwise, it should be passed through as is.
	-- E.g. 'type' -> 'typerelease', 'action' -> 'action'
	ConvertAttribute = [[
		local attribute = ...;
		return (attribute == 'type') and TYPE or attribute;
	]];
	GetButtonRef = [[
		local set, idx = ...;
		return set..':'..idx;
	]];
	GetRingSetFromButton = ([[
		local button = ...;
		if button == 'ContextEmotes' then return self:GetAttribute('emoteSet') or '~emoteGeneral' end
		if button == 'LeftButton' then return tostring(%s) end
		if DATA[button] then return button end
	]]):format(CPAPI.DefaultRingSetID);
	-----------------------------------------------------------
	-- Context switching
	-----------------------------------------------------------
	SwitchRing = ([[
		local set = tostring(...)
		if not DATA[set] then return false end
		local fromSmart = SWAP.smart or self:GetAttribute('state') == 'Smart';
		self::ClearContext()
		layers::ReleaseAll(self:GetName())

		local trigger = %q;
		local pressAndHold = %q;

		self::SetContextAttribute('state', set)
		self::SetContextAttribute(pressAndHold, false)
		self:::OnSelectionAttributeAdded('ring', set)

		self::DrawSelectedRing(set)
		self:SetAttribute(trigger, nil)
		if set ~= 'Addons' then
			if set ~= '~Consumables' then self::SetRemoveBinding(true) end
			self::SetAcceptBinding(true, 'NestedAccept')
		end
		SWAP.smart = fromSmart
		local stick = (set == 'Mounts' or set == 'Travel') and self:GetAttribute('cameraStick')
		if stick then
			SWAP.selectionStick = stick
			self:SetAttribute('stick1', stick)
			self:SetAttribute('stick', stick)
			self:::OnNestedStickChanged(stick)
		end
		self:::OnStickyIndexChanged()
		self:::PresentSecondary()
		return true
	]]):format(env.Attributes.TriggerButton, env.Attributes.PressAndHold);
	GetContextAttribute = [[
		local attribute, preventDefault = ...;
		if ( SWAP[attribute] ~= nil ) then
			return SWAP[attribute];
		end
		if not preventDefault then
			return self:GetAttribute(attribute);
		end
	]];
	SetContextAttribute = [[
		local attribute, value = ...;
		SWAP[attribute] = value;
	]];
	ClearContext = [[
		local nested = SWAP.state or SWAP.selectionStick
		wipe(SWAP)
		if nested then
			self:SetAttribute('stick1', self:GetAttribute('mainStick'))
			self:SetAttribute('stick', self:GetAttribute('mainStick'))
			self:::OnNestedStickChanged(nil)
		end
	]];
	-----------------------------------------------------------
	-- Control bindings
	-----------------------------------------------------------
	IsSmartCloseBinding = [[
		local binding = ...;
		local keys = self:GetAttribute('smartCloseBindings')
		return LAST == 'Smart' and keys and keys:find('|'..binding..'|', 1, true)
	]];
	IsControlBindingInConflict = ([[
		local binding = ...;
		local trigger = self:GetAttribute(%q)
		return trigger and binding and trigger:match(binding)
	]]):format(env.Attributes.TriggerButton);
	SetRemoveBinding = ([[
		local enabled = ...;
		local button = self:GetAttribute(%q)
		local bindings = { self::GetBindingsForButton(button) };
		local isInConflict = self::IsControlBindingInConflict(button)
		self:SetAttribute(%q, isInConflict)

		local name = self:GetName();
		if enabled and not isInConflict then
			local target = self:GetFrameRef('Remove'):GetName();
			for _, binding in ipairs(bindings) do
				if not self::IsSmartCloseBinding(binding) then
					layers::Claim(name, 'MODAL', binding, 'click', target)
				end
			end
		else
			for _, binding in ipairs(bindings) do
				layers::Release(name, binding)
			end
		end
	]]):format(env.Attributes.RemoveButton, env.Attributes.RemoveBlocked);
	SetAcceptBinding = ([[
		local enabled, clickID = ...;
		local button = self:GetAttribute('acceptButton')
		local bindings = { self::GetBindingsForButton(button) };
		local isInConflict = self::IsControlBindingInConflict(button)
		self:SetAttribute('acceptButtonBlocked', isInConflict)

		local name = self:GetName();
		if enabled and not isInConflict then
			for _, binding in ipairs(bindings) do
				if not self::IsSmartCloseBinding(binding) then
					layers::Claim(name, 'MODAL', binding, 'click', name, clickID)
				end
			end
		else
			for _, binding in ipairs(bindings) do
				layers::Release(name, binding)
			end
		end
	]]):format(env.Attributes.AcceptButton, env.Attributes.AcceptBlocked);
	-----------------------------------------------------------
	-- Sticky index
	-----------------------------------------------------------
	ClearStickyIndex = [[
		self::SaveStickyIndex(nil)
		self:::OnStickyIndexChanged()
	]];
	GetStickyIndex = ([[
		if not RING then return end;
		local key = %q;
		local index = INFO[key];
		if index and index > #RING then
			index = #RING;
			self::SaveStickyIndex(index)
		end
		return index;
	]]):format(env.Attributes.Sticky);
	SaveStickyIndex = ([[
		local index = ...;
		local key = %q;
		local set = self:GetAttribute('state')
		INFO[key] = index;
		if set ~= '~Consumables' and LAST ~= 'ContextEmotes' then self:::SafeSetMetadata(set, key, index) end
	]]):format(env.Attributes.Sticky);
	InjectStickyIndex = [[
		local index = ...;
		if index then
			self::SaveStickyIndex(index)
		else
			index = self::GetStickyIndex()
		end
		return index;
	]];
	-----------------------------------------------------------
	-- Actions
	-----------------------------------------------------------
	Enable = [[
		local button, stickySelect, pressAndHold = ...;
		local set = self::GetRingSetFromButton(button)
		if not set or not DATA[set] then self::Disable();return end
		local switching = self:IsShown()
		self::ResetSession()
		LAST = button;
		if set == 'Mounts' or set == 'Travel' then
			local stick = self:GetAttribute('cameraStick')
			SWAP.selectionStick = stick
			self:SetAttribute('stick1', stick)
			self:SetAttribute('stick', stick)
			self:::OnNestedStickChanged(stick)
		end
		if set ~= '~Consumables' and button ~= 'ContextEmotes' then self:::CheckCursorInfo(set)
		else self:SetAttribute('removeButtonBlocked',true) end
		self::DrawSelectedRing(set)
		if set ~= '~Consumables' and set ~= 'Addons' and button ~= 'ContextEmotes' then self::SetRemoveBinding(true) end
		if switching then
			self:::PresentSecondary()
			self:::RefreshOpeningHighlight()
		else self:Show() end

		if not pressAndHold and set ~= 'Addons' then
			self::SetAcceptBinding(true, set == 'Smart' and 'SmartAccept' or button)
		end
	]];
	ResetSession = [[
		self::ClearContext()
		layers::ReleaseAll(self:GetName())
		LAST, RING, INFO = nil, nil, nil
		self:SetAttribute('state', nil)
		self:SetAttribute('size', 0)
		self:::ResetRingDisplay()
	]];
	Disable = [[
		self::ResetSession()
		self:Hide()
	]];
	Commit = [[
		local button, stickySelect, pressAndHold, explicit = ...;
		if LAST ~= button and not (button == 'NestedAccept' and SWAP.state) then return end;

		local index, boundary = self::SelectionIndex(SWAP.pressIndex)
		SWAP.pressIndex=nil
		if boundary then
			if pressAndHold then self::Disable() end
			return
		end
		local aimed=index
		if stickySelect and not SWAP.state then
			index = self::InjectStickyIndex(index)
		end
		if not self::CommitAction(index, explicit and aimed) then
			self::Disable()
		end
	]];
	-----------------------------------------------------------
	-- Behavior
	-----------------------------------------------------------
	Hold = [[
		local button, down, stickySelect, pressAndHold = ...;
		if down then
			self::Enable(button, stickySelect, pressAndHold)
		else
			self::Commit(button, stickySelect, pressAndHold)
		end
	]];
	Toggle = [[
		local button, down, stickySelect, pressAndHold = ...;
		if down then return end;
		if self:IsShown() then
			self::Commit(button, stickySelect, pressAndHold)
		else
			self::Enable(button, stickySelect, pressAndHold)
		end
	]];
	-----------------------------------------------------------
	Main = ([[
		local button, down = ...;
		self:SetAttribute(TYPE, nil)
		if self:GetAttribute('discardRelease') then
			if not down then return end
			self:SetAttribute('discardRelease', nil)
		end
		if down and self:IsShown() then SWAP.pressIndex=self::SelectionIndex() end
		if self:GetAttribute('state')=='Addons' and (button=='AddonPrimary' or button=='AddonSecondary' or button=='AddonBack') then
			if down then return end
			if button=='AddonBack' and SWAP.smart then
				self::Enable('Smart',false,false)
			elseif button=='AddonBack' then self::Disable()
			else
				local index,boundary=self::SelectionIndex(SWAP.pressIndex)
				SWAP.pressIndex=nil
				if boundary then return end
				if index and RING and RING[index] then self:::CallCustom(index,button=='AddonSecondary' and 'addonSecondary' or 'addonPrimary') end
				self::Disable()
			end
			return
		end
		if button == 'Smart' and LAST == 'Smart' and self:IsShown() then
			if not down then self::Disable() end
			return
		end
		if button == 'SmartAccept' then
			if not down and self:IsShown() and LAST == 'Smart' and not SWAP.state then
				self::Commit(LAST, self::GetContextAttribute('stickySelect'), false,true)
			end
			return
		end
		if button == 'NestedAccept' then
			if not down and self:IsShown() and SWAP.state then
				self::Commit(button, self::GetContextAttribute('stickySelect'), false,true)
			end
			return
		end
		local baseHold = button ~= 'ContextEmotes' and button ~= 'Smart' and button ~= 'Addons' and self:GetAttribute('pressAndHold')
		if self:IsShown() and (SWAP.state or LAST ~= button) then
			if (baseHold and down) or (not baseHold and not down) then
				self::Enable(button, self:GetAttribute('stickySelect'), baseHold)
			end
			return
		end
		local stickySelect = self::GetContextAttribute(%q)
		local pressAndHold = button ~= 'ContextEmotes' and button ~= 'Smart' and button ~= 'Addons' and self::GetContextAttribute(%q)

		if pressAndHold then
			self::Hold(button, down, stickySelect, pressAndHold)
		else
			self::Toggle(button, down, stickySelect, pressAndHold)
		end
	]]):format(env.Attributes.StickySelect, env.Attributes.PressAndHold);
});

---------------------------------------------------------------
-- Trigger script
---------------------------------------------------------------
function Secure:CancelForDisconnect()
	self:Run([[
		self:SetAttribute('discardRelease', true)
		self::Disable()
	]])
end

Secure:Wrap('PreClick', [[ self::Main(button, down) ]])
Secure:Wrap('OnHide', [[
	if LAST or SWAP.state then self::ResetSession() end
]])

---------------------------------------------------------------
-- Removal
---------------------------------------------------------------
Secure:SetFrameRef('Remove', Secure.Remove)
Secure:Hook(Secure.Remove, 'OnClick', [[
	local index,boundary = control::SelectionIndex()
	if boundary then return end
	local set = control:GetAttribute('state')
	if set and index then
		control:::SafeRemoveAction(set, index)
		control::DrawSelectedRing(set)
		control:::OnPostShow()
		return control:::OnStickyIndexChanged()
	end
	return control::ClearStickyIndex()
]])

---------------------------------------------------------------
-- Widget handling
---------------------------------------------------------------
function Secure:ActivateSingleCompanion(id)
	local set=env:GetSet(id,true)
	if not set or #set~=1 or not (set[1].randomFavorite or set[1].battlePet) then return end
	local _,action,info=env:GetKindAndAction(set[1])
	if action and action.func and info and info.func then action.func(self,info.func) end
end

function Secure:PresentSecondary()
	self.skipRingPresentation=true
	if self.immersionFade then self.immersionFade:Stop() end
	self:OnPostShow()
	self.skipRingPresentation=nil
end

function Secure:QueueRefresh()
	if env.IsDataReady then
		db:RunSafe(self.RefreshAll, self)
	end
end

function Secure:CallCustom(index, func)
	local widget = self:GetObjectByIndex(index)
	if widget and widget.RunCustom then
		widget:RunCustom(func)
	end
end

-- Fixed read-only sets let the open ring keep its original selection if the target changes.
local emotes = {
	General={'WAVE','THANK','YES','NO','CHEER','BYE'},
	Player={'WAVE','GREET','BOW','THANK','CHEER','BYE'},
	Npc={'GREET','BOW','THANK','YES','NO','BYE'},
	Rest={'SIT','DANCE','LAUGH','WAVE','SLEEP','BYE'},
	Group={'NOD','POINT','THANK','CHEER','CLAP','WAVE'},
	Celebrate={'CHEER','CLAP','DANCE','CONGRATULATE','LAUGH','THANK'},
}
local emoteIcons={WAVE=132337,THANK=135928,YES=136116,NO=132298,CHEER=132333,BYE=132219,
	GREET=135955,BOW=132484,SIT=134062,DANCE=133836,LAUGH=132806,SLEEP=136090,
	NOD=132272,POINT=132212,CLAP=132965,CONGRATULATE=135926}
if ConsolePortContextEmotes then
	local events=CreateFrame('Frame')
	local celebrateUntil=0
	local function update()
		local friend=CPAPI.Scrub(UnitIsFriend('player','target'))
		local context=celebrateUntil>GetTime() and 'Celebrate'
			or UnitExists('npc') and 'Npc'
			or friend and (CPAPI.Scrub(UnitIsPlayer('target')) and 'Player' or 'Npc')
			or IsInGroup() and 'Group' or IsResting() and 'Rest' or 'General'
		Secure:SetAttribute('emoteSet','~emote'..context)
	end
	local queued
	local function refresh()
		if queued then return end
		queued=true
		db:RunSafe(function() queued=nil; update() end)
	end
	local expiry
	events:SetScript('OnEvent',function(_,event)
		if event=='ACHIEVEMENT_EARNED' or event=='PLAYER_LEVEL_UP' then
			celebrateUntil=GetTime()+20
			if expiry then expiry:Cancel() end
			expiry=C_Timer.NewTimer(20,function() expiry=nil;refresh() end)
		end
		refresh()
	end)
	for _,event in ipairs({'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_UPDATE_RESTING','GROUP_ROSTER_UPDATE',
		'GOSSIP_SHOW','GOSSIP_CLOSED','QUEST_DETAIL','QUEST_FINISHED','PLAYER_LEVEL_UP','ACHIEVEMENT_EARNED'}) do
		if not CPAPI.IsEventValid or CPAPI.IsEventValid(event) then events:RegisterEvent(event) end
	end
	Secure:Hook(ConsolePortContextEmotes,'OnClick',[[control::Main('ContextEmotes',false)]])
end

local singletonKeys={Professions='professions',Mounts='mounts',Travel='travel',BattlePets='pets'}
function Secure:RefreshAll()
	if InCombatLockdown() then return db:RunSafeKey(self,self.RefreshAll,self) end
	if not env.IsDataReady then return end
	self:ClearAllActions()
	local numButtons = 0;
	for setID, set in env:EnumerateAvailableSets() do
		local metadata = set[env.Attributes.MetadataIndex]
		local key=singletonKeys[setID]
		if key and #set==1 and db('ringGenerate'..key) and ConsolePortManagedRings and ConsolePortManagedRings[key] then
			local only=set[1]
			if only.type=='spell' or only.randomFavorite or only.battlePet then
				metadata=CopyTable(metadata);metadata.singleAction=true
			end
		end
		self:AddSecureMetadata(setID, metadata)
		for i, action in ipairs(set) do
			self:AddSecureAction(setID, i, action)
		end
		local size=#set
		if setID=='Smart' and env.Consumables and #env.Consumables>0 then
			size=size+1
			self:AddSecureAction(setID,size,env.SecureHandlerMap.ring('~Consumables'))
		end
		numButtons=math.max(numButtons,size)
	end
	if env.Consumables and #env.Consumables>0 then
		self:AddSecureMetadata('~Consumables',{})
		for index,action in ipairs(env.Consumables) do self:AddSecureAction('~Consumables',index,action) end
		numButtons=math.max(numButtons,#env.Consumables)
	end
	if ConsolePortContextEmotes then
		for context,tokens in pairs(emotes) do
			local set='~emote'..context
			self:AddSecureMetadata(set,{})
			for index,token in ipairs(tokens) do
				self:AddSecureAction(set,index,{type='custom',emote=token,icon=emoteIcons[token]})
			end
			numButtons=math.max(numButtons,#tokens)
		end
	end
	self:SetAttribute('numButtons', numButtons)
	if self:IsShown() then
		self:Run([[
			local set = self:GetAttribute('state')
			if set and not DATA[set] then self::Disable()
			elseif set then
				self::DrawSelectedRing(set)
				self:::OnPostShow()
			end
		]])
	end
end

function Secure:ClearAllActions()
	self:Execute('wipe(DATA); wipe(META)')
	for button in self:EnumerateActive() do
		button:ClearStates()
	end
	self:ReleaseAll()
end

function Secure:AddSecureMetadata(set, data)
	local args, body = { ring = tostring(set) }, [[
		local meta = META[{ring}];
		if not meta then
			META[{ring}] = newtable();
			meta = META[{ring}];
		end
	]];
	for key, value in pairs(data) do
		body = ('%s\n meta.%s = {%s}'):format(body, key, key)
		args[key] = value;
	end
	return self:Parse(body, args)
end

function Secure:AddSecureAction(set, idx, info)
	local button, newObj = self:TryAcquireRegistered(idx)
	if newObj then
		button:SetFrameLevel(idx + 2)
		button:SetID(idx)
		button:OnLoad()
		button:DisableDragNDrop(true)
		button:SetSize(64, 64)
		self:SetFrameRef(tostring(idx), button)
	end

	self:SetFrameRef(set..':'..idx, button)
	local kind, action, extraInfo = env:GetKindAndAction(info)
	if not kind or not action then
		return -- TODO: not good, we end up with missing indices.
	end
	button:SetState(set, kind, action)

	local args, body = { container = tostring(set), slot = idx }, [[
		local ring = DATA[{container}];
		if not ring then
			DATA[{container}] = newtable();
			ring = DATA[{container}];
		end

		local slot = ring[{slot}];
		if not slot then
			ring[{slot}] = newtable();
			slot = ring[{slot}];
		end
	]];

	local parseInfo = extraInfo and CreateFromMixins(info, extraInfo) or info;
	for key, value in pairs(parseInfo) do
		body = ('%s\n slot.%s = {%s}'):format(body, key, key)
		args[key] = value;
	end
	return self:Parse(body, args)
end

db:RegisterSafeCallback('OnRingCleared', Secure.RefreshAll, Secure)
db:RegisterSafeCallback('OnRingRemoved', Secure.RefreshAll, Secure)

---------------------------------------------------------------
-- Data handling
---------------------------------------------------------------
function Secure:OnAxisInversionChanged()
	self.axisInversion = db('radialCosineDelta')
	self:SetAttribute('axisInversion', self.axisInversion)
end

function Secure:OnNestedStickChanged(stick)
	if stick then
		self.primaryStickOrder, self.primarySticks = self.stickOrder, self.sticks
		self.stickOrder, self.sticks = {stick}, {[stick] = true}
	elseif self.primaryStickOrder then
		self.stickOrder, self.sticks = self.primaryStickOrder, self.primarySticks
		self.primaryStickOrder, self.primarySticks = nil, nil
	end
end

function Secure:OnPrimaryStickChanged()
	local sticks = db.Radial:GetStickStruct(db('ringPrimaryStick'))
	self:SetSticks(sticks)
	local main = self.stickOrder[1]
	self:SetAttribute('mainStick', main)
	self:SetAttribute('cameraStick', db.Radial:GetStickStruct('Camera')[1])
end

function Secure:OnPositionChanged()
	local pos = db('ringPosition')
	self:ClearAllPoints()
	self:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

function Secure:OnSmartBindingsChanged()
	local keys = db.Gamepad:GetBindingKey(self:GetBindingForSet('Smart'), true)
	self:SetAttribute('smartCloseBindings', '|'..table.concat(keys, '|')..'|')
end

db:RegisterSafeCallback('OnNewBindings', Secure.OnSmartBindingsChanged, Secure)

function Secure:OnAcceptButtonChanged()
	self:SetAttribute(env.Attributes.AcceptButton, db('ringAcceptButton'))
end

function Secure:OnRemoveButtonChanged()
	self:SetAttribute(env.Attributes.RemoveButton, db('ringRemoveButton'))
end

function Secure:OnPressAndHoldChanged()
	self.pressAndHold = db('ringPressAndHold')
	self:SetAttribute(env.Attributes.PressAndHold, self.pressAndHold)
end

function Secure:OnStickySelectChanged()
	self.stickySelect = db('ringStickySelect')
	self:SetAttribute(env.Attributes.StickySelect, self.stickySelect)
end

db:RegisterSafeCallback('Settings/radialCosineDelta',  Secure.OnAxisInversionChanged, Secure)
db:RegisterSafeCallbacks(Secure.OnPrimaryStickChanged, Secure,
	'Settings/radialPrimaryStick',
	'Settings/ringPrimaryStick'
);
db:RegisterSafeCallback('Settings/ringPosition', Secure.OnPositionChanged, Secure)
db:RegisterSafeCallback('Settings/ringRemoveButton',   Secure.OnRemoveButtonChanged,  Secure)
db:RegisterSafeCallback('Settings/ringAcceptButton',   Secure.OnAcceptButtonChanged,  Secure)
db:RegisterSafeCallback('Settings/ringPressAndHold',   Secure.OnPressAndHoldChanged,  Secure)
db:RegisterSafeCallback('Settings/ringStickySelect',   Secure.OnStickySelectChanged,  Secure)

function Secure:IsSticky() return self.stickySelect end;
function Secure:IsPressAndHold() return self.pressAndHold end;

---------------------------------------------------------------
-- Load the secure environment
---------------------------------------------------------------
env:AddLoader(function(self)
	self:SetAttribute('size', 0)
	self:CreateObjectPool(env.ActionButton:NewPool({
		name   = self:GetName()..'Button';
		header = self;
		mixin  = env.DisplayButton;
		config = env.LABConfig;
	}))

	local sticks = db.Radial:GetStickStruct(db('ringPrimaryStick'))
	db.Radial:Register(self, 'UtilityRing', {
		sticks = sticks;
		sizer  = [[
			local size = self:GetAttribute('size');
		]];
	});

	self:OnPrimaryStickChanged()
	self:OnSmartBindingsChanged()
	self:OnAcceptButtonChanged()
	self:OnPositionChanged()
	self:OnRemoveButtonChanged()
	self:OnAxisInversionChanged()
	self:OnStickySelectChanged()
	self:OnPressAndHoldChanged()
end)