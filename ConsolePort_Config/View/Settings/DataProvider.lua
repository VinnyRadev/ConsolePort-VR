local DP, env, db, _, L = 1, CPAPI.GetEnv(...);
local Settings = env:GetContextPanel();

-----------------------------------------------------------
-- Sorting
-----------------------------------------------------------
do local GroupOrder = {
		['Controller'] = 1;
		['Bindings'] = 2;
		['Action Bars'] = 3;
		['Targeting & Interaction'] = 4;
		['Interface Navigation'] = 5;
		['Camera & Movement'] = 6;
		['HUD & Display'] = 7;
		['Automation & Quality of Life'] = 8;
		['Rings'] = 9;
		['VR Companion'] = 10;
		['System & Maintenance'] = 11;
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
local advancedPreferences = {
	bindingCatchTime = true;
	interactCondition = true;
	mouseAutoClearCenter = true;
	mouseFreeCursorEnableTime = true;
	radialActionDeadzone = true;
	radialClearFocusDeadzone = true;
	radialClearFocusTime = true;
	radialCosineDelta = true;
	scanContainers = true;
	trgtTooltipDelay = true;
}
local bySection = {
	['Controller Immersion']='Controller', ['Dynamic Camera']='Camera & Movement', ['Movement']='Camera & Movement',
	['Character Synchronization']='System & Maintenance', ['Quality of Life']='Automation & Quality of Life',
	['Tooltips']='HUD & Display', ['Power Level']='HUD & Display', ['World Map']='Interface Navigation',
	['Radial Menus']='Rings', ['Quick Menu']='Interface Navigation', ['Reticle']='Interface Navigation',
	[KEY_BINDINGS_MAC or 'Bindings']='Bindings', [ACTIONBARS_LABEL]='Action Bars',
}
local function category(var, main, head)
	if head == 'Character Synchronization' then return 'System & Maintenance' end
	if var == 'companionMode' then return 'VR Companion' end
	if var == 'showControllerBattery' then return 'Controller' end
	if var == 'vrBugSound' then return 'System & Maintenance' end
	if var:match('^ring') then return 'Rings' end
	if var:match('^dc7') or var:match('^mvmt') then return 'Camera & Movement' end
	if var:lower():find('hud',1,true) then return 'HUD & Display' end
	return bySection[head] or (main == BINDING_HEADER_TARGETING and 'Targeting & Interaction')
		or (main == INTERFACE_LABEL and 'Interface Navigation') or 'System & Maintenance'
end
Settings:AddProvider(function(AddSetting)
	foreach(db.Variables, function(var, data)
		local head = data.head or MISCELLANEOUS;
		local main = data.main or SETTINGS;
		if data.hide then
			return;
		end
		main = category(var, main, head)
		if advancedPreferences[var] then
			head=ADVANCED_LABEL
		end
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
-- Device profiles
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local numAddedDevices = 0;
	local deviceProfile = env.Elements.DeviceProfile;
	for name, device in db.Gamepad:EnumerateDevices() do
		if device.Layout and name == 'PlayStation 5' then
			local sort = GetSortIndex('Controller', GENERAL);
			local data = deviceProfile:Data({
				device = device;
				varID  = ('Gamepad/Template/Gamepads/%s'):format(name);
			});
			numAddedDevices = numAddedDevices + 1;
			data.type = deviceProfile;
			data.sort = sort + numAddedDevices;
			AddSetting('Controller', GENERAL, data);
		end
	end
end)

-----------------------------------------------------------
-- Console settings (game native)
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local privateCVars = {interactOnLeftClick=true, test_cameraDynamicPitch=true, test_cameraOverShoulder=true, SoftTargetTooltipLocked=true}
	local ConsoleCategoryMap = {
		Bindings  = 'Bindings';
		Camera    = 'Camera & Movement';
		Interact  = 'Targeting & Interaction';
		Mouse     = 'Interface Navigation';
		System    = 'System & Maintenance';
		Tooltips  = 'HUD & Display';
		Touchpad  = 'Controller';
	};

	local ConsoleListMap = {
		Bindings = KEY_BINDINGS_MAC;
		Camera   = CAMERA_LABEL;
		Interact = UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_INTERACT;
		Mouse    = 'Reticle';
		System   = GENERAL;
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
		local main = ProfileCategoryMap[head] or 'Controller';
		local list = ProfileListMap[head] or head;
		local sort = GetSortIndex(main, list);
		for i, data in ipairs(group) do
			data[DP] = (data[DP] or data.data())
			AddSetting(main, list, {
				varID = data.path;
				field = data;
				sort  = sort + i;
				type  = env.Elements.Mapper;
			});
		end
	end
end)

-----------------------------------------------------------
-- Binding presets and meta configuration
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local main, head = 'Bindings', KEY_BINDINGS_MAC;
	local sort = GetSortIndex(main, head);
	local list = L'Presets';

	-- Toggle character bindings on/off
	AddSetting(main, head, {
		sort  = 0;
		type  = env.Elements.CharacterBindings;
		field = { before = true };
	})

	-- Presets
	local function AddPreset(meta, preset, readonly, key, device)
		sort = GetSortIndex(main, head);
		local datapoint = {
			sort     = sort + 1;
			type     = env.Elements.BindingPreset;
			meta     = meta;
			preset   = preset;
			readonly = readonly;
			key      = key;
			device   = device;
			field    = {
				name = meta.Name;
				list = list;
				advd = true;
			};
		};
		return datapoint, AddSetting(main, head, datapoint)
	end

	for name, device in db.Gamepad:EnumerateDevices() do
		if name == 'PlayStation 5' then
			AddPreset({ Name = name; Icon = CPAPI.GetAsset([[Splash\Gamepad\DS5]]); }, nil, true, name, device)
		end
	end
end)

-----------------------------------------------------------
-- Bindings
-----------------------------------------------------------
Settings:AddProvider(function(AddSetting, GetSortIndex)
	local main, head = 'Bindings', KEY_BINDINGS_MAC;
	local sort = GetSortIndex(main, head);
	local bindings = env.BindingInfo:RefreshDictionary()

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
	
	interface['Bindings'][KEY_BINDINGS_MAC].sort = 1;

	-- Add custom device select setting.
	if CPAPI.SetSoleMainGamepad then
        AddSetting('Controller', GENERAL, {
            type = env.Elements.MainGamepad;
            sort = 1;
            field = { name='Press here to set main gamepad'; list=SYSTEM };
        })
    end
	local deviceSelect = env.Elements.DeviceSelect;
	local deviceSelectData = deviceSelect:Data()
	AddSetting('Controller', GENERAL, {
		varID = deviceSelectData.varID;
		field = deviceSelectData.field;
		type  = deviceSelect;
		sort  = 0;
	})
	interface['Controller'][GENERAL].sort = 1;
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
	local data = interface['Bindings'][KEY_BINDINGS_MAC];
	table.sort(data, function(a, b)
		if a.field.list == core and b.field.list ~= core then
			return true;
		elseif a.field.list ~= core and b.field.list == core then
			return false;
		end
		return a.sort < b.sort;
	end)
end)