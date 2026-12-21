-- Shared by the native canvas and the existing, zoomable Forever floor body.
local _,env=...
local function note(...)
 if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(...) end
end
local used,labels,strokes,names=0,0,{},{}
local frame,page,w,h
function env.Paths(parent,key)
 local row=key and env.db('showDungeonRoutes') and env.FloorPaths[key]
 local x,y=parent and parent:GetWidth(),parent and parent:GetHeight()
 if row and parent==frame and page==key and x==w and y==h then return end
 for i=1,used do strokes[i]:Hide() end
 for i=1,labels do names[i]:Hide() end
 used,labels,frame,page=0,0,nil,nil
 if not (row and parent and parent.CreateLine and x>0 and y>0) then return end
 w,h,frame,page=x,y,parent,key
 local function draw(ax,ay,bx,by,width)
  used=used+1
  local l=strokes[used]
  if not l then
   l=parent:CreateLine(nil,'OVERLAY',nil,1)
   strokes[used]=l
   l:SetColorTexture(1,.75,.16,.9)
  end
  l:SetThickness(width)
  l:SetStartPoint('TOPLEFT',parent,ax,-ay)
  l:SetEndPoint('TOPLEFT',parent,bx,-by)
  l:Show()
 end
 local dashed=row[1] or CPAPI.IsRetailVersion
 for kind,body in row[2]:gmatch('([ms])([%d,]+)') do
  local a,b,phase=nil,nil,0
  local width=kind=='s' and 1.4 or 3.2
  for i,j in body:gmatch('(%d+),(%d+)') do
   local c,d=tonumber(i)*w*.000001,tonumber(j)*h*.000001
   if a and not dashed then draw(a,b,c,d,width)
   elseif a then
    local dx,dy=c-a,d-b
    local length=math.sqrt(dx*dx+dy*dy)
    local s=0
    while s<length do
     local ink=phase<10
     local e=math.min(length,s+(ink and 10 or 15)-phase)
     if ink and e>s then draw(a+s*dx/length,b+s*dy/length,a+e*dx/length,b+e*dy/length,width) end
     phase=e==length and (phase+e-s)%15 or (ink and 10 or 0)
     s=e
    end
   end
   a,b=c,d
  end
 end
 local function tag(u,v,text)
  labels=labels+1
  local l=names[labels] or parent:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  names[labels]=l
  l:ClearAllPoints()
  l:SetPoint('CENTER',parent,'TOPLEFT',u*w,-v*h)
  l:SetText(text)
  l:Show()
 end
 for _,j in ipairs(row[3]) do tag(j[1],j[2],'› '..j[3]) end
 if dashed then tag(.5,.953,'Approximate route') end
 local visible=0
 for i=1,used do if strokes[i]:IsShown() then visible=visible+1 end end
 note('mapRoute',visible==used and visible>0 and 'geometry observed' or 'incomplete',used,visible,key..' / pixels unverified')
end

-- Read the same directed endpoints used by map markers. Route discovery
-- is user-driven. A transport's position cannot be inferred from its timetable.
-- A route lists recorded border pairs and scheduled services only. It
-- cannot tell whether a particular road is safe or a vessel is present.
local function portals(id,emit)
 if not (CPAPI.IsRetailVersion and env.PortalSites and env.EligiblePortal) then return end
 local entries=env.PortalSites[id]
 if not entries then return end
 local faction,level=UnitFactionGroup('player'),UnitLevel('player')
 local _,class=UnitClass('player')
 local done=C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
 if not (level and class and faction and done) then return end
 for _,r in ipairs(entries) do
  local ok,allowed=pcall(env.EligiblePortal,r,faction,level,class,done)
  if ok and allowed and r[3]~=id then emit(id,r[3],r,false,true) end
 end
end
-- A recorded flight is directed. Do not reverse a route, or infer discovery
-- for a different character from account-wide taxi durations.
local capitals=CPAPI.IsCamelotVersion and {[3561]=1453,[3562]=1455,[3565]=1457,[3566]=1456,[3567]=1454,[3563]=1458,[18960]=1450}
 or {[3561]=84,[3562]=87,[3565]=89,[3566]=88,[3567]=85,[3563]=90,[18960]=80}
function CPAPI.AdventureTeleport(id)
 local dest=capitals[id]
 if not dest or not IsPlayerSpell or not IsPlayerSpell(id) then return end
 if C_Spell and C_Spell.IsSpellUsable and C_Spell.IsSpellUsable(id)==false then return end
 if C_Spell and C_Spell.GetSpellCooldown then
  local c=C_Spell.GetSpellCooldown(id)
  if c and ((c.duration or 0)>0 or c.isEnabled==false) then return end
 end
 return dest
end
function CPAPI.AdventureJourney(start,goal)
 if not start or not goal then return end
 if start==goal then return {} end
 local seen,queue,first={[start]=true},{start},1
 local side=UnitFactionGroup and UnitFactionGroup('player')
 local function connect(a,b,r,stop,portal,flight,spell)
  if b and not seen[b] then
   seen[b]={from=a,to=b,record=r,stop=stop,portal=portal,flight=flight,spell=spell}
   queue[#queue+1]=b
  end
 end
 local flights=CPAPI.AdventureFlights and CPAPI.AdventureFlights() or {}
 if not (InCombatLockdown and InCombatLockdown()) then
  for _,id in ipairs(CPAPI.TravelSpells or {}) do
   local ok,to=pcall(CPAPI.AdventureTeleport,id)
   if ok and to and C_Map.GetMapInfo(to) then connect(start,to,{},nil,nil,nil,id) end
  end
 end
 while first<=#queue and not seen[goal] do
  local a=queue[first];first=first+1
  for _,r in ipairs(flights[a] or {}) do connect(a,r.to,{},nil,nil,r) end
  portals(a,connect)
  for _,r in ipairs(env.Roads and env.Roads[a] or {}) do connect(a,r[3],r) end
  for _,r in ipairs(env.TransportSites and env.TransportSites[a] or {}) do
   if r[5]=='neutral' or side and r[5]==side:lower() then
    local name=r[4]:match(' to (.+)$')
    for b,stops in pairs(env.TransportSites) do
     for _,s in ipairs(stops) do
      if s[7]==r[7] and s[3]==name then connect(a,b,r,true) end
     end
    end
   end
  end
 end
 if not seen[goal] then return end
 local result={}
 while goal~=start do
  local leg=seen[goal]
  table.insert(result,1,leg)
  goal=leg.from
 end
 return result
end
if CPAPI.IsCamelotVersion then
	function CPAPI.AdventureStops(mapID)
		return env.TransportSites and env.TransportSites[mapID]
	end
end
function CPAPI.AdventureRoutes(add)
 local here=C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit('player')
 if here then
  portals(here,function(id,to,r)
   local m=C_Map.GetMapInfo(to)
   if m then
    add({key='portal:'..id..':'..to..':'..r[1],name='Portal • '..(r[4]~='' and r[4] or m.name),
     category='Portals in this area',inspect=true,map=id,destination=to,icon=135749,
     source=('Entrance %.1f, %.1f • verify local phase'):format(100*r[1],100*r[2])})
   end
  end)
 end
 for id,rows in pairs(env.Roads or {}) do
  local from=C_Map.GetMapInfo(id)
  for _,r in ipairs(rows) do
   local to=C_Map.GetMapInfo(r[3])
   if from and to then add({key='road:'..id..':'..r[3]..':'..r[1],name=from.name..' → '..to.name,category='Road',destination=r[3],
    source=('Crossing %.1f, %.1f'):format(r[1]*100,r[2]*100),inspect=true,map=id,icon=132057}) end
  end
 end
 for id,rows in pairs(env.TransportSites or {}) do
  for i,r in ipairs(rows) do
   add({key='dock:'..id..':'..i,stop=r,name=r[4],category='Transport',inspect=true,map=id,icon=132057,
    source=('%s • %.1f, %.1f • phase unknown'):format(r[3],100*r[1],100*r[2])})
  end
 end
end
function env.RoadNavigation(map,layout,geographic,siteLevel)
 local pool,active,rows={},nil,nil
 local function leave(b)
  if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
 end
 local function over(b)
  if not b.to or map:GetMapID()~=active then return end
  local zone=C_Map.GetMapInfo(b.to)
  if not zone then return end
  GameTooltip:SetOwner(b,'ANCHOR_RIGHT')
  GameTooltip:SetText(zone.name,1,.82,0)
  local range=env.MapLevels and env.MapLevels.zones[b.to]
  local lo,hi
  if range then lo,hi=range[1],range[2]
  elseif C_Map.GetMapLevels then lo,hi=C_Map.GetMapLevels(b.to) end
  if type(lo)=='number' and type(hi)=='number' and lo>0 and hi>=lo then
   GameTooltip:AddLine(LEVEL..' '..lo..'–'..hi,1,1,1)
  end
  GameTooltip:AddLine('Open destination map')
  GameTooltip:Show()
 end
 local function selectRoad(b,key)
  local to=b.to
  if key~='LeftButton' or not to or not map:IsVisible() or active~=map:GetMapID()
    or not geographic(to) or InCombatLockdown() then return end
  leave(b)
  note('roadOpen','attempt',to,active)
  local ok=pcall(C_Map.OpenWorldMap,to)
  RunNextFrame(function()
   local id=map:IsVisible() and map:GetMapID()
   note('roadOpen',not ok and 'rejected' or id==to and 'observed' or 'incomplete',to,id)
  end)
 end
 local retry,lastResult
 local function render(pinsOnly,settled)
  local id=map:IsVisible() and map:GetMapID()
  if pinsOnly~=true and CPAPI.IsRetailVersion then
   local art=env.RetailPaths[id]
   if art and C_Map.GetMapArtID and C_Map.GetMapArtID(id)==art then env.Paths(map:GetCanvas(),id)
   else env.Paths() end
  end
  local list=id and env.Roads[id] and not InCombatLockdown() and env.db('zoneSignposts') and geographic(id) and env.Roads[id]
  if list and id==18 and (not C_Map.GetMapArtID or C_Map.GetMapArtID(id)~=19) then list=nil end
  if id and env.Roads[id] and not list and not InCombatLockdown() and env.db('zoneSignposts') then
   note('roadOpen','unverified',id,#env.Roads[id],'geography or map art unavailable')
  end
  if not list and not rows then return end
  if list~=rows then
   lastResult=nil
   for _,b in ipairs(pool) do
    if env.Cursor and env.Cursor.hoveredNode==b and env.Cursor.OnLeaveNode then env.Cursor:OnLeaveNode(b) end
    leave(b);b.to=nil;b:Hide()
   end
   active,rows=id,list
   for i,r in ipairs(list or {}) do
    local b=pool[i]
    if not b then
     local canvas=map:GetCanvas()
     b=CreateFrame('Button',nil,canvas)
     pool[i]=b
     b.arrow=b:CreateTexture(nil,'OVERLAY')
     b.arrow:SetAtlas('poi-traveldirections-arrow')
     b.arrow:SetAllPoints()
     b:SetScript('OnEnter',over);b:SetScript('OnLeave',leave);b:SetScript('OnClick',selectRoad)
    end
    b.to=r[3]
   end
  end
  if not rows then
   note('roadPins','released',id,0,'map closed, disabled or in combat')
   return
  end
  -- The exploration pin draws above ordinary canvas children. Use the same
  -- native layer as entrances, below quests, even when providers are rebuilt.
  local level=siteLevel()
  local ready=layout(pool,rows,24)
  local visible=0
  for i=1,#rows do
   local b=pool[i]
   if b:GetFrameLevel()~=level then b:SetFrameLevel(level) end
   if not ready then
    leave(b);b:Hide()
   else
    local tex=b.arrow
    if tex.GetAtlas and tex:GetAtlas()~='poi-traveldirections-arrow' then tex:SetAtlas('poi-traveldirections-arrow') end
    if not tex:IsShown() then tex:Show() end
    if not b:IsShown() then b:Show() end
    if b:IsVisible() and b:GetFrameLevel()==level and tex:IsShown()
     and (not tex.GetAtlas or tex:GetAtlas()=='poi-traveldirections-arrow') then visible=visible+1 end
   end
  end
  local reason=not ready and 'canvas pending' or visible<#rows and 'layer, visibility or art' or 'geometry'
  if not ready and not retry and not settled then
   retry=true
   RunNextFrame(function()
    retry=nil
    if rows and map:IsVisible() then render(true,true) end
   end)
  end
  if reason~=lastResult then
   lastResult=reason
   note('roadPins',not ready and 'unverified' or visible==#rows and 'observed' or 'incomplete',#rows,visible,id..' / '..reason..' / pixels unverified')
  end
 end
 env.db:RegisterCallback('Settings/zoneSignposts',render)
 env.db:RegisterCallback('Settings/showDungeonRoutes',function()
  if env.ActiveFloor then env.Paths(env.ActiveFloor,env.ActiveFloorKey) end
  render()
 end)
 return render
end
