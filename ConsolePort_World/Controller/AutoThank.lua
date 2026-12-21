-- Only a newly delivered, directly attributable player buff can initiate a thank.
-- No message text, target changes, scans or saved player history.
local env,db=CPAPI.GetEnv(...)
if not (CPAPI.IsRetailVersion or CPAPI.IsCamelotVersion) then return end
local plan=env.EmotePlan
local emote=C_ChatInfo and C_ChatInfo.PerformEmote
local aura=C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
if not (emote and aura and UnitGUID and UnitIsPlayer and UnitIsFriend and UnitCanAssist
 and UnitName and IsPlayerInWorld and IsInGroup and IsInRaid and C_Timer and C_Timer.NewTimer) then
 if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,'thankWatch','unverified',nil,false,'missing native capability') end
 return
end

-- Positive list of direct, externally cast class blessings. Never infer eligibility
-- from duration, icon, friendly disposition or an arbitrary helpful aura.
local eligible,blessings={},{}
local function allow(...)
 for i=1,select('#',...) do eligible[select(i,...)]=true end
end
if CPAPI.IsRetailVersion then
 allow(21562,1459,1126,6673) -- Fortitude, Intellect, Mark, Battle Shout
else
 allow(1243,1244,1245,2791,10937,10938,21562,21564) -- Fortitude
 allow(1459,1460,1461,10156,10157,23028) -- Intellect
 allow(1126,5232,6756,5234,8907,9884,9885,21849,21850) -- Mark / Gift
 allow(14752,14818,14819,27841,27681,976,10957,10958,27683) -- Spirit / shadow protection
 allow(467,782,1075,8914,9756,9910,604,8450,8451,10173,10174) -- Thorns / Amplify
 allow(1008,8455,10169,10170,10171,546,131) -- Dampen Magic, Water Walking, Water Breathing
 local original=allow
 allow=function(...)
  original(...)
  for i=1,select('#',...) do blessings[select(i,...)]=true end
 end
 allow(19740,19834,19835,19836,19837,19838,25291,25782,25916) -- Might
 allow(19742,19850,19852,19853,19854,25290,25894,25918) -- Wisdom
 allow(20217,25898,1038,25895,19977,19978,19979,25890,20911,20912,20913,20914,25899)
end
local function note(...)
 if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,...) end
end
local function read(value)
 if issecretvalue and issecretvalue(value) then return nil end
 return value
end
local function visible(t)
 return type(read(t))=='table' and not (issecrettable and issecrettable(t))
end
local function grouped()
 return read(IsInGroup())~=false or read(IsInRaid())~=false
  or LE_PARTY_CATEGORY_HOME and read(IsInGroup(LE_PARTY_CATEGORY_HOME))~=false
end

local frame=CreateFrame('Frame')
local enabled,ready,timer,used=false,false,nil,0
local recent,denials,pending={},{},{}
-- Compare only public sender/recipient metadata in a short window. There
-- is no emote token or operation ID on the event. Never infer delivery.
local echo,echoTimer
local function releaseEcho()
 if echoTimer then echoTimer:Cancel();echoTimer=nil end
 if echo then echo=nil;frame:UnregisterEvent('CHAT_MSG_TEXT_EMOTE') end
end
local function observeEcho(_,_,_,_,other,_,_,_,_,_,_,sender)
 if not echo or read(sender)~=echo.me then return end
 other=read(other)
 local detail='recipient absent or generic'
 if not other then detail='recipient unavailable'
 elseif other~='' then
  detail=(other==echo.name or other==echo.full) and 'matching recipient metadata' or 'different recipient metadata'
 end
 note('thankEcho','unverified',echo.spell,nil,detail)
 releaseEcho()
end
local function expectEcho(spell,me,name,realm)
 releaseEcho()
 if CPAPI.IsEventValid and not CPAPI.IsEventValid('CHAT_MSG_TEXT_EMOTE') then return end
 local ok,result=pcall(frame.RegisterEvent,frame,'CHAT_MSG_TEXT_EMOTE')
 if not ok or result==false then return end
 echo={me=me,spell=spell,name=name,full=realm and realm~='' and name..'-'..realm or name}
 echoTimer=C_Timer.NewTimer(2,releaseEcho)
end
local function expire()
 timer=nil
 local now,delay=GetTime(),300
 for id,untilTime in pairs(recent) do
  if untilTime<=now then recent[id]=nil;used=used-1
  else delay=math.min(delay,untilTime-now) end
 end
 for guid,d in pairs(denials) do
  if d.expires<=now then denials[guid]=nil
  else delay=math.min(delay,d.expires-now) end
 end
 if used>0 or next(denials) then timer=C_Timer.NewTimer(delay,expire) end
 note('thankCleanup','observed',used,timer~=nil,'expiry')
end
local function skip(reason,spell)
 note('thankEligibility','suppressed',spell,nil,reason)
end
local function busy(fn)
 if not fn then return false end
 local cast=fn('player')
 return issecretvalue and issecretvalue(cast) or cast~=nil
end

-- Only a newly added instance can open a brief source-resolution window.
-- A full update or an arbitrary refresh of an old buff can never open one.
local caster=C_UnitAuras.GetAuraCasterGUID
local wake
local sourceEvents={'PLAYER_TARGET_CHANGED','UPDATE_MOUSEOVER_UNIT','PLAYER_FOCUS_CHANGED','NAME_PLATE_UNIT_ADDED'}
local function releaseSources()
 if not wake then return end
 wake:Cancel();wake=nil
 for _,event in ipairs(sourceEvents) do frame:UnregisterEvent(event) end
end
local apply,checkSources
local function listen()
 if wake or not plan then return end
 for _,event in ipairs(sourceEvents) do
  if not CPAPI.IsEventValid or CPAPI.IsEventValid(event) then frame:RegisterEvent(event) end
 end
 -- Only resolve a newly added aura. A dispatched request never re-enters.
 wake=C_Timer.NewTimer(.2,function() checkSources(true) end)
end
local function unresolved(id,spell,reason,fromUpdate,identity)
 if not fromUpdate then
  local n,now=0,GetTime()
  for k,v in pairs(pending) do
   if now>=v.untilTime then pending[k]=nil else n=n+1 end
  end
  if n<8 then
   pending[id]={spell=spell,untilTime=now+2,guid=identity}
   listen()
  else reason='pending caster capacity' end
 elseif pending[id] then
  pending[id].retain=true
  pending[id].guid=pending[id].guid or identity
 end
 note('thankIdentity','unverified',spell,nil,reason)
end
local filterAt,filtered=0,0
apply=function(a,fromUpdate,priorGUID)
 if not visible(a) then return end
 local id,spell=read(a.auraInstanceID),read(a.spellId)
 if type(id)~='number' or read(a.isPassive) or read(a.isHarmful) then return end
 if spell and not eligible[spell] then
  if read(a.isHelpful) and read(a.sourceUnit) and read(a.sourceUnit)~='player' then
   filtered=math.min(filtered+1,65535)
   if GetTime()>=filterAt then
    note('thankFilter','suppressed',spell,filtered,'outside direct class buffs')
    filterAt=GetTime()+10
   end
  end
  return
 end
 if issecretvalue and issecretvalue(a.spellId) then
  if GetTime()>=filterAt then note('thankFilter','restricted',nil,nil,'private spell');filterAt=GetTime()+10 end
  return
 end
 local current=aura('player',id)
 if not visible(current) or read(current.auraInstanceID)~=id then
  if eligible[spell] then unresolved(id,spell,'new aura not yet readable',fromUpdate) end
  return
 end
 local actual=read(current.spellId)
 if spell and actual~=spell then return skip('aura changed',spell) end
 if not eligible[actual] then return end
 spell=actual
 if read(current.isHelpful)~=true or read(current.isPassive) or read(current.isHarmful)
  or read(a.isHelpful)==false then return skip('not beneficial',spell) end
 note('thankEligibility','observed',spell,true,fromUpdate and 'new instance resolved' or 'new direct class buff')
 local u,first=read(current.sourceUnit),read(a.sourceUnit)
 local source,via
 if caster then
  local ok,value=pcall(caster,'player',id)
  if ok and issecretvalue and issecretvalue(value) then return skip('restricted aura identity',spell) end
  if ok and type(value)=='string' and value~='' then source=value end
 end
 if priorGUID and source and priorGUID~=source then return skip('caster changed while resolving',spell) end
 source=source or priorGUID
 if source and (source==read(UnitGUID('player')) or not source:match('^Player%-')) then return skip('not another player',spell) end
 if type(u)~='string' or u=='' or not read(UnitGUID(u)) then
  u=source and plan and plan.unit and plan.unit(source)
  if not u and source and first and first~='' and read(UnitGUID(first))==source then u=first end
  if not u then return unresolved(id,spell,source and 'caster GUID without a matching unit' or 'no native caster token',fromUpdate,source) end
  via=true
 end
 if u=='player' then return skip('self',spell) end
 local guid,me=read(UnitGUID(u)),read(UnitGUID('player'))
 if type(guid)~='string' or not me then return unresolved(id,spell,'caster identity unavailable',fromUpdate,source) end
 if source and source~=guid then return skip('caster GUID disagrees with unit',spell) end
 if first and first~='' and first~=u and read(UnitGUID(first))~=guid then return skip('source changed',spell) end
 if not guid:match('^Player%-') or guid==me or read(UnitIsPlayer(u))~=true
  or read(UnitIsFriend('player',u))~=true or read(UnitCanAssist('player',u))~=true then return skip('not another friendly player',spell) end
 note('thankIdentity','observed',spell,true,via and 'caster GUID resolved to friendly unit' or 'friendly player verified')
 if grouped() then return skip('group',spell) end
 local now=GetTime()
 local denied=denials[guid]
 if denied and ((denied.id==id and now<denied.expires) or now<denied.throttle) then
  return skip('duplicate denied request',spell)
 end
 if recent[guid] and recent[guid]>now then return skip('per-player cooldown',spell) end
 if (used>=64 and not recent[guid]) or InCombatLockdown() or busy(UnitCastingInfo) or busy(UnitChannelInfo)
  or UnitIsDeadOrGhost and read(UnitIsDeadOrGhost('player'))~=false then
  return skip('busy or full',spell)
 end
 local name,realm=UnitName(u)
 if type(read(name))~='string' or name=='' or name==UNKNOWNOBJECT or name==UNKNOWN
  or issecretvalue and issecretvalue(realm) then return unresolved(id,spell,'caster name unavailable',fromUpdate,guid) end
 -- DoEmote forwards its player unit argument directly to PerformEmote.
 -- Keep the live aura unit. A synthesized Name-Realm string need not
 -- resolve to that player. Never retry with an omitted target.
 if not u:match('^[a-zA-Z]+%d*[a-zA-Z]*$') then return skip('invalid unit token',spell) end
 note('thankRecipient','observed',spell,true,u=='target' and 'target token' or u=='focus' and 'focus token'
  or u:match('^nameplate%d+$') and 'nameplate token' or 'native caster token')
 if not enabled or not ready or read(UnitGUID(u))~=guid or grouped() then return skip('changed before request',spell) end
 -- Re-entrant dispatch protection. A normal return has no receipt. Explicit
 -- denial blocks duplicates of that instance, not a new buff for five minutes.
 if not recent[guid] then used=used+1 end
 recent[guid],denials[guid]=now+300,nil
 if not timer then timer=C_Timer.NewTimer(300,expire) end
 if not plan then note('thankEmote','attempt',spell,used,'directed THANK') end
 releaseEcho()
 local ok,restricted
 if plan then
  local paladin=blessings[spell] and select(2,UnitClass(u))=='PALADIN'
  local handled
  handled,ok,restricted=pcall(plan.buff,u,guid,paladin)
  if not handled then ok=false;restricted=true end
  if handled and ok==nil then
   recent[guid]=nil;used=used-1
   return skip('shared safety or cooldown',spell)
  end
 else ok,restricted=pcall(emote,'THANK',u,true) end
 -- Both native ChatFrameEditBox branches treat true as restricted.
 if not ok or read(restricted)==true then
  recent[guid]=nil;used=used-1
  local count,oldest=0
  for key,d in pairs(denials) do
   count=count+1
   if not oldest or d.expires<denials[oldest].expires then oldest=key end
  end
  if count>=8 then denials[oldest]=nil end
  denials[guid]={id=id,throttle=now+2,expires=now+300}
  note('thankEmote',ok and 'restricted' or 'failed',spell,ok,ok and 'client restriction' or 'native call error')
 else
  note('thankEmote','unverified',spell,nil,'no recipient receipt')
  expectEcho(spell,me,name,realm)
 end
end
local function resolve(id,entry)
 if not ready or GetTime()>=entry.untilTime then
  pending[id]=nil
  note('thankIdentity','unverified',entry.spell,nil,'identity window expired')
  return
 end
 entry.retain=nil
 local ok=pcall(apply,{auraInstanceID=id,spellId=entry.spell},true,entry.guid)
 if not ok or not entry.retain then pending[id]=nil end
 if not ok then note('thankSource','failed',nil,nil,'delayed aura read failed') end
end
checkSources=function(sweep)
 local now,delay=GetTime(),2
 for id,entry in pairs(pending) do
  resolve(id,entry)
  if pending[id] then delay=math.min(delay,entry.untilTime-now) end
 end
 if not next(pending) then releaseSources()
 elseif sweep then wake=C_Timer.NewTimer(math.max(.05,delay),function() checkSources(true) end) end
end
local lastEvidence,seen=0,0
local function update(data)
 if not visible(data) or issecretvalue and issecretvalue(data.isFullUpdate) or data.isFullUpdate then
  releaseSources();wipe(pending)
  note('thankInput','unverified',nil,nil,'restricted or full snapshot ignored')
  return
 end
 if next(pending) then
  if visible(data.removedAuraInstanceIDs) then
   for _,id in ipairs(data.removedAuraInstanceIDs) do if read(id) then pending[id]=nil end end
  end
  if visible(data.updatedAuraInstanceIDs) then
   for _,id in ipairs(data.updatedAuraInstanceIDs) do
    local entry=pending[read(id)]
     if entry then resolve(id,entry) end
   end
  end
 end
 if not visible(data.addedAuras) then return end
 seen=math.min(65535,seen+1)
 local now=GetTime()
 if seen==1 or now-lastEvidence>=10 then
  note('thankInput','observed',seen,#data.addedAuras,'player aura additions')
  lastEvidence=now
 end
 for _,added in ipairs(data.addedAuras) do
  if visible(added) then
   local id=read(added.auraInstanceID)
   if id then pending[id]=nil end
   local ok=pcall(apply,added)
   if not ok then note('thankSource','failed',nil,nil,'new aura read failed') end
  end
 end
end
local function arm()
 local wanted=enabled and IsPlayerInWorld() and not grouped()
 if wanted==ready then return end
 releaseSources();wipe(pending)
 ready=wanted
 if ready then frame:RegisterUnitEvent('UNIT_AURA','player') else frame:UnregisterEvent('UNIT_AURA') end
 local registered=ready
 if frame.IsEventRegistered then registered=frame:IsEventRegistered('UNIT_AURA') end
 note('thankWatch',not not registered==not not ready and 'observed' or 'mismatch',ready,registered,
  ready and 'solo' or not enabled and 'disabled' or grouped() and 'group' or 'outside world')
end
frame:SetScript('OnEvent',function(_,event,unit,data,...)
 if event=='CHAT_MSG_TEXT_EMOTE' then
  pcall(observeEcho,unit,data,...)
 elseif event=='UNIT_AURA' then
  if ready and unit=='player' then
   local ok=pcall(update,data)
   if wake and not next(pending) then releaseSources() end
   if not ok then note('thankSource','failed',nil,nil,'aura restriction or lookup failure') end
  end
 elseif event=='PLAYER_LEAVING_WORLD' then
  releaseEcho();ready=false;releaseSources();wipe(pending);frame:UnregisterEvent('UNIT_AURA')
 elseif event=='PLAYER_LOGOUT' then
  releaseEcho()
  if timer then timer:Cancel();timer=nil end
  wipe(recent);releaseSources();wipe(pending);wipe(denials);used=0;ready=false
  note('thankCleanup','observed',0,next(recent)==nil,'logout')
 elseif event=='PLAYER_ENTERING_WORLD' or event=='GROUP_ROSTER_UPDATE' then arm()
 elseif wake then checkSources(false) end
end)
local function configure()
 local wanted=plan and not not (plan.enabled[1] or plan.enabled[130]) or not plan and db('autoThank')==true
 note('thankConfig','observed',true,wanted,wanted and 'enabled' or 'opt-in disabled')
 if enabled==wanted then arm();return end
 enabled=wanted
 if not enabled then releaseEcho() end
 for _,event in ipairs({'GROUP_ROSTER_UPDATE','PLAYER_ENTERING_WORLD','PLAYER_LEAVING_WORLD','PLAYER_LOGOUT'}) do
  if enabled then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
 end
 arm()
end
if plan then plan.refresh=configure else
 db:RegisterCallback('OnDataLoaded',configure)
 db:RegisterCallback('Settings/autoThank',configure)
end
configure()
