-- Credit: https://github.com/Nevcairiel/Bartender4/blob/master/HideBlizzard.lua
local _, env = ...;
local Frame = GetFrameMetatable().__index;
local Purge = CPAPI.Purge;

local function purgeFromDispatchers(button)
	if ActionBarActionEventsFrame then
		Purge(ActionBarActionEventsFrame.frames, button)
	end
	if ActionBarButtonUpdateFrame then
		Purge(ActionBarButtonUpdateFrame.frames, button)
	end
end

local function hideEditModeFrame(frame, clearEvents)
	if not frame then return end;
	if CPAPI.ObserveBarSetup then CPAPI.ObserveBarSetup(frame,'before') end
	if clearEvents then
		Frame.UnregisterAllEvents(frame)
	end
	Purge(frame, 'isShownExternal')
	Frame.Hide(frame)
	Frame.SetParent(frame, env.UIHandler)
	if CPAPI.ObserveBarSetup then CPAPI.ObserveBarSetup(frame,'after') end
end

local function hideActionButton(button)
	-- Hidden Retail bars already own visibility. Their children stay in Blizzard event tables.
	if not button or CPAPI.IsRetailVersion then return end;
	Frame.Hide(button)
	Frame.UnregisterAllEvents(button)
	Frame.SetAttributeNoHandler(button, 'statehidden', true)
	purgeFromDispatchers(button)
end

local function hideBarButtons(prefix)
	-- Retail continues to dispatch slot and cooldown events to hidden buttons.
	-- The hidden parent already controls visibility. Leave button state native.
	if CPAPI.IsRetailVersion then return end
	for i = 1, 12 do hideActionButton(_G[prefix .. i]) end
end

function env.UIHandler:HideBagsBar()
	if BagsBar and ( BagsBar:GetParent() ~= self ) then
		hideEditModeFrame(BagsBar, true)
	end
end

local function NPE_LoadUI()
	if not (Tutorials and Tutorials.AddSpellToActionBar) then return end

	-- Action Bar drag tutorials
	Tutorials.AddSpellToActionBar:Disable()
	Tutorials.AddClassSpellToActionBar:Disable()

	-- these tutorials rely on finding valid action bar buttons, and error otherwise
	Tutorials.Intro_CombatTactics:Disable()

	-- enable spell pushing because the drag tutorial is turned off
	Tutorials.AutoPushSpellWatcher:Complete()
end


-- Keep native events, shown flags, anchors and secure binding owners intact.
-- A visible clipping parent masks drawing and hit testing without firing the
-- controller manager's OnHide, which would release its registered bindings.
local nativeBars={'MainActionBar','MultiBarBottomLeft','MultiBarBottomRight','MultiBarRight','MultiBarLeft','MultiBar5','MultiBar6','MultiBar7'}
local parents,clips={},{}
local managerParent,ready,automatic,desktop,applied,editing,quick
local function clip(parent)
	if not clips[parent] then
		local f=CreateFrame('Frame',nil,parent)
		f:SetSize(1,1);f:SetPoint('TOPRIGHT',UIParent,'BOTTOMLEFT',-4096,-4096)
		f:SetClipsChildren(true);clips[parent]=f
	end
	return clips[parent]
end
local function present()
	if not ready or InCombatLockdown() then return end
	local native=not not (editing or quick or automatic and desktop)
	if applied==native then return end
	local manager=env.Manager
	local desired=native and clip(managerParent) or managerParent
	if manager:GetParent()~=desired then Frame.SetParent(manager,desired) end
	local verified=manager:GetParent()==(native and clips[managerParent] or managerParent)
	for bar,parent in pairs(parents) do
		local target=native and parent or clip(parent)
		if bar:GetParent()~=target then Frame.SetParent(bar,target) end
		verified=verified and bar:GetParent()==target
	end
	applied=native
	CPAPI.JournalAdventure('hybridBars',verified and 'parentsObserved' or 'parentMismatch',native and 'native' or 'controller')
end
local function meaningfulPad(button)
	local devices=CPAPI.FeedbackDevices
	if devices and devices.transaction or CPAPI.IsTemporaryGameplayController and CPAPI.IsTemporaryGameplayController() then return false end
	local primary,secondary=CPAPI.GetCompanionControllerIDs()
	local active=C_GamePad.GetActiveDeviceID()
	if secondary and primary and active~=primary and active~=(C_GamePad.GetCombinedDeviceID and C_GamePad.GetCombinedDeviceID()) then return false end
	local state=C_GamePad.GetDeviceMappedState(primary or active)
	if not state then return false end
	if button then
		if not secondary then return true end
		for i,down in ipairs(state.buttons or {}) do
			if down and C_GamePad.ButtonIndexToBinding(i-1)==button then return true end
		end
	else
		for _,down in ipairs(state.buttons or {}) do if down then return true end end
		for i,stick in ipairs(state.sticks or {}) do
			local name=env.db.Gamepad.Index.Stick.ID[i]
			if (name=='Left' or name=='Right') and stick.len and stick.len>.45 then return true end
		end
	end
end
local function request(native,button)
	if not automatic or desktop==native then return end
	if native and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
	if not native and not meaningfulPad(button) then return end
	desktop=native
	CPAPI.HybridMouseMotion=nil
	CPAPI.HybridAwaitPad=native or nil
	if InCombatLockdown() then CPAPI.JournalAdventure('hybridBars','deferred',native and 'native' or 'controller') end
	present()
end
local moveToken=0
local function configure()
	automatic=not not env.db('automaticInputSwitching')
	desktop=automatic and not IsUsingGamepad()
	moveToken=moveToken+1
	CPAPI.HybridMouseMotion=nil
	CPAPI.HybridInput=automatic and request or nil
	CPAPI.HybridAwaitPad=automatic and desktop or nil
	if env.db.Mouse and env.db.Mouse.RefreshHybridInputs then env.db.Mouse:RefreshHybridInputs() end
	if automatic then env.UIHandler:RegisterEvent('GAME_PAD_ACTIVE_CHANGED')
	else env.UIHandler:UnregisterEvent('GAME_PAD_ACTIVE_CHANGED') end
	present()
end
function env.UIHandler:GAME_PAD_ACTIVE_CHANGED(active)
	moveToken=moveToken+1
	CPAPI.HybridMouseMotion=nil
	if not automatic or (CPAPI.FeedbackDevices and CPAPI.FeedbackDevices.transaction) then return end
	if active then return request(false) end
	if desktop or not IsUsingMouse() or IsGamePadCursorControlEnabled() then return end
	local token=moveToken
	local x,y=GetCursorPosition()
	local function motion()
		if token~=moveToken or desktop or not automatic or IsUsingGamepad() or not IsUsingMouse() or IsGamePadCursorControlEnabled() then return end
		local xx,yy=GetCursorPosition()
		if (xx-x)^2+(yy-y)^2>=36 then request(true) end
	end
	-- Reuse the cursor's existing throttled update during an undecided mouse transition.
	if env.db.Mouse and env.db.Mouse.enabled then CPAPI.HybridMouseMotion=motion else C_Timer.After(.12,motion) end
end
function env.UIHandler:HideBlizzard()
	managerParent=env.Manager:GetParent()
	for _,name in ipairs(nativeBars) do
		local bar=_G[name]
		if bar and not parents[bar] then
			parents[bar]=bar:GetParent() or UIParent
			env.Manager:CacheActionButtons(bar)
		end
	end
	ready=true
	env.db:RegisterCallback('Settings/automaticInputSwitching',configure)
	env:RegisterCallback('OnCombatLockdown',function(_,locked) if not locked then present() end end,self)
	EventRegistry:RegisterCallback('EditMode.Enter',function() editing=true;present() end,self)
	EventRegistry:RegisterCallback('EditMode.Exit',function() editing=false;present() end,self)
	EventUtil.ContinueOnAddOnLoaded('Blizzard_QuickKeybind',function()
		if not QuickKeybindFrame then return end
		quick=QuickKeybindFrame:IsShown()
		QuickKeybindFrame:HookScript('OnShow',function() quick=true;present() end)
		QuickKeybindFrame:HookScript('OnHide',function() quick=false;present() end)
		present()
	end)
	configure()
	---------------------------------------------------------------
	-- HUD frames
	for frame, clearEvents in pairs({
		BagsBar                  = CPAPI.IsCamelotVersion;
	--	MicroButtonAndBagsBar    = false;
		MicroMenu                = CPAPI.IsCamelotVersion;
	--	MultiCastActionBarFrame  = false;
		PetActionBar             = true;
		PossessActionBar         = true;
	--	StanceBar                = true;
		StatusTrackingBarManager = false;
		OverrideActionBar        = true;
	}) do
		hideEditModeFrame(_G[frame], clearEvents)
	end
	for i = 1, NUM_OVERRIDE_BUTTONS or 6 do
		hideActionButton(_G['OverrideActionBarButton' .. i])
	end
	for i = 1, NUM_PET_ACTION_SLOTS or 10 do
		hideActionButton(_G['PetActionButton' .. i])
	end
	for i = 1, NUM_POSSESS_SLOTS or 2 do
		hideActionButton(_G['PossessButton' .. i])
	end

	---------------------------------------------------------------
	-- Native gamepad bar
	if CPAPI.IsCamelotVersion then
		env.UIHandler:HideGamepadBar()
	end

	---------------------------------------------------------------
	-- Misc
	if C_AddOns.IsAddOnLoaded('Blizzard_NewPlayerExperience') then
		NPE_LoadUI()
	elseif _G.NPE_LoadUI ~= nil then
		hooksecurefunc('NPE_LoadUI', NPE_LoadUI)
	end
end
---------------------------------------------------------------
-- Native gamepad bar (Forever)
---------------------------------------------------------------
local hideGamepadBar;
function hideGamepadBar()
	local frame = GamepadMainActionBarFrame;
	if CPAPI.IsNativeNavigationActive() or not frame then return end;
	if InCombatLockdown() then
		return env.db:RunSafe(hideGamepadBar);
	end
	Frame.Hide(frame)
end

function env.UIHandler:HideGamepadBar()
	if not GamepadMainActionBarFrame then return end;
	hideGamepadBar()
	if not self.gamepadBarHooked then
		self.gamepadBarHooked = true;
		hooksecurefunc(GamepadMainActionBarFrame, 'Show', hideGamepadBar)
	end
end
