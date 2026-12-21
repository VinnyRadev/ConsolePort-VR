-- Adventure owns the view. Only verified observations enter this character's diary.
local env=CPAPI.GetEnv(...)
local C={};env.Adventure.Chronicle=C
local plan=env.EmotePlan
local F=CreateFrame('Frame')
local handlers,reported={},{}
local store,session,live
local floor,min,max=math.floor,math.min,math.max
local channels={Book='Panel',Layout='View',Turn='View',Chapter='View',Contents='View',Search='View',History='Save',Clock='Day',Config='Init',Story='View',Repeat='Limit'}
local function note(stage,phase,expected,actual,reason)
 local k=stage..phase..(reason or '')
 local n=(reported[k] or 0)+1
 reported[k]=n
 if n~=1 and n%128~=0 and phase~='restored' then return end
 if CPAPI.JournalCheckpoint then
  local group=channels[stage] or stage
  pcall(CPAPI.JournalCheckpoint,'diary'..group,phase,expected,actual,stage..' '..(reason or '')..' #'..n)
 end
end
C.Note=note
local function public(v)
 if issecretvalue and issecretvalue(v) then return nil end
 return v
end
local function read(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b,c,d,e,f,g,h=pcall(fn,...)
 if not ok then note('Source','unverified',nil,nil,'native read');return nil end
 return public(a),public(b),public(c),public(d),public(e),public(f),public(g),public(h)
end
local function clean(v)
 if type(public(v))~='string' or v=='' then return nil end
 v=v:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('[|%z\1-\31\127]',' ')
 if #v>144 then v=v:sub(1,144):gsub('[\192-\255][\128-\191]*$','') end
 return v
end
local function positive(n) return type(public(n))=='number' and n>0 and n or nil end
local function now() return read(GetServerTime) or time() end
local function clock()
 local t=read(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime)
 if t and t.year and t.month and t.monthDay then
  return ('%04d-%02d-%02d'):format(t.year,t.month,t.monthDay),('%02d:%02d'):format(t.hour or 0,t.minute or 0)
 end
 note('Clock','unverified',nil,nil,'realm calendar missing / local clock')
 return date('%Y-%m-%d',now()),date('%H:%M',now()),true
end
C.Clock=clock
local function place()
 return clean(read(GetRealZoneText)) or clean(read(GetZoneText)),clean(read(GetSubZoneText))
end
local function bump(t,k,n)
 t[k]=(t[k] or 0)+(n or 1)
 return t[k]
end
local function count(d,key,n)
 session.changes=(session.changes or 0)+1
 bump(store.total,key,n)
 return bump(d.s,key,n)
end
local function addKey(t,k,cap)
 if not k or t[k] then return false end
 if (t[0] or 0)>=cap then return nil end
 t[k]=true;bump(t,0)
 return true
end
local function distinct(d,k,key,limit)
 d[k]=d[k] or {}
 local ok=addKey(d[k],key,limit)
 if ok==nil then d.partial=true;note('Limit','incomplete',limit,nil,k) end
 return ok
end
local function identity()
 -- Keep the original class, race and faction indexes in schema 1.
 local v={[2]=clean(read(UnitClass,'player')),[3]=clean(read(UnitRace,'player')),[4]=clean(read(UnitFactionGroup,'player'))}
 local spec=read(GetSpecialization)
 if spec then local _,name=read(GetSpecializationInfo,spec);v.spec=clean(name) end
 local plan=env.EmotePlan
 if plan then
  local mood,habit,back=read(plan.chronicleVoice)
  v.expression=clean(read(plan.personality,'emoteCharacter'))
  v.habit=clean(habit);v.mood=clean(mood);v.returning=back==true or nil
 end
 return v
end
local function anchor()
 local zone,sub=place()
 local name,kind,_,diff,_,_,_,id=read(GetInstanceInfo)
 return {zone=zone,sub=sub,instance=kind,name=clean(name),diff=clean(diff),id=id,
  lvl=positive(read(UnitLevel,'player')),taxi=read(UnitOnTaxi,'player'),rest=read(IsResting)}
end
local function zone(d,z)
 if distinct(d,'zones',z,96) then count(d,'zones') end
end
local function first(key,day,title,id,icon)
 if not store.first[key] then store.first[key]={day.key,title,id,icon} end
end
-- Only the active day needs hash lookup for unique opponents. Seal the
-- previous day's counts losslessly, without walking all chapters at login.
local function seal(d)
 if type(d)~='table' or type(d.common)~='table' or d.visitsPacked then return end
 local t={}
 for k,n in pairs(d.common) do
  if k~=0 then
   if type(k)~='string' or type(n)~='number' or n<1 or n%1~=0 then return end
   t[#t+1]=#k..':'..k..n..';'
  end
 end
 if #t~=d.common[0] then return end
 d.visitsPacked=table.concat(t);d.common=nil
end
local function unseal(d)
 local text=d.visitsPacked
 if not text then return end
 local counts,at={[0]=0},1
 while at<=#text do
  local n,i=text:match('^(%d+):()',at)
  if not n then return false end
  local key=text:sub(i,i+n-1)
  local v,nextAt=text:match('^(%d+);()',i+n)
  if not v or counts[key] then return false end
  counts[key]=tonumber(v);bump(counts,0);at=nextAt
 end
 d.common=counts;d.visitsPacked=nil
 return true
end
local function openDay(previous)
 local key,stamp,localDate=clock()
 local d=store.days[key]
 if session.day~=key and session.active then seal(session.active) end
 if type(d)=='table' then
  if d.events==nil then d.events={} end
  if d.voice==nil then d.voice={} end
  if d.key==nil then d.key=key end
 end
 if d and (type(d)~='table' or type(d.s)~='table' or type(d.events)~='table' or type(d.voice)~='table' or d.key~=key) then
  note('Save','failed',nil,nil,'invalid chapter preserved');error('Invalid Chronicle chapter')
 end
 if not d then
  local a=session.start
  local initial=session.startDay==key
  local departure=initial and a or previous or session.here
  local sex=read(UnitSex,'player')
  d={key=key,s={},events={},voice=identity(),sex=(sex==2 or sex==3) and sex or nil,localDate=localDate,from=departure.zone,
    start=departure.lvl,hero=clean(read(UnitName or UnitFullName,"player"))}
  store.days[key]=d
  count(d,'days')
  first('adventure',d,d.from)
  if d.start then first('level',d,'Level '..d.start) end
  zone(d,d.from)
  if initial and a.name and (a.instance=='raid' or a.instance=='party') then d.beganInside=a.name end
  note('Day',store.days[key]==d and 'observed' or 'mismatch',store.total.days,#d.events,'created')
 end
 if session.day~=key then
  session.day=key;session.last=nil
  note('Clock','observed',nil,nil,'date rollover')
 end
 session.active=d
 d.to=session.here.zone or d.to
 d.finish=session.here.lvl or d.finish or d.start
 zone(d,d.to)
 return d,stamp
end
local function duplicate(k,token,seconds)
 local key=k..tostring(token)
 local at=now()
 local n=session.once[key]
 if n and at>=n and at-n<seconds then note('Repeat','observed',nil,nil,k);return true end
 local i=session.next%96+1
 session.next=i
 local old=session.fifo[i]
 if old and session.once[old[1]]==old[2] then session.once[old[1]]=nil end
 session.fifo[i]={key,at};session.once[key]=at
end
-- Per-day detail budget. Keep important events ahead of ordinary names.
local function changedHistory()
 local p=env.Adventure.Plan
 if p and p.HistoryChanged then p.HistoryChanged() end
end
local function detail(d,stamp,k,title,id,icon,priority)
 local list=d.events
 if k=='gear' or k=='appearance' then priority=1
 elseif k=='goal' or k=='boss' or k=='dungeon' or k=='raid' or k=='levels' then priority=math.max(priority or 0,3) end
 local row={stamp,k,title,id,icon,priority}
 if #list>=24 then
  local at,lowest=nil,priority or 0
  for i,v in ipairs(list) do
   if (v[6] or 0)<lowest then at,lowest=i,v[6] or 0 end
  end
  d.fold=(d.fold or 0)+1
  note('Limit','observed',24,d.fold,'details summarized')
  if not at then return end
  table.remove(list,at)
 end
 list[#list+1]=row
 changedHistory()
 return row
end
local function record(k,title,id,icon,priority,n)
 local d,stamp=openDay()
 local total=count(d,k,n)
 if priority and priority>=2 then first(k,d,title,id,icon) end
 local r
 if title then r=detail(d,stamp,k,clean(title),id,icon,priority) end
 note('Event',d.s[k]==total and 'observed' or 'mismatch',nil,total,'daily total')
 return d,r
end
local function active()
 local s=session
 if not s or not live then return end
 local t=now()
 if read(UnitIsAFK,'player') or s.paused then s.last=nil;return end
 local gap=s.last and t-s.last
 if gap and gap>0 and gap<=120 and s.active and s.active.key==clock() then count(s.active,'seconds',gap) end
 s.last=t
end
local function location()
 local old=session.here
 local a=anchor()
 session.here=a
 if not a.zone then return end
 local changed=a.zone~=old.zone or a.instance~=old.instance or a.id~=old.id
 local district=a.sub and a.sub~=a.zone and a.sub~=old.sub
 if old.zone and changed then
  local d,stamp=openDay(old)
  if not duplicate('route',a.zone,90) then
   count(d,'journeys')
   detail(d,stamp,'journeys',old.zone..' → '..a.zone)
  end
  if (a.instance=='raid' or a.instance=='party') and a.name then
   record('visits',a.name..(a.diff and ' · '..a.diff or ''),a.id,134269,1)
  end
 end
 if a.taxi~=nil and old.taxi~=nil and a.taxi~=old.taxi then
  record(a.taxi and 'flight' or 'landed',a.sub or a.zone,nil,132057,1)
 end
 if a.rest and not old.rest then
  local home=read(GetBindLocation)
  local inn=home and (home==a.sub or home==a.zone)
  local tavern=read(plan and plan.chronicleInn,a.sub)
  if (a.sub or a.zone) and not duplicate('rest',a.sub or a.zone,300) then
   local d=record(tavern and 'inn' or inn and 'home' or 'rest',a.sub or a.zone,nil,134414,1)
   if tavern and inn then count(d,'home') end
  end
 end
 if changed or district then
  local map=read(C_Map and C_Map.GetBestMapForUnit,'player')
  local root,kindID=read(plan and plan.chronicleRegion,map)
  local home=map and read(plan and plan.isHomeland,root or map)
  local capital=kindID==13 or read(IsInCapitalCity)
  local kind=capital and 'city' or home and 'homeland' or 'places'
  local sub=district and not changed
  local label=sub and (a.zone..' · '..a.sub) or a.zone
  local key=(map or '')..'/'..label
  local prior=store.places[key]
  if not prior then
   if (store.places[0] or 0)<1536 then
    store.places[key]=now();bump(store.places,0)
    record(kind,label,map,134269,sub and 0 or 1)
   else note('Limit','incomplete',1536,nil,'place index') end
  else
   if now()-prior>30*86400 then record('returning',label,map,134269,1) end
   store.places[key]=now()
  end
 end
 if session.active and session.day==clock() then session.active.to=a.zone;zone(session.active,a.zone) end
end
local function bind(keys,fn)
 for k in keys:gmatch('%S+') do handlers[k]=fn end
end
bind('ZONE_CHANGED ZONE_CHANGED_NEW_AREA ZONE_CHANGED_INDOORS PLAYER_UPDATE_RESTING PLAYER_CONTROL_GAINED PLAYER_CONTROL_LOST',location)
bind('PLAYER_FLAGS_CHANGED',function(_,unit)
 if public(unit)=='player' then session.paused=read(UnitIsAFK,'player');session.last=nil end
end)
bind('PLAYER_STARTED_MOVING PLAYER_STOPPED_MOVING PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED',function()end)
local function npc()
 local a=session.here
 return a.name and (a.instance=='raid' or a.instance=='party') and (' · '..a.name..(a.diff and ' · '..a.diff or '')) or ''
end
local function instance()
 local a=session.here
 if (a.instance=='party' or a.instance=='raid') and a.name and not duplicate('complete',a.name,30) then
  record(a.instance=='party' and 'dungeon' or 'raid',a.name..(a.diff and ' · '..a.diff or ''),a.id,136106,3)
 end
end
bind('LFG_COMPLETION_REWARD CHALLENGE_MODE_COMPLETED',instance)
bind('ENCOUNTER_END BOSS_KILL',function(event,id,name,difficulty,size,success)
 if not positive(id) or not clean(name) then return end
 if event=='ENCOUNTER_END' and public(success)~=1 and public(success)~=true then
  if public(success)==0 or public(success)==false then
   local _,row=record('wipe',name..npc(),id,nil,2)
   if row then row[9]={role=read(UnitGroupRolesAssigned,'player'),group=read(GetNumGroupMembers)} end
  end
  return
 end
 if CPAPI.EncounterProgress and not CPAPI.EncounterProgress.Claim('story',event,id,name,difficulty,size,success) then return end
 if duplicate('boss',id,12) then return end
 local d,row=record('boss',name..npc(),id,134400,2)
 if row then
  local role=read(UnitGroupRolesAssigned,'player')
  local count=read(GetNumGroupMembers)
  local elapsed=session.encounter==id and session.fightAt and now()-session.fightAt
  row[9]={role=role~='NONE' and role or nil,group=count and count>1 and count or nil,
   duration=elapsed and elapsed>=1 and elapsed<3600 and elapsed or nil,
   voice=env.EmotePlan and read(env.EmotePlan.personality,'emoteCharacter')}
 end
 local k=session.here.instance
 local p=env.Adventure.Plan
 if row and p and p.Witnesses and not pcall(p.Witnesses,d,row,k) then note('Limit','failed',nil,nil,'group evidence') end
 if k=='party' or k=='raid' then first(k..'Boss',d,name,id,134400) end
end)
bind('PLAYER_LEVEL_UP',function(_,n)
 n=positive(n)
 if not n or not session.here.lvl or n<=session.here.lvl then return end
 local old=session.here.lvl;session.here.lvl=n
 local d=record('levels','Level '..n,nil,136048,3,n-old)
 if n==read(GetMaxLevelForPlayerExpansion) then first('maximum',d,'Level '..n);count(d,'maximum') end
end)
-- Only consult the optional adapter after the native client has no line for this quest.
-- A title match, campaign ID or shared prerequisite is insufficient evidence.
function C.Passage(a,b)
 if live and store and store.enabled and session and a and b and a~=b then
  record('journeys',a..' to '..b,nil,132057,2)
 end
end
function C.Goal(g)
 if C.InvalidateSearch then C.InvalidateSearch() end
 if live and store and store.enabled and session and g and g.done then
  local d,row=record('goal',g.name,g.id or g.quest or g.recipe,g.icon,3)
  if row then row[9]={attempts=g.attempts,instance=clean(g.instance),days=g.added and math.floor(math.max(0,g.done-g.added)/86400)} end
 end
end
function C.NextQuest(id)
 if not positive(id) then return end
 local lines=C_QuestLine
 local info=read(lines and lines.GetQuestLineInfo,id)
 if type(info)=='table' and positive(info.questLineID) then
  local ids=read(lines.GetQuestLineQuests,info.questLineID)
  if type(ids)=='table' then
   for i=1,#ids do
    if public(ids[i])==id then return positive(ids[i+1]) end
   end
  end
  return
 end
 local access=env.Adventure.Access
 return positive(read(access and access.NextQuest,id))
end
local function questTitle(id)
 local native=clean(read(C_QuestLog and C_QuestLog.GetTitleForQuestID,id))
 local step=env.ForeverAccess and env.ForeverAccess.steps[id]
 if native then return native end
 if step then return step[1] end
 return clean(read(env.Adventure.Access and env.Adventure.Access.QuestLabel,id))
end
C.QuestTitle=questTitle
bind('QUEST_TURNED_IN',function(_,id,xp,money)
 if not positive(id) or duplicate('quest',id,2) then return end
 local title=questTitle(id)
 local step=env.ForeverAccess and env.ForeverAccess.steps[id]
 local campaign=positive(read(C_CampaignInfo and C_CampaignInfo.GetCampaignID,id))
 local d,r=record('quests',title or 'Quest #'..id,id,132049,(step or campaign) and 2 or 1)
 if r then r[7]=step and 'Attunement quest' or campaign and 'Campaign quest' or nil end
 if step then
  count(d,'access')
  first('access',d,r and r[3] or title,id,132049)
  for _,route in ipairs(env.ForeverAccess.routes or {}) do
   local path=route.Both or route[read(UnitFactionGroup,'player')]
   if path and path[#path]==id then
    first('route/'..route.id,d,route.name..' · '..(title or 'Quest #'..id),id,132049)
    if r then r[7]=route.name..' · final listed quest' end
   end
  end
 elseif campaign then count(d,'story') end
 if positive(money) then count(d,'earned',money) end
 if not title then read(C_QuestLog and C_QuestLog.RequestLoadQuestByID,id) end
end)
-- Attribute a personal repair only when both the exact balance delta and
-- exhaustion of the quote agree with the existing service's request.
function C.PersonalRepair(cost)
 if live and session and store.enabled then session.repair={cost=cost,at=now(),before=read(GetMoney)} end
end
bind('PLAYER_MONEY',function()
 local balance=read(GetMoney)
 if type(balance)=='number' and session.balance and balance~=session.balance then
  local d=openDay()
  count(d,'net',balance-session.balance)
  local r=session.repair
  if r and r.before==session.balance and r.before-balance==r.cost and now()-r.at<=2 and read(GetRepairAllCost)==0 then
   count(d,'spent',r.cost)
  end
 end
 session.repair=nil;session.balance=balance
end)
local function itemName(id)
 local n,_,q,il,_,_,_,_,slot,icon
 local ok
 local fn=C_Item and C_Item.GetItemInfo or GetItemInfo
 if fn then ok,n,_,q,il,_,_,_,_,slot,icon=pcall(fn,id) end
 if ok then return clean(n),public(icon),public(q),public(slot),public(il) end
end
C.ItemName=itemName
local function acquired(id)
 local name,icon,q,slot=itemName(id)
 if not name or not q then return false end
 if slot and slot~='' and slot~='INVTYPE_BAG' and (q>=3 or slot:find('WEAPON') and q>=2) then
  record('gear',name,id,icon,2)
 end
 return true
end
local function loot(id)
 if not positive(id) or duplicate('loot',id,2) or acquired(id) then return end
 if C_Item and C_Item.RequestLoadItemDataByID and not session.items[id] and session.itemCount<12 then
  session.itemCount=session.itemCount+1;session.items[id]=clock()
  read(C_Item.RequestLoadItemDataByID,id)
 end
end
bind('ITEM_DATA_LOAD_RESULT',function(_,id,ok)
 if not positive(id) or not session.items[id] then return end
 local day=session.items[id];session.items[id]=nil;session.itemCount=session.itemCount-1
 if not public(ok) or day~=clock() or not acquired(id) then note('Source','unverified',nil,nil,'item metadata') end
end)
-- Localized self-only system formats. Do not retain chat, recipients or arbitrary text.
local formats={}
local function fields(fmt,text)
 if not fmt or not text or not public(text) then return end
 if plan and plan.chronicleMatch then return plan.chronicleMatch(text,fmt) end
 local pattern=formats[fmt]
 if not pattern then
  pattern='^'..fmt:gsub('([%(%)%.%+%-%*%?%[%]%^%$])','%%%1'):gsub('%%%%','%%'):gsub('%%s','(.-)'):gsub('%%d','(%%d+)')..'$'
  formats[fmt]=pattern
 end
 return text:match(pattern)
end
bind('CHAT_MSG_LOOT',function(_,line)
 if not public(line) then return end
 local made=fields(LOOT_ITEM_CREATED_SELF,line) or fields(LOOT_ITEM_CREATED_SELF_MULTIPLE,line)
 if made and not session.modernCraft then record('craft') end
 local link=made or fields(LOOT_ITEM_SELF,line) or fields(LOOT_ITEM_SELF_MULTIPLE,line) or fields(LOOT_ITEM_PUSHED_SELF,line) or fields(LOOT_ITEM_PUSHED_SELF_MULTIPLE,line)
 if link then loot(tonumber(link:match('item:(%d+)'))) end
end)
bind('TRADE_SKILL_ITEM_CRAFTED_RESULT',function(_,v)
 if not public(v) or not positive(v.itemID) or not positive(v.quantity) or public(v.isEnchant) then return end
 if public(v.operationID) and v.operationID~=0 and duplicate('craft',v.operationID..'/'..v.itemID,1) then return end
 local name,icon,q=itemName(v.itemID)
 record('craft',q and q>=4 and name or nil,v.itemID,icon,1)
end)
bind('ITEM_PURCHASED COMMODITY_PURCHASED',function(_,id)
 if positive(id) then
  local n,i=itemName(id);record('purchase',n or 'Item #'..id,id,i,1)
 end
end)
bind('PLAYER_EQUIPMENT_CHANGED',function(_,slot,equipped)
 local _,value=read(GetAverageItemLevel)
 if value and session.ilvl and value>session.ilvl and positive(slot) and public(equipped) then
  local id=read(GetInventoryItemID,'player',slot)
  if positive(id) then
   local n,icon=itemName(id)
   record('upgrade',('%s · %.1f → %.1f'):format(n or 'Item #'..id,session.ilvl,value),id,icon,1)
  end
 end
 session.ilvl=value
end)
local function skills(initial)
 local values={}
 local function skill(name,value,icon,id)
  if not clean(name) or not positive(value) then return end
  local k=id or name
  values[k]=value
  local old=session.skills[k]
  if old and value>old then
   local gain=value-old
   local d=record('skill',name..' · '..old..' → '..value,id,icon,floor(old/25)<floor(value/25) and 2 or 0,gain)
   if floor(old/25)<floor(value/25) then
    first('skill/'..k,d,name..' · '..value,id,icon)
    if id==186 or id==182 or id==393 then count(d,'gather') end
   end
  elseif not old and not initial and value==1 and session.skillsReady then
   record('profession',name,id,icon,2)
  end
 end
 if GetProfessions and GetProfessionInfo then
  local ids={read(GetProfessions)}
  for i=1,6 do
   if ids[i] then
    local n,icon,v,_,_,_,id=read(GetProfessionInfo,ids[i])
    skill(n,v,icon,id)
   end
  end
 elseif C_SkillInfo and C_SkillInfo.GetSkillLineInfo then
  for i=1,min(128,read(C_SkillInfo.GetNumSkillLines) or 0) do
   local info=read(C_SkillInfo.GetSkillLineInfo,i)
   if info and not public(info.isHeader) and (public(info.skillLineCategoryID)==11 or public(info.skillLineCategoryID)==9) then
    skill(public(info.name),public(info.rank),nil,public(info.skillID))
   end
  end
 end
 for k,v in pairs(values) do session.skills[k]=v;session.skillsReady=true end
end
bind('SKILL_LINES_CHANGED',function() skills(false) end)
-- A skill-line notice alone can describe a restored or replaced spell. Only pair
-- an actual localized learn message for this spell with a known player-book entry.
local function trained(id,row)
 if row and row[7]=='Spellbook' and session.lesson==id and now()-session.lessonAt<=3 then
  row[7]='Training'
  session.lesson=nil
  note('Source','observed',nil,row[8],'matched player training')
 end
end
bind('NEW_RECIPE_LEARNED LEARNED_SPELL_IN_SKILL_LINE',function(event,id,_,guild)
 if not positive(id) or duplicate('spell',id,3) then return end
 local name=read(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id)
 local _,row=record(event=='NEW_RECIPE_LEARNED' and 'recipe' or 'ability',clean(name) or 'Spell #'..id,id,read(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,id),1)
 if not row or event=='NEW_RECIPE_LEARNED' then return end
 if public(guild)==true then row[7]='Guild perk';return end
 local book=C_SpellBook
 if public(guild)~=false or not book or read(book.IsSpellKnown,id)~=true then return end
 local listed=read(book.IsSpellInSpellBook,id,Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player,false)
 if listed==false then row[7]='Outside spellbook';return end
 if listed~=true then return end
 row[7]='Spellbook'
 local rank=positive(read(C_Spell and C_Spell.GetSpellSkillLineAbilityRank,id))
 local sub=not rank and clean(read(C_Spell and C_Spell.GetSpellSubtext,id))
 row[8]=rank or sub and tonumber(sub:match('^Rank (%d+)$')) or nil
 trained(id,row)
 session.skillRow,session.skillAt=row,now()
end)
local function talentInfo(row,cfg,entry,rank,auto)
 local t=C_Traits
 local e=t and read(t.GetEntryInfo,cfg,entry)
 local def=e and positive(e.definitionID) and read(t.GetDefinitionInfo,e.definitionID)
 local name=def and (clean(def.overrideName) or positive(def.spellID) and clean(read(C_Spell and C_Spell.GetSpellName,def.spellID)))
 row[9],row[10],row[11]=name,rank,auto
end
local function spec(initial)
 local index=read(GetSpecialization)
 local id,name,_,icon
 if index then id,name,_,icon=read(GetSpecializationInfo,index) end
 local changed=not initial and id and session.spec and session.spec~=id
 if changed then record('spec',name,id,icon,2) end
 session.spec=id
 local points,config,staged=0
 local tabs=positive(read(GetNumTalentTabs))
 if tabs then
  for i=1,min(8,tabs) do
   local _,_,spent=read(GetTalentTabInfo,i)
   if type(spent)~='number' then return end
   points=points+spent
  end
 elseif C_Traits and C_ClassTalents then
  config=read(C_ClassTalents.GetActiveConfigID)
  local info=config and read(C_Traits.GetConfigInfo,config)
  if not info or not public(info.treeIDs) or not C_Traits.GetTreeCurrencyInfo then return end
  staged=read(C_Traits.ConfigHasStagedChanges,config)
  if staged then
   local nodes=read(C_Traits.GetStagedChanges,config)
   local id=type(nodes)=='table' and #nodes==1 and positive(nodes[1])
   local n=id and read(C_Traits.GetNodeInfo,config,id)
   local entry=n and public(n.activeEntry)
   session.edit=entry and positive(entry.entryID) and positive(n.ranksPurchased) and
    {cfg=config,node=id,entry=entry.entryID,rank=n.ranksPurchased} or nil
   return
  end
  local seen,received={},false
  for _,tree in ipairs(info.treeIDs) do
   local currencies=read(C_Traits.GetTreeCurrencyInfo,config,tree,true)
   if not currencies then return end
   for _,v in ipairs(currencies) do
    local currency=positive(v.traitCurrencyID)
    if type(public(v.spent))~='number' then return end
    received=true
    if not currency or not seen[currency] then points=points+v.spent end
    if currency then seen[currency]=true end
   end
  end
  if not received then return end
 else return end
 local prior,node=session.points,session.edit
 local same=not initial and prior and not changed and session.config==config and session.tree==tabs
 session.points,session.tree,session.config,session.edit=points,tabs,config,nil
 if not same then session.talentRow=nil;return end
 if points>prior or (points==0 and prior>0) then
  local _,r=record('talent',points..' points allocated',nil,nil,1)
  session.talentRow,session.talentAt=r,now()
  if not r then return end
  r[8]=points-prior
  if node and config and staged==false and points-prior==1 and node.cfg==config then
   local n=read(C_Traits.GetNodeInfo,config,node.node)
   local entry=n and public(n.activeEntry)
   if entry and positive(entry.entryID)==node.entry and positive(n.ranksPurchased)==node.rank then
    talentInfo(r,config,entry.entryID,n.ranksPurchased)
   end
  end
 end
end
function CPAPI.ChronicleTalentCommit(cfg,entry,rank)
 if not live or not session or not store or not store.enabled or not positive(entry) or not positive(rank) then return end
 if cfg~=read(C_ClassTalents and C_ClassTalents.GetActiveConfigID) then return end
 spec(false)
 local r=session.talentRow
 if not r or r[11] or r[8]~=1 or session.config~=cfg or now()-session.talentAt>3 then return end
 talentInfo(r,cfg,entry,rank,true)
 note('Source','observed',nil,rank,'planned rank confirmed')
 if C.InvalidateSearch then C.InvalidateSearch() end;if C.Changed then C.Changed() end
end
bind('PLAYER_TALENT_UPDATE PLAYER_SPECIALIZATION_CHANGED ACTIVE_TALENT_GROUP_CHANGED',function(_,unit)
 if public(unit)==nil or public(unit)=='player' or type(public(unit))=='number' then spec(false) end
end)
bind('FACTION_STANDING_CHANGED',function(_,id,rank)
 if not positive(id) or not positive(rank) or rank>8 or duplicate('faction',id..'/'..rank,10) then return end
 local f=read(C_Reputation and C_Reputation.GetFactionDataByID,id)
 local n,_,r=read(not f and GetFactionInfoByID,id)
 if f then n,r=public(f.name),public(f.reaction) end
 if r~=rank then return note('Source','unverified',rank,r,'standing') end
 local title=(clean(n) or 'Faction #'..id)..' · '..(_G['FACTION_STANDING_LABEL'..rank] or rank)
 local d=record('standing',title,id,nil,2)
 if rank==8 then first('exalted',d,title,id) end
end)
bind('MAJOR_FACTION_RENOWN_LEVEL_CHANGED',function(_,id,level,old)
 if not positive(id) or not positive(level) or not public(old) or level<=old then return end
 local f=read(C_MajorFactions and C_MajorFactions.GetMajorFactionData,id)
 if f and public(f.renownLevel)==level then record('standing',f.name..' · Renown '..level,id,nil,2) end
end)
bind('ACHIEVEMENT_EARNED',function(_,id,already)
 if not positive(id) or public(already) or duplicate('achievement',id,30) then return end
 local _,name=read(GetAchievementInfo,id)
 record('achievement',clean(name) or 'Achievement #'..id,id,132485,3)
end)
local function collect(k,id,name,icon)
 if not id or duplicate(k,id,30) then return end
 local d=record(k,clean(name) or k..' #'..tostring(id),id,icon,2)
 count(d,'collections')
end
bind('NEW_MOUNT_ADDED',function(_,id)
 if not positive(id) then return end
 local n,_,icon=read(C_MountJournal and C_MountJournal.GetMountInfoByID,id)
 collect('mount',id,n,icon)
end)
bind('NEW_TOY_ADDED',function(_,id)
 if not positive(id) then return end
 local _,n,icon=read(C_ToyBox and C_ToyBox.GetToyInfo,id)
 collect('toy',id,n,icon)
end)
bind('NEW_PET_ADDED',function(_,guid)
 if not public(guid) then return end
 local species,_,_,_,_,_,_,name=read(C_PetJournal and C_PetJournal.GetPetInfoByPetID,guid)
 if species then local n,i=read(C_PetJournal.GetPetInfoBySpeciesID,species);collect('pet',species,n or name,i) end
end)
bind('TRANSMOG_COLLECTION_SOURCE_ADDED',function(_,id)
 if not positive(id) then return end
 local info=read(C_TransmogCollection and C_TransmogCollection.GetSourceInfo,id)
 local item=info and positive(info.itemID)
 local n,i=itemName(item or 0)
 collect('appearance',id,n,i)
end)
bind('CHAT_MSG_SYSTEM',function(_,text)
 if not public(text) then return end
 if type(text)=='string' and text:find('|Hspell:',1,true) then
  local link=fields(ERR_LEARN_SPELL_S,text) or fields(ERR_LEARN_ABILITY_S,text)
  local id=type(link)=='string' and tonumber(link:match('|Hspell:(%d+)'))
  if id then
   session.lesson,session.lessonAt=id,now()
   local row=session.skillRow
   if row and row[4]==id and now()-session.skillAt<=3 then
    trained(id,row)
    if C.InvalidateSearch then C.InvalidateSearch() end;if C.Changed then C.Changed() end
   end
   return
  end
 end
 local discovery=fields(ERR_ZONE_EXPLORED_XP,text) or fields(ERR_ZONE_EXPLORED,text)
 if clean(discovery) and (discovery==read(GetZoneText) or discovery==read(GetSubZoneText)) then
  if not read(UnitOnTaxi,'player') and not read(IsFlying) then
   record('explored',discovery,read(C_Map and C_Map.GetBestMapForUnit,'player'),134269,2)
  end
  return
 end
 local sold=fields(ERR_AUCTION_SOLD_S,text)
 if sold then record('sale',clean(sold:match('%[(.-)%]') or sold),nil,nil,1);return end
 local title=fields(NEW_TITLE_EARNED or ERR_TITLE_EARNED,text)
 if title then collect('title',clean(title),title);return end
 local flight=fields(ERR_NEWTAXIPATH,text)
 if flight or text==ERR_NEWTAXIPATH then record('path',session.here.sub or session.here.zone,nil,132057,2) end
end)

-- Encounter-scoped identity. Never associate the current target by proximity.
local function unitFor(guid)
 for _,u in ipairs({'target','focus','mouseover','arena1','arena2','arena3'}) do
  if read(UnitGUID,u)==guid then return u end
 end
end
local function player(g) return type(public(g))=='string' and g:match('^Player%-') and g end
local function resolve(guid,name)
 local p={g=player(guid)}
 if p.g then
  local u=unitFor(guid)
  local class,token,race,rt,sex,n,realm,level=read(GetPlayerInfoByGUID,guid)
  if u and read(UnitIsPlayer,u) then
   local un,ur=read(UnitFullName,u)
   if un then n,realm=un,ur or realm end
   local c,t=read(UnitClass,u);class,token=c or class,t or token
   local r,f=read(UnitRace,u);race,rt=r or race,f or rt
   level=positive(read(UnitLevel,u)) or level
   local faction=read(UnitFactionGroup,u)
   if faction=='Alliance' or faction=='Horde' then p.f=faction end
  end
  p.sex=(sex==2 or sex==3) and sex or nil
  p.n,p.r,p.c,p.class,p.race,p.l,p.realm=clean(n),clean(race),clean(class),clean(token),clean(rt),positive(level),clean(realm)
 end
 if p.g and (not p.r or not p.n or not p.c or not p.realm) and (session.here.instance=='pvp' or session.here.instance=='arena') then
  local score=read(C_PvP and C_PvP.GetScoreInfoByPlayerGuid,p.g)
  if score and public(score.guid)==p.g then
   p.r=p.r or clean(score.raceName);p.c=p.c or clean(score.className);p.class=p.class or clean(score.classToken)
   name=name or clean(score.name)
  end
 end
 if name then
  local n,r=name:match('^([^%-]+)%-(.+)$')
  if not p.n then p.n,p.realm=n or name,r or p.realm
  elseif n==p.n and not p.realm then p.realm=r end
 end
 p.key=p.g or (p.n and p.realm and p.n..'-'..p.realm)
 note('Identity',p.r and p.n and 'observed' or 'unverified',nil,p.key~=nil,p.n and 'race availability' or 'no public name')
 return p
end
local function top(set,k,limit)
 if k and (set[k] or (set[0] or 0)<limit) then
  if not set[k] then bump(set,0) end
  bump(set,k)
 end
end
local function pstat(t,p,where,scope,outcome)
 if p then
  t.race=t.race or {};t.class=t.class or {}
  top(t.race,p.r,48);top(t.class,p.c,32)
 end
 t.region=t.region or {};top(t.region,where,256)
 bump(t,scope..' '..outcome)
end
local function encounter(outcome,person,scope)
 local a=session.here
 scope=scope or (a.instance=='arena' and 'Arena' or a.instance=='pvp' and 'Battleground' or 'World')
 local d,stamp=openDay()
 local row={date=d.key,time=stamp,z=a.zone,sub=a.sub,kind=scope,result=outcome,p=person}
 if person and person.key then
  if d.visitsPacked and not unseal(d) then
   note('Save','failed',nil,nil,'invalid day counts');d.partial=true
  end
  d.common=d.common or {}
  top(d.common,person.key,96)
  if not d.frequent or (d.common[person.key] or 0)>d.frequent[1] then d.frequent={d.common[person.key] or 0,person.n,person.realm} end
 end
 local k=person and person.key
 local victory=outcome=='Killing blow' or outcome=='Duel victory'
 local defeat=outcome=='PvP death' or outcome=='Duel defeat'
 if k then
  local opponent=store.opponents[k]
  if not opponent and store.opponentCount<768 then
   opponent={first=d.key,regions={}}
   store.opponentCount=store.opponentCount+1;store.opponents[k]=opponent
   count(d,'newOpponent')
  end
  if opponent then
   if opponent.n and opponent.n~=person.n and person.n then opponent.renamed=true end
   opponent.n=person.n or opponent.n;opponent.realm=person.realm or opponent.realm;opponent.last=d.key
   row.visit=bump(opponent,'visits')
   top(opponent.regions,a.zone,5)
   if victory then
    row.reversal=opponent.lastLoss;opponent.lastLoss=nil
    row.firstWin=bump(opponent,'wins')==1
   elseif defeat then opponent.lastLoss=true;bump(opponent,'losses')
   elseif outcome=='Assist' then bump(opponent,'assists') end
  else
   store.partial=true;note('Limit','incomplete',768,nil,'opponent summaries')
  end
  if not d.common[k] then d.partial=true;note('Limit','incomplete',96,nil,'unique opponents')
  elseif d.common[k]==1 then count(d,'unique') end
  if not d.highlight or row.reversal or outcome=='Killing blow' and d.highlight.result~='Killing blow' then d.highlight=row end
 end
 count(d,outcome);count(d,'pvp')
 pstat(d.s,person,a.zone,scope,outcome);pstat(store.total,person,a.zone,scope,outcome)
 if outcome=='Killing blow' or outcome=='Arena victory' or outcome=='Battleground victory' or outcome=='Duel victory' then
  first(outcome,d,person and person.n or a.zone)
 end
 local pos=(store.head%1024)+1
 if store.pvp[pos] then
  store.fold=(store.fold or 0)+1
  note('Limit','observed',1024,store.fold,'encounter details summarized')
 end
 store.pvp[pos]=row;store.head=pos
 if row.visit and row.visit>1 and scope=='World' and outcome=='Killing blow' then read(plan and plan.chronicleVictory) end
 note('Outcome',store.pvp[pos]==row and 'observed' or 'mismatch',nil,nil,outcome)
 return row
end
local function opponentDeath(guid)
 if not store.track or not session.me or not player(guid) or guid==session.me or session.killer then return end
 session.killer=true;encounter('PvP death',resolve(guid))
end
local function personal(guid)
 if store.track and session.me and player(guid) and guid~=session.me and not duplicate('finish',guid,3) then
  encounter('Killing blow',resolve(guid))
 end
end
-- A group kill alone is not evidence of personal contribution. A named native
-- honor award and a distinct group finisher must agree before crediting an assist.
local function assist()
 local h,g=session.honor,session.group
 if not h or not g or math.abs(g.at-h.at)>2 then return end
 local p=g.p
 if not p.n or not p.realm or h.name~=p.n..'-'..p.realm then return end
 session.group,session.honor=nil,nil
 if not duplicate('assist',p.g,3) then encounter('Assist',p) end
end
bind('PARTY_KILL',function(_,src,dst)
 if not public(src) or not public(dst) or not session.me then return note('Outcome','unverified',nil,nil,'restricted kill') end
 if player(dst) then
  if not store.track then return end
  if src==session.me then personal(dst)
  elseif dst==session.me then opponentDeath(src)
  elseif player(src) then session.group={p=resolve(dst),at=now()};assist() end
 elseif src==session.me and type(dst)=='string' and dst:match('^Creature%-') and not duplicate('enemy',dst,3) then
  local d,stamp=openDay();count(d,'enemies')
  local u=unitFor(dst)
  local rank=u and read(UnitClassification,u)
  if rank=='rare' or rank=='rareelite' or rank=='elite' then
   local n=read(UnitName,u)
   if clean(n) then
    local r=detail(d,stamp,'elite',n,nil,nil,rank=='elite' and 1 or 2)
    if r then r[7]=rank end
   end
  end
 end
end)
bind('CHAT_MSG_COMBAT_HONOR_GAIN',function(_,line)
 if not public(line) then return end
 local who=fields(COMBATLOG_HONORGAIN,line) or fields(COMBATLOG_HONORAWARD,line)
 if who and who:find('-',1,true) then session.honor={at=now(),name=clean(who)};assist() end
end)
bind('PLAYER_PVP_KILLS_CHANGED',function(_,unit)
 if public(unit) and unit~='player' then return end
 local n=read(GetPVPSessionStats)
 if n and session.hk and n>session.hk then count(openDay(),'hk',n-session.hk) end
 session.hk=n
end)
bind('PLAYER_DEAD',function()
 if session.dead then return end
 session.dead=true;record('deaths',session.here.sub or session.here.zone,nil,nil,1)
 if not store.track or session.killer then return end
 local recap=read(C_DeathRecap and C_DeathRecap.GetRecapEvents)
 if type(recap)=='table' then
  for _,v in ipairs(recap) do
   if positive(v.overkill) and player(v.sourceGUID) and positive(v.timestamp) and math.abs(GetTime()-v.timestamp)<3 then
    opponentDeath(v.sourceGUID);return
   end
  end
 end
 note('Outcome','unverified',nil,nil,'no verified player finisher')
end)
bind('PLAYER_ALIVE PLAYER_UNGHOST',function()session.dead=nil;session.killer=nil end)
-- One in-flight record per injured player. Never persist unit tokens or GUIDs.
local danger={}
do
 local shields={[1022]=true,[6940]=true,[5599]=true,[10278]=true,[20729]=true,
  [33206]=true,[47788]=true,[116849]=true,[642]=true,[48707]=true,[871]=true,[45438]=true}
 local raises={[7328]=true,[2006]=true,[2008]=true,[50769]=true,[20484]=true,[115178]=true,
  [361227]=true,[391054]=true,[61999]=true,[2010]=true,[10880]=true,[10881]=true,[20770]=true,
  [10322]=true,[10324]=true,[20772]=true,[20773]=true,[20609]=true,[20610]=true,[20776]=true,
  [20777]=true,[20739]=true,[20742]=true,[20747]=true,[20748]=true,[437138]=true}
 local direct={[633]=true,[19750]=true,[82326]=true,[635]=true,[2061]=true,[2060]=true,
  [8004]=true,[77472]=true,[331]=true,[5185]=true,[116670]=true,[361469]=true}
 local hazards={FALLING='a fall',DROWNING='drowning',LAVA='lava',SLIME='slime',FATIGUE='fatigue'}
 local function name(id)
  return positive(id) and clean(read(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id))
 end
 local function percent(u)
  -- Never derive a value from a secret return or a projected heal.
  local hp,cap=positive(read(UnitHealth,u,false)),positive(read(UnitHealthMax,u))
  if hp and cap and hp<=cap then return hp*100/cap end
 end
 local function same(u,g)
  return u and read(UnitGUID,u)==g and read(UnitIsConnected,u)~=false
 end
 local function token(g,u)
  if g==session.me then return same('player',g) and 'player' end
  if same(u,g) then return u end
  u=read(UnitTokenFromGUID,g)
  if same(u,g) then return u end
 end
 local function friend(u)
  if u and read(UnitIsPlayer,u) and read(UnitCanAssist,'player',u) then
   local g=player(read(UnitGUID,u))
   if g and g~=session.me then return g end
  end
 end
 local function person(g,u,n)
  local p=resolve(g,n)
  if u and same(u,g) then
   local un,realm=read(UnitFullName,u)
   p.n,p.realm=clean(un) or p.n,clean(realm) or p.realm
   p.c,p.r,p.l=clean(read(UnitClass,u)) or p.c,clean(read(UnitRace,u)) or p.r,positive(read(UnitLevel,u)) or p.l
   p.rel=read(UnitInRaid,u) and 'raid' or read(UnitInParty,u) and 'party' or
    read(UnitIsInMyGuild,u) and 'guild' or read(C_FriendList and C_FriendList.IsFriend,g) and 'friend' or nil
  end
  return {n=p.n,r=p.r,c=p.c,l=p.l,realm=p.realm,rel=p.rel}
 end
 local function grade(h)
  return h<2 and 'critical' or h<5 and 'nearDeath' or 'closeCall'
 end
 local function keep(r,outcome)
  local a=r.info
  local mine=r.g==session.me
  if r.raised then
   if outcome~='returned' then note('Rescue','unverified',nil,nil,'offer expired or unresolved');return end
  elseif mine then
   if outcome~='alive' then note('Survival','unverified',nil,nil,outcome);return end
  elseif not a.ours then return end
  local k=r.raised and 'revivals' or mine and 'survived' or 'aided'
  local d,t=openDay()
  a.out=outcome
  local function tally(id)
   count(d,id);first(id,d,a.z)
  end
  tally(k)
  if mine then
   tally(grade(a.low))
   if a.source then tally(a.source) end
   if a.external then tally('receivedAid') end
   if a.selfHeal then tally('selfRecovery') end
   d.s.lowest=min(d.s.lowest or 100,a.low)
   store.total.lowest=min(store.total.lowest or 100,a.low)
  elseif not r.raised then
   if a.ours.heal and a.recovery then tally('aidRecovery') end
   if a.ours.guard then tally('warded') end
   if a.ours.dispel then tally('cleansed') end
   if a.ours.kill then tally('covered') end
   if outcome=='alive' then
    tally('allySurvived')
    if session.survived and session.fighting==false then a.together=true end
   elseif outcome=='dead' then tally('allyFell') end
  end
  d.danger=d.danger or {}
  local list=d.danger
  local at=#list+1
  if at>12 then
   -- Keep survival or a return to life ahead of additional aid details.
   if mine or r.raised then
    for i,x in ipairs(list) do if x[2]=='aided' then table.remove(list,i);at=12;break end end
   end
   count(d,'riskFold');note('Limit','observed',12,nil,'episode summary')
  end
  if at<=12 then
   list[at]={t,k,a.z or 'Unknown location',nil,nil,nil,nil,a};changedHistory()
  end
  note(mine and 'Survival' or 'Rescue','observed',nil,d.s[k],outcome)
  if (outcome=='alive' or r.raised) and not session.relief then
   session.relief=true;read(plan and plan.chronicleRelief,not mine)
  end
 end
 local function drop(r,result)
  if session.risk[r.g]~=r then return end
  session.risk[r.g]=nil
  session.riskCount=session.riskCount-1
  keep(r,result)
  note('Episode','observed',nil,session.riskCount,'released')
 end
 local function reserve(g,u,low,raised)
  if not session.risk then session.risk={};session.riskCount=0 end
  local r=session.risk[g]
  if r then return r end
  if session.riskCount>=41 then note('Limit','incomplete',41,nil,'critical units');return end
  local t=GetTime()
  local z,sub=place()
  local _,stamp=clock()
  local a={z=sub or z,low=low,enc=session.encounter,at=stamp}
  r={g=g,u=u,start=t,last=t,info=a,raised=raised}
  session.risk[g]=r;session.riskCount=session.riskCount+1
  note(g==session.me and 'Survival' or 'Rescue','attempt',nil,low,raised and 'resurrection' or grade(low))
  return r
 end
 local function current(g)
  local r=session.risk and session.risk[g]
  if r and ((r.raised or not r.combat) and GetTime()-r.last>65 or r.cleared and GetTime()-r.cleared>2) then
   drop(r,'unknown');return
  end
  return r
 end
 local function alive(u)
  return read(UnitIsDeadOrGhost,u)==false and read(UnitIsFeignDeath,u)~=true and positive(read(UnitHealth,u,false))
 end
 local function checkRaise(r,u)
  local dead=read(UnitIsDeadOrGhost,u)
  local offered=read(UnitHasIncomingResurrection,u)
  if offered==true and dead then
   if r.cleared then r.contested=true end
   r.offered=true
  end
  if dead==false and alive(u) then
   -- An observed offer and a living recipient are distinct from a cast.
   drop(r,r.offered and r.sent and offered==false and not r.contested and 'returned' or 'unknown')
  elseif dead and r.offered and offered==false then
   -- A decline and the beginning of acceptance can have the same ordering.
   r.cleared=r.cleared or GetTime()
   note('Rescue','unverified',nil,nil,'offer cleared / awaiting life')
  end
 end
 local function finish(r,ended)
  local u=token(r.g,r.u)
  if not u then drop(r,'unknown');return end
  if r.raised then
   if r.cleared and GetTime()-r.cleared>2 then drop(r,'unknown') else checkRaise(r,u) end
   return
  end
  if read(UnitIsDeadOrGhost,u) then drop(r,'dead');return end
  if session.encounter then return end
  local a=r.info
  if ended and r.combat and read(UnitAffectingCombat,u)==false and alive(u) then
   if r.g==session.me then session.survived=true end
   drop(r,'alive')
  elseif ended and not r.combat and a.source=='environment' and GetTime()-r.last>=5 and
   read(UnitAffectingCombat,u)==false and (percent(u) or 0)>=10 and alive(u) then
   drop(r,'alive')
  elseif ended and r.g~=session.me and not r.combat and not session.fighting then
   drop(r,'unknown')
  end
 end
 local function finishAll(clear)
  if not session.risk then return end
  local function check(g)
   local r=current(g)
   if not r then return end
   if clear then drop(r,'unknown') else finish(r,true) end
  end
  check(session.me)
  for g in pairs(session.risk) do if g~=session.me then check(g) end end
 end
 function danger.clear()
  if not session then return end
  finishAll(true)
  session.risk,session.request,session.fighting,session.encounter,session.threat,session.hazard=nil,nil,nil,nil,nil,nil
  session.survived,session.relief=nil,nil
 end
 local function cause(r,src,n,kind)
  local a=r.info
  if a.mixed then return end
  if r.source and r.source~=src then
   r.source,a.source,a.enemy,a.mixed=nil,nil,nil,true
   return
  end
  if src==r.g then return end
  if kind=='environment' then a.enemy={n=hazards[src]}
  elseif player(src) then
   if not store.track then return end
   a.enemy=person(src,token(src),n)
  elseif type(src)=='string' and (src:match('^Creature%-') or src:match('^Vehicle%-')) then
   a.enemy={n=clean(n)}
  else return end
  r.source,a.source=src,kind
  note('Survival','observed',nil,nil,kind)
 end
 local function sample(u,g,h)
  local r=current(g)
  if r and r.raised then finish(r,false);return end
  if not h then
   if r then r.before,r.beforeAt,r.lastHP=nil,nil,nil end
   if r and read(UnitIsDeadOrGhost,u) then drop(r,'dead') end
   return
  end
  local t=GetTime()
  if h>=10 then
   if r then
    if r.lastHP and r.lastHP<10 then r.before,r.beforeAt=r.lastHP,t end
    r.lastHP=h
    if r.helpAt and h>r.helpAt then r.info.recovery=true;r.helpAt=nil;note('Rescue','observed',nil,h,'health rose') end
   end
   return r
  end
  local combat=read(UnitAffectingCombat,u) or g==session.me and session.fighting
  local hazard=g==session.me and session.hazard
  if hazard and t-hazard.at>1 then hazard=nil end
  if not r and not combat and not hazard and g==session.me then return end
  if not r and (read(UnitIsDeadOrGhost,u)~=false or read(UnitIsFeignDeath,u)) then return end
  r=r or reserve(g,u,h)
  if not r then return end
  r.u,r.last,r.sampleAt,r.combat=u,t,t,r.combat or combat
  if r.lastHP and r.lastHP<h then r.before,r.beforeAt=r.lastHP,t end
  if r.helpAt and h>r.helpAt then r.info.recovery=true end
  r.lastHP=h
  if h<r.info.low then
   r.info.low=h;note('Episode','observed',nil,h,grade(h))
  end
  if hazard then cause(r,hazard.kind,nil,'environment') end
  local b=session.threat
  if b and b.dst==g and t-b.at<1 then
   if b.mixed then r.info.mixed=true;r.info.enemy=nil;r.info.source=nil;r.source=nil
   else cause(r,b.src,b.n,b.kind) end
   session.threat=nil
  end
  return r
 end
 local function health(_,u)
  u=public(u)
  if not u or not session.me then return end
  local h=percent(u)
  if not h and (not session.riskCount or session.riskCount==0) then
   if u=='player' then note('Survival','unverified',nil,nil,'health unavailable') end
   return
  end
  if h and h>=10 and (not session.riskCount or session.riskCount==0) then return end
  local g=u=='player' and session.me or (h and h<10 and friend(u) or player(read(UnitGUID,u)))
  if g and (u=='player' or session.risk and session.risk[g] or h and h<10 and friend(u)==g) then
   local r=sample(u,g,h)
   if r and r.combat and session.fighting==false and not session.encounter and read(UnitAffectingCombat,u)==false then finish(r,true) end
  end
 end
 local function critical(r,recent)
  if not r or r.raised then return end
  local t=GetTime()
  if recent and r.beforeAt and t-r.beforeAt<=.25 then return r.before end
  if r.lastHP and r.lastHP<10 and t-r.sampleAt<=3 then return r.lastHP end
 end
 local function help(r,src,n,kind,id,spell,amount,removed,prior)
  local a=r.info
  local mine=src==session.me
  if not mine and not player(src) or not prior or prior>=10 or session.dead then return end
  if not mine and r.g~=session.me and not a.ours then return end
  local u=token(r.g,r.u)
  if not u or not alive(u) then return end
  if r.g~=session.me and friend(u)~=r.g then return end
  if not mine then
   local source=token(src)
   if source and friend(source)~=src and src~=r.g then return end
  end
  if not a.person and r.g~=session.me then
   a.person=person(r.g,u)
   note('Rescue',a.person.n and 'observed' or 'unverified',nil,nil,'ally identity')
  end
  local donor
  if mine then
   donor=a.ours or {};a.ours=donor
   if kind=='heal' and r.g==session.me then a.selfHeal=true end
  else
   r.index=r.index or {}
   a.others=a.others or {}
   donor=r.index[src]
   if not donor then
    if #a.others>=4 then a.more=true;return end
    donor=person(src,token(src),n)
    donor.self=src==r.g or nil
    r.index[src]=donor;a.others[#a.others+1]=donor
   end
   if r.g==session.me then a.external=true end
  end
  if donor[kind] then note('Rescue','observed',nil,nil,'contribution merged') end
  donor[kind]=donor[kind] or clean(spell) or name(id) or true
  if kind=='heal' then
   donor.amount=(donor.amount or 0)+amount
   if mine then donor.before=donor.before or prior end
  elseif kind=='dispel' then donor.removed=clean(removed) end
  if mine and (kind=='heal' or kind=='cast') then
   r.helpAt=prior
   if (percent(u) or 0)>prior then a.recovery=true end
  end
  r.last=GetTime()
  note('Rescue','observed',nil,prior,kind)
 end
 local function hazard(kind)
  if not hazards[kind] then return end
  session.hazard={kind=kind,at=GetTime()}
  local r=sample('player',session.me,percent('player'))
  if r then cause(r,kind,nil,'environment') end
 end
 local function resurrection(g,u,id,spell,sent)
  if not g or g==session.me or not u or read(UnitIsDeadOrGhost,u)~=true then return end
  local r=current(g)
  if r and not r.raised then drop(r,'dead');r=nil end
  r=r or reserve(g,u,nil,true)
  if not r then return end
  r.info.person=r.info.person or person(g,u)
  r.info.raise=clean(spell) or name(id)
  r.info.battle=read(UnitAffectingCombat,'player')
  if sent then r.sent=true end
  checkRaise(r,u)
  note('Rescue',r.offered and 'observed' or 'attempt',nil,nil,'resurrection signal')
  return r
 end
 function danger.log(kind,src,n,dst,spellID,spell,amount,over,extra,flag)
  if not session.me or not dst or not kind then return end
  if kind=='ENVIRONMENTAL_DAMAGE' and dst==session.me then hazard(spellID);return end
  if kind=='SPELL_RESURRECT' then
   if src==session.me and player(dst) then resurrection(dst,token(dst),spellID,spell,true)
   else local r=current(dst);if r and r.raised then r.contested=true end end
   return
  end
  if kind=='UNIT_DIED' or kind=='UNIT_DESTROYED' then
   local r=current(dst);if r and not r.raised then drop(r,'dead') end
   return
  end
  if not src or dst~=session.me and not (session.risk and session.risk[dst]) then return end
  if kind=='SWING_DAMAGE' or kind=='SPELL_DAMAGE' or kind=='RANGE_DAMAGE' or kind=='SPELL_PERIODIC_DAMAGE' then
   if not positive(kind=='SWING_DAMAGE' and spellID or amount) then return end
   local k=player(src) and 'survivedPvP' or 'survivedPvE'
   local r=current(dst)
   if r and not r.raised and r.lastHP and r.lastHP<10 then
    cause(r,src,n,k);r.struck=GetTime()
   elseif dst==session.me then
    local prior=session.threat
    local mixed=prior and GetTime()-prior.at<1 and (prior.mixed or prior.src~=src)
    if not prior then prior={};session.threat=prior end
    prior.src,prior.n,prior.dst,prior.at,prior.kind,prior.mixed=src,n,dst,GetTime(),k,mixed
   end
   return
  end
  local r=current(dst)
  local heal=kind=='SPELL_HEAL' or kind=='SPELL_PERIODIC_HEAL'
  local hp=critical(r,heal)
  if not hp then return end
  if heal then
   if positive(amount) and type(over)=='number' and over>=0 and amount>over then
    help(r,src,n,'heal',spellID,spell,amount-over,nil,hp)
   end
  elseif kind=='SPELL_AURA_APPLIED' and shields[spellID] and amount=='BUFF' then
   help(r,src,n,'guard',spellID,spell,nil,nil,hp)
  elseif kind=='SPELL_DISPEL' and flag=='DEBUFF' then
   help(r,src,n,'dispel',spellID,spell,nil,over,hp)
  end
 end
 local function protect(_,u,update)
  if not session.riskCount or session.riskCount==0 or type(public(update))~='table' or not public(u) then return end
  local added=public(update.addedAuras)
  if type(added)~='table' then return end
  local g=player(read(UnitGUID,u))
  local r=current(g)
  if not r or r.raised or not same(u,g) then return end
  local hp=percent(u)
  if not hp or hp>=10 then return end
  for _,a in ipairs(added) do
   if public(a) and shields[public(a.spellId)] and public(a.isHelpful) and public(a.sourceUnit) then
    local src=player(read(UnitGUID,a.sourceUnit))
    if src then help(r,src,nil,'guard',a.spellId,public(a.name),nil,nil,hp) end
   end
  end
 end
 -- On clients without a public combat log, retain the narrower, verifiable
 -- evidence of a targeted cast. A health rise does not identify its source.
 local function recipient(target)
  if type(target)~='string' or target=='' then return end
  local found,unit
  local function match(u)
   local n,realm=read(UnitFullName,u)
   if n and (target==n or realm and realm~='' and target==n..'-'..realm) then
    local g=friend(u)
    if g then
     if found and found~=g then found=false;unit=nil;return end
     if found~=false then found,unit=g,u end
    end
   end
  end
  match('target');match('mouseover');match('focus')
  if read(UnitExists,target) then match(target) end
  return found,unit
 end
 local function sent(_,unit,target,cast,id)
  if public(unit)~='player' or not public(cast) or not positive(id) or not public(target) then return end
  if not raises[id] and not direct[id] then return end
  local g,u=recipient(target)
  if not g then note('Rescue','unverified',nil,nil,'target unresolved');return end
  if raises[id] then
   if read(UnitHasIncomingResurrection,u)==true then return end
   local r=resurrection(g,u,id)
   if not r then return end
  else
   local h=percent(u)
   if not h or h>=10 then return end
   sample(u,g,h)
  end
  session.request={g=g,u=u,id=id,cast=cast,t=GetTime()}
 end
 local function castResult(event,unit,cast,id)
  local x=session.request
  if not x or public(unit)~='player' or public(cast)~=x.cast or public(id)~=x.id then return end
  session.request=nil
  local r=current(x.g)
  if not r or GetTime()-x.t>20 or not same(x.u,x.g) then return end
  if event~='UNIT_SPELLCAST_SUCCEEDED' then
   if r.raised then drop(r,'unknown') end
   return
  end
  if r.raised then
   r.sent=true;checkRaise(r,x.u)
  else
   local hp=percent(x.u)
   local before=critical(r,true)
   if hp and hp<10 then before=hp end
   if before and before<10 and name(id) then
    help(r,session.me,nil,'cast',id,name(id),nil,nil,before)
   end
  end
 end
 local function flags(_,u)
  if not session.riskCount or session.riskCount==0 or not public(u) then return end
  local g=player(read(UnitGUID,u))
  local r=current(g)
  if r then
   if read(UnitIsConnected,u)==false then drop(r,'unknown')
   else finish(r,not session.fighting) end
  end
 end
 local function wrap(e,fn)
  local prior=handlers[e]
  handlers[e]=function(event,...)
   if prior then prior(event,...) end
   fn(event,...)
  end
 end
 local function killed(_,src,dst)
  if not session.riskCount or session.riskCount==0 or public(src)~=session.me or not public(dst) then return end
  for _,r in pairs(session.risk) do
   if r.g~=session.me and r.source==dst and r.struck and GetTime()-r.struck<3 and critical(r) then
    help(r,src,nil,'kill',nil,r.info.enemy.n,nil,nil,critical(r))
   end
  end
 end
 local function settle()
  if not session.fighting and not session.encounter and session.riskCount and session.riskCount>0 then finishAll() end
 end
 local function ended()
  session.fighting=false
  if not session.encounter then finishAll() end
  session.threat,session.hazard,session.survived=nil,nil,nil
 end
 bind('UNIT_HEALTH',health)
 bind('UNIT_AURA',protect)
 bind('UNIT_COMBAT',function(_,u,kind)
  if public(u)=='player' and session.me then hazard(public(kind)) end
 end)
 bind('UNIT_FLAGS UNIT_CONNECTION INCOMING_RESURRECT_CHANGED',flags)
 bind('UNIT_SPELLCAST_SENT',sent)
 bind('UNIT_SPELLCAST_SUCCEEDED UNIT_SPELLCAST_FAILED UNIT_SPELLCAST_INTERRUPTED',castResult)
 bind('ENCOUNTER_START',function(_,id)session.encounter=positive(id);session.fightAt=now() end)
 wrap('ENCOUNTER_END',function()session.encounter,session.fightAt=nil,nil;settle() end)
 wrap('PARTY_KILL',killed)
 wrap('PLAYER_DEAD',function()
  local r=current(session.me)
  if r then drop(r,'dead') end
  danger.clear()
 end)
 wrap('PLAYER_REGEN_DISABLED',function()
  if not session.fighting then
   if session.riskCount and session.riskCount>0 then
    for g,r in pairs(session.risk) do
     if not session.encounter and r.combat and not r.raised then drop(r,'unknown') end
    end
   end
   session.survived,session.relief=nil,nil
   session.fighting=true
   health(nil,'player')
  end
 end)
 wrap('PLAYER_REGEN_ENABLED',ended)
 wrap('PLAYER_STARTED_MOVING',settle)
 wrap('PLAYER_STOPPED_MOVING',settle)
 bind('GROUP_ROSTER_UPDATE',function()
  if session.risk then
   for g,r in pairs(session.risk) do
    if g~=session.me and not token(g,r.u) then drop(r,'unknown') end
   end
  end
 end)
end

-- Legacy public combat API only on clients exposing it. No internal log calls.
bind('COMBAT_LOG_EVENT_UNFILTERED',function()
 if C_CombatLog and C_CombatLog.IsCombatLogRestricted and read(C_CombatLog.IsCombatLogRestricted)~=false then return end
 local _,kind,_,src,n,_,_,dst,_,_,_,a,b,_,amount,e,extra,flag=CombatLogGetCurrentEventInfo()
 danger.log(public(kind),public(src),public(n),public(dst),public(a),public(b),public(amount),public(e),public(extra),public(flag))
 if not store.track then return end
 if not public(kind) or not player(src) or not player(dst) or not session.me or (dst~=session.me and src~=session.me) then return end
 local over
 if kind=='SWING_DAMAGE' then over=public(b)
 elseif kind=='SPELL_DAMAGE' or kind=='RANGE_DAMAGE' or kind=='SPELL_PERIODIC_DAMAGE' then over=public(e) end
 if type(over)=='number' and over>=0 and src~=dst then
  if src==session.me then personal(dst) else opponentDeath(src) end
 end
end)
bind('PVP_MATCH_ACTIVE',function()session.match=nil end)
bind('PVP_MATCH_COMPLETE',function(_,winner,duration)
 local kind=session.here.instance
 if (kind~='arena' and kind~='pvp') or session.match then return end
 local score=session.me and read(C_PvP and C_PvP.GetScoreInfoByPlayerGuid,session.me)
 if score and public(score.guid)~=session.me then score=nil end
 local side=score and public(score.faction)
 if side==nil and kind=='arena' then side=read(GetBattlefieldArenaFaction) end
 if (side~=0 and side~=1) or (public(winner)~=1 and public(winner)~=0) then return note('Outcome','unverified',nil,nil,'winning side unavailable') end
 local label=kind=='arena' and 'Arena' or 'Battleground'
 session.match=true
 local row=encounter(label..(winner==side and ' victory' or ' defeat'),nil,label)
 -- Whole-match figures can include time before login. Never add them to individual kill counts.
 if score and public(score.guid)==session.me then
  row.blows=public(score.killingBlows);row.honor=public(score.honorableKills)
 end
end)
-- Only the client's localized duel result, scoped to a native finish.
local function finishDuel()
 local m=session.result
 if not m or not session.duel or math.abs(session.duel-m.at)>2 then return end
 session.result,session.duel=nil,nil
 local name,realm=read(UnitFullName,'player')
 local function me(n) return n==name or realm and n==name..'-'..realm end
 if not name or (not me(m.w) and not me(m.l)) or me(m.w) and me(m.l) then return end
 local other=me(m.w) and m.l or m.w
 if duplicate('duel',other,3) then return end
 local guid
 local n,r=read(UnitFullName,'target')
 if n and r and n..'-'..r==other and read(UnitIsPlayer,'target') then guid=player(read(UnitGUID,'target')) end
 encounter(me(m.w) and 'Duel victory' or 'Duel defeat',resolve(guid,other),'Duel')
end
bind('DUEL_FINISHED',function()session.duel=now();finishDuel() end)
local system=handlers.CHAT_MSG_SYSTEM
handlers.CHAT_MSG_SYSTEM=function(event,text)
 if not public(text) then return end
 if store.track then
  local w,l=fields(DUEL_WINNER_KNOCKOUT,text)
  if not w then w,l=fields(DUEL_WINNER_RETREAT,text) end
  if clean(w) and clean(l) then session.result={w=clean(w),l=clean(l),at=now()};finishDuel();return end
 end
 system(event,text)
end
local function blank()
 return {version=1,enabled=true,track=true,days={},total={},first={},places={},opponents={},opponentCount=0,pvp={},head=0}
end
local function valid(d)
 return type(d)=='table' and d.version==1 and type(d.days)=='table' and type(d.opponents)=='table'
  and type(d.total)=='table' and type(d.first)=='table' and type(d.places)=='table' and type(d.pvp)=='table'
  and type(d.head)=='number' and type(d.opponentCount)=='number' and type(d.enabled)=='boolean' and type(d.track)=='boolean'
end
local function baseline()
 local a=anchor()
 local _,ilvl=read(GetAverageItemLevel)
 local day=clock()
 session={start=a,here=a,day=day,startDay=day,modernCraft=CPAPI.IsRetailVersion and F:IsEventRegistered('TRADE_SKILL_ITEM_CRAFTED_RESULT'),me=player(read(UnitGUID,'player')),balance=read(GetMoney),
  skills={},items={},itemCount=0,once={},fifo={},next=0,dead=read(UnitIsDeadOrGhost,'player'),
  hk=store.track and read(GetPVPSessionStats),ilvl=ilvl,last=not read(UnitIsAFK,'player') and now() or nil}
 session.fighting=read(UnitAffectingCombat,'player')
 skills(true);spec(true)
end
local combat='COMBAT_LOG_EVENT_UNFILTERED'
local private={CHAT_MSG_COMBAT_HONOR_GAIN=true,PLAYER_PVP_KILLS_CHANGED=true,DUEL_FINISHED=true,PVP_MATCH_COMPLETE=true,PVP_MATCH_ACTIVE=true}
local function listen()
 F:UnregisterAllEvents()
 if not store or not store.enabled then session=nil;live=false;return end
 local count=0
 for event in pairs(handlers) do
  if (store.track or not private[event]) and (event~=combat or type(CombatLogGetCurrentEventInfo)=='function') then
   if CPAPI.IsEventValid(event) then
    local ok
    if F.RegisterUnitEvent and (event=='UNIT_COMBAT' or event:find('^UNIT_SPELLCAST_')) then
     ok=pcall(F.RegisterUnitEvent,F,event,'player')
    else ok=pcall(F.RegisterEvent,F,event) end
    if ok and (not F.IsEventRegistered or F:IsEventRegistered(event)) then count=count+1
    else note('Source','blocked',nil,nil,event) end
   end
  end
 end
 note('Init','observed',nil,count,'registered / outcomes pending')
 if F.IsEventRegistered and not F:IsEventRegistered(combat) then note('Source','unverified',nil,nil,'no public combat log / attribution limited') end
 if not session and read(IsPlayerInWorld) then baseline();live=true end
end
function C.Data() return store end
function C.Enable(k,v)
 if not store or (k~='enabled' and k~='track') then return end
 store[k]=not not v
 if session and k=='track' then
  if not v then danger.clear() end
  session.hk=v and read(GetPVPSessionStats);session.group=nil;session.honor=nil;session.duel=nil;session.result=nil
 end
 listen()
 note('Config',store[k]==v and 'observed' or 'mismatch',v,store[k],k)
end
function C.Reset()
 if C.InvalidateSearch then C.InvalidateSearch() end
 local d=blank()
 if store then d.enabled,d.track=store.enabled,store.track end
 ConsolePortChronicle=d;store=d;session=nil;live=false
 listen()
 note('Config',ConsolePortChronicle==d and not next(d.days) and 'observed' or 'mismatch',0,0,'character reset')
end
bind('PLAYER_ENTERING_WORLD',function()
 if not session then baseline() else
  location();session.last=nil;session.balance=read(GetMoney);session.me=player(read(UnitGUID,'player')) or session.me
 end
 live=true
end)
bind('PLAYER_LEAVING_WORLD PLAYER_LOGOUT',function()
 active();danger.clear();live=false
 if session then session.last=nil end
 if store~=ConsolePortChronicle then note('Save','failed',true,false,'owner lost');return end
 if session and session.active then
  local d=session.active
  store.receipt={d.key,store.total.days,d.s.quests,d.s.pvp}
  note('Save','unverified',store.total.days,nil,'await next load')
 end
end)
local quiet={UNIT_HEALTH=true,UNIT_COMBAT=true,UNIT_AURA=true,UNIT_FLAGS=true,UNIT_CONNECTION=true,
 UNIT_SPELLCAST_SENT=true,UNIT_SPELLCAST_SUCCEEDED=true,UNIT_SPELLCAST_INTERRUPTED=true,UNIT_SPELLCAST_FAILED=true}
local function handle(_,event,...)
 if not store or not store.enabled then return end
 if event=='PLAYER_ENTERING_WORLD' or event=='PLAYER_LOGOUT' or event=='PLAYER_LEAVING_WORLD' then
  handlers[event](event,...);return
 end
 if not live or not session then return end
 if not quiet[event] and event~=combat and event~='ITEM_DATA_LOAD_RESULT' and event~='SKILL_LINES_CHANGED' then active() end
 local before=session.changes
 handlers[event](event,...)
 if session.changes~=before or event=='QUEST_DATA_LOAD_RESULT' then
  if C.InvalidateSearch then C.InvalidateSearch() end
  if C.Changed then C.Changed() end
 end
end
F:SetScript('OnEvent',function(...)
 local ok=pcall(handle,...)
 if not ok then note('Event','failed',nil,nil,select(2,...)) end
end)
local function load()
 if ConsolePortChronicle==nil then ConsolePortChronicle=blank() end
 local d=ConsolePortChronicle
 if type(d)=='table' and d.version==1 and type(d.days)=='table' and type(d.total)=='table' then
  -- Optional tables may be missing in partial saves. Never replace a
  -- conflicting owner or infer a historical count from an absent value.
  for _,k in ipairs({'first','places','opponents','pvp'}) do
   if d[k]==nil then d[k]={};note('Save','incomplete',nil,nil,'missing '..k) end
  end
  if d.head==nil and type(d.pvp)=='table' and not next(d.pvp) then d.head=0 end
  if d.opponentCount==nil and type(d.opponents)=='table' then
   local n=0;for _ in pairs(d.opponents) do n=n+1 end;d.opponentCount=n
  end
 end
 if not valid(d) then note('Save','failed',1,nil,'invalid or newer schema retained');return end
 store=d
 note('History',store==ConsolePortChronicle and 'observed' or 'mismatch',1,d.version,'schema and owner retained')
 if d.receipt then
  local a=d.receipt
  local day=type(a)=='table' and d.days[a[1]]
  if type(day)=='table' and type(a[1])=='string' and a[1]<clock() then seal(day) end
  local ok=type(day)=='table' and type(day.s)=='table' and d.total.days==a[2] and day.s.quests==a[3] and day.s.pvp==a[4]
  note('Save',ok and 'restored' or 'mismatch',nil,d.total.days,'last saved chapter')
 end
 listen()
end
-- World is load-on-demand. Read per-character data after its own saved-variable boundary.
local addon=...
local dispatch=F:GetScript('OnEvent')
local initialized,retried
function C.EnsureLoaded(edge)
 local fallback=not initialized and edge~='ADDON_LOADED'
 if not initialized then
  initialized=true
  if edge~='ADDON_LOADED' then
   note('Init','unverified',nil,nil,'missing load edge / '..edge)
   if CPAPI.JournalAdventure then pcall(CPAPI.JournalAdventure,'chronicle','loadUnverified',edge) end
  end
  F:UnregisterAllEvents()
  F:SetScript('OnEvent',dispatch)
  note('Init','attempt',nil,nil,edge)
  if not pcall(load) then
   store=nil
   note('Init','failed',nil,nil,'character load')
   F:UnregisterAllEvents()
   if not retried then
    initialized=nil
    retried=true
    F:RegisterEvent('PLAYER_ENTERING_WORLD')
    F:SetScript('OnEvent',function(frame,event,...)
     if C.EnsureLoaded(event) and not live then dispatch(frame,event,...) end
    end)
   end
   return false
  end
 end
 local ready=store~=nil and store==ConsolePortChronicle
 if edge=='panel' and CPAPI.JournalAdventure then
  pcall(CPAPI.JournalAdventure,'chronicle',ready and 'ownerReady' or 'ownerFailed',ready and (not store.enabled and 'paused' or live and 'active' or 'await world') or 'no owner')
 end
 if (retried or fallback) and ready then
  note('Init','restored',true,true,'verified character owner')
  retried=nil
 end
 if fallback and not ready then note('Init','incomplete',true,false,'owner unavailable / '..edge) end
 note('Ready',ready and 'observed' or 'incomplete',true,ready,edge)
 return ready
end
-- Some load-on-demand sessions have no matching ADDON_LOADED receipt.
-- Both world entry and opening the real panel are past the save boundary.
F:RegisterEvent('ADDON_LOADED')
F:RegisterEvent('PLAYER_ENTERING_WORLD')
F:SetScript('OnEvent',function(frame,event,name,...)
 if event=='ADDON_LOADED' then
  if type(name)=='string' and name:lower()==addon:lower() then C.EnsureLoaded(event) end
 elseif event=='PLAYER_ENTERING_WORLD' and C.EnsureLoaded(event) and not live then
  dispatch(frame,event,name,...)
 end
end)
