-- Retail bug journal. Collection is event driven; the reader is built on demand.
if not (CPAPI.IsRetailVersion or (CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.vrBugSound)) then return end
local addon, db = ...
local frame = CreateFrame('Frame')
local store, session, version, build
local index, current = {}, false
local nextSound = 0
local reader, box, heading, soundButton
local all = true

local function plain(value, limit)
	if issecretvalue and issecretvalue(value) then return '<restricted>' end
	return type(value) == 'string' and value:sub(1, limit) or ''
end

-- The security API accepts named fields only. An object's presence in a
-- dispatcher does not expose the security status of its frame-keyed entry.
local function fieldOwner(object, field)
	if not object or not issecurevariable then return 'unavailable' end
	local ok, secure, writer = pcall(issecurevariable, object, field)
	if not ok then return 'unavailable' end
	if secure then return 'secure' end
	local name = plain(writer, 80)
	return name ~= '' and name or 'unattributed'
end

-- Sample only while this addon adopts a native Retail bar, outside combat.
-- Field ownership is observable; C-side taint propagation is not.
local setupEvidence={}
local function observeBarSetup(frame,stage)
	if not CPAPI.IsRetailVersion or not frame or frame:IsForbidden() then return end
	local name=frame:GetName()
	if not name then return end
	local row=setupEvidence[name] or {}
	setupEvidence[name]=row
	row[stage]={visibility=fieldOwner(frame,'isShownExternal'),buttons=fieldOwner(frame,'actionButtons'),
		layout=fieldOwner(frame,'UpdateGridLayout')}
	if store then setupEvidence.session,setupEvidence.version=session,version;store.barSetupEvidence=setupEvidence end
end
local function observerFailure(reason)
	if store then
		store.observerErrors=(tonumber(store.observerErrors) or 0)+1
		store.lastCaptureFailure={session=session,version=version,build=build,reason=plain(reason,256)}
	end
end

function CPAPI.ObserveBarSetup(frame,stage)
	local ok,reason=pcall(observeBarSetup,frame,stage)
	if not ok then observerFailure(reason) end
end

local function barEvidence(target, method)
	local evidence = {target=target, method=method, combat=InCombatLockdown()}
	if target then
		local button = _G[target]
		evidence.global = fieldOwner(_G, target)
		if button then
			for _, field in ipairs({'action', 'Update', 'UpdatePressAndHoldAction', 'isShownExternal', 'actionButtons', 'UpdateGridLayout'}) do
				evidence[field] = fieldOwner(button, field)
			end
		end
	end
	evidence.stanceLayout = fieldOwner(StanceBar, 'UpdateGridLayout')
	evidence.layout = fieldOwner(EditModeManagerFrame, 'UpdateActionBarLayout')
	evidence.eventFrames = fieldOwner(ActionBarActionEventsFrame, 'frames')
	evidence.updateFrames = fieldOwner(ActionBarButtonUpdateFrame, 'frames')
	local parent=target and (target:match('^(MultiBar%w-)Button') or target:match('^ActionButton%d+$') and 'MainActionBar')
	local setup=setupEvidence[target] or setupEvidence[parent]
	if setup then evidence.setupBefore=setup.before;evidence.setupAfter=setup.after;evidence.setupSession=session end
	return evidence
end

local sources={UnitHotkeys='targeting',Targetring='targeting',Mouse='mouse',Cursor='navigation',DynamicCamera='camera',
	Cluster='actionbar/hud',Manager='actionbar/hud',Companion='companion',CompanionModel='companion',GamepadLight='feedback',BatteryIcons='feedback',
	FeedbackDevices='controller',Input='input',Layers='bindings',ConfigTransfer='configuration',Presets='rings',
	InventoryAutomation='inventory',RetailServices='automation',TempAbility='vehicle'}
local function record(message, stack)
	if not store then return end
	message = plain(message, 2048)
	if message == '' then return end
	local row = index[message]
	local first = not row
	if first then
		if #store.errors >= 100 then
			local old=table.remove(store.errors,1)
			if index[old.message]==old then index[old.message]=nil end
		end
		row={message=message,stack=plain(stack,8192),session=session,version=version,
			build=build,first=time(),last=time(),count=1}
		store.errors[#store.errors+1]=row
		index[message]=row
	else
		row.count=(tonumber(row.count) or 0)+1
		row.last=time()
		row.lastSession=session
	end
	if first and not stack then
		stack=plain(debugstack(4,24,8),8192)
		row.stack=stack
	end
	local source = message:match('([%w_/-]+%.lua:%d+)') or message:match('^(ADDON_ACTION_%u+)') or 'Lua handler'
	source=source:sub(-128)
	local own=message:match('ConsolePort[%w_]*[/\\]')
	local subsystem=own and sources[source:match('([%w_]+)%.lua:')] or 'lua'
	local warning = message:match('^LUA_WARNING')
	local restricted = message:match('^ADDON_ACTION_BLOCKED') or message:match('^ADDON_ACTION_FORBIDDEN')
	local relayMutation = restricted and message:find('ConsolePortModifiedPointerClick:EnableGamePadButton',1,true)
	local owner,action=message:match('^ADDON_ACTION_%u+ (%S+) (%S+)$')
	local ours=owner=='ConsolePort' or owner and owner:match('^ConsolePort_%w+$')
	local nativeBagUse=restricted and ours and (action=='UseContainerItem()' or action=='C_Container.UseContainerItem()')
	local outfitSwitch=restricted and ours and (action=='ChangeToOutfit()' or action=='C_TransmogOutfitInfo.ChangeToOutfit()')
	local outfitDenied=outfitSwitch or restricted and ours and (action=='AddNewOutfit()' or action=='C_TransmogOutfitInfo.AddNewOutfit()')
	local queueDenied=restricted and ours and action=='JoinBattlefield()'
	local tabDenied=restricted and owner=='ConsolePort_Cursor' and (action=='SetTab()' or action=='C_EncounterJournal.SetTab()')
	local barButton, method
	if restricted and (owner=='ConsolePort_Bar' or owner=='ConsolePort_Cursor') and action then
		barButton, method=action:match('^(%w+):(%w+)%(%)$')
	end
	local nativeBar=barButton and (barButton=='MainActionBar' or barButton=='StanceBar'
		or barButton:match('^StanceButton%d+$') or barButton:match('^StanceBarButtonContainer%d+$')
		or barButton=='ExtraAbilityContainer' or barButton=='ExtraActionBarFrame' or barButton:match('^OverrideActionBarButton%d+$')
		or barButton:match('^ActionButton%d+$') or barButton:match('^MultiBar%w+$'))
	local cooldown=message:find('ActionButton.lua',1,true) and message:find('SetCooldown',1,true)
	if nativeBar or cooldown then subsystem='native action bar' end
	local mapDenied=restricted and ours and (action=='Frame:SetPropagateMouseClicks()'
		or action=='Frame:SetPassThroughButtons()' or action=='Button:SetPassThroughButtons()')
		and type(stack or row.stack)=='string' and (stack or row.stack):find('Blizzard_MapCanvas',1,true)
	if mapDenied then subsystem='map input' end
	local failed=mapDenied or nativeBar or relayMutation or nativeBagUse or outfitDenied or queueDenied or tabDenied
	if not stack and (message:find('UIWidget',1,true) or message:find('FrameUtil.lua',1,true)) then
		stack=plain(debugstack(4,24,8),8192)
	end
	local tooltipStack=stack or row.stack
	if type(tooltipStack)=='string' then
		if tooltipStack:find('AreaPOIDataProvider.lua',1,true) and (tooltipStack:find('GameTooltip_AddWidgetSet',1,true) or tooltipStack:find('AddSuppressedPinsToTooltip',1,true)) then subsystem='map tooltip'
		elseif tooltipStack:find('Blizzard_SharedTalentFrameTemplates.lua',1,true) and tooltipStack:find('GameTooltip_AddWidgetSet',1,true) then subsystem='talent tooltip' end
	end
	if relayMutation or tabDenied then subsystem='navigation' elseif nativeBagUse then subsystem='inventory' elseif outfitDenied then subsystem='transmog' elseif queueDenied then subsystem='pvp queue' end
	local sample=CPAPI.JournalFinding(subsystem,restricted or warning or 'LUA_ERROR','No runtime error or blocked action',source,
		failed and 'confirmed failure' or restricted and 'expected restriction' or warning and 'insufficient evidence' or 'confirmed failure',source,(restricted and not failed) and 'information' or 'error',message)
	if sample then stack=plain(stack or debugstack(4,24,8),8192) end
	if sample then
		sample.stack=stack
		if nativeBar or cooldown then
			sample.nativeBar=barEvidence(barButton,method)
			if cooldown then
				sample.nativeBar.updateCooldown=fieldOwner(_G,'ActionButton_UpdateCooldown')
				sample.nativeBar.updateMethod=fieldOwner(ActionBarActionButtonMixin,'Update')
			end
		end
		if subsystem=='map tooltip' or subsystem=='talent tooltip' or mapDenied then
			local owner=GameTooltip and GameTooltip:GetOwner()
			local ownerType=owner and not owner:IsForbidden() and plain(owner:GetObjectType(),40)
			sample.mapContext={map=WorldMapFrame and WorldMapFrame.GetMapID and CPAPI.Scrub(WorldMapFrame:GetMapID()),
				tooltipOwner=ownerType,template=ownerType and plain(CPAPI.Scrub(owner.pinTemplate),80) or nil,
				controllerHover=type(tooltipStack)=='string' and tooltipStack:find('OnEnterNode',1,true)~=nil}
		end
		if mapDenied then
			sample.mapInput={combat=InCombatLockdown(),pinAcquire=fieldOwner(WorldMapFrame,'AcquirePin'),
				refresh=fieldOwner(WorldMapFrame,'RefreshAllDataProviders'),pools=fieldOwner(WorldMapFrame,'pinPools'),
				acquireHandler=fieldOwner(SuperTrackablePinMixin,'OnAcquired'),passthrough=fieldOwner(MapCanvasPinMixin,'CheckMouseButtonPassthrough'),
				mapCommand=fieldOwner(_G,'ToggleQuestLog')}
			-- Record the native opening route and ownership of the fields it actually used.
			-- A blocked native call does not identify which addon first tainted the chain.
			sample.mapInput.nativeQuestBinding=stack and stack:find('[TOGGLEQUESTLOG]',1,true)~=nil
			sample.mapInput.provider=stack and stack:match('/([%w_]+DataProvider)%.lua')
			sample.mapInput.onMapChanged=fieldOwner(WorldMapFrame,'OnMapChanged')
			sample.mapInput.setMapID=fieldOwner(WorldMapFrame,'SetMapID')
			sample.mapInput.providers=fieldOwner(WorldMapFrame,'dataProviders')
			if CPAPI.JournalMapInputSnapshot then
				local ok,state=pcall(CPAPI.JournalMapInputSnapshot)
				if ok then sample.mapInput.inputAtBlock=state end
			end
			local held=ConsolePortBugJournal and ConsolePortBugJournal.heldMap
			if held and held.session==ConsolePortBugJournal.session and not held.closed then
				sample.mapInput.square=held.releasePhase;sample.mapInput.chord=held.chord
			end
		end
		if (nativeBagUse or outfitDenied or queueDenied) and CPAPI.JournalDeniedContext then
			sample.interaction=CPAPI.JournalDeniedContext(subsystem)
			if nativeBagUse then
				local hits=GetMouseFoci and GetMouseFoci()
				local node=hits and hits[1] or GetMouseFocus and GetMouseFocus()
				local evidence={handler=fieldOwner(_G,'ContainerFrameItemButton_OnClick'),
					useAPI=fieldOwner(C_Container,'UseContainerItem'),toggle=fieldOwner(_G,'ToggleAllBags')}
				if node and not node:IsForbidden() and node.GetSlotAndBagID then
					for _,key in ipairs({'bagID','GetBagID','GetID','GetSlotAndBagID','OnClick'}) do
						evidence[key]=fieldOwner(node,key)
					end
				end
				sample.bagSecurity=evidence
			end
		end
	end
	if first and db('vrBugSound') and GetTime() >= nextSound and CPAPI.AllowFeedback('journal',2,'sound',.6) then
		nextSound = GetTime() + 5
		PlaySound(SOUNDKIT.RAID_WARNING, 'Master')
	end
end

local function capture(message, stack)
	if current then return end
	current = true
	local ok,reason=pcall(record, message, stack)
	current = false
	if not ok then observerFailure(reason) end
end

function CPAPI.RecordDiagnostic(line)
	if not store then return end
	local trace = store.trace
	if #trace >= 32 then table.remove(trace, 1) end
	trace[#trace+1] = ('[%s / %d] %s'):format(date('%H:%M:%S'), session, plain(line, 1200))
end

local function report()
	local lines = {'ConsolePort VR '..version..' / WoW build '..build}
	local count = 0
	for i = #store.errors, 1, -1 do
		local row = store.errors[i]
		if all or (row.lastSession or row.session) == session then
			count = count + 1
			lines[#lines+1] = ('\n%s — %s (%dx) / session %d / %s / build %s\n%s\n%s'):format(
				date('%Y-%m-%d %H:%M:%S',row.first),date('%H:%M:%S',row.last),row.count,
				row.session,row.version,row.build,row.message,row.stack)
		end
	end
	if count == 0 then lines[#lines+1] = 'No saved bugs in this view.' end
	if #store.trace > 0 then
		lines[#lines+1] = '\nRecent ConsolePort VR diagnostics'
		for _, line in ipairs(store.trace) do lines[#lines+1] = line end
	end
	local capture = store.trackerCapture
	if capture and (all or capture.session == session) then
		lines[#lines+1] = '\nTracker capture — '..capture.version..' / '..date('%H:%M:%S',capture.started)
		for _, line in ipairs(capture.lines) do lines[#lines+1] = line end
	end
	for _,entry in ipairs(store.records or {}) do
		if not entry.detail and (all or entry.lastSession==session) then
			count=count+1
			lines[#lines+1]=('%s  %s  %s  (%dx)  %s'):format(entry.id,entry.severity,entry.code,entry.count,entry.source)
		end
	end
	return table.concat(lines, '\n'), count
end

local function refresh()
	reader.vrViewIndex = all and 1 or 2
	local text, count = report()
	box:SetText(text)
	box:SetCursorPosition(0)
	heading:SetText(('ConsolePort VR — %s (%d)'):format(all and 'All bugs' or 'This session', count))
	soundButton:SetText(db('vrBugSound') and 'Sound: on' or 'Sound: muted')
end

local function open()
	if not store or InCombatLockdown() then return end
	if not reader then
		reader = CreateFrame('Frame','ConsolePortBugReader',UIParent,'BasicFrameTemplateWithInset')
		reader:SetSize(600, 405)
		reader:SetPoint('CENTER')
		reader:SetFrameStrata('DIALOG')
		reader:EnableMouse(true)
		reader:SetClampedToScreen(true)
		heading = reader.TitleText
		local function button(label, x, y, width, fn)
			local b = CreateFrame('Button',nil,reader,'UIPanelButtonTemplate')
			b:SetPoint('TOPLEFT',x,y); b:SetSize(width,24); b:SetText(label); b:SetScript('OnClick',fn)
			return b
		end
		reader.vrViewButtons = {
			button('All bugs',12,-32,100,function() all=true; refresh() end),
			button('This session',116,-32,116,function() all=false; refresh() end),
		}
		soundButton = button('',438,-32,148,function() db('Settings/vrBugSound',not db('vrBugSound')); refresh() end)
		local scroll = CreateFrame('ScrollFrame',nil,reader,'UIPanelScrollFrameTemplate')
		scroll:SetPoint('TOPLEFT',18,-68); scroll:SetPoint('BOTTOMRIGHT',-38,51)
		box = CreateFrame('EditBox',nil,scroll)
		box:SetMultiLine(true); box:SetAutoFocus(false); box:SetFontObject(ChatFontNormal); box:SetWidth(535)
		box:SetAttribute('hidekeyboard',true)
		box:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
		scroll:SetScrollChild(box)
		button('Wipe saved bugs',12,-369,150,function()
			CPAPI.Popup('ConsolePort_WipeBugs',{text='Wipe all ConsolePort VR bug reports and recorded diagnostics?',
				button1=YES,button2=CANCEL,OnAccept=function()
					CPAPI.WipeJournalDiagnostics(); wipe(store.errors); wipe(store.trace); store.trackerCapture=nil; wipe(index); refresh()
				end})
		end)
		ConsolePort:AddInterfaceCursorFrame(reader)
		tinsert(UISpecialFrames,'ConsolePortBugReader')
	end
	reader:Show()
	refresh()
end

local function initialize()
	store = type(ConsolePortBugJournal)=='table' and ConsolePortBugJournal or {}
	ConsolePortBugJournal = store
	store.errors = type(store.errors)=='table' and store.errors or {}
	store.trace = type(store.trace)=='table' and store.trace or {}
	session = (tonumber(store.session) or 0)+1
	store.session = session
	version = C_AddOns.GetAddOnMetadata(addon,'Version') or '?'
	if next(setupEvidence) then setupEvidence.session,setupEvidence.version=session,version;store.barSetupEvidence=setupEvidence end
	build = select(2,GetBuildInfo())
	if BugGrabber and BugGrabber.GetErrorByID and EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback('BugGrabber.BugGrabbed',function(_, id)
			local err = BugGrabber:GetErrorByID(id)
			if err then capture(err.message,err.stack) end
		end,frame)
	else
		local previous = geterrorhandler()
		seterrorhandler(function(message,...)
			capture(message)
			return previous(message,...)
		end)
		for _, event in ipairs({'ADDON_ACTION_BLOCKED','ADDON_ACTION_FORBIDDEN','LUA_WARNING'}) do
			if not CPAPI.IsCamelotVersion or CPAPI.IsEventValid(event) then frame:RegisterEvent(event) end
		end
	end
	local icon = CPAPI.GetMinimapButton()
	icon:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
	local ok,reason=pcall(CPAPI.InitJournalDiagnostics,store,session,version,build,icon)
	if not ok then observerFailure(reason) end
	icon:SetScript('OnClick',function(_,button)
		if button=='LeftButton' and IsShiftKeyDown() then CPAPI.StartJournalReproduction() else open() end
	end)
	icon:SetScript('OnEnter',function(self)
		GameTooltip:SetOwner(self,'ANCHOR_LEFT'); GameTooltip:SetText('ConsolePort VR bug journal')
		if self.deviceDescription then GameTooltip:AddLine(self.deviceDescription,1,1,1,true) end
		GameTooltip:AddLine('View or wipe saved bugs. Shift-click to record 15 seconds.'); GameTooltip:Show()
	end)
	icon:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
end

frame:RegisterEvent('ADDON_LOADED')
frame:SetScript('OnEvent',function(self,event,a,b)
	if event=='ADDON_LOADED' then
		if a==addon then self:UnregisterEvent(event); initialize() end
	elseif event=='LUA_WARNING' then
		capture('LUA_WARNING '..plain(a,2048))
	else
		capture(event..' '..plain(a,128)..' '..plain(b,512))
		if (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and CPAPI.JournalHealth
			and (plain(b,512):find('AcceptResurrect',1,true) or plain(b,512):find('RetrieveCorpse',1,true)) and plain(a,128):match('^ConsolePort') then
			local ok,reason=pcall(CPAPI.JournalHealth.ResurrectionBlocked)
			if not ok then observerFailure(reason) end
		end
	end
end)
SLASH_CPBUGJOURNAL1='/cpbugs'
SlashCmdList.CPBUGJOURNAL=open
