-- One indexed event adapter and one short arbitration window. No scans on update.
local env,db=CPAPI.GetEnv(...)
local plan=env.EmotePlan
if not plan then return end
local book,class,forms=plan.entries,plan.class,plan.forms
local F=CreateFrame('Frame')
local enabled,handlers,counts,last,people,families={},{},{},{},{},{}
local live,state=false,{}
local spontaneous,schedule,temperature
local ambient,controls=plan.extras,plan.controls
local pending,alarm,idleTimer,cleanup,nextAt,players=nil,nil,nil,nil,0,0
local function read(x)
 if issecretvalue and issecretvalue(x) then return nil end
 return x
end
local function note(...)
 if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,...) end
end
local function record(k,id,detail)
 local n=math.min(65535,(counts[k] or 0)+1)
 counts[k]=n
 if type(id)=='number' and (id>=900 or id==190) and k~='Trigger' and k~='Fixed' and k~='Primary' and k~='Alternative' then
  note('reactGate','suppressed',id,n,k..' '..(detail or ''))
 end
 if n==1 or n%64==0 then note('reactSummary','observed',id,n,k..' '..(detail or '')) end
end
local function option(k,default,min,max)
 if controls.bounds['emote'..k] then return controls.value('emote'..k) end
 local n=tonumber(db('emote'..k)) or default
 return math.max(min,math.min(max,n))
end
local function cancel()
 if alarm then alarm:Cancel();alarm=nil end
 pending=nil
end
local function expire()
 cleanup=nil
 local now,delay=GetTime(),600
 for guid,t in pairs(people) do
  if t<=now then people[guid]=nil;players=players-1 else delay=math.min(delay,t-now) end
 end
 for k,t in pairs(families) do
  if t<=now then families[k]=nil else delay=math.min(delay,t-now) end
 end
 if live and (players>0 or next(families)) then cleanup=C_Timer.NewTimer(delay,expire) end
 record('Expiry',players,'cooldown sweep')
end
local function valid(u,id)
 if not (u and type(id)=='string' and id:match('^Player%-') and read(UnitGUID(u))==id and read(UnitIsPlayer(u))==true) then return false end
 local me=read(UnitGUID('player'))
 return me and id~=me and read(UnitIsFriend('player',u))==true
end
local function byID(id)
 if not id then return end
 local u=UnitTokenFromGUID and read(UnitTokenFromGUID(id))
 if valid(u,id) then return u end
 for _,key in ipairs({'target','focus','mouseover','npc','targettarget'}) do
  if valid(key,id) then return key end
 end
end
plan.unit=byID
local function named(u,name)
 if not (u and name and name~='') then return end
 local who,realm=UnitName(u)
 who,realm=read(who),read(realm)
 if who and (name==who or realm and name==who..'-'..realm) then return who end
end
local function busy(fn)
 if not fn then return false end
 local v=fn('player')
 return issecretvalue and issecretvalue(v) or v~=nil
end
local function stationary()
 return read(GetUnitSpeed('player'))==0 and not IsMounted() and not IsSwimming() and not IsFalling()
  and not IsFlying() and not UnitOnTaxi('player') and not (UnitInVehicle and UnitInVehicle('player'))
  and not (UnitIsPossessed and UnitIsPossessed('player')) and not (HasVehicleActionBar and HasVehicleActionBar())
  and not (HasOverrideActionBar and HasOverrideActionBar()) and (not HasFullControl or HasFullControl())
end
-- Exact localized subzones take precedence over a small, reviewed map index.
-- A map transition only invalidates one lookup. No movement or zone polling.
local function currentMap()
 return C_Map and C_Map.GetBestMapForUnit and read(C_Map.GetBestMapForUnit('player'))
end
local locations=CPAPI.IsRetailVersion and {
 [37]=1,[63]=1,[27]=2,[83]=2,[71]=3,[78]=4,[51]=5,[49]=6,[52]=8,[7]=8,[47]=9,[32]=10,[36]=10,[23]=12,[77]=12,
 [84]=13,[85]=13,[87]=13,[88]=13,[89]=13,[90]=13,
} or {
 [1429]=1,[1440]=1,[1426]=2,[1452]=2,[1446]=3,[1449]=4,[1435]=5,[1433]=6,[1436]=8,[1412]=8,[1431]=9,[1427]=10,[1428]=10,[1423]=12,[1448]=12,
 [1453]=13,[1454]=13,[1455]=13,[1456]=13,[1457]=13,[1458]=13,
}
local function region(map)
 if not map then return end
 if state.geography==map then return state.root,locations[state.root] end
 local root=map
 for i=1,3 do
  if locations[root] or not (C_Map and C_Map.GetMapInfo) then break end
  local info=read(C_Map.GetMapInfo(root))
  local parent=info and read(info.parentMapID)
  if not parent or parent==0 or parent==root then break end
  root=parent
 end
 if locations[root] then state.geography,state.root=map,root end
 return root,locations[root]
end
local function area(text,n)
 return text and text~='' and C_Map and C_Map.GetAreaInfo and text==read(C_Map.GetAreaInfo(n))
end
local function inn(place)
 if not IsResting or read(IsResting())~=true then return end
 if area(place,2101) then return 2101 elseif area(place,2104) then return 2104 elseif area(place,2119) then return 2119 end
 if CPAPI.IsRetailVersion then
  if area(place,5637) then return 5637 elseif area(place,4380) then return 4380 end
 elseif CPAPI.IsCamelotVersion and area(place,16632) then return 16632 end
end
local function locality(place,root,inside,outside)
 local retail=CPAPI.IsRetailVersion
 if inside then
  if inn(place) then return 14 end
  if area(place,1223) or area(place,3382) or area(place,2268) or retail and (area(place,4761) or area(place,5111)) then return 15 end
  if retail and area(place,4485) then return 16 end
  if (root==37 or root==1429) and (area(place,57) or area(place,54)) or (root==52 or root==1436) and area(place,111) then return 11 end
 end
 if (root==47 or root==1431) and (area(place,121) or area(place,492)) then return 17 end
 if retail and root==87 and area(place,5342) then return 19 end
 if not outside or inside then return end
 if root==52 or root==1436 then
  if area(place,2) then return 7 end
  if area(place,107) or area(place,109) then return 20 end
  if area(place,108) then return 18 end
 end
 if (root==37 or root==1429) and area(place,120) then return 18 end
 if retail and root==120 and area(place,4476) then return 21 end
 if (root==36 or root==1428) and area(place,250) or area(place,153) then return 22 end
 if retail and area(place,4412) or not retail and area(place,16615) then return 38 end
end
local function weather()
 local types=Enum and Enum.WeatherType
 if not (types and C_Weather and C_Weather.GetCurrentWeather) then return end
 local info=read(C_Weather.GetCurrentWeather())
 local kind=info and read(info.type)
 if kind~=nil and kind==types.Clear then return 0 end
 if not kind or (read(info.intensity) or 0)<=0 then return end
 if kind==types.Rain then return 27 elseif kind==types.Snow then return 28 elseif kind==types.Sandstorm then return 41 end
end
local function travel()
 local speed=read(GetUnitSpeed('player'))
 return state.walk and speed and speed>0 and db('emoteTravel') and not IsFlying() and not IsFalling()
  and not IsSwimming() and not UnitOnTaxi('player') and not (UnitInVehicle and UnitInVehicle('player'))
  and not (UnitIsPossessed and UnitIsPossessed('player')) and not (HasVehicleActionBar and HasVehicleActionBar())
  and not (HasOverrideActionBar and HasOverrideActionBar()) and (not HasFullControl or HasFullControl())
end
local function environmental()
 return db('emoteSurroundings') and db('emoteEnv') and db('emoteSpontaneous')
end
local function allowed(n)
 local x=plan.sites[n]
 if not x or not db(x.key) or x.related and not enabled[x.related] then return false end
 return db(n<=12 and 'emoteNature' or n<=22 and 'emoteSettlement' or (n==23 or n==26) and 'emoteTime'
  or (n==27 or n==28 or n==41) and 'emoteWeather' or 'emoteActivity')
end
local function eligibleSign(x)
 return db(x.positive and 'emotePositive' or 'emoteNegative')
end
local function ridingTaxi()
 return not not (db('emoteTaxi') and db('emoteSpontaneous') and UnitOnTaxi and read(UnitOnTaxi('player'))==true)
end
local function settled()
 return state.input and not state.walk and GetTime()-state.input>=option('Idle',60,20,600)
end
local function canUse(token,mode)
 -- With no movement baseline or a possible existing posture, allow only
 -- reviewed zero-animation text. Never stand up to deliver an expression.
 if mode=='still' then
  if not state.moved or state.manual then
   return plan.transport[token] or token=='HICCUP' or token=='BURP' or token=='TAP'
  end
  if state.intox and state.intox>0 and (token=='SIT' or token=='SLEEP' or token=='KNEEL' or token=='DANCE' or token=='READ') then return false end
 end
 if mode=='ground' then return plan.transport[token] or (not state.manual and token=='SING') end
 if mode=='taxi' then return plan.transport[token] end
 return mode=='still'
end
local function actualMode()
 if ridingTaxi() then return 'taxi' end
 if stationary() then return 'still' end
 if travel() then return 'ground' end
end
-- Optional character modifiers only supply a bounded preference to existing
-- eligible choices. They own neither a frame nor a timer nor a native action.
local function words(s)
 local r={}
 for t in s:gmatch('%u+') do r[t]=true end
 return r
end
local identity={}
local function observe(method,...)
 if not live then return end
 local ok,result=pcall(identity[method],...)
 if ok then return result end
 if not state.identityFault then
  state.identityFault=true
  local line=type(read(result))=='string' and result:match('ImmersiveEmotes%.lua:(%d+)')
  note('reactIdentityFault','failed',method,line or '-','modifier observation')
 end
end
local function phase()
 local h=GetGameTime and read(GetGameTime())
 if type(h)=='number' and h>=0 and h<24 then
  return (h>=23 or h<5) and 26 or h<8 and 23 or h<18 and 42 or 43
 end
end
local function landscape(taxi,details)
 local map=currentMap()
 local root,kind=region(map)
 local inside=IsIndoors and read(IsIndoors())==true
 local outside=not inside and IsOutdoors and read(IsOutdoors())==true
 local place=read(GetSubZoneText())
 local special=not taxi and locality(place,root,inside,outside)
 local territory=outside and not taxi and GetZonePVPInfo and read(GetZonePVPInfo())
 return {map=map,root=root,kind=kind,inside=inside,outside=outside,special=special,place=place,
  territory=territory,phase=details~=false and outside and db('emoteTime') and phase(),
  weather=details~=false and outside and db('emoteWeather') and weather()}
end
do
local floor,min,max=math.floor,math.min,math.max
local function number(n)
 n=read(n)
 return type(n)=='number' and n>0 and n<100000000 and n==floor(n) and n
end
local function count(t)
 local n=0
 for _ in pairs(t) do n=n+1 end
 return n
end
local function owner()
 local r=state.traits
 return r and r.scope==plan.character() and r
end
local function flag(k)return controls.registry(k)==true end
local function moment()
 local t=GetServerTime()
 return type(t)=='number' and t>0 and floor(t) or nil
end
local function label(r)
 local n=r and r.v or 0
 return n>=8 and 'frequent' or n>=5 and 'familiar' or n>=3 and 'occasional' or n>=2 and 'unfamiliar' or n==1 and 'first recorded' or 'unrecorded'
end
local function decay(r,now)
 if r.a~=0 and now>r.d then
  local steps=floor((now-r.d)/604800)
  if steps>0 then
   local prior=r.a
   r.a=prior>0 and max(0,prior-steps) or min(0,prior+steps)
   r.d=r.d+steps*604800
   note('reactDecay','observed',prior,r.a,'weekly decay')
  end
 end
end
local function entry(s,key,now,create)
 if not key then return end
 local m=s.scope.memory
 if not m then
  if not create then return end
  m={items={}};s.scope.memory=m;s.size=0
 end
 local r=m.items[key]
 if r then decay(r,now);return r end
 if not create then return end
 if s.size>=96 then
  local oldest,low
  for k,o in pairs(m.items) do
   decay(o,now)
   local score=o.t+86400*(min(o.v,8)+math.abs(o.a)*3)
   if not low or score<low then oldest,low=k,score end
  end
  m.items[oldest]=nil;s.size=s.size-1
  note('reactMemoryLimit','observed',96,s.size,'evicted lowest retention score')
 end
 r={v=0,f=now,t=now,d=now,a=0}
 m.items[key]=r;s.size=s.size+1
 return r
end
local function geokey(env,instance)
 if instance and instance~='none' then
  local id=GetInstanceInfo and number(select(8,GetInstanceInfo()))
  if id and (instance=='party' or instance=='raid' or instance=='pvp' or instance=='arena') then return 'i'..id end
  return
 end
 if not env then return end
 if env.special==14 then
  local id=inn(env.place)
  if number(id) then return 't'..id end
 end
 if env.kind then return 'z'..env.root end
 if number(env.map) and C_Map.GetMapInfo and Enum and Enum.UIMapType and Enum.UIMapType.Zone then
  local info=read(C_Map.GetMapInfo(env.map))
  if info and read(info.mapType)==Enum.UIMapType.Zone then return 'z'..env.map end
 end
end
local function homeland(root)
 if not UnitRace then return end
 local race=read(select(2,UnitRace('player')))
 return race=='Human' and (root==37 or root==1429 or root==84 or root==1453)
  or (race=='Dwarf' or race=='Gnome') and (root==27 or root==1426 or root==87 or root==1455)
  or race=='Tauren' and (root==7 or root==1412 or root==88 or root==1456)
  or race=='Orc' and (root==85 or root==1454)
  or race=='Scourge' and (root==90 or root==1458)
end
local function visit(s,key,now,t)
 local m=s.scope.memory
 if s.key~=key then
  s.key,s.arrived,s.credited,s.returning,s.encounter=key,t,false,false,nil
  s.peaceful=not state.combat and read(UnitAffectingCombat('player'))==false
  local r=entry(s,key,now,false)
  if r and r.v>=5 and now-r.t>=1209600 then s.returning=true end
  if key then note('reactPlace','observed',key,label(r),s.returning and 'long absence' or 'presence only') end
 end
 if not key or s.credited or t-s.arrived<60 then return end
 s.credited=true
 local r=entry(s,key,now,true)
 m=s.scope.memory
 -- A committed stay elsewhere is required. Reloading and re-crossing
 -- an edge cannot earn another visit. Event-only records have zero visits.
 if m.here~=key and (not r.last or now-r.last>=900) then
  r.v=min(255,r.v+1);r.last=now
  if s.peaceful and r.v%3==0 and r.a<0 then r.a=r.a+1 end
  note('reactMemory','observed',key,r.v,label(r)..' / '..s.size..'/96')
 end
 m.here=key;r.t=now
end
local function associate(s,key,now,amount,why)
 local r=entry(s,key,now,true)
 if not r then return end
 if r.event==why and now-(r.at or 0)<(why=='complete' and 60 or 3) then return end
 r.at,r.event=now,why
 if key:sub(1,1)=='e' then r.v=min(255,r.v+1);s.encounter=key end
 r.a=max(-4,min(4,r.a+amount))
 r.t,r.d=now,now
 note(key:sub(1,1)=='e' and 'reactEncounter' or 'reactAssociation','observed',key,r.a,why..' / '..s.size..'/96')
end
local function rhythmState(f)
 return f>=85 and 'Exhausted' or f>=60 and 'Tired' or f>=30 and 'Normal' or f>=10 and 'Energetic' or 'Refreshed'
end
-- Fatigue points only accrue over a witnessed activity span. Inactivity
-- and AFK are separate from sustained movement or actual combat.
local function activityKind(s,reason)
 if state.flight or UnitOnTaxi('player') then return 'taxi' end
 if reason=='dead' or read(UnitIsDeadOrGhost('player'))~=false then return 'pause' end
 if read(UnitIsAFK('player'))~=false then return 'afk' end
 if state.combat or UnitAffectingCombat('player') then return 'combat' end
 if state.walk and (reason=='PLAYER_STARTED_MOVING' or (read(GetUnitSpeed('player')) or 0)>0) then return 'moving' end
 if state.interacting or state.fishing or CPAPI.FishingLootActive or not stationary() or busy(UnitCastingInfo) or busy(UnitChannelInfo) then return 'pause' end
 if IsResting and read(IsResting())==true then return s.inn and 'inn' or 'rest' end
 if state.idling then return 'idle' end
 return 'pause'
end
local rates={moving=1/72,combat=1/72,taxi=-1/90,rest=-1/30,inn=-1/15,idle=-1/90}
local function rhythm(s,t,reason)
 local prior=s.action
 local span=prior and max(0,min(1800,t-s.at)) or 0
 local old=rhythmState(s.energy)
 local nextAction=activityKind(s,reason)
 if span>0 and rates[prior] then
  s.energy=max(0,min(100,s.energy+span*rates[prior]))
 end
 s.at=t
 if prior~=nextAction then s.action=nextAction;s.since=t end
 local name=rhythmState(s.energy)
 if prior~=nextAction or name~=old then
  s.scope.fatigue=floor(s.energy*100+.5)/100
  s.changes=min(65535,(s.changes or 0)+1)
  if name~=old or s.changes==1 or s.changes%32==0 or prior=='taxi' or nextAction=='taxi' or nextAction=='inn' then
   note('reactRhythm','observed',name,floor(s.energy),nextAction..' / '..s.changes)
  end
 end
end
local function peaceful(e)
 return e and (e.territory=='friendly' or e.territory=='sanctuary')
end
local function climate(e)
 return e and (e.outside and e.kind or e.inside and e.special)
end
local function adapt(s,e,t)
 local prev=s.scene
 s.scene=e
 if not e then s.boost=nil;return end
 local old,new=climate(prev),climate(e)
 local changed=old~=new or prev and (prev.phase~=e.phase or prev.weather~=e.weather or prev.territory~=e.territory)
 if not changed then return end
 local function shift(key,topic,why)
  local b=s.boost
  if b and b.topic==topic and b.key==key then return end
  if s.limits[topic] and t-s.limits[topic]<180 then
   s.boost=nil;record('Acclimating',0,topic);return
  end
  s.limits[topic]=t
  s.boost={key=key,topic=topic,why=why,start=t}
  note('reactTransition','observed',old or '-',new or '-',why)
 end
 if s.boost and s.boost.key~=new and s.boost.key~=e.phase and s.boost.key~=e.weather and
    not (s.boost.key==40 and e.territory=='hostile') then s.boost=nil end
 if not prev then return end
 if e.inside then
  if prev.outside and new==15 then shift(15,'sacred','enter sacred area')
  elseif old==2 and new==14 then shift(14,'relief','snow to verified inn') end
  return
 end
 if not e.outside then return end
 if prev.outside and e.territory=='hostile' and peaceful(prev) then shift(40,'caution','hostile territory')
 elseif prev.territory=='hostile' and peaceful(e) then shift(new or e.phase,'relief','friendly territory')
 elseif new==2 and old and old~=2 then shift(2,'cold','snowy region')
 elseif new==3 and old and old~=3 then shift(3,'heat','desert')
 elseif old==3 and (new==1 or new==8) then shift(new,'relief','desert to green region')
 elseif old==11 and prev.inside then shift(new or e.phase,'relief','mine to outdoors')
 elseif old==13 and peaceful(e) and (new==1 or new==8) then shift(new,'relief','city to countryside')
 elseif new==9 and old~=9 and peaceful(prev) then shift(9,'caution','dark region')
 elseif prev.weather and prev.weather~=0 and e.weather==0 then shift(new or e.phase,'relief','weather cleared')
 elseif prev.phase and e.phase and prev.phase~=e.phase then
  shift(e.phase,'clock','realm phase '..prev.phase..' to '..e.phase)
 end
end
local function sample(s,why,e)
 local t=GetTime()
 local now=moment()
 local instance=read(select(2,IsInInstance()))
 local taxi=state.flight or UnitOnTaxi('player')
 if not e and instance=='none' and (s.adapt or not taxi and (s.memory or s.rhythm and IsResting and IsResting())) then e=landscape(taxi,s.adapt) end
 s.inn=e and e.special==14
 if s.rhythm then rhythm(s,t,why) end
 if s.adapt then adapt(s,e,t) end
 if s.memory and now then
  local away=taxi or read(UnitIsAFK('player'))~=false
  local key=not away and geokey(e,instance) or nil
  if why~='dead' and read(UnitIsDeadOrGhost('player'))~=false then key=nil end
  visit(s,key,now,t)
  s.home=e and homeland(e.root)
 end
end
function identity.update(why,e)
 local s=owner()
 if s and (s.memory or s.adapt or s.rhythm) then sample(s,why,e) end
end
function identity.activity(reason)
 local s=owner()
 if not s then return end
 if state.combat then s.peaceful=false end
 if s.rhythm then rhythm(s,GetTime(),reason) end
end
function identity.outcome(why,amount,encounter)
 local s=owner()
 if not s or not s.memory then return end
 if (why=='success' or why=='loss') and not number(encounter) then return end
 local now=moment()
 if not now or state.flight or UnitOnTaxi('player') then return end
 sample(s,why)
 if encounter and number(encounter) then
  associate(s,'e'..encounter,now,amount,why)
 end
 if s.key then associate(s,s.key,now,amount,why) end
end
function identity.store(logout)
 local s=owner()
 if s and s.rhythm then
  rhythm(s,GetTime(),'save')
  s.scope.fatigue=floor(s.energy*100+.5)/100
  if logout then s.scope.away=moment() end
 end
end
local interest={}
for i,h in ipairs(controls.habits) do
 for token in h[3]:gmatch('%u+') do
  local v=interest[token] or {}
  interest[token]=v;v[#v+1]=i
 end
end
function identity.select()
 local s=owner()
 if not s then return end
 local chosen={}
 s.habits={}
 for i,h in ipairs(controls.habits) do
  if controls.selected(i) then s.habits[i]=true;chosen[#chosen+1]=i end
 end
 s.hasHabits=#chosen>0
 note('reactHabits','observed',#chosen,table.concat(chosen,','),'indices 1-10 in menu order')
end
function identity.start(prior)
 local scope=plan.character()
 local s=prior and prior.scope==scope and prior or {scope=scope,limits={}}
 state.traits=s
 s.memory=flag('emoteMemory')
 s.adapt=flag('emoteAdapt') and environmental()
 s.rhythm=flag('emoteRhythm')
 if not s.memory then s.key=nil;s.encounter=nil;s.home=nil;s.returning=nil
 elseif s.size==nil then s.size=scope.memory and count(scope.memory.items) or 0 end
 if not s.adapt then s.scene=nil;s.boost=nil;s.limits={} end
 if not s.rhythm then s.action=nil;s.energy=nil;scope.away=nil
 elseif not s.energy then s.energy=max(0,min(100,tonumber(scope.fatigue) or 0)) end
 identity.select()
 if s.memory or s.adapt or s.rhythm then sample(s,'init') end
end
function identity.login(initial,reload)
 local s=owner()
 if not s then return end
 local stamp=s.scope.away
 s.scope.away=nil
 if not s.rhythm or not initial or reload or type(stamp)~='number' then return end
 local now=moment()
 if now and now-stamp>=1800 then
  local before=floor(s.energy)
  s.energy=max(0,s.energy-(now-stamp)/180)
  s.scope.fatigue=floor(s.energy*100+.5)/100
  note('reactRecovery','observed',before,floor(s.energy),'verified logout interval')
 end
end
controls.onIdentity=function(change)
 if change=='habits' then observe('select')
 elseif change=='reset' then
  local s=owner()
  if s then s.size=0;s.key=nil;s.encounter=nil;s.home=nil;s.returning=nil end
  note('reactMemoryReset',plan.character().memory==nil and 'observed' or 'failed',0,plan.character().memory==nil,'confirmed character reset')
 end
end
local signs={
 positive=words('READY HAPPY GRIN PROUD CHEER NOD SALUTE SMILE VICTORY'),
 familiar=words('SMILE WHISTLE SING GAZE HAPPY LAUGH SIGH'),
 curious=words('CURIOUS AMAZE SEARCH LOOK PEER PONDER THINK GASP'),
 caution=words('PEER SHUDDER SUSPICIOUS NERVOUS LISTEN BADFEELING'),
 tired=words('YAWN TIRED SIGH BLINK'),
 fresh=words('SING SMILE HAPPY GAZE GRIN WHISTLE LOOK'),
 relief=words('BREATH SIGH SMILE WHISTLE GAZE HAPPY'),
 heat=words('THIRSTY SWEAT SIGH'),
 cold=words('COLD SHUDDER SHIVER'),
 sacred=words('BOW PRAY'),
 restless=words('TWIDDLE FIDGET TAP'),
}
local function dayStyle(when)
 if when==26 then return 'tired' end
 if when==43 then return 'relief' end
 if when then return 'fresh' end
end
local function traits(id,x)
 local s=owner()
 if not s then return end
 local site=x.site or (id>1000 and id-1000 or nil)
 local social=x.unit or x.group==1 or x.group==2
 local quiet=site or x.feeling or x.family=='rest'
 local preparation=site==35 or site==36 or site==18 or id==51
 if not s.hasHabits and (not quiet and (social or not s.memory or not s.key) or not (s.memory or s.rhythm or s.boost)) then return end
 local now,t=s.memory and moment(),GetTime()
 local direction,energy,adaptation,boost
 if not social and s.memory and s.key and now then
  local r=entry(s,s.key,now,false)
  local link=s.encounter and entry(s,s.encounter,now,false)
  local score=(r and r.a or 0)+(link and link.a or 0)
  if score<0 then direction='caution'
  elseif s.returning then direction='relief'
  elseif score>0 then direction='positive'
  elseif s.home or (r and r.v>=5) then direction='familiar'
  elseif not r or r.v<3 then direction='curious' end
 end
 local when=quiet and (s.rhythm or s.habits[10]) and db('emoteSurroundings') and db('emoteTime') and phase()
 if quiet and s.rhythm then
  if s.energy>=60 or site==45 then energy='tired'
  elseif s.action=='inn' or s.action=='rest' then energy='relief'
  elseif s.action=='idle' and t-s.since>300 then energy='restless'
  elseif s.energy<30 then energy='fresh' end
 end
 local b=s.adapt and s.boost
 if b and site and (site==b.key or site==28 and b.key==2) then
  local age=t-b.start
  if age>=600 then s.boost=nil;note('reactAdaptation','observed',site,0,'acclimated')
  elseif age>=15 then
   adaptation=b.topic=='clock' and dayStyle(b.key) or b.topic
   boost=math.ceil((600-age)/100)
  end
 end
 local clock=s.rhythm and dayStyle(when)
 if not s.hasHabits and not (direction or energy or clock or adaptation) then return end
 local function score(token)
  local h,m,d,a=0,0,0,0
  local list=s.hasHabits and interest[token]
  if list then
   for _,i in ipairs(list) do
    if s.habits[i] and (
      i==1 and quiet or i==2 and (site==15 or site==17 or token=='PRAY' or id==116 or id==134)
      or i==3 and not social or i==4 or i==5 and social
      or i==6 and (preparation or site==15 or token=='PRAY')
      or i==7 and (quiet or id==167)
      or i==8 and not x.unit or i==9 and quiet
      or i==10 and quiet and (when==26 or site==45 or s.rhythm and s.energy>=60)) then h=7;break end
   end
  end
  if direction and signs[direction][token] then m=direction=='curious' and 3 or 6 end
  if energy and signs[energy][token] then d=4 end
  if clock and signs[clock][token] then d=min(6,d+2) end
  if adaptation and signs[adaptation][token] then a=boost end
  return min(12,h+m+d+a),h,m,d,a
 end
 return {score=score,boost=boost or 0,direction=direction,energy=energy,topic=adaptation}
end
identity.chronicleOwner=owner
plan.isHomeland=homeland
function identity.bias(id,x)
 return traits(id,x)
end
function identity.priority(c)
 local b=traits(c.x.id,c.x)
 if not b then return 0 end
 local score=0
 for _,token in ipairs(c.tokens) do
  if canUse(token,c.mode) then score=max(score,b.score(token)) end
 end
 return min(24,score+b.boost*2)
end
end

-- Canonical context IDs are distinct from the chosen native token.
-- Cold climate and falling snow share a rotation position.
local function add(set,n,source)
 local x=n<900 and ambient[1000+n] or ambient[n]
 if not x or x.site and not allowed(n) then return end
 local key=n==28 and 2 or n==45 and 44 or n
 if set.keys[key] then set.merged=set.merged+1;return end
 local tokens=x.variants and x.variants[state.intox] or x.tokens
 local choices=0
 for i,t in ipairs(tokens) do
  if (i==1 or set.variation) and canUse(t,set.mode) then choices=choices+1 end
 end
 if choices==0 then return end
 local slot={key=key,n=n,x=x,tokens=tokens,mode=set.mode,source=source,count=choices}
 set[#set+1]=slot
 set.keys[key]=slot
end
local function collect()
 local name,power=temperature()
 local set={keys={},merged=0,mode=actualMode(),variation=db('emoteVariation'),name=name,power=power}
 if not set.mode then return set end
 local taxi=set.mode=='taxi'
 if taxi and not state.flight then return set end
 local _,instance=IsInInstance()
 local e=instance=='none' and environmental() and landscape(taxi)
 if instance and instance~='none' then
  if (instance=='party' or instance=='raid') and (state.idling or settled()) and set.mode=='still' and environmental() and (name~='Neutral' or db('emoteNeutral')) then
   add(set,instance=='raid' and 36 or 35,'instance')
  end
  return set
 end
 local feeling=plan.pools[name]
 local moodOK=feeling and eligibleSign(feeling) and db('emoteMood')
 local neutral=name~='Neutral' or db('emoteNeutral')
 if environmental() and neutral then
  e=e or landscape(taxi)
  set.scene=e
  local root,kind,inside,outside,special=e.root,e.kind,e.inside,e.outside,e.special
  if special then add(set,special,'area '..(root or '-')) end
  -- A capital need not report outdoors. Keep sacred, hostile, dedicated
  -- areas and instance waits under their own classification and switches.
  if set.mode=='still' and e.territory~='hostile' and (not special or special==14 or special==7 or special==20 or special==38)
   and (not inside or special==14 or kind==13 or IsResting and read(IsResting())==true)
   and (state.intox and state.intox>0 or settled() and (kind==13 or special==14 or IsResting and read(IsResting())==true
    or outside and not kind and not special and not e.phase and not e.weather))
   and controls.registry('emoteRest') and db('emoteActivity')
   and (not special or allowed(special)) and (kind~=13 or allowed(13)) then
   add(set,46,'stationary')
  end
  if inside and not taxi then return set end
  if e.territory=='hostile' then
   if not special then add(set,40,'territory') end
   return set
  end
  if special and special~=7 and special~=20 and special~=38 then return set end
  if outside then
   if e.weather and e.weather>0 then add(set,e.weather,'weather') end
   if e.phase then add(set,e.phase,'realm clock') end
   if not special and kind then add(set,kind,'map '..root) end
   if set.mode=='ground' then add(set,32,'ground travel') end
  end
  if state.peace and set.mode=='still' then
   local delta=GetTime()-state.peace
   if delta>=15 and delta<=120 then add(set,37,'combat ended') end
  end
 end
 if taxi then add(set,GetTime()-state.flight.start>=180 and 45 or 44,'taxi') end
 if moodOK then add(set,feeling.id,'mood') end
 return set
end
local history={round={},recent={}}
local function remember(context,cmd)
 local recent=history.recent
 if context.newRound then wipe(history.round) end
 history.round[context.key]=true
 if #recent>=8 then table.remove(recent,1) end
 recent[#recent+1]={key=context.key,token=cmd}
 local detail={}
 for i=math.max(1,#recent-3),#recent do detail[#detail+1]=recent[i].key..'/'..recent[i].token end
 note('reactHistory','unverified',context.n,#recent,table.concat(detail,' '))
end
local function rotate(set)
 local recent=history.recent
 local prior=recent[#recent]
 local total,newRound=0,true
 for _,c in ipairs(set) do
  if not history.round[c.key] and (#set==1 or not prior or c.key~=prior.key) then newRound=false;break end
 end
 local eligible={}
 for _,c in ipairs(set) do
  eligible[#eligible+1]=c.n
  if (newRound or not history.round[c.key]) and (#set==1 or not prior or prior.key~=c.key) then
   local score=100
   for _,entry in ipairs(recent) do if c.key==entry.key then score=math.max(20,score-20) end end
   if c.source=='mood' and db('emoteIntensity') then score=score+set.power*6 end
   if set.variation and #set>1 then score=score+(observe('priority',c) or 0) end
   c.weight=score
   total=total+score
  end
 end
 local roll=math.random(1,total)
 for _,c in ipairs(set) do
  roll=roll-(c.weight or 0)
  if roll<=0 then
   c.newRound=newRound
   local overlap={}
   for _,other in ipairs(set) do
    for i,token in ipairs(other.tokens) do
     if (i==1 or set.variation) and canUse(token,set.mode) then overlap[token]=(overlap[token] or 0)+1 end
    end
   end
   c.overlap=overlap
   note('reactRotation','observed',c.n,#set,table.concat(eligible,',')..' / merged '..set.merged..' / previous '..(prior and prior.key or '-'))
   return c
  end
 end
end
-- Use only the shared public decision. A secondary pool, an empty bar or a
-- restricted interval cannot establish either side of a threshold crossing.
local function manaReading(low,source)
 if read(UnitIsDeadOrGhost('player'))~=false then return nil,'inactive player' end
 if read(UnitPowerType('player'))~=0 then return nil,'inactive power' end
 if C_Secrets and C_Secrets.ShouldUnitPowerBeSecret and read(C_Secrets.ShouldUnitPowerBeSecret('player',0))~=false then
  return nil,'restricted'
 end
 if not source then low,source=CPAPI.IsLowMana() end
 if source=='empty pool' or source=='pulse curve' then return nil,source end
 return low,source
end
local function safe(id,x,context,selected)
 local flight=context and context.mode=='taxi' and state.flight and ridingTaxi()
 if not live or not db('immersiveEmotes') or not IsPlayerInWorld()
  or read(UnitIsDeadOrGhost('player'))~=false or busy(UnitCastingInfo) or busy(UnitChannelInfo) or CPAPI.FishingLootActive
  or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) or (CinematicFrame and CinematicFrame:IsShown())
  or (MovieFrame and MovieFrame:IsShown()) or not flight and UnitOnTaxi('player') then return false,'world, cast, input or cinematic' end
 -- OOM is native speech. Retain the cast, channel and input guards above.
 if id==190 then
  if state.manaLow~=true or manaReading()~=true then return false,'mana changed' end
 elseif x.p~=1 and (InCombatLockdown() or UnitAffectingCombat('player')) then return false,'combat' end
 if id==30 or id==31 then return C_PvP.GetActiveMatchState()==Enum.PvPMatchState.Engaged end
 if id==75 then return C_PvP.GetActiveMatchState()==Enum.PvPMatchState.StartUp end
 local guarded=state.manual
 if x.p==8 then
  if guarded and context and context.mode=='still' and (guarded=='echo' or guarded=='posture' or settled()) then guarded=nil end
  -- A nearby self line must not latch the rest of the journey. Keep
  -- the posture guard in canUse and never relax a deliberate manual action.
  if guarded=='echo' and context and context.mode=='ground' then guarded=nil end
  if guarded or state.interacting or state.fishing then
   record('Occupied',id,state.interacting and 'interaction' or state.fishing and 'fishing' or tostring(guarded));return false,'occupied'
  end
  if read(UnitExists('target'))~=false or read(UnitGUID('target'))~=nil then record('Target',id,'undirected unavailable');return false,'target present or unreadable' end
  if not db('emoteSpontaneous') or not state.input or GetTime()-state.input<5 or state.check or state.boss
   or (IsEncounterInProgress and IsEncounterInProgress()) or (GetReadyCheckTimeLeft and (read(GetReadyCheckTimeLeft()) or 0)>0) then return false,'recent input or encounter' end
  if not context then return false,'context absent' end
  if flight and ((UnitInVehicle and UnitInVehicle('player')) or (UnitIsPossessed and UnitIsPossessed('player'))
   or (HasVehicleActionBar and HasVehicleActionBar()) or (HasOverrideActionBar and HasOverrideActionBar())) then return false,'vehicle' end
  if not selected then
   local again=collect().keys[context.key]
   if not again or again.n~=context.n or again.mode~=context.mode or again.tokens~=context.tokens then record('Changed',id,'context changed');return false,'context changed' end
  end
 end
 if x.family=='rest' or id==11 or x.p==8 then
  if not flight and (not (stationary() or x.p==8 and travel()) or x.p~=8 and not state.moved) or guarded or state.interacting or state.fishing
   or (GameMenuFrame and GameMenuFrame:IsShown()) or (WorldMapFrame and WorldMapFrame:IsShown())
   or (ConsolePortCursor and ConsolePortCursor:IsShown()) or (UnitExists and UnitExists('softinteract'))
   or (IsMouselooking and IsMouselooking()) or (SpellIsTargeting and SpellIsTargeting()) then return false,'movement, cursor or interaction' end
  local afk=read(UnitIsAFK('player'))
  if id==29 then return afk==true end
  if id~=11 and id~=109 and (afk~=false or not state.idling and x.p~=8) then return false,'AFK or unreadable' end
 end
 return true
end
local favor={
 PALADIN={BOW=true,SALUTE=true},WARRIOR={VICTORY=true,ROAR=true},ROGUE={CHUCKLE=true,WINK=true},
 PRIEST={BOW=true,SOOTHE=true},MAGE={CURIOUS=true},HUNTER={LOOK=true},SHAMAN={AWE=true},
 DRUID={SOOTHE=true},MONK={BOW=true},WARLOCK={VICTORY=true},DEATHKNIGHT={SALUTE=true},
 DEMONHUNTER={VICTORY=true},EVOKER={AWE=true},
}
local styles={
 Happy={SING=true,SMILE=true},Amused={GIGGLE=true,CHUCKLE=true},Proud={FLEX=true,VICTORY=true},Sad={CRY=true,SIGH=true},
 Frustrated={GROAN=true},Angry={GROWL=true},Exhausted={YAWN=true},Nervous={SHIVER=true},Bored={BORED=true},Confused={CONFUSED=true},
 Honorable={SING=true,SIGH=true,BOW=true,SALUTE=true,THANK=true},Heroic={GROWL=true,CHEER=true,SING=true,VICTORY=true,ROAR=true,HUZZAH=true},
 Friendly={CRY=true,WAVE=true,HELLO=true,SMILE=true,GREET=true},Playful={WHISTLE=true,SHRUG=true,GIGGLE=true,WINK=true,LAUGH=true},
 Stoic={NOD=true,SALUTE=true,SIGH=true},Compassionate={SING=true,SMILE=true,MOURN=true,COMFORT=true,SOOTHE=true,HUG=true,THANK=true},
 Mischievous={CHUCKLE=true,SNICKER=true,GRIN=true},Reserved={NOD=true,THANK=true,SMILE=true},
 Devout={SING=true,BOW=true,PRAY=true,KNEEL=true},
 Stranger={BOW=true,THANK=true},Friend={HELLO=true,SMILE=true,GIGGLE=true,WAVE=true},
 Guild={WAVE=true,GRIN=true,CHUCKLE=true},Party={NOD=true,THANK=true,CLAP=true},
 Raid={SALUTE=true,BOW=true,SOOTHE=true},Opposing={NOD=true,BOW=true},
 Victorious={VICTORY=true,HUZZAH=true,ROAR=true},Excited={CHEER=true,HAPPY=true,GIGGLE=true},
 Disappointed={NOD=true,SIGH=true,BOW=true},Relieved={THANK=true,NOD=true,SMILE=true},
 Relaxed={SMILE=true,GREET=true,CHUCKLE=true},Adventurous={CURIOUS=true,AMAZE=true,AWE=true},
 Solemn={BOW=true,SALUTE=true,NOD=true},
}
local feelings,mood={}
local function feel(kind,rank,...)
 for i=1,select('#',...) do feelings[select(i,...)]={kind,rank} end
end
feel('Victorious',4,15,16,18,24,62,63,64,72,132,133,164,165,178,187)
feel('Excited',3,14,20,21,22,23,89,90,93,121,189)
feel('Disappointed',4,19,71,73)
feel('Relieved',3,66,179)
feel('Relaxed',1,25,27)
feel('Adventurous',2,76,77,79)
feel('Solemn',4,2,136)
feel('Happy',2,50,51,54,78,100,101)
feel('Amused',2,35,42)
feel('Proud',3,21,23,87,189)
feel('Sad',4,801)
feel('Frustrated',4,802)
feel('Angry',4,803)
feel('Exhausted',2,804)
feel('Nervous',2,805)
feel('Bored',1,806)
feel('Confused',2,807)
local evolution={Victorious='Happy',Excited='Happy',Proud='Happy',Amused='Happy',Adventurous='Happy',
 Relieved='Relaxed',Disappointed='Solemn',Frustrated='Disappointed',Angry='Frustrated',Sad='Solemn'}
temperature=function()
 if not mood then return 'Neutral',0 end
 local remaining=mood.untilTime-GetServerTime()
 if remaining<=0 or remaining>mood.duration then
  record('MoodExpired',mood.id,'Neutral');mood=nil;return 'Neutral',0
 end
 local name=mood.name
 if db('emoteEvolution') and remaining<=mood.duration*.45 then
  name=evolution[name] or name
  if mood.name=='Victorious' and remaining<=mood.duration*.18 then name='Relaxed' end
 end
 local power=math.min(3,math.ceil(math.min(3,mood.rank)*remaining/mood.duration))
 if name~=mood.phase then
  mood.phase=name
  note('reactMood','observed',mood.id,name,'intensity '..power)
 end
 return name,power
end
local function experience(id)
 local effect=feelings[id]
 if not effect or not db('emoteMood') then return end
 temperature()
 local now=GetServerTime()
 if mood and (now-mood.at<8 and mood.rank>=effect[2] and id~=802 and id~=803 or
  mood.rank>effect[2] and now-mood.at<mood.duration*.55) then return end
 local duration=60*option('MoodMinutes',5,1,30)
 mood={name=effect[1],rank=effect[2],id=id,at=now,duration=duration,untilTime=now+duration}
 temperature()
 schedule()
end
local function relation(u,guid)
 if not u or not db('emoteFamiliarity') then return 'Off' end
 local f=UnitFactionGroup and read(UnitFactionGroup(u))
 local me=UnitFactionGroup and read(UnitFactionGroup('player'))
 if (f=='Alliance' or f=='Horde') and (me=='Alliance' or me=='Horde') and f~=me then return 'Opposing' end
 local friend=C_FriendList and C_FriendList.IsFriend and read(C_FriendList.IsFriend(guid))
 if friend==true then return 'Friend' end
 local raid=UnitInRaid and UnitInRaid(u)
 if issecretvalue and issecretvalue(raid) then return 'Unknown' end
 if raid then return 'Raid' end
 local party=UnitInParty and read(UnitInParty(u))
 if party==true then return 'Party' end
 local guild=UnitIsInMyGuild and read(UnitIsInMyGuild(u))
 if guild==true then return 'Guild' end
 if guild==false and friend==false and party==false and UnitInRaid and f==me and (f=='Alliance' or f=='Horde') then return 'Stranger' end
 return 'Unknown'
end
local siteStyle={
 Stoic={LOOK=true,PEER=true},Reserved={LISTEN=true,SHIVER=true},Devout={PRAY=true},
 Compassionate={MOURN=true},Friendly={SING=true,WHISTLE=true},Heroic={READY=true},
}
-- Add a bounded preference to the existing personality and identity scores.
-- Never create a directed reaction or change a fixed command.
local drinkGroups={
 words('HAPPY SMILE GRIN LAUGH GIGGLE CHUCKLE WHISTLE WINK BLUSH'),
 words('SING WHISTLE CHEER LAUGH GUFFAW ROFL GASP SURPRISED SHRUG'),
 words('HICCUP BURP CONFUSED GROAN CRY TIRED YAWN SCRATCH TWIDDLE FIDGET BLINK TAP BOGGLE PUZZLE SIGH THINK'),
}
local function preference(t,level)
 if level==0 then return 0 end
 if level==3 and drinkGroups[3][t] then return 14 end
 if drinkGroups[2][t] then return level==2 and 11 or 5 end
 if drinkGroups[1][t] then return level==1 and 8 or 5 end
 return level==2 and drinkGroups[3][t] and 4 or 0
end
local function choose(id,x,u,guid,context)
 local tokens=context and context.tokens or x.tokens
 local level=context and context.mode~='taxi' and state.intox or 0
 local moving=context and context.mode
 if x.excluded then record('Excluded',id,'alternative missing') end
 if not db('emoteVariation') or #tokens==1 then
  record('Fixed',id,x.cmd)
  if moving then note('reactPool','observed',id,#tokens,'fixed '..x.cmd) end
  return (not moving or canUse(x.cmd,moving)) and x.cmd,false
 end
 local persona=plan.personality('emoteCharacter')
 local feeling,strength=temperature()
 local ok,rel=pcall(relation,u,guid)
 if not ok then rel='Unknown';record('Unavailable',id,'relationship') end
 if not db('emoteIntensity') then strength=2 end
 local bias=db('emotePersonality') and favor[class]
 local prior=last[x.related or id]
 local avoid=context and state.previous
 local weights,details={},{}
 local modifier=observe('bias',id,x)
 local applied,total,accepted= false,0,0
 for i,t in ipairs(tokens) do
  if (not moving or canUse(t,moving)) and (not context and (t~=prior or i==1) or context and (t~=avoid or context.count==1)) then
   local plus=((styles[persona] and styles[persona][t] or context and siteStyle[persona] and siteStyle[persona][t]) and 10 or 0)
    +(styles[rel] and styles[rel][t] and 7 or 0)+(bias and bias[t] and 5 or 0)
    +(styles[feeling] and styles[feeling][t] and strength or 0)
   if bias and bias[t] then applied=true end
   local extra=modifier and modifier.score(t) or 0
   local base=i==1 and 70-level*12 or i==2 and 20 or 10
   local weight=base+math.min(24,math.min(plus,15)+extra+preference(t,level))
   if context then
    local divisor=context.overlap[t] or 1
    for _,entry in ipairs(history.recent) do if entry.token==t then divisor=divisor+1 end end
    weight=math.max(1,math.floor(weight/divisor))
   end
   accepted=accepted+1
   weights[i]=weight;total=total+weight
   if #details<4 then details[#details+1]=t..weight end
  end
 end
 if total==0 then return end
 local pick=math.random(total)
 local cmd
 for i,t in ipairs(tokens) do
  pick=pick-(weights[i] or 0)
  if pick<=0 then cmd=t;break end
 end
 if modifier then
  if modifier.boost>0 then note('reactAdaptation','observed',id,modifier.boost,modifier.topic) end
  local add,h,m,d,a=modifier.score(cmd)
  note('reactIdentity','observed',cmd,add,'H'..h..' M'..m..' D'..d..' A'..a..' '..(modifier.direction or '-')..' '..(modifier.energy or '-')..' '..(modifier.topic or '-'))
 end
 if level>0 then note('reactInfluence','observed',level,cmd,persona..' / preference '..preference(cmd,level)..' / '..accepted..' eligible') end
 note('reactWeights','observed',id,persona,rel..' '..feeling..' '..table.concat(details,' '))
 if context then
  note('reactPool','observed',#tokens,accepted,context.n..' '..moving..' / excluded '..(#tokens-context.count)..' / repeat '..(context.count-accepted))
 end
 return cmd,applied
end
local function blocked(id,x,guid,now)
 if guid and people[guid] and now<people[guid] then record('Reciprocal',id,'recent response to sender');return true end
 if guid and not people[guid] and players>=64 then record('Capacity',id);return true end
 if x.p==8 and (now<(families.rest or 0) or now<(families[id] or 0)) then record('Duplicate',id,'shared rest window');return true end
 if now<(families[x.family] or 0) or now<(families[id] or 0) then record('Duplicate',id,x.family);return true end
 if now<nextAt and x.p~=1 then record('Cooldown',id);return true end
end
local awaitManaStop
local function emit(id,u,guid,buff,context)
 local x,now=book[id] or ambient[id],GetTime()
 if not x or not (enabled[id] or x.p==8) then record('Safety',id);return nil,true end
 -- Mana can be spent before a spell or channel finishes. Keep only this
 -- observed crossing, without blocking the shared expression arbiter.
 if id==190 and (busy(UnitCastingInfo) or busy(UnitChannelInfo)) then
  if state.manaLow and manaReading()==true then awaitManaStop()
  else record('Safety',id,'mana changed during cast') end
  return nil,true
 end
 local clear,gate=safe(id,x,context)
 if not clear then record('Safety',id,gate);return nil,true end
 if x.unit and not valid(u,guid) then record('Recipient',id,'unresolved');return nil,true end
 if blocked(id,x,guid,now) then return false,true end
 if buff and (IsInGroup() or IsInRaid() or not UnitCanAssist('player',u)) then return nil,true end
 if x.family=='rest' and x.p~=8 then experience(id) end
 local cmd,bias=choose(id,x,u,guid,context)
 if not cmd then record('NoToken',id,'no safe native expression');return nil,true end
 record(cmd==x.cmd and 'Primary' or 'Alternative',id,cmd)
 if guid and read(UnitGUID(u))~=guid then note('reactRecipient','mismatch',id,nil,'unit changed');return false,true end
 note('reactChoice','attempt',id,cmd,(bias and 'class' or 'standard')..(guid and ' / verified unit' or ' / general'))
 state.sending=true
 local ok,r=pcall(C_ChatInfo.PerformEmote,cmd,u,true)
 state.sending=nil
 -- The request ends here. A later self line has no matching operation ID.
 if CPAPI.JournalStage then pcall(CPAPI.JournalStage,'reactChoice','unverified','call ended / see reactOutcome') end
 if not ok or read(r)==true then
  note('reactOutcome',ok and 'restricted' or 'failed',id,cmd,'native denial or error')
  return ok,true
 end
 last[x.related or id]=cmd
 if x.family=='rest' or x.p==8 then state.previous=cmd end
 if guid then
  if not people[guid] then players=players+1 end
  people[guid]=now+option('Social',60,10,600)
 end
 nextAt=now+option('Global',10,1,60)
 if context then
  remember(context,cmd)
  if context.mode=='taxi' and state.flight then
   state.flight.sent=(state.flight.sent or 0)+1
   note('reactFlight','unverified',context.n,cmd,'taxi active '..tostring(ridingTaxi())..' / no receipt')
  end
  if not x.feeling and not x.variants and context.mode~='taxi' then
   local deadline=now+option('Environment',300,30,1200)
   families[id]=deadline
   if context.key==2 then families[1002],families[1028]=deadline,deadline end
   if x.related then families[x.related]=deadline end
  end
 elseif id~=190 then
  families[x.family]=now+(x.family=='rest' and option('Environment',300,30,1200) or guid and 1 or 5)
 end
 if not cleanup and id~=190 then cleanup=C_Timer.NewTimer(5,expire) end
 if cmd=='SIT' or cmd=='SLEEP' or cmd=='KNEEL' or cmd=='DANCE' or cmd=='READ' then state.manual=state.manual or 'posture' end
 state.echoID,state.echoAt=id,now
 note('reactOutcome','unverified',id,cmd,'request returned / no delivery receipt')
 return true,false
end
local function fault(id,phase,err)
 local line=type(read(err))=='string' and err:match('ImmersiveEmotes%.lua:(%d+)')
 note('reactFault','failed',id,line or '-',phase)
end
local function drain()
 local a=pending
 pending,alarm=nil,nil
 if not a then return end
 if GetTime()-a.at>.65 then record('Expired',a.id);return end
 local ok,err=pcall(emit,a.id,a.u,a.guid,false,a.context)
 if not ok then fault(a.id,'eligibility or dispatch',err) end
end
local function offer(id,u,guid,extra,context)
 local x=book[id] or ambient[id]
 if not (enabled[id] or x and x.p==8) then record('Disabled',id,'gate');return end
 record('Trigger',id,x.family)
 if x.unit then
  guid=guid or (u and read(UnitGUID(u)))
  if not valid(u,guid) then record('Recipient',id,'no unique sender');return end
 end
 if x.family~='rest' and x.p~=8 then experience(id) end
 local now=GetTime()
 if blocked(id,x,guid,now) then return end
 local rank=x.p*100-(extra or 0)
 if pending then
  record('Arbitration',id,'one shared winner')
  if pending.rank<=rank then return end
 end
 pending={id=id,rank=rank,u=u,guid=guid,at=now,context=context}
 if not alarm then alarm=C_Timer.NewTimer(.18,drain) end
end
-- One consumed deadline. Zone churn never re-rolls the clock. The first
-- taxi opportunity replaces the ordinary deadline only for this journey.
local nextOpportunity=0
local function opportunity(due,set)
 observe('update','opportunity',set.scene)
 local now=GetServerTime()
 state.windows=math.min(65535,(state.windows or 0)+1)
 local resting=IsResting and read(IsResting())
 note('reactIdle','observed',state.windows,#set,(set.mode or 'unavailable')..' / '..tostring(state.manual or 'free')
  ..' / afk '..tostring(read(UnitIsAFK('player')))..' rest '..tostring(resting)..' settled '..tostring(not not settled())
  ..' / level '..tostring(state.intox or 'unknown')..' quiet '..math.floor(GetTime()-state.input))
 local flight=state.flight
 if flight then
  flight.windows=flight.windows+1
  note('reactTaxi','observed',flight.windows,math.floor(GetTime()-flight.start),'opportunity')
 end
 if not due or now-due>2 then record('Expired',0,'late opportunity');return end
 if #set==0 then
  note('reactEnvironment','unverified',0,set.name,'no eligible context')
  record('NoPool',0,set.name);return
 end
 -- Only eligible contexts take part in the draw. A cooling site must
 -- not take an opportunity away from a different, ready pool.
 local first=set[1].x.id
 local at=GetTime()
 for i=#set,1,-1 do
  local c=set[i]
  if at<(families[c.x.id] or 0) or (c.source=='mood' and mood and now-mood.at<30) then
   table.remove(set,i)
  end
 end
 if #set==0 then record('Duplicate',first,'context cooldown or settling mood');return end
 local c=rotate(set)
 local x,id=c.x,c.x.id
 note('reactEnvironment','observed',c.n,set.name,c.source)
 note('reactOpportunity','observed',id,set.power,set.name..' / '..c.source)
 if pending then record('Arbitration',id,'contextual reaction pending');return end
 local clear,gate=safe(id,x,c,true)
 if not clear then record('Safety',id,gate)
 elseif not blocked(id,x,nil,GetTime()) then
  local chance=db('emoteIntensity') and (40+12*set.power) or 60
  local level=not flight and state.intox or 0
  if plan.personality('emoteCharacter')=='Reserved' then chance=math.floor(chance*(.5+.1*level)) end
  if level>0 then chance=math.min(92,chance+level*5) end
  if flight and not flight.sent or math.random(100)<=chance then offer(id,nil,nil,nil,c)
  else record('Silence',id,'optional') end
 end
end
local function elapsed()
 local due=state.due
 spontaneous,state.due=nil,nil
 if not live or not db('emoteSpontaneous') then return end
 if ridingTaxi() and not state.flight or state.flight and not ridingTaxi() then
  plan.transit()
  return
 end
 local ok,set=pcall(collect)
 if ok then
  local success,err=pcall(opportunity,due,set)
  if not success then fault(0,'spontaneous opportunity',err) end
 else fault(0,'environmental classification',set) end
 schedule(ok and #set or 0,true)
end
local ranges={{60,180},{40,120},{20,90}}
local function interval(n)
 local lo,hi=controls.value('emoteMin'),controls.value('emoteMax')
 local range=not state.flight and ranges[state.intox]
 if range then
  -- One adjustment, never a product of contextual multipliers.
  local low=math.max(20,option('Global',10,1,60),math.floor(lo*range[1]/3+.5))
  return low,math.max(low,math.floor(hi*range[2]/8+.5))
 end
 if n>1 then
  lo=math.max(1,math.floor(lo*2/3+.5))
  hi=math.max(lo,math.floor(hi*(n==2 and .75 or n==3 and .625 or .5)+.5))
 end
 return lo*60,hi*60
end
local function resetClock()
 if spontaneous then spontaneous:Cancel();spontaneous=nil end
 state.due=nil
end
schedule=function(count,consumed)
 if not live or not db('emoteSpontaneous') then return end
 local now=GetServerTime()
 local name=temperature()
 local x=plan.pools[name]
 local moodOK=x and eligibleSign(x) and db('emoteMood')
 local neutral=environmental() and db('emoteNeutral')
 local flight=state.flight
 if not (flight or neutral or moodOK or environmental() and mood) then
  record('Dormant',0,name);return
 end
 if not count then
  local ok,set=pcall(collect)
  if not ok then fault(0,'schedule classification',set) end
  count=ok and #set or 0
 end
 local minimum,maximum=interval(count)
 if consumed then nextOpportunity=now+minimum end
 local earliest=math.max(now+minimum,nextOpportunity)
 local latest=math.max(earliest,now+maximum)
 if flight then
  if flight.windows==0 then
   local wait=math.max(8,math.ceil(nextAt-GetTime()))
   earliest,latest=now+wait,now+math.max(wait,22)
  elseif flight.windows==1 then
   earliest,latest=flight.at+180,flight.at+330
   if earliest<=now then earliest,latest=now+minimum,now+maximum end
  else
   earliest=math.max(now+minimum,flight.at+360)
   latest=math.max(earliest,latest)
  end
 elseif mood and (moodOK or not neutral) and (mood.untilTime>earliest or not neutral) then
  latest=math.min(latest,mood.untilTime-1)
 end
 if state.due and state.due>=now and (flight or state.due<=latest and state.baseMin==controls.value('emoteMin') and state.baseMax==controls.value('emoteMax')) then
  if spontaneous then return end
 else
  resetClock()
  if earliest>latest then record('NoWindow',0,name);return end
  state.due=math.random(earliest,latest)
 end
 state.baseMin,state.baseMax=controls.value('emoteMin'),controls.value('emoteMax')
 spontaneous=C_Timer.NewTimer(math.max(.01,state.due-now),elapsed)
 note('reactSchedule',spontaneous and 'observed' or 'failed',state.due-now,name,(flight and 'taxi' or neutral and 'shared' or 'mood')..' / '..count..' / '..minimum..'-'..maximum)
end
function plan.transit()
 local on=ridingTaxi()
 if on==not not state.flight then return end
 if pending and ambient[pending.id] then cancel() end
 resetClock()
 if on then
  state.flight={at=GetServerTime(),start=GetTime(),windows=0}
  state.input=GetTime()
  state.walk=nil
  -- Boarding replaces any previous ground posture. Keep fresh user
  -- activity and active cast / channel guards while travelling.
  state.manual=nil
  state.idling=nil
  if idleTimer then idleTimer:Cancel();idleTimer=nil end
  note('reactTaxi','observed',0,true,'native taxi active')
 else
  local f=state.flight
  local stillOn=UnitOnTaxi and read(UnitOnTaxi('player'))
  note('reactTaxi','observed',f.windows,f.sent or 0,
   stillOn==true and 'disabled during flight' or stillOn==false and 'taxi ended / arrival unverified' or 'taxi no longer observed')
  state.flight=nil
  state.input=GetTime()
 end
 observe('update','taxi')
 schedule()
end
local function failure(id)
 local now=GetTime()
 if state.loss and now-state.loss<2 then return end
 state.losses=state.loss and now-state.loss<=180 and math.min(3,state.losses+1) or 1
 state.loss=now
 experience(state.losses==3 and 803 or state.losses==2 and 802 or id)
end
-- The buff adapter performs its existing last-moment solo and aura checks.
function plan.buff(u,guid,blessing)
 local id=blessing and enabled[130] and 130 or 1
 if not enabled[id] then return end
 if pending and pending.rank<200 or blocked(id,book[id],guid,GetTime()) then return end
 cancel()
 return emit(id,u,guid,true)
end
local function social(text,author,_,_,recipient,_,_,_,_,_,_,guid)
 text,author,recipient,guid=read(text),read(author),read(recipient),read(guid)
 if guid and guid==read(UnitGUID('player')) then
  if not state.sending then
   if state.echoAt and GetTime()-state.echoAt<=2 then
    note('reactEcho','unverified',state.echoID,nil,'self event / no native operation ID')
    state.echoAt=nil
    -- A taxi permits only animation-free requests. A self line still
    -- neither proves delivery nor implies an indefinite ground posture.
    if state.flight then state.input=GetTime();return end
    -- A nearby self line cannot prove authorship. Preserve posture
    -- protection without permanently disabling animation-free reactions.
    state.manual=state.manual or 'echo'
    return
   end
   state.manual='manual';state.input=GetTime()
  end
  return
 end
 if not guid or not text or type(text)~='string' or #text>400 or not author then return end
 if recipient and recipient~='' and not named('player',recipient) then return end
 local u=byID(guid)
 local who=named(u,author)
 if not who then record('Recipient',0,'no matching native sender');return end
 -- Compare complete localized strings, including punctuation. Never parse ordinary chat.
 local i,j=text:find(author,1,true)
 if not i then i,j=text:find(who,1,true) end
 if not i then return end
 local id=forms[text:sub(1,i-1)..'%s'..text:sub(j+1)]
 if id then offer(id,u,guid) end
end
local function kind() return select(2,IsInInstance()) end
local function pvp(event,winner)
 local zone=kind()
 if zone~='arena' and zone~='pvp' then state.match=nil;return end
 local P=Enum.PvPMatchState
 local now=C_PvP.GetActiveMatchState()
 local old=state.match
 state.match=now
 if now==P.Complete and pending and pending.rank==100 then cancel() end
 if now==P.Waiting or now==P.StartUp then
  if old~=P.PostRound and old~=P.Engaged then state.prep=true end
  if old~=now and now==P.StartUp and zone=='pvp' and not state.started then offer(75) end
 elseif now==P.Engaged and state.prep and not state.started then
  state.started=true;state.prep=nil
  offer(zone=='arena' and 31 or 30)
 end
 if event=='PVP_MATCH_COMPLETE' and state.started and not state.finished then
  state.finished=true
  local side=GetBattlefieldArenaFaction and read(GetBattlefieldArenaFaction())
  if (side==0 or side==1) and (winner==0 or winner==1) then
   if side==winner then observe('outcome','victory',2) end
   offer(zone=='arena' and (side==winner and 72 or 73) or (side==winner and 24 or 71))
  end
 end
end
local function roster()
 if IsInRaid() then return 2 elseif IsInGroup() then return 1 end
 return 0
end
local function group(event,u,ready)
 local n=roster()
 if event=='GROUP_JOINED' or event=='GROUP_LEFT' then
  local was=state.group
  state.group=n
  local layer=CPAPI.IsCamelotVersion and CPAPI.LayerSwap
  if layer and ((was==0 and n==1 and event=='GROUP_JOINED') or (was==1 and n==0 and event=='GROUP_LEFT')) then
   local stamp=GetTime()
   CPAPI.Next(function()
    if state.group~=n then return end
    local ok,swap=pcall(layer.SwapParty,n==1,stamp)
    if ok and swap then
     if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('layerSwap','social',event,'verified swap party') end
    else offer(n==1 and 50 or 52) end
   end)
  elseif was==0 and n~=0 and event=='GROUP_JOINED' then offer(n==2 and 51 or 50)
  elseif n==0 and was and was~=0 and event=='GROUP_LEFT' then offer(was==2 and 53 or 52) end
 elseif event=='READY_CHECK' then state.check=true
 elseif event=='READY_CHECK_FINISHED' then state.check=nil
 elseif state.check and ready and n~=0 then
  if UnitIsUnit(u,'player') then offer(56) end
  if GetReadyCheckStatus and enabled[57] and GetNumGroupMembers()>1 then
   for i=1,GetNumGroupMembers() do
    local token=n==2 and 'raid'..i or i==1 and 'player' or 'party'..(i-1)
    if GetReadyCheckStatus(token)~='ready' then return end
   end
   state.check=nil;offer(57,nil,nil,5)
  end
 end
end
local function level(n)
 local cap=GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion() or GetMaxLevelForLatestExpansion and GetMaxLevelForLatestExpansion()
 if n and state.level and n>state.level then
  state.level=n
  if cap and n==cap then offer(22,nil,nil,30) else offer(14,nil,nil,5) end
 end
end
local function encounter(event,id,_,_,_,success)
 local zone=kind()
 if event=='ENCOUNTER_START' then
  state.boss=id
  state.creature=nil;state.world=nil
  if UnitExists('boss1') and not UnitExists('boss2') then
   state.creature=read(select(2,UnitCreatureType('boss1')))
   state.world=read(UnitClassification('boss1'))=='worldboss'
  end
 elseif event=='ENCOUNTER_END' then
  if not read(id) or read(state.boss)~=read(id) then return end
  state.boss=nil
  success=read(success)
  if success~=1 then
   if success==0 then observe('outcome','loss',-1,id);failure(802) end
   return
  end
  observe('outcome','success',2,id)
  local specialized=state.creature==6 and 132 or state.creature==3 and (class=='DEMONHUNTER' and 187 or 133)
  if specialized and enabled[specialized] and (zone=='party' or zone=='raid') then offer(specialized,nil,nil,30)
  elseif zone=='party' then offer(63)
  elseif zone=='raid' then offer(64)
  elseif zone=='none' and state.world then offer(62) end
 elseif zone=='raid' then observe('outcome','complete',2);offer(IsInGroup() and enabled[165] and 165 or 16,nil,nil,35)
 elseif zone=='party' then observe('outcome','complete',2);offer(IsInGroup() and enabled[164] and 164 or 15,nil,nil,35) end
end
local function percent()
 local a,b=read(UnitHealth('player')),read(UnitHealthMax('player'))
 if a and b and b>0 and a>0 then return a*100/b end
end
local function combat(event,u)
 if event=='PLAYER_REGEN_DISABLED' then state.combat=true;state.low=nil;state.vanish=nil
 elseif event=='UNIT_HEALTH' and u=='player' and state.combat and not state.low then
  local p=percent()
  if p and p<=option('Critical',10,1,25) then state.low=true;experience(805) end
 elseif event=='PLAYER_REGEN_ENABLED' then
  if state.combat and read(UnitIsDeadOrGhost('player'))==false then
   state.peace=GetTime()
   if state.vanish and GetTime()-state.vanish<2 and enabled[179] then offer(179)
   elseif state.low then offer(66) end
  end
  state.combat=nil;state.low=nil;state.vanish=nil
 end
 if event~='UNIT_HEALTH' then observe('activity',event) end
end
local function pattern(template)
 if not template or template=='' then return end
 local fmt=template:gsub('%%(%d+)%$','%%'):gsub('([%(%)%.%+%-%*%?%[%]%^%$])','%%%1')
 return '^'..fmt:gsub('%%s','(.-)'):gsub('%%d','(%%d+)')..'$'
end
local function match(text,fmt)
 if text and fmt and fmt~='' then
  local a,b=text:match(pattern(fmt))
  if fmt:find('%2$s',1,true) and fmt:find('%1$s',1,true) and fmt:find('%2$s',1,true)<fmt:find('%1$s',1,true) then return b,a end
  return a,b
 end
end
local function trade(event,a,b)
 if event=='TRADE_SHOW' then
  local id=read(UnitGUID('npc'))
  state.trade=valid('npc',id) and {id=id} or nil
 elseif state.trade then
  local t=state.trade
  if event=='TRADE_CLOSED' then t.closed=GetTime();return end
  if event=='TRADE_ACCEPT_UPDATE' then
   t.idle=nil;t.food=nil;t.gift=nil
   if not (a==1 or a==true) then return end
   local received,gave=false,GetPlayerTradeMoney and GetPlayerTradeMoney()>0
   if GetTradeTargetItemLink and GetTradePlayerItemLink and C_Item and C_Item.GetItemInfoInstant then
    for i=1,6 do
     gave=gave or GetTradePlayerItemLink(i)~=nil
     local link=GetTradeTargetItemLink(i)
     if link then
      received=true
      local _,_,_,_,_,c,s=C_Item.GetItemInfoInstant(link)
      if c==0 and s==5 then t.food=true end
     end
    end
    t.gift=received and not gave
   end
  elseif a and a==ERR_TRADE_COMPLETE then
   state.trade=nil
   if not t.closed or GetTime()-t.closed<2 then
    offer(t.food and enabled[28] and 28 or t.gift and enabled[124] and 124 or 9,byID(t.id),t.id)
   end
  end
 end
end
-- Only player-specific native templates. No guessed item effects, timers,
-- ChatFrame text, other-player notices or retained message contents.
local notices
local function intoxication(text)
 text=read(text)
 if type(text)~='string' or #text>1024 then return end
 if not notices then
  -- GlobalStrings are constant for the lifetime of the UI.
  notices={}
  for i=1,4 do
   local plain=_G['DRUNK_MESSAGE_SELF'..i]
   local item=_G['DRUNK_MESSAGE_ITEM_SELF'..i]
   if type(plain)=='string' and plain~='' then
    if notices[plain]~=nil then notices[plain]=false else notices[plain]=i-1 end
   end
   if type(item)=='string' and item:find('%%[%d%$]*s') then notices[i]=pattern(item) end
  end
 end
 local level=notices[text]
 if level==nil then
  for i=1,4 do
   if notices[i] then
    local link=text:match(notices[i])
    if link and link~='' then
     if level~=nil then return end
     level=i-1
    end
   end
  end
 end
 if not level or level==state.intox then return end
 local prior=state.intox
 state.intox=level
 note('reactIntoxication','observed',prior or 'unknown',level,'localized self / '..(level==0 and 'normal weights' or 'temporary weights'))
 if (prior or 0)==level or state.flight then return end
 if pending and pending.context then cancel() end
 resetClock()
 nextOpportunity=0
 schedule()
end
local function system(text)
 text=read(text)
 if not text then return end
 if text==ERR_USE_LOCKED then experience(807)
 elseif text==ERR_TRADE_COMPLETE then trade('complete',text)
 elseif text==ERR_NEWTAXIPATH then offer(78)
 elseif match(text,NEW_TITLE_EARNED) then offer(92)
 elseif match(text,ERR_QUEST_FAILED_S) and state.timed then
  local title=match(text,ERR_QUEST_FAILED_S)
  if state.timed[title] then state.timed[title]=nil;offer(149) end
 else
  local where=match(text,ERR_ZONE_EXPLORED_XP) or match(text,ERR_ZONE_EXPLORED)
  if where and where==GetZoneText() then observe('outcome','discovery',1);offer(76)
  elseif where and where==GetSubZoneText() then observe('outcome','discovery',1);offer(77)
  elseif state.duel and GetTime()-state.duel<3 then
   local winner,loser=match(text,DUEL_WINNER_KNOCKOUT)
   if not winner then winner,loser=match(text,DUEL_WINNER_RETREAT) end
   if winner and loser then
    if named('player',winner) then offer(enabled[178] and 178 or 18);state.duel=nil
    elseif named('player',loser) then offer(19);state.duel=nil end
   end
  end
 end
end
local function skill(seed)
 local a,b=GetProfessions()
 local snapshot={}
 for _,index in pairs({a,b}) do
  local name,_,rank,cap,_,_,id=GetProfessionInfo(index)
  if name and id and id>0 and rank and cap and cap>0 then
   snapshot[id]=rank
   local old=state.skill and state.skill[id]
   if not seed and state.skill then
    if not old then offer(86)
    elseif rank>old then
     local step=option('Skill',75,10,300)
     if rank==cap then offer(21,nil,nil,20)
     elseif math.floor(rank/step)>math.floor(old/step) then offer(87) end
    end
   end
  end
 end
 state.skill=snapshot
end
local function reputation(id)
 local f=C_Reputation.GetFactionDataByID(id)
 if not f or f.isHeader or not f.reaction or not f.factionID then return end
 local k=f.factionID
 local old=state.standing[k]
 if not old and state.factions>=200 then return end
 if not old then state.factions=state.factions+1 end
 state.standing[k]=f.reaction
 if not old or old>=f.reaction or C_Reputation.IsFactionParagon and C_Reputation.IsFactionParagon(id) then return end
 local friend=C_GossipInfo and C_GossipInfo.GetFriendshipReputation and C_GossipInfo.GetFriendshipReputation(id)
 if friend and friend.friendshipFactionID and friend.friendshipFactionID>0 then return end
 local i=({[6]=94,[7]=95,[8]=23})[f.reaction]
 if i then offer(i) end
end
local function quest(event,id)
 if not id then return end
 local q=C_QuestLog
 if event=='QUEST_ACCEPTED' then
  local tag=q.GetQuestTagInfo and q.GetQuestTagInfo(id)
  local time=q.GetQuestTimeLeftSeconds and q.GetQuestTimeLeftSeconds(id)
  if state.nq>=100 then return end
  if state.quests[id]==nil then state.nq=state.nq+1 end
  local title=time and time>0 and q.GetTitleForQuestID and q.GetTitleForQuestID(id)
  if title then state.timed[title]=true end
  state.quests[id]={tag=tag and tag.tagID,title=title}
 else
  local entry=state.quests[id]
  if entry then
   state.quests[id]=nil;state.nq=state.nq-1
   if entry.title then state.timed[entry.title]=nil end
  end
  if event~='QUEST_TURNED_IN' then return end
  if enabled[20] and env.ForeverAccess then
   local route=env.ForeverAccess.routes[1]
   local ids=route and route.id==249 and route[UnitFactionGroup('player')]
   if ids and id==ids[#ids] then offer(20,nil,nil,45);return end
  end
  if entry and entry.title and enabled[148] then offer(148);return end
  local meta=q.GetQuestTagInfo and q.GetQuestTagInfo(id)
  local tag=entry and entry.tag or meta and meta.tagID
  local t=Enum.QuestTag
  if tag and t then
   if tag==t.Dungeon or tag==t.Heroic then offer(97)
   elseif tag==t.Raid or tag==t.Raid10 or tag==t.Raid25 then offer(98) end
  end
 end
end
local function achievement(id,prior)
 if prior or not id then return end
 local category=GetAchievementCategory and GetAchievementCategory(id)
 if category and GetCategoryInfo then
  for i=1,6 do
   if category==97 and enabled[79] then offer(79,nil,nil,5);return end
   if category==155 and enabled[151] then offer(151,nil,nil,5);return end
   category=select(2,GetCategoryInfo(category))
   if not category or category<1 then break end
  end
 end
 offer(93)
end
local function loot(text)
 text=read(text)
 local link=match(text,LOOT_ITEM_SELF) or match(text,LOOT_ITEM_SELF_MULTIPLE)
 if not link or not link:find('|Hitem:',1,true) then return end
 local quality=C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link) or C_Item.GetItemInfo and select(3,C_Item.GetItemInfo(link))
 if quality and quality>=option('Quality',4,4,5) then
  if quality==5 then offer(90,nil,nil,25) elseif quality==4 then offer(91) end
 end
end
local function mail(event)
 if event=='MAIL_CLOSED' then state.inbox=nil;return end
 local num=GetInboxNumItems()
 if num<1 then return end
 local added=state.inbox and num-state.inbox or 0
 state.inbox=num
 for i=1,math.min(added,10) do
  local kind,_,_,bid,buy,_,_,delay=GetInboxInvoiceInfo(i)
  if kind=='seller' and (not delay or delay==0) and math.max(bid or 0,buy or 0)>=option('Sale',100,10,50000)*10000 then
   offer(119);return
  end
 end
end
local spells={}
local function learn(n,...)
 for i=1,select('#',...) do spells[select(i,...)]=n end
end
learn(88,33388,33391,34090,34091,90265)
learn(183,3561,3562,3563,3565,3566,3567,10059,11416,11417,11418,11419,11420,32271,32272,32266,32267,33690,35715,33691,35717,53140,53142)
learn(184,688,697,712,691,30146)
local function mount(id)
 local m=C_MountJournal
 if not select(11,m.GetMountInfoByID(id)) then return end
 if enabled[89] and not state.many and m.GetMountIDs then
  local found=false
  for _,other in ipairs(m.GetMountIDs()) do
   if other==id then found=true
   elseif select(11,m.GetMountInfoByID(other)) then state.many=true;break end
  end
  if not state.many and found then state.many=true;offer(89,nil,nil,40);return end
 end
 offer(99,nil,nil,5)
end
local function alive()
 if not state.revive or UnitIsDeadOrGhost('player') then return end
 local t=state.revive;state.revive=nil
 if GetTime()-t.at>12 then return record('Expired',t.id) end
 if t.id==136 then offer(136)
 elseif t.guid and t.accepted then offer(2,byID(t.guid),t.guid) end
end
local function resurrect(name)
 local found
 local function check(u)
  if named(u,name) then
   local id=read(UnitGUID(u))
   if valid(u,id) then
    if found and found~=id then found=false;return false end
    found=id
   end
  end
  return true
 end
 if not name or not UnitIsDeadOrGhost('player') then return end
 for _,u in ipairs({'target','focus','mouseover'}) do if not check(u) then return end end
 for i=1,GetNumGroupMembers() do if not check((IsInRaid() and 'raid' or 'party')..i) then return end end
 state.revive=found and {id=2,guid=found,at=GetTime()}
end
local enemyCity={[84]='Alliance',[87]='Alliance',[85]='Horde',[88]='Horde',[1453]='Alliance',[1455]='Alliance',[1454]='Horde',[1456]='Horde'}
local function city()
 local m=currentMap()
 local side=enemyCity[m]
 local faction=UnitFactionGroup('player')
 if m~=state.map and side and (faction=='Horde' or faction=='Alliance') and faction~=side then offer(80) end
 state.map=m
end
local function gossip()
 if not UnitIsFriend('player','npc') then return end
 local guid=read(UnitGUID('npc'))
 local npc=guid and tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))
 if npc==928 and enabled[134] then offer(134)
 elseif npc==10181 or npc==3057 or npc==7999 or npc==7937 then offer(enabled[116] and 116 or 26)
 elseif npc==4949 or npc==29611 or npc==120756 then offer(26) end
end
local function inactive()
 idleTimer=nil
 if not live or state.flight or not state.moved or state.walk or state.idling or state.manual then return end
 local threshold=option('Idle',60,20,600)
 local place=read(GetSubZoneText())
 local function here(n) return area(place,n) end
 local tavern=enabled[27] and inn(place)
 local interior=tavern or IsIndoors and read(IsIndoors())==true
 if tavern then threshold=math.min(threshold,option('Tavern',30,15,600)) end
 local delay=threshold-(GetTime()-state.input)
 if delay>.01 then idleTimer=C_Timer.NewTimer(delay,plan.idle);return end
 state.idling=true
 observe('update','idle')
 if delay < -3 then record('IdleExpired',25,'missed idle window');return end
 if not mood and db('emoteMood') and safe(25,{family='rest',p=7}) and not enabled[25] and not tavern then experience(806) end
 local id
 local map=currentMap()
 if tavern then id=27
 elseif enabled[131] and (here(4761) or here(5111)) then id=131
 elseif enabled[176] and here(2268) then id=176
 elseif enabled[168] and (here(1223) or here(3382)) then id=168
 elseif enabled[182] and (here(640) or CPAPI.IsRetailVersion and here(5501)) then id=182
 elseif enabled[155] and (here(61) or here(445) or here(1765)) then id=155
 elseif enabled[156] and (here(384) or here(467)) then id=156
 elseif enabled[167] and here(4485) then id=167
 elseif enabled[169] and (here(121) or here(492)) then id=169
 elseif enabled[170] and here(4618) then id=170
 elseif enabled[106] and (CPAPI.IsCamelotVersion and here(16615) or CPAPI.IsRetailVersion and here(4412)) then
  id=106
 elseif enabled[107] and percent() and percent()<50 then id=107
 elseif enabled[102] and not interior and (map==27 or map==1426 or CPAPI.IsRetailVersion and map==83) then id=102
 elseif enabled[104] and not interior and (map==71 or map==1446) then id=104
 elseif enabled[171] and GetZonePVPInfo and GetZonePVPInfo()=='hostile' then id=171
 else id=25 end
 offer(id)
end
function plan.idle()
 local ok,err=pcall(inactive)
 if not ok then fault(25,'idle state unavailable',err) end
end
local function activity()
 if not live then return end
 local was=state.idling
 if mood and mood.name=='Bored' then mood=nil end
 state.idling=nil
 if was then observe('activity','resume') end
 if pending and (ambient[pending.id] or book[pending.id].family=='rest') then cancel() end
 state.input=GetTime()
 if was and not state.manual and enabled[109] then offer(109) end
 if not idleTimer and not state.flight and state.moved and not state.walk and not state.manual then
  idleTimer=C_Timer.NewTimer(math.min(option('Idle',60,20,600),option('Tavern',30,15,600)),plan.idle)
 end
end
local function register(names,fn,units)
 for event in names:gmatch('%S+') do
  if not CPAPI.IsEventValid or CPAPI.IsEventValid(event) then
   local ok,r
   if units then ok,r=pcall(F.RegisterUnitEvent,F,event,'player')
   else ok,r=pcall(F.RegisterEvent,F,event) end
   if ok and r~=false then handlers[event]=fn else note('reactRegistration','failed',event) end
  else record('Unavailable',0,event) end
 end
end
local function any(...)
 for i=1,select('#',...) do if enabled[select(i,...)] then return true end end
end
local function clearManaStop()
 local event=state.manaStop
 if event then
  state.manaStop=nil
  if handlers[event] then F:UnregisterEvent(event);handlers[event]=nil end
 end
end
local function afterManaCast(_,unit)
 if unit~='player' or not state.manaStop then return end
 clearManaStop()
 if state.manaLow and manaReading()==true then
  -- Use the normal arbiter, cooldowns and final safety check, even in combat.
  note('reactMana','observed',190,state.manaSource,'cast ended / still low')
  offer(190)
 else
  note('reactMana','cancelled',190,nil,'cast ended / low mana no longer verified')
 end
end
awaitManaStop=function()
 local event=busy(UnitChannelInfo) and 'UNIT_SPELLCAST_CHANNEL_STOP' or 'UNIT_SPELLCAST_STOP'
 if state.manaStop==event then return end
 clearManaStop()
 if not CPAPI.HUDManaEvents then register(event,afterManaCast,true) end
 if CPAPI.HUDManaEvents or handlers[event]==afterManaCast then
  state.manaStop=event
  note('reactMana','deferred',190,state.manaSource,event)
 else note('reactMana','unverified',190,nil,'cast completion unavailable') end
end
local function manaEvent(event,unit,power,low,source)
 if not live or not enabled[190] or unit~='player' then return end
 if event=='UNIT_SPELLCAST_STOP' or event=='UNIT_SPELLCAST_CHANNEL_STOP' then
  if state.manaStop==event then afterManaCast(event,unit) end
  return
 end
 if event~='UNIT_DISPLAYPOWER' and read(power)~='MANA' then return end
 local previous=state.manaLow
 low,source=manaReading(low,source)
 if low~=true or event=='UNIT_DISPLAYPOWER' then
  clearManaStop()
  if pending and pending.id==190 then cancel() end
 end
 if low==previous and source==state.manaSource then return end
 state.manaLow,state.manaSource=low,source
 if previous==false and low==true and event~='UNIT_DISPLAYPOWER' then
  note('reactMana','observed',190,source,'entered low mana')
  offer(190)
 elseif low~=previous or low==nil then
  note('reactMana',low==nil and 'unverified' or 'observed',190,source,
   low==nil and 'no readable active mana' or low and 'low baseline' or 'armed')
 end
end
local function receiveMana(...)
 local ok,err=pcall(manaEvent,...)
 if not ok then clearManaStop();state.manaLow=nil;fault(190,'mana observation',err) end
end
local function bindMana()
 -- Transfer a pending stop along with the power listener on HUD changes.
 local stop=state.manaStop
 if stop and CPAPI.HUDManaEvents and handlers[stop] then
  F:UnregisterEvent(stop);handlers[stop]=nil
 elseif stop and not CPAPI.HUDManaEvents and not handlers[stop] then
  register(stop,afterManaCast,true)
 end
 -- When the Bar module is absent or HUD disabled, use this same adapter on F.
 if CPAPI.HUDManaEvents then
  for _,event in ipairs({'UNIT_POWER_UPDATE','UNIT_MAXPOWER','UNIT_DISPLAYPOWER'}) do
   if handlers[event] then F:UnregisterEvent(event);handlers[event]=nil end
  end
 else
  register('UNIT_POWER_UPDATE UNIT_MAXPOWER UNIT_DISPLAYPOWER',receiveMana,true)
 end
end
local function unarm()
 live=false
 if CPAPI.ManaExpression==receiveMana then CPAPI.ManaExpression,CPAPI.BindManaExpression=nil,nil end
 cancel()
 if spontaneous then spontaneous:Cancel();spontaneous=nil end
 if idleTimer then idleTimer:Cancel();idleTimer=nil end
 if cleanup then cleanup:Cancel();cleanup=nil end
 if CPAPI.EmoteActivity==activity then CPAPI.EmoteActivity=nil end
 if F then F:UnregisterAllEvents() end
 wipe(handlers)
 state={}
end
local hooked=false
local function observeRevive()
 if not hooksecurefunc or hooked then return end
 hooked=true
 if AcceptResurrect then hooksecurefunc('AcceptResurrect',function()
  if live and state.revive and state.revive.id==2 then state.revive.accepted=true;state.revive.at=GetTime() end
 end) end
 if RetrieveCorpse then hooksecurefunc('RetrieveCorpse',function()
  if live and enabled[136] and UnitIsDeadOrGhost('player') then state.revive={id=136,at=GetTime()} end
 end) end
end
-- Only use a distinct text token. The SLEEP animation changes posture.
local function rested(prime)
 local ok,a=pcall(C_UnitAuras.GetPlayerAuraBySpellID,429959)
 if not ok or (issecretvalue and issecretvalue(a)) then state.bagReady=nil;return end
 local n=a and read(a.applications)
 local expires=a and read(a.expirationTime)
 if a and (not n or not expires) then state.bagReady=nil;return end
 local gained=a and state.bagReady and not prime and (not state.bagCount or n>state.bagCount or expires>state.bagEnd+0.15)
 state.bagCount,state.bagEnd,state.bagReady=n,expires,true
 if not gained or not live or not db('immersiveEmotes') or not db('emoteSpontaneous') then return end
 local i=1
 while _G['EMOTE'..i..'_TOKEN'] and i<=1024 do
  local token=_G['EMOTE'..i..'_TOKEN']
  if token=='ZZZ' or (token=='SNORE' and _G['EMOTE'..i..'_CMD1']=='/zzz') then
   if UnitAffectingCombat('player') or InCombatLockdown() or state.sending or busy(UnitCastingInfo) or busy(UnitChannelInfo) then
    note('wellRested','restricted',n,token);return
   end
   state.sending=true
   local sent,r=pcall(C_ChatInfo.PerformEmote,token,nil,true)
   state.sending=nil
   note('wellRested',sent and read(r)~=false and 'unverified' or 'rejected',n,token,'animation unavailable')
   return
  end
  i=i+1
 end
 note('wellRested','unavailable',n,nil,'no independent ZZZ command')
end
local function initialize(previous)
 local reaction,rest=false,false
 for id in pairs(enabled) do
  local b=book[id]
  if b.family=='response' then reaction=true end
  if b.family=='rest' then rest=true end
 end
 state={level=UnitLevel('player'),standing={},factions=0,quests={},nq=0,timed={}}
 if previous then
  for _,k in ipairs({'manual','interacting','fishing','check','moved','input','walk','travel','idling','previous','peace','boss','due','baseMin','baseMax','flight'}) do state[k]=previous[k] end
 end
 if enabled[190] then
  CPAPI.ManaExpression,CPAPI.BindManaExpression=receiveMana,bindMana
  bindMana()
  receiveMana('UNIT_DISPLAYPOWER','player')
 end
 -- Start a quiet period at initialization without inventing movement.
 state.input=state.input or GetTime()
 if db('emoteSpontaneous') and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
  rested(true)
  register('UNIT_AURA',function() rested(false) end,true)
 end
 state.trackIntox=controls.registry('emoteIntoxication') and db('emoteSpontaneous')
 if previous and state.trackIntox and previous.traits and previous.traits.scope==plan.character() then state.intox=previous.intox end
 if previous and previous.intox and previous.intox>0 and not state.intox and not state.flight then
  state.due=nil;nextOpportunity=0
 end
 if not previous then nextOpportunity=0 end
 note('reactIntoxication','unverified',state.intox or 'unknown',state.trackIntox,
  state.trackIntox and 'self notices only / no level query' or 'inactive / normal weights')
 expire()
 local taxiOn=db('emoteSpontaneous') and db('emoteTaxi')
 if reaction or rest or db('emoteMood') and db('emoteSpontaneous') or environmental() or taxiOn then register('CHAT_MSG_TEXT_EMOTE',function(_,...) social(...) end) end
 local moodOn=db('emoteMood')
 local rememberPlaces=controls.registry('emoteMemory')
 local energy=controls.registry('emoteRhythm')
 observe('start',previous and previous.traits)
 if moodOn or rememberPlaces or energy then
  register('PLAYER_DEAD',function()
   observe('outcome','dead',-1)
   if energy then observe('activity','dead') end
   if moodOn then failure(801) end
  end)
 end
 if energy or rememberPlaces then register('PLAYER_UPDATE_RESTING',function()observe('update','resting')end) end
 if environmental() and controls.registry('emoteAdapt') and db('emoteWeather') then
  register('WEATHER_CHANGED',function()observe('update','weather')end)
 end
 if taxiOn or energy or rememberPlaces then
  local lastTaxi=read(UnitOnTaxi('player'))
  local function transport()
   local on=read(UnitOnTaxi('player'))
   if on==lastTaxi then return end
   lastTaxi=on
   if taxiOn then plan.transit() else observe('update','transport') end
  end
  register('PLAYER_CONTROL_LOST PLAYER_CONTROL_GAINED PLAYER_MOUNT_DISPLAY_CHANGED',transport)
  register('UNIT_FLAGS',transport,true)
 end
 if ridingTaxi()~=not not state.flight then plan.transit() else schedule() end
 local ambientOn=taxiOn or environmental() or moodOn and db('emoteSpontaneous') and (db('emotePositive') or db('emoteNegative'))
 if rest or enabled[11] or ambientOn or energy then
  CPAPI.EmoteActivity=activity
  if state.input and state.moved and not state.flight and not state.manual and not state.idling then
   idleTimer=C_Timer.NewTimer(.1,plan.idle)
  end
  register('PLAYER_STARTED_MOVING PLAYER_STOPPED_MOVING PLAYER_STARTED_TURNING PLAYER_STARTED_LOOKING GLOBAL_MOUSE_DOWN PLAYER_TARGET_CHANGED PLAYER_INTERACTION_MANAGER_FRAME_SHOW PLAYER_INTERACTION_MANAGER_FRAME_HIDE',function(e)
   if e=='PLAYER_STARTED_MOVING' then state.walk=GetTime();state.moved=true;state.manual=nil
   elseif e=='PLAYER_STOPPED_MOVING' then
    state.moved=true;state.manual=nil;state.fishing=nil
    local start=state.walk
    state.walk=nil
    if start and moodOn and read(UnitIsAFK('player'))==false then
     state.travel=(state.travel or 0)+math.min(300,GetTime()-start)
     if state.travel>=1800 then experience(804);state.travel=0 end
    end
   elseif e=='PLAYER_INTERACTION_MANAGER_FRAME_SHOW' then state.interacting=true
   elseif e=='PLAYER_INTERACTION_MANAGER_FRAME_HIDE' then state.interacting=nil end
   activity()
   if energy and (e=='PLAYER_STARTED_MOVING' or e=='PLAYER_STOPPED_MOVING' or e=='PLAYER_INTERACTION_MANAGER_FRAME_SHOW' or e=='PLAYER_INTERACTION_MANAGER_FRAME_HIDE') then observe('activity',e) end
  end)
  register('PLAYER_FLAGS_CHANGED',function(_,u)
   if u~='player' then return end
   local on=read(UnitIsAFK('player'))
   if on==nil then return end
   if on and state.afk==false then offer(29)
   elseif not on and state.afk then state.idling=nil;activity() end
   if state.afk~=on then observe('update','afk') end
   state.afk=on
  end)
  state.afk=read(UnitIsAFK('player'))
 elseif rememberPlaces then
  register('PLAYER_FLAGS_CHANGED',function(_,u)if u=='player' then observe('update','afk') end end)
 end
 if any(2,136) then
  observeRevive()
  register('RESURRECT_REQUEST',function(_,name) resurrect(read(name)) end)
  register('PLAYER_ALIVE PLAYER_UNGHOST',alive)
 end
 if any(9,124,28) then register('TRADE_SHOW TRADE_ACCEPT_UPDATE TRADE_CLOSED',trade) end
 if any(50,51,52,53,56,57) or ambientOn then
  state.group=roster()
  register('GROUP_JOINED GROUP_LEFT READY_CHECK READY_CHECK_CONFIRM READY_CHECK_FINISHED',group)
 end
 if enabled[54] then
  register('GUILD_INVITE_REQUEST',function(_,_,guild) if not IsInGuild() then state.guild=read(guild) end end)
  register('PLAYER_GUILD_UPDATE',function()
   if state.guild and GetGuildInfo('player')==state.guild then state.guild=nil;offer(54) end
  end)
 end
 if (rememberPlaces or any(30,31,75,24,71,72,73)) and C_PvP and C_PvP.GetActiveMatchState and Enum.PvPMatchState then
  local m=C_PvP.GetActiveMatchState()
  state.match=m
  state.prep=m==Enum.PvPMatchState.StartUp or m==Enum.PvPMatchState.Waiting
  state.started=m==Enum.PvPMatchState.Engaged or m==Enum.PvPMatchState.PostRound
  register('PVP_MATCH_STATE_CHANGED PVP_MATCH_ACTIVE PVP_MATCH_COMPLETE',pvp)
 end
 if enabled[69] then register('DUEL_REQUESTED',function(_,name) if read(name) and not named('player',name) then offer(69) end end) end
 if any(18,19,178) then register('DUEL_FINISHED',function() state.duel=GetTime() end) end
 local messages=rememberPlaces or moodOn or any(18,19,178,9,28,124,76,77,78,92,149)
 if messages or state.trackIntox then
  register('CHAT_MSG_SYSTEM',function(_,s)
   if state.trackIntox then intoxication(s) end
   if messages then system(s) end
  end)
 end
 if messages then
  register('UI_INFO_MESSAGE UI_ERROR_MESSAGE',function(_,_,s)system(s) end)
 end
 if any(62,63,64,132,133,187) or rememberPlaces or moodOn or ambientOn then register('ENCOUNTER_START ENCOUNTER_END',encounter) end
 if rememberPlaces or any(15,16,164,165) then register('LFG_COMPLETION_REWARD CHALLENGE_MODE_COMPLETED',encounter) end
 if energy or rememberPlaces or any(66,179) or environmental() and db('emoteActivity') then
  register('PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED',combat)
  if enabled[66] then register('UNIT_HEALTH',combat,true) end
 end
 if any(14,22) then register('PLAYER_LEVEL_UP',function(_,n)level(n)end) end
 if any(20,97,98,148,149) and C_QuestLog then
  register('QUEST_ACCEPTED QUEST_TURNED_IN QUEST_REMOVED',quest)
  if C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
   for i=1,math.min(100,C_QuestLog.GetNumQuestLogEntries()) do
    local entry=C_QuestLog.GetInfo(i)
    if entry and not entry.isHeader and entry.questID then quest('QUEST_ACCEPTED',entry.questID) end
   end
  end
 end
 if any(21,86,87) and GetProfessions and GetProfessionInfo then
  skill(true);register('SKILL_LINES_CHANGED',function()skill(false)end)
 end
 if any(23,94,95) and C_Reputation and C_Reputation.GetFactionDataByID then
  register('FACTION_STANDING_CHANGED',function(_,id) reputation(id) end)
  if C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
   for i=1,math.min(200,C_Reputation.GetNumFactions()) do
    local f=C_Reputation.GetFactionDataByIndex(i)
    if f and f.factionID and f.factionID>0 and f.reaction and not f.isHeader then state.standing[f.factionID]=f.reaction;state.factions=state.factions+1 end
   end
  end
 end
 if any(79,93,151) then register('ACHIEVEMENT_EARNED',function(_,...)achievement(...)end) end
 if any(89,99) and C_MountJournal then register('NEW_MOUNT_ADDED',function(_,id) mount(id) end) end
 if any(90,91) then register('CHAT_MSG_LOOT',function(_,text) loot(text) end) end
 if enabled[100] and C_PetJournal then register('NEW_PET_ADDED',function(_,id)
  if id and C_PetJournal.GetPetInfoByPetID(id) then offer(100) end
 end) end
 if enabled[101] and PlayerHasToy then register('NEW_TOY_ADDED',function(_,id) if id and PlayerHasToy(id) then offer(101) end end) end
 if enabled[189] and UnitHonorLevel then
  state.honor=UnitHonorLevel('player')
  register('HONOR_LEVEL_UPDATE',function(_,higher)
   local n=UnitHonorLevel('player')
   if higher and state.honor and n>state.honor then offer(189) end
   state.honor=n
  end)
 end
 if any(88,183,184) then
  register('LEARNED_SPELL_IN_SKILL_LINE',function(_,id,_,perk)
   local k=spells[id]
   if k and not perk and (IsPlayerSpell and IsPlayerSpell(id) or IsSpellKnown and IsSpellKnown(id)) then offer(k) end
  end)
 end
 if enabled[80] then state.map=currentMap() end
 if enabled[80] or environmental() or rememberPlaces or energy then
  register((environmental() or rememberPlaces or energy) and 'ZONE_CHANGED_NEW_AREA ZONE_CHANGED ZONE_CHANGED_INDOORS' or 'ZONE_CHANGED_NEW_AREA',function(event)
   state.geography=nil
   observe('update','zone')
   if environmental() then
    if pending and ambient[pending.id] then cancel() end
    record('Location',0,event)
   end
   if enabled[80] and event=='ZONE_CHANGED_NEW_AREA' then city() end
  end)
 end
 if any(26,116,134) then register('GOSSIP_SHOW',gossip) end
 if any(114,115) and C_Trainer and Enum.TrainerType then
  register('TRAINER_SHOW',function()
   local trainer=C_Trainer.GetTrainerType()
   if trainer==Enum.TrainerType.Tradeskills then offer(115)
   elseif trainer==Enum.TrainerType.General then offer(114) end
  end)
 end
 if enabled[119] and GetInboxInvoiceInfo then register('MAIL_CLOSED MAIL_INBOX_UPDATE',mail) end
 if any(120,121) then
  register('TRADE_SKILL_ITEM_CRAFTED_RESULT',function(_,data)
   if data and data.itemID and data.itemGUID and (data.quantity or 0)>0 and not data.isEnchant then
    local quality=select(3,C_Item.GetItemInfo(data.itemID))
    if quality==4 then offer(120) elseif quality==5 then offer(121,nil,nil,30) end
   end
  end)
 end
 if enabled[122] and C_TradeSkillUI then
  register('NEW_RECIPE_LEARNED',function(_,id)
   local recipe=C_TradeSkillUI.GetRecipeInfo(id)
   if recipe and recipe.learned then offer(122) end
  end)
 end
 if any(179,180) or rest or ambientOn then
  register('UNIT_SPELLCAST_SUCCEEDED',function(_,_,_,id)
   id=read(id)
   if not id then return end
   if state.combat and enabled[179] and (id==1856 or id==1857 or id==26889) then state.vanish=GetTime()
   elseif enabled[180] and id==1515 then state.tame=GetTime()
   elseif rest or ambientOn then
    state.input=GetTime()
    if not state.flight then state.manual='spell' end
    if pending and (ambient[pending.id] or book[pending.id].family=='rest') then cancel() end
   end
  end,true)
 end
 if enabled[180] then
  state.pet=read(UnitGUID('pet'))
  register('UNIT_PET',function(_,u)
   if u=='player' then
    local nextPet=read(UnitGUID('pet'))
    if nextPet and state.tame and GetTime()-state.tame<3 and nextPet~=state.pet then offer(180);state.tame=nil end
    state.pet=nextPet
   end
  end)
 end
 if enabled[190] then
  -- Invalidate speech queued for the previous life or power profile.
  local function reset(old)
   return function(event,unit,...)
    if event~='PLAYER_SPECIALIZATION_CHANGED' or unit=='player' or not unit then
     if pending and pending.id==190 then cancel() end
     clearManaStop()
     state.manaLow,state.manaSource=nil,nil
     if event~='PLAYER_DEAD' then receiveMana('UNIT_DISPLAYPOWER','player') end
    end
    if old then return old(event,unit,...) end
   end
  end
  for _,event in ipairs({'PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_SPECIALIZATION_CHANGED','ACTIVE_TALENT_GROUP_CHANGED'}) do
   if handlers[event] then handlers[event]=reset(handlers[event])
   elseif CPAPI.IsEventValid(event) then register(event,reset()) end
  end
 end
end
local function configure(_,reason)
 local previous=live and not reason and state
 if previous and not spontaneous then previous.due=nil end
 observe('store',false)
 unarm();wipe(enabled)
 local n=0
 if not db('immersiveEmotes') then plan.character().away=nil end
 if not db('immersiveEmotes') or not db('emoteMood') then mood=nil;plan.character().reload=nil end
 if db('immersiveEmotes') then
  for id,x in pairs(book) do
   if controls.enabled(id,x) then enabled[id]=true;n=n+1 end
  end
 end
 if n>0 or db('immersiveEmotes') and (environmental() or db('emoteTaxi') and db('emoteSpontaneous')) then
  register('PLAYER_ENTERING_WORLD PLAYER_LEAVING_WORLD PLAYER_LOGOUT',function()end)
  if reason~='PLAYER_LEAVING_WORLD' and IsPlayerInWorld() then
   live=true
   local ok,err=pcall(initialize,previous)
   if not ok then fault(0,'profile initialization',err) end
  end
 end
 if plan.refresh then plan.refresh() end
 note('reactConfig','observed',n,live,reason or 'preferences')
end
F:SetScript('OnEvent',function(_,event,...)
 if event=='PLAYER_LOGOUT' then
  observe('store',true)
  -- A loading boundary can dismantle the runtime before PLAYER_LOGOUT.
  if not live and db('immersiveEmotes') and controls.registry('emoteRhythm') then
   plan.character().away=GetServerTime()
  end
  temperature();plan.character().reload=mood
  unarm();wipe(people);wipe(families);wipe(last);wipe(history.round);wipe(history.recent);players=0;nextAt=0;nextOpportunity=0
  note('reactCleanup','observed',0,not alarm and not idleTimer and not cleanup and not spontaneous,'logout')
 elseif event=='PLAYER_ENTERING_WORLD' or event=='PLAYER_LEAVING_WORLD' then
  if event=='PLAYER_ENTERING_WORLD' then
   local initial,reloading=...
   local saved=plan.character().reload
   plan.character().reload=nil
   if initial then mood=nil end
   if reloading and not initial and type(saved)=='table' and type(saved.id)=='number' and feelings[saved.id]
    and saved.name==feelings[saved.id][1] and type(saved.at)=='number' and type(saved.duration)=='number'
    and saved.duration>=60 and saved.duration<=1800 and saved.untilTime==saved.at+saved.duration then
    saved.rank=feelings[saved.id][2];mood=saved;temperature()
   end
  end
  configure(nil,event)
  if event=='PLAYER_ENTERING_WORLD' then observe('login',...) end
 elseif live and handlers[event] then
  local ok,err=pcall(handlers[event],event,...)
  if not ok then fault(event,'native state unavailable',err) end
 end
end)
local function settings()if not controls.editing then configure() end end
controls.changed=settings
for key in pairs(plan.settings) do db:RegisterCallback('Settings/'..key,settings) end
db:RegisterCallback('Settings/emoteCharacter',function()
 cancel()
 note('reactPersonality','observed',plan.personality('emoteCharacter'),nil,'character preference')
end)
db:RegisterCallback('OnDataLoaded',function()
 plan.migrate();settings()
 note('reactPreferences','observed',controls.value('emoteMin'),controls.value('emoteMax'),
  'legacy gates retained / mood '..controls.value('emoteMoodMinutes')..' / social '..controls.value('emoteSocial'))
end)
-- Snapshot wording only. Browsing history must never drive an expression.
plan.chronicleRegion=region
plan.chronicleInn=inn
plan.chronicleMatch=match
function plan.chronicleVictory()
 -- Only a recurring world victory. Death and match outcomes already have owners.
 -- Associate the place, never an identity. No offer or directed action.
 if live and identity.chronicleOwner() then observe('outcome','returnVictory',1) end
end
function plan.chronicleRelief(helped)
 -- Use only the existing place memory and mood. No directed offer or gratitude.
 if not live or not identity.chronicleOwner() or not enabled[66] or state.combat or read(UnitIsDeadOrGhost('player'))~=false
  or read(UnitAffectingCombat('player'))~=false or busy(UnitCastingInfo) or busy(UnitChannelInfo) or CPAPI.FishingLootActive then return end
 observe('outcome',helped and 'aided' or 'survived',1)
 experience(66)
end
function plan.chronicleVoice()
 local s=identity.chronicleOwner()
 local habit
 for i,h in ipairs(controls.habits) do
  if controls.selected(i) then habit=h[1];break end
 end
 return mood and mood.untilTime>GetServerTime() and mood.name or nil,habit,s and s.returning or nil
end
plan.enabled=enabled
settings()
