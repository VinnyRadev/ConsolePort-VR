---------------------------------------------------------------
-- Targeting
---------------------------------------------------------------
-- Handles targeting settings.

local _, db = ...;
local Targeting = db:Register('Targeting', CPAPI.CreateEventHandler({'Frame', '$parentTargetingHandler', ConsolePort}, {
	'PLAYER_TARGET_CHANGED';
	'PLAYER_SOFT_ENEMY_CHANGED';
	'PLAYER_SOFT_FRIEND_CHANGED';
	'PLAYER_SOFT_INTERACT_CHANGED';
	'NAME_PLATE_UNIT_ADDED';
}, {
	DirectProxy = {
		trgtEnemy                 = db.Data.Cvar('SoftTargetEnemy');
		trgtEnemyIcon             = db.Data.Cvar('SoftTargetIconEnemy');
		trgtEnemyNameplate        = db.Data.Cvar('SoftTargetNameplateEnemy');
		trgtEnemyTooltip          = db.Data.Cvar('SoftTargetTooltipEnemy');
		trgtFriend                = db.Data.Cvar('SoftTargetFriend');
		trgtFriendIcon            = db.Data.Cvar('SoftTargetIconFriend');
		trgtFriendNameplate       = db.Data.Cvar('SoftTargetNameplateFriend');
		trgtFriendTooltip         = db.Data.Cvar('SoftTargetTooltipFriend');
		trgtInteractTooltip       = db.Data.Cvar('SoftTargetTooltipInteract');
	};
}))

---------------------------------------------------------------
-- Tooltip handling
---------------------------------------------------------------
local GameTooltip, UIParent, After, UnitGUID = GameTooltip, UIParent, C_Timer.After, UnitGUID;
db.Alpha.AttachTooltip(GameTooltip)
local GetNamePlateForUnit = C_NamePlate.GetNamePlateForUnit;
local PLATE_REMOVED = 'NAME_PLATE_UNIT_REMOVED';

local function GetUnitGUID(unit)
	return CPAPI.Scrub(UnitGUID(unit))
end

---------------------------------------------------------------
-- Name plate decoration
---------------------------------------------------------------
local Decorate, Undecorate = nop, nop;
if CPAPI.IsRetailVersion or CPAPI.HasForeverInteractPlate then
	local function HideShown(frame)
		local shown = CPAPI.Scrub(frame:IsShown())
		if shown then frame:Hide() end
		return shown
	end
	local function RestoreShown(frame, shown)
		if shown then frame:Show() end
	end
	local function LowerStrata(frame)
		local strata = CPAPI.Scrub(frame:GetFrameStrata())
		if strata then frame:SetFrameStrata('BACKGROUND') end
		return strata
	end
	local function RestoreStrata(frame, strata)
		if strata and CPAPI.Scrub(frame:GetFrameStrata()) == 'BACKGROUND' then
			frame:SetFrameStrata(strata)
		end
	end

	local GET, SET, UNSET, modified, previous, elements = 1, 2, 3, {}, {}, {
		{ -- Hide name text
			function(np, _) return np.UnitFrame and np.UnitFrame.name end;
			HideShown;
			RestoreShown;
		};
		{ -- Hide health bar container
			function(np, _) return np.UnitFrame and np.UnitFrame.HealthBarsContainer end;
			HideShown;
			RestoreShown;
		};
		{ -- Hide background on tooltip with minimal nameplate style
			function(_, gt) return db('trgtShowMinimalInteractNamePlate') and gt.NineSlice end;
			HideShown;
			RestoreShown;
		};
		{ -- Change tooltip strata to match with world frame
			function(_, gt) return gt end;
			LowerStrata;
			RestoreStrata;
		};
	};

	function Undecorate()
		for i = #elements, 1, -1 do
			local frame = modified[i];
			if frame and not CPAPI.IsObjectRestricted(frame) then elements[i][UNSET](frame, previous[i]) end;
			modified[i], previous[i] = nil, nil;
		end
	end

	function Decorate(nameplate)
		Undecorate()
		for i, element in ipairs(elements) do
			local frame = element[GET](nameplate, GameTooltip)
			if frame and not CPAPI.IsObjectRestricted(frame) then
				previous[i] = element[SET](frame)
				modified[i] = frame;
			end
		end
	end
end

---------------------------------------------------------------
-- Placement
---------------------------------------------------------------
-- @param plate : { anchor, offset, decorate }, nil for the default anchor
local PlateAnchors = {
	Frame = function(nameplate)
		return nameplate.UnitFrame or nameplate;
	end;
	Icon = function(nameplate)
		return nameplate.UnitFrame
			and nameplate.UnitFrame.SoftTargetFrame
			and nameplate.UnitFrame.SoftTargetFrame.Icon;
	end;
};

local UNIT_PLATE = { anchor = 'Frame'; offset = 28 };
local Shown, isMounted, isPlacing = { owner = UIParent };

local function GetUnitPlate()
	return db('trgtTooltipOnPlate') and UNIT_PLATE or nil;
end

local gathering = {}
local Active, isWaiting, focusTimer, expiryTimer = {};
local function invalidate()
	if focusTimer then focusTimer:Cancel();focusTimer=nil end
	Active.source,Active.guid=nil,nil
end
local function Detach()
	if gathering.guid then gathering.stop() end
	Undecorate()
	if isMounted then
		isMounted = nil;
		GameTooltip:ClearAllPoints()
		Targeting:UnregisterEvent(PLATE_REMOVED)
	end
end

local function forget()
	Detach()
	Shown.unit,Shown.guid,Shown.plate=nil,nil,nil
end
local function dismiss(reason)
	local owned=Shown.guid and GameTooltip:IsOwned(Shown.owner)
	invalidate()
	forget()
	if not owned then return end
	local bar=GameTooltipStatusBar
	if bar and bar:GetParent()==GameTooltip then bar:Hide() end
	GameTooltip:Hide()
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('unitTooltip',GameTooltip:IsShown() and 'unverified' or 'observed',reason,'owner released') end
end
local function empty()
	return GameTooltip.NumLines and CPAPI.Scrub(GameTooltip:NumLines())==0
end
local function Mount()
	local plate = Shown.plate;
	local nameplate = plate and GetNamePlateForUnit(Shown.unit);
	local frame = nameplate and PlateAnchors[plate.anchor](nameplate);
	if not frame then return end;
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint('LEFT', frame, 'RIGHT', plate.offset, 0)
	Targeting:RegisterEvent(PLATE_REMOVED)
	isMounted = true;
	if plate.decorate then
		Decorate(nameplate)
	end
end

local function SetDefaultAnchor()
	Detach()
	isPlacing = true;
	GameTooltip_SetDefaultAnchor(GameTooltip, Shown.owner)
	isPlacing = nil;
end

local function Place(unit, guid, plate)
	Shown.unit, Shown.guid, Shown.plate = unit, guid, plate;
	SetDefaultAnchor()
	Mount()
end

local function ShowUnit(unit, guid, plate)
	Place(unit, guid, plate)
	-- SetUnit can hide the empty native body before the object-name fallback.
	isPlacing=true
	local ok,shown=pcall(GameTooltip.SetUnit,GameTooltip,unit)
	isPlacing=nil
	if not ok then error(shown,0) end
	if empty() then return false end
	return shown
end

local function IsShownUnit(unitID)
	local guid = Shown.guid;
	return guid and GetUnitGUID(unitID) == guid;
end


function Targeting:OnTooltipPlateAdded(unitID)
	if ( not isMounted and Shown.plate
		and IsShownUnit(unitID)
		and IsShownUnit(Shown.unit)
		and GameTooltip:IsOwned(Shown.owner)
		and GameTooltip:IsShown() ) then
		Mount()
	end
end

function Targeting:NAME_PLATE_UNIT_REMOVED(unitID)
	if isMounted and (not IsShownUnit(Shown.unit) or not GameTooltip:IsOwned(Shown.owner)) then
		return dismiss('plate lost')
	end
	if ( isMounted and IsShownUnit(unitID) ) then
		local resource = gathering.guid
		local unit, isStillShown = Shown.unit, IsShownUnit(Shown.unit);
		SetDefaultAnchor()
		if isStillShown then
			GameTooltip:SetUnit(unit)
			if empty() then return dismiss('empty plate') end
			if resource and GameTooltip:IsShown() then gathering.append(resource) end
		end
	end
end

---------------------------------------------------------------
-- Sources
---------------------------------------------------------------
local function IsTooltipAvailable()
	return not ConsolePort:IsCursorActive()
		and ( GameTooltip:IsOwned(UIParent)
		or not GameTooltip:IsVisible()
		or GameTooltip:GetAlpha() < 1 );
end

local function IsShowingActive()
	return Active.source and GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown();
end

local function ShowUnitWhenFocused(unit, guid)
	local plate = GetUnitPlate()
	local delay = plate and db('trgtTooltipDelay') or 0;
	if ( delay <= 0 ) then
		return ShowUnit(unit, guid, plate)
	end
	if GameTooltip:IsOwned(UIParent) then
		isPlacing=true
		forget()
		GameTooltip:Hide()
		isPlacing=nil
	end
	local pending
	pending = C_Timer.NewTimer(delay, function()
		if focusTimer~=pending then return end
		focusTimer=nil
		if not Active.source or Active.source.unit~=unit or Active.guid~=guid or
			Active.source:Poll(GetTime())~=guid or not IsTooltipAvailable() then
			invalidate()
			return
		end
		if ShowUnit(unit,guid,plate)==false then dismiss('focus unavailable') end
	end)
	focusTimer=pending
end

local function GetExpiry(since)
	if db:GetCVar('SoftTargetTooltipLocked', false) then
		return math.huge;
	end
	return since + db:GetCVar('SoftTargetTooltipDurationMs', 2000) / 1000;
end

local function Acquire(source, guid)
	if ( source.guid ~= guid ) then
		source.guid, source.since = guid, GetTime();
	end
end

-- @return guid   : unit to show for this source, nil when not eligible
-- @return expiry : time at which the source stops being eligible, if any
local Aim      = { unit = 'target' };
local Interact = { unit = 'anyinteract' };
local Reticle  = { unit = 'mouseover';  option = 'mouseShowCenterTooltip' };
local Hard     = { unit = 'target' };
local Aimed    = { unit = 'target';     option = 'trgtAimTooltip'    };
local Enemy    = { unit = 'softenemy';  option = 'trgtEnemyTooltip'  };
local Friend   = { unit = 'softfriend'; option = 'trgtFriendTooltip' };
local Sources  = { Aim, Interact, Reticle, Hard, Aimed, Enemy, Friend };

function Aim:Poll()
	return self.held and db('trgtAimTooltip') and GetUnitGUID(self.unit);
end

local function PollTimed(self, now)
	local guid = self.guid;
	if not ( guid and db(self.option) and GetUnitGUID(self.unit) == guid ) then return end;
	local expiry = GetExpiry(self.since)
	if ( expiry > now ) then
		return guid, expiry;
	end
end

Aimed.Poll, Enemy.Poll, Friend.Poll = PollTimed, PollTimed, PollTimed;

function Reticle:Poll(now)
	local guid = db.Mouse.mouseOverGUID;
	Acquire(self, guid and GetUnitGUID(self.unit) == guid and guid or nil)
	return PollTimed(self, now)
end

function Hard:Poll()
	return db('trgtHardTooltip') and GetUnitGUID(self.unit);
end

for _, source in ipairs({ Aim, Reticle, Hard, Aimed, Enemy, Friend }) do
	function source:Show(guid)
		ShowUnitWhenFocused(self.unit, guid)
	end
end

function Targeting:UpdateTooltip()
	if expiryTimer then
		expiryTimer = expiryTimer:Cancel()
	end
	local now, source, guid, expiry = GetTime();
	for _, candidate in ipairs(Sources) do
		guid, expiry = candidate:Poll(now)
		if guid then
			source = candidate;
			break;
		end
	end
	Interact:SetNamePlateShown(source == Interact)
	isWaiting = source and not IsTooltipAvailable() or nil;
	if isWaiting then dismiss('focus transferred');return end;

	if ( expiry and expiry < math.huge ) then
		expiryTimer = C_Timer.NewTimer(expiry - now, function()
			expiryTimer = nil;
			self:RequestTooltipUpdate()
		end)
	end
	local shown = Active.source;
	if gathering.dirty and source==Interact and gathering.guid==guid then
		Active.guid=nil -- same token, new skill or equipment. Preserve the original expiry.
	end
	if shown and not focusTimer and (not IsShowingActive() or empty() or not IsShownUnit(Shown.unit)) then
		dismiss('stale unit')
		shown=nil
	end
	if ( source and shown and source.unit == shown.unit and guid == Active.guid ) then
		Active.source = source;
		return;
	end
	if ( source == shown and guid == Active.guid ) then return end;
	if focusTimer then
		focusTimer = focusTimer:Cancel()
	end
	if not source then
		if Shown.guid or Active.source then dismiss('source ended') end
		return
	end
	Active.source, Active.guid = source, guid;
	if ( source:Show(guid) == false ) then
		dismiss('no unit or object text')
	end
end

Targeting.RequestTooltipUpdate = CPAPI.Debounce(Targeting.UpdateTooltip, Targeting)

function Targeting:OnTooltipSourceChanged()
	self:RequestTooltipUpdate()
end

hooksecurefunc(GameTooltip, 'SetOwner', function()
	if isPlacing then return end
	if Active.source then isWaiting=true end
	invalidate()
	forget()
end)
GameTooltip:HookScript('OnHide', function()
	if isPlacing then return end
	invalidate()
	forget()
	if isWaiting then Targeting:RequestTooltipUpdate() end
end)
-- ClearLines also runs during a valid native rebuild. Inspect only the final owner and body.
local function checkBody()
	if Shown.guid and GameTooltip:IsOwned(Shown.owner) and
		(empty() or not IsShownUnit(Shown.unit)) then dismiss('unit cleared') end
end
if GameTooltip.HasScript and GameTooltip:HasScript('OnTooltipCleared') then
	local queued
	GameTooltip:HookScript('OnTooltipCleared',function()
		if isPlacing or queued or not Shown.guid then return end
		queued=true
		RunNextFrame(function() queued=nil;checkBody() end)
	end)
end
Targeting.PLAYER_REGEN_DISABLED=checkBody
Targeting:RegisterEvent('PLAYER_REGEN_DISABLED')

---------------------------------------------------------------
-- Direct proxy updates
---------------------------------------------------------------
for varID, proxy in pairs(Targeting.DirectProxy) do
	db:RegisterCallback('Settings/'..varID, function(_, ...) proxy:Set(...) end, Targeting)
end

---------------------------------------------------------------
-- Data loading
---------------------------------------------------------------
-- The native directional selector also exists without the Camelot UI manager.
-- The target token can change for unrelated reasons. Record it separately.
local function aimTrace(phase, mode, observed)
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('directionalAim',phase,mode,observed) end
end
local holdActions = {
	GAMEPADLEFTTARGETMODIFIER='Friendly', GAMEPADRIGHTTARGETMODIFIER='Hostile',
	['CLICK ConsolePortTargetFriendly:LeftButton']='Friendly',
	['CLICK ConsolePortTargetHostile:LeftButton']='Hostile',
}
CPAPI.DirectionalActions=holdActions
local function useProxy()
	if CPAPI.IsCamelotVersion and CPAPI.GamepadBindingContext and C_KeyBindings and C_KeyBindings.IsBindingContextActive then
		local ok,active=pcall(C_KeyBindings.IsBindingContextActive,CPAPI.GamepadBindingContext)
		return ok and CPAPI.Scrub(active)==false and not CPAPI.IsNativeNavigationActive()
	end
	return false
end
-- A stored core assignment survives Blizzard's gamepad UI being switched off.
-- Only translate that inactive owner in the secure layer. Never edit the user's key.
function CPAPI.DirectionalBinding(action,key)
	-- Older profiles bind the stock commands directly. Translate only the
	-- two matching plain shoulders. Saved keys and other shortcuts stay intact.
	local direct = key=='PADLSHOULDER' and action=='TARGETNEARESTFRIEND' and 'Friendly'
		or key=='PADRSHOULDER' and action=='TARGETNEARESTENEMY' and 'Hostile'
	if direct and CPAPI.CanTargetAny() and Enum.GamepadTargetingFilters[direct]~=nil
		and (CPAPI.IsRetailVersion or useProxy()) then
		return 'CLICK ConsolePortTarget'..direct..':LeftButton'
	end
	local mode=holdActions[action]
	if mode and Targeting.directionalReady and useProxy() and Enum.GamepadTargetingFilters[mode]~=nil then
		return 'CLICK ConsolePortTarget'..mode..':LeftButton'
	end
end
local pressed, owner = {}, nil
local function tapNote(phase,mode,detail,press)
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(press and 'directionalPress' or 'directionalTap',phase,mode,detail) end
end
local sequence=0
local function tapTarget()
	return UnitGUID and CPAPI.Scrub(UnitGUID('target'))
end
local function nearestMacro(mode)
	return mode=='Friendly' and '/targetfriend' or '/targetenemy'
end
local function finishRelease(button,mode,picked)
	if button.nearestOnPress then return end
	if not mode or mode=='Any' then return end
	-- Match native release semantics. Time and stick travel alone do not
	-- establish a selection. An overlap, cancellation or changed target wins.
	if Targeting.multiple or Targeting.aimChanged then
		return tapNote('preserved',mode,Targeting.multiple and 'paired input' or 'target changed')
	end
	if picked~=false then return tapNote('preserved',mode,picked and 'directional pick' or 'pick unknown') end
	if InCombatLockdown() or CPAPI.IsCamelotVersion and not useProxy() then
		return tapNote('restricted',mode,InCombatLockdown() and 'combat, proxy cannot arm release' or 'native owner changed')
	end
	-- Only the original hardware release is authorized. Do not retain a macro
	-- on the button between clicks, or schedule a protected action.
	button.tapMode,button.beforeTap=mode,tapTarget()
	button:SetAttribute('macrotext',nearestMacro(mode))
	tapNote('requested',mode,Targeting.aimMoved and 'stick, no pick' or 'no pick')
end
local pendingSetup
local function finishSetup()
	if pendingSetup and not next(pressed) then
		local update=pendingSetup
		pendingSetup=nil
		db:RunSafe(update)
	end
end
local function tapReadback(button)
	local mode=button.tapMode
	if not mode then return finishSetup() end
	local press=button.nearestOnPress
	if not press and not InCombatLockdown() then button:SetAttribute('macrotext',nil) end
	local before=button.beforeTap
	button.tapMode,button.beforeTap=nil,nil
	tapNote('dispatched',mode,press and 'press passed secure handler' or 'release passed secure handler',press)
	sequence=sequence+1
	local stamp=sequence
	if RunNextFrame then RunNextFrame(function()
		if stamp~=sequence then return end
		local after=tapTarget()
		local check=mode=='Friendly' and UnitCanAssist or UnitCanAttack
		local matched=after and check and CPAPI.Scrub(check('player','target'))
		tapNote(after and after~=before and matched and 'observed' or 'unverified',mode,
			not after and 'empty or restricted' or after==before and 'unchanged' or matched and 'changed matching target' or 'relation unconfirmed',press)
	end) end
	finishSetup()
end
local function releaseAim(reason)
	local mode = Targeting.aimMode
	if not mode then return end
	Targeting.aimMode,owner = nil,nil
	local ok,result=pcall(C_GamepadTargeting.Disable)
	local picked = ok and CPAPI.Scrub(result)
	if reason~='released' or not ok or picked~=false then
		-- A later directional pick or cancellation cannot verify the initial action.
		sequence=sequence+1
	end
	if not ok then aimTrace('rejected',mode,'disable rejected') end
	db:TriggerEvent('OnAimHold',false)
	db.Radial:ReleaseStick('Camera',tonumber(GetCVar('GamepadTargetingAnalogDeadzone')) or 0)
	if CPAPI.JournalCheckpoint then
		CPAPI.JournalCheckpoint('directionalResult',ok and reason or 'rejected',mode,ok and (picked==true and 'native pick' or picked==false and 'no native pick' or 'unverified') or 'disable rejected','hold cleared')
	end
	aimTrace(reason,mode,picked==true and 'native selection' or picked==false and 'no native pick' or 'unverified')
	if ok then return picked end
end

local function cancelHold(reason)
	pressed.Friendly,pressed.Hostile=nil,nil
	releaseAim(reason)
	finishSetup()
end
local function refreshHoldOwner()
	local proxy=useProxy()
	if Targeting.usingProxy==proxy then return end
	Targeting.usingProxy=proxy
	if CPAPI.DirectionalKeys and db.Layers and db.Gamepad then
		db.Layers:OnNewBindings(db.Gamepad:GetBindings(true))
		db.Layers:Refresh()
	end
end
local function setupDirectional()
	if Targeting.directionalReady then return end
	Targeting.directionalReady = true
	local filters = Enum.GamepadTargetingFilters
	local buttons={}
	local function configureNearest()
		-- Configure one secure edge before combat. The native selector is
		-- independent and still reports its own result when released.
		if next(pressed) then pendingSetup=configureNearest;return end
		local press=db('trgtNearestOnPress')~=false
		local swap=CPAPI.IsCamelotVersion and GetCVar('GamepadSwapTargetModifiers')=='1'
		for mode,button in pairs(buttons) do
			local side=swap and (mode=='Friendly' and 'Hostile' or 'Friendly') or mode
			button.nearestOnPress,button.nearestSide=press,side
			button:SetAttribute('useOnKeyDown',press)
			button:SetAttribute('macrotext',press and nearestMacro(side) or nil)
		end
	end
	for _,kind in ipairs({'Friendly','Hostile','Any'}) do
		local mode = kind
		local filter = mode=='Any' and filters.All or filters[mode]
		if filter~=nil and (mode~='Any' or not CPAPI.IsCamelotVersion) then
			local button = CreateFrame('Button','$parentTarget'..mode,ConsolePort,'SecureActionButtonTemplate')
			button:RegisterForClicks('AnyDown','AnyUp')
			if mode=='Any' then
				local macros = { '/targetenemy\n/cleartarget [dead,nohelp]', '/targetfriend' }
				local function update()
					button:SetAttribute('macrotext',macros[db('trgtAnyTabTarget')] or '')
				end
				button:SetAttribute('type','macro')
				button:SetAttribute('useOnKeyDown',true)
				update()
				db:RegisterSafeCallback('Settings/trgtAnyTabTarget',update,button)
			end
			if mode~='Any' then
				button:SetAttribute('type','macro')
				buttons[mode]=button
				button:SetScript('PostClick',tapReadback)
			end
			button:SetScript('PreClick',function(_,_,down)
				local intended=button.nearestSide or mode
				if not down and mode~='Any' then
					pressed[mode]=nil
					if owner==mode then
						local releasedMode=Targeting.aimMode
						finishRelease(button,releasedMode,releaseAim('released'))
					end
					return
				end
				if down and button.nearestOnPress then
					button.tapMode,button.beforeTap=intended,tapTarget()
					tapNote('requested',intended,InCombatLockdown() and 'combat press' or 'press',true)
				end
				if CPAPI.IsCamelotVersion then
					if pressed[mode] then return end
					if not useProxy() then aimTrace('restricted',mode,'context changed');return end
					pressed[mode]=true
					if pressed.Friendly and pressed.Hostile then releaseAim('cancelled');return end
				end
				if down then
					if Targeting.aimMode==intended then return end
					releaseAim('replaced')
					if mode~='Any' then pressed[mode]=true end
					Targeting.aimMoved,Targeting.aimChanged=false,false
					Targeting.multiple=pressed.Friendly and pressed.Hostile
					Targeting.lastHoldInput=GetTime and GetTime()
					aimTrace('input',intended,'stick')
					local desired=intended==mode and filter or filters[intended]
					if desired==nil or not pcall(C_GamepadTargeting.SetFilter,desired) or not pcall(C_GamepadTargeting.Enable) then
						pressed[mode]=nil
						aimTrace('rejected',intended,'native request rejected')
						return
					end
					Targeting.aimMode,owner=intended,mode
					db:TriggerEvent('OnAimHold',true)
					aimTrace('requested',intended,'awaiting selection')
				elseif Targeting.aimMode==mode then releaseAim('released') end
			end)
		end
	end
	configureNearest()
	db:RegisterSafeCallback('Settings/trgtNearestOnPress',configureNearest,Targeting)
	if CPAPI.IsCamelotVersion then
		if CVarCallbackRegistry and CVarCallbackRegistry.RegisterCallback then
			CVarCallbackRegistry:RegisterCallback('GamepadSwapTargetModifiers',function()
				db:RunSafe(configureNearest)
			end,Targeting)
		end
		refreshHoldOwner()
		db:RegisterCallback('OnNativeNavigationChanged',function()
			cancelHold('context')
			db:RunSafe(refreshHoldOwner)
		end,Targeting)
	end
	db:RegisterCallback('OnCursorShow',function() cancelHold('cursor') end,Targeting)
	db:RegisterCallback('OnControllerDisconnected',function() cancelHold('disconnect') end,Targeting)
	db:RegisterCallback('OnDesktopInputChanged',function(_,desktop) if desktop then cancelHold('desktop') end end,Targeting)
	Targeting.PLAYER_LEAVING_WORLD = function() cancelHold('leaving') end
	Targeting:RegisterEvent('PLAYER_LEAVING_WORLD')
end

function Targeting:OnDataLoaded()
	if (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) and CPAPI.CanTargetAny and CPAPI.CanTargetAny() then db:RunSafe(setupDirectional) end
	for varID, proxy in pairs(self.DirectProxy) do
		proxy:Set(db(varID))
	end
	return CPAPI.BurnAfterReading;
end

---------------------------------------------------------------
-- Events
---------------------------------------------------------------
function Targeting:PLAYER_SOFT_ENEMY_CHANGED()
	Acquire(Enemy, GetUnitGUID(Enemy.unit))
	self:RequestTooltipUpdate()
end

function Targeting:PLAYER_SOFT_FRIEND_CHANGED()
	Acquire(Friend, GetUnitGUID(Friend.unit))
	self:RequestTooltipUpdate()
end

function Targeting:PLAYER_TARGET_CHANGED()
	if Aim.held then
		if self.aimMode then self.aimChanged=true end
		local present=CPAPI.Scrub(UnitExists('target'))
		local eligible=present and (self.aimMode=='Friendly' and UnitCanAssist or self.aimMode=='Hostile' and UnitCanAttack)
		local match=eligible and CPAPI.Scrub(eligible('player','target'))
		aimTrace('target event',self.aimMode or 'native',not present and 'empty or restricted' or match and 'matching relation' or 'present, eligibility unverified')
	end
	Aimed.guid = nil;
	self:RequestTooltipUpdate()
end

function Targeting:OnAimHold(held)
	Aim.isReleasing = not held;
	if held then
		Aim.held, Aimed.guid = true, nil;
		return self:RequestTooltipUpdate();
	end
	RunNextFrame(function()
		if not Aim.isReleasing then return end;
		Aim.held, Aim.isReleasing = false, nil;
		Acquire(Aimed, GetUnitGUID(Aimed.unit))
		Aimed.since = GetTime();
		self:RequestTooltipUpdate()
	end)
end

db:RegisterCallback('OnAimHold', Targeting.OnAimHold, Targeting)
db:RegisterCallbacks(Targeting.OnTooltipSourceChanged, Targeting,
	'OnCursorShow','OnCursorHide',
	'Settings/trgtAimTooltip',
	'Settings/trgtEnemyTooltip',
	'Settings/trgtFriendTooltip',
	'Settings/trgtHardTooltip',
	'Settings/trgtInteractTooltip',
	'Settings/trgtTooltipOnPlate'
);

---------------------------------------------------------------
do -- Interact tooltip and nameplate handling
---------------------------------------------------------------
	local InteractNamePlate = db.Data.Cvar('SoftTargetNameplateInteract');
	local UNIT_PLATE = { anchor = 'Icon'; offset = 10; decorate = true };
	local NAME_PLATE = { anchor = 'Icon'; offset = 0;  decorate = true };

	local function GetInteractPlate(plate)
		return (CPAPI.IsRetailVersion or CPAPI.HasForeverInteractPlate and db('trgtShowInteractNameplate')) and not UnitCanAttack('player', Interact.unit) and plate or nil;
	end

	local function SetTooltipToInteractUnit(guid)
		return ShowUnit(Interact.unit, guid, GetInteractPlate(UNIT_PLATE))
	end

	local function SetTooltipToUnitName(guid)
		local name = UnitName(Interact.unit)
		if not name then return false end;
		Place(Interact.unit, guid, GetInteractPlate(NAME_PLATE))
		GameTooltip:SetText(name, NORMAL_FONT_COLOR:GetRGB())
		GameTooltip:Show()
		return true;
	end

	local function CanInteractWithObject(guid)
		if guid:match('GameObject') then
			-- Can't determine interaction range for objects,
			-- so we just assume it's in range.
			return true;
		end
		-- HACK: CanLootUnit returns whether interaction is in range for all NPCs.
		return select(2, CanLootUnit(guid))
	end

	function Interact:Poll(now)
		local guid = self.guid;
		if not ( guid and db:GetCVar('SoftTargetTooltipInteract', false) ) then return end;
		if ( UnitIsPlayer(self.unit) or not CanInteractWithObject(guid) ) then return end;
		local expiry = GetExpiry(self.since)
		if ( expiry > now ) then
			return guid, expiry;
		end
	end

	-- The world cursor and SetUnit("anyinteract") are different native
	-- providers. Never copy a mouse line without a matching public GUID.
	local nodes, labels = {}, {}
	if CPAPI.IsCamelotVersion then
		-- Forever 1.60.1.71346. Indexed mining and herbalism objects.
		-- Shared rows are skill bands.
		local function resource(skill, required, yellow, green, grey, ...)
			local row = {skill, required, yellow, green, grey}
			for i = 1, select('#', ...) do nodes[select(i, ...)] = row end
		end
		resource(182, 1, 25, 65, 100, 1618, 3724, 657382, 657456, 1617, 3725, 657380, 657457, 656160, 657454, 656161, 657455)
		resource(182, 15, 40, 80, 115, 1619, 3726, 657383, 657458)
		resource(182, 50, 75, 115, 150, 1620, 3727, 657384, 657459)
		resource(182, 70, 95, 135, 170, 1621, 3729, 657385, 657460)
		resource(182, 85, 110, 150, 185, 2045, 618987, 657394)
		resource(182, 100, 125, 165, 200, 1622, 3730, 657386, 657461)
		resource(182, 115, 140, 180, 215, 1623, 657387)
		resource(182, 120, 145, 185, 220, 1628, 657389)
		resource(182, 125, 150, 190, 225, 1624, 657388, 439557)
		resource(182, 150, 175, 215, 250, 2041, 657390)
		resource(182, 160, 185, 225, 260, 2042, 657391)
		resource(182, 170, 195, 235, 270, 2046, 657397)
		resource(182, 185, 210, 250, 285, 2043, 657392)
		resource(182, 195, 220, 260, 295, 2044, 657393)
		resource(182, 205, 230, 270, 305, 2866, 657395, 439627)
		resource(182, 210, 235, 275, 310, 142140, 180165, 657396)
		resource(182, 220, 245, 285, 320, 142141, 176642, 657398, 657468)
		resource(182, 230, 255, 295, 330, 142142, 176636, 180164, 657399, 657462)
		resource(182, 235, 260, 300, 335, 142143, 183046, 657400)
		resource(182, 245, 270, 310, 345, 142144, 657401)
		resource(182, 250, 275, 315, 350, 142145, 176637, 657402, 657463, 439810, 439762)
		resource(182, 260, 285, 325, 360, 176583, 176638, 180167, 657403, 657464)
		resource(182, 270, 295, 335, 370, 176584, 176639, 180168, 657404, 657465)
		resource(182, 280, 305, 345, 380, 176586, 176640, 180166, 657405, 657466)
		resource(182, 285, 310, 350, 385, 176587, 176641, 657408, 657467)
		resource(182, 290, 315, 355, 390, 176588, 657406)
		resource(182, 300, 325, 365, 400, 176589, 657409)
		resource(186, 1, 25, 65, 100, 1731, 2055, 3763, 103713, 181248, 562111, 656332, 656333)
		resource(186, 65, 90, 130, 165, 1732, 2054, 3764, 103711, 181249, 1610, 1667)
		resource(186, 75, 100, 140, 175, 1733, 105569, 73940, 2653)
		resource(186, 125, 150, 190, 225, 1735, 73939, 439558)
		resource(186, 150, 175, 215, 250, 19903)
		resource(186, 155, 180, 220, 255, 1734, 150080, 181109, 73941)
		resource(186, 175, 200, 240, 275, 2040, 150079, 176645, 123310, 439628)
		resource(186, 230, 255, 295, 330, 165658, 2047, 150081, 181108, 123309)
		resource(186, 245, 270, 310, 345, 324, 150082, 176643, 123848, 439778, 439815)
		resource(186, 275, 300, 340, 375, 180215, 175404, 177388)
		resource(186, 300, 325, 365, 400, 566779)
		resource(186, 305, 330, 370, 405, 181068, 181069)
	end

	local function note(...)
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(...) end
	end
	local function public(value)
		if issecretvalue and issecretvalue(value) or issecrettable and type(value)=='table' and issecrettable(value) then
			return nil, true
		end
		return value
	end
	local function skillName(skill)
		if labels[skill] then return labels[skill] end
		local api = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
		local name = api and public(api(skill))
		if type(name)~='string' or name=='' then
			name = skill==186 and MINING or skill==182 and HERBALISM or skill==393 and SKINNING
		end
		if type(name)~='string' or name=='' then
			if GetLocale():sub(1,2)~='en' then return end
			name = skill==186 and 'Mining' or skill==182 and 'Herbalism' or 'Skinning'
		end
		labels[skill] = name
		return name
	end
	local function requirement(skill, rank, name)
		name = name or skillName(skill)
		if name and ITEM_MIN_SKILL then return ITEM_MIN_SKILL:format(name,rank) end
	end
	local function difficulty(band)
		local api = C_SkillInfo
		if not (api and api.GetSkillLineInfoByID and QuestDifficultyColors) then return end
		local info, restricted = public(api.GetSkillLineInfoByID(band[1]))
		if restricted then return end
		local rank, name
		if info then
			if public(info.skillID)~=band[1] or public(info.isHeader)~=false then return end
			if not (public(info.rank) and public(info.tempPoints) and public(info.modifier)) then return end
			rank = info.rank + info.tempPoints + info.modifier
			name = public(info.name)
		elseif api.GetNumSkillLines and api.GetNumSkillLines()>0 then
			rank = 0 -- skill list available, profession not learned
		else return end
		local key = rank<band[2] and 'impossible' or rank<band[3] and 'verydifficult'
			or rank<band[4] and 'difficult' or rank<band[5] and 'standard' or 'trivial'
		return requirement(band[1],band[2],name), QuestDifficultyColors[key], key
	end
	local function skinText(unit)
		-- Only called for an explicit native Skinnable line. The native
		-- color decides difficulty, including exceptions to skill-up rules.
		if not CPAPI.IsCamelotVersion or not public(UnitIsDead(unit)) then return end
		local level = public(UnitLevel(unit))
		if not level or level<1 then return end
		return requirement(393,level<=10 and 1 or level<=20 and (level-10)*10 or level*5)
	end
	local function classify(text, corpse)
		if type(text)~='string' or text=='' then return end
		if text:sub(1,2)=='|c' then text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','') end
		if corpse and text==UNIT_SKINNABLE then return 393,true end
		local prefix = ITEM_MIN_SKILL and ITEM_MIN_SKILL:match('^(.-)%%')
		if prefix and prefix~='' and text:sub(1,#prefix)~=prefix then return end
		local function has(id)
			local name = skillName(id)
			return (name and text:find(name,1,true)) or (GetLocale():sub(1,2)=='en' and text:find(id==186 and 'Mining' or id==182 and 'Herbalism' or 'Skinning',1,true))
		end
		if corpse then
			if has(393) then return 393 end
		elseif has(186) then return 186
		elseif has(182) then return 182 end
	end
	local function region(i) return _G['GameTooltipTextLeft'..i] end
	local function readNative(data,guid,corpse,cursor)
		if not data then return end
		local id,secret = public(data.guid)
		if secret or (id and id~=guid) or (cursor and not id and GetUnitGUID('mouseover')~=guid) then return end
		local lines=public(data.lines)
		if not lines then return end
		for i=2,#lines do
			local line=public(lines[i])
			local text=line and public(line.leftText)
			local skill,marker=classify(text,corpse)
			if skill then return text,public(line.leftColor),skill,marker end
		end
	end
	local function owns(guid)
		return Active.source==Interact and Active.guid==guid and Interact.guid==guid
			and Shown.guid==guid and Shown.unit==Interact.unit and GameTooltip:IsOwned(Shown.owner)
			and GameTooltip:IsShown() and not ConsolePort:IsCursorActive()
	end
	local function stop()
		if not gathering.guid then return end
		gathering.guid,gathering.dirty,gathering.hint=nil,nil,nil
		Targeting:UnregisterEvent('SKILL_LINES_CHANGED')
		Targeting:UnregisterEvent('PLAYER_EQUIPMENT_CHANGED')
		local retained=Targeting:IsEventRegistered('SKILL_LINES_CHANGED') or Targeting:IsEventRegistered('PLAYER_EQUIPMENT_CHANGED')
		note('gatherCleanup',retained and 'mismatch' or 'observed',false,retained,'skill listeners after release')
	end
	gathering.stop=stop
	local function watch(guid)
		if gathering.guid==guid then return end
		gathering.guid=guid
		Targeting:RegisterEvent('SKILL_LINES_CHANGED')
		Targeting:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
	end

	local function gather(guid)
		local id=tonumber(guid:match('^GameObject%-.+%-(%d+)%-%x+$') or '')
		local band=nodes[id]
		local corpse=not id and guid:match('^Creature%-') and public(UnitIsDead(Interact.unit))
		if not id and not corpse then return end
		local token,hidden=public(UnitGUID(Interact.unit))
		local soft,masked=public(UnitGUID('softinteract'))
		if hidden or masked or (token and token~=guid) or (not token and soft~=guid) or not owns(guid) then
			if band then note('gatherSource',(hidden or masked) and 'restricted' or 'unverified',id,nil,'identity or owner unavailable') end
			return
		end
		local text,color,skill,marker,lineIndex,source
		local n=GameTooltip:NumLines()
		for i=2,n do
			local font=region(i)
			if font then
				local label,secret=public(font:GetText())
				if secret then note('gatherSource','restricted',id,nil,'unreadable unit line');return end
				skill,marker=classify(label,corpse)
				if skill then
					text,lineIndex,source=label,i,'displayed unit'
					local r,g,b=font:GetTextColor()
					color={r=r,g=g,b=b}
					break
				end
			end
		end
		local api=C_TooltipInfo
		if not text and api and api.GetUnit and soft==guid then
			text,color,skill,marker=readNative(public(api.GetUnit('softinteract')),guid,corpse)
			source='soft unit'
		end
		if not text and api and api.GetWorldCursor then
			text,color,skill,marker=readNative(public(api.GetWorldCursor()),guid,corpse,true)
			source='matched world'
		end
		if not text and not band then return end
		watch(guid)
		if band and skill and skill~=band[1] then
			note('gatherSource','mismatch',band[1],skill,'profession conflict');return
		end
		if text and band and not text:find('%d') and not text:find('|c',1,true) then
			text=requirement(skill,band[2]) or text
		elseif marker then
			text=skinText(Interact.unit) or text
		elseif not text then
			local tier
			text,color,tier=difficulty(band)
			skill,source=band[1],tier or 'skill unavailable'
		end
		if text and band and not color then
			local fallback,tint=difficulty(band)
			if text==fallback then color=tint;source='unit text and skill tint' end
		end
		if not text or not color or not (public(color.r) and public(color.g) and public(color.b)) then
			note('gatherSource','unverified',skill,id,text and 'missing native tint' or source)
			return
		end
		if not owns(guid) or (GetUnitGUID(Interact.unit) or GetUnitGUID('softinteract'))~=guid then
			note('gatherSource','unverified',skill,id,'owner changed before display');return
		end
		note('gatherSource','observed',skill,id,source)
		if lineIndex then
			if public(region(lineIndex):GetText())~=text then region(lineIndex):SetText(text) end
		else
			lineIndex=n+1
			GameTooltip:AddLine(text,color.r,color.g,color.b)
		end
		return lineIndex,text,color
	end

	local function verify(guid,index,text,color,hint)
		local font=region(index)
		local prompt=hint and region(GameTooltip:NumLines())
		local r,g,b=font:GetTextColor()
		local match=owns(guid) and public(font:GetText())==text
			and math.abs(r-color.r)<.005 and math.abs(g-color.g)<.005 and math.abs(b-color.b)<.005
			and (not hint or index<GameTooltip:NumLines() and prompt and public(prompt:GetText())==hint)
		note('gatherLine',match and 'observed' or 'mismatch',index,GameTooltip:NumLines(),'text, RGB, prompt order and owner')
	end
	local function append(guid)
		local ok,index,text,color=pcall(gather,guid)
		if not ok then note('gatherSource','failed',nil,nil,'contextual requirement lookup') end
		if Active.source~=Interact or Active.guid~=guid or not GameTooltip:IsOwned(Shown.owner) then return end
		local hint
		if db('trgtShowInteractHint') and not UnitCanAttack('player', Interact.unit) then
			local slug=db.Hotkeys:GetButtonSlugForBinding('INTERACTTARGET',false,true)
			if slug then
				hint=('%s %s'):format(slug,UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_INTERACT)
				GameTooltip:AddLine(hint,WHITE_FONT_COLOR:GetRGB())
			end
		end
		if hint or (ok and index) then GameTooltip:Show() end
		if gathering.guid==guid then gathering.hint=hint end
		if ok and index and not pcall(verify,guid,index,text,color,hint) then
			note('gatherLine','unverified',index,nil,'restricted readback')
		end
	end
	function Interact:Show(guid)
		if not SetTooltipToInteractUnit(guid) and not SetTooltipToUnitName(guid) then
			return false;
		end
		append(guid)
	end
	gathering.append=append
	local function changed()
		if gathering.guid and owns(gathering.guid) then
			gathering.dirty=true
			Targeting:RequestTooltipUpdate()
		end
	end
	Targeting.SKILL_LINES_CHANGED=changed
	Targeting.PLAYER_EQUIPMENT_CHANGED=changed
	if GameTooltip.RebuildFromTooltipInfo then
		hooksecurefunc(GameTooltip,'RebuildFromTooltipInfo',function()
			local guid=gathering.guid
			if not guid or not owns(guid) then return end
			local last=region(GameTooltip:NumLines())
			if not last or (gathering.hint and CPAPI.Scrub(last:GetText())==gathering.hint) then return end
			append(guid)
		end)
	end

	function Interact:SetNamePlateShown(shown)
		if ( (CPAPI.IsRetailVersion or CPAPI.HasForeverInteractPlate) and db('trgtShowInteractNameplate') and self.plateShown ~= shown ) then
			self.plateShown = shown;
			InteractNamePlate:Set(shown)
		end
	end

	function Targeting:PLAYER_SOFT_INTERACT_CHANGED(_, guid)
		Acquire(Interact, CPAPI.Scrub(guid))
		self:RequestTooltipUpdate()
	end

	function Targeting:NAME_PLATE_UNIT_ADDED(unitID)
		self:OnTooltipPlateAdded(unitID)
		if CPAPI.Scrub(UnitIsUnit(unitID, Interact.unit)) then
			Acquire(Interact, GetUnitGUID(unitID))
			if ( Active.source == Interact ) then
				Active.guid = nil;
			end
			self:RequestTooltipUpdate()
		end
	end
end
