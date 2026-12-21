local _, env = ...
local db = env.db
local backup = {}
env.FullBackup = backup
local groups = {
	ConsolePort = 'ConsolePortSettings ConsolePortDevices ConsolePortShared ConsolePortBindingIcons ConsolePortCharacterSettings ConsolePortUtility ConsolePortUtilityDeprecated ConsolePortVRQuestHides ConsolePortVRQuestIcons',
	ConsolePort_Bar = 'ConsolePort_BarPresets ConsolePort_BarSharedLayout ConsolePort_BarSharedDB ConsolePort_BarShareAll ConsolePort_BarLayout ConsolePort_BarDB ConsolePort_BarScope',
	ConsolePort_Cursor = 'ConsolePortUIStack',
	ConsolePort_Keyboard = 'ConsolePort_KeyboardLayout ConsolePort_KeyboardMarkers',
	ConsolePort_Rings = 'ConsolePortRingsShared ConsolePortRings ConsolePortManagedRings',
	ConsolePort_Target = 'ConsolePortAssist',
	ConsolePort_World = 'ConsolePortCleanupKeep ConsolePortInventoryRules',
}
local mods = {'', 'ALT-', 'CTRL-', 'SHIFT-', 'ALT-CTRL-', 'ALT-SHIFT-', 'CTRL-SHIFT-', 'ALT-CTRL-SHIFT-'}
local function copy(value, visiting)
	local kind = type(value)
	if kind == 'number' or kind == 'string' or kind == 'boolean' then return value end
	if kind ~= 'table' then return end
	assert(not visiting[value], 'Circular settings table')
	visiting[value] = true
	local result = {}
	for key, child in next, value do
		if type(key) == 'number' or type(key) == 'string' or type(key) == 'boolean' then
			result[key] = copy(child, visiting)
		end
	end
	visiting[value] = nil
	return result
end
local function writeModule(entry, enabled, character)
	if db.Modules:IsEnabled(entry) == enabled then return end
	assert(character, 'Character is unavailable for a module change')
	if enabled then C_AddOns.EnableAddOn(entry.addon, character) else C_AddOns.DisableAddOn(entry.addon, character) end
	assert(db.Modules:IsEnabled(entry) == enabled, 'Module state was not retained: '..entry.addon)
end
local function prepare()
	assert(not InCombatLockdown(), 'Leave combat before transferring all settings.')
	local states = {}
	for _, entry in db.Modules:Enumerate() do
		assert(db.Modules:IsInstalled(entry), 'Full backup requires the bundled module '..entry.addon)
		local name = entry.addon
		states[name] = db.Modules:IsEnabled(entry)
		if groups[name] and not C_AddOns.IsAddOnLoaded(name) then
			local character = db.Modules:GetCharacter()
			local temporary = not states[name]
			local ok, loaded, reason = pcall(function()
				if temporary then writeModule(entry, true, character) end
				return C_AddOns.LoadAddOn(name)
			end)
			if temporary then
				local restored, err = pcall(writeModule, entry, false, character)
				if not restored then
					error('Cannot restore disabled module '..name..': '..tostring(err)
						..(ok and loaded and '' or ('; load failed: '..tostring(reason or loaded))))
				end
			end
			assert(ok and loaded, 'Could not read '..name..': '..tostring(reason or loaded))
		end
	end
	return states
end
local function contexts()
	local gamepad = Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
	return gamepad and {0, gamepad} or {0}
end
function backup.Capture()
	local result = {format = 'ConsolePortFull', version = 1, projectID = WOW_PROJECT_ID, defaultsRevision = 30, modules = prepare(),
		settings = {}, cvars = {}, bindings = {}, devices = {}}
	for _, names in pairs(groups) do
		for key in names:gmatch('%S+') do result.settings[key] = {value = copy(_G[key], {})} end
	end
	for _, rows in pairs(db.Console) do
		for _, row in ipairs(rows) do
			result.cvars[row.cvar] = GetCVar(row.cvar)
		end
	end
	for _, context in ipairs(contexts()) do
		local keys = {}
		for btn in pairs(db.Gamepad.Index.Button.Binding) do
			for _, mod in ipairs(mods) do
				local key = mod..btn
				keys[key] = GetBindingAction(key, false, context ~= 0 and context or nil) or ''
			end
		end
		result.bindings[context] = keys
	end
	for _, id in ipairs(C_GamePad.GetAllConfigIDs()) do
		local config = assert(C_GamePad.GetConfig(id), 'Cannot read controller mapping')
		result.devices[#result.devices + 1] = copy(config, {})
	end
	return result
end
-- Store each physical button once. Chord order is fixed by format version 2.
-- Empty slots in the wire format still clear destination bindings on restore.
function backup.ForExport()
	local data = backup.Capture()
	local buttons = {}
	for button in pairs(db.Gamepad.Index.Button.Binding) do buttons[#buttons+1] = button end
	table.sort(buttons)
	for ctx, bindings in pairs(data.bindings) do
		local sparse = {}
		for i, button in ipairs(buttons) do
			for m, modifier in ipairs(mods) do
				local action = bindings[modifier..button]
				if action ~= '' then sparse[(i-1)*#mods+m] = action end
			end
		end
		data.bindings[ctx] = sparse
	end
	data.buttons, data.version = buttons, 2
	data.gamepadContext = CPAPI.GamepadBindingContext
	if db.ConfigTransfer then data.portableDefaults=db.ConfigTransfer.Defaults() end
	return data
end

local function unpackBackup(data)
	if data.version == 2 then
		local buttons = data.buttons
		assert(type(buttons) == 'table' and type(data.bindings) == 'table', 'Missing binding schema')
		local seen = {}
		for i, button in pairs(buttons) do
			assert(type(i)=='number' and i>=1 and i<=#buttons and i==math.floor(i)
				and type(button)=='string' and not seen[button] and (db.Gamepad.Index.Button.Binding[button] or data.projectID ~= WOW_PROJECT_ID and button:match('^PAD[A-Z0-9]+$')), 'Invalid backup button')
			seen[button] = true
		end
		for ctx, sparse in pairs(data.bindings) do
			local expanded = {}
			for i, button in ipairs(buttons) do
				for m, modifier in ipairs(mods) do
					expanded[modifier..button] = sparse[(i-1)*#mods+m] or ''
				end
			end
			for i, action in pairs(sparse) do
				assert(type(i)=='number' and i>=1 and i<=#buttons*#mods and i==math.floor(i)
					and type(action)=='string', 'Invalid binding entry')
			end
			data.bindings[ctx] = expanded
		end
		data.version, data.buttons = 1, nil
	end
	-- Older exports contained this account-local cache. Never replace it.
	if data.version == 1 and type(data.settings) == 'table' then
		data.settings.ConsolePortMarketCache = nil
		data.settings.ConsolePortVRCommunication = nil
		data.settings.ConsolePort_KeyboardDictionary = nil
	end
end

local function sameKeys(a, b)
	assert(type(a) == 'table', 'Missing settings section')
	for k in pairs(a) do assert(b[k] ~= nil, 'Unsupported key: '..tostring(k)) end
	for k in pairs(b) do assert(a[k] ~= nil, 'Missing key: '..tostring(k)) end
end
local function deviceKey(id)
	local vendor, product = id.vendorID, id.productID
	assert(vendor == nil or type(vendor) == 'number', 'Invalid controller vendor ID')
	assert(product == nil or type(product) == 'number', 'Invalid controller product ID')
	return tostring(vendor)..':'..tostring(product)
end
local function deviceIndex(devices)
	local index = {}
	for _, device in ipairs(devices) do
		local key = deviceKey(device.configID)
		assert(not index[key], 'Duplicate controller profile '..key)
		index[key] = device
	end
	return index
end
local function sameValue(a, b)
	if a == b then return true end
	if type(a) ~= 'table' or type(b) ~= 'table' then return false end
	for key, value in pairs(a) do
		if not sameValue(value, b[key]) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end
local function readProfiles()
	local profiles, identifiers = {}, {}
	for _, id in ipairs(C_GamePad.GetAllConfigIDs()) do
		local device = assert(C_GamePad.GetConfig(id), 'Cannot read controller mapping')
		local key = deviceKey(device.configID)
		profiles[key], identifiers[key] = device, id
	end
	return profiles, identifiers
end
local function restoreProfiles(devices, transaction)
	local desired = deviceIndex(devices)
	local current, ids = readProfiles()
	local wrote = false
	for key, device in pairs(desired) do
		if not sameValue(current[key], device) then
			transaction.touched, wrote = true, true
			C_GamePad.SetConfig(device)
		end
	end
	if wrote then
		current, ids = readProfiles()
		for key, device in pairs(desired) do
			assert(sameValue(current[key], device), 'Controller profile write was not retained: '..key)
		end
	end
	for key, id in pairs(ids) do
		if not desired[key] then
			transaction.touched = true
			C_GamePad.DeleteConfig(id)
		end
	end
	if transaction.touched then
		assert(sameValue(readProfiles(), desired), 'Controller profile set differs after update')
		C_GamePad.ApplyConfigs()
	end
end
local function validate(data, before)
	assert(data.format == 'ConsolePortFull' and data.version == 1, 'Unsupported backup version')
	for _, part in ipairs({'modules','settings','bindings','cvars'}) do sameKeys(data[part], before[part]) end
	for _, value in pairs(data.modules) do assert(type(value) == 'boolean', 'Invalid module state') end
	for k, row in pairs(data.settings) do
		assert(type(row) == 'table' and (not next(row) or (next(row) == 'value' and not next(row, 'value'))), 'Invalid section '..k)
		if k == 'ConsolePort_BarShareAll' or k == 'ConsolePortUtilityDeprecated' then
			assert(row.value == nil or type(row.value) == 'boolean', 'Invalid flag '..k)
		elseif row.value ~= nil then
			assert(type(row.value) == 'table', 'Invalid saved settings for '..k)
		end
	end
	for _, v in pairs(data.cvars) do assert(type(v) == 'string', 'Invalid console setting') end
	for ctx, keys in pairs(data.bindings) do
		sameKeys(keys, before.bindings[ctx])
		for _, action in pairs(keys) do assert(type(action) == 'string', 'Invalid controller binding') end
	end
	assert(type(data.devices) == 'table', 'Missing device mappings')
	local count = 0
	for index, device in pairs(data.devices) do
		count = count + 1
		assert(type(index) == 'number' and index >= 1 and index == math.floor(index)
			and index <= #data.devices and type(device) == 'table' and type(device.configID) == 'table', 'Invalid device mapping')
	end
	assert(count == #data.devices, 'Invalid mapping list')
	deviceIndex(data.devices)
end
local function writeCVar(key, value)
	if GetCVar(key) == value then return end
	assert(SetCVar(key, value) ~= false, 'Failed to set '..key)
	local actual = GetCVar(key)
	assert(actual == value or (tonumber(value) and tonumber(actual) == tonumber(value)),
		'Console setting was not retained: '..key)
end
local function writeBinding(key, action, context)
	if (GetBindingAction(key, false, context) or '') == action then return true end
	local called,accepted=pcall(SetBinding,key, action ~= '' and action or nil, context)
	local actual=GetBindingAction(key, false, context) or ''
	if called and actual==action then return true end
	return false, ('%s (%s, context %s, client %s, observed %s)'):format(key,action,tostring(context),tostring(accepted),actual)
end
local function saveBindings()
	assert(CPAPI.SaveBindings(), 'Cannot save the active binding set')
end
local function apply(data, before, undo, skipped)
	-- Register compensation before each write: the client may change state and then fail.
	for key, value in pairs(data.cvars) do
		if before.cvars[key] ~= value then
			undo[#undo + 1] = {writeCVar, key, before.cvars[key]}
			writeCVar(key, value)
		end
	end
	local changedBindings = false
	for ctx, keys in pairs(data.bindings) do
		local context = ctx ~= 0 and ctx or nil
		for key, action in pairs(keys) do
			local old = before.bindings[ctx][key]
			if old ~= action then
				if not changedBindings then
					-- Reverse order restores all chords before saving them.
					undo[#undo + 1] = {saveBindings}
					changedBindings = true
				end
				undo[#undo + 1] = {function() assert(writeBinding(key,old,context)) end}
				local accepted,reason=writeBinding(key,action,context)
				if not accepted then
					if not skipped then error('Failed to bind '..reason) end
					assert(writeBinding(key,old,context))
					skipped[#skipped+1]=reason
				end
			end
		end
	end
	if skipped and CPAPI.GamepadBindingContext then
		local core=CPAPI.GamepadBindingContext
		for key,action in pairs(data.baseImports or {}) do
			if action~='' and action~='NONE'
				and GetBindingAction(key,false)==action and data.bindings[core][key]==before.bindings[core][key] then
				local shadow=GetBindingAction(key,false,core)
				if shadow and shadow~='' and shadow~=action then
					if not changedBindings then undo[#undo+1]={saveBindings};changedBindings=true end
					undo[#undo+1]={function() assert(writeBinding(key,shadow,core)) end}
					local ok,reason=writeBinding(key,'',core)
					if not ok then
						assert(writeBinding(key,shadow,core))
						skipped[#skipped+1]=reason
					end
				end
			end
		end
	end
	if changedBindings then saveBindings() end
	local transaction = {}
	undo[#undo + 1] = {function()
		if transaction.touched then restoreProfiles(before.devices, transaction) end
	end}
	restoreProfiles(data.devices, transaction)
	local character = db.Modules:GetCharacter()
	for _, entry in db.Modules:Enumerate() do
		local enabled = data.modules[entry.addon]
		local old = before.modules[entry.addon]
		if old ~= enabled then
			undo[#undo + 1] = {writeModule, entry, old, character}
			writeModule(entry, enabled, character)
		end
	end
end
function backup.Restore(source)
	assert(type(source) == 'table', 'Invalid configuration backup')
	local foreign = source.projectID ~= nil and source.projectID ~= WOW_PROJECT_ID
	assert(source.format=='ConsolePortFull' and (source.version==1 or source.version==2),'Unsupported backup format')
	assert(not foreign or (source.projectID==1 or source.projectID==18) and (WOW_PROJECT_ID==1 or WOW_PROJECT_ID==18),'Unsupported backup client')
	-- Expansion of compact bindings and removal of legacy cache entries are local.
	local data = {}
	for k, value in pairs(source) do data[k] = value end
	for _, section in ipairs({'settings','bindings'}) do
		if type(source[section]) == 'table' then
			data[section] = {}
			for k, value in pairs(source[section]) do data[section][k] = value end
		end
	end
	unpackBackup(data)
	if not foreign and not data.defaultsRevision and CPAPI.PreservePreviousDefaults then
		local row=data.settings and data.settings.ConsolePortSettings
		if row and type(row.value)=='table' then
			local settings=copy(row.value,{})
			CPAPI.PreservePreviousDefaults(settings)
			data.settings.ConsolePortSettings={value=settings}
		end
	end
	local before = backup.Capture()
	-- Imports made before the integration have no per-character Questie sections.
	if type(data.settings)=='table' then
		for _,name in ipairs({'ConsolePortVRQuestHides','ConsolePortVRQuestIcons'}) do
			if data.settings[name]==nil then data.settings[name]=before.settings[name] end
		end
	end
	local summary
	if foreign then
		for _, part in ipairs({'bindings','modules','settings','cvars','devices'}) do
			assert(type(data[part])=='table','Missing migration section '..part)
		end
		for _,row in pairs(data.settings) do assert(type(row)=='table','Invalid saved setting') end
		local destination=copy(before,{})
		summary=db.ConfigTransfer.Migrate(data,destination)
		assert(summary,'Migration failed')
		data=destination
	end
	if CPAPI.JournalStage then CPAPI.JournalStage('restoreDomains','requested',foreign and 'migration' or 'same client') end
	validate(data, before)
	if CPAPI.JournalStage then CPAPI.JournalStage('restoreDomains','attempt','validated') end
	if foreign then
		ConsolePortVRTransferState=ConsolePortVRTransferState or {}
		ConsolePortVRTransferState.backup=before
	end
	local undo = {}
	local skipped=foreign and {}
	local ok, err = pcall(apply, data, before, undo, skipped)
	if not ok then
		local failures = {}
		for i = #undo, 1, -1 do
			local operation = undo[i]
			local restored, reason = pcall(operation[1], unpack(operation, 2))
			if not restored then failures[#failures + 1] = tostring(reason) end
		end
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('restoreDomains','rejected',0,#failures,'undo errors') end
		if CPAPI.JournalFinding then CPAPI.JournalFinding("configuration",#failures>0 and "RESTORE_ROLLBACK_INCOMPLETE" or "RESTORE_ABORTED","Settings restored",tostring(err),"confirmed failure","FullBackup.Restore","error") end
		error(tostring(err)..(#failures > 0 and ('; rollback failed: '..table.concat(failures, '; ')) or ''))
	end
	-- Existing logout handlers keep references to the old live tables.
	if db.ConfigTransfer then db.ConfigTransfer.restoring=true end
	if skipped and #skipped>0 then
		summary=summary..(' Native binding writes skipped: %d.'):format(#skipped)
		if CPAPI.JournalFinding then CPAPI.JournalFinding('configuration','MIGRATION_PARTIAL','Destination bindings retained',skipped[1],'confirmed failure','FullBackup.Restore','warning') end
	end
	if summary then ConsolePortVRTransferState.summary=summary end
	local checks={}
	for ctx,keys in pairs(before.bindings) do
		for key,previous in pairs(keys) do
			local observed=GetBindingAction(key,false,ctx~=0 and ctx or nil) or ''
			if observed~=previous then checks[#checks+1]={key,ctx,observed} end
		end
	end
	ConsolePortVRTransferState=ConsolePortVRTransferState or {}
	ConsolePortVRTransferState.restoreCheck={bindings=checks,partial=skipped and #skipped>0 or false}
	for name, record in pairs(data.settings) do _G[name] = record.value end
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('restoreDomains','pending',#checks,skipped and #skipped or 0,'changed bindings / skipped') end
	if CPAPI.JournalState then CPAPI.JournalState('configuration','restoreNativeStage',skipped and #skipped>0 and 'partial; destination bindings preserved' or 'applied before reload') end
	ReloadUI()
end


-- Optional, scoped controller snapshot. Do not initialize a save or touch input on login.
-- Reuse the full backup primitives, without loading modules or importing device profiles.
do
local function receipt(key, phase, expected, actual, detail)
	if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,key,phase,expected,actual,detail) end
end
local function notice(text)
	print('|cffffd100ConsolePort VR|r  '..text)
end
local function client()
	return CPAPI.IsCamelotVersion and 'Forever' or CPAPI.IsRetailVersion and 'Retail'
end
local function guard()
	assert(client() and not InCombatLockdown(),'Use this option outside combat on Retail or Forever.')
	assert(not (UnitInVehicle and UnitInVehicle('player') or UnitCastingInfo and UnitCastingInfo('player')
		or UnitChannelInfo and UnitChannelInfo('player') or SpellIsTargeting and SpellIsTargeting()),
		'Finish casting, targeting or using the vehicle first.')
	local set = GetCurrentBindingSet()
	assert(set==Enum.BindingSet.Account or set==Enum.BindingSet.Character,'Select an active binding set first.')
	return set
end
local function digest(value)
	-- A stable integrity check survives SavedVariables key reordering. No chat or key contents in Journal.
	local n=1
	local function feed(v)
		local t=type(v)
		if t=='table' then
			local keys={}
			for k in pairs(v) do keys[#keys+1]=k end
			table.sort(keys)
			feed('{')
			for _,k in ipairs(keys) do feed(k) feed(v[k]) end
			return feed('}')
		end
		local data=t..(t=='number' and ('%.10g'):format(v) or tostring(v))
		for i=1,#data do n=(n*131+data:byte(i))%2147483647 end
		n=(n*131+255)%2147483647
	end
	feed(value)
	return n
end
local function slots()
	local store=ConsolePortVRGamepadBackups
	assert(store==nil or type(store)=='table','Unreadable gamepad backup storage.')
	local s=store and store[client()]
	assert(s==nil or type(s)=='table','Unreadable gamepad backup slot.')
	return s or {}
end
local function save(slot,state)
	local s=slots()
	local data=copy(state,{})
	assert(sameValue(data,state),'Incomplete gamepad backup.')
	local entry={data=data,check=digest(data)}
	ConsolePortVRGamepadBackups=ConsolePortVRGamepadBackups or {}
	ConsolePortVRGamepadBackups[client()]=s
	s[slot]=entry
	assert(slots()[slot]==entry and digest(entry.data)==entry.check,'Backup readback failed.')
	receipt('padBackup','confirmed',slot,true,state.date)
end
local function value(action)
	return action and action~='NONE' and action or ''
end
local function binding(key,ctx)
	return value(GetBindingAction(key,false,ctx~=0 and ctx or nil))
end
local function equivalent(a,b)
	return a==b or (tonumber(a)~=nil and tonumber(a)==tonumber(b))
end
local function plain(x)
	return not (issecretvalue and issecretvalue(x))
end
local function cvarInfo(k)
	if not C_CVar or not C_CVar.GetCVarInfo then return end
	local ok,v,d,_,_,locked,_,ro=pcall(C_CVar.GetCVarInfo,k)
	if ok and plain(v) and plain(d) and plain(locked) and plain(ro) and type(v)=='string'
		and locked==false and ro==false and GetCVar(k)==v then return v,d end
end
local function note(list,k,reason)
	list[#list+1]=k
	if reason=='unsupported' or reason=='unavailable' then list.unavailable=(list.unavailable or 0)+1 end
	if reason=='preserved' then list.kept=(list.kept or 0)+1 end
	receipt('padCapability',reason,k,false)
end
-- These owners were untouched by .157. Keep their original values separately
-- when the first recovery snapshot predates complete mode.
local function routing()
	local r={options={}}
	local alt=GetCVar('GamePadEmulateAlt')
	if plain(alt) and type(alt)=='string' then r.alt=alt end
	for _,k in ipairs({'layersTapLatch','layersDoubleBar','layersOrdered'}) do
		if db.Variables[k] and type(db(k))=='boolean' then
			r.options[k]={stored=rawget(db.Settings,k)~=nil,value=db(k)}
		end
	end
	return r
end
local function capture(skipped)
	local state={version=1,client=client(),set=guard(),character=UnitGUID('player'),
		personal=not not ConsolePortCharacterSettings,date=date('%Y-%m-%d %H:%M:%S'),options={},cvars={},bindings={}}
	assert(plain(state.character) and state.character and db.Settings and db.Gamepad,'Player settings are unavailable.')
	local plan={options={},cvars={}}
	local function cvar(k,want)
		local v,d=cvarInfo(k)
		if want==nil then want=d end
		if not v or want==nil or tostring(want)=='' then note(skipped,k,'unsupported') return end
		state.cvars[k]=v
		plan.cvars[k]=tostring(want)
		return true
	end
	local function option(k,want,proxy)
		local field=db.Variables and db.Variables[k]
		local now=field and db(k)
		if not field or field.hide or type(now)~=type(want) then note(skipped,k,'unavailable') return end
		if proxy and not cvar(proxy,want==true and 1 or want) then return end
		state.options[k]={stored=rawget(db.Settings,k)~=nil,value=now}
		plan.options[k]={stored=true,value=want}
	end
	-- Blizzard SettingsDefinitions Shared/Gamepad sliders use explicit proxy defaults.
	cvar('GamePadCameraYawSpeed',1.3)
	cvar('GamePadCameraPitchSpeed',1)
	cvar('GamepadCameraFollowOnStick',0)
	cvar('GamepadCameraFollowPitchOffset',15)
	cvar('GamePadBackPedalThreshold',0.6)
	local interact=GetCVar('SoftTargetInteract')
	if plain(interact) and interact then cvar('SoftTargetInteract',(interact=='2' or interact=='3') and 3 or 1)
	else note(skipped,'SoftTargetInteract','unavailable') end
	for k in ([[
		gamepadInvertPitch gamepadInvertYaw GamePadFaceMovementMount GamePadFaceMovementSwimming
		GamePadFaceMovementFreeFlying GamepadTargetingAnalogDeadzone GamepadTargetingAnalogPullbackThreshold
		GamepadTabFriendlyTargetAction GamepadTabHostileTargetAction GamepadCompassCustomFilterFriendly
		GamepadCompassCustomFilterEnemy GamepadCompassCustomFilterBoss GamepadCompassCustomFilterParty
		GamepadCompassCustomFilterCritter GamePadCursorSpeedStart GamePadCursorSpeedAccel GamePadCursorSpeedMax
		GamepadSwapTargetModifiers GamepadSwapFriendlyTargetActions GamepadSwapHostileTargetActions
		GamepadUsePartyTargeting GamepadRaidTargetingHoverMode GamepadHudModifierUsesToggle
	]]):gmatch('%S+') do cvar(k) end
	cvar('GamePadEmulateShift','PADLTRIGGER')
	cvar('GamePadEmulateCtrl','PADRTRIGGER')
	option('mvmtAnalog',true,'GamePadAnalogMovement')
	option('mvmtStrafeAngleTravel',0,'GamePadFaceMovementMaxAngle')
	option('mvmtStrafeAngleCombat',105,'GamePadFaceMovementMaxAngleCombat')
	option('mvmtRunThreshold',0.5,'GamePadRunThreshold')
	-- Native value 3 is a different mode in ConsolePort. Retain its cast and vehicle overrides.
	option('mvmtTurnWithCamera',1,'GamePadTurnWithCamera')
	option('mouseHandlingEnabled',true)
	option('mouseFreeCursorReticle',2,'GamePadCursorForTargeting')
	option('trgtShowInteractHint',true)
	option('UIenablePopups',true)
	option('UICursorLeftClick','PAD1')
	option('UICursorCancel','PAD2')
	option('UICursorRightClick','PAD3')
	option('UICursorSpecial','PAD4')
	option('raidCursorMode',plan.cvars.GamepadRaidTargetingHoverMode=='0' and 3 or 1)
	option('raidCursorModifier','<none>')
	option('raidCursorUp','PADDUP')
	option('raidCursorDown','PADDDOWN')
	option('raidCursorLeft','PADDLEFT')
	option('raidCursorRight','PADDRIGHT')
	option('unitHotkeySet','Left')
	option('unitHotkeyInstantMode',true)
	local buttons=db.Gamepad.Index.Button.Binding
	assert(buttons.PAD1 and buttons.PAD2 and buttons.PAD3 and buttons.PAD4,'Gamepad button data unavailable.')
	for _,ctx in ipairs({0,CPAPI.GamepadBindingContext}) do
		local row={}
		for btn in pairs(buttons) do
			for _,mod in ipairs(mods) do
				local key=mod..btn
				row[key]=binding(key,ctx)
			end
		end
		state.bindings[ctx]=row
	end
	state.routing=routing()
	plan.routing=copy(state.routing,{})
	return state,plan
end
local function checkEntry(entry,now)
	assert(type(entry)=='table' and type(entry.data)=='table' and entry.check==digest(entry.data),
		'Missing or damaged controller backup. No changes made.')
	local data=entry.data
	assert(data.client==now.client and data.version==now.version and data.character==now.character
		and data.set==now.set and data.personal==now.personal,'Use the original character, settings profile and binding set.')
	for _,group in ipairs({'options','cvars','bindings'}) do
		sameKeys(data[group],now[group])
	end
	for ctx,row in pairs(data.bindings) do
		sameKeys(row,now.bindings[ctx])
	end
	if data.routing then
		sameKeys(data.routing.options,now.routing.options)
		return data
	end
	local previous=copy(data,{})
	local route=entry.routing157
	if route then
		assert(route.forCheck==entry.check and route.check==digest(route.data),'Damaged modifier recovery data.')
		sameKeys(route.data.options,now.routing.options)
	end
	previous.routing=route and route.data or now.routing
	return previous
end
local function extendRecovery(entry,now)
	if not entry or entry.data.routing or entry.routing157 then return end
	local extra=copy(now.routing,{})
	entry.routing157={data=extra,check=digest(extra),forCheck=entry.check}
	assert(sameValue(checkEntry(entry,now).routing,now.routing),'Modifier backup failed.')
end

-- Freeze the plan before the first write. Only known default shortcuts may trade places.
-- Preserve mode resolves around occupied keys. Complete mode computes the
-- same reference map independently, then overlays only assigned positions.
local function planKeys(before,plan,skip,knownCommands,complete)
	local core=CPAPI.GamepadBindingContext
	local custom=db.Bindings.Custom
	local rows=copy(before.bindings,{})
	local common=rows[0]
	local extra=core and rows[core]
	local alt=GetCVar('GamePadEmulateAlt')
	if complete then
		for _,row in pairs(rows) do for k in pairs(row) do row[k]='' end end
		for _,row in pairs(plan.routing.options) do
			if row.value then row.value=false row.stored=true end
		end
		alt=nil
	end
	local function owner(key)
		if common[key] and common[key]~='' then return common[key] end
		return extra and extra[key] or ''
	end
	local function route(action)
		if not core then return 0 end
		assert(C_KeyBindings and C_KeyBindings.GetBindingContextForAction,'Native gamepad binding context unavailable.')
		local ctx=C_KeyBindings.GetBindingContextForAction(action)
		if not ctx or ctx==0 or ctx==core then return ctx or 0 end
	end
	local shift,ctrl='PADLTRIGGER','PADRTRIGGER'
	local layout=db.Gamepad.Active and db.Gamepad.Active.Layout
	if alt==shift or alt==ctrl or not plan.cvars.GamePadEmulateShift or not plan.cvars.GamePadEmulateCtrl
		or not common[shift] or not common[ctrl] then
		error('Cannot safely assign both triggers. Check the existing modifier setup.')
	end
	for _,key in ipairs({shift,ctrl}) do
		for _,mod in ipairs(mods) do
			local old=owner(mod..key)
			if not complete and old~='' and before.cvars[key==shift and 'GamePadEmulateShift' or 'GamePadEmulateCtrl']~=key then
				error('Trigger already in use: '..mod..key)
			end
		end
	end
	local chosen,used={},{}
	local function place(k,a,ctx)
		common[k]=ctx==0 and a or ''
		if extra then extra[k]=ctx==core and a or '' end
		chosen[k]=a
		used[a]=true
	end
	local function usable(k)
		return common[k]~=nil and not chosen[k] and k:match('PAD%w+$')~=alt
			and not (extra and extra[k]~='' and common[k]~='')
	end
	local function empty(k)
		return usable(k) and owner(k)==''
	end
	local function command(a)
		local name=a and a:match('^CLICK ([^:]+):')
		if name then
			if _G[name] or db.Actionbar.Binding[a] then return route(a) end
		elseif a and (knownCommands[a] or core and route(a)==core) then return route(a) end
	end
	local function assign(k,a,replace,spare)
		if a and used[a] then return end
		local ctx=command(a)
		if not ctx or complete and not common[k] then note(skip,k..' '..(a or 'unsupported'),'unavailable') return end
		if complete then
			assert(usable(k),'Duplicate preset key: '..k)
			return place(k,a,ctx)
		end
		local old=owner(k)
		if usable(k) and (old==a or empty(k) or old==replace) then
			place(k,a,ctx)
			return
		end
		-- A compatible existing key takes precedence over creating a second binding.
		for _,prefix in ipairs({'','SHIFT-','CTRL-','CTRL-SHIFT-'}) do
			for btn in pairs(db.Gamepad.Index.Button.Binding) do
				local candidate=prefix..btn
				if usable(candidate) and owner(candidate)==a then
					place(candidate,a,ctx)
					receipt('padConflict','alternate',k,candidate,'already assigned')
					skip[#skip+1]=k..' -> '..candidate
					return
				end
			end
		end
		if spare then
			for _,candidate in ipairs(spare) do
				if empty(candidate) then
					place(candidate,a,ctx)
					receipt('padConflict','alternate',k,candidate,'free key')
					skip[#skip+1]=k..' -> '..candidate
					return
				end
			end
		end
		note(skip,k..' occupied','preserved')
		receipt('padConflict','preserved',k,false,'prior binding kept')
	end
	local free={'CTRL-SHIFT-PADRSHOULDER','SHIFT-PADBACK','CTRL-PADBACK','CTRL-SHIFT-PADBACK',
		'SHIFT-PADFORWARD','CTRL-PADFORWARD','CTRL-SHIFT-PADFORWARD','CTRL-SHIFT-PADLSTICK','CTRL-SHIFT-PADRSTICK'}
	if layout and layout.PADSOCIAL then
		for _,k in ipairs({'SHIFT-PADSOCIAL','CTRL-PADSOCIAL','CTRL-SHIFT-PADSOCIAL'}) do free[#free+1]=k end
	end
	assign('PAD1','JUMP',nil,free)
	assign('PAD2','TOGGLEGAMEMENU',nil,free)
	assign('PAD3','INTERACTTARGET',nil,free)
	assign('PAD4',custom.UnitMenuTarget,chosen.PAD3=='INTERACTTARGET' and 'INTERACTTARGET' or nil,free)
	assign('PADFORWARD',custom.MenuRing,nil,free)
	assign('PADBACK',custom.UICursorToggle,nil,free)
	assign('PADLSTICK','TOGGLEAUTORUN',nil,free)
	assign('PADLSHOULDER',custom.TargetFriendly or 'TARGETNEARESTFRIEND','TARGETNEARESTFRIEND',free)
	assign('PADRSHOULDER',custom.TargetHostile or 'TARGETNEARESTENEMY','TARGETNEARESTENEMY',free)
	assign('SHIFT-PADLSHOULDER',custom.EasyMotion,nil,free)
	assign('CTRL-SHIFT-PADLSHOULDER',custom.RaidCursorToggle,nil,free)
	assign('CTRL-PADLSHOULDER',custom.QuickMenu,nil,free)
	assign('CTRL-PADRSHOULDER','CLICK ConsolePortClearTarget:LeftButton',nil,free)
	-- Use a demonstrated Guide key on this layout before consuming a second chord.
	local function existing(action)
		for _,k in ipairs({'PADSYSTEM','PADSOCIAL','CTRL-SHIFT-PADSOCIAL','PADRSTICK',
			'SHIFT-PADRSTICK','CTRL-PADRSTICK','CTRL-SHIFT-PADLSTICK','CTRL-SHIFT-PADRSTICK'}) do
			local button=k:match('PAD%w+$')
			if (button=='PADRSTICK' or button=='PADLSTICK' or layout and layout[button])
				and usable(k) and owner(k)==action then return k end
		end
	end
	local smart='CLICK ConsolePortUtilityToggle:Smart'
	if db('ringGeneratesmart') then assign(existing(smart) or 'CTRL-PADFORWARD',smart,nil,free) end
	local ping=db('ringGeneratepings') and 'CLICK ConsolePortUtilityToggle:Pings' or knownCommands.TOGGLEPINGSYSTEM and 'TOGGLEPINGSYSTEM'
	-- On the stock Guide the modified right stick already has two shortcuts. Use
	-- both triggers and the stick clicks as a pair, keeping recenter and Smart intact.
	local zoom={}
	for i,a in ipairs({'CAMERAZOOMIN','CAMERAZOOMOUT'}) do
		local prior=existing(a)
		local pref=i==1 and 'SHIFT-PADRSTICK' or 'CTRL-PADRSTICK'
		local pair=i==1 and 'CTRL-SHIFT-PADLSTICK' or 'CTRL-SHIFT-PADRSTICK'
		local k=prior or empty(pref) and pref or empty(pair) and pair
		if not k then
			for _,candidate in ipairs(free) do
				if candidate~=zoom[1] and empty(candidate) then k=candidate break end
			end
		end
		zoom[i]=k
	end
	if zoom[1] and zoom[2] and zoom[1]~=zoom[2] and command('CAMERAZOOMIN') and command('CAMERAZOOMOUT') then
		assign(zoom[1],'CAMERAZOOMIN')
		assign(zoom[2],'CAMERAZOOMOUT')
	else note(skip,'Zoom pair','unavailable') end
	if ping and command(ping) and usable('PADRSTICK') and owner('PADRSTICK')=='CENTERCAMERA' and empty('CTRL-SHIFT-PADLSTICK') and command('CENTERCAMERA') then
		place('CTRL-SHIFT-PADLSTICK','CENTERCAMERA',command('CENTERCAMERA'))
		place('PADRSTICK',ping,command(ping))
	elseif ping and owner('PADRSTICK')=='CENTERCAMERA' and used[smart] and db('ringGeneratepings') then
		assign('PADRSTICK','CENTERCAMERA')
		note(skip,'Pings via Smart Ring','alternate')
	elseif ping then assign('PADRSTICK',ping,nil,free) end
	if not used.CENTERCAMERA then assign(existing('CENTERCAMERA') or 'CTRL-SHIFT-PADLSTICK','CENTERCAMERA',nil,free) end
	if db('ringGeneratemarkers') and not used[smart] then assign(complete and 'CTRL-PADFORWARD' or 'CTRL-SHIFT-PADRSHOULDER','CLICK ConsolePortUtilityToggle:TargetMarkers',nil,free) end
	for _,row in ipairs({
		{'SHIFT-PADFORWARD','TOGGLEBACKPACK'},{'SHIFT-PADBACK','TOGGLEQUESTLOG'},{'CTRL-PADBACK','OPENCHAT'},
		{'CTRL-SHIFT-PADFORWARD','TARGETFOCUS'},{'CTRL-SHIFT-PADBACK','FOCUSTARGET'},
		{'CTRL-SHIFT-PADRSHOULDER','TARGETPET'},{'SHIFT-PADLSTICK','TARGETSELF'},
		{'CTRL-PADLSTICK','ASSISTTARGET'},{'SHIFT-PADRSHOULDER','TARGETLASTHOSTILE'},
		{'CTRL-SHIFT-PADRSTICK','FLIPCAMERAYAW'},
	}) do assign(existing(row[2]) or row[1],row[2],nil,free) end
	if layout and layout.PADSOCIAL then
		assign(existing('TOGGLESHEATH') or 'SHIFT-PADSOCIAL','TOGGLESHEATH')
		if _G.ConsolePortRangedWeapon then assign('CTRL-PADSOCIAL','CLICK ConsolePortRangedWeapon:LeftButton') end
	end
	local bars=db.Actionbar
	local keys={'PADDLEFT','PADDUP','PADDRIGHT','PADDDOWN','PAD3','PAD4','PAD2','PAD1'}
	local layers={'','SHIFT-','CTRL-','CTRL-SHIFT-'}
	local names={'ACTIONBUTTON','MULTIACTIONBAR1BUTTON','MULTIACTIONBAR2BUTTON','MULTIACTIONBAR3BUTTON'}
	for layer,mod in ipairs(layers) do
		for i,btn in ipairs(keys) do
			if layer>1 or i<=4 then
				local k=mod..btn
				local a=bars.Gamepad and bars.Gamepad.Format:format(layer,i) or names[layer]..i
				if complete and common[k] and bars.Binding[a] then
					assert(usable(k) and command(a),'Cannot resolve action bar key: '..k)
					place(k,a,command(a))
				elseif bars.Binding[a] and command(a) then
					if empty(k) or usable(k) and owner(k)==a then place(k,a,command(a))
					else note(skip,k..' occupied','preserved') end
				else note(skip,k..' bar','unavailable') end
			end
		end
	end
	assert(next(chosen),'No supported controller actions available.')
	if complete then
		-- Only take over preset keys and the two modifier buttons. Keep unrelated
		-- bindings (including extra device keys and Alt variants) in their own context.
		local keepAlt=plan.routing.alt
		local clicks={}
		for ctx,row in pairs(before.bindings) do
			for k,old in pairs(row) do
				if old=='CAMERAORSELECTORMOVE' or old=='TURNORACTION' then
					local btn=k:match('PAD%w+$')
					if chosen[k] or btn==shift or btn==ctrl then
						clicks[old]=clicks[old] or k
					else clicks[old]=true end
				end
			end
		end
		for ctx,row in pairs(before.bindings) do
			for k,old in pairs(row) do
				local btn=k:match('PAD%w+$')
				if chosen[k] or btn==shift or btn==ctrl then
					if keepAlt==btn then plan.routing.alt='none' end
					if old~='' and old~=rows[ctx][k] then
						skip.replaced=(skip.replaced or 0)+1
						receipt('padConflict','replaced',k,ctx,'planned')
					end
				else rows[ctx][k]=old end
			end
		end
		-- Follow the Universal Guide's pointer keys if the previous key was
		-- taken over. Never displace another non-preset shortcut to do so.
		for _,action in ipairs({'CAMERAORSELECTORMOVE','TURNORACTION'}) do
			if type(clicks[action])=='string' then
				local id=action=='CAMERAORSELECTORMOVE' and 'PAD5' or 'PAD6'
				local ctx=command(action)
				for _,key in ipairs({id,id=='PAD5' and 'PAD6' or 'PAD5','PADSOCIAL','PADSYSTEM'}) do
					if ctx and empty(key) and key~=plan.routing.alt
						and (key=='PAD5' or key=='PAD6' or layout and layout[key]) then
						place(key,action,ctx)
						receipt('padConflict','alternate',clicks[action],key,'pointer')
						break
					end
				end
				if not used[action] and ctx then
					for _,key in ipairs({id,id=='PAD5' and 'PAD6' or 'PAD5'}) do
						local old=owner(key)
						if common[key] and not chosen[key] and key~=plan.routing.alt
							and old~='CAMERAORSELECTORMOVE' and old~='TURNORACTION' then
							for c,row in pairs(rows) do
								if row[key]~='' then
									skip.replaced=(skip.replaced or 0)+1
									receipt('padConflict','replaced',key,c,'planned')
								end
							end
							place(key,action,ctx)
							receipt('padConflict','alternate',clicks[action],key,'pointer')
							break
						end
					end
				end
				if not used[action] then note(skip,action,'unavailable') end
			end
		end
	end
	return rows,chosen
end

-- Non-pad input owners and unrelated scalar preferences are operation-local witnesses only.
local function witnesses(state)
	local other={keys={},options={},vars={}}
	local known={}
	for i=1,GetNumBindings() do
		local row={GetBinding(i)}
		local name=row[1]
		if name then
			known[name]=true
			for j=3,#row do
				local key=row[j]
				if key~='' and not (key:match('^PAD%w+$') or key:match('%-PAD%w+$')) then other.keys[key]=binding(key,0) end
			end
		end
	end
	for k,v in pairs(db.Settings) do
		if not state.options[k] and not state.routing.options[k] and (type(v)=='string' or type(v)=='boolean' or type(v)=='number') then other.options[k]=v end
	end
	for _,group in pairs(db.Console) do
		for _,row in ipairs(group) do
			local key=row.cvar
			-- These two outputs are derived by MirrorMouseEmulation from the
			-- saved chord map and current cursor owner, including temporary UI holds.
			local name=key:lower()
			if not state.cvars[key] and name~='gamepademulatealt'
				and name~='gamepadcursorleftclick' and name~='gamepadcursorrightclick' then
				local v=GetCVar(key)
				if plain(v) and type(v)=='string' then other.vars[key]=v end
			end
		end
	end
	return other,known
end
local function check(state,other,chosen)
	assert(guard()==state.set,'Binding set changed.')
	assert(sameValue(routing(),state.routing),'Modifier routing mismatch.')
	for k,row in pairs(state.options) do
		assert((rawget(db.Settings,k)~=nil)==row.stored and equivalent(db(k),row.value),'Option mismatch: '..k)
	end
	for k,v in pairs(state.cvars) do assert(equivalent(GetCVar(k),v),'CVar mismatch: '..k) end
	for ctx,row in pairs(state.bindings) do
		for k,v in pairs(row) do assert(binding(k,ctx)==v,'Binding mismatch: '..k) end
	end
	for k,a in pairs(chosen or {}) do assert(value(CPAPI.GetBindingAction(k,false))==a,'Shadowed key: '..k) end
	if not sameValue(witnesses(state),other) then
		receipt('padGuard','mismatch','unrelated controls',false)
		error('Unrelated setting or input changed.')
	end
end
local function setOption(k,row)
	if (rawget(db.Settings,k)~=nil)==row.stored and db(k)==row.value then return end
	if row.stored then rawset(db.Settings,k,row.value) else
		rawset(db.Settings,k,nil)
		-- The inherited walk threshold is sampled from the live CVar at startup.
		-- A reload under the preset can therefore leave its cached default at 0.5.
		if k=='mvmtRunThreshold' and db(k)~=row.value and rawget(ConsolePortSettings,k)==nil then
			local defaults=getmetatable(ConsolePortSettings)
			if defaults and type(defaults.__index)=='table' then defaults.__index[k]=row.value end
		end
	end
	db:TriggerEvent('Settings/'..k,db(k))
	assert(equivalent(db(k),row.value),'Setting not retained: '..k)
end
-- Reuse the normal input and bar consumers. Never clear another frame's
-- priority claims. An open interface can legitimately own a gameplay key.
local function visibleOwner(k,a,mod)
	local live=value(CPAPI.GetBindingAction(k,true))
	if live==a or CPAPI.DirectionalBinding and live==CPAPI.DirectionalBinding(a,k) then return true end
	local name,button=live:match('^CLICK ([^:]+):(.+)$')
	local frame=name and _G[name]
	local slot=db.Actionbar.Binding[a]
	if button=='ControllerInput' and slot and frame and frame.GetAttribute
		and frame:GetAttribute('labtype-'..mod)=='action'
		and frame:GetAttribute('labaction-'..mod)==slot then return true end
	local widget=db.Input and db.Input.Widgets and db.Input.Widgets[k]
	local claim=widget and widget.activeOverride
	if claim and name and name==(claim.target or widget:GetName()) and button==(claim.button or 'LeftButton') then
		return false
	end
	receipt('padConflict','mismatch',k,false,button=='ControllerInput' and 'action proxy' or 'effective owner')
	error('Conflicting effective binding: '..k,0)
end
local function refresh(state,chosen)
	local pad=db.Gamepad
	if not pad.GetBindings or not pad.ReindexModifiers then
		assert(not state.complete,'Gamepad binding services unavailable.')
		return
	end
	pad:ReindexModifiers()
	local keys=pad:GetBindings(true)
	db:TriggerEvent('OnNewBindings',keys)
	if db.Layers and db.Layers.Refresh then db.Layers:Refresh() end
	if not state.complete then return end
	local manager=_G.ConsolePortBarManager
	local pending=0
	for k,a in pairs(chosen) do
		local mod,btn=k:match('^(.-)(PAD%w+)$')
		assert(keys[btn] and keys[btn][mod]==a,'Missing controller layer: '..k)
		if db.Actionbar.Gamepad and db.Actionbar.Binding[a] then
			local name=a:match('^CLICK ([^:]+):')
			local button=name and _G[name]
			assert(button and button:GetAttribute(CPAPI.ActionTypePress)=='action','Missing gamepad action owner: '..k)
		end
		if manager and manager.GetBindings and db.Actionbar.Binding[a] then
			local row=manager:GetBindings(btn)
			assert(row and row[mod]==a,'Stale action bar: '..k)
		end
		local side=a=='CAMERAORSELECTORMOVE' and 'LeftClick' or a=='TURNORACTION' and 'RightClick'
		if side and pad.Mouse then
			local indexed=CPAPI.IsRetailVersion and pad.Mouse.PointerKeys or pad.Mouse.HUDKeys
			assert(indexed and indexed[k]==side,'Pointer binding missing: '..k)
		end
		if not visibleOwner(k,a,mod) then
			pending=pending+1
			receipt('padConflict','unverified',k,false,'active interface')
		end
	end
	state.pending=pending
end
local function changed(before,plan)
	local n=0
	for k,v in pairs(plan.cvars) do if not equivalent(before.cvars[k],v) then n=n+1 end end
	for k,v in pairs(plan.options) do if not sameValue(before.options[k],v) then n=n+1 end end
	for k,v in pairs(plan.routing.options) do if not sameValue(before.routing.options[k],v) then n=n+1 end end
	if before.routing.alt~=plan.routing.alt then n=n+1 end
	return n
end
local function commit(state,other,chosen,undo)
	local failed,dirty={},false
	local function run(k,fn,...)
		local ok=pcall(fn,...)
		if not ok then
			receipt('padWrite','rejected',k,false,undo and 'rollback' or 'write')
			if not undo then error('Could not commit '..k..'.',0) end
			failed[#failed+1]=k
		else receipt('padWrite','observed',k,true,undo and 'rollback' or 'readback') end
	end
	local function put(k,a,ctx)
		local ok,why=writeBinding(k,a,ctx~=0 and ctx or nil)
		assert(ok or a=='' and binding(k,ctx)=='',why)
	end
	assert(guard()==state.set,'Binding set changed.')
	if state.routing.alt and GetCVar('GamePadEmulateAlt')~=state.routing.alt then
		run('GamePadEmulateAlt',writeCVar,'GamePadEmulateAlt',state.routing.alt)
	end
	for k,row in pairs(state.routing.options) do
		if (rawget(db.Settings,k)~=nil)~=row.stored or db(k)~=row.value then run(k,setOption,k,row) end
	end
	for k,row in pairs(state.options) do
		if (rawget(db.Settings,k)~=nil)~=row.stored or db(k)~=row.value then run(k,setOption,k,row) end
	end
	for k,v in pairs(state.cvars) do
		if not equivalent(GetCVar(k),v) then run(k,writeCVar,k,v) end
	end
	-- Remove context shadows before installing their new owner.
	for _,clear in ipairs({true,false}) do
		for ctx,row in pairs(state.bindings) do
			for k,v in pairs(row) do
				if (v=='')==clear and binding(k,ctx)~=v then
					dirty=true
					run(k,put,k,v,ctx)
				end
			end
		end
	end
	if undo then
		local found=witnesses(state)
		for k in pairs(found.options) do
			if other.options[k]==nil then rawset(db.Settings,k,nil) db:TriggerEvent('Settings/'..k,db(k)) end
		end
		for k,v in pairs(other.options) do
			if found.options[k]~=v then run(k,setOption,k,{stored=true,value=v}) end
		end
		for k,v in pairs(other.vars) do if found.vars[k]~=v then run(k,writeCVar,k,v) end end
		for k,v in pairs(other.keys) do if binding(k,0)~=v then run(k,put,k,v,0) end end
	end
	check(state,other,chosen)
	if dirty or undo then
		run('SaveBindings',saveBindings)
		db.Gamepad:QueueOnNewBindings()
		check(state,other,chosen)
	end
	if state.complete or not chosen then
		refresh(state,chosen)
		check(state,other,chosen)
	end
	assert(#failed==0,'Rollback incomplete: '..table.concat(failed,', '))
end
local function execute(mode)
	local skip={}
	local before,plan=capture(skip)
	local other,known=witnesses(before)
	local s=slots()
	local restoring=mode=='manual' or mode=='recovery'
	receipt('padCapability','observed',before.client,#skip,'unavailable settings')
	if mode=='backup' then
		check(before,other)
		save('manual',before)
		notice('Manual backup saved '..before.date..'.')
		return
	end
	local target,chosen
	if restoring then
		target=checkEntry(s[mode],before)
	else
		if s.recovery then checkEntry(s.recovery,before) end
		plan.complete=mode=='complete'
		plan.bindings,chosen=planKeys(before,plan,skip,known,plan.complete)
		target=plan
		target.set=before.set
		check(before,other)
		if not s.recovery then save('recovery',before) end
		local saved=slots()
		if plan.complete then
			extendRecovery(saved.recovery,before)
			if saved.manual and saved.manual.data and not saved.manual.data.routing
				and pcall(checkEntry,saved.manual,before) then extendRecovery(saved.manual,before) end
		end
		checkEntry(saved.recovery,before)
	end
	receipt('padPreset','attempt',mode,false,'before write')
	local ok,reason=pcall(commit,target,other,chosen)
	if not ok then
		local cause=type(reason)=='string' and (reason:match('([A-Z%-]*PAD[A-Z0-9]+)') or reason:match('(GamePad%w+)'))
		receipt('padPreset','incomplete',mode,false,cause or 'rollback requested')
		local restored,why=pcall(commit,before,other,nil,true)
		receipt('padRollback',restored and 'restored' or 'incomplete',mode,restored,'readback')
		if not restored then error('Rollback incomplete. Backups retained. '..tostring(why),0) end
		error('Failed. Previous controls restored. 0 bindings applied, 0 conflicts replaced, 0 settings updated. '..tostring(reason)..(slots().recovery and ' Recovery available.' or ''),0)
	end
	if mode=='recovery' then s.recovery=nil end
	if restoring then
		receipt('padPreset','restored',mode,true,'configuration readback only')
		notice('Restored and verified '..mode..' backup from '..target.date..'.')
		return
	end
	local total=0
	for _ in pairs(chosen) do total=total+1 end
	local pending=target.pending or 0
	local status=not target.complete and 'Preserve mode, stored keys' or pending>0 and 'Applied, UI owns some keys' or 'Supported layout applied'
	local counts=('%d bindings verified, %d conflicts replaced, %d settings updated, %d unavailable, %d kept, %d awaiting UI release.'):format(
		total-pending,skip.replaced or 0,changed(before,plan),skip.unavailable or 0,skip.kept or 0,pending)
	receipt('padPreset',pending>0 and 'unverified' or 'confirmed',mode,pending==0,counts)
	notice(status..'. '..counts..' Recovery: '..slots().recovery.data.date..'.')
end
local busy
local function accept(mode)
	if busy then return end
	busy=true
	receipt('padChoice','accepted',mode,true)
	local ok,err=pcall(execute,mode)
	busy=nil
	if not ok then
		receipt('padPreset',InCombatLockdown() and 'blocked' or 'rejected',mode,false,'not committed')
		notice(tostring(err))
	end
end
local function prompt(mode)
	guard()
	local s=slots()
	local function stamp(entry) return entry and entry.data and entry.data.date or 'none' end
	local dates=('\n\nRecovery: %s\nManual: %s'):format(stamp(s.recovery),stamp(s.manual))
	local text,first,third
	if mode=='apply' or mode=='complete' then
		text=mode=='complete' and 'Apply the complete gamepad preset? Conflicting controller bindings and modifier settings will be replaced. Action bar contents stay in place.'
			or 'Apply preferences and fill available controls? Existing bindings take priority. Some preset shortcuts may be unavailable or use alternate buttons.'
		text=text..' Your first recovery backup will be kept.'
		if CPAPI.IsRetailVersion then text='Forever-inspired ConsolePort VR layout for Retail.\n'..text end
	elseif mode=='backup' then
		text='Save current gamepad controls and preset preferences? This replaces only your manual backup.'
	else
		if not s.recovery and not s.manual then notice('No gamepad backup for this client.') return end
		text='Restore the selected settings and bindings? Later changes to these controls will be replaced.'
		mode=s.recovery and 'recovery' or 'manual'
		first=s.recovery and 'Restore recovery' or 'Restore manual'
		third=s.recovery and s.manual and 'Restore manual' or nil
	end
	CPAPI.Popup('ConsolePort_GamepadPreset_'..mode,{
		text=text..dates,button1=first or ACCEPT,button2=CANCEL,button3=third,hideOnEscape=true,
		OnAccept=function() accept(mode) end,
		OnCancel=function() receipt('padChoice','cancelled',mode,false) end,
		OnAlt=third and function() accept('manual') end or nil,
	})
end
function backup.GamepadPreset(mode)
	receipt('padChoice','selected',mode,false)
	local ok,err=pcall(prompt,mode)
	if not ok then receipt('padChoice','blocked',mode,false) notice(tostring(err)) end
end
end
