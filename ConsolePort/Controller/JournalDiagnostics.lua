-- VR Journal's bounded flight recorder. No input ownership or protected frame hooks.
local _, diagnosticDB = ...
local journal, session, version, build, icon
local ring, head, used = {}, 0, 0
local active, deadline, timer, badge, finishedTimer
local latest, pending = {}, {}
local busy, sequence = false, 0
local eventFrame = CreateFrame('Frame')
local function guard(fn,...)
	if busy then return end
	busy=true
	local ok,result=pcall(fn,...)
	busy=false
	if not ok and journal then
		journal.observerErrors=(journal.observerErrors or 0)+1
		if not journal.lastObserverFailure or journal.lastObserverFailure.session~=session then
			local reason=not (issecretvalue and issecretvalue(result)) and type(result)=='string' and result:sub(1,256)
			journal.lastObserverFailure={session=session,version=version,build=build,reason=reason or 'unreadable'}
		end
	end
	if ok then return result end
end
local function scalar(v)
	if issecretvalue and issecretvalue(v) then return nil end
	local t=type(v)
	if t=='string' then return v:sub(1,96) end
	if t=='number' or t=='boolean' then return v end
end
local function read(fn,...)
	if type(fn)=='function' then
		local ok,v=pcall(fn,...)
		if ok then return scalar(v) end
	end
end
local function snapshot()
	local d=CPAPI.FeedbackDevices or {}
	local a,b
	if CPAPI.GetCompanionControllerIDs then a,b=CPAPI.GetCompanionControllerIDs() end
	local frames=GetMouseFoci and GetMouseFoci()
	local focus=frames and frames[1] or GetMouseFocus and GetMouseFocus()
	local s={primary=scalar(a) or d.first,secondary=scalar(b) or d.second,activeDevice=d.active,
		pinned=d.pin,outputAvailable=d.output,combat=read(InCombatLockdown),vehicle=read(UnitInVehicle,'player'),
		mounted=read(IsMounted),flying=read(IsFlying),swimming=read(IsSwimming),submerged=read(IsSubmerged),
		target=read(UnitExists,'target'),zoom=read(GetCameraZoom),shift=read(IsShiftKeyDown),
		ctrl=read(IsControlKeyDown),alt=read(IsAltKeyDown), focus=focus and not focus:IsForbidden() and read(focus.GetName,focus) or nil}
	local panels={}
	for _,name in ipairs({'ConsolePortConfig','ConsolePortBugReader','WorldMapFrame','CharacterFrame','PetBattleFrame','BankFrame','PVEFrame','MerchantFrame'}) do
		local panel=_G[name]
		if panel and read(panel.IsShown,panel) then panels[#panels+1]=name end
	end
	s.panels=panels
	local tracker=ObjectiveTrackerFrame
	if tracker and not tracker:IsForbidden() then
		s.trackerShown=read(tracker.IsShown,tracker)
		s.trackerAlpha=read(tracker.GetAlpha,tracker)
	end
	s.afk=read(UnitIsAFK,'player');s.lowMana=read(CPAPI.IsLowMana)
	s.heldCasting=read(GetCVar,'ActionButtonUseKeyHeldSpell')
	local settings=ConsolePortCharacterSettings or ConsolePortSettings
	if type(settings)=='table' then
		s.config={}
		for _,k in ipairs({'companionMode','dynamicControllerLighting','dynamicControllerVibration','unitHotkeySet','lazyLoadingEnable','autoSellJunk'}) do s.config[k]=scalar(rawget(settings,k)) end
	end
	s.primaryPower=d.Power and read(d.Power,d,s.primary)
	s.secondaryPower=d.Power and read(d.Power,d,s.secondary)
	for k,v in pairs(latest) do s[k]=v end
	return s
end
local function safeState()
	local ok,s=pcall(snapshot)
	if ok then return s end
	journal.observerErrors=(journal.observerErrors or 0)+1
	return {partial=true}
end
-- Successful checks are detailed only during reproduction; anomalies remain automatic.
local function focusState(frame)
	if frame and not frame:IsForbidden() then
		local name=read(frame.GetName,frame) or read(frame.GetObjectType,frame)
		return name
	end
end
local function history(limit)
	local out,now={},GetTime()
	for i=math.min(used,limit),1,-1 do
		local e=ring[(head-i)%500+1]
		if now-e[1]<=30 then out[#out+1]={unpack(e,1,6)} end
	end
	return out
end
local function id()
	journal.serial=journal.serial+1
	return session..'-'..journal.serial
end
local function finish(reason)
	if not active then return end
	active.reason=reason
	active.ended=time();active.endTick=math.min(GetTime(),deadline)
	active.final=safeState()
	eventFrame:UnregisterEvent('GLOBAL_MOUSE_DOWN');eventFrame:UnregisterEvent('GLOBAL_MOUSE_UP')
	active=nil
	if timer then timer:Cancel();timer=nil end
	if badge then
		badge:SetText(reason=='complete' and 'Saved' or '')
		if reason=='complete' then finishedTimer=C_Timer.NewTimer(2,function() if not active then badge:SetText('') end;finishedTimer=nil end) end
	end
end
local function correlate(row)
	if not active then return end
	row.repro=active.id
	local ids=active.findings
	if #ids<80 and ids[#ids]~=row.id then ids[#ids+1]=row.id end
end
local function report(sub,code,expected,actual,confidence,source,severity,detail)
	if not journal then return end
	local now=GetTime()
	if active and now>=deadline then finish('complete') end
	local rows=journal.records
	local row
	for i=#rows,1,-1 do
		local r=rows[i]
		if r.code==code and r.source==source and r.detail==detail and r.version==version and r.build==build then row=r;break end
	end
	if row then
		row.count=row.count+1;row.last=time();row.lastSession=session;row.update=id()
		correlate(row)
		if row.sampleSession==session and now-(row.sampleAt or 0)<5 then return end
	else
		if #rows>=80 then
			local evict=1
			for i,r in ipairs(rows) do if r.severity~='critical' then evict=i;break end end
			if rows[evict].severity=='critical' then
				if severity~='critical' then journal.droppedOther=(journal.droppedOther or 0)+1;return end
				journal.rotatedCritical=(journal.rotatedCritical or 0)+1
				local log=journal.criticalRotation or {};journal.criticalRotation=log
				if #log>=32 then table.remove(log,1) end
				local old=rows[evict];log[#log+1]={id=old.id,code=old.code,source=old.source,count=old.count,last=old.last}
			end
			pending[rows[evict].id]=nil
			table.remove(rows,evict)
		end
		row={id=id(),first=time(),last=time(),firstSession=session,lastSession=session,count=1,version=version,
			build=build,client=CPAPI.IsCamelotVersion and 'Forever' or 'Retail',subsystem=sub,code=code,
			source=source,severity=severity or 'warning',confidence=confidence,expected=expected,detail=detail}
		row.update=row.id;rows[#rows+1]=row
	end
	local sample={state=safeState(),before=history(32),after={},observed=scalar(actual),session=session,time=time()}
	-- Link nearby evidence in this session without assigning causality.
	for i=#rows,1,-1 do
		local prior=rows[i]
		if prior~=row and prior.sampleSession==session and now-(prior.sampleAt or 0)<=2 then
			sample.related=sample.related or {};sample.related[#sample.related+1]=prior.id
			if #sample.related==4 then break end
		end
	end
	row.firstSample=row.firstSample or sample; row.latest=sample
	row.sampleAt=now;row.sampleSession=session
	correlate(row)
	-- Each record can collect follow-up even when several distinct failures coincide.
	pending[row.id]={sample=sample,untilTime=now+3}
	return sample
end
local function note(sub,op,value,extra)
	if not journal then return end
	local now=GetTime()
	if active and now>=deadline then finish('complete') end
	head=head%500+1;used=math.min(500,used+1)
	local e=ring[head] or {};ring[head]=e
	sequence=sequence+1
	e[1],e[2],e[3],e[4],e[5],e[6]=now,sub,op,scalar(value),scalar(extra),sequence
	if active then
		if #active.events<500 then active.events[#active.events+1]={unpack(e,1,6)} else active.dropped=(active.dropped or 0)+1 end
	end
	for k,p in pairs(pending) do
		if now>p.untilTime or #p.sample.after>=12 then pending[k]=nil
		else p.sample.after[#p.sample.after+1]={unpack(e,1,6)} end
	end
end
-- Sparse LED transition history. Native writes have no physical acknowledgement.
local function ledDelivery(stage,color,detail)
 if not journal then return end
 local rows=journal.ledDelivery
 if type(rows)~='table' then rows={};journal.ledDelivery=rows end
 if #rows>=96 then table.remove(rows,1) end
 local d=CPAPI.FeedbackDevices
 local row={session=session,version=version,time=time(),at=GetTime(),stage=stage,
  afk=read(UnitIsAFK,'player'),mounted=read(IsMounted),primary=d and d.first,partner=d and d.second,
  selected=read(GetCVar,'GamePadSingleActiveID'),active=read(C_GamePad.GetActiveDeviceID),
  detail=scalar(detail)}
 if stage=='primary transition write' then
	 row.faction=read(UnitFactionGroup,'player');row.stealthed=read(IsStealthed)
	 row.combat=read(InCombatLockdown);row.resting=read(IsResting)
 end
 if color then row.r,row.g,row.b=scalar(color.r),scalar(color.g),scalar(color.b) end
 rows[#rows+1]=row
end
function CPAPI.JournalLedDelivery(...) guard(ledDelivery,...) end
function CPAPI.JournalEvent(...) guard(note,...) end
function CPAPI.JournalState(sub,key,value)
	guard(function()
		value=scalar(value)
		if latest[key]~=value then
			latest[key]=value;note(sub,key,value)
			if journal and key=='restoreNativeStage' then
				journal.lastRestore={stage=value,time=time(),session=session,version=version}
			end
			if journal and (key=='assignedPrimary' or key=='assignedCompanion' or key=='temporaryPrimary' or key=='nativeAssistantAvailable') then
				local rows=journal.assignmentHistory or {};journal.assignmentHistory=rows
				if #rows>=24 then table.remove(rows,1) end
				rows[#rows+1]={session=session,time=time(),version=version,key=key,value=value}
			end
		end
	end)
end
function CPAPI.JournalFinding(...) return guard(report,...) end
-- Observe only while a controller pointer is over an ability or a click awaits an outcome.
-- Global mouse events report dispatch, not which device sent the click.
local abilityFrame,abilityFocus,abilityRow,abilityTimer
local castEvents={"UNIT_SPELLCAST_START","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}
local function finishAbility()
	if abilityTimer then abilityTimer:Cancel();abilityTimer=nil end
	if abilityRow and abilityRow.controllerDown and not abilityRow.mouseDown then abilityRow.outcome='native mouse dispatch unobserved' end
	abilityRow=nil
	if abilityFrame then
		for _,name in ipairs(castEvents) do
			if abilityFrame:IsEventRegistered(name) then abilityFrame:UnregisterEvent(name) end
		end
		if not abilityFocus then abilityFrame:UnregisterEvent('GLOBAL_MOUSE_DOWN') end
	end
end
local function observeAbility(stage,side,chord)
	local node=abilityFocus
	if not node or node:IsForbidden() or not journal then return end
	local hit
	for _,f in ipairs(GetMouseFoci()) do
		if f:IsForbidden() then return end
		if f:IsVisible() and f:IsMouseClickEnabled() then hit=f;break end
	end
	if hit~=node then return end
	local now=GetTime()
	local row=abilityRow
	if not row or row.side~=side or row[stage] or now-row.at>.15 then
		finishAbility()
		local rows=journal.abilityClicks or {};journal.abilityClicks=rows
		if #rows>=24 then table.remove(rows,1) end
		local spell=read(node.GetAttribute,node,'spell') or scalar(node.spellID)
		local slot=read(node.GetAttribute,node,'action') or scalar(node.action)
		if type(slot)=='number' and GetActionInfo then
			local kind,id=GetActionInfo(slot)
			if scalar(kind)=='spell' then spell=scalar(id) end
		end
		local parent=node:GetParent()
		if not spell and parent and (parent==StanceBar or parent==StanceBarFrame or parent==ShapeshiftBarFrame)
			and GetShapeshiftFormInfo then
			local index=read(node.GetID,node)
			if index and index>0 then spell=scalar(select(4,GetShapeshiftFormInfo(index))) end
		end
		row={at=now,time=time(),version=version,session=session,side=side,focus=read(node.GetName,node) or 'unnamed',
			slot=slot,spell=type(spell)=='number' and spell or nil,combat=read(InCombatLockdown),
			enabled=read(node.IsEnabled,node),outcome='unverified'}
		rows[#rows+1]=row;abilityRow=row
		if row.spell then
			for _,name in ipairs(castEvents) do
				if CPAPI.IsEventValid(name) then abilityFrame:RegisterUnitEvent(name,'player','pet') end
			end
		end
		abilityTimer=C_Timer.NewTimer(5,finishAbility)
	end
	row[stage]=true
	if chord then
		row.chord=chord
		row.nativeButton=read(GetCVar,side=='LeftButton' and 'GamePadCursorLeftClick' or 'GamePadCursorRightClick')
		row.nativeSlotMatches=row.nativeButton==chord:match('(PAD[%u%d]+)$')
	end
end
local function abilityEvent(_,event,a,b,c)
	if event=='GLOBAL_MOUSE_DOWN' then
		if a=='LeftButton' or a=='RightButton' then observeAbility('mouseDown',a) end
	elseif abilityRow and abilityRow.mouseDown and abilityRow.spell and scalar(c)==abilityRow.spell then
		if event=='UNIT_SPELLCAST_START' then abilityRow.castStarted=true
		elseif event=='UNIT_SPELLCAST_SUCCEEDED' then abilityRow.outcome='matching spell succeeded';finishAbility()
		elseif event=='UNIT_SPELLCAST_INTERRUPTED' or event=='UNIT_SPELLCAST_FAILED' then
			abilityRow.outcome=event=='UNIT_SPELLCAST_FAILED' and 'matching spell failed' or 'matching spell interrupted'
			finishAbility()
		end
	end
end
function CPAPI.JournalAbilityFocus(node)
	if abilityFocus==node then return end
	if node and abilityRow then finishAbility() end
	abilityFocus=node
	if not node then
		if abilityFrame then abilityFrame:UnregisterEvent('GLOBAL_MOUSE_DOWN') end
		return
	end
	if not abilityFrame then
		abilityFrame=CreateFrame('Frame')
		abilityFrame:SetScript('OnEvent',function(...) guard(abilityEvent,...) end)
	end
	if CPAPI.IsEventValid('GLOBAL_MOUSE_DOWN') then abilityFrame:RegisterEvent('GLOBAL_MOUSE_DOWN') end
end
function CPAPI.JournalAbilityPress(side,chord)
	if abilityFocus then guard(observeAbility,'controllerDown',side,chord) end
end

function CPAPI.JournalRecording() return active~=nil and GetTime()<deadline end
-- Keep one recent input in memory. Resolve details only when WoW denies the action.
local lastChord,lastPress
local function deniedContext(subsystem)
	local cursor=diagnosticDB and diagnosticDB.Cursor
	local grid=cursor and cursor:GetCurrentNode()
	local hits=GetMouseFoci and GetMouseFoci()
	local pointer=hits and hits[1]
	local context={outcome='denied by client',cursorVisible=cursor and read(cursor.IsShown,cursor),
		pointerMode=read(IsGamePadCursorControlEnabled),route=cursor and scalar(cursor.pointerRoute)}
	if subsystem=='pvp queue' then
		local button=HonorFrame and HonorFrame.QueueButton
		context.mode=HonorFrame and scalar(HonorFrame.type)
		context.combat=read(InCombatLockdown)
		context.queueEnabled=button and read(button.IsEnabled,button)
	end
	if lastPress and GetTime()-lastPress<=1 then
		context.recentChord=lastChord
		context.effectiveBinding=read(GetBindingAction,lastChord,true)
		local widgets=diagnosticDB and diagnosticDB.Input and diagnosticDB.Input.Widgets
		local widget=widgets and widgets[lastChord]
		local winner=widget and widget.activeOverride
		if winner and cursor and winner.owner==cursor then
			context.focusBindingTarget=scalar(winner.target)
			context.focusBindingButton=scalar(winner.button)
			local attrs=winner.attributes
			if attrs then
				context.focusBindingAction=scalar(attrs[CPAPI.ActionTypeRelease])
				context.secureItemSlot=scalar(attrs.item)
			end
		end
	end
	local function describe(node)
		if not node or node:IsForbidden() then return end
		local data={name=read(node.GetName,node),kind=read(node.GetObjectType,node)}
		if subsystem=='inventory' and node.GetSlotAndBagID then
			local ok,slot,bag=pcall(node.GetSlotAndBagID,node)
			slot,bag=scalar(slot),scalar(bag)
			if ok and type(slot)=='number' and type(bag)=='number' then
				data.bag,data.slot=bag,slot
				data.item=read(C_Container and C_Container.GetContainerItemID,bag,slot)
				if data.item and C_Item then
					data.spell=read(C_Item.GetItemSpell,data.item)
					if C_Item.GetItemInfoInstant then
						data.class=scalar(select(6,C_Item.GetItemInfoInstant(data.item)))
					end
				end
			end
		end
		return data
	end
	context.grid,context.pointer=describe(grid),describe(pointer)
	local panels={}
	for _,name in ipairs({'MerchantFrame','BankFrame','GuildBankFrame','MailFrame','TradeFrame','AuctionHouseFrame','ItemSocketingFrame','TransmogFrame'}) do
		local panel=_G[name]
		if panel and read(panel.IsVisible,panel) then panels[#panels+1]=name end
	end
	context.panels=panels
	if subsystem=='transmog' then
		local popup=TransmogFrame and TransmogFrame.OutfitPopup
		local box=popup and popup.BorderBox
		if box then
			if CPAPI.GetOutfitKeyboardEditStage then context.controllerEdit=read(CPAPI.GetOutfitKeyboardEditStage,popup) end
			context.mode=scalar(popup.mode)
			context.dialogVisible=read(popup.IsVisible,popup)
			context.nameFocused=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()==box.IconSelectorEditBox
			context.okayEnabled=box.OkayButton and read(box.OkayButton.IsEnabled,box.OkayButton)
		end
	end
	return context
end
function CPAPI.ObserveOutfitRecovery(cursor)
	RunNextFrame(function()
		guard(function()
			local node=cursor:GetCurrentNode()
			local visible=read(cursor.IsShown,cursor)
			local focused=node and not node:IsForbidden() and read(node.IsVisible,node)
			note('transmog','post-denial cursor visible/focus visible',visible,focused)
		end)
	end)
end
function CPAPI.JournalDeniedContext(subsystem) return guard(deniedContext,subsystem) end
local heldFrame,heldTimer,heldRow
local function finishHeld()
	if heldTimer then heldTimer:Cancel();heldTimer=nil end
	if heldFrame then heldFrame:UnregisterAllEvents() end
	heldRow=nil
end
local function observeHeld(button,chord,up)
	if up then
		if heldRow and heldRow.button==button then heldRow.released=true end
		return
	end
	local command=read(GetBindingAction,chord,true)
	if not command or not CPAPI.NativeHeldSlots[command] then return end
	local slot=diagnosticDB.Actionbar.Binding[command]
	if not slot or not GetActionInfo then return end
	local kind,spell=GetActionInfo(slot)
	spell=scalar(spell)
	if scalar(kind)~='spell' or type(spell)~='number' then return end
	finishHeld()
	local rows=journal.heldCasts or {};journal.heldCasts=rows
	if #rows>=24 then table.remove(rows,1) end
	heldRow={session=session,version=version,time=time(),button=button,chord=chord,slot=slot,spell=spell,outcome='no matching cast observed'}
	rows[#rows+1]=heldRow
	if not heldFrame then
		heldFrame=CreateFrame('Frame')
		heldFrame:SetScript('OnEvent',function(_,event,unit,_,id)
			if heldRow and unit=='player' and scalar(id)==heldRow.spell then
				heldRow.outcome=event=='UNIT_SPELLCAST_SUCCEEDED' and 'matching player cast succeeded' or 'matching player cast failed'
			end
		end)
	end
	heldFrame:RegisterUnitEvent('UNIT_SPELLCAST_SUCCEEDED','player')
	heldFrame:RegisterUnitEvent('UNIT_SPELLCAST_FAILED','player')
	heldTimer=C_Timer.NewTimer(5,finishHeld)
end
function CPAPI.JournalInput(button,device,up)
	guard(function()
		local b=scalar(button)
		if not b or not b:match('^PAD[%u%d]+$') then return end
		local chord=read(CPAPI.CreateKeyChord,b) or b
		if not device and journal and (CPAPI.NativeHeldSlots or up and heldRow) then observeHeld(b,chord,up) end
		if not up and not device then lastChord,lastPress=chord,GetTime() end
		note('input',up and 'up' or 'down',chord,scalar(device))
		if active then note('bindings','effective',chord,read(GetBindingAction,chord,true)) end
	end)
end
-- Read only mapped buttons of the two assigned devices, only during the explicit short recording.
local priorButtons={}
local lastSecond
local function sampleDevice(device,role)
	if not device or not C_GamePad or not C_GamePad.GetDeviceMappedState then return end
	local state=C_GamePad.GetDeviceMappedState(device)
	if not state or not state.buttons then return end
	local prior=priorButtons[role]
	if not prior or prior.id~=device then prior={id=device};priorButtons[role]=prior end
	for i=1,math.min(40,#state.buttons) do
		local down=scalar(state.buttons[i])
		if down~=nil and down~=prior[i] then
			if down or prior[i]~=nil then
				local key=read(C_GamePad.ButtonIndexToBinding,i-1)
				if key then
					note(role,down and 'mapped pressed' or 'mapped released',key,device)
					if down then local chord=read(CPAPI.CreateKeyChord,key) or key;note(role,'binding',chord,read(GetBindingAction,chord,true)) end
				end
			end
			prior[i]=down
		end
	end
end
local function pulse()
	if not active then return end
	if GetTime()>=deadline then finish('complete');return end
	local second=math.ceil(deadline-GetTime())
	if second~=lastSecond then lastSecond=second;badge:SetText(second) end
	local d=CPAPI.FeedbackDevices or {}
	sampleDevice(d.first,'primary');sampleDevice(d.second,'secondary')
end
local function start()
	if not journal or active then return end
	if finishedTimer then finishedTimer:Cancel();finishedTimer=nil end
	local now=GetTime()
	for _,name in ipairs({'GLOBAL_MOUSE_DOWN','GLOBAL_MOUSE_UP'}) do if CPAPI.IsEventValid(name) then eventFrame:RegisterEvent(name) end end
	active={id=id(),session=session,version=version,build=build,started=time(),startTick=now,
		before=history(500),events={},findings={},initial=safeState(),reason='interrupted'}
	deadline=now+15
	local list=journal.reproductions
	if #list>=4 then table.remove(list,1) end
	list[#list+1]=active
	if not badge then badge=icon:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');badge:SetPoint('BOTTOM',icon,'TOP',0,1) end
	badge:SetText('15')
	wipe(priorButtons);lastSecond=15
	timer=C_Timer.NewTicker(.05,function() guard(pulse) end)
end
function CPAPI.StartJournalReproduction() guard(start) end
function CPAPI.JournalSpan(sub,source,start)
	guard(function()
		if not start then return end
		local ms=debugprofilestop()-start
		if active then note(sub,'elapsed ms',source,ms) end
		if ms>50 then report('performance','SLOW_OPERATION','Complete in 50 ms or less',ms,'suspected anomaly',source,'warning') end
	end)
end
function CPAPI.JournalFocus(expected,actual)
	guard(function()
		if active then note('navigation','selected',focusState(expected),focusState(actual)) end
		if expected and actual~=expected then report('navigation','FOCUS_MISMATCH','Requested eligible node owns cursor',focusState(actual),'suspected anomaly','Cursor.SetCurrentNode','warning') end
	end)
end
local function verifyRelease(widget,key)
	if widget.state then report('input','HELD_AFTER_CLEAR','Released input after disconnect cleanup',key,'confirmed failure','Input.OnControllerDisconnected','error') end
end
function CPAPI.JournalReleased(widget,key) guard(verifyRelease,widget,key) end
local function checkHUD(dim)
	if dim and (read(InCombatLockdown) or read(UnitExists,'target')) then
		report('hud','DIM_WHILE_ACTIVE','HUD idle flag cleared in combat or with a target',true,'confirmed failure','Manager.updateHUD','error')
	end
end
function CPAPI.JournalHUD(dim) guard(checkHUD,dim) end
local function partyOverlays(owner,expected,drawn)
	note('targeting','DisplayBindings',expected,drawn)
	if latest.loading or expected==0 or not read(IsInGroup) then return end
	local function inspect(f)
		if not f or f:IsForbidden() or not read(f.IsVisible,f) then return end
		local unit=scalar(f.unit) or read(f.GetAttribute,f,'unit')
		if not unit or not unit:match('^party[1-4]$') or not owner.Assignments[unit] then return end
		local overlay=owner.UnitFrames[unit] and owner.UnitFrames[unit][f]
		if not overlay or read(overlay.IsShown,overlay)==false then
			report('targeting','NO_TRACKED_OVERLAY','Visible assigned party frame has a targeting indicator',unit,
				'suspected anomaly','UnitHotkeys.DisplayBindings','warning')
		end
	end
	for i=1,5 do
		inspect(_G['CompactPartyFrameMember'..i])
		inspect(PartyFrame and PartyFrame['MemberFrame'..i] or _G['PartyMemberFrame'..i])
	end
end
function CPAPI.JournalParty(...) guard(partyOverlays,...) end
local stalledProfile, stalledAt, stalls
local function cameraResult(profile,goal,actual,timeout)
	note('camera',timeout and 'progress timeout' or 'motion ended',goal,actual)
	if not timeout then stalls=0;return end
	local now=GetTime()
	if profile~=stalledProfile or not stalledAt or now-stalledAt>30 then stalls=0 end
	stalledProfile,stalledAt,stalls=profile,now,stalls+1
	if stalls==3 then report('camera','REPEATED_ZOOM_STALL','Zoom progresses or settles after a new profile request',actual,
		'insufficient evidence','DynamicCamera.update','warning') end
end
function CPAPI.JournalCamera(...) guard(cameraResult,...) end
local events={
	TRANSMOG_OUTFITS_CHANGED='transmog',
	PLAYER_ENTERING_WORLD='world',PLAYER_LEAVING_WORLD='world',PLAYER_LOGOUT='world',
	LOADING_SCREEN_ENABLED='world',LOADING_SCREEN_DISABLED='world',PLAYER_REGEN_DISABLED='combat',PLAYER_REGEN_ENABLED='combat',UPDATE_BINDINGS='bindings',
	MODIFIER_STATE_CHANGED='input',GAME_PAD_CONNECTED='controller',GAME_PAD_DISCONNECTED='controller',
	GAME_PAD_POWER_CHANGED='feedback',GAME_PAD_ACTIVE_CHANGED='controller',UPDATE_OVERRIDE_ACTIONBAR='vehicle',
	UPDATE_VEHICLE_ACTIONBAR='vehicle',UPDATE_POSSESS_BAR='vehicle',ACTIONBAR_PAGE_CHANGED='actionbar',
	PET_BATTLE_OPENING_START='petbattle',PET_BATTLE_CLOSE='petbattle',GROUP_ROSTER_UPDATE='targeting',
	LOOT_OPENED='inventory',LOOT_CLOSED='inventory',MERCHANT_SHOW='automation',MERCHANT_CLOSED='automation',
	MAIL_SHOW='automation',MAIL_CLOSED='automation',PLAYER_MOUNT_DISPLAY_CHANGED='movement',
}
-- At flight transitions, retain the input and motion the client actually exposes.
-- One follow-up sample provides a comparison without tracking every stick event.
local flightTimer
local function flightSample(trigger)
	if not journal or not C_PlayerInfo or not C_PlayerInfo.GetGlidingInfo then return end
	local rows=journal.flightSamples or {};journal.flightSamples=rows
	local d=CPAPI.FeedbackDevices or {}
	local pad=C_GamePad
	local activeID=pad and read(pad.GetActiveDeviceID)
	local device=scalar(d.first) or activeID
	local row={version=version,build=build,session=session,time=time(),at=GetTime(),event=trigger,
		gliding=read(C_PlayerInfo.GetGlidingInfo),primary=device,active=activeID,partner=scalar(d.second),
		selected=read(GetCVar,'GamePadSingleActiveID'),pitchControl=read(GetCVar,'advFlyPitchControl'),
		turnWithCamera=read(GetCVar,'GamePadTurnWithCamera'),analog=read(GetCVar,'GamePadAnalogMovement'),
		combat=read(InCombatLockdown),pointer=read(IsGamePadCursorControlEnabled),route=scalar(d.ledStatus),
		cameraProfile=scalar(latest.profile),forward=read(GetBindingKey,'MOVEFORWARD'),back=read(GetBindingKey,'MOVEBACKWARD'),
		pitchUp=read(GetBindingKey,'PITCHUP'),pitchDown=read(GetBindingKey,'PITCHDOWN')}
	if UnitPosition then
		local ok,_,_,height=pcall(UnitPosition,'player')
		if ok then row.height=scalar(height) end
	end
	if device and pad and pad.GetDeviceMappedState and pad.StickIndexToConfigName then
		local mapped=pad.GetDeviceMappedState(device)
		for i,stick in ipairs(mapped and mapped.sticks or {}) do
			local name=pad.StickIndexToConfigName(i-1)
			if name=='Movement' or name=='Camera' then row[name..'X']=scalar(stick.x);row[name..'Y']=scalar(stick.y) end
		end
	end
	if #rows>=24 then table.remove(rows,1) end
	rows[#rows+1]=row
end
if CPAPI.IsRetailVersion then events.PLAYER_IS_GLIDING_CHANGED='movement' end
-- Preserve a small sample when a dead unit becomes the hard target.
-- This is context only: selecting a corpse for loot or resurrection is valid.
local function deadTargetSample()
	if read(UnitIsDeadOrGhost,'target')~=true then return end
	local rows=journal.deadTargets or {};journal.deadTargets=rows
	if #rows>=8 then table.remove(rows,1) end
	rows[#rows+1]={version=version,session=session,time=time(),combat=read(InCombatLockdown),
		hostile=read(UnitCanAttack,'player','target'),friendly=read(UnitIsFriend,'player','target'),
		softEnemy=read(UnitIsUnit,'target','softenemy'),interact=read(UnitIsUnit,'target','softinteract'),
		history=history(8)}
end
events.PLAYER_TARGET_CHANGED='targeting'
local rates={}
local function event(_,name,a,b)
	if name=='GLOBAL_MOUSE_DOWN' or name=='GLOBAL_MOUSE_UP' then if active then note('mouse',name,a) end;return end
	local now=GetTime()
	if flightTimer and (name=='PLAYER_LEAVING_WORLD' or name=='PLAYER_LOGOUT' or name=='PLAYER_IS_GLIDING_CHANGED') then
		flightTimer:Cancel();flightTimer=nil
	end
	if name=='PLAYER_IS_GLIDING_CHANGED' or (CPAPI.IsRetailVersion and (name=='PLAYER_REGEN_DISABLED' or name=='PLAYER_REGEN_ENABLED' or name=='UPDATE_BINDINGS') and C_PlayerInfo and read(C_PlayerInfo.GetGlidingInfo)) then
		flightSample(name)
		if not flightTimer and C_PlayerInfo and read(C_PlayerInfo.GetGlidingInfo) then
			flightTimer=C_Timer.NewTimer(1,function() flightTimer=nil;guard(flightSample,'follow-up') end)
		end
	end
	if name=='TRANSMOG_OUTFITS_CHANGED' then
		local id=scalar(a)
		if type(id)=='number' and id>0 then
			journal.lastOutfitAdded={id=id,time=time(),session=session,version=version}
			note('transmog','new outfit observed',id)
		end
		return
	end
	if name=='PLAYER_TARGET_CHANGED' then deadTargetSample() end
	local bucket=rates[name]
	if not bucket then bucket={start=now,count=0};rates[name]=bucket end
	if now-bucket.start>=1 then bucket.start,bucket.count=now,0 end
	bucket.count=bucket.count+1
	if bucket.count==120 then report('performance','EVENT_BURST','Fewer than 120 observed notifications per second',bucket.count,'suspected anomaly',name,'warning') end
	if name=='LOADING_SCREEN_ENABLED' or name=='LOADING_SCREEN_DISABLED' then latest.loading=name=='LOADING_SCREEN_ENABLED' end
	if name=='MODIFIER_STATE_CHANGED' then note('input',name,a,b)
	elseif name:find('GAME_PAD',1,true) then note(events[name],name,type(a)=='number' and a)
	else note(events[name],name) end
	if name=='PLAYER_LOGOUT' then finish('logout') end
end
function CPAPI.InitJournalDiagnostics(store,s,v,b,button)
	journal=store;session=s;version=v;build=b;icon=button
	store.schema=3;store.serial=tonumber(store.serial) or 0
	for _,key in ipairs({'records','reproductions'}) do if type(store[key])~='table' then store[key]={} end end
	for name in pairs(events) do if CPAPI.IsEventValid(name) then eventFrame:RegisterEvent(name) end end
	local health=CPAPI.JournalHealth
	if health then guard(health.Init,store,s,v,b,eventFrame,report,note) end
	eventFrame:SetScript('OnEvent',function(f,name,a,b)
		if events[name] or name=='GLOBAL_MOUSE_DOWN' or name=='GLOBAL_MOUSE_UP' then guard(event,f,name,a,b) end
		if health and (health.Watches(name) or name=='PLAYER_LOGOUT' or name=='PLAYER_LEAVING_WORLD' or name=='LOADING_SCREEN_ENABLED') then health.Event(name,a) end
	end)
end
function CPAPI.WipeJournalDiagnostics()
	guard(function()
		if CPAPI.JournalHealth then CPAPI.JournalHealth.Reset() end
		if flightTimer then flightTimer:Cancel();flightTimer=nil end
		finishHeld();journal.heldCasts=nil;journal.lastRestore=nil;journal.lastOutfitAdded=nil;lastChord,lastPress=nil,nil;finishAbility();journal.abilityClicks=nil;journal.assignmentHistory=nil;journal.deadTargets=nil;journal.flightSamples=nil;journal.lastCaptureFailure=nil;journal.lastObserverFailure=nil;finish('wiped');journal.ledDelivery=nil;journal.criticalRotation=nil;journal.rotatedCritical=nil;journal.droppedOther=nil;journal.observerErrors=nil;wipe(journal.records);wipe(journal.reproductions);wipe(pending);wipe(ring);used=0;head=0
	end)
end
