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

local sources={UnitHotkeys='targeting',Targetring='targeting',Mouse='mouse',Cursor='navigation',DynamicCamera='camera',
	Cluster='actionbar/hud',Manager='actionbar/hud',Companion='companion',CompanionModel='companion',GamepadLight='feedback',BatteryIcons='feedback',
	FeedbackDevices='controller',Input='input',Layers='bindings',ConfigTransfer='configuration',Presets='rings',
	InventoryAutomation='inventory',RetailServices='automation',TempAbility='vehicle'}
local function record(message, stack)
	if not store then return end
	message = plain(message, 2048)
	if message == '' then return end
	local row = index[message]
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
	local outfitDenied=restricted and ours and (action=='AddNewOutfit()' or action=='C_TransmogOutfitInfo.AddNewOutfit()')
	local queueDenied=restricted and ours and action=='JoinBattlefield()'
	local failed=relayMutation or nativeBagUse or outfitDenied or queueDenied
	if type(stack)=='string' and stack:find('AreaPOIDataProvider.lua',1,true) and stack:find('GameTooltip_AddWidgetSet',1,true) then subsystem='map tooltip' end
	if relayMutation then subsystem='navigation' elseif nativeBagUse then subsystem='inventory' elseif outfitDenied then subsystem='transmog' elseif queueDenied then subsystem='pvp queue' end
	local sample=CPAPI.JournalFinding(subsystem,restricted or warning or 'LUA_ERROR','No runtime error or blocked action',source,
		failed and 'confirmed failure' or restricted and 'expected restriction' or warning and 'insufficient evidence' or 'confirmed failure',source,(restricted and not failed) and 'information' or 'error',message)
	if sample or not row then stack=plain(stack or debugstack(4,24,8),8192) end
	if sample then
		sample.stack=stack
		if (nativeBagUse or outfitDenied or queueDenied) and CPAPI.JournalDeniedContext then
			sample.interaction=CPAPI.JournalDeniedContext(subsystem)
		end
	end
	if row then
		row.count = row.count + 1
		row.last = time()
		row.lastSession=session
		return
	end
	if #store.errors >= 100 then
		local old = table.remove(store.errors, 1)
		if index[old.message] == old then index[old.message] = nil end
	end
	row = {message=message, stack=stack,
		session=session, version=version, build=build, first=time(), last=time(), count=1}
	store.errors[#store.errors+1] = row
	index[message] = row
	if db('vrBugSound') and GetTime() >= nextSound and CPAPI.AllowFeedback('journal',2,'sound',.6) then
		nextSound = GetTime() + 5
		PlaySound(SOUNDKIT.RAID_WARNING, 'Master')
	end
end

local function capture(message, stack)
	if current then return end
	current = true
	local ok,reason=pcall(record, message, stack)
	if not ok and store then
		store.observerErrors=(store.observerErrors or 0)+1
		store.lastCaptureFailure={session=session,version=version,build=build,reason=plain(reason,256)}
	end
	current = false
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
	local ok=pcall(CPAPI.InitJournalDiagnostics,store,session,version,build,icon)
	if not ok then store.observerErrors=(store.observerErrors or 0)+1 end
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
		if (event=='ADDON_ACTION_BLOCKED' or event=='ADDON_ACTION_FORBIDDEN') and CPAPI.JournalHealth
			and plain(b,512):find('AcceptResurrect',1,true) and plain(a,128):match('^ConsolePort') then
			CPAPI.JournalHealth.ResurrectionBlocked()
		end
		capture(event..' '..plain(a,128)..' '..plain(b,512))
	end
end)
SLASH_CPBUGJOURNAL1='/cpbugs'
SlashCmdList.CPBUGJOURNAL=open
