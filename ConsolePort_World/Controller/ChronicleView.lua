-- Build prose and indexes on demand. No saved copies of generated pages.
local C=CPAPI.GetEnv(...).Adventure.Chronicle
local floor,min,max=math.floor,math.min,math.max
local function sorted(t)
 local keys={}
 for k in pairs(t) do if type(k)=='string' then keys[#keys+1]=k end end
 table.sort(keys)
 return keys
end
local function trim(s) return (s:gsub('^ +',''):gsub(' +$','')) end
local function join(...)
 local list={}
 for i=1,select('#',...) do local v=select(i,...);if v and v~='' then list[#list+1]=v end end
 return table.concat(list,' · ')
end
local function most(t)
 local key,n
 for k,v in pairs(t or {}) do
  if type(k)=='string' and (not n or v>n or v==n and k<key) then key,n=k,v end
 end
 return key and key..' ('..n..')'
end
local labels={
 survived='Dangerous encounters survived',critical='Critical survivals',nearDeath='Near-death survivals',closeCall='Close encounters survived',
 lowest='Lowest observed health survived',survivedPvP='Survivals with player damage',survivedPvE='Survivals with creature damage',
 environment='Environmental survivals',receivedAid='Survivals with outside assistance',selfRecovery='Self-healing during survival',
 aided='Emergency assistance episodes',aidRecovery='Effective healing followed by recovery',warded='Protective interventions',
 cleansed='Emergency dispels',covered='Attackers defeated during assistance',allySurvived='Allies observed surviving after assistance',
 allyFell='Allies who later fell',revivals='Resurrection offers followed by return to life',riskFold='Encounter details summarized',
 adventure='Adventure',days='Adventure days',level='Recorded level',maximum='Maximum level',levels='Levels gained',
 quests='Quests completed',access='Attunement quests',story='Campaign quests',zones='Zone visits (unique per day)',
 places='New places recorded',city='Capital visits recorded',homeland='Homeland visits recorded',path='New flight paths',
 journeys='Journeys',returning='Returns after 30 days',flight='Taxi departures',landed='Taxi landings',
 inn='Inn visits',explored='Native discoveries',rest='Rest areas',home='Rest in bind area',visits='Instance visits',boss='Boss victories',wipe='Failed encounters',
 raid='Raid completions',dungeon='Dungeon completions',raidBoss='Raid boss',partyBoss='Dungeon boss',enemies='Personal creature kills',
 elite='Notable enemy',deaths='Deaths',ability='Ability changes',talent='Talent changes',spec='Specialization changes',
 gear='Notable equipment',upgrade='Equipped item level increases',profession='Profession starts observed',skill='Skill gained',
 recipe='Recipes learned',craft='Craft notices',standing='Standing changes',exalted='Exalted',achievement='Achievements',
 mount='Mounts',toy='Toys',pet='Pets',title='Titles',appearance='Appearance sources',collections='Collection additions',
 earned='Quest rewards',net='Net balance change',purchase='Auction purchases',pvp='Recorded PvP outcomes',
 unique='Distinct opponents per day',newOpponent='First recorded opponents',hk='Honorable kills (native total change)',
 seconds='Observed activity intervals',sale='Auction sales',spent='Personal repairs confirmed',gather='Gathering skill milestones',
}
local function label(k) return labels[k] or k:find('^route/') and 'Final listed quest' or (k:find('^skill/') and 'Skill milestone') or k end
-- A chapter is a projection of schema 1. Never rewrite a saved chapter to render it.
-- Only retain short, already clean strings. No mixed input/output keys.
local cleanCache,cleanCount={},0
local function safe(v)
 if type(v)=='number' then return tostring(v) end
 if type(v)~='string' then return '' end
 if cleanCache[v] then return v end
 if not v:find('[|%z\1-\31\127]') and not v:find('→',1,true) and not v:find('^ ') and not v:find(' $') and not v:find('  ') then
  if #v<=96 then
   if cleanCount==384 then cleanCache={};cleanCount=0 end
   cleanCache[v]=true;cleanCount=cleanCount+1
  end
  return v
 end
 return trim((v:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|H.-|h(.-)|h','%1')
  :gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('[|%z\1-\31\127]',' '):gsub('→','to'):gsub(' +',' ')))
end
local function chapter(d,key)
 if type(d)~='table' then return end
 if type(d.s)=='table' and type(d.events)=='table' and d.key==key then return d end
 C.Note('Save','incomplete',nil,nil,'partial chapter')
 local a={}
 for k,v in pairs(d) do a[k]=v end
 a.key=key
 for _,k in ipairs({'s','events'}) do if type(a[k])~='table' then a[k]={} end end
 return a
end
local function subject(d)
 local n=d and safe(d.hero) or ''
 if n=='' then n=safe((UnitName or UnitFullName)('player')) end
 return n~='' and n or 'The adventurer'
end
local months={'January','February','March','April','May','June','July','August','September','October','November','December'}
local function dateText(k)
 local y,m,n=k:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
 return months[tonumber(m)] and tonumber(n)..' '..months[tonumber(m)]..', '..y or safe(k)
end
-- Build one chronological reading of the retained evidence. No generated text,
-- chain index, or current player progression is written back to old chapters.
local function num(n) return type(n)=='number' and n>0 and n%1==0 and n end
local function part(s) return s:match('^(.-) · (.+)$') end
local function placeName(s)
 local region,place=part(s)
 return place or region or s
end
local function variant(d)
 local y,m,n=safe(d.key):match('^(%d+)%-(%d+)%-(%d+)$')
 if not y then return 0 end
 if tonumber(m)<3 then m=m+12;y=y-1 end
 return n+floor((153*(m-3)+2)/5)+365*y+floor(y/4)-floor(y/100)+floor(y/400)
end
local function title(d,events)
 local area,target=safe(d.from),safe(d.to)
 local visit,site,combat,goal,boss,attempt,rest,rare
 for _,v in ipairs(events or d.events) do
  if type(v)=='table' and type(v[3])=='string' then
   if v[2]=='rest' or v[2]=='home' then rest=safe(v[3]) end
   if v[2]=='elite' and v[7]=='rare' then rare=safe(v[3]) end
   if v[2]=='wipe' then attempt=part(safe(v[3])) or safe(v[3]) end
   if v[2]=='goal' and not goal then goal=safe(v[3]) end
   if v[2]=='boss' then boss=part(safe(v[3])) or safe(v[3]) end
  end
  if type(v)=='table' and (v[2]=='dungeon' or v[2]=='raid' or v[2]=='visits' or v[2]=='explored') and type(v[3])=='string' then
   local k,n=v[2],safe(v[3])
   if n~='' then
    if k=='dungeon' or k=='raid' then
    local site=part(n) or n
    if boss and boss~='' and #boss+#site<58 then return boss..' and '..site:gsub('^The ','the ') end
    return site
   end
    if k=='visits' then visit=part(n) or n
    elseif k=='explored' then site=n end
   end
  end
 end
 if goal and goal~='' then return 'The Search for '..goal end
 if attempt and attempt~='' and not boss then return 'The Stand against '..attempt end
 local h=d.highlight
 if type(h)=='table' then combat=safe(h.sub or h.z) end
 if d.s.boss and visit then return (visit:match('^The ') and 'Into the '..visit:sub(5) or 'Into '..visit) end
 if combat and combat~='' and d.s.pvp and not d.s.explored then return 'Encounters in '..combat end
 if rare and site and #rare+#site<48 then return rare..' and the Road to '..site end
 if d.s.explored and site then
  if area~='' and area==target and not d.s.journeys then return 'Exploring '..area end
  return 'Discovering '..site
 end
 if d.s.journeys and target~='' and area~='' and area~=target then return 'The Road to '..target end
 if d.s.levels and d.finish then return 'Reaching Level '..safe(d.finish) end
 if visit then return 'A Visit to '..visit end
 if rest and rest~='' and #d.events==1 then return 'A Pause in '..rest end
 if type(d.s.appearance)=='number' and d.s.appearance>2 and area~='' then return 'Finery of '..area end
 if area~='' then
  local forms={'A Day in ','Adventures in ','Travels in '}
  return forms[variant(d)%3+1]..area
 end
 return d.s.quests and 'A Day of Quests' or 'An Adventure in Azeroth'
end
local function identity(p)
 return safe(join(p.n and (p.n..(p.realm and '-'..p.realm or '')) or 'Unknown opponent',p.l and 'Level '..p.l,p.r,p.c,p.f))
end
local function nameOf(v)
 if type(v[3])~='string' then return end
 if v[2]=='quests' and v[4] and v[3]:match('^Quest #%d+$') then return safe(C.QuestTitle(v[4]) or v[3]) end
 return safe(v[3])
end
local function list(a)
 if #a<2 then return a[1] or '' end
 return table.concat(a,', ',1,#a-1)..(#a>2 and ', and ' or ' and ')..a[#a]
end
local function article(s)
 return (s:find('^[aeiouAEIOU]') and 'an ' or 'a ')..s
end
local actions={
 visits='visited',flight='took flight from',landed='landed in',inn='stopped at the inn in',rest='rested in',home='rested in',
 city='visited',homeland='visited',returning='returned to',dungeon='finished a dungeon in',raid='completed a raid in',
 explored='discovered',places='visited',path='found a flight path in',spec='changed specialization to',
 gear='acquired',recipe='learned to make',achievement='earned',profession='took up',purchase='bought',
 title='gained the title',craft='crafted',deaths='died in',elite='defeated'
}
local outcomes={['Killing blow']='landed the killing blow against',Assist='assisted in the defeat of',
 ['Duel victory']='won a duel against',['Duel defeat']='lost a duel to',['PvP death']='fell to'}
local matchesWon={['Arena victory']='won an arena match',['Arena defeat']='lost an arena match',
 ['Battleground victory']='won a battleground match',['Battleground defeat']='lost a battleground match'}
local function forDay(d,source)
 local rows,seen={},false
 local h=d.highlight
 local function add(r)
  if type(r)~='table' or r.date~=d.key or type(r.result)~='string' then return end
  if type(h)=='table' and (r==h or r.time==h.time and r.result==h.result and type(r.p)=='table' and type(h.p)=='table' and r.p.key and r.p.key==h.p.key) then seen=true end
  rows[#rows+1]=r
 end
 if source then for _,r in ipairs(source) do add(r) end
 else
  local data=C.Data()
  if data and (d.s.pvp or h) then
   for i=#data.pvp-1,0,-1 do add(data.pvp[(data.head-1-i)%1024+1]) end
  end
 end
 if not seen and type(h)=='table' and h.result and (not h.date or h.date==d.key) then rows[#rows+1]=h end
 return rows
end

local function number(n) return ({'one','two','three','four','five','six','seven','eight','nine','ten'})[n] or tostring(n) end
local function cap(x) return (x:gsub('^[a-z]',string.upper)) end
local function mid(x) return (x:gsub('^The ','the ')) end
local function plural(n,one,many) return n==1 and one or many end
local function endmark(x) return x:find('[%.!%?]$') and x or x..'.' end
local function timeOf(t)
 local h,m
 if type(t)=='string' then h,m=t:match('^(%d%d):(%d%d)$') end
 if h and h<'24' and m<'60' then return 60*h+m end
 return -1
end
local function order(a,b)
 if a.at==b.at then return a.seq<b.seq end
 return a.at<b.at
end
local function character(d)
 local v=type(d.voice)=='table' and d.voice or {}
 local role=safe(v[2])
 local race=safe(v[3])
 local person=trim(race..' '..role)
 local level=num(d.start) and 'level '..d.start or ''
 if level~='' then person=level..' '..(person~='' and person or 'adventurer') end
 local detail=person~='' and article(person) or ''
 if detail~='' and safe(v[4])~='' then detail=detail..' of the '..safe(v[4]) end
 return role~='' and 'the '..role or 'the adventurer',detail,d.sex==2 and 'he' or d.sex==3 and 'she' or nil
end
local function rival(r,short,grouped)
 local p=type(r.p)=='table' and r.p or {}
 local n=safe(p.n)
 if n=='' then n='an unidentified opponent' elseif safe(p.realm)~='' then n=n..'-'..safe(p.realm) end
 local desc=trim((num(p.l) and 'level '..p.l..' ' or '')..safe(p.r)..' '..safe(p.c))
 if desc~='' and not short then
  if num(p.l) and not p.r and not p.c then desc=desc..' opponent' end
  local detail=article(desc)..(safe(p.f)~='' and ' of the '..safe(p.f) or '')
  n=grouped and n..' ('..detail..')' or n..', '..detail
 end
 return n
end

-- Keep source order within a minute. Only the book's existing date index or
-- the export iterator supplies an earlier chapter, never another character.
local neighbor,days
-- Standalone requests have no open calendar. Resolve the preceding calendar
-- day directly. The reader and streaming exporter already have a sorted index.
local function yesterday(key)
 local y,m,d=key:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
 if not y then return end
 y,m,d=tonumber(y),tonumber(m),tonumber(d)-1
 if d==0 then
  m=m-1
  if m==0 then y,m=y-1,12 end
  local leap=y%4==0 and (y%100~=0 or y%400==0)
  d=({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m]
 end
 if d then return ('%04d-%02d-%02d'):format(y,m,d) end
end
local function percentText(n)
 if n<1 then return 'less than 1%' end
 if n*10==floor(n*10) then return n..'%' end
 return 'less than '..(floor(n)+1)..'%'
end
local function actor(p,default)
 if not p or not p.n then return default end
 local what=trim(safe(p.r)..' '..safe(p.c))
 return safe(p.n)..(what~='' and ', '..article(what)..',' or '')
end
local function assistance(a)
 local t={}
 for _,p in ipairs(a.others or {}) do
  if not p.self then t[#t+1]=safe(p.n or 'another adventurer') end
 end
 return list(t)
end
local function dangerLine(a,k,ref)
 local where=a.z and ' in '..mid(safe(a.z)) or ''
 local friend=actor(a.person,'a fellow adventurer')
 if k=='revivals' then
  return ref()..' offered '..safe(a.raise or 'resurrection')..' to '..friend:gsub(',$','')..'. The fallen adventurer returned to life'..where
 end
 local low=percentText(a.low)
 local helpers=assistance(a)
 local x=a.ours or {}
 if k=='survived' then
  local enemy=a.enemy and safe(a.enemy.n)
  local subject=ref()
  local line
  if a.source=='environment' and enemy then
   line=subject..' survived '..enemy..where..' with '..low..' health remaining'
  elseif enemy and enemy~='' then
   local foe=actor(a.enemy,'an adversary'):gsub(',$','')
   line=subject..' survived a clash'..where..' with '..foe..'. At one point, '..low..' health remained'
  else
   line=subject..(a.low<2 and ' narrowly survived an encounter' or ' survived a dangerous encounter')..where..' after dropping to '..low..' health'
  end
  if helpers~='' then
   local single=#a.others==1 and a.others[1]
   if single and single.heal then line=line..'. '..helpers..' provided healing'
   elseif single and type(single.guard)=='string' then line=line..'. '..helpers..' lent protection with '..safe(single.guard)
   else line=line..'. '..helpers..' came to help' end
  end
  if x.heal then line=line..'. '..ref()..(helpers~='' and ' also used ' or ' used ')..safe(type(x.heal)=='string' and x.heal or 'a healing spell')..' for healing'
  elseif type(x.guard)=='string' then line=line..'. '..ref()..' used '..safe(x.guard)..' for protection' end
  return line
 end
 local actions={}
 local patient=safe(a.person and a.person.n or 'the wounded adventurer')
 if x.heal then actions[#actions+1]=a.recovery and 'helped the wounded adventurer recover' or 'provided healing'
 elseif type(x.cast)=='string' then actions[#actions+1]='cast '..safe(x.cast) end
 if x.guard then actions[#actions+1]=type(x.guard)=='string' and 'cast '..safe(x.guard) or 'offered protection' end
 if x.dispel then actions[#actions+1]='dispelled '..safe(x.removed or 'a harmful effect') end
 if x.kill then actions[#actions+1]='defeated '..safe(type(x.kill)=='string' and x.kill or 'an attacker') end
 local intro=a.z and 'In '..mid(safe(a.z))..', ' or ''
 local subject=ref(intro~='')
 local line=intro..subject..' came to the aid of '..friend..(friend:sub(-1)==',' and '' or ',')..' whose health had fallen to '..low
 if x.guard and not x.heal and #actions==1 then
  line=intro..subject..' '..actions[1]..(type(x.guard)=='string' and ' on ' or ' to ')..friend..(friend:sub(-1)==',' and '' or ',')..' whose health had fallen to '..low
 elseif #actions>0 then line=line..'. '..ref()..' '..list(actions) end
 if helpers~='' then line=line..'. '..helpers..' also lent aid' end
 if a.out=='dead' then return line..', but '..patient..' later fell in the same encounter' end
 if a.out=='alive' then return line..(a.together and '. Both survived the encounter' or '. '..cap(patient)..' survived the encounter') end
 return line
end

local function compose(d,source,previous)
 local who,s=subject(d),d.s
 local role,bio,pronoun=character(d)
 local data=C.Data()
 local first=data and data.first.adventure
 local debut=type(first)=='table' and first[1]==d.key
 local start,last=safe(d.beganInside or d.from),safe(d.to)
 local seed=variant(d)
 local growth=num(s.levels) or num(s.quests)
 local expedition=num(s.wipe) or num(s.boss) or num(s.raid) or num(s.dungeon)
 local busy=expedition or growth or num(s.deaths) or num(s.pvp) or num(s.goal)
 local v=type(d.voice)=='table' and d.voice or {}
 local yesterdayKey=type(d.key)=='string' and yesterday(d.key)
 local prior=yesterdayKey and data and data.days and data.days[yesterdayKey]
 local same=type(prior)=='table' and start~='' and safe(prior.to)==start and subject(prior)==who
 local restrained=v.expression=='Reserved' or v.expression=='Stoic' or v.habit=='Disciplined' or v.mood=='Solemn'
 local lively=v.habit=='Cheerful' or v.mood=='Excited' or v.expression=='Playful'
 local ordinary=0
 local paragraphs,phrases,events={},{},{}
 local topic,bytes,turns=nil,0,0
 local lastRef=who
 local cycle=pronoun and {pronoun,role,pronoun,who} or {role,'the adventurer',who}
 local introduced=start~='' or debut and bio~=''
 local function ref(inline)
  if not introduced then introduced=true;return who end
  turns=turns+1
  local x=cycle[(turns-1)%#cycle+1]
  if x==lastRef then x=x==role and who or role end
  lastRef=x
  return inline and x or cap(x)
 end
 local function flush()
  if #phrases>0 then paragraphs[#paragraphs+1]=table.concat(phrases,' ');phrases={};bytes=0 end
 end
 local lastPhrase,lead
 local function say(group,line)
  if not line or line=='' then return end
  if #phrases>0 and (bytes+#line>410 or #phrases>=4 or topic and group~=topic and #phrases>=2) then flush() end
  local text=endmark(line)
  local word=text:match('^(%S+)')
  if word==lead and lastPhrase and lastPhrase:sub(1,#role+1)==cap(role)..' ' and text:sub(1,#role+1)==cap(role)..' ' then
   text=who..text:sub(#role+1);lastRef=who
  end
  lead=text:match('^(%S+)')
  if lastPhrase==text then C.Note('Story','unverified',nil,nil,'repeated wording') end
  if text:find('%f[%d]1 enemies') or text:find('  ',1,true) or text:find(' ,',1,true) then
   C.Note('Story','unverified',nil,nil,'sentence formatting')
  end
  lastPhrase=text
  phrases[#phrases+1]=text;bytes=bytes+#text;topic=group
 end
 local origin=start~='' and ' in '..start or ''
 if debut and bio~='' then say(nil,who..', '..bio..', began the day'..origin)
 elseif start~='' then
  if num(d.start) and num(s.levels)==1 then say(nil,who..' began the day'..origin..' at level '..d.start)
  elseif same and (v.spec or v.expression or v.habit or s.quests and prior.s and prior.s.quests) then
   say(nil,who..' was still'..origin..' when the next chapter opened')
  elseif v.returning and start~='' then say(nil,'For '..who..', '..mid(start)..' was familiar ground')
  elseif v.spec and v.spec~='' and safe(v[2])~='' and not s.spec then
   say(nil,who..', '..article(trim(safe(v[3])..' '..safe(v.spec)..' '..safe(v[2])))..', began the day'..origin)
  elseif restrained then say(nil,who..origin..'. Here begins the day’s account')
  elseif v.habit=='Studious' and start~='' then say(nil,'The first entry in '..who..(who:match('[sS]$') and '’' or '’s')..' ledger comes from '..mid(start))
  elseif lively and start~='' then say(nil,'From '..mid(start)..' comes another chapter in the tale of '..who)
  elseif seed%3==0 then say(nil,'The day began for '..who..origin)
  elseif seed%3==1 then say(nil,who..(who:match('[sS]$') and "'" or "'s")..' travels began'..origin)
  else say(nil,who..' began the day'..origin) end
 end

 local function add(v,k,n,t,r)
  events[#events+1]={at=timeOf(t),seq=#events+1,v=v,k=k,name=n,tag=v and safe(v[7]) or '',pvp=r}
 end
 local function invalid(reason) C.Note('Source','incomplete',nil,nil,reason) end
 for _,e in ipairs(d.events) do
  if type(e)=='table' and type(e[2])=='string' then
   local n=nameOf(e)
   if n and n~='' then
    if n:match('^[a-zA-Z]+ #%d+$') and e[2]~='quests' then
     C.Note('Source','unverified',nil,nil,'name unavailable')
    elseif e[2]=='appearance' or e[2]=='gear' then
     ordinary=ordinary+1
     local later=d.events[_+1]
    local worn=e[2]=='gear' and type(later)=='table' and later[2]=='upgrade' and later[4] and later[4]==e[4]
    if worn or ordinary<=2 and (not expedition or e[2]=='gear') then add(e,e[2],n,e[1]) end
    else add(e,e[2],n,e[1]) end
   else invalid('detail missing') end
  else invalid('invalid detail') end
 end
 if type(d.danger)=='table' then
  for _,v in ipairs(d.danger) do
   local a=type(v)=='table' and v[8]
   if type(a)=='table' and (v[2]=='revivals' and a.out=='returned' or type(a.low)=='number' and a.low>0 and a.low<10 and
    (v[2]=='survived' and a.out=='alive' or v[2]=='aided' and type(a.ours)=='table')) then
    add(v,v[2],safe(v[3]),v[1])
   else invalid('invalid encounter summary') end
  end
 end
 for _,r in ipairs(forDay(d,source)) do
  if outcomes[r.result] or matchesWon[r.result] then add(nil,'pvp','',r.time,r)
  else invalid('invalid encounter type') end
 end
 table.sort(events,order)
 -- Condense only the display stream. Keep original event order, counts and credits.
 do
  local output,lastSite,loss,lastTrip={},nil,nil,nil
  for _,ev in ipairs(events) do
   local k,n=ev.k,ev.name
   local keep=true
   if loss and (ev.at<loss.at or ev.at-loss.at>90) then loss=nil end
   if k=='journeys' then
    local from,to=n:match('^(.+) to (.+)$')
    if loss and from and from~=to and to==loss.site then
     loss.returnFrom=from;lastSite,lastTrip=to,n;keep=false
    elseif from and (from==to or lastSite==to or n==lastTrip) then keep=false
    elseif from then
     lastSite,lastTrip=to,n
     if loss then
      if from~=loss.site then loss=nil end
     end
    end
   elseif k=='visits' or k=='places' or k=='city' or k=='homeland' then
    local site=part(n) or n
    if k=='places' and select(2,part(n)) then site=n end
    if site==lastSite or loss and site==loss.site then keep=false end
    lastSite=site
   elseif k=='wipe' then
    local enemy,area=part(n)
    loss=area and ev.at>=0 and {site=part(area) or area,foe=enemy,at=ev.at} or nil
    lastTrip=nil
   elseif k=='boss' then
    local enemy,area=part(n)
    local site=area and (part(area) or area)
    if loss and site==loss.site and ev.at>=loss.at and loss.at>=0 then
     ev.rematch=enemy==loss.foe
     ev.returnFrom=loss.returnFrom
     if ev.rematch then loss=nil else loss.returnFrom=nil end
    else loss=nil end
    lastSite,lastTrip=site,nil
   elseif k=='dungeon' or k=='raid' or k=='flight' or k=='landed' then
    lastSite,lastTrip,loss=nil,nil,nil
   end
   if keep then output[#output+1]=ev end
  end
  events=output
 end
 local nextIDs,predecessors={},{}
 local function track(v,at,prior)
  local id=num(v[4])
  if not id then return end
  if nextIDs[id]==nil then nextIDs[id]=C.NextQuest(id) or false end
  local child=nextIDs[id]
  if child and child~=id then predecessors[child]={at=at,prior=prior} end
 end
 if s.quests and data and data.days then
  local key=previous
  if key==nil and data.days[d.key]==d then key=days and neighbor(d.key,-1) or yesterday(d.key) end
  local older=key and key<d.key and data.days[key]
  if type(older)=='table' and type(older.events)=='table' then
   for _,v in ipairs(older.events) do if type(v)=='table' and v[2]=='quests' then track(v,-1,true) end end
  end
 end
 local seen,counts={},{}
 local function questLine(group)
  local groups,byName={},{}
  for _,e in ipairs(group) do
   local n,id=e.name,num(e.v[4])
   local parent=id and predecessors[id]
   local linked=parent and (parent.prior or parent.at>=0 and parent.at<=e.at)
   local x=byName[n]
   if not x then
    x={name=n,count=0,same=true,stages=true,prior=linked and parent.prior,continued=linked}
    byName[n]=x;groups[#groups+1]=x
   elseif not id or not x.id or nextIDs[x.id]~=id or not linked then x.stages=false end
   if x.count>0 and (not id or x.id~=id) then x.same=false end
   x.id=id;x.count=x.count+1
   track(e.v,e.at,false)
  end
  local names={}
  for _,x in ipairs(groups) do
   local n=x.name
   if n:match('^Quest #%d+$') then n=plural(x.count,'a quest',number(x.count)..' quests')
   elseif x.count>1 then
    if x.stages then n=number(x.count)..' stages of '..n
    elseif x.same then n=n..(x.count==2 and ' twice' or ' '..number(x.count)..' times')
    else n=number(x.count)..' quests bearing the name “'..n..'”' end
   end
   names[#names+1]=n
  end
  local tag=group[1].tag
  local text=list(names)
  if #groups>1 and groups[1].count>1 then
   local equal,stages=true,{}
   for i,x in ipairs(groups) do
    if not x.stages or x.count~=groups[1].count then equal=false;break end
    stages[i]=x.name
   end
   if equal then text=number(groups[1].count)..' stages each of '..list(stages) end
  end
  if tag~='' then
   local route=tag:match('^(.-) · final listed quest')
   if route then return ref()..' completed '..text..', the last listed quest for '..route end
   return ref()..' completed the '..tag:lower()..(#group>1 and 's ' or ' ')..text
  end
  if #groups==1 and groups[1].prior and (groups[1].count==1 or groups[1].stages) then return 'Continuing an earlier quest line, '..ref(true)..' completed '..text end
  if #group==1 and groups[1].continued then return ref()..' completed another step in the same quest line, '..text end
  if #group>1 and #groups==#group then
   local sequence=true
   for i=2,#group do
    if group[i-1].at<0 or not num(group[i].v[4]) or nextIDs[group[i-1].v[4]]~=group[i].v[4] then sequence=false;break end
   end
   if sequence then return (groups[1].prior and 'Continuing an earlier quest line, '..ref(true) or ref())..' completed '..list(names)..' as part of the same quest line' end
  end
  local nth=counts.quests
  if nth==1 then return ref()..' completed '..text end
  if nth%3==2 then return ref()..' also finished '..text end
  if nth%3==0 then return 'The day’s other quests included '..text end
  return ref()..' finished '..text
 end
 local named,whereLast,lastDuel={},nil,nil
 local function duel(r)
  local action=outcomes[r.result]
  local where=safe(r.sub or r.z)
  local loc=where~='' and where~=whereLast and 'In '..mid(where)..', ' or ''
  whereLast=where
  local p=type(r.p)=='table' and r.p or {}
  local brief=p.key and named[p.key]==safe(p.n)
  if p.key then named[p.key]=safe(p.n) end
  local opponent=rival(r,brief)
  if not action then
   return ref()..' '..matchesWon[r.result]..(where~='' and ' in '..mid(where) or '')
  end
  if p.key and r.reversal and (r.result=='Killing blow' or r.result=='Duel victory') then
   local pron=pronoun=='he' and 'him' or pronoun=='she' and 'her' or role
   local name=brief and opponent or safe(p.n)
   if name~='' and brief then
    lastRef=who
    return loc..who..' '..action..' '..name..', who had previously defeated '..pron
   end
   return loc..ref(loc~='')..' '..action..' '..opponent..'. This opponent had defeated '..role..' before'
  end
  if r.result=='Assist' and brief then lastRef=role;return cap(role)..' also assisted in the defeat of '..opponent..(loc~='' and ' in '..mid(where) or '') end
  local line=loc..ref(loc~='')..' '..action..' '..opponent
  if p.key and num(r.visit) and r.visit>1 and not brief then line=line..'. The two had met before' end
  return line
 end
 local function describe(e)
  local k,n,v=e.k,e.name,e.v
  if k=='journeys' then
   local a,b=n:match('^(.+) to (.+)$')
   return 'road',a and ref()..' travelled from '..a..' to '..b or ref()..' travelled through '..n
  elseif k=='talent' then
   local gain,name,rank=v[8],safe(v[9]),num(v[10])
   if not num(gain) then
    if type(gain)=='number' and gain<0 and n=='0 points allocated' then return 'growth',ref()..' reset all talents' end
    return -- legacy total only
   end
   local action='invested '..plural(gain,'another talent point',number(gain)..' more talent points')
   if name~='' and rank then action=rank==1 and 'learned the talent '..name or 'advanced to rank '..rank..' in '..name end
   return 'growth',(v[11]==true and 'Following the chosen talent plan, '..ref(true) or ref())..' '..action
  elseif k=='standing' then
   local faction,standing=part(n)
   if standing and standing:match('^Renown %d+$') then return 'training',ref()..' reached '..standing..' with '..faction end
   if standing and not standing:match('^%d+$') then return 'training','Standing with '..faction..' reached '..standing end
   return 'training','Standing with '..(faction or n)..' changed'
  elseif k=='skill' or k=='upgrade' then
   local what,values=part(n)
   local a,b
   if values then a,b=values:match('^([%d%.]+) to ([%d%.]+)$') end
   local change=a and ' from '..a..' to '..b or ''
   if k=='skill' then return 'training',ref()..' improved '..(what or n)..change end
   return 'gear',ref()..' equipped '..(what or n)..', raising the average item level'..change
  elseif k=='wipe' then
   local foe,area=part(n)
   return 'instance','An attempt against '..(foe or n)..(area and (part(area) or area)~=whereLast and ' in '..mid(part(area) or area) or '')..' ended without a victory'
  elseif k=='sale' then return 'goods',n..' sold at auction'
  end
 end
 local i,quests,encounters=1,0,0
 local function batch(k,group)
  local e=group[1]
  local names,unique={},{}
  local nth=counts[k]
  if k=='quests' then return 'field',questLine(group) end
  for _,v in ipairs(group) do
   local n=v.name
   if k=='places' or k=='city' or k=='returning' or k=='homeland' then
    local region,area=part(n)
    if area then n=area..(region~=start and ' in '..region or '') end
   elseif k=='visits' or k=='boss' or k=='raid' or k=='dungeon' then n=part(n) or n
   elseif k=='ability' and num(v.v[8]) then n=n..' (rank '..v.v[8]..')' end
   if not unique[n] then names[#names+1]=n;unique[n]=true end
  end
  local text,n=list(names),#names
  if k=='ability' then
   if e.tag=='Training' then
    local rank=num(e.v[8])
    if rank and n==1 then
     return 'growth',ref()..(rank>1 and ' advanced to rank ' or ' learned rank ')..rank..' of '..e.name
    end
    return 'growth',ref()..' learned '..text
   end
   if e.tag=='Outside spellbook' or e.tag=='Guild perk' then
    return 'growth',e.tag=='Guild perk' and 'Guild benefits included '..text or ref()..' had access to '..text
   end
   return 'growth',nth==1 and 'Changes to the spellbook included '..text or 'There were also changes to '..text
  elseif k=='levels' then
   local lvl=names[n]:gsub('^Level ','level ')
   if n>1 and nth==1 and num(d.start) and names[n]:match('^Level %d+$') then
    return 'growth',ref()..' advanced from level '..d.start..' to '..lvl
   end
   return 'growth',ref()..' reached '..lvl
  elseif k=='goal' then
   local memo=type(e.v[9])=='table' and e.v[9] or {}
   local days=num(memo.days)
   local attempts=num(memo.attempts)
   if attempts and attempts>1 and safe(memo.instance)~='' then
    local long=days and days>1 and ' over '..number(days)..' days' or ''
    return 'growth','The tally beside '..text..' had grown to '..number(attempts)..' victories in '..mid(safe(memo.instance))..long..'. At last, '..ref(true)..' could strike the name from the list'
   end
   if days and days>1 then return 'growth','For '..number(days)..' days one name had stood on the list. Now '..ref(true)..' could cross it off'..' — '..text end
   return 'growth',who..' crossed '..text..' off the list of unfinished business'
  elseif k=='boss' then
   local _,area=part(e.name)
   area=area and (part(area) or area)
   if e.returnFrom and area and e.returnFrom~=area then
    return 'instance','Returning from '..mid(e.returnFrom)..', '..ref(true)..' ventured into '..mid(area)..' once more. '..text..(e.rematch and ' fell in the rematch' or ' fell in battle')
   end
   if e.rematch then return 'instance','This time, '..text..' fell' end
   local field=area and area~=whereLast and 'In '..mid(area)..', ' or ''
   if n>1 and nth==1 then return 'instance',field..text..' fell in turn' end
   if nth>1 and area==whereLast and events[i-2] and events[i-2].k=='deaths' then
    return 'instance','The expedition did not end there. Further on, '..text..' fell'
   end
   if nth>1 and area==whereLast then return 'instance','Further on, '..text..plural(n,' was defeated',' were defeated') end
   return 'instance',field..text..(nth==1 and ' fell in battle' or plural(n,' was defeated',' were defeated'))
  elseif k=='visits' or k=='raid' or k=='dungeon' then
   if k=='visits' then
    local nextBoss=events[i]
    if nextBoss and (nextBoss.k=='boss' or nextBoss.k=='wipe') and nextBoss.at>=e.at and e.at>=0 then
     local where=select(2,part(nextBoss.name))
     if where and (part(where) or where)==text then
      local m=nextBoss.v[9]
      if type(m)=='table' and num(m.group) and m.group>1 then
       local duty=({TANK='at the front',HEALER='as their healer',DAMAGER='among the attackers'})[m.role]
       local noun=m.group==2 and 'one companion' or number(m.group-1)..' companions'
       nextBoss.introduced=true
       local actor=ref()
       if m.role=='TANK' then
        return 'instance',actor..' went into '..mid(text)..' with '..noun..(m.voice=='Friendly' and ' at '..(d.sex==2 and 'his' or d.sex==3 and 'her' or 'their')..' side, taking the front rank' or ' and took the front rank')
       end
       if m.role=='HEALER' then
        return 'instance',actor..' entered '..mid(text)..' as healer to '..noun
       end
       return 'instance',actor..' entered '..mid(text)..' with '..noun..(duty and ', '..duty or '')
      end
     end
    end
    return 'instance',ref()..' '..actions[k]..' '..text
   end
   if k=='dungeon' then return 'instance',ref()..' completed '..(whereLast==text and 'the dungeon' or mid(text)) end
   return 'instance',ref()..' '..actions[k]..' '..text
  elseif k=='explored' then
   if nth==1 then return 'field',seen.quests and 'The day’s travels brought the discovery of '..text or ref()..' discovered '..text end
   if nth%3==2 then return 'field','Further exploration revealed '..text end
   if nth%3==0 then return 'field','The journey also revealed '..text end
   return 'field','The day’s travels also revealed '..text
  elseif k=='places' or k=='city' or k=='homeland' then
   if nth==1 and k=='places' then return 'field','For the first time in these pages, '..ref(true)..' visited '..text end
   if nth%2==0 then return 'road','The day’s travels extended to '..text end
   return 'road',ref()..' visited '..text
  elseif k=='appearance' then
   return 'gear',plural(n,'The appearance of ','The appearances of ')..text..plural(n,' was',' were')..' added to the collection'
  elseif k=='elite' then
   local tag=e.tag=='rare' and 'rare' or e.tag=='rareelite' and 'rare elite' or e.tag=='elite' and 'elite'
   return 'field',ref()..' defeated '..(tag and 'the '..tag..plural(n,' foe ',' foes ') or '')..text
  elseif k=='achievement' then
   return 'growth',ref()..' earned '..plural(n,'the achievement ','the achievements ')..text
  elseif k=='gear' then
   return 'gear',nth%2==1 and not text:find('s$') and 'Among the day’s acquisitions '..plural(n,'was ','were ')..text or ref()..' acquired '..text
  elseif k=='deaths' then return 'instance',ref()..' died in '..mid(text)
  elseif k=='rest' or k=='home' then return 'road',ref()..' rested in '..mid(text)
  elseif k=='title' then return 'growth',ref()..' earned '..plural(n,'the title ','the titles ')..text
  elseif k=='recipe' then return 'training',ref()..' learned '..plural(n,'the recipe for ','recipes for ')..text
  elseif actions[k] then
   local travel=k=='flight' or k=='landed' or k=='path' or k=='inn' or k=='returning'
   return travel and 'road' or 'field',ref()..' '..actions[k]..' '..text
  end
  invalid('unknown category')
 end
 while i<=#events do
  local e=events[i];i=i+1
  local k=e.k
  counts[k]=(counts[k] or 0)+1
  seen[k]=(seen[k] or 0)+1
  local kind,line
  local nextEvent=events[i]
  -- Pair only observations that agree on identity and relative order.
  if k=='survived' or k=='aided' or k=='revivals' then
   kind,line='encounter',dangerLine(e.v[8],k,ref)
  elseif k=='journeys' then
   local a,b=e.name:match('^(.+) to (.+)$')
   if a and a~=b then
    local path={a,b}
    while i<=#events and #path<6 do
     local f=events[i]
     if f.at<0 or e.at<0 then break end
     if (f.k=='city' or f.k=='homeland' or f.k=='places') and f.name==b then
      i=i+1
     elseif f.k=='journeys' then
      local x,y=f.name:match('^(.+) to (.+)$')
      if x~=b or y==x or f.at==events[i-1].at then break end
      path[#path+1]=y;b=y;i=i+1
     else break end
    end
    if #path>2 and path[1]==b then
     kind,line='road',ref()..' returned to '..mid(b)..' by way of '..mid(path[2])
    elseif #path>2 then
     for j=1,#path do path[j]=mid(path[j]) end
     kind,line='road',ref()..' travelled from '..path[1]..' through '..table.concat(path,' and ',2,#path-1)..' to '..path[#path]
    elseif whereLast==a or start==a then kind,line='road',ref()..' travelled to '..mid(b)
    else kind,line='road',ref()..' travelled from '..mid(a)..' to '..mid(b) end
    whereLast=b
   end
  elseif k=='returning' and nextEvent and nextEvent.k=='rest' and nextEvent.name==e.name and e.at>=0 and nextEvent.at>e.at then
   kind,line='road',ref()..' returned to '..e.name..' and rested there';i=i+1
  elseif k=='recipe' and nextEvent and nextEvent.k=='craft' and nextEvent.name==e.name and e.at>=0 and nextEvent.at>e.at then
   kind,line='training',ref()..' learned the recipe for '..e.name..' and later crafted it';i=i+1
  elseif k=='ability' and e.tag=='Training' and not num(e.v[8]) and nextEvent and nextEvent.k=='ability' and nextEvent.tag=='Training'
   and num(nextEvent.v[8]) and nextEvent.v[8]>1 then
   kind,line='growth',ref()..' learned '..e.name..' and advanced to rank '..nextEvent.v[8]..' of '..nextEvent.name;i=i+1
  elseif k=='talent' and e.v[10]==1 and e.v[9] and num(e.v[8]) and nextEvent and nextEvent.k=='talent' and nextEvent.v[9]==e.v[9] and nextEvent.v[10]==2
   and num(nextEvent.v[8]) and not e.v[11] and e.at>=0 and e.at<nextEvent.at then
   kind,line='growth',ref()..' learned the talent '..safe(e.v[9])..' and '..(nextEvent.v[11] and 'followed the chosen plan to reach' or 'reached')..' its second rank';i=i+1
  elseif k=='flight' and nextEvent and nextEvent.k=='landed' and e.at>=0 and nextEvent.at>e.at then
   kind,line='road',ref()..' took flight from '..e.name..' and landed in '..nextEvent.name
   i=i+1
  elseif k=='gear' and nextEvent and nextEvent.k=='appearance' and e.at>=0 and nextEvent.at>=e.at and nextEvent.at-e.at<=30 then
   kind,line='gear',ref()..' acquired '..e.name..' and added the appearance of '..nextEvent.name..' to the collection'
   i=i+1
  elseif k=='gear' and nextEvent and nextEvent.k=='upgrade' and num(e.v[4]) and e.v[4]==nextEvent.v[4] and e.at>=0 and e.at<nextEvent.at then
   local _,values=part(nextEvent.name)
   local change=values and values:match('^([%d%.]+ to [%d%.]+)$')
   if change then
    kind,line='gear',ref()..' acquired and equipped '..e.name..', raising the average item level from '..change
    i=i+1
   end
  elseif k=='mount' or k=='pet' or k=='toy' then
   local things={}
   local function addition(m)
    return 'the '..(m.k=='pet' and 'companion' or m.k)..' '..m.name
   end
   things[1]=addition(e)
   while i<=#events and #things<4 do
    local f=events[i]
    if f.k~='pet' and f.k~='mount' and f.k~='toy' then break end
    things[#things+1]=addition(f);i=i+1
   end
   kind,line='gear',ref()..' added '..list(things)..' to the collection'
  elseif k=='deaths' and nextEvent and nextEvent.k=='pvp' and nextEvent.at==e.at and e.at>=0 and nextEvent.pvp.result=='PvP death'
    and (nextEvent.pvp.z==e.name or nextEvent.pvp.sub==e.name) then
   -- Keep both underlying records and name the opponent once in the account.
   i=i+1;encounters=encounters+1
   kind,line='battle',duel(nextEvent.pvp)
  end
  if not line and k=='pvp' then
   local group={e}
   while i<=#events and events[i].pvp and events[i].pvp.result==e.pvp.result and events[i].pvp.z==e.pvp.z
     and events[i].pvp.sub==e.pvp.sub and not events[i].pvp.reversal and not e.pvp.reversal and #group<6 and (events[i].at==-1)==(e.at==-1) do
    group[#group+1]=events[i];i=i+1
   end
   encounters=encounters+#group
   kind='battle'
   if #group==1 then line=duel(e.pvp);lastDuel=e.pvp.result
   elseif outcomes[e.pvp.result] then
    local foes,keys={},{}
    for _,v in ipairs(group) do
     local key=type(v.pvp.p)=='table' and v.pvp.p.key
     if key and keys[key] then keys[key].n=keys[key].n+1
     else
      local x={desc=rival(v.pvp,key and named[key]==safe(v.pvp.p.n),true),n=1}
      if key then named[key]=safe(v.pvp.p.n) end
      if key then keys[key]=x end
      foes[#foes+1]=x
     end
    end
    for j,x in ipairs(foes) do foes[j]=x.desc..(x.n==1 and '' or x.n==2 and ' twice' or ' '..number(x.n)..' times') end
    local where=safe(e.pvp.sub or e.pvp.z)
    local action=outcomes[e.pvp.result]:gsub('the killing blow','killing blows')
    local opening=where~='' and where~=whereLast and 'In '..mid(where)..', ' or ''
    if opening=='' and lastDuel=='Killing blow' and e.pvp.result==lastDuel then
     action=counts.pvp%2==0 and 'dealt the finishing blows to' or 'struck the final blows against'
    end
    line=opening..ref(opening~='')..' '..action..' '..list(foes)
    whereLast,lastDuel=where,e.pvp.result
   else
    local what=matchesWon[e.pvp.result]:gsub(' an? ',' '..number(#group)..' ')
    line=ref()..' '..what..'es'..(safe(e.pvp.z)~='' and ' in '..safe(e.pvp.z) or '')
   end
  elseif not line and (k=='talent' or k=='skill' or k=='upgrade' or k=='standing' or k=='journeys' or k=='wipe' or k=='sale') then
   kind,line=describe(e)
  elseif not line then
   local group={e}
   local side={}
   local function consume()
    group[#group+1]=events[i];i=i+1;seen[k]=seen[k]+1
   end
   while i<=#events and #group<5 do
    local b=events[i]
    if b.at<0 and e.at>=0 or e.at<0 and b.at>=0 or e.at>=0 and b.at-e.at>35 then break end
    if b.k==k and b.tag==e.tag then
     if k=='boss' and select(2,part(e.name))~=select(2,part(b.name)) then break end
     if (k=='ability' and e.tag=='Training') or k=='deaths' or k=='spec' or k=='visits' or k=='dungeon' or k=='raid' then break end
     consume()
    elseif k=='quests' and (b.k=='explored' or b.k=='gear') and events[i+1] and events[i+1].k==k and events[i+1].tag==e.tag
     and e.at>=0 and events[i+1].at-e.at<=35 then
     side[#side+1]=b;i=i+1;consume()
    else break end
   end
   if k=='quests' then quests=quests+#group end
   kind,line=batch(k,group)
   for _,extra in ipairs(side) do
    say(kind,line)
    counts[extra.k]=(counts[extra.k] or 0)+1
    seen[extra.k]=(seen[extra.k] or 0)+1
    kind,line=batch(extra.k,{extra})
   end
  end
  local follow=events[i]
  if kind=='road' and (k=='rest' or k=='home') and follow and follow.k=='city' and e.at>=0 and follow.at==e.at and follow.name~=e.name then
   line=line..' and visited '..placeName(follow.name)
   i=i+1
  end
  if k=='wipe' and not e.introduced and line and type(e.v[9])=='table' and num(e.v[9].group) and e.v[9].group>1 then
   local duty=({TANK='stood at the front',HEALER='served as healer',DAMAGER='joined the attack'})[e.v[9].role]
   if duty then line=ref()..' '..duty..'. '..line end
  end
  if k=='boss' and line and e.v and type(e.v[9])=='table' then
   local details=e.v[9]
   if not e.introduced and counts.boss==1 and num(details.group) then
    local duty=({TANK='stood at the front of the company',HEALER='went in as a healer',DAMAGER='joined the attack'})[details.role]
    if duty then line=who..' '..duty..'. '..cap(line) end
    local closing={
     Reserved='The account runs to a single line',Stoic='The record of the fight is brief',
     Friendly='There were '..number(details.group)..' names on the roster that day',
     Honorable='The victory belonged to the company',Compassionate='The company numbered '..number(details.group),
     Heroic='It was a victory for all '..number(details.group),Playful='Chalk one up for the company',
     Mischievous='One fewer name on the other side of the ledger',
    }
    if closing[details.voice] and details.voice~='Reserved' then line=line..'. '..closing[details.voice] end
   end
   if type(details.duration)=='number' and details.duration>=60 and counts.boss==1 and seen.boss==1 and details.voice~='Reserved' then
    local minutes=math.floor(details.duration/60)
    local extra=math.floor(details.duration%60)
    line=line..'. The fight lasted '..number(minutes)..(minutes==1 and ' minute' or ' minutes')..(extra>0 and ' and '..number(extra)..(extra==1 and ' second' or ' seconds') or '')
   end
  end
  if k=='visits' or k=='boss' then
   local loc=select(2,part(e.name))
   whereLast=k=='visits' and (part(e.name) or e.name) or loc and (part(loc) or loc)
  end
  if kind=='road' and k~='journeys' then whereLast=placeName(e.name) end
  say(kind,line)
 end
 if #phrases>=3 then flush() end
 local summary={}
 local function total(k,verb,single,plural,minSeen)
  local n=num(s[k])
  if n and n>(minSeen or 0) then summary[#summary+1]=verb..' '..n..' '..(n==1 and single or plural) end
 end
 total('quests','completed','quest','quests',quests)
 if not expedition and (not growth or #events==0) then total('enemies','defeated','enemy','enemies') end
 total('hk','earned','honorable kill','honorable kills')
 if not seen.deaths and not s['PvP death'] then total('deaths','died','time','times') end
 if not seen.levels and num(s.levels) and num(d.finish) then summary[#summary+1]='reached level '..d.finish end
 if not expedition and not seen.skill then total('skill','gained','skill point','skill points') end
 if not seen.boss then total('boss','won','boss encounter','boss encounters') end
 if not seen.dungeon then total('dungeon','completed','dungeon','dungeons') end
 if not seen.raid then total('raid','completed','raid','raids') end
 if not seen.achievement then total('achievement','earned','achievement','achievements') end
 if not busy and not seen.gear and not seen.appearance then total('gear','acquired','notable item','notable items') end
 if not busy and not seen.collections and not seen.appearance and not seen.mount and not seen.toy and not seen.pet then
  total('collections','made','addition to the collection','additions to the collection')
 end
 if not seen.standing then total('standing','saw','change in reputation','changes in reputation') end
 if num(s.pvp) and s.pvp>encounters then
  total('Killing blow','landed','killing blow','killing blows')
  total('Assist','assisted in','defeat','defeats')
 end
 if #summary>0 then
  local totalled=introduced and (quests>0 and num(s.quests) and s.quests>quests or seen.elite)
  local x=not introduced and who or totalled and 'In all, '..ref(true) or ref()
  say(topic or 'summary',x..' '..list(summary))
 end
 if #events>0 and events[#events].k=='wipe' and not s.dungeon and not s.raid then
  say('instance','There the account of the expedition breaks off')
 elseif ordinary>2 and not expedition and not growth and not seen.goal then
  say('gear','The remaining finds are counted together')
 elseif last~='' and last~=start and not d.localDate and type(d.key)=='string' and d.key<C.Clock() and not (lastPhrase and lastPhrase:find(last,1,true)) then
  say('summary','The last entry of the day finds '..(lastRef==who and role or who)..' in '..mid(last))
 end
 flush()
 if #paragraphs==0 then paragraphs[1]='The chronicle of '..who..' for '..dateText(d.key)..' contains no further details.' end
 return paragraphs
end
function C.Story(d,source,previous)
 d=chapter(d,d.key)
 local ok,paragraphs=pcall(compose,d,source,previous)
 if not ok or not paragraphs[1] then
  C.Note('Story','failed',nil,nil,'composition failed')
  return {'This chapter could not be read. Its records are still available in Adventure Statistics.'}
 end
 C.Note('Story','observed',nil,#paragraphs,'factual account')
 return paragraphs
end
local lower=strlower or string.lower
local function matches(v,q)
 return not q or q=='' or lower(v):find(lower(q),1,true)~=nil
end
-- Only these records contribute to a generated heading. Retain them
-- during the event pass so a miss never re-traverses every quest and kill.
local headingTypes={rest=true,home=true,elite=true,wipe=true,goal=true,boss=true,dungeon=true,raid=true,visits=true,explored=true}
local function contains(d,q,terms)
 local headings={}
 local len=#q
 local function hit(v) return type(v)=='string' and (#v>=len or terms.utf8) and lower(v):find(q,1,true) end
 if hit(d.key) or hit(d.from) or hit(d.to) or hit(d.beganInside) then return true end
 local utf=terms.utf8
 for i=1,#d.events do
  local v=d.events[i]
  if type(v)=='table' then
   local name=v[3]
   if headingTypes[v[2]] then headings[#headings+1]=v end
   if type(name)=='string' then
    if (#name>=len or utf) and lower(name):find(q,1,true) then return true end
    if v[2]=='quests' and name:byte()==81 and name:match('^Quest #%d+$') then
     terms.unresolved=true
     if hit(nameOf(v)) then return true end
    end
   end
   if v[7] and hit(v[7]) then return true end
  end
 end
 if type(d.danger)=='table' then
  for _,v in ipairs(d.danger) do
   local a=type(v)=='table' and v[8]
   if type(a)=='table' and (hit(a.z) or hit(a.person and a.person.n) or hit(a.enemy and a.enemy.n)
    or hit(a.raise) or a.others and hit(assistance(a))) then return true end
   local x=type(a)=='table' and a.ours
   if type(x)=='table' and (hit(x.heal) or hit(x.guard) or hit(x.cast) or hit(x.kill) or hit(x.removed)) then return true end
   if type(a)=='table' and type(a.others)=='table' and #a.others==1 and hit(a.others[1].guard) then return true end
  end
 end
 if type(d.highlight)=='table' and type(d.highlight.p)=='table' and hit(identity(d.highlight.p)) then return true end
 for k in pairs(d.s) do
  if type(k)=='string' then
   if terms[k]==nil then terms[k]=not not hit(label(k)) end
   if terms[k] then return true end
  end
 end
 return hit(title(d,headings)) or hit(dateText(d.key))
end
local lastSearch
function C.InvalidateSearch() lastSearch=nil end
function C.Dates(query,prefix)
 local data=C.Data()
 local list,found,terms={},{},{}
 if not data then return list end
 local q=query and query~='' and lower(query)
 if q then
  terms.utf8=q:find('[\128-\255]')~=nil
  local old=lastSearch
  if old and old.data==data and old.query==q and old.prefix==prefix then
   for i,v in ipairs(old.list) do list[i]=v end
   return list
  end
  for k,v in pairs(data.first) do
   if type(k)=='string' and type(v)=='table' and v[1] and matches(join(label(k),safe(v[2])),q) then found[v[1]]=true end
  end
  for _,r in ipairs(data.pvp) do
   if type(r)=='table' and r.date and not found[r.date] then
    local text=join(r.kind,r.result,r.z,r.sub,type(r.p)=='table' and identity(r.p))
    if lower(text):find(q,1,true) then found[r.date]=true end
   end
  end
 end
 for key,d in pairs(data.days) do
  if type(key)=='string' and type(d)=='table' and (not prefix or key:sub(1,#prefix)==prefix)
   and (not q or found[key] or contains(chapter(d,key),q,terms)) then list[#list+1]=key end
 end
 table.sort(list)
 if q and not terms.unresolved and #q<=256 and #list<=4096 then
  local saved={}
  for i,key in ipairs(list) do saved[i]=key end
  lastSearch={data=data,query=q,prefix=prefix,list=saved}
 end
 return list
end
local function row(t,text,more,icon,click,item,color)
 t[#t+1]={text=text,more=more,icon=icon,click=click,item=item,color=color}
end
local function metric(k,n)
 if k=='lowest' then return percentText(n) end
 if k=='seconds' then return ('%dh %02dm %02ds'):format(floor(n/3600),floor(n/60)%60,n%60) end
 if k=='net' or k=='earned' or k=='spent' then
  local v=math.abs(n)
  return ('%s%dg %ds %dc'):format(n<0 and '-' or '',floor(v/10000),floor(v/100)%100,v%100)
 end
 return tostring(n)
end
local creditsOrder={
 {'quests','Quests completed'},{'enemies','Enemies defeated'},{'elite','Elite enemies'},
 {'boss','Boss victories'},{'wipe','Unsuccessful attempts'},{'dungeon','Dungeons completed'},{'raid','Raids completed'},
 {'survived','Narrow escapes'},{'aided','Rescues'},{'revivals','Returns to life'},
 {'hk','Honorable kills'},{'deaths','Deaths'},{'explored','Discoveries'},
 {'levels','Levels gained'},{'skill','Skill gains'},{'goal','Goals reached'},
 {'gear','Notable items'},{'appearance','Appearances'},{'mount','Mounts'},{'pet','Companions'},
 {'earned','Gold earned'},{'spent','Gold spent'},
}
local function credits(d)
 local lines={}
 for _,field in ipairs(creditsOrder) do
  local n=d.s[field[1]]
  if type(n)=='number' and n>0 then
   lines[#lines+1]=field[2]..'    '..metric(field[1],n)
   if #lines==10 then break end
  end
 end
 if #lines==0 then return 'Recorded for '..subject(d)..' on '..dateText(d.key)..'.' end
 return table.concat(lines,'\n')
end
local function stats(t,s)
 for _,k in ipairs(sorted(s)) do
  local n=s[k]
  if type(n)=='number' then row(t,label(k)..'    '..metric(k,n))
  elseif type(n)=='table' and most(n) then row(t,'Most recorded '..k..'    '..most(n)) end
 end
end
local function evidence(t,d)
 if type(d.danger)~='table' then return end
 local function contributor(p,title)
  local function value(x) if type(x)=='string' then return x end end
  row(t,join(title,p.before and 'Before healing '..percentText(p.before),value(p.heal or p.cast),p.amount and p.amount..' effective',
   value(p.guard),value(p.dispel),p.removed,value(p.kill)))
 end
 local function describe(p)
  return join(p.n and (p.n..(p.realm and '-'..p.realm or '')),p.r,p.c,p.l and 'Level '..p.l,p.rel)
 end
 for _,v in ipairs(d.danger) do
  local a=type(v)=='table' and v[8]
  if type(a)=='table' then
   row(t,join(a.at,v[1],label(v[2]),a.z,a.enc and 'Encounter '..a.enc,a.low and percentText(a.low),a.out))
   if a.person then row(t,join(describe(a.person),a.raise,a.raise and (a.battle==true and 'In combat' or a.battle==false and 'Outside combat' or nil))) end
   if a.enemy then row(t,join(label(a.source),describe(a.enemy))) end
   if a.ours then contributor(a.ours,'Personal contribution') end
   for _,p in ipairs(a.others or {}) do contributor(p,describe(p)) end
   if a.more then row(t,'Additional contributors observed') end
  end
 end
end
local function events(t,d)
 evidence(t,d)
 for _,v in ipairs(d.events) do
  if type(v)=='table' and type(v[2])=='string' then
  local k,id=v[2],type(v[4])=='number' and v[4]
  local item=k=='gear' or k=='upgrade' or k=='purchase' or k=='toy'
  local text=join(v[1],v[7] or label(k),nameOf(v))
  row(t,text,join(d.key,text,id and 'ID '..id),v[5] or (item and id and select(2,C.ItemName(id))) or 133743,nil,item and id)
  end
 end
 if d.fold then row(t,d.fold..' details consolidated into daily totals.') end
end
local function portrait(p)
 if not p or not C_Texture or not C_Texture.GetAtlasInfo then return end
 local icons={}
 for _,atlas in ipairs({p.race and p.sex and 'raceicon-'..p.race:lower()..(p.sex==3 and '-female' or '-male') or '',p.f and 'questlog-questtypeicon-'..p.f:lower() or ''}) do
  if atlas~='' and C_Texture.GetAtlasInfo(atlas) then icons[#icons+1]='|A:'..atlas..':16:16|a' end
 end
 return table.concat(icons)
end
local function opponent(t,r)
 local p=type(r.p)=='table' and r.p or nil
 local x=p and C.Data().opponents[p.key]
 local color=p and p.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
 local main=join(r.date,r.time,r.kind,r.result,p and identity(p),r.sub or r.z)
 local more=join(r.z,r.sub,r.result,p and ('Name '..(p.n or '?')..' · Realm '..(p.realm or '?')..' · '..(p.r or 'Race unknown')..' · '..(p.c or 'Class unknown')..' · Level '..(p.l or '?')..' · '..(p.f or 'Faction unknown')))
 if r.blows or r.honor then more=join(more,'Match scoreboard',r.blows and 'Killing blows '..r.blows,r.honor and 'Honorable '..r.honor) end
 if type(x)=='table' and x.first and x.last and x.visits and r.visit then
  more=join(more,'Meeting '..r.visit..' of '..x.visits,x.first..' to '..x.last,
   ('Wins %d · Losses %d · Assists %d'):format(x.wins or 0,x.losses or 0,x.assists or 0),most(x.regions),
   r.reversal and 'Victory after defeat',r.firstWin and 'First recorded victory')
 end
 local icon=p and p.class and 'Interface/Icons/ClassIcon_'..p.class or 132486
 row(t,main,more,icon,nil,nil,color);t[#t].person=p
end
local function history(t,date,query,filter,lazy)
 local data=C.Data()
 for i=0,#data.pvp-1 do
  local r=data.pvp[(data.head-1-i)%1024+1]
  if type(r)=='table' and type(r.result)=='string' then
  local result=r.result
  local win=result=='Killing blow' or result:find('victory')
  local loss=result=='PvP death' or result:find('defeat')
  if (not date or r.date==date) and (not filter or filter=='All' or filter==r.kind or filter==result
    or filter=='Victory' and win or filter=='Defeat' and loss)
   and (not query or query=='' or matches(join(r.date,r.z,r.sub,r.kind,result,type(r.p)=='table' and identity(r.p)),query)) then
   if lazy then t[#t+1]=r else opponent(t,r) end
  end
  else C.Note('Save','incomplete',nil,nil,'partial encounter') end
 end
end
local function milestones(t)
 local data=C.Data()
 row(t,'First recorded milestones')
 local keys={}
 for k,v in pairs(data.first) do
  if type(k)=='string' and type(v)=='table' and type(v[1])=='string' then keys[#keys+1]=k
  else C.Note('Save','incomplete',nil,nil,'partial milestone') end
 end
 table.sort(keys,function(a,b)
  local i,j=data.first[a][1],data.first[b][1]
  if i==j then return a<b end
  return i<j
 end)
 for _,k in ipairs(keys) do
  local m=data.first[k]
  row(t,join(m[1],label(k),m[2]),nil,m[4],function() C.Day(m[1]) end)
 end
 row(t,'Lifetime totals · since recording began')
 stats(t,data.total)
 row(t,'Identified opponents · '..data.opponentCount..(data.partial and ' or more' or ''))
end
function C.Rows(view,key,query,filter,prefix,details,lazy,source,previous)
 local t={}
 local data=C.Data()
 if not data then row(t,'Unable to read this history. Original data retained.');return t end
 local d=chapter(data.days[key],key)
 if view=='Dates' then
  local list=C.Dates(query,prefix)
  for i=#list,1,-1 do
   local day=list[i]
   row(t,join(day,title(chapter(data.days[day],day))),nil,133743,function() C.Day(day) end)
  end
  if #list==0 then row(t,'No recorded days here.') end
 elseif view=='Milestones' then milestones(t)
 elseif view=='PvP History' then
  history(t,nil,query,filter,lazy)
  if #t==0 then row(t,'No matching verified encounters.') end
  if data.fold then row(t,data.fold..' older PvP details consolidated.') end
  if not query or query=='' then
   if not filter or filter=='All' then
    local ranked={}
    for k,o in pairs(data.opponents) do
     if type(o)=='table' and type(o.visits)=='number' and o.visits>1 then ranked[#ranked+1]=o end
    end
    table.sort(ranked,function(a,b)return a.visits>b.visits end)
    for i=1,min(#ranked,12) do local o=ranked[i];row(t,join('Recurring',o.n or 'Unknown',o.realm,o.visits..' encounters',most(o.regions))) end
   end
  end
 elseif not d then row(t,'No adventure recorded on '..key..'.')
 elseif view=='Daily Summary' then
  row(t,'Recorded activity on '..key)
  stats(t,d.s)
  evidence(t,d)
  for _,v in ipairs(d.events) do
   if type(v)=='table' and v[2]=='talent' and nameOf(v) then row(t,join(v[1],'Talent points',nameOf(v))) end
  end
  if type(d.frequent)=='table' and d.frequent[2] and d.frequent[1] then row(t,join('Most encountered',d.frequent[2],d.frequent[3],d.frequent[1]..' encounters')) end
  if d.partial then row(t,'Some unique totals are lower bounds.') end
 else

  row(t,join(key,title(d),d.localDate and 'local calendar'))
  for _,paragraph in ipairs(C.Story(d,source,previous)) do row(t,paragraph) end
  if details then events(t,d);history(t,key,nil,nil,lazy) end
  row(t,'Credits')
  row(t,credits(d))
 end
 return t
end
-- Stream complete days in small copyable blocks, even for multi-year histories.
function C.Export(kind,start,finish)
 local days=C.Dates()
 local rows,idx,buffer={},1,''
 local i=0
 if kind=='Milestones' or kind=='PvP History' then rows=C.Rows(kind);i=#days end
 local byDay={}
 if kind~='Milestones' and kind~='PvP History' then
  local data=C.Data()
  for j=#data.pvp-1,0,-1 do
   local r=data.pvp[(data.head-1-j)%1024+1]
   if type(r)=='table' and r.date and r.result then
    byDay[r.date]=byDay[r.date] or {};table.insert(byDay[r.date],r)
   end
  end
 end
 local function fill()
  while i<#days do
   i=i+1
   local k=days[i]
   if (not start or k>=start) and (not finish or k<=finish) then
    rows=C.Rows('Daily Chronicle',k,nil,nil,nil,nil,nil,byDay[k] or {},days[i-1] or false)
    local d=chapter(C.Data().days[k],k)
    if not rows[2] or rows[2].text=='' then C.Note('Export','incomplete',nil,#rows,'chapter text missing') end
    stats(rows,d.s);events(rows,d)
    for _,r in ipairs(byDay[k] or {}) do opponent(rows,r) end
    idx=1;return true
   end
  end
 end
 return function()
  while #buffer<600 and (idx<=#rows or fill()) do
   local r=rows[idx];idx=idx+1
   buffer=buffer..safe(r.text)..(r.more and ' - '..safe(r.more) or '')..'\n'
  end
  if buffer=='' then return end
  local n=min(#buffer,600)
  if n<#buffer then n=buffer:sub(1,n):match('.*\n()') or n+1;n=n-1 end
  while buffer:byte(n+1) and buffer:byte(n+1)>=128 and buffer:byte(n+1)<192 do n=n-1 end
  local s=buffer:sub(1,n);buffer=buffer:sub(n+1)
  return s
 end
end
local voice=C_VoiceChat
local prefs=C_TTSSettings
local reading,observer
local function releaseSpeech()
 reading=nil
 if observer then observer:UnregisterAllEvents() end
end
local function watchSpeech()
 if not observer then
  observer=CreateFrame('Frame')
  observer:SetScript('OnEvent',function(_,event,id)
   if not reading or issecretvalue and issecretvalue(id) then return end
   if event=='VOICE_CHAT_TTS_PLAYBACK_STARTED' then
    if reading.id and reading.id~=id then releaseSpeech();return end
    reading.id=id
    C.Note('Voice','unverified',nil,nil,'playback event / source not identified')
   elseif not reading.id or id==reading.id then
    C.Note('Voice','unverified',nil,nil,event)
    releaseSpeech()
   end
  end)
 end
 reading={}
 for _,event in ipairs({'VOICE_CHAT_TTS_PLAYBACK_STARTED','VOICE_CHAT_TTS_PLAYBACK_FINISHED','VOICE_CHAT_TTS_PLAYBACK_FAILED'}) do
  if CPAPI.IsEventValid(event) then pcall(observer.RegisterEvent,observer,event) end
 end
end
local function speech()
 if voice and voice.SpeakText and voice.StopSpeakingText and prefs and prefs.GetVoiceOptionID and prefs.GetSpeechRate and prefs.GetSpeechVolume then
  local ok,id=pcall(prefs.GetVoiceOptionID,Enum.TtsVoiceType and Enum.TtsVoiceType.Standard or 0)
  if ok and type(id)=='number' and id>=0 then return id end
 end
end
function C.Stop()
 if not reading then return end
 releaseSpeech()
 if Spoken and Spoken.GetNowPlaying then
  local ok,clip=pcall(Spoken.GetNowPlaying,Spoken)
  if not ok or clip then C.Note('Voice','unverified',nil,nil,'shared voice in use');return end
 end
 local ok=pcall(voice.StopSpeakingText)
 C.Note('Voice',ok and 'unverified' or 'failed',nil,nil,'stop request')
end
function C.Read(k)
 local d=C.Data() and C.Data().days[k]
 if not d or not speech() then return 'No chapter or local voice available' end
 if Spoken and Spoken.GetNowPlaying then
  local ok,clip=pcall(Spoken.GetNowPlaying,Spoken)
  if not ok or clip then C.Note('Voice','blocked',nil,nil,'Spoken busy');return 'Wait for Spoken to finish' end
 end
 if (QuestFrame and QuestFrame:IsShown()) or (GossipFrame and GossipFrame:IsShown()) or (ItemTextFrame and ItemTextFrame:IsShown()) then return 'Finish the dialogue first' end
 local prose=table.concat(C.Story(chapter(d,k)),' ')
 local text=prose:gsub('[<>&|]',' ')
 if text=='' then C.Note('Voice','incomplete',#prose,0,'empty chapter');return 'Unable to read this chapter' end
 C.Stop()
 watchSpeech()
 local ok=pcall(function() voice.SpeakText(speech(),text,prefs.GetSpeechRate(),prefs.GetSpeechVolume(),false) end)
 if not ok then releaseSpeech() end
 C.Note('Voice',ok and 'unverified' or 'failed',nil,nil,'native request / audio unverified')
 return ok and 'Reading requested' or 'Speech unavailable'
end

-- One reading leaf inside Adventurer. Only the open section owns a layout.
local root,tab,folio,heading,dateLine,body,probe,edit,copy,contents,options,returnKey,prev,nextKey
local links={}
local view,backstack,range,dirty,epoch=nil,{},nil,nil,0
local linkedReturn
local render,back,turn,choose,reset,search,bookOptions,showContents
local STORY='Daily Adventures'
local filters={'All','World','Battleground','Arena','Duel','Victory','Defeat','Killing blow','Assist','PvP death'}
local function focus(b)
 local cursor=ConsolePortCursor
 if not (b and cursor and cursor:IsShown() and b:IsVisible() and b:IsEnabled()) then return end
 if cursor:GetCurrentNode()~=b then cursor:SetCurrentNode(b,true) end
 local ok=cursor:GetCurrentNode()==b
 C.Note('Focus',ok and 'observed' or 'mismatch',true,ok,'book control')
end
local knownDays
local function getDays()
 if not days or C.Data() and knownDays~=C.Data().total.days then
  days=C.Dates()
  knownDays=C.Data() and C.Data().total.days
 end
 return days
end
neighbor=function(k,step)
 local a=getDays()
 local lo,hi=1,#a
 while lo<=hi do
  local m=floor((lo+hi)/2)
  if a[m]==k then return a[m+step] end
  if a[m]<k then lo=m+1 else hi=m-1 end
 end
 return a[step>0 and lo or hi]
end
local function fit(text,height)
 probe:SetText(text)
 return probe:GetStringHeight()<=height
end
local function cutUTF8(s,n)
 while n>0 and s:byte(n+1) and s:byte(n+1)>=128 and s:byte(n+1)<192 do n=n-1 end
 return n
end
local function sameText(a,b)
 if a==b then return true end
 return (a:gsub('[ \n]+',' '))==(b:gsub('[ \n]+',' '))
end
local function paginate(paragraphs,height)
 local pages,current={},''
 for _,text in ipairs(paragraphs) do
  local para=safe(text)
  if para~='' then
   local combined=current~='' and current..'\n\n'..para or para
   if fit(combined,height) then current=combined
   else
    if current~='' then pages[#pages+1]=current end
    while not fit(para,height) do
     local lo,hi=1,#para
     while lo<=hi do
      local m=floor((lo+hi)/2)
      if fit(para:sub(1,cutUTF8(para,m)),height) then lo=m+1 else hi=m-1 end
     end
     local n=cutUTF8(para,hi)
     if n==0 then error('no space for a glyph') end
     local part=para:sub(1,n)
     local ending=part:match('.*[.!?] ()')
     if not ending or ending<n*.60 then ending=part:match('.* ()') end
     if ending then n=ending-1 end
     pages[#pages+1]=trim(para:sub(1,n))
     para=trim(para:sub(n+1))
    end
    current=para
   end
  end
 end
 if current~='' then pages[#pages+1]=current end
 probe:SetText('')
 if #pages>1 and not sameText(table.concat(paragraphs,' '),table.concat(pages,' ')) then
  -- A forced word break at an exceptionally long glyph run adds no space.
  local original=table.concat(paragraphs,''):gsub('[ \n]','')
  local drawn=table.concat(pages,''):gsub('[ \n]','')
  if original~=drawn then
   C.Note('Layout','mismatch',#original,#drawn,'missing or duplicate page text')
   error('incomplete page layout')
  end
 end
 C.Note('Layout',#pages>0 and 'observed' or 'incomplete',#paragraphs,#pages,'measured leaves')
 return pages
end
local function selected()
 return ConsolePortCursor and ConsolePortCursor:GetCurrentNode()
end
local function enter()
 if view.kind=='Search' then focus(edit)
 elseif links[1]:IsVisible() then focus(links[1])
 elseif view.kind==STORY then focus(contents)
 else focus(returnKey) end
end
function C.Focus() if root and root:IsVisible() then enter() end end
local function trimView()
 view.position=selected()
 view.list=nil;view.pages=nil
end
local function leaveField()
 edit:ClearFocus();copy:ClearFocus()
end
local function replace(s)
 leaveField()
 view=s
 if s.kind=='Search' or s.kind=='PvP History' then edit:SetText(s.query or '') end
 render()
 enter()
end
local function save()
 if #backstack>=8 then table.remove(backstack,2) end
 trimView()
 backstack[#backstack+1]=view
end
local function push(kind,extra)
 if kind=='Adventure Statistics' or kind=='PvP History' or kind=='Milestones' then C.Stop() end
 local v=extra or {}
 v.kind=kind;v.page=1;v.key=view.key
 save();replace(v)
end
back=function()
 if not view then return end
 if #backstack>0 then
  local last=table.remove(backstack)
  if last.key~=view.key then C.Stop() end
  replace(last)
  if last.position and last.position:IsVisible() and last.position:IsEnabled() then focus(last.position) end
 elseif view.kind~=STORY then
  replace({kind=STORY,key=view.key,page=1})
 elseif linkedReturn then
  local fn=linkedReturn
  linkedReturn=nil
  fn()
 else
  focus(tab)
 end
end
local function basePage()
 while #backstack>0 do view=table.remove(backstack) end
end
choose=function(key,page,origin)
 if not key then return end
 if view.key~=key then C.Stop() end
 if origin=='Search' or origin=='Milestones' then save() else backstack={} end
 C.Note('Chapter','attempt',nil,page or 1,'select')
 replace({kind=STORY,key=key,page=page or 1})
 C.Note('Chapter',view.key==key and view.displayed and 'observed' or 'incomplete',page,view.page,'selected')
end
C.Day=choose
showContents=function()
 if view.kind=='Table of Contents' then back();return end
 if view.kind~=STORY then basePage() end
 push('Table of Contents')
end
bookOptions=function()
 if view.kind=='Book Options' then back();return end
 if view.kind~='PvP History' and view.kind~=STORY and view.kind~='Adventure Statistics' and view.kind~='Milestones' then basePage() end
 push('Book Options')
end
local function openExport(kind,a,b)
 local output=C.Export(kind,a,b)
 local text=output()
 if not text then view.notice='No entries to copy';render();return end
 push('Local Export',{produce=output,blocks={[1]=text},last=1})
end
reset=function()
 local previous=C.Data()
 CPAPI.Popup('ConsolePort_ResetChronicle',{
  text="Erase every adventure and PvP record in this character's Chronicle? This cannot be undone.",
  button1=ACCEPT,button2=CANCEL,hideOnEscape=true,
  OnAccept=function()
   if C.Data()~=previous then return end
   C.Stop();C.Reset();range=nil;days=nil;backstack={}
   if root:IsVisible() then choose((C.Clock())) end
  end,
  OnCancel=function() if root:IsVisible() then focus(links[view.resetIndex] or returnKey) end end,
 })
end
search=function()
 if view.kind~='Search' and view.kind~='PvP History' then return end
 edit:ClearFocus()
 local q=trim(edit:GetText())
 view.query=q;view.list=nil;view.page=1
 C.Note('Search','attempt',nil,nil,'query')
 render()
 focus(links[1]:IsVisible() and links[1] or edit)
end
local function readable(t)
 local paragraphs={}
 for _,v in ipairs(t) do paragraphs[#paragraphs+1]=v.text end
 return paragraphs
end
local function textPage(data)
 local k=view.key
 local d=data and chapter(data.days[k],k)
 if not data then return 'History unavailable','Original data retained',{'This history could not be read. Its records have been left intact.'} end
 if view.kind=='Details' then return view.title,view.date or '',view.text end
 if view.kind=='Adventure Statistics' then
  local rows=C.Rows('Daily Summary',k)
  local lines=readable(rows)
  lines[#lines+1]='Lifetime - since recording began'
  local all={};stats(all,data.total)
  for _,v in ipairs(all) do lines[#lines+1]=v.text end
  return view.kind,dateText(k)..'   /   Recorded values only',lines
 end
 if not d then
  local message=#getDays()>0 and 'No adventure has been recorded today. Open the contents to revisit an earlier chapter.' or
   'The first chapter will begin when an adventure is recorded. Open the contents to browse the book, or use Book Options to manage recording.'
  return 'The Chronicles of '..subject(),dateText(k),{message,not data.enabled and 'Recording is paused.' or ''}
 end
 return title(d),join('The Chronicles of '..subject(d),dateText(k),d.localDate and 'local calendar',not data.enabled and 'Recording paused'),C.Story(d)
end
local function add(t,name,fn,more,icon)
 row(t,name,more,icon,fn)
end
local function dateLink(t,key,source)
 local d=chapter(C.Data().days[key],key)
 if d then add(t,join(dateText(key),title(d)),function()choose(key,1,source)end) end
end
local function toc(t)
 local k=view.key
 local all=getDays()
 add(t,'Recorded adventures by year and month',function()push('Years')end)
 add(t,'Today',function()choose((C.Clock()))end)
 add(t,'Milestones',function()push('Milestones')end)
 add(t,'PvP History',function()push('PvP History',{filter=1})end)
 add(t,'Adventure Statistics',function()push('Adventure Statistics')end)
 for i=#all,max(1,#all-1),-1 do dateLink(t,all[i]) end
end
local function calendar(t)
 local all=getDays()
 local prefix=view.prefix or ''
 local seen={}
 for i=#all,1,-1 do
  local k=all[i]
  if k:sub(1,#prefix)==prefix then
   if #prefix>=7 then dateLink(t,k)
   else
    local stamp=k:sub(1,#prefix==0 and 4 or 7)
    if not seen[stamp] then
     seen[stamp]=true
     local year=#prefix==0
     local name=year and stamp or (months[tonumber(stamp:sub(6))] or stamp)..' '..prefix
     add(t,name,function()push(year and 'Months' or 'Chapters',{prefix=stamp})end)
    end
   end
  end
 end
end
local function optionList(t,data)
 if not data then add(t,'Reset this character’s Chronicle...',reset);return end
 local k=view.key
 add(t,'Search Chronicle',function()push('Search')end)
 add(t,'Export',function()push('Export')end)
 if reading then add(t,'Stop',function() C.Stop();view.notice='Stop requested';render() end)
 elseif data.days[k] and speech() then add(t,'Read current chapter',function()
  view.notice=C.Read(k);render()
 end) end
 add(t,'Adventure Chronicle - '..(data.enabled and 'On' or 'Off'),function()C.Enable('enabled',not data.enabled);render()end)
 add(t,'PvP encounter recording - '..(data.track and 'On' or 'Off'),function()C.Enable('track',not data.track);render()end)
 add(t,'Recording limits',function()
  push('Details',{title='Recording limits',text={'Daily chapters and first milestones are kept. Each day retains 24 priority details, plus up to 96 different opponents and zones.','PvP History keeps 1,024 recent encounters and up to 768 opponent summaries. Earlier encounters contribute to totals.'}})
 end)
 add(t,"Reset this character's Chronicle...",reset);view.resetIndex=#t
end
local function buildList(data)
 local kind,k=view.kind,view.key
 local t={}
 if kind=='Book Options' then optionList(t,data)
 elseif not data then return t
 elseif kind=='Table of Contents' then toc(t)
 elseif kind=='Years' or kind=='Months' or kind=='Chapters' then calendar(t)
 elseif kind=='Search' then
  if view.query then
   local keys=C.Dates(view.query)
   for i=#keys,1,-1 do t[#t+1]={dateKey=keys[i]} end
  end
 elseif kind=='Milestones' then
  t=C.Rows(kind)
  if t[1] then table.remove(t,1) end
 elseif kind=='PvP History' then
  t=C.Rows(kind,nil,view.query,filters[view.filter],nil,false,true)
 elseif kind=='Export' then
  if data.days[k] then
   add(t,'This day - '..k,function()openExport('Day',k,k)end)
   add(t,range and 'From '..range..' through '..k or 'Start a range on '..k,function()
    if not range then range=k;showContents()
    else
     local a,b=range,k;range=nil
     if a>b then a,b=b,a end
     openExport('Range',a,b)
    end
   end)
  end
  for _,v in ipairs({'All days','Milestones','PvP History'}) do
   local exportKind=v
   add(t,v,function()openExport(exportKind)end)
  end
 end
 return t
end
local function hasTurn(step)
 if view.kind=='Local Export' then
  return step>0 and (view.page<view.last or not view.exhausted) or view.blocks[view.page-1]~=nil and step<0
 end
 if step<0 and view.page>1 or step>0 and view.page<view.count then return true end
 return view.kind==STORY and neighbor(view.key,step)~=nil
end
turn=function(step)
 if not view or not hasTurn(step) then return end
 local n=view.page+step
 C.Note('Turn','attempt',n,nil,'page turn')
 if view.kind=='Local Export' then
  if n>view.last then
   local text=view.produce()
   if not text then view.exhausted=true;render();return end
   view.last=n;view.blocks[n]=text;view.blocks[n-4]=nil
  end
 elseif n<1 or n>view.count then
  local target=neighbor(view.key,step)
  return choose(target,step<0 and -1 or 1)
 end
 view.page=n;render(true)
 C.Note('Turn',view.displayed and view.page==n and 'observed' or 'mismatch',n,view.page,'page readback')
end
function C.Scroll(delta)
 if view and delta~=0 then turn(delta>0 and -1 or 1) end
end
local prevDay,nextDay,go,filter,notice
local function newButton(parent,label,x,y,w,h,fn)
 local b=CreateFrame('Button',nil,parent)
 b.diary=true;b.label=label;b.cpAdventureAction=label
 b:SetPoint('TOPLEFT',x,-y);b:SetSize(w,h)
 b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2','ADD')
 b:RegisterForClicks('LeftButtonUp','RightButtonUp')
 b:SetScript('OnClick',function(self,key)
  if not view or not self:IsVisible() or not self:IsEnabled() then return end
  if key=='RightButton' then showContents() else fn(self) end
 end)
 b.OnSpecialClick=bookOptions;b.OnCancelClick=back
 b:SetScript('OnEnter',function(self)
  local r=self.entry
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  if r and r.item and GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.item)
  else GameTooltip:SetText(r and safe(r.text) or self.label,1,.82,.4,1,true) end
  if r and r.more then GameTooltip:AddLine(safe(r.more),.96,.91,.8,true) end
  GameTooltip:Show()
  C.Note('Tooltip',GameTooltip:IsOwned(self) and 'observed' or 'unverified',true,nil,'book link')
 end)
 b:SetScript('OnLeave',function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
 return b
end
local function ink(parent,font)
 local s=parent:CreateFontString(nil,'OVERLAY',_G[font] and font or 'GameFontNormal')
 s:SetTextColor(.16,.075,.025,1);s:SetShadowOffset(0,0)
 return s
end
local function caption(b,text)
 local s=ink(b,'GameFontNormal')
 s:SetPoint('CENTER');s:SetWidth(b:GetWidth()-2);s:SetMaxLines(1)
 b.caption=s;s:SetText(text)
end
local function paintLink(b,r)
 if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
 b.entry=r
 if not r then b:Hide();return end
 local name=safe(r.text);r.text=name
 b.label=name;b.cpAdventureAction=r.click and 'Select' or 'Inspect'
 local badges=portrait(r.person)
 local icon=r.icon
 b.pic:SetShown(not not icon)
 if icon then b.pic:SetTexture(icon) end
 b.caption:ClearAllPoints();b.caption:SetPoint('LEFT',icon and 34 or 12,0)
 b.caption:SetWidth(b:GetWidth()-(icon and 46 or 24))
 b.caption:SetText((badges and badges~='' and badges..' ' or '')..name)
 b:Show()
end
local function openLink(b)
 local r=b.entry
 if not r then return end
 if r.click then r.click()
 else push('Details',{title=view.kind,text={r.text,r.more}}) end
end
local function setControl(b,shown,enabled)
 b:SetShown(shown)
 b:SetEnabled(not not (shown and enabled))
end
local function mountLinks()
 local per=view.kind=='Search' and 6 or view.kind=='PvP History' and 6 or 7
 view.per=per
 view.count=max(1,math.ceil(#view.list/per))
 view.page=min(view.count,max(1,view.page))
 for i,b in ipairs(links) do
  local r=i<=per and view.list[(view.page-1)*per+i] or nil
  if r and r.dateKey then
   local a={};dateLink(a,r.dateKey,'Search');r=a[1]
  elseif r and r.result then
   local a={};opponent(a,r);r=a[1]
  end
  b:ClearAllPoints()
  b:SetPoint('TOPLEFT',root,'TOPLEFT',54,-(per==6 and 102 or 66)-(i-1)*38)
  paintLink(b,r)
 end
 if #view.list==0 then
  notice:SetText(view.kind=='Search' and not view.query and 'Enter a date, place, quest, opponent or item.' or 'No matching records.')
 end
end
local function updatePaper(keep)
 local data=C.Data()
 local mode=view.kind
 local story=mode==STORY
 local plain=story or mode=='Adventure Statistics' or mode=='Details'
 local out=mode=='Local Export'
 local lookup=mode=='Search' or mode=='PvP History'
 local old=selected()
 view.displayed=false
 notice:SetText('')
 edit:SetShown(lookup);go:SetShown(lookup);filter:SetShown(mode=='PvP History')
 if mode=='PvP History' then filter.caption:SetText('Filter - '..filters[view.filter]) end
 copy:SetShown(out)
 body:SetShown(plain)
 local cap,subtitle=mode,view.notice or view.prefix or ''
 if not keep then view.list=nil;view.pages=nil end
 if plain or out then
  for _,b in ipairs(links) do paintLink(b) end
 end
 if plain then
  if not view.pages then
   local paras
   cap,subtitle,paras=textPage(data)
   heading:SetText(cap)
   if heading:IsTruncated() then table.insert(paras,1,cap);cap=story and 'Daily Adventures' or 'Details' end
   dateLine:SetText(subtitle)
   if dateLine:IsTruncated() then table.insert(paras,1,subtitle);subtitle=dateText(view.key) end
   view.caption,view.subtitle=cap,subtitle
   view.pages=paginate(paras,body:GetHeight()-3)
   view.credits=nil
   if story and data and data.days and data.days[view.key] then
    local closing=credits(chapter(data.days[view.key],view.key))
    while not fit(closing,body:GetHeight()-3) and closing:find('\n') do
     closing=closing:gsub('\n[^\n]*$','')
    end
    view.pages[#view.pages+1]=closing
    view.credits=#view.pages
   end
  end
  cap,subtitle=view.caption,view.subtitle
  view.count=#view.pages
  view.page=view.page==-1 and view.count or min(view.count,max(1,view.page))
  if view.page==view.credits then cap='Credits' end
  local text=view.pages[view.page]
  body:SetText(text)
  view.displayed=text and body:GetText()==text and not body:IsTruncated() and body:GetStringHeight()<=body:GetHeight()
  if not view.displayed then error('book page readback') end
 elseif out then
  subtitle='Select text to copy. Turn the page for the next block.'
  view.count=view.last
  local text=view.blocks[view.page]
  copy:SetText(text);copy:HighlightText()
  view.displayed=copy:GetText()==text
  C.Note('Export',view.displayed and 'observed' or 'mismatch',#text,#copy:GetText(),'local text / clipboard unknown')
 else
  if not view.list then view.list=buildList(data) end
  mountLinks()
  view.displayed=(#view.list==0 and notice:GetText()~='') or links[1]:IsVisible() and links[1].entry~=nil
  if mode=='Search' then C.Note('Search',view.displayed and 'observed' or 'incomplete',#view.list,view.page,'result page') end
  if mode=='Table of Contents' then
   subtitle=range and 'Select the last day, then open Export.' or 'Chapters and recent adventures'
   C.Note('Contents',view.displayed and 'observed' or 'incomplete',#view.list,view.page,'links')
  elseif mode=='Milestones' then subtitle='First recorded occurrences and lifetime totals'
  elseif mode=='PvP History' then subtitle='Encounters and recurring opponents' end
 end
 heading:SetText(cap);dateLine:SetText(subtitle)
 setControl(prevDay,story,story and neighbor(view.key,-1))
 setControl(nextDay,story,story and neighbor(view.key,1))
 setControl(prev,true,hasTurn(-1));setControl(nextKey,true,hasTurn(1))
 -- InterfaceTabs validates the same target and page on release.
 local turnID=mode..'/'..view.key..'/'..view.page
 prev.pageNumber=turnID;nextKey.pageNumber=turnID
 folio:SetText('Page '..view.page..(out and not view.exhausted and '' or ' of '..view.count))
 if old and old.diary and (not old:IsVisible() or not old:IsEnabled()) then enter() end
 local cursor=ConsolePortCursor
 if cursor and cursor.UpdateInterfaceTabs and cursor:IsShown() and selected() and selected().diary then
  cursor:UpdateInterfaceTabs(selected())
 end
 if view.displayed and data then return view.count end
end
render=function(keep)
 if not root or not root:IsVisible() or not view then return end
 local ok,n=pcall(updatePaper,keep)
 if not ok then
  local line=type(n)=='string' and not (issecretvalue and issecretvalue(n)) and n:match('ChronicleView.lua:(%d+)')
  C.Note('Render','failed',nil,tonumber(line),view.kind)
  C.Note('View','failed',nil,nil,view.kind)
  view.displayed=false
  for _,b in ipairs(links) do b:Hide() end
  body:Hide();notice:SetText('Unable to read this page. History retained.')
  focus(tab);return
 end
 C.Note('View',n and 'observed' or 'incomplete',n,view.page,view.kind)
 return n
end
local function create(parent)
 root=CreateFrame('Frame',nil,parent)
 root:SetSize(700,406);root:SetPoint('TOPLEFT',21,-68)
 local bg=root:CreateTexture(nil,'BACKGROUND')
 bg:SetAllPoints()
 local atlas='QuestBG-Parchment'
 if bg.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
  bg:SetAtlas(atlas,false)
 else bg:SetColorTexture(.91,.8,.58,1) end
 for _,y in ipairs({59,347}) do
  local line=root:CreateTexture(nil,'BORDER')
  line:SetPoint('TOPLEFT',34,-y);line:SetSize(632,1);line:SetColorTexture(.36,.18,.04,.48)
 end
 local function center(font,x,y,w)
  local s=ink(root,font);s:SetPoint('TOP',x,-y);s:SetWidth(w);s:SetMaxLines(1);return s
 end
 heading=center('Game20Font',0,12,510)
 dateLine=center('GameFontNormal',0,37,540)
 folio=center('GameFontNormal',0,367,140)
 notice=center('QuestFont',0,164,580)
 body=ink(root,'QuestFont');probe=ink(root,'QuestFont')
 for _,s in ipairs({body,probe}) do
  s:SetPoint('TOPLEFT',66,-76);s:SetWidth(568);s:SetJustifyH('LEFT');s:SetJustifyV('TOP')
  s:SetWordWrap(true);s:SetNonSpaceWrap(true);s:SetSpacing(3)
 end
 body:SetHeight(257);probe:SetAlpha(0)
 local function button(label,x,y,w,fn,shown)
  local b=newButton(root,label,x,y,w,30,fn)
  caption(b,shown or label)
  return b
 end
 local function arrow(left)
  local b=newButton(root,left and 'Previous page' or 'Next page',left and 230 or 438,357,32,32,function()turn(left and -1 or 1)end)
  local path='Interface\\Buttons\\UI-SpellbookIcon-'..(left and 'PrevPage' or 'NextPage')..'-'
  b:SetNormalTexture(path..'Up');b:SetPushedTexture(path..'Down');b:SetDisabledTexture(path..'Disabled')
  b:SetHighlightTexture('Interface\\Buttons\\UI-Common-MouseHilight','ADD')
  return b
 end
 prev=arrow(true);nextKey=arrow(false)
 prevDay=button('Previous adventure',10,14,78,function()choose(neighbor(view.key,-1))end,'< Day')
 nextDay=button('Next adventure',612,14,78,function()choose(neighbor(view.key,1))end,'Day >')
 contents=button('Table of Contents',25,358,112,showContents,'Contents')
 options=button('Book Options',532,358,138,bookOptions)
 returnKey=button('Back',149,358,66,back)
 for i=1,7 do
  local b=newButton(root,'',54,66,592,36,openLink)
  b.number=i;b.pic=b:CreateTexture(nil,'ARTWORK');b.pic:SetSize(22,22);b.pic:SetPoint('LEFT',6,0)
  b.caption=ink(b,'GameFontNormal');b.caption:SetJustifyH('LEFT');b.caption:SetMaxLines(2)
  links[i]=b
 end
 edit=CreateFrame('EditBox',nil,root,'InputBoxTemplate')
 edit:SetPoint('TOPLEFT',82,-68);edit:SetSize(258,25);edit:SetAutoFocus(false);edit:SetMaxLetters(90)
 edit:SetTextColor(.15,.06,.02);edit:SetScript('OnEnterPressed',search)
 edit:SetScript('OnEscapePressed',edit.ClearFocus);edit.cpAdventureAction='Search'
 go=button('Search',350,65,90,search)
 filter=button('Filter',450,65,177,function()
  view.filter=view.filter%#filters+1;view.page=1;render()
 end)
 copy=CreateFrame('EditBox',nil,root)
 copy:SetAutoFocus(false);copy:SetMultiLine(true);copy:SetFontObject(GameFontHighlightSmall)
 copy:SetSize(565,263);copy:SetPoint('TOPLEFT',65,-73);copy:SetTextColor(.16,.075,.025)
 copy:SetScript('OnEditFocusGained',copy.HighlightText);copy:SetScript('OnEscapePressed',copy.ClearFocus)
 copy.cpAdventureAction='Copy text'
 for _,b in ipairs({edit,copy}) do b.OnCancelClick=back;b.diary=true end
 -- Native keyboard paging only while this panel owns the reading area.
 -- Text entry, popup answers, assigned shortcuts and combat keep priority.
 if root.EnableKeyboard and root.SetPropagateKeyboardInput then
  root:SetPropagateKeyboardInput(true)
  root:EnableKeyboard(true)
  root:SetScript('OnKeyDown',function(self,key)
   if InCombatLockdown() then return end
   local step=key=='PAGEUP' and -1 or key=='PAGEDOWN' and 1
   local take=step and view and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) and not IsModifierKeyDown()
    and not (StaticPopup_Visible and StaticPopup_Visible('ConsolePort_ResetChronicle'))
    and (not GetBindingAction or (GetBindingAction(key,true) or '')=='')
    and (not selected() or selected()==tab or selected().diary) and hasTurn(step)
   self:SetPropagateKeyboardInput(not take)
   if take then turn(step) end
  end)
 end
 parent.BookTurns=function(node)
  if view and root:IsVisible() and node and node.diary and node:GetParent()==root then
   return prev:IsEnabled() and prev or nil,nextKey:IsEnabled() and nextKey or nil,true
  end
 end
 root:SetScript('OnHide',function()
  epoch=epoch+1
  root:UnregisterAllEvents()
  leaveField();C.Stop();edit:SetText('');copy:SetText('');body:SetText('');probe:SetText('')
  for _,b in ipairs(links) do paintLink(b) end
  view=nil;days=nil;range=nil;backstack={};dirty=nil;linkedReturn=nil
 end)
 root:SetScript('OnEvent',function()
  parent:SetScale(min(1,UIParent:GetWidth()/768,UIParent:GetHeight()/512))
  render()
 end)
end
function C.OpenDay(key,onBack)
 local d=C.Data()
 if d and d.days and d.days[key] and view then
  linkedReturn=onBack
  choose(key,1,d)
  return view and view.key==key and view.displayed
 end
end
function C.Navigate(node,direction)
 if not view or not node or not root:IsVisible() then return end
 if node==tab and direction=='DOWN' then enter();return true end
 if not node.diary or node:GetParent()~=root then return end
 if direction=='LEFT' or direction=='RIGHT' then
  if node==edit and edit:HasFocus() then return end
  if view.kind==STORY or node.number then turn(direction=='LEFT' and -1 or 1);return true end
 elseif direction=='UP' or direction=='DOWN' then
  local step=direction=='DOWN' and 1 or -1
  if node.number then
   local b=links[node.number+step]
   if b and b:IsVisible() then focus(b)
   elseif hasTurn(step) then
    turn(step)
    local n=step>0 and 1 or view.per
    while n>1 and not links[n]:IsVisible() do n=n-1 end
    focus(links[n])
   elseif step<0 then focus(edit:IsVisible() and edit or tab)
   else focus(returnKey) end
   return true
  elseif view.kind==STORY then
   if step<0 then focus(tab) else focus(node==contents and options or contents) end
   return true
  end
 end
end
function C.Show(on,parent,control,selectFn,button)
 if not on then if root then root:Hide() end;return end
 C.EnsureLoaded('panel')
 if not root then
  C.Note('Panel','attempt',nil,nil,'book')
  create(parent)
  C.Note('Panel',body and probe and 'observed' or 'incomplete',nil,nil,'reading leaf')
 end
 tab=button
 if not view then
  if root.SetPropagateKeyboardInput then root:SetPropagateKeyboardInput(true) end
  local today=C.Clock()
  local data=C.Data()
  local keys=getDays()
  view={kind=STORY,key=data and data.days[today] and today or keys[#keys] or today,page=1}
  for _,event in ipairs({'UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED'}) do
   if CPAPI.IsEventValid(event) then root:RegisterEvent(event) end
  end
 end
 root:Show()
 return render()
end
function C.Changed()
 if not view or not root:IsVisible() then return end
 local changed=knownDays~=C.Data().total.days
 if changed then days=nil end
 if dirty or (view.kind~=STORY and view.kind~='Adventure Statistics') then return end
 if view.kind==STORY and view.key~=C.Clock() and C.Data().days[view.key] then
  if changed then render(true) end
  return
 end
 local current,stamp=view,epoch
 dirty=true
 C_Timer.After(.2,function()
  if stamp~=epoch then return end
  dirty=nil
  if current==view and root:IsVisible() then
   if view.kind==STORY and not C.Data().days[view.key] then view.key=C.Clock() end
   render()
  end
 end)
end
