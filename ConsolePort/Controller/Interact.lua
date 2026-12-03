---------------------------------------------------------------
-- Interact button
---------------------------------------------------------------
-- Simple interact button using center-fixed cursor, when given
-- macro condtions apply.

local _, db = ...;
local Interact = db:Register('Interact', CPAPI.DataHandler(ConsolePortInteract))

Interact:SetAttribute('_onstate-override', [[
	self:SetAttribute('enabled', newstate)
	self:RunAttribute('OnOverrideChanged', newstate)
]])
Interact:SetAttribute('OnOverrideChanged', CPAPI.ConvertSecureBody([[
	local action = ...;
	local slug, name = self:GetAttribute('slug'), self:GetName();
	if action then
		layers::Claim(name, 'OVERRIDE', slug, 'binding', action)
	else
		layers::Release(name, slug)
	end
]]))
Interact:SetAttribute('OnBindingsChanged', [[
	self:RunAttribute('OnOverrideChanged', self:GetAttribute('enabled'))
]])

function Interact:OnDataLoaded()
	local button = db('interactButton')
	local condition = db('interactCondition')

	self:SetAttribute('slug', button)
	self:SetFrameRef('Layers', db.Layers)
	self:Execute([[ layers = self:GetFrameRef('Layers') ]])
	db.Layers:ReleaseAll(self)
	UnregisterStateDriver(self, 'override')

	if ( IsBindingForGamePad(button) and not CPAPI.IsCamelotVersion ) then
		RegisterStateDriver(self, 'override', condition)
		self:Execute([[self:RunAttribute('OnBindingsChanged')]])
	end

	return CPAPI.KeepMeForLater;
end

db:RegisterSafeCallback('Settings/interactButton', Interact.OnDataLoaded, Interact)
db:RegisterSafeCallback('Settings/interactCondition', Interact.OnDataLoaded, Interact)
-- One secure transition per combat entry. References are installed outside
-- lockdown; quest offers, reward panels and generic popups never enter this list.
if CPAPI.IsRetailVersion then
	-- User-initiated observation only. The timer and samples expire after 15 seconds.
	local diagnostic
	local function snapshot()
		local function value(v) return tostring(CPAPI.Scrub(v)) end
		local click=db('UICursorLeftClick') or 'PAD1'
		local node=db.Cursor and db.Cursor.GetCurrentNode and db.Cursor:GetCurrentNode()
		local alpha=node and node.GetEffectiveAlpha and not node:IsForbidden() and node:GetEffectiveAlpha()
		return ('combat=%s panel=%s lease=%s pointer=%s look=%s click=%s:%s Down=%s taxi=%s map=%s focusAlpha=%s facing=%s zoom=%s'):format(
			value(InCombatLockdown()),value(PVPUIFrame and PVPUIFrame:IsVisible()),value(db.Mouse and db.Mouse.nativeQueuePointer),
			value(IsGamePadCursorControlEnabled()),value(IsGamePadFreelookEnabled()),value(GetCVar('GamePadCursorLeftClick')),
			value(GetBindingAction(click,true)),value(GetBindingAction('PADDDOWN',true)),value(UnitOnTaxi('player')),
			value(WorldMapFrame and WorldMapFrame:GetMapID()),value(alpha),value(GetPlayerFacing()),value(GetCameraZoom()))
	end
	SLASH_CPVRSTATE1='/cpvrstate'
	SlashCmdList.CPVRSTATE=function(input)
		if input~='trace' then local line=snapshot(); print(line); CPAPI.RecordDiagnostic(line); return end
		if diagnostic then diagnostic:Cancel() end
		local samples,last={},nil
		local function sample(i)
			local line=snapshot()
			if line~=last then samples[#samples+1]=i..'s '..line;last=line end
		end
		sample(0)
		local ticks=0
		diagnostic=C_Timer.NewTicker(.5,function()
			ticks=ticks+1;sample(ticks*.5)
			if ticks==30 then
				diagnostic=nil
				for _,line in ipairs(samples) do print(line); CPAPI.RecordDiagnostic(line) end
			end
		end,30)
	end
	function CPAPI.RequestTaxiStop()
		if not UnitOnTaxi('player') or CPAPI.taxiStopRequested then return end
		TaxiRequestEarlyLanding()
		CPAPI.taxiStopRequested=true
		print('Taxi: Stop at next flight point requested.')
	end
	local panels = {'CharacterFrame','PlayerSpellsFrame','CollectionsJournal','WorldMapFrame',
		'AchievementFrame','ProfessionsFrame','ProfessionsBookFrame','PVEFrame','PVPUIFrame',
		'EncounterJournal','CalendarFrame','FriendsFrame','CommunitiesFrame','HousingDashboardFrame',
		'ArchaeologyFrame','ConsolePortConfig'}
	local owner = CreateFrame('Frame',nil,UIParent,'SecureHandlerStateTemplate')
	local registered={}
	local function loadPanels()
		for index,name in ipairs(panels) do
			local panel = _G[name]
			if panel and panel.IsObjectType and panel:IsObjectType('Frame') and not panel:IsForbidden() then
				if registered[index]~=panel then
					owner:SetFrameRef('panel'..index,panel)
					registered[index]=panel
				end
			end
		end
	end
	owner:SetAttribute('_onstate-combat', ([[
		if newstate == 'combat' then
			for i=1,%d do
				local panel = self:GetFrameRef('panel'..i)
				if panel and panel:IsProtected() and panel:IsShown() then panel:Hide(true) end
			end
		end
	]]):format(#panels))
	owner:RegisterEvent('PLAYER_CONTROL_GAINED')
	owner:RegisterEvent('ADDON_LOADED')
	owner:RegisterEvent('PLAYER_REGEN_ENABLED')
	owner:RegisterEvent('PLAYER_REGEN_DISABLED')
	owner:SetScript('OnEvent',function(_,event)
		if event=='PLAYER_CONTROL_GAINED' then
			if not UnitOnTaxi('player') then CPAPI.taxiStopRequested=nil end
		elseif event=='PLAYER_REGEN_DISABLED' then
			for _,panel in pairs(registered) do
				if not panel:IsForbidden() and not panel:IsProtected() and panel:IsShown() then panel:Hide() end
			end
		elseif not InCombatLockdown() then loadPanels() end
	end)
	db:RegisterCallback('OnConfigLoaded',function() if not InCombatLockdown() then loadPanels() end end,owner)
	loadPanels()
	RegisterStateDriver(owner,'combat','[combat] combat; idle')
end
