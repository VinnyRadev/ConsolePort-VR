local env, _, _, L = CPAPI.GetEnv(...);
---------------------------------------------------------------
local Panel = { name = BINDING_HEADER_ACTIONBAR };
---------------------------------------------------------------
local RenderSettings, Button, Divider;

function Panel:OnLoad()
	CPAPI.Start(self)
	self:Reindex()
	self:SetActiveCategory(GENERAL, self.index[ACTIONBARS_LABEL][GENERAL])
end

function Panel:OnDefaults()
	local source  = env('Settings')
	local changed = CopyTable(source)
	wipe(source)
	source.vrDefaults30=true
	for varID in pairs(changed) do
		env:TriggerEvent('Settings/'..varID, env(varID))
	end
	CPAPI.Log('Action bar settings have been reset to default.')
end

function Panel:RenderSettings()
	local settings = RenderSettings(self)
	if not settings then return end;

	settings:InsertAtIndex(Button:New({
		text  = L'Open Designer';
		atlas = 'RedButton-Expand';
		callback = GenerateClosure(self.OpenDesigner, self);
	}), 2)
	settings:InsertAtIndex(Divider:New(), 3)
end

function Panel:OpenDesigner()
	ConsolePortConfig:Hide()
	env:TriggerEvent('OnConfigToggle')

	C_Timer.After(0.1, function()
		-- HACK: Switch to layout tab, but we have to wait
		-- for the config to clear dirty state.
		env.Config.SettingsContainer.Tabs:SelectAtIndex(2)
	end)
end

ConsolePort:RegisterConfigCallback(function(self, configEnv)
	local Settings = CreateFromMixins(
		configEnv.SettingsPanel,
		configEnv.SettingsRenderer,
		Panel
	);

	RenderSettings = configEnv.SettingsPanel.RenderSettings;
	Button         = configEnv.Elements.Button;
	Divider        = configEnv.Elements.Divider;

	Settings:Init()

	Settings:AddProvider(function(AddSetting)
		foreach(self.Variables, function(var, data)
			local head = data.head or MISCELLANEOUS;
			local main = data.main or SETTINGS;
			if var:match('^LAB.*Font') or var:match('^LAB.*Offset') or var:match('^LAB.*Anchor') or var:match('^LAB.*Justify') then
				head=ADVANCED_LABEL
			end
			if data.hide then
				return;
			end
			AddSetting(main, head, {
				varID    = var;
				field    = data;
				sort     = data.sort;
				type     = configEnv.Elements.Setting;
				registry = self;
			});
		end)
	end)

	-- The dedicated editor owns action-slot search.
	local excludeSearch = false;
	Settings:AddProvider(GenerateClosure(configEnv.ActionBarsProvider,
		ACTIONBARS_LABEL,
		KEY_BINDINGS_MAC,
		excludeSearch
	));

	Settings:AddMutator(function(_, _, interface)
		interface[ACTIONBARS_LABEL][GENERAL].sort = 1;
		local mappings = interface[ACTIONBARS_LABEL][KEY_BINDINGS_MAC];
		if mappings then mappings.sort = 2 end
	end)

	configEnv:CreatePanel(Settings)
end, env)