local DP, env, db, _, L = 1, CPAPI.GetEnv(...);
local Settings = env:GetContextPanel();

-----------------------------------------------------------
-- Sorting
-----------------------------------------------------------
do local GroupOrder = {
		['Controller & Input'] = 1, ['Camera & Movement'] = 2,
		['HUD & Action Bars'] = 3, ['Rings'] = 4, ['Quality of Life'] = 5,
		['Controller Immersion'] = 6, ['System & Maintenance'] = 7,
	};

	function Settings.GroupSort(_, a, b)
		local iA, iB = GroupOrder[a], GroupOrder[b];
		if iA and not iB then
			return true;
		elseif iB and not iA then
			return false;
		elseif iA and iB then
			return iA < iB;
		else
			return a < b;
		end
	end
end

-----------------------------------------------------------
-- Addon settings
-----------------------------------------------------------
local hiddenPreferences = {
	bindingCatchTime = true, interactCondition = true, gameMenuScale = true, gameMenuFontSize = true,
	UIholdRepeatDelay = true, UIholdRepeatDelayFirst = true, UIleaveCombatDelay = true, UIpointerSize = true,
	UIpointerOffset = true, UItravelTime = true, keyboardDictPattern = true, keyboardDictAlphabet = true,
	mouseAutoClearCenter = true, mouseFreeCursorEnableTime = true, doubleTapTimeout = true, raidCursorPointerSize = true,
	raidCursorPointerOffset = true, raidCursorTravelTime = true, unitHotkeyTokens = true, aimIndicatorTilt = true,
	unitHotkeyGhostAlpha = true, unitHotkeySize = true, UIscale = true, unitHotkeyOffsetX = true,
	unitHotkeyOffsetY = true, unitHotkeyOffsetFL = true, unitHotkeyColor1 = true, unitHotkeyColor2 = true,
	unitHotkeyColor3 = true, unitHotkeyColor4 = true, unitHotkeyColor5 = true, unitHotkeyColor6 = true,
	unitHotkeyColor7 = true, unitHotkeyColor8 = true,
}
local function category(var, main, head)
	if var == 'automaticInputSwitching' then return 'Controller & Input', 'Controller Setup' end
	if head == 'Character Synchronization' then return 'System & Maintenance', head end
	if var == 'vrBugSound' then return 'System & Maintenance', 'VR Journal' end
	if var == 'useCharacterSettings' or var == 'bindingAutomaticBackup' then return 'System & Maintenance', 'Profiles & Backup' end
	if head == 'Controller Immersion' or var == 'showControllerBattery' then
		return 'Controller Immersion', var == 'companionMode' and 'VR Companion' or 'Controller Feedback'
	end
	if head == 'Rings' or head == 'Radial Menus' then
		if var == 'ringGeneratepets' or var:match('^ringPet') then return 'Rings', 'Battle Pet Preferences' end
		if var:match('^ringMount') then return 'Rings', 'Mount Preferences' end
		if var:match('^ringGenerate') or var == 'smartCommunicationRing' or var == 'ringAutoExtra' then return 'Rings', 'Automatic Ring Generation' end
		if var == 'ringPosition' or var == 'radialScale' or var == 'radialPreferredSize' or var:match('Color$') then return 'Rings', 'Appearance & Position' end
		return 'Rings', 'Ring Controls'
	end
	if var:match('^dc7') or var:match('^mvmt') then return 'Camera & Movement', head end
	if var:match('^autoSell') or var == 'smartBagCleanup' or var == 'useCustomLootFrame' or var == 'useGlobalLootTooltip' then return 'Quality of Life', 'Inventory & Loot' end
	if head == 'Quality of Life' or var == 'smartFishingBinding' then return 'Quality of Life', 'Gameplay Assistance' end
	if head == 'World Map' then return 'Quality of Life', head end
	if var == 'UIscale' or var == 'showAbilityBriefing' then return 'HUD & Action Bars', 'HUD Appearance' end
	if head == 'Power Level' or head == 'Tooltips' or head == ACTIONBARS_LABEL then return 'HUD & Action Bars', head end
	if var:match('^crosshair') or var:match('^aimIndicator') or var == 'reticleSwingTimer' then return 'HUD & Action Bars', 'Aiming Indicators' end
	if head == 'Reticle' then return 'Controller & Input', 'Mouse & Interaction' end
	if head == GENERAL then return 'System & Maintenance', 'Profiles & Backup' end
	return 'Controller & Input', head
end
Settings:AddProvider(function(AddSetting)
	foreach(db.Variables, function(var, data)
		local head = data.head or MISCELLANEOUS;
		local main = data.main or SETTINGS;
		if data.hide or hiddenPreferences[var] then
			return;
		end
		main, head = category(var, main, head)
		AddSetting(main, head, {
			varID = var;
			field = data;
			sort  = data.sort;
			type  = env.Elements.Setting;
		});
	end)
end)

-----------------------------------------------------------
-- Modules
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting)
	local function shortcut(main, head, name, callback)
		AddSetting(main, head, {
			type = env.Elements.Button, text = name, field = {name = name},
			atlas = 'RedButton-Expand', callback = callback, sort = 1000,
		})
	end
	if CPAPI.OpenAdventure then
		shortcut('Quality of Life','Gameplay Assistance','Adventure dashboard',function()
			CPAPI.OpenAdventure('Adventure')
		end)
	end
	shortcut('System & Maintenance', 'Profiles & Backup', 'Back up settings', function()
		env:TriggerEvent('OnExportButtonClicked')
	end)
	shortcut('System & Maintenance', 'Profiles & Backup', 'Restore a backup', function()
		env:TriggerEvent('OnImportButtonClicked')
	end)
	if SlashCmdList and SlashCmdList.CPBUGJOURNAL then
		shortcut('System & Maintenance', 'VR Journal', 'Open VR Journal', SlashCmdList.CPBUGJOURNAL)
	end
	if C_AddOns and C_AddOns.IsAddOnLoaded('ConsolePort_Bar') then
		shortcut('HUD & Action Bars', 'HUD Appearance', 'Edit action bars and HUD', function()
			ConsolePortConfig:SetCurrentPanel(BINDING_HEADER_ACTIONBAR)
		end)
	end
end)

Settings:AddProvider(function(AddSetting, GetSortIndex)
	local main, head = 'System & Maintenance', 'Modules';
	local sort, toggle = GetSortIndex(main, head), env.Elements.ModuleToggle;
	for i, entry in db.Modules:Enumerate() do
		if ( not entry.hide and db.Modules:IsInstalled(entry) ) then
			local data = toggle:Data({
				entry = entry;
				varID = ('Module/%s'):format(entry.id);
			})
			data.type = toggle;
			data.sort = sort + i;
			AddSetting(main, head, data)
		end
	end
end)

-----------------------------------------------------------
-- Console settings (game native)
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local privateCVars = {
	GamePadEmulateTapWindowMs = true, GamePadOverlapMouseMs = true, CursorCenteredYPos = true, GamePadCursorSpeedStart = true,
	GamePadCursorSpeedAccel = true, GamePadCursorSpeedMax = true, GamePadTouchCursorMoveThreshold = true, GamePadTouchCursorAccel = true,
	GamePadTouchCursorSpeed = true, GamePadTouchTapMaxMs = true, GamePadCameraLookMaxYaw = true, GamePadCameraLookMaxPitch = true,
	CameraFollowGamepadAdjustDelay = true, CameraFollowGamepadAdjustEaseIn = true,
	HardwareCursor=true, synchronizeBindings=true, synchronizeConfig=true, interactOnLeftClick=true, test_cameraDynamicPitch=true, test_cameraOverShoulder=true, SoftTargetTooltipLocked=true}
	local ConsoleCategoryMap = {
		Bindings  = 'Controller & Input';
		Camera    = 'Camera & Movement';
		Interact  = 'Controller & Input';
		Mouse     = 'Controller & Input';
		System    = 'System & Maintenance';
		Tooltips  = 'HUD & Action Bars';
		Touchpad  = 'Controller & Input';
	};

	local ConsoleListMap = {
		Bindings = KEY_BINDINGS_MAC;
		Camera   = CAMERA_LABEL;
		Interact = UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_INTERACT;
		Mouse    = 'Mouse & Interaction';
		System   = 'Client Preferences';
	};

	for head, group in pairs(db.Console) do
		local main = ConsoleCategoryMap[head] or 'System & Maintenance';
		local list = ConsoleListMap[head] or head;
		local sort = GetSortIndex(main, list);
		for i, data in ipairs(group) do
			-- Sanity check: if the cvar is nil, it does not exist in
			-- the current game version. Skip it.
			local value = GetCVar(data.cvar);
			if value ~= nil and not privateCVars[data.cvar] then
				data[DP] = (data[DP] or data.type()):Set(value);
				AddSetting(main, list, {
					varID = data.cvar;
					field = data;
					sort  = data.sort or (sort + i);
					type  = env.Elements.Cvar;
				});
			end
		end
	end
end)

-----------------------------------------------------------
-- Mapper profile settings (game native)
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local ProfileCategoryMap = {
		Movement = 'Camera & Movement';
		Camera   = 'Camera & Movement';
	};

	local ProfileListMap = {
		Camera = CAMERA_LABEL;
	};

	for head, group in pairs(db.Profile) do
		local main = ProfileCategoryMap[head] or 'Controller & Input';
		local list = ProfileListMap[head] or head;
		local sort = GetSortIndex(main, list);
		for i, data in ipairs(group) do
			if not data.hide then
				data[DP] = (data[DP] or data.data())
				AddSetting(main, list, {
					varID = data.path;
					field = data;
					sort  = sort + i;
					type  = env.Elements.Mapper;
				});
			end
		end
	end
end)

-----------------------------------------------------------
-- Binding presets and meta configuration
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local main, head = 'Controller & Input', KEY_BINDINGS_MAC;
	local sort = GetSortIndex(main, head);

	-- Toggle character bindings on/off
	AddSetting(main, head, {
		sort  = 0;
		type  = env.Elements.CharacterBindings;
		field = { before = true };
	})


end)

-----------------------------------------------------------
-- Bindings
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local main, head = 'Controller & Input', KEY_BINDINGS_MAC;
	local sort = GetSortIndex(main, head);
	local bindings = env.BindingInfo:GetEditorBindings()

	AddSetting(main, head, {
		sort  = sort + 1;
		type  = env.Elements.Title;
		text  = CATEGORIES;
		field = { after = true };
	})

	for category, set in env.table.spairs(bindings) do
		local list = category:trim();
		head = list == KEY_BINDINGS_MAC and ACTIONBARS_LABEL or KEY_BINDINGS_MAC;
		sort = GetSortIndex(main, head);
		for i, info in ipairs(set) do
			if info.name:match('^PREFACE') then
				AddSetting(main, head, {
					sort  = sort + i;
					type  = env.Elements.Subtitle;
					text  = _G[info.name] or info.name;
					field = {
						list = list;
						xtra = true;
					};
				})
			else
				AddSetting(main, head, {
					sort     = sort + i;
					type     = env.Elements.Binding;
					binding  = info.binding;
					readonly = info.readonly;
					field = {
						name = info.name;
						list = list;
						xtra = true;
					};
				})
			end
		end
	end
end)

-----------------------------------------------------------
-- Action bars
-----------------------------------------------------------
env.ActionBarsProvider = (function(main, head, excludeSearch, AddSetting, GetSortIndex)
	local sort = GetSortIndex(main, head);

	for groupID, container in db:For('Actionbar/Pages') do
		local shouldDrawBars = container();
		if shouldDrawBars then
			for barIndex, barID in ipairs(container) do
				local list, name, icon, prio;

				local stanceBarInfo = db.Actionbar.Lookup.Stances[barID];
				local sortGroup = groupID;
				if stanceBarInfo and stanceBarInfo.name then
					list = db.Actionbar:GetPrimaryName(barID);
					icon = stanceBarInfo.iconID;
					name = stanceBarInfo.name;
					prio = 0;
					sortGroup = db.Actionbar:GetPrimaryGroupID(barID);
				else
					list = db.Actionbar.Names[container];
					name = db.Actionbar.Names[barID];
					prio = 50;
				end

				AddSetting(main, head, {
					type = env.Elements.ActionbarMapper;
					sort = sort + sortGroup * 100 + prio + barIndex;
					bar  = barID;
					field = {
						name = name;
						list = list;
						icon = icon;
						advd = true;
						expd = list == PRIMARY;
						info = stanceBarInfo;
						excludeSearch = excludeSearch;
					};
				})
			end
		end
	end

	return 'OnShapeshiftFormInfoChanged', 'Settings/bindingShowExtraBars';
end);

-----------------------------------------------------------
-- Base customizations to data sets/provider
-----------------------------------------------------------
Settings:AddMutator(function(AddSetting, _, interface)
	-- Enforce the sort order of the main categories.
	
	interface['Controller & Input'][KEY_BINDINGS_MAC].sort = 1;

	-- Add custom device select setting.
	if CPAPI.SetSoleMainGamepad then
        AddSetting('Controller & Input', 'Controller Setup', {
            type = env.Elements.MainGamepad;
            sort = 1;
            field = { name='Press here to set main gamepad'; list=SYSTEM };
        })
    end
	local deviceSelect = env.Elements.DeviceSelect;
	local deviceSelectData = deviceSelect:Data()
	AddSetting('Controller & Input', 'Controller Setup', {
		varID = deviceSelectData.varID;
		field = deviceSelectData.field;
		type  = deviceSelect;
		sort  = 0;
	})
	interface['Controller & Input']['Controller Setup'].sort = 1;
end)

Settings:AddMutator(function(_, _, interface)
	-- Sort Gameplay/Bindings/Settings to appear before other categories.
	-- This is to force emulations to be shown first, but in an "advanced"
	-- category and therefore collapsed. Without the sort, it would first
	-- process the addon variables, which would put advanced first.
	--
	-- The reasoning behind this is to prevent accidental changes to the
	-- core settings by having them immediately visible when you open
	-- settings (touchscreens are especially prone to this).
	local core = SETTINGS;
	local data = interface['Controller & Input'][KEY_BINDINGS_MAC];
	table.sort(data, function(a, b)
		if a.field.list == core and b.field.list ~= core then
			return true;
		elseif a.field.list ~= core and b.field.list == core then
			return false;
		end
		return a.sort < b.sort;
	end)
end)