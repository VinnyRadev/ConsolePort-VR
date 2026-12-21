-- One per-character plan. The catalogue is a projection over the active client,
-- learned sources and the existing bank, Chronicle and market stores.
local env,db=CPAPI.GetEnv(...)
local A=env.Adventure
local P={tabs={'Armory','Recipes','Reputation','Plan'}}
A.Plan=P
local guide={}
local function read(fn,...)
 if type(fn)~='function' then return end
 local ok,a,b,c,d,e,f,g,h,i,j,k,l,m,n,o=pcall(fn,...)
 if ok then return CPAPI.Scrub(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o) end
end
local function note(k,phase,a,b,detail)
 if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,k,phase,a,b,detail) end
end
local function data()
 if ConsolePortExpedition==nil then ConsolePortExpedition={goals={},loot={},recipes={},vendors={}} end
 local t=ConsolePortExpedition
 if type(t)~='table' then return end
 for _,k in ipairs({'goals','loot','recipes','vendors'}) do
  if type(t[k])~='table' then return end
 end
 return t
end
local function own(id)
 if not id then return end
 return read(C_Item and C_Item.GetItemCount or GetItemCount,id,false)
end
local function saved(id)
 local n,known,first=0,false,nil
 if A.BankData then
  for _,kind in ipairs({'Personal','Reagents','Warband'}) do
   local snapshot=read(A.BankData,kind)
   if snapshot then
    known=true
    for _,v in ipairs(snapshot.rows or {}) do
     if tonumber((v.link or ''):match('item:(%d+)'))==id then n=n+(v.count or 0);first=first or kind end
    end
   end
  end
 end
 return known and n or nil,first
end
local function key(e)
 return e.key or (e.recipe and 'recipe:'..e.recipe or e.quest and 'quest:'..e.quest or e.id and 'item:'..e.id)
end
local function collection(id)
 if not id then return end
 local m=read(C_MountJournal and C_MountJournal.GetMountFromItem,id)
 if m and m>0 then return 'mount',m end
 local _,_,_,_,_,_,_,_,_,_,_,_,p=read(C_PetJournal and C_PetJournal.GetPetInfoByItemID,id)
 if type(p)=='number' and p>0 then return 'pet',p end
end
-- Only active, committed specialization data is eligible for a prepared action.
local profile
local function character()
 local _,token=read(UnitClass,'player')
 local role=read(UnitGroupRolesAssigned,'player')
 local spec,label
 local index=read(GetSpecialization)
 if index then spec,label=read(GetSpecializationInfo,index) end
 local cfg=read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
 local level=read(UnitLevel,'player')
 if profile and profile.cfg==cfg and profile.spec==spec and profile.class==token and profile.role==role and profile.level==level then return profile end
 local x={cfg=cfg,class=token,role=role,spec=spec,specialty=label,level=level,known={},talents={},purchased=0}
 local t=C_Traits
 local info=cfg and read(t and t.GetConfigInfo,cfg)
 if info and not read(t.ConfigHasStagedChanges,cfg) then
  for _,tree in ipairs(info.treeIDs or {}) do
   for _,node in ipairs(read(t.GetTreeNodes,tree) or {}) do
    local n=read(t.GetNodeInfo,cfg,node)
    if n and n.activeEntry and (n.ranksPurchased or 0)>0 then
     local entry=read(t.GetEntryInfo,cfg,n.activeEntry.entryID)
     local d=entry and entry.definitionID and read(t.GetDefinitionInfo,entry.definitionID)
     if d and d.spellID then
      x.talents[d.spellID]=n.ranksPurchased
      local name=read(C_Spell and C_Spell.GetSpellName,d.spellID)
      if name then x.talents[name]=n.ranksPurchased end
      x.purchased=x.purchased+n.ranksPurchased
     end
    end
   end
  end
 end
 local s=C_SpellBook
 if s and Enum and Enum.SpellBookSpellBank and Enum.SpellBookItemType then
  local bank=Enum.SpellBookSpellBank.Player
  for i=1,read(s.GetNumSpellBookSkillLines) or 0 do
   local l=read(s.GetSpellBookSkillLineInfo,i)
   if l and not l.isGuild and (l.offSpecID or 0)==0 then
    for j=1,l.numSpellBookItems do
     local b=read(s.GetSpellBookItemInfo,l.itemIndexOffset+j,bank)
     if b and b.itemType==Enum.SpellBookItemType.Spell and b.spellID and b.name and not b.isOffSpec and not b.isPassive
        and not read(s.IsSpellBookItemLowRank,l.itemIndexOffset+j,bank) and read(s.IsSpellKnown,b.spellID,bank) and not b.name:find('[,;\n\r]') then
      x.known[b.name]=b;x.known[b.spellID]=b
      local base=read(C_Spell and C_Spell.GetBaseSpell,b.spellID)
      if base then x.known[base]=b end
     end
    end
   end
  end
 end
 profile=x
 return x
end
P.Profile=character
local function skillOf(line)
 local api=C_TradeSkillUI
 local s=read(api and api.GetProfessionInfoBySkillLineID,line)
 if s and s.skillLevel and s.maxSkillLevel and s.maxSkillLevel>0 then return s.skillLevel,s.maxSkillLevel,s.professionName end
 for _,i in pairs({read(GetProfessions)}) do
  local name,_,skill,cap,_,_,id=read(GetProfessionInfo,i)
  if id==line then return skill,cap,name end
 end
end
local function reached(e)
 if e.metric then
  local skill,cap=skillOf(e.skillLine)
  local v=e.metric=='rank' and cap or skill
  if type(v)=='number' and v>=0 then e.progress=v;return v>=e.threshold end
  return
 end
 if e.collection=='mount' then
  local name,_,_,_,_,_,_,_,_,_,owned=read(C_MountJournal and C_MountJournal.GetMountInfoByID,e.collectible)
  return name and owned==true
 elseif e.collection=='pet' then
  local count=read(C_PetJournal and C_PetJournal.GetNumCollectedInfo,e.collectible)
  return type(count)=='number' and count>0
 end
 if e.quest then return read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted,e.quest)==true end
 if e.recipe then
  local info=read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo,e.recipe)
  return info and info.learned==true
 end
 if e.id then return (own(e.id) or 0)>0 end
end
local function milestone(line,metric,threshold)
 local value,cap,name=skillOf(line)
 local current=metric=='rank' and cap or value
 if not name or not current or not threshold or current>=threshold then return end
 local key='skill:'..line..':'..metric..':'..threshold
 return {name=name..(metric=='rank' and ' • unlock skill capacity ' or ' • reach skill ')..threshold,
  skillLine=line,key=key,metric=metric,threshold=threshold,progress=current,category='Profession milestones',source=name}
end
function P.Milestone(line,metric,threshold)
 local entry=milestone(line,metric,threshold)
 local d=data()
 if entry and d and not d.goals[entry.key] then P.Toggle(entry);return d.goals[entry.key] end
end
local function refreshPlan()
 if A.Changed then
  A.Changed('Plan')
  A.Changed('Adventure')
 end
end
local function track(reconcile)
 local d=data()
 if not d then return end
 local changed,count,first=false,0
 for k,g in pairs(d.goals) do
  local before=g.progress
  local met=not g.done and reached(g)
  if not g.done and g.metric and before~=g.progress then
   note('adventureGoal','observed',g.progress,g.threshold,'profession progress only')
  end
  if met then
   g.done=time()
   changed=true
   if reconcile then g.reconciled=true;note('adventureResume','observed',k,nil,'first inventory, time unknown')
   else
   count=count+1;first=first or g.name
   note('adventureGoal','observed',k,g.attempts)
   if A.Chronicle and A.Chronicle.Goal and not pcall(A.Chronicle.Goal,g) then note('adventureGoal','failed',k,nil,'chapter write') end
   end
  end
 end
 if changed then
  if P.Invalidate then P.Invalidate('goal') end
  if count>0 and A.GoalNotice then A.GoalNotice(first,count) end
  refreshPlan()
 end
end
function P.Toggle(e)
 local k,d=key(e),data()
 if not k or not d or e.inspect then return end
 if P.Invalidate then P.Invalidate('goal') end
 if d.goals[k] then
  d.goals[k]=nil
  if d.active==k then d.active=nil;guide.focus(d) end
  note('adventureGoal','removed',k)
 else
  local name=e.name or read(C_Item.GetItemNameByID,e.id) or e.link or k
  local g={name=name,accessStep=e.accessStep,metric=e.metric,threshold=e.threshold,progress=e.progress,id=e.id,recipe=e.recipe,quest=e.quest,source=e.source,instance=e.instance,
   instanceID=e.instanceID,standing=e.standing,faction=e.faction,major=e.major,renown=e.renown,skillLine=e.skillLine,rank=e.rank,
   pattern=e.pattern,patternFaction=e.patternFaction,patternStanding=e.patternStanding,area=e.area,low=e.low,high=e.high,boss=e.boss,difficulty=e.difficulty,raid=e.raid,category=e.category,mapID=e.mapID,materials=e.materials,alternatives=e.alternatives,learned=e.learned,added=time(),key=k,icon=e.icon}
  if g.id and not g.recipe then g.collection,g.collectible=collection(g.id) end
  d.goals[k]=g
  d.active=k
  if reached(g) then g.done=time() end
  guide.focus(d)
  note('adventureGoal',d.goals[k]==g and 'stored' or 'mismatch',k)
 end
end
function CPAPI.AdventureReserve(id,quantity)
 local d=ConsolePortExpedition
 if type(d)~='table' or type(d.goals)~='table' then return end
 local required=0
 for _,g in pairs(d.goals) do
  if g.id==id and not g.recipe or g.pattern==id and not g.done then return true end
  if not g.done and g.materials then required=required+(g.materials[id] or 0) end
 end
 if required>0 then return true end
end
local function remember(t,k,e,max)
 if not t[k] then
  local oldest,stamp,n=nil,nil,0
  for id,r in pairs(t) do
   n=n+1
   if not stamp or r.time<stamp then oldest,stamp=id,r.time end
  end
  if n>=max then t[oldest]=nil end
 end
 e.time=time();t[k]=e
end
local function samePlace(g)
 local name,kind,_,_,_,_,_,id=read(GetInstanceInfo)
 if kind~='party' and kind~='raid' then return false end
 if g.accessStep then return false end
 if g.instanceID and id and id>0 then return g.instanceID==id end
 return name and name==g.instance
end
local function encounter(id,name,difficulty,size,won)
 local d=data()
 if not d or (won~=1 and won~=true) or not id then return end
 local instance=read(GetInstanceInfo)
 if not instance then return end
 d.encounter={id=id,name=name,instance=instance}
 for _,g in pairs(d.goals) do
  if not g.done and g.boss==id and samePlace(g) and (not g.difficulty or g.difficulty==difficulty) then
   g.attempts=(g.attempts or 0)+1
   note('adventureGoal','matching kill',id,g.attempts)
  end
 end
end
local function loot(id,item,link)
 local d=data()
 if not d or not id or not item or id<=0 or item<=0 then return end
 local instance,kind,difficulty,_,_,_,_,instanceID=read(GetInstanceInfo)
 if not instance then return end
 local name=d.encounter and d.encounter.id==id and d.encounter.instance==instance and d.encounter.name
 local source=instance..' / '..(name or 'Encounter '..id)..' / '..tostring(difficulty or '?')
 remember(d.loot,source..'/'..item,{id=item,boss=id,instance=instance,instanceID=instanceID and instanceID>0 and instanceID or nil,mapID=read(C_Map and C_Map.GetBestMapForUnit,'player'),difficulty=difficulty,raid=kind=='raid',source=source,category=name or 'Observed loot'},512)
end
local function ownerLine(p)
 return p and (p.parentProfessionID and p.parentProfessionID>0 and p.parentProfessionID or p.professionID)
end
local function saveRecipe(skill,id,primary,line,recipes)
 local r=read(skill.GetRecipeInfo,id)
 if r and r.name and r.isRecraft~=true then
  local prof=read(skill.GetProfessionInfoByRecipeID,id) or primary
  if not prof or (CPAPI.IsRetailVersion and ownerLine(prof) and ownerLine(prof)~=line and prof.professionID~=line) then return end
  local item=read(skill.GetRecipeOutputItemData,id)
  local link=item and item.hyperlink or read(skill.GetRecipeItemLink,id)
  local dest=item and item.itemID or link and tonumber(link:match('item:(%d+)'))
  recipes[id]={id=dest,name=r.name,recipe=id,icon=r.icon,learned=r.learned,source=r.sourceText or read(skill.GetRecipeSourceText,id) or prof.professionName or primary and primary.professionName,
  category=prof.expansionName or prof.professionName,skillLine=prof.professionID,skill=prof.skillLevel,rank=r.requiredSkillRank,
  canSkillUp=r.canSkillUp,disabled=r.disabled}
 end
end
local function profession(seed)
 local skill=C_TradeSkillUI
 if not skill or read(skill.IsTradeSkillLinked) or read(skill.IsTradeSkillGuild) or read(skill.IsNPCCrafting) then return end
 local primary=read(skill.GetBaseProfessionInfo)
 local d=data()
 if not d then return end
 if seed then
 -- A profession spell is not necessarily a recipe. Require both the recipe
 -- record and its native owner, including the parent of an expansion line.
 local tracked=read(skill.GetRecipesTracked,false)
 for line in pairs(seed) do
 if not next(d.recipes[line] or {}) then
 local records={}
 for _,ids in ipairs({read(skill.GetProfessionSpells,line) or {},tracked or {}}) do
 for _,id in ipairs(ids) do
 if not records[id] and ownerLine(read(skill.GetProfessionInfoByRecipeID,id))==line then
 saveRecipe(skill,id,nil,line,records)
 end
 end
 end
 if next(records) then d.recipes[line]=records end
 end
 end
 end
 local line=ownerLine(primary)
 if CPAPI.IsRetailVersion and (not line or line<=0) then
 primary=read(skill.GetChildProfessionInfo)
 line=ownerLine(primary)
 end
 if not line or line<=0 then return end
 local ids=read(skill.GetAllRecipeIDs)
 if type(ids)~='table' or not next(ids) then ids=read(skill.GetFilteredRecipeIDs) end
 if type(ids)~='table' then return end
 local recipes=d.recipes[line] or {}
 for _,id in ipairs(ids) do
  saveRecipe(skill,id,primary,line,recipes)
 end
 if next(recipes) then d.recipes[line]=recipes;note('adventureRecipes','observed',line,#ids) end
end
local function materials(e)
 if not e.recipe or not C_TradeSkillUI then return end
 local info=read(C_TradeSkillUI.GetRecipeSchematic,e.recipe,false)
 if not info or not info.reagentSlotSchematics then return end
 local totals,choices,incomplete={},{},false
 for _,slot in ipairs(info.reagentSlotSchematics) do
  local items=slot.reagents
  if slot.required and items and #items==1 and items[1].itemID and slot.quantityRequired then
   local id=items[1].itemID
   totals[id]=(totals[id] or 0)+slot.quantityRequired
  elseif slot.required and items and #items>1 and slot.quantityRequired then
   local group={count=slot.quantityRequired}
   for _,it in ipairs(items) do if it.itemID then group[#group+1]=it.itemID end end
   if #group>1 then choices[#choices+1]=group else incomplete=true end
  elseif slot.required~=false then incomplete=true end
 end
 if next(totals) or next(choices) then
  e.materials=next(totals) and totals or nil
  e.alternatives=next(choices) and choices or nil
 end
 return info,incomplete
end
-- A vendor requirement must agree with the player's exact faction name
-- and a localized standing. A red line alone is not proof of reputation.
local function merchant()
 local d=data()
 local rep=C_Reputation
 if not d or not rep or not C_TooltipInfo or not C_TooltipInfo.GetMerchantItem then return end
 local vendor=read(UnitName,'npc')
 if not vendor or InCombatLockdown() then return end
 local needed={}
 for _,g in pairs(d.goals) do
  if not g.done then for id,n in pairs(g.materials or {}) do needed[id]=(needed[id] or 0)+n end end
 end
 local names,labels={},{}
 for i=1,read(rep.GetNumFactions or GetNumFactions) or 0 do
  local f=read(rep.GetFactionDataByIndex,i)
  if f and f.factionID and f.factionID>0 and f.name and not f.isHeader and f.reaction and f.reaction>0 then
   if names[f.name]~=nil then names[f.name]=false else names[f.name]=f end
  end
 end
 for i=1,8 do local s=_G['FACTION_STANDING_LABEL'..i];if s then labels[s]=i end end
 local function resolve(info)
  for _,line in ipairs(info and info.lines or {}) do
   local text=CPAPI.Scrub(line.leftText)
   if type(text)=='string' then
    text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
    local body=text:match('^Requires (.+)$')
    if body then
     for label,standing in pairs(labels) do
      local token=' - '..label
      local f=body:sub(-#token)==token and names[body:sub(1,-#token-1)]
      if f then return f,standing end
     end
    end
   end
  end
 end
 for index=1,read(GetMerchantNumItems) or 0 do
  local id=read(GetMerchantItemID,index)
  if id then
   if needed[id] then
    local info=read(C_MerchantFrame and C_MerchantFrame.GetItemInfo,index)
    local _,_,legacy,pack=read(GetMerchantItemInfo,index)
    d.suppliers=d.suppliers or {}
    remember(d.suppliers,id,{name=vendor,index=index,price=info and info.price or legacy,stack=info and info.stackCount or pack,
     area=read(GetRealZoneText),mapID=read(C_Map and C_Map.GetBestMapForUnit,'player')},128)
    note('adventureRecipes','observed',id,needed[id],'ingredient offered, no purchase')
   end
   local f,standing=resolve(read(C_TooltipInfo.GetMerchantItem,index))
   if f then
    local info=read(C_MerchantFrame and C_MerchantFrame.GetItemInfo,index)
    local _,_,legacy=read(GetMerchantItemInfo,index)
    local costs={}
    for k=1,read(GetMerchantItemCostInfo,index) or 0 do
     local _,n,link,name=read(GetMerchantItemCostItem,index,k)
     if n and (link or name) then costs[#costs+1]=n..' × '..(name or link) end
    end
    local where=read(GetRealZoneText)
    local area=read(C_Map and C_Map.GetBestMapForUnit,'player')
    remember(d.vendors,f.factionID..'/'..id..'/'..vendor,{id=id,source=vendor..' / '..(where or 'Location unknown'),
      mapID=area,price=info and info.price or legacy,costs=costs,faction=f.factionID,standing=standing,category=f.name},512)
   end
  end
 end
end
local function journalInstance()
 local id=read(EJ_GetCurrentInstance)
 if id and id>0 then return id end
 if CPAPI.IsRetailVersion and EncounterJournal then return CPAPI.Scrub(EncounterJournal.instanceID) end
end
local function visitJournal(add)
 -- Only read the current selection. Never change encounter, tier or loot filters.
 if not (C_EncounterJournal and EJ_GetNumLoot) then return end
 local order={}
 local current=journalInstance()
 if EJ_GetEncounterInfoByIndex and current then
  local index=1
  while index<=100 do
   local name,_,id=read(EJ_GetEncounterInfoByIndex,index,current)
   if not name or not id then break end
   order[id]=index
   index=index+1
  end
 end
 for i=1,read(EJ_GetNumLoot) or 0 do
  local r=read(C_EncounterJournal.GetLootInfoByIndex,i)
  if r and r.itemID then
   local name,journalOwner,boss,area
  if r.encounterID and r.encounterID>0 then
   -- EJ icons name a journal encounter. ENCOUNTER_END reports its separate dungeon id.
   local label,_,_,_,_,ownerID,dungeonID,mapID=read(EJ_GetEncounterInfo,r.encounterID)
   name=label
   if ownerID and ownerID>0 then journalOwner=ownerID end
   if dungeonID and dungeonID>0 then boss=dungeonID end
   if mapID and mapID>0 then area=mapID end
  end
  local owner=journalOwner or r.instanceID and r.instanceID>0 and r.instanceID or current
   local instance=owner and read(EJ_GetInstanceInfo,owner)
   local difficulty=read(EJ_GetDifficulty)
   local raid=owner and read(EJ_InstanceIsRaid,owner)
   local source=name or (r.encounterID and r.encounterID>0 and 'Encounter '..r.encounterID or 'Other loot')
   add({id=r.itemID,icon=r.icon,name=r.name,boss=boss,mapID=area,instance=instance,raid=raid,difficulty=difficulty,order=order[r.encounterID],
    source=(instance or 'Encounter Journal')..' / '..source..' / '..(difficulty or '?'),link=r.link,category=source})
  end
 end
end
local function learned()
 local lines,names={},{}
 if GetProfessions then
  for _,index in pairs({GetProfessions()}) do
   local name,_,skill,_,_,_,line=read(GetProfessionInfo,index)
   if line and name then lines[line]=skill;names[line]=name end
  end
 end
 return lines,names
end
-- Only Forever loads the separate reference tables. Expand one profession
-- or instance on demand. Reference rows never assert character ownership.
local reference=CPAPI.IsCamelotVersion and env.AdventurerReference
local recipeIndex={}
-- ItemRecipeSubclass is distinct from the skill line stored by GetProfessionInfo.
local patternSkill={[1]=165,[2]=197,[3]=202,[4]=164,[5]=185,[6]=171,[7]=129,[8]=333,[9]=356,[10]=755,[11]=773,
 Leatherworking=165,Tailoring=197,Engineering=202,Blacksmithing=164,Cooking=185,Alchemy=171,Enchanting=333}
local function patternLine(item,kind)
 if not item then return end
 if not kind and reference and reference.names and reference.names[item] then kind=reference.names[item]:match('|([^|]*)$') end
 if kind and kind:find('Recipe, ',1,true)==1 then return patternSkill[kind:sub(9)] end
 if not kind or kind=='' then
  local _,_,_,_,_,class,sub=read(C_Item and C_Item.GetItemInfoInstant,item)
  if class==9 then return patternSkill[sub] end
 end
end
local function recipeRecords(line)
 if recipeIndex[line] then return recipeIndex[line] end
 local rows={}
 local raw=reference and reference.recipes[line]
 if not raw then recipeIndex[line]=rows;return rows end
 for id,name,product,rank,grey,pattern,material in raw:gmatch('(%d+)|([^|\n]+)|(%d+)|(%d+)|(%d+)|(%d+)|([^\n]*)') do
  local rec={recipe=tonumber(id),name=name,skillLine=line,reference=true}
  if product~='0' then rec.id=tonumber(product) end
  if rank~='0' then rec.rank=tonumber(rank) end
  if grey~='0' then rec.grey=tonumber(grey) end
  if pattern~='0' then rec.pattern=tonumber(pattern) end
  if material~='' then
   rec.materials={}
   for item,n in material:gmatch('(%d+)x(%d+)') do rec.materials[tonumber(item)]=tonumber(n) end
  end
  rows[rec.recipe]=rec
 end
 recipeIndex[line]=rows
 return rows
end

local function build()
 local _,class=read(UnitClass,'player')
 local role=read(UnitGroupRolesAssigned,'player')
 local index=read(GetSpecialization)
 local spec,name
 if index then spec,name=read(GetSpecializationInfo,index) end
 return class,role~='NONE' and role or nil,spec,name
end
local sourceIndex
local function factsFor(id,fn)
 if not reference or not id then return end
 -- One inverted index of group references, built on first inspection.
 if not sourceIndex then
  local index={}
  local function group(list,...)
   local info={...}
   for key in list:gmatch('%d+') do
    local item=tonumber(key)
    local matches=index[item] or {}
    matches[#matches+1]=info
    index[item]=matches
   end
  end
  for _,r in ipairs(reference.rooms) do
   for _,boss in ipairs(r[6]) do group(boss[2],r[1],boss[1],r[5]) end
  end
  for key,t in pairs(reference.standing) do
   for rank,ids in pairs(t[4]) do group(ids,t[1],t[2],t[3],key,rank) end
  end
  sourceIndex=index
 end
 for _,row in ipairs(sourceIndex[id] or {}) do fn(unpack(row)) end
end
local function gate(e)
 if not e.instanceID or not env.ForeverAccess then return end
 for _,route in ipairs(env.ForeverAccess.routes or {}) do
  if e.instanceID==route.id then
   local side=read(UnitFactionGroup,'player')
   local key=own(route.item)
   if not (key and key>0) then
    for _,id in ipairs(route[side] or route.Both or {}) do
     local step=env.ForeverAccess.steps[id]
     local done=read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted,id)
     if done==nil then return route end
     if step and done==false then return route,id,step end
    end
   end
   return route
  end
 end
end
local function browseByRoom(filter,query)
 return filter=='Dungeons' or filter=='Raids' or reference and not query and
        (filter=='All' or filter=='Previous' or filter=='Future')
end
-- Immutable catalogue only. A single query may be projected repeatedly
-- as items arrive. Skip only groups proven to have no textual or ID match.
-- Only catalogue membership is fixed. Re-evaluate the player's skills
-- and the handful of entries without a reliable kind on each projection.
local roomCounts=reference and {}
local function visibleCount(group,skills)
 local counts=roomCounts[group]
 if not counts then
  counts={ordinary=0}
  for code in group[2]:gmatch('%d+') do
   local id=tonumber(code)
   local text=reference.names[id]
   local kind=text and text:match('|([^|]*)$')
   if not kind or kind=='' then
    counts.dynamic=counts.dynamic or {}
    counts.dynamic[#counts.dynamic+1]=id
   else
    local line=patternLine(id,kind)
    if line then
     counts.bySkill=counts.bySkill or {}
     counts.bySkill[line]=(counts.bySkill[line] or 0)+1
    else
     counts.ordinary=counts.ordinary+1
    end
   end
  end
  roomCounts[group]=counts
 end
 local n=counts.ordinary
 if counts.bySkill then
  for line,total in pairs(counts.bySkill) do
   if skills[line] then n=n+total end
  end
 end
 if counts.dynamic then
  for _,id in ipairs(counts.dynamic) do
   local line=patternLine(id,'')
   if not line or skills[line] then n=n+1 end
  end
 end
 return n
end
local roomTerm,misses
local function roomItems(add,filter,selected,query,fold,skills)
 if not reference then return end
 local search=query and query:lower()
 if search~=roomTerm then roomTerm,misses=search,search and {} or nil end
 local lvl=read(UnitLevel,'player')
 for _,r in ipairs(reference.rooms) do
  local zone,raid,lo,hi,place=r[1],r[2],r[3],r[4],r[5]
  local placeInfo=reference.places[zone]
  if raid and lo==0 and placeInfo then lo,hi=60,60 end
  local future=lvl and lo>0 and lvl<lo
  local earlier=lvl and hi>0 and lvl>hi
  if (not selected or selected==zone) and (filter~='Dungeons' or not raid) and (filter~='Raids' or raid)
   and (filter~='Previous' or earlier) and (filter~='Future' or future) and (filter~='Current' or not earlier and not future) then
   for order,group in ipairs(r[6]) do
    local source=zone..' / '..group[1]
    local first=not selected and browseByRoom(filter,query) and not query
    local heading=(future and 'Future' or earlier and 'Previous' or 'Current')..' • '..zone..' • '..group[1]
    local listed
   if first or fold and (earlier or future) then
    listed=visibleCount(group,skills)
   end
   if listed==0 then
    -- Do not leave an empty heading for another profession.
   elseif fold and listed and listed>1 and fold(heading,earlier or future) then
     add({key='group:'..source,category=group[1],name=group[1],instance=zone,raid=raid,order=order,
      previous=earlier,future=future,source=source,inspect=true,groupSize=listed})
    elseif first then
     add({key='index:'..source,listed=listed,source=source,instance=zone,raid=raid})
    elseif not misses or not misses[group] then
     local whole=not search or source:lower():find(search,1,true)
     local found=false
     for code in group[2]:gmatch('%d+') do
      local id=tonumber(code)
      local text=reference.names[id]
      if whole or code==search or text:lower():find(search,1,true) then
      found=true
      local name,color,kind=text:match('^([^|]+)|(%d+)|(.*)$')
      add({id=id,name=name,quality=tonumber(color),kind=kind,category=group[1],reference=true,instance=zone,raid=raid,
       instanceID=placeInfo and placeInfo[1],mapID=placeInfo and placeInfo[2],boss=placeInfo and placeInfo[3][group[1]],
       source=source,order=order,area=place,low=lo,high=hi,previous=earlier,future=future})
      end
     end
     if misses and not found then misses[group]=true end
    end
   end
  end
 end
end
local factionAllowed
local function recipeGates(r)
 if not r.recipe then return end
 if r.pattern then
  factsFor(r.pattern,function(group,owner,where,id,standing)
   local f=id and read(C_Reputation and C_Reputation.GetFactionDataByID,id)
   if id and factionAllowed(id,f) then
    if not r.learned and (own(r.pattern) or 0)==0 and f.reaction and f.reaction<standing then r.future=true end
    r.source=group..' / '..owner..' / '..where
    r.patternFaction=id;r.patternStanding=standing
   end
  end)
 end
 for _,req in ipairs(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements,r.recipe) or {}) do
  if req.met==false then r.unmet=req.name or 'Requirement unmet';r.future=true;break end
 end
end
local primed
function P.PrimeRecipes()
 if not CPAPI.IsRetailVersion or primed or not C_TradeSkillUI then return end
 local lines=learned()
 if not next(lines) then return end
 local ok=pcall(profession,lines)
 primed=ok
 if not ok then note('adventureRecipes','failed','initial read') end
end
local function professionRows(d,add,subset)
 local lines,names=learned()
 local skills={}
 for line,level in pairs(lines) do
  local src=d.recipes[line] or {}
  local book=recipeRecords(line)
  local function project(e,base)
   local r={}
   if base then for k,v in pairs(base) do r[k]=v end end
   for k,v in pairs(e) do r[k]=v end
   local api=C_TradeSkillUI
   -- Several hundred patterns can share the same skill line. Scope
   -- even the unavailable result to this projection only.
   local skillID=r.skillLine or line
   local skill=skills[skillID]
   if skill==nil then
    skill=read(api and api.GetProfessionInfoBySkillLineID,skillID) or false
    skills[skillID]=skill
   end
   r.skill=skill and skill.skillLevel or r.skillLine==line and level or r.skill or level
   if r.reference then
    local known=read(api and api.GetRecipeInfo,r.recipe)
    r.name=known and known.name or r.name
    r.icon=known and known.icon or r.icon or read(C_Spell and C_Spell.GetSpellTexture,r.recipe)
    if known and known.learned~=nil then r.learned=known.learned end
    if known and known.canSkillUp~=nil then r.canSkillUp=known.canSkillUp
    elseif r.grey and r.skill then r.canSkillUp=r.skill<r.grey end
    r.category=r.category or skill and skill.professionName or names[line] or 'Recipes'
    r.source=r.source or read(api and api.GetRecipeSourceText,r.recipe) or (r.pattern and (read(C_Item and C_Item.GetItemNameByID,r.pattern) or 'Recipe scroll') or 'Acquisition unknown')
   end
   r.future=r.rank and r.skill and r.rank>r.skill or r.disabled and not r.learned
   recipeGates(r)
   if subset then r.parentLine=line end
   add(r)
  end
  if subset then
   for id in pairs(subset[line] or {}) do
    if src[id] or book[id] then project(src[id] or book[id],book[id]) end
   end
  else
   for id,e in pairs(src) do project(e,book[id]) end
   for id,e in pairs(book) do if not src[id] then project(e) end end
  end
 end
end
-- An archived standing isn't a licence to display a currently unavailable faction.
-- Only verified Forever paths, native unlocks, or a current positive gain.
local common={[529]=true,[470]=true,[369]=true,[577]=true,[2827]=true,[2819]=true,[2747]=true}
local gained,priorStanding={},{}
factionAllowed=function(id,f)
 if not id or not f or f.factionID~=id or f.isHeader and not f.isHeaderWithRep then return false end
 local side=read(UnitFactionGroup,'player')
 if CPAPI.IsCamelotVersion then
  if id==2740 then return side=='Alliance' end
  if common[id] then return true end
 end
 local major=read(C_MajorFactions and C_MajorFactions.GetMajorFactionData,id)
 if major and major.isUnlocked~=nil then return major.isUnlocked==true end
 if read(C_Reputation and C_Reputation.IsFactionParagonForCurrentPlayer,id) then return true end
 return gained[id]==true
end
P.FactionAllowed=factionAllowed
local function observeStanding()
 local d=ConsolePortExpedition
 if not d or type(d.vendors)~='table' then return end
 local checked={}
 for _,v in pairs(d.vendors) do
  local id=v.faction
  if id and not checked[id] then
   checked[id]=true
   local f=read(C_Reputation and C_Reputation.GetFactionDataByID,id)
   local n=f and f.factionID==id and f.currentStanding
   if type(n)=='number' then
    if priorStanding[id] and n~=priorStanding[id] then gained[id]=n>priorStanding[id] end
    priorStanding[id]=n
   end
  end
 end
end
local function standingRows(d,add)
 if not reference then return end
 for id,group in pairs(reference.standing) do
  local f=read(C_Reputation and C_Reputation.GetFactionDataByID,id)
  if not f and C_Reputation and C_Reputation.GetFactionDataByID and (common[id] or id==2740) then f={factionID=id,name=group[1]} end
  if factionAllowed(id,f) and f.name then
   for standing,items in pairs(group[4]) do
    for code in items:gmatch('%d+') do
     local seen=d.vendors[id..'/'..code..'/'..group[2]]
     if not seen then
      local text=reference.names[tonumber(code)]
      local name,color
      if text then name,color=text:match('^([^|]+)|(%d+)') end
      add({id=tonumber(code),name=name,quality=tonumber(color),source=group[2]..' / '..group[3],faction=id,standing=standing,
       category=f.name,order=standing,future=not f.reaction or f.reaction<standing,reference=true})
     end
    end
   end
  end
 end
end
-- Observe the current native Journal without mutating its tier, encounter,
-- class, difficulty or slot filters. Keep only the most recent 24 views.
local visits,visitOrder={},{}
local function captureJournal()
 if P.Invalidate then P.Invalidate("EJ_DIFFICULTY_UPDATE") end
 local id=journalInstance()
 if not id or id<=0 or not C_EncounterJournal then return end
 local key=id..'/'..(read(EJ_GetDifficulty) or 0)
 local found={}
 visitJournal(function(e)
  if e.instance and e.id then found[e.source..'/'..e.id]=e end
 end)
 if not next(found) then return end
 local old=visits[key]
 if not old then
  old={};visits[key]=old
  if #visitOrder>=24 then visits[table.remove(visitOrder,1)]=nil end
  visitOrder[#visitOrder+1]=key
 end
 for k,e in pairs(found) do old[k]=e end
 note('armorySource','observed',id,#visitOrder,'filtered native loot')
end
local capturePending
local function queueCapture()
 if capturePending then return end
 capturePending=true
 RunNextFrame(function()
  capturePending=nil
  if not pcall(captureJournal) then note('armorySource','failed','journal read')
  elseif A.Changed then A.Changed('Armory') end
 end)
end
if (EJ_GetCurrentInstance or CPAPI.IsRetailVersion) and C_EncounterJournal and hooksecurefunc then
 for _,api in ipairs({'EJ_SelectInstance','EJ_SelectEncounter','EJ_SetDifficulty','EJ_SetLootFilter'}) do
  if type(_G[api])=='function' then hooksecurefunc(api,queueCapture) end
 end
end
local function journalRows(d,add,filter,selected,query,fold)
 local push,skills,excluded=add,learned(),0
 local function add(e)
  local line=patternLine(e.id,e.kind)
  if line and not skills[line] then excluded=excluded+1;return end
  push(e)
 end
 for _,e in pairs(d.loot) do add(e) end
 visitJournal(add)
 for _,cache in pairs(visits) do for _,e in pairs(cache) do add(e) end end
 roomItems(add,filter,selected,query,fold,skills)
 if excluded>0 then note('adventurePlan','observed','profession filter',excluded,'excluded patterns') end
end

local function renown(add)
 local m=C_MajorFactions
 if not CPAPI.IsRetailVersion or not m then return end
 for _,id in ipairs(read(m.GetMajorFactionIDs) or {}) do
  local f=read(m.GetMajorFactionData,id)
  if f and f.isUnlocked and f.renownLevel then
   for _,level in ipairs(read(m.GetRenownLevels,id) or {}) do
    local n=level.level
    if n then
     for _,r in ipairs(read(m.GetRenownRewardsForLevel,id,n) or {}) do
      if r.itemID then add({id=r.itemID,category=f.name,source=f.name..' / Renown '..n,major=id,renown=n,future=n>f.renownLevel}) end
     end
    end
   end
  end
 end
end
local desired
local function slotOf(item)
 local _,_,_,slot=read(C_Item.GetItemInfoInstant,item)
 if not slot then local _,_,_,_,_,_,_,_,s=read(C_Item.GetItemInfo,item);slot=s end
 return slot
end
local function membership(id)
 local sets={}
 for _,s in ipairs(read(C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) or {}) do
  for _,i in pairs(read(C_EquipmentSet.GetItemIDs,s) or {}) do
   if i==id then sets[#sets+1]=read(C_EquipmentSet.GetEquipmentSetInfo,s) or tostring(s);break end
  end
 end
 return sets
end
local function priorities(item)
 local x=character()
 local d=data()
 local stats=read(C_Item.GetItemStats,item) or {}
 local key=d and d.priority
 local facts={}
 if x.specialty then facts[#facts+1]=x.specialty end
 if x.role and x.role~='NONE' then facts[#facts+1]=x.role end
 if key then facts[#facts+1]=(_G[key] or key)..' '..(stats[key] or '?')..' (your priority)' end
 if x.role=='TANK' and stats.ITEM_MOD_STAMINA_SHORT then facts[#facts+1]='Stamina '..stats.ITEM_MOD_STAMINA_SHORT end
 if x.role=='HEALER' and stats.ITEM_MOD_INTELLECT_SHORT then facts[#facts+1]='Intellect '..stats.ITEM_MOD_INTELLECT_SHORT end
 local spell,points
 for name,n in pairs(x.talents) do
  if type(name)=='string' and x.known[name] and (not points or n>points or n==points and name<spell) then spell,points=name,n end
 end
 if spell then facts[#facts+1]='Learned talent • '..spell..' ('..points..')' end
 local _,_,_,loc=read(C_Item.GetItemInfoInstant,item)
 if loc=='INVTYPE_SHIELD' and (x.known[871] or x.known[23922]) then facts[#facts+1]='Known shield ability' end
 if loc=='INVTYPE_RANGED' or loc=='INVTYPE_RANGEDRIGHT' then
  if x.known[3044] or x.known[75] then facts[#facts+1]='Known ranged ability' end
 end
 return table.concat(facts,' • '),stats[key]
end
P.Evaluation=priorities
local function expedition(d)
 local g=d.goals[d.active]
 if g and not g.done then return g end
end
local function relates(g,v)
 if not g then return true end
 if g==v then return true end
 if g.instanceID and v.instanceID then return g.instanceID==v.instanceID end
 if g.instance and v.instance then return g.instance==v.instance end
 return g.mapID and g.mapID==v.mapID or g.faction and g.faction==v.faction or g.skillLine and g.skillLine==v.skillLine
end
local function inventory(add,prep,scope)
 local x=prep and character()
 local focus=desired and not prep and desired
 local wanted=scope and scope.id and slotOf(scope.link or scope.id)
 if focus then
  add({link=focus.link,id=focus.id,name=focus.name,source='Selected for comparison',category='Selected item',order=-1,inspect=true,compare=true})
 end
 local function inspect(link,n,source)
  local id=link and tonumber(link:match('item:(%d+)'))
  if not id then return end
  local _,_,_,slot,icon,class=read(C_Item.GetItemInfoInstant,link)
  if prep then
   local category
   if scope and scope.materials and scope.materials[id] then return end
   if class==0 then category='Optional • available consumables'
   elseif class==6 and (x.known[75] or x.known[3044] or x.class=='HUNTER') then category='Optional • ammunition'
   elseif class==12 and not scope then category='Quest items • verify relevance'
   elseif slot and slot~='' and (wanted==slot or source=='Equipped' and #membership(id)>0) then
    category='Optional • compare '..(_G[slot] or slot)
    source=source..' • '..priorities(link)
   end
   if category then add({link=link,id=id,count=n,icon=icon,category=category,source=source,inspect=true}) end
  elseif slot and slot~='' and (not focus or focus.slot==slot) then
   local detail,value=priorities(link)
   add({link=link,id=id,count=n,icon=icon,category=_G[slot] or slot,source=source,evaluation=detail,value=value})
  end
 end
 if not prep or scope then
  for i=1,19 do inspect(read(GetInventoryItemLink,'player',i),1,'Equipped') end
  for _,kind in ipairs({'Personal','Warband'}) do
   local b=read(A.BankData,kind)
   for _,r in ipairs(b and b.rows or {}) do inspect(r.link,r.count,kind..' bank snapshot') end
  end
 end
 for bag=0,NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
  for i=1,read(C_Container.GetContainerNumSlots,bag) or 0 do
   local item=read(C_Container.GetContainerItemInfo,bag,i)
   if item then inspect(item.hyperlink,item.stackCount,'Bags') end
  end
 end
end
local function identifyQuest(id,map)
 local current,kind,_,_,_,_,_,instance=read(GetInstanceInfo)
 local here=read(C_Map and C_Map.GetBestMapForUnit,'player')
 local info=map and read(C_Map and C_Map.GetMapInfo,map)
 if info and Enum and Enum.UIMapType and Enum.UIMapType.Dungeon and info.mapType==Enum.UIMapType.Dungeon then
  if (kind=='party' or kind=='raid') and here==map then return instance,current,kind=='raid','Current objective floor' end
  if reference then
   for zone,z in pairs(reference.places or {}) do
    if zone==info.name then return z[1],zone,nil,'Verified dungeon map' end
   end
  end
 end
 local zone=read(CPAPI.AdventureQuestDungeon,id)
 if zone and zone~='' then
  if (kind=='party' or kind=='raid') and current==zone then return instance,zone,kind=='raid','Verified quest area' end
  if reference then
   for _,r in ipairs(reference.rooms) do
    local z=reference.places[r[1]]
    if z and r[1]==zone then return z[1],zone,r[2],'Quest area' end
   end
  end
  return nil,zone,nil,'Quest area'
 end
 local access=env.ForeverAccess
 local side=read(UnitFactionGroup,'player')
 for _,r in ipairs(access and access.routes or {}) do
  for _,quest in ipairs(r[side] or r.Both or {}) do
   if quest==id then return r.id,r.name,r.raid,'Access prerequisite',true end
  end
 end
end
local function listQuests(add)
 local q=C_QuestLog
 if not q then return end
 for i=1,read(q.GetNumQuestLogEntries) or 0 do
  local info=read(q.GetInfo,i)
  if info and not info.isHeader and info.questID and info.title then
   local id=info.questID
   local name,group,alts,follow,dungeon=read(CPAPI.AdventureQuestInfo,id)
   local map=read(GetQuestUiMapID or q.GetQuestUiMapID,id)
   if not map or map<1 then map=nil end
   local chain={}
   local function requirement(ids,label)
    local names={}
    for _,other in pairs(type(ids)=='table' and ids or {}) do
     if type(other)=='number' and other>0 then
      local title=read(CPAPI.AdventureQuestInfo,other) or read(q.GetTitleForQuestID,other)
      names[#names+1]=(title or '#'..other)..(read(q.IsQuestFlaggedCompleted,other) and ' (complete)' or '')
     end
    end
    if #names>0 then chain[#chain+1]=label..table.concat(names,', ') end
   end
   requirement(group,'Requires all • ');requirement(alts,'Requires one • ')
   if type(follow)=='number' then requirement({follow},'Next • ') end
   for _,objective in ipairs(read(q.GetQuestObjectives,id) or {}) do
    if objective.text and not objective.finished then chain[#chain+1]=objective.text end
   end
   local instanceID,instance,raid,why,access=identifyQuest(id,map)
   if why and instance then chain[#chain+1]=why..' • '..instance end
   if dungeon and not instance then chain[#chain+1]='Dungeon destination unverified' end
   add({quest=id,name=info.title,mapID=map,icon=132049,instance=instance,instanceID=instanceID,raid=raid,accessStep=access,
    category=dungeon and 'Dungeon chain' or 'Quest',source=table.concat(chain,'\n')})
  end
 end
end
-- Dock samples are explicit observations by this player. No layer or phase
-- is inferred from route length. Unfinished trips are discarded on reload.
local crossing
local function near(e)
 if read(C_Map.GetBestMapForUnit,'player')~=e.map then return end
 local p=read(C_Map.GetPlayerMapPosition,e.map,'player')
 if not p or not CreateVector2D then return end
 local a,x=read(C_Map.GetWorldPosFromMapPos,e.map,p)
 local b,y=read(C_Map.GetWorldPosFromMapPos,e.map,CreateVector2D(e.stop[1],e.stop[2]))
 return x and y and a and a==b and (x.x-y.x)^2+(x.y-y.y)^2<=80^2
end
-- Dock sightings include waiting and walking. Never train the sailing clock with them.
local origin
local function observeStop(cancel)
	if cancel or not CPAPI.AdventureStops or read(UnitOnTaxi,'player') or read(UnitIsDeadOrGhost,'player')
		or read(UnitInVehicle,'player') then origin=nil;return end
	local map=read(C_Map.GetBestMapForUnit,'player')
	local rows=map and CPAPI.AdventureStops(map)
	if not rows then return end
	local realm=read(GetRealmID)
	if not realm or realm<=0 then return end
	local found
	for _,r in ipairs(rows) do
		if r[7] and near({map=map,stop=r}) then
			if found then origin=nil;return end
			found=r
		end
	end
	if not found then return end
	local prev=origin
	local now=time()
	if prev and prev.realm==realm and prev.path==found[7] and prev.from==found[3] and now>=prev.at and now-prev.at<=900 then return end
 origin={path=found[7],from=found[3],to=found[4]:match(' to (.+)$'),realm=realm,at=now}
 note('transportPhase','attempt',found[7],map,'near stop, departure unverified')
	if not prev or prev.realm~=realm or found[7]~=prev.path or found[3]~=prev.to then return end
	local duration=now-prev.at
	if duration<5 or duration>900 then return note('transportPhase','unverified',prev.path,duration,'dock interval excluded') end
	local d=data()
	if not d then return end
	d.dockVisits=d.dockVisits or {}
	remember(d.dockVisits,realm..'/'..prev.path..'/'..prev.from,{to=found[3],s=duration},64)
	note('transportPhase','observed',prev.path,duration,'matched stops, wait included, vessel unverified')
end
if CPAPI.IsCamelotVersion then CPAPI.ObserveAdventureStop=observeStop end
local function recentStop(t,realm,r)
	local prefix=realm..'/'..r[7]..'/'
	local now=time()
	local function recent(h)
		return h and h.s and h.time and now>=h.time and now-h.time<604800
	end
	local visits=t.dockVisits or {}
	local sample=visits[prefix..r[3]]
	if recent(sample) then return ('Last stop to stop %ds (includes waiting)'):format(sample.s) end
	for _,set in ipairs({t.passages or {},visits}) do
		for key,h in pairs(set) do
			if key:sub(1,#prefix)==prefix and h.to==r[3] and recent(h) then
				return ('Last inbound %ds'):format(h.s)..(set==visits and ' (includes waiting)' or ' (recorded crossing)')
			end
		end
	end
end
-- A recorded trip and an observed departure interval are different measurements.
-- Never use a crossing time as a vessel's return period or an inferred layer clock.
local function scheduleFor(r,map)
 local realm=read(GetRealmID)
 local t=ConsolePortExpedition
 if not r or not r[7] or not realm or type(t)~='table' then return end
 local h=type(t.passages)=='table' and t.passages[realm..'/'..r[7]..'/'..r[3]]
 local ride,period
 if env.CrossingTime then ride,period=env.CrossingTime(r,map) end
 local fallback=ride and ('Ride ~%ds • cycle ~%ds • phase unknown'):format(ride,period)
 if type(h)~='table' or not h.s or not h.time then return fallback or recentStop(t,realm,r) end
 local elapsed=time()-h.time
 if elapsed<0 or elapsed>=604800 then return fallback or recentStop(t,realm,r) or 'Prior timing stale' end
 local text=('Learned crossing %ds (%d trips)'):format(h.s,h.n or 1)
 if h.depart and h.interval and (h.matches or 0)>=2 then
  local untilNext=h.depart+h.interval-time()
  if untilNext>0 and untilNext<h.interval then
   return text..(' • estimated next recorded departure in %ds, arrival in %ds • local samples, layer unknown'):format(untilNext,untilNext+h.s)
  end
 end
 return text..' • phase unknown'
end
if CPAPI.IsCamelotVersion then CPAPI.AdventureTiming=scheduleFor end
local function portActions(add)
 local d=data()
 local realm=read(GetRealmID)
 local stops={}
 CPAPI.AdventureRoutes(function(e)
  if e.stop then stops[#stops+1]=e else add(e) end
 end)
 if not d or not realm or realm<=0 then for _,e in ipairs(stops) do add(e) end;return end
 d.passages=d.passages or {}
 if crossing and (time()-crossing.at>900 or time()<crossing.at or crossing.realm~=realm) then crossing=nil end
 local function offer(key,title,detail,fn)
  add({key=key,name=title,source=detail,category='Current journey',icon=132057,inspect=true,command=fn})
 end
 if crossing then
  local h=d.passages[crossing.key]
  local now=time()
  local function recent(row)
   return row and row.s and row.time and now>=row.time and now-row.time<604800
  end
  local sampled=not recent(h)
  if sampled and crossing.ride then h={s=crossing.ride,time=crossing.at};sampled=false end
  if sampled then h=d.dockVisits and d.dockVisits[crossing.key] end
  local left=recent(h) and h.s-(now-crossing.at)
  local estimate=left and left>0 and ('Estimated remaining '..left..'s'..(sampled and ' (stop sample includes waiting)' or ''))
  offer('cancel','Cancel timing • '..crossing.name,estimate or 'Arrival time unknown',
   function() crossing=nil;note('transportPhase','cancelled') end)
 end
 for _,e in ipairs(stops) do
  local r=e.stop
  local id=realm..'/'..r[7]..'/'..r[3]
  local h=d.passages[id]
  local timing=scheduleFor(r,e.map)
  if timing then e.source=e.source:gsub(' • phase unknown','')..' • '..timing end
  add(e)
  if near(e) then
   if not crossing then
    offer('depart:'..id,'Record departure • '..r[4],'Select only at departure',function()
     if crossing or not near(e) then return end
     crossing={at=time(),ride=env.CrossingTime and env.CrossingTime(r,e.map),name=r[4],from=r[3],to=r[4]:match(' to (.+)$'),key=id,realm=realm,path=r[7]}
     note('transportPhase','attempt',r[7],e.map,'player reported departure')
    end)
   elseif r[7]==crossing.path and r[3]==crossing.to then
    offer('arrive:'..id,'Record arrival • '..r[3],'Select only at arrival',function()
     if not crossing or not near(e) or r[7]~=crossing.path or r[3]~=crossing.to then return end
     local sample=time()-crossing.at
     local key=crossing.key
     local prev=d.passages[key]
     local from,depart=crossing.from,crossing.at
     crossing=nil
     if sample<5 or sample>900 or prev and time()-prev.time<604800 and math.abs(prev.s-sample)>prev.s*.35 then
      note('transportPhase','unverified',r[7],sample,'outlier excluded');return
     end
     if prev and (time()<prev.time or time()-prev.time>=604800) then prev=nil end
     local count=math.min(8,prev and prev.n+1 or 1)
     local mean=math.floor((((prev and prev.s or 0)*(count-1)+sample)/count)+.5)
     local nextTrip={n=count,s=mean,depart=depart,to=r[3]}
     local gap=prev and prev.depart and depart-prev.depart
     if gap and gap>sample and gap<=900 then
      if prev.interval and math.abs(prev.interval-gap)<=math.max(3,prev.interval*.03) then
       nextTrip.matches=math.min(6,(prev.matches or 1)+1)
       nextTrip.interval=math.floor((prev.interval+gap+1)/2)
      else nextTrip.matches,nextTrip.interval=1,gap end
     end
     remember(d.passages,key,nextTrip,64)
     note('transportPhase','observed',r[7],sample,'player reported near both stops')
     if A.Chronicle and A.Chronicle.Passage and not pcall(A.Chronicle.Passage,from,r[3]) then
      note('transportPhase','failed',r[7],nil,'chapter write')
     end
    end)
   end
  end
 end
end
local destination
local function prefix()
 local realm=read(GetRealmID)
 if not realm or realm==0 then realm=read(GetNormalizedRealmName) end
 local side=read(UnitFactionGroup,'player')
 return realm and side and table.concat({CPAPI.IsCamelotVersion and 'Forever' or 'Retail',realm,side,GetLocale(),''},'/')
end
function CPAPI.RecordAdventureFlight(k,from,to,receipt)
 local d=data()
 local t=ConsolePortTravelTimes and ConsolePortTravelTimes[k]
 local p=prefix()
 if not d or not p or k:sub(1,#p)~=p or not t or receipt~=t or not t.t or type(from)~='number' or type(to)~='number'
  or from==to or not read(C_Map.GetMapInfo,from) or not read(C_Map.GetMapInfo,to) then return end
 local list=d.flights or {}
 local n,old=0,nil
 for key,v in pairs(list) do
  n=n+1
  if not old or v.at<list[old].at then old=key end
 end
 if n>=96 and not list[k] then list[old]=nil end
 list[k]={from=from,to=to,at=t.t}
 d.flights=list
 note('flightSample','observed',from,to,'directed landing')
 if A.Changed then A.Changed('Plan') end
end
function CPAPI.AdventureFlights()
 local links={}
 local list=ConsolePortExpedition and ConsolePortExpedition.flights
 if not list then return links end
 local p=prefix()
 for k,r in pairs(list) do
  if p and k:sub(1,#p)==p and r.at and time()>=r.at and time()-r.at<=2592000 then
   local m=ConsolePortTravelTimes and ConsolePortTravelTimes[k]
   local a=links[r.from] or {}
   a[#a+1]={to=r.to,name=k:match('([^/]+)$'),seconds=m and m.t and m.t>=r.at and m.s}
   links[r.from]=a
  end
 end
 return links
end
local function journey(add,planner)
 local t=data()
 local map=read(C_Map and C_Map.GetBestMapForUnit,'player')
 local active=t and t.active and t.goals[t.active]
 if planner then
  if P.Buffs then
   P.Buffs(function(r)
    if r.buffMaps and not r.activeAura then
     for _,id in ipairs(r.buffMaps) do
      local m=read(C_Map.GetMapInfo,id)
      local target=id
      if m and m.name then add({name=r.name..' • '..m.name,key=r.key..'/'..id,source=r.acquire..' • timing unknown',category='Optional buff stops',
       inspect=true,icon=r.icon,command=function()guide.destination(target);note('roadOpen','requested',map,target,'buff stop')end}) end
     end
    end
   end)
  end
  for k,g in pairs(t.goals) do
   local goal=g
   local place=not g.done and g.mapID and read(C_Map and C_Map.GetMapInfo,g.mapID)
   if place and place.name then
    add({key='destination:'..k,name=goal.name..' • '..place.name,category='Goal destinations',
     source='Plan to the recorded area • availability unverified',icon=goal.icon,inspect=true,command=function()
      if t.goals[goal.key]~=goal or goal.done then return end
      t.active=goal.key;guide.destination(goal.mapID)
      note('roadOpen','requested',map,destination,'planned goal')
     end})
   end
  end
 end
 local goal=destination or active and not active.done and active.mapID
 local info=goal and read(C_Map.GetMapInfo,goal)
 if planner and info then
  local path=read(CPAPI.AdventureJourney,map,goal)
  local heading=not map and 'Location unavailable' or not path and 'No verified connection' or #path==0 and 'In destination zone' or #path..' verified connections'
  add({key='route',name=info.name..' • '..heading,icon=132057,inspect=true,category='1   Journey',source=destination and 'Clear chosen route' or 'Active goal • last observed area',
   command=destination and function() guide.destination(nil) end})
  for i,leg in ipairs(path or {}) do
   local r=leg.record
   local from,to=read(C_Map.GetMapInfo,leg.from),read(C_Map.GetMapInfo,leg.to)
   if from and to then
    local here=from.name..' → '..to.name
    local description
    if leg.spell then description='Teleport • '..(read(C_Spell.GetSpellName,leg.spell) or leg.spell)..' • check local restrictions'
    elseif leg.flight then description='Observed flight • '..leg.flight.name..(leg.flight.seconds and ' • estimated '..leg.flight.seconds..'s' or '')
    else description=('%.1f, %.1f'):format(100*r[1],100*r[2]) end
    if leg.portal then description='Portal • '..description..' • verify local phase' end
    if leg.stop then description=r[4]..' • '..description..' • '..(scheduleFor(r) or 'schedule unknown') end
    local matches=0
    for _,g in pairs(t.goals) do if not g.done and g.mapID==leg.to then matches=matches+1 end end
    add({key='segment'..i,name=('%02d   '):format(i)..here,category='2   Connections',map=leg.from,inspect=true,
     source=description..(matches>0 and ' • '..matches..' goals nearby' or ''),step=i,icon=132057})
   end
  end
 end
 local realm=read(GetRealmID)
 if not realm or realm==0 then realm=read(GetNormalizedRealmName) end
 local side=read(UnitFactionGroup,'player')
 local prefix=realm and side and table.concat({CPAPI.IsCamelotVersion and 'Forever' or 'Retail',realm,side,GetLocale(),''},'/')
 for k,r in pairs(ConsolePortTravelTimes or {}) do
  if prefix and type(k)=='string' and k:sub(1,#prefix)==prefix and type(r)=='table' and r.t and r.s and time()>=r.t and time()-r.t<=2592000 then
   local path=k:match('([^/]+)$')
   if path and path:find('>') then
    add({key=k,name=path:gsub('>',' → '),icon=132057,category='Observed routes',source=('Learned duration %ds • %d samples'):format(r.s,r.n or 1),inspect=true})
   end
  end
 end
 if CPAPI.AdventureRoutes then
  local ok=pcall(portActions,function(e)
   if planner and e.destination then
    e.command=function()
     guide.destination(e.destination)
     note('roadOpen','requested',map,destination,'plan route only')
    end
    e.source=e.source..' • plan to this destination'
   end
   add(e)
  end)
  if not ok then note('transportPhase','failed',nil,nil,'reference unavailable') end
 end
 for _,id in ipairs(CPAPI.TravelSpells or {}) do
  if read(IsPlayerSpell,id) then
   local name=read(C_Spell.GetSpellName,id)
   if name then add({key='spell:'..id,name=name,icon=read(C_Spell.GetSpellTexture,id),category='Travel spells',inspect=true,source='Learned • check restrictions before travel'}) end
  end
 end
end
local function history(add,query)
 local c=A.Chronicle
 local d=c and read(c.Data)
 if not d or type(d.days)~='table' then return end
 for k,m in pairs(d.first or {}) do
  if m[1] and m[2] and d.days[m[1]] then
   add({key='first:'..k,name=m[2],day=m[1],category='Milestones',icon=m[4] or 133743,source='First observed • '..m[1],inspect=true})
  end
 end
local totals,days,earliest,latest={},0
 local names={quests='Quests completed',boss='Boss victories',dungeon='Dungeon completions',appearance='Appearances',goal='Goals',wipe='Unsuccessful attempts'}
 local needle=query and query:lower()
 local found=needle and read(c.Dates,query)
 local dates={}
 if found then for _,key in ipairs(found) do dates[key]=true end end
 for day,record in pairs(d.days) do
  if type(day)=='string' and type(record)=='table' and type(record.s)=='table' then
   days=days+1
   if not earliest or day<earliest then earliest=day end
   if not latest or day>latest then latest=day end
   for k in pairs(names) do
    local v=record.s[k]
    if type(v)=='number' and v>0 then totals[k]=(totals[k] or 0)+v end
   end
   local where=record.from or record.zone or record.to
   if record.to and record.to~=where then where=where..' → '..record.to end
   local voice=type(record.voice)=='table' and record.voice or nil
   local info=where or 'Read Chronicle'
   if record.start and record.finish and record.start~=record.finish then info=info..' • level '..record.start..' → '..record.finish end
   if voice and voice.spec then info=info..' • '..voice.spec end
   if needle and not info:lower():find(needle,1,true) and not day:find(needle,1,true) and (not found or dates[day]) then
    for _,entry in ipairs(record.events or {}) do
     local label=entry[3]
     if type(label)=='string' and label:lower():find(needle,1,true) then
      info=info..' • '..label;break
     end
    end
   end
   add({key='day:'..day,bookMatch=dates[day],name=day,day=day,category='Chronicle',icon=133743,source=info,inspect=true})
  end
 end
 if days>0 and not query then
  local labels={}
  for k,v in pairs(totals) do labels[#labels+1]=names[k]..' • '..v end
  table.sort(labels)
  add({key='recorded',name=days..' recorded days • '..earliest..' to '..latest,day=latest,
   category='Recorded legacy',icon=133743,source=table.concat(labels,'\n'),inspect=true})
 end
end
-- Consult only the current native lockout snapshot. Absence of data does not establish access.
local function locked(instance,difficulty)
 if not instance then return end
 for i=1,read(GetNumSavedInstances) or 0 do
  local name,_,reset,diff,lockedHere,_,_,_,_,_,size,kills=read(GetSavedInstanceInfo,i)
  if name==instance and lockedHere and reset and reset>0 and (not difficulty or difficulty==diff) then
   return i,reset,diff,size,kills
  end
 end
end
local function cleared(g)
 if not g.difficulty or not g.boss or not g.instance then return end
 local _,_,_,n,kills=locked(g.instance,g.difficulty)
 return type(n)=='number' and n>0 and kills==n
end
function P.Recommend()
 local d=ConsolePortExpedition
 if type(d)~='table' or type(d.goals)~='table' then return end
 local here,kind=read(GetInstanceInfo)
 local best,score,total,groups=nil,nil,0,{}
 local level=read(UnitLevel,'player')
 local map=read(C_Map and C_Map.GetBestMapForUnit,'player')
 local neededSteps={}
 local path={}
 local active=d.active and d.goals[d.active]
 local goal=destination or active and not active.done and active.mapID
 if map and goal then
  for _,leg in ipairs(read(CPAPI.AdventureJourney,map,goal) or {}) do path[leg.to]=true end
  path[goal]=true
 end
 local skillSet
 local function priority(g)
  local line=not g.recipe and patternLine(g.id)
  if line then
   skillSet=skillSet or learned()
   if not skillSet[line] then return -100000 end
  end
  -- A requirement changes the recommendation, never completion or the saved plan.
  if g.quest and neededSteps[g.quest] and not read(CPAPI.AdventureQuestRestriction,g.quest) then return 100+neededSteps[g.quest] end
  if cleared(g) then return -100000 end
  local _,step=gate(g)
  if step then return -100000 end
  if g.quest and read(CPAPI.AdventureQuestRestriction,g.quest) then return -100000 end
  if g.quest then
   local _,all,any=read(CPAPI.AdventureQuestInfo,g.quest)
   local done=C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
   if type(all)=='table' then for _,id in pairs(all) do if read(done,id)==false then return -100000 end end end
   if type(any)=='table' and next(any) then
    local open=false
    for _,id in pairs(any) do if read(done,id)~=false then open=true;break end end
    if not open then return -100000 end
   end
  end
  if g.low and level and g.low>level then return -100000 end
  local standing=g.faction and read(C_Reputation and C_Reputation.GetFactionDataByID,g.faction)
  if g.faction and (not factionAllowed(g.faction,standing) or not standing.reaction) then return -100000 end
  local major=g.major and read(C_MajorFactions and C_MajorFactions.GetMajorFactionData,g.major)
  local skill=g.skillLine and skillOf(g.skillLine)
  if standing and standing.reaction and g.standing and standing.reaction<g.standing then return -100000 end
  if g.major and (not major or not major.isUnlocked or not major.renownLevel or g.renown and major.renownLevel<g.renown) then return -100000 end
  if g.patternFaction and not g.learned and (own(g.pattern) or 0)==0 then
   local f=read(C_Reputation and C_Reputation.GetFactionDataByID,g.patternFaction)
   if not factionAllowed(g.patternFaction,f) or not f.reaction or f.reaction<g.patternStanding then return -100000 end
  end
  if (g.metric or g.recipe and g.skillLine) and not skill then return -100000 end
  if g.recipe then
   for _,req in ipairs(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements,g.recipe) or {}) do
    if req.met==false then return -100000 end
   end
  end
  if skill and g.rank and skill<g.rank then return -100000 end
  if g.id and level and not g.recipe then
   local _,_,_,_,min=read(C_Item and C_Item.GetItemInfo,g.id)
   if min and min>level then return -100000 end
  end
  if samePlace(g) and (kind=='party' or kind=='raid') then return 10000 end
  if g.id and d.priority and not g.recipe then
   local stats=read(C_Item.GetItemStats,g.id)
   if stats and (stats[d.priority] or 0)>0 then return (map and g.mapID==map and 2 or 0)+.25 end
  end
  if map and g.mapID==map then return 2 end
  return 0
 end
 for k,g in pairs(d.goals) do
  if type(g)=='table' and not g.done then
   if g.instanceID then
    local _,req=gate(g)
    if req then neededSteps[req]=(neededSteps[req] or 0)+1 end
   end
   total=total+1
  end
 end
 local eligible={}
 for k,g in pairs(d.goals) do
  if not g.done then
   local n=priority(g)
   if n>=0 then
    local buckets={}
    eligible[k]={g,n,buckets}
    local function join(label,id)
     if not id then return end
     local tag=label..id
     if not buckets[tag] then buckets[tag]=true;groups[tag]=(groups[tag] or 0)+1 end
    end
    join('instance:',g.instanceID or g.instance)
    join('quest:',g.quest)
    join('map:',g.mapID)
    join('route:',path[g.mapID] and goal)
    join('standing:',g.faction or g.patternFaction)
    join('renown:',g.major)
    if g.metric then join('skill:',g.skillLine) end
    for id in pairs(g.materials or {}) do if (own(id) or 0)<g.materials[id] then join('material:',id) end end
   end
  end
 end
 local count,reason=0
 for k,v in pairs(eligible) do
  local g,n,buckets=unpack(v)
  local size,why=1
  for tag in pairs(buckets) do
   if groups[tag]>size or size>1 and groups[tag]==size and tag<why then size,why=groups[tag],tag end
  end
  local rank=size+n+(d.active==k and .5 or 0)
  if not score or rank>score or rank==score and k<best.key then best,score,count,reason=g,rank,size,why end
 end
 if best then
  local label=best.instance or best.source and best.source~='' and best.source or best.name
  if reason then
   if reason:find('^route:') then label='Planned route'
   elseif reason:find('^material:') then label='Shared materials'
   elseif reason:find('^standing:') or reason:find('^renown:') then label='Shared reputation'
   elseif reason:find('^map:') then label='Shared area' end
  end
  return label..'  •  '..count..' of '..total..' goals',best
 end
 if total>0 then return 'Review requirements • '..total..' goals' end
end
-- Session-only, lazy provider slices. Overflow streams through the same
-- predicate, never truncates matches. A closed panel releases every slice.
local index,revision={},0
local invalid={
 ITEM_DATA_LOAD_RESULT={'Armory','Recipes','Reputation'},PLAYER_LEVEL_UP={'Armory'},
 ENCOUNTER_LOOT_RECEIVED={'Armory'},EJ_LOOT_DATA_RECIEVED={'Armory'},EJ_DIFFICULTY_UPDATE={'Armory'},
 TRADE_SKILL_LIST_UPDATE={'Recipes'},NEW_RECIPE_LEARNED={'Recipes'},SKILL_LINES_CHANGED={'Recipes','Armory'},
 UPDATE_FACTION={'Reputation','Recipes'},MAJOR_FACTION_RENOWN_LEVEL_CHANGED={'Reputation'},
 MERCHANT_SHOW={'Reputation'},TRAIT_CONFIG_UPDATED={'Recipes'},SPELLS_CHANGED={'Recipes'}
}
function P.Invalidate(event)
 if not event then guide.clear() end
 if event=='SKILL_LINES_CHANGED' or event=='TRADE_SKILL_LIST_UPDATE' or event=='NEW_RECIPE_LEARNED' or event=='TRADE_SKILL_DATA_SOURCE_CHANGED' then guide.resetLinks() end
 if event==nil then index={};roomTerm,misses=nil,nil
 elseif invalid[event] then
  for _,v in ipairs(invalid[event]) do index[v]=nil end
 elseif event~='BAG_UPDATE_DELAYED' and event~='QUEST_LOG_UPDATE' and event~='QUEST_TURNED_IN' and event~='goal' and event~='query' then return end
 revision=revision+1
end

-- Controller views over the existing plan. Nothing here owns a frame, timer or binding.

do
 local selectedItem
 local current,openService={},{}
 local shownNotice
 local function valid(n) return type(n)=='number' and n>0 and n%1==0 end
 local function mapName(id)
  local info=valid(id) and read(C_Map and C_Map.GetMapInfo,id)
  return info and info.name or nil
 end
 local function here() return read(C_Map and C_Map.GetBestMapForUnit,'player') end
 local function day(t) return type(t)=='number' and read(date,'%Y-%m-%d',t) or 'date unknown' end
 local function stamp(t) return type(t)=='number' and read(date,'%b %d %H:%M',t) or 'time unknown' end
 local function line(add,k,title,group,source,order,extra)
  local r=extra or {}
  r.key,r.name,r.category,r.source,r.order,r.inspect=k,title,group,source or title,order,true
  r.icon=r.icon or 134269
  add(r)
 end
 local function safe(name,f,...)
  local ok,value=pcall(f,...)
  if not ok then note(name,'failed',nil,nil,'optional source unavailable');return nil end
  return value
 end
 local function faction(id)
  local f=read(C_Reputation and C_Reputation.GetFactionDataByID,id)
  if not f and CPAPI.IsCamelotVersion and (common[id] or id==2740) then f={factionID=id} end
  if factionAllowed(id,f) then return f end
 end
 local bank=saved
 local function durability()
  local lost,total=0,0
  for i=1,19 do
   local v,m=read(GetInventoryItemDurability,i)
   if type(v)=='number' and type(m)=='number' and m>0 then lost=lost+m-v;total=total+m end
  end
  if total>0 then return lost,total end
 end
 guide.durability=durability
 local function outstanding(d,g)
  local needed={}
  for _,v in pairs(d.goals) do
   if not v.done and relates(g,v) and type(v.materials)=='table' then
    for id,n in pairs(v.materials) do if valid(id) and valid(n) then needed[id]=(needed[id] or 0)+n end end
   end
  end
  return needed
 end
 guide.needed=outstanding
 local function shortage(g)
  for id,n in pairs(g.materials or {}) do
   local have=own(id)
   if have and have<n then return true end
  end
 end
 local function routeTo(map)
  if not mapName(map) then return end
  local start=here()
  if not valid(start) then return end
  if start==map then return 'In this area' end
  local path=read(CPAPI.AdventureJourney,start,map)
  if type(path)=='table' and #path>0 then return #path..' verified connections' end
 end

 -- Keep only stable keys and a small view hint alongside the active goal.
 local views={Goals=true,Travel=true,Preparation=true,Dungeon=true,Quests=true,Equipment=true}
 local function saveView(d,view,map)
  local g=expedition(d)
  if not g and not map then d.resume=nil;return end
  d.resume={objective=g and g.key,view=views[view] and view or 'Preparation',map=valid(map) and map or nil}
 end
 function guide.destination(map)
  destination=map
  local d=data()
  if d then saveView(d,'Travel',map) end
 end
 function guide.focus(d)
  destination=nil
  saveView(d,'Preparation')
 end
 function P.RememberView(view,filter)
  local d=ConsolePortExpedition
  if not guide.opening and view=='Plan' and views[filter] and type(d)=='table' and type(d.goals)=='table' and (expedition(d) or destination) then
   local r=d.resume
   saveView(d,filter,destination or type(r)=='table' and r.objective==d.active and r.map)
  end
 end
 local function pending(d)
  local r=d.resume
  if r~=nil and type(r)~='table' then return end
  local g=expedition(d)
  if r and r.objective and (not g or r.objective~=g.key) then return end
  if g or r and valid(r.map) then return g,r or {} end
 end
 local function resume(d,g,r)
  if InCombatLockdown() or data()~=d or d.resume and d.resume~=r or expedition(d)~=g then
   note('adventureResume','cancelled',nil,nil,'selection changed');return
  end
  note('adventureResume','attempt',g and g.key,r.view)
  local view=views[r.view] and r.view or 'Preparation'
  destination=nil
  for k,other in pairs(d.goals) do
   if other~=g and not other.done and (not g or relates(g,other)) and reached(other) then
    other.done=time();other.reconciled=true
    note('adventureResume','observed',k,nil,'requirement already met')
   end
  end
  if g and reached(g) then
   -- Newly observed at login. Unknown when acquired. Never invent a past chapter.
   g.done=time();g.reconciled=true
   d.active,d.resume=nil,nil
   P.Invalidate('goal')
   note('adventureResume',d.goals[g.key].done and 'observed' or 'mismatch',g.key,nil,'met on return')
   A.Open('Plan','Goals','');return
  end
  local target=r.map or g and g.mapID
  local supported=target and routeTo(target)
  if supported then destination=target
  elseif view=='Travel' then view=g and 'Preparation' or 'Travel' end
  if g then
   local kind=read(IsInInstance)
   if view=='Dungeon' and (not kind or not samePlace(g)) then view='Preparation' end
   local report=guide.assess(d,g)
   if report.blocked or report.unavailable or report.unknown then view='Preparation' end
  elseif not supported then
   d.resume=nil
   note('adventureResume','unverified',target,nil,'no verified route')
   A.Open('Plan','Travel','');return
  end
  saveView(d,view,destination)
  note('adventureResume','requested',view,destination,supported or 'route not restored')
  guide.opening=view
  A.Open('Plan',view,'')
  if guide.opening then guide.opening=nil;note('adventureResume','unverified',view,nil,'no visible projection') end
 end
 function P.ResumeLabel()
  local d=data()
  if not d then return end
  local g,r=pending(d)
  if r then return 'Resume • '..(g and g.name or mapName(r.map) or 'Review destination'),function() safe('adventureResume',resume,d,g,r) end end
 end
 function guide.resumeRows(d,add)
  local g,r=pending(d)
  if not r then return end
  local title,run=P.ResumeLabel()
  line(add,'resume',title,'Resume adventure','Recheck progress, requirements and travel',1,{command=run})
  line(add,'dismiss','Dismiss previous plan','Resume adventure','Keep all goals and completed steps',2,{command=function()
   if data()==d and expedition(d)==g and (not d.resume or d.resume==r) then
    d.active,d.resume,destination=nil,nil,nil
    note('adventureResume','observed',nil,nil,'dismissed, goals retained')
   end
  end})
 end

 -- Live evidence is a current service window. A remembered location never grants access.
 local types={Merchant='Merchant',Banker='Bank',GuildBanker='Guild bank',Auctioneer='Auction House',
  Trainer='Trainer',MailInfo='Mailbox',TaxiNode='Flight master',StableMaster='Stable master',Binder='Innkeeper'}
 local function observe(d,kind)
  if not d or not kind or InCombatLockdown() then return end
  local name=read(UnitName,'npc')
  local id=here()
  local zone=read(GetRealZoneText) or mapName(id)
  local sub=read(GetSubZoneText)
  if sub and sub~='' and sub~=zone then zone=sub..(zone and ' / '..zone or '') end
  local side=read(UnitFactionGroup,'player')
  local guid=read(UnitGUID,'npc')
  local npc=type(guid)=='string' and tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))
  -- A bank, mailbox or portable service can be a verified UI without a unit.
  if not name and not guid and (kind=='Bank' or kind=='Guild bank' or kind=='Auction House' or kind=='Mailbox') then name=kind end
  if guid and not npc or not (type(name)=='string' and name~='' and zone and valid(id)) then
   note('settlement','unverified',kind,nil,'missing identity or area');return
  end
  local k=kind..'/'..id..'/'..(npc or name)..'/'..zone
  local row={name=name,kind=kind,mapID=id,area=zone,npc=npc,side=side}
  if kind=='Trainer' and read(IsTradeskillTrainer) then row.specialty='Profession' end
  current[kind]=row
  d.facilities=d.facilities or {}
  remember(d.facilities,k,row,128)
  row.key=k
  note('settlement','observed',kind,id,'service interface')
 end
 local function available(r)
  if not r or current[r.kind]~=r or not openService[r.kind] or r.mapID~=here() or InCombatLockdown() then return false end
  if (read(UnitName,'npc') or not r.npc and r.kind)~=r.name then return false end
  if r.npc then
   local guid=read(UnitGUID,'npc')
   if type(guid)~='string' or tonumber(guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-'))~=r.npc then return false end
  end
  if r.kind=='Merchant' or r.kind=='Repair' then
   return MerchantFrame and read(MerchantFrame.IsShown,MerchantFrame) and (r.kind~='Repair' or read(CanMerchantRepair)==true)
  end
  return true
 end
 local function need(d,r,g)
  if r.kind=='Repair' then
   local missing,total=durability()
   if missing and missing*4>=total then return 'Repair damaged equipment' end
  end
  if not g then return end
  if r.kind=='Merchant' and g.id and g.faction and g.standing and available(r) then
   local f=faction(g.faction)
   if f and f.reaction and f.reaction>=g.standing then
    for i=1,read(GetMerchantNumItems) or 0 do
     if read(GetMerchantItemID,i)==g.id then return 'Standing met • check '..g.name end
    end
   end
  end
  if r.kind=='Bank' or r.kind=='Merchant' then
   for id,n in pairs(g.materials or {}) do
    local have=own(id)
    if have and have<n then
     local name=read(C_Item.GetItemNameByID,id) or ('Item '..id)
     if r.kind=='Bank' and (bank(id) or 0)>0 then return 'Check stored '..name end
     local seller=d.suppliers and d.suppliers[id]
     if r.kind=='Merchant' and seller and seller.name==r.name and seller.mapID==r.mapID and (not available(r) or seller.index and read(GetMerchantItemID,seller.index)==id) then
      return 'Check stock • '..name
     end
    end
   end
  elseif r.kind=='Trainer' and r.specialty and available(r) and g.skillLine then
   local _,_,profession=skillOf(g.skillLine)
   for i=1,read(GetNumTrainerServices) or 0 do
    local name,state=read(GetTrainerServiceInfo,i)
    if state=='available' and profession and read(GetTrainerServiceSkillLine,i)==profession and
      (g.metric=='rank' or g.recipe and name==g.name) then return 'Review training • '..name end
   end
  elseif r.kind=='Flight master' then
   local to=destination or g.mapID
   local path=to and read(CPAPI.AdventureJourney,here(),to)
   if path and path[1] and path[1].flight and path[1].from==r.mapID then return 'Check the planned flight' end
  elseif r.kind=='Quartermaster' and g.id and g.faction==r.faction and r.item==g.id then
   local f=faction(r.faction)
   if f and f.reaction and r.standing and f.reaction>=r.standing then return 'Standing met • check the reward' end
  end
 end
 local function suggest(d,notify)
  if InCombatLockdown() or read(UnitCastingInfo,'player') or read(UnitChannelInfo,'player') or
   read(UnitInVehicle,'player') or read(UnitOnTaxi,'player') or read(CPAPI.MerchantSalePending) then return end
  for _,kind in ipairs({'Merchant','Bank','Trainer','Flight master','Repair'}) do
   local r=current[kind]
   if r and available(r) then
    local label=need(d,r,expedition(d))
    if label then
     local key=r.key..label
     if notify and (not shownNotice or shownNotice.key~=key or time()-shownNotice.time>=300) and A.ServiceNotice then
      shownNotice={key=key,time=time()}
      A.ServiceNotice(label..' • '..r.name)
      note('serviceNeed','requested',kind,r.mapID,'matched live interface')
     end
     return label,r
    end
   end
  end
 end
 function guide.event(event,arg)
  if event=='PLAYER_LEAVING_WORLD' or event=='ZONE_CHANGED_NEW_AREA' or event=='PLAYER_ENTERING_WORLD' then
   current,openService={},{};shownNotice=nil;return
  end
  local k
  if event=='MERCHANT_SHOW' or event=='MERCHANT_CLOSED' then k='Merchant'
  else
   local values=Enum and Enum.PlayerInteractionType
   for id,label in pairs(types) do if values and arg and arg==values[id] then k=label;break end end
  end
  if not k then return end
  if event=='PLAYER_INTERACTION_MANAGER_FRAME_HIDE' or event=='MERCHANT_CLOSED' then
   current[k],openService[k]=nil,nil
   if k=='Merchant' then current.Repair,openService.Repair=nil,nil end
   note('serviceNeed','cancelled',k,nil,'closed');return
  end
  local d=data()
  current[k]=nil
  if k=='Merchant' then current.Repair,openService.Repair=nil,nil end
  openService[k]=true
  observe(d,k)
  if k=='Merchant' and read(CanMerchantRepair) then openService.Repair=true;observe(d,'Repair') end
  if d then suggest(d,true) end
 end
 local function emitSites(d,emit)
  local side=read(UnitFactionGroup,'player')
  local seen={}
  local function offer(k,r)
   if type(r)~='table' or not r.name or not r.kind or not r.area or r.npc and not valid(r.npc)
     or r.side and r.side~=side or r.faction and not faction(r.faction) then return end
   if not seen[k] then seen[k]=true;emit(k,r) end
  end
  for k,r in pairs(d.facilities or {}) do offer(k,r) end
  for _,r in pairs(d.suppliers or {}) do
   if r.name and r.area then offer('Merchant/'..(r.mapID or 0)..'/'..r.name..'/'..r.area,
    {kind='Merchant',mapID=r.mapID,name=r.name,area=r.area,time=r.time}) end
  end
  for _,r in pairs(d.vendors) do
   local name,zone=(r.source or ''):match('^(.-) / (.+)$')
   if name then offer('reward/'..r.faction..'/'..r.id,{kind='Quartermaster',name=name,area=zone,time=r.time,mapID=r.mapID,
      item=r.id,faction=r.faction,standing=r.standing}) end
  end
  for id,t in pairs(reference and reference.standing or {}) do
   if faction(id) then offer('faction/'..id,{name=t[2],kind='Quartermaster',area=t[3],faction=id,reference=t}) end
  end
 end
 function guide.settlements(d,add,only)
  local g=expedition(d)
  local offered={}
  emitSites(d,function(k,r)
   local live=available(r)
   local label=need(d,r,g)
   if r.reference and g and g.faction==r.faction and g.id then
    local f=faction(r.faction)
    for rank,items in pairs(r.reference[4]) do
     if f and f.reaction and f.reaction>=rank and (','..items..','):find(','..g.id..',',1,true) then label='Standing met • check the reward' end
    end
   end
   if only and not label then return end
   local title=(r.specialty and r.specialty..' ' or '')..r.kind..(r.name~=r.kind and ' • '..r.name or '')..' • '..r.area
   if offered[title] then return end
   offered[title]=true
   local source=live and 'Service open' or r.reference and 'Catalogue • access unknown' or 'Seen '..day(r.time)..' • access unknown'
   if r.faction then source=source..' • '..(r.reference and r.reference[1] or 'standing '..(r.standing or '?')) end
   if label then source=label..' • '..source end
   local map=mapName(r.mapID) and r.mapID or nil
   local x={map=map,mapID=map,icon=r.kind=='Repair' and 132765 or 132763}
   if only then
    x.map=nil;x.jump='Settlements';x.query=r.name
    note('serviceNeed',live and 'observed' or 'unverified',r.kind,map,'review service')
   end
   line(add,'service:'..k,title,label and 'Useful services' or r.kind,source,label and 1 or 5,x)
  end)
 end

 -- A disposable, character-bound view over Chronicle. Detailed records stay in the book.
 local archive
 function P.Witnesses(d,row,kind)
  if not d or not row or not row[9] or (kind~='party' and kind~='raid') then return end
  local n=read(GetNumGroupMembers)
  if not valid(n) or n<2 then return end
  local raid=read(IsInRaid)
  local known=d.companions or {}
  local ids={}
  for i=1,math.min(raid and 40 or 4,raid and n or n-1) do
   local u=(raid and 'raid' or 'party')..i
   if read(UnitIsUnit,u,'player')==false and read(UnitIsPlayer,u)==true and read(UnitIsConnected,u)==true
     and read(UnitIsVisible,u)==true and (read(UnitInParty,u) or read(UnitInRaid,u)) then
    local name,realm=read(UnitFullName,u)
    if realm=='' then realm=read(GetNormalizedRealmName) end
    if type(name)=='string' and name~='' and type(realm)=='string' and realm~='' then
     local index
     for j,p in ipairs(known) do if p.n==name and p.realm==realm then index=j;break end end
     if not index and #known<64 then
      local role=read(UnitGroupRolesAssigned,u)
      index=#known+1
      known[index]={n=name,realm=realm,r=read(UnitRace,u),c=read(UnitClass,u),role=role~='NONE' and role or nil}
     end
     if index then ids[#ids+1]=index else d.companionLimit=true end
    end
   end
  end
  if #ids>0 then
   d.companions=known;row[9].members=ids
   row[9].activity=kind=='party' and 'Party encounter' or 'Raid encounter'
   archive=nil
   note('adventureHistory','observed',#ids,#known,'present at defeat')
  end
 end
 function P.HistoryChanged()
  archive=nil
 end
 local function past()
  local t=read(A.Chronicle and A.Chronicle.Data)
  if type(t)~='table' or type(t.days)~='table' then archive=nil;return end
  if archive and archive.owner==t then return archive end
  local h={owner=t,people={},n=0}
  local function person(p,why,when,where,idx)
   if type(p)~='table' or type(p.n)~='string' or p.n=='' then return end
   local realm=type(p.realm)=='string' and p.realm~='' and p.realm
   local id=p.n..'/'..(realm or when..'/'..idx)
   local a=h.people[id]
   if not a then
    if h.n>=512 then h.more=true;return end
    h.n=h.n+1
    a={name=p.n..(realm and '–'..realm or ' • realm unknown'),first=when,last=when,count=0,days={},why={}}
    h.people[id]=a
   end
   a.count=a.count+1
   if when<a.first then a.first=when end
   if when>=a.last then
    a.last=when;a.where=where;a.role=p.role or a.role;a.class=p.c or a.class;a.race=p.r or a.race
   end
   a.why[why]=(a.why[why] or 0)+1
  end
  local dates={}
  for day in pairs(t.days) do if type(day)=='string' then dates[#dates+1]=day end end
  table.sort(dates,function(x,y)return x>y end)
  archive=h
  local index=1
  local function slice()
   if archive~=h then return end
   local stop=RunNextFrame and math.min(#dates,index+31) or #dates
   for j=index,stop do
   local date=dates[j]
   local d=t.days[date]
   if type(d)=='table' then
    for i,r in ipairs(d.events or {}) do
     local extra=r[9]
     if type(extra)=='table' and extra.members then
      for _,j in ipairs(extra.members) do
       local p=d.companions and d.companions[j]
       person(p,extra.activity or 'Encounter',date,r[3],i..'/'..j)
      end
     end
    end
    for i,row in ipairs(d.danger or {}) do
     local b=row[8]
     if type(b)=='table' then
      if row[2]=='revivals' and b.out=='returned' then person(b.person,'Return to life',date,b.z,'r'..i)
      elseif row[2]=='aided' and b.ours then
       person(b.person,b.out=='alive' and 'Aided and survived' or 'Assistance given',date,b.z,'a'..i)
      elseif row[2]=='survived' and b.external then
       for j,v in ipairs(b.others or {}) do
        if not v.self then person(v,'Assistance received',date,b.z,'s'..i..'/'..j) end
       end
      end
     end
    end
   end
  end
   index=stop+1
   if index<=#dates then
    h.pending=true
    RunNextFrame(function()
     if archive~=h then return end
     local ok=pcall(slice)
     if not ok then
      archive=nil;note('adventureHistory','failed',index,#dates,'history read')
     elseif not h.pending and A.HistoryReady then A.HistoryReady() end
    end)
    return
   end
   h.pending=nil
   note('adventureHistory',h.more and 'partial' or 'observed',h.n,nil,'companion records indexed')
  end
  slice()
  return h
 end
 local function historyRows(h,k,add,build)
  if h.pending then
   line(add,'historyLoading','Reading recorded chapters…','Chronicle','Recent records first',0)
   return
  end
  local records=h[k]
  if not records then
   records={}
   build(function(r)records[#records+1]=r end)
   h[k]=records
  end
  for _,v in ipairs(records) do add(v) end
 end
 function guide.people(d,add)
  local h=past()
  if not h then return end
  historyRows(h,'companions',add,function(add)
  for k,r in pairs(h.people) do
   local notes={}
   for reason,n in pairs(r.why) do notes[#notes+1]=reason..' × '..n end
   table.sort(notes)
   local label=r.name..' • '..r.last
   local text=(r.race or '')..' '..(r.class or '')..' '..(r.role or '')..'\n'..table.concat(notes,' • ')
    ..'\n'..r.first..' → '..r.last..(r.where and ' • '..r.where or '')
   line(add,'person:'..k,label,r.last~=r.first and 'Recurring companions' or 'Shared activity',text,1,{day=r.last,firstDay=r.first,icon=132328})
  end
  if h.more then line(add,'peopleLimit','Earlier entries remain in Chronicle','Recent companions','Up to 512 identities',9) end
  end)
 end
 -- Compute current constraints, without changing goals, spending money or equipping gear.
 function guide.assess(d,g,add,needed)
  local state={short={}}
  local n=0
  local function issue(class,label,filter,query,detail)
   state[class]=true;n=n+1
   if add then
    local category=class=='blocked' and 'Mandatory requirement missing' or class=='unknown' and 'Requirement unknown'
     or class=='unavailable' and 'Activity currently unavailable' or 'Optional improvement'
    line(add,'need:'..n,label,category,detail or category,class=='optional' and 4 or 2,{jump=filter,query=query})
   end
  end
  local function minimum(actual,required,name,tab)
   if required and required>0 then
    if type(actual)~='number' then issue('unknown',name..' • '..required,tab)
    elseif actual<required then issue('blocked',name..' • '..actual..' / '..required,tab) end
   end
  end
  local level=read(UnitLevel,'player')
  local route,req,step=gate(g)
  if req then issue('blocked',route.kind..' • '..(step and step[1] or req),'Quests',step and step[1],route.hint)
  elseif route then
   local has=own(route.item)
   local steps=route[read(UnitFactionGroup,'player') or ''] or route.Both
   if not has or has<1 then
    local ok=steps and #steps>0
    for _,id in ipairs(steps or {}) do if read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted,id)~=true then ok=false end end
    if not ok or route.item then issue('unknown',route.name..' • verify access','Quests',nil,route.hint) end
   end
  elseif g.instance or g.instanceID then
   issue('unknown','Entry requirements • '..(g.instance or 'Instance'),'Dungeon')
  end
  if cleared(g) then issue('unavailable','All bosses recorded defeated for this lockout','Dungeon',nil,'Review saved difficulty and loot eligibility') end
  if g.low and level and level<g.low then issue('optional','Suggested level '..g.low,'Equipment') end
  if g.quest then
   local reason=read(CPAPI.AdventureQuestRestriction,g.quest)
   if reason then issue('unavailable',reason,'Quests') end
   local log=C_QuestLog or {}
   local active=read(log.GetLogIndexForQuestID,g.quest)
   local title,all,any=read(CPAPI.AdventureQuestInfo,g.quest)
   local function done(id)return read(log.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted,id) end
   if not active and not title and not all and not any then issue('unknown','Quest prerequisites unavailable','Quests') end
   for _,id in pairs(type(all)=='table' and all or {}) do
    local flag=done(id)
    if flag~=true then issue(flag==false and 'blocked' or 'unknown',read(log.GetTitleForQuestID,id) or 'Quest '..id,'Quests') end
   end
   if type(any)=='table' and next(any) then
    local met,uncertain=false,false
    for _,id in pairs(any) do local ok=done(id);met=met or ok==true;uncertain=uncertain or ok==nil end
    if not met then issue(uncertain and 'unknown' or 'blocked','Complete one alternative prerequisite','Quests') end
   end
   if active then
    local link=read(GetQuestLogSpecialItemInfo,active)
    local id=type(link)=='string' and tonumber(link:match('item:(%d+)'))
    if id then minimum(own(id),1,'Quest item '..id,'Quests') end
    local objectives=read(log.GetQuestObjectives,g.quest)
    if not objectives then issue('unknown','Current quest objectives unavailable','Quests') end
    for _,o in ipairs(objectives or {}) do
     if o.finished==false and o.type=='item' and o.text then issue('blocked',o.text,'Quests') end
    end
   end
  end
  if g.metric or g.recipe then
   local skill,cap=skillOf(g.skillLine)
   minimum(g.metric=='rank' and cap or skill,g.threshold or g.rank,g.metric=='rank' and 'Skill capacity' or 'Profession skill','Recipes')
   if g.recipe then
    local info=read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo,g.recipe)
    if not info or info.learned==nil then issue('unknown','Open profession to verify recipe','Recipes',tostring(g.recipe)) end
    for _,x in ipairs(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements,g.recipe) or {}) do
     if x.met==false then issue('blocked',x.name or 'Recipe requirement','Recipes',tostring(g.recipe)) end
    end
    if g.pattern and g.patternFaction and (own(g.pattern) or 0)==0 then
     local f=faction(g.patternFaction)
     minimum(f and f.reaction or nil,g.patternStanding,'Pattern standing','Reputation')
    end
   end
  end
  if g.faction then
   local f=faction(g.faction)
   minimum(f and f.reaction or nil,g.standing,'Required standing','Reputation')
  end
  if g.major then
   local f=read(C_MajorFactions and C_MajorFactions.GetMajorFactionData,g.major)
   if f and f.isUnlocked==false then issue('unavailable','Faction not unlocked','Reputation') end
   minimum(f and f.renownLevel,g.renown,'Renown','Reputation')
  end
  if g.id and not g.recipe then
   local name,_,_,_,min=read(C_Item.GetItemInfo,g.link or g.id)
   if not name then issue('unknown','Item requirements unavailable','Search',tostring(g.id)) end
   if min and level and min>level then issue('optional','Level '..min..' to use this item','Equipment') end
  end
  for id,n in pairs(needed or outstanding(d,g)) do
   local have=own(id)
   if not have or have<n then
    local class=have and 'blocked' or 'unknown'
    state.short[id]=class;state[class]=true;n=n+1
   end
  end
  for _,choice in ipairs(g.alternatives or {}) do
   local sum,unknown=0,false
   for _,id in ipairs(choice) do local value=own(id);if value then sum=sum+value else unknown=true end end
   if not choice.count or sum<choice.count then issue((unknown or not choice.count) and 'unknown' or 'blocked','Choose alternative reagents','Recipes') end
  end
  local lost=durability()
  if lost and lost>0 then issue('optional','Repair equipment','Settlements','Repair') end
  state.label=state.unavailable and 'Activity currently unavailable' or state.blocked and 'Mandatory requirement missing'
   or state.unknown and 'Requirement unknown' or state.optional and 'Optional improvement available' or 'Ready'
  if add then line(add,'readiness',state.label..' • '..g.name,'Adventure readiness','For recorded requirements only • review optional supplies below',0) end
  note('adventureReady','observed',g.key,state.label,n)
  return state
 end

 -- Detailed inspection is explicit. Item IDs scope counts, links scope actual variants.
 function guide.inspect(e)
  local link=e.link
  local id=e.id or type(link)=='string' and tonumber(link:match('item:(%d+)'))
  if not valid(id) or link and (type(link)~='string' or tonumber(link:match('item:(%d+)'))~=id) then return end
  selectedItem={id=id,link=link,source=e.source,count=e.count,name=e.name,quest=e.quest,recipe=e.recipe,
   standing=e.standing,faction=e.faction,instance=e.instance,instanceID=e.instanceID,boss=e.boss,mapID=e.mapID,
   category=e.category,materials=e.materials,bag=e.originBag,slot=e.originSlot}
  return true
 end
 function CPAPI.AdventureItem(id,link,count,bag,slot)
  if not A.Open or InCombatLockdown() or not guide.inspect({id=id,link=link,count=count,originBag=bag,originSlot=slot}) then return end
  A.Open('Plan','Item','',1,1)
  return true
 end
 local function money(n)
  return read(GetMoneyString,n) or read(env.FormatMarketMoney,env,n) or n..' copper'
 end
 local function price(id,link)
  if not CPAPI.ExcludeMarketPrice or read(CPAPI.ExcludeMarketPrice,id,link)~=false then return end
  local unit,t,estimate,paid=read(CPAPI.CleanupMarketPrice,id,link)
  if not paid and type(unit)=='number' and unit>0 then return unit,t,estimate end
 end
-- Transient projections only. A new snapshot object invalidates its index.
 local stores=setmetatable({},{__mode='k'})
 local function amount(n) return n==0 or valid(n) end
 local function storage(b)
  if type(b)~='table' or type(b.rows)~='table' or not valid(b.time) then return end
  local index=stores[b]
  if index and index.at==b.time and index.size==#b.rows then return index end
  index={at=b.time,size=#b.rows,total={},variants={},slots={},bags={}}
  for _,v in pairs(b.rows) do
   if type(v)~='table' or type(v.link)~='string' or not valid(v.count) then return end
   local id=tonumber(v.link:match('item:(%d+)'))
   if not valid(id) then return end
   if v.bag and v.slot then
    local pos=v.bag..'/'..v.slot
    if index.slots[pos] then return end
    index.slots[pos]=true;index.bags[v.bag]=true
   end
   index.total[id]=(index.total[id] or 0)+v.count
   local variant=read(env.AuctionIdentity,id,v.link)
   if variant then index.variants[variant]=(index.variants[variant] or 0)+v.count end
  end
  index.slots=nil;stores[b]=index
  return index
 end
 local function stock()
  local s={banks={},counts={},missing={}}
  local seen={}
  for _,k in ipairs({'Personal','Reagents','Warband'}) do
   if k=='Personal' or CPAPI.IsRetailVersion and (k=='Warband' and C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType and Enum.BankType.Account or k=='Reagents' and REAGENTBANK_CONTAINER and IsReagentBankUnlocked) then
    local b,live=read(A.BankData,k)
    local idx=storage(b)
    if idx and not seen[idx] then
     for _,other in ipairs(s.banks) do
      for bag in pairs(idx.bags) do if other.index.bags[bag] then idx=nil;break end end
      if not idx then break end
     end
    end
    if idx and not seen[idx] then
     seen[idx]=true
     s.banks[#s.banks+1]={index=idx,kind=k,live=live}
    else s.missing[#s.missing+1]=k end
   end
  end
  return s
 end
 local function owned(s,id)
  if s.counts[id] then return s.counts[id] end
  local n=own(id)
  if not amount(n) then n=nil end
  local t={carried=n,total=n}
  for _,b in ipairs(s.banks) do t.total=(t.total or 0)+(b.index.total[id] or 0) end
  s.counts[id]=t
  return t
 end
 local function describeStock(s,e,info,worn)
  local t=owned(s,e.id)
  local variant=read(env.AuctionIdentity,e.id,e.link)
  local bags=t.carried and t.carried>=worn and t.carried-worn
  info('Ownership','Bags now • '..(bags or 'unknown')..(worn>0 and '   Equipped '..worn or '')..'   • by item ID')
  for _,b in ipairs(s.banks) do
   local n=b.index.total[e.id] or 0
   local exact=variant and variant~=e.id and (b.index.variants[variant] or 0)
   info('Ownership',b.kind..' snapshot × '..n..' • '..stamp(b.index.at),n>0 and {bankKind=b.kind,query=tostring(e.id)} or nil,
    (b.live and 'Recorded this visit' or 'Last recorded, verify contents')..(exact and ' • this variant × '..exact or ''))
  end
  if #s.missing>0 then info('Ownership',table.concat(s.missing,', ')..' • unknown') end
  info('Ownership','Known by ID • '..(t.total or 'unknown')..'   • partial, includes cached storage',nil,'Current character and supported shared storage only. Other characters are not counted.')
  note('itemOwnership',t.total and 'projected' or 'unverified',e.id,t.total,'known by ID / '..#s.banks..' stores')
 end
 local function market(e,info,carried)
  local api=CPAPI.AuctionArchive
  if not api or not api.Inspect or e.bound or e.moved then return end
  local a=read(api.Inspect,e.id,e.link,e.bound)
  if not a then return end
  local function action(graph)
   return {inspectMarket=function()
    if selectedItem~=e or InCombatLockdown() then return end
    if e.bag then
     local r=read(C_Container.GetContainerItemInfo,e.bag,e.slot)
     if not r or r.itemID~=e.id or r.hyperlink~=e.link or r.isBound then
      note('itemMarket','cancelled',e.id,nil,'original slot changed');return
     end
    end
    if not read(api.OpenItem,e.id,e.link,e.bound,graph) then note('itemMarket','unavailable',e.id,nil,'no compatible destination') end
   end,icon=graph and 134331 or 133784}
  end
  local label='Auction House'
  local at=a.asOf or stamp(a.snapshot)
  if a.unit or a.observed then
   info(label,'Browse saved item • '..(a.unit and 'unit ' or 'browse min. ')..money(a.unit or a.observed),action(false),'Listed prices only • current availability unknown')
   if a.buyout or a.quantity then info(label,(a.buyout and 'Lowest lot '..money(a.buyout) or 'Lot unknown')..'   •   Listed '..(a.quantity or '?')) end
   if a.unit and a.identity==e.id and valid(carried) then info(label,'Carried estimate by ID • '..money(carried*a.unit),nil,'Excludes bank snapshots • variants may differ') end
		if e.count and valid(e.count) and e.count>1 and a.unit then info(label,'Selected stack × '..e.count..' • '..money(a.unit*e.count)) end
  else info(label,a.reason or 'No reliable saved quote') end
  if a.snapshot or a.observed then
   info(label,a.coverage..' • '..a.scope,nil,at)
   info(label,'Recorded '..at)
  end
  local t=a.stats
  if t.latest or a.unit then
   info('Price History','Open 7-day graph • '..t.count..' scans   '..a.trend,action(true),'Listed buyouts only • not recorded sales')
   if t.latest and (not a.unit or t.latest.t~=a.time) then info('Price History','Last '..money(t.latest.low)..' • '..stamp(t.latest.t)) end
   if t.avg then
    info('Price History','Prior mean '..money(math.floor(t.avg+.5))..'   '..a.difference)
    info('Price History','Low '..money(t.low)..'   •   High '..money(t.high))
    info('Price History','Previous scan '..a.change)
   else info('Price History','More successful scans needed') end
  end
  note('itemMarket',a.unit and 'projected' or 'unverified',e.id,t.count,a.coverage)
  return a
 end
 -- Per-profession reverse pointers. Cold native schematic work runs in
 -- bounded slices only while the user is looking at the recipe section.
 local lookup={}
 function guide.resetLinks() lookup={} end
 function P.Inspected() return selectedItem end
 function P.RestoreInspection(e) selectedItem=e end
 local function indexLine(line,src,book)
  local t=lookup[line]
  if t and t.src==src and t.book==book then return t end
  t={src=src,book=book,items={}}
  lookup[line]=t
  local function bind(id,r)
   if not valid(id) then return end
   local map=t.items[id] or {};t.items[id]=map;map[r]=true
  end
  local function add(r,raw,base)
   if type(raw)~='table' or not valid(r) then return end
   bind(raw.id or base and base.id,r)
   bind(raw.pattern or base and base.pattern,r)
   local x=raw
   if not raw.materials and not (base and base.materials) then
    x={recipe=r};materials(x)
   end
   for id in pairs(x.materials or base and base.materials or {}) do bind(id,r) end
   for _,group in ipairs(x.alternatives or {}) do for _,id in ipairs(group) do bind(id,r) end end
  end
  t.job=coroutine.create(function()
   local n,begin=0,debugprofilestop and debugprofilestop()
   local function visit(r,raw,base)
    add(r,raw,base);n=n+1
    if n>=48 or begin and n%4==0 and debugprofilestop()-begin>=1 then
     coroutine.yield();n=0;begin=debugprofilestop and debugprofilestop()
    end
   end
   for r,raw in pairs(src) do visit(r,raw,book[r]) end
   for r,raw in pairs(book) do if not src[r] then visit(r,raw) end end
  end)
  return t
 end
 local empty={}
 local function links(d,e)
  local subset,pending={},false
  local levels=learned()
  for line in pairs(levels) do
   local t=indexLine(line,d.recipes[line] or empty,recipeRecords(line))
   if t.job then
    local ok=coroutine.resume(t.job)
    if not ok then t.failed=true;note('itemRecipes','failed',line,nil,'schematic read') end
    if coroutine.status(t.job)=='dead' then t.job=nil else pending=true end
   end
   if t.failed then return nil,'Recipe information incomplete' end
   subset[line]=t.items[e.id] or empty
  end
  if pending then
   if not e.pending and RunNextFrame and A.Changed then
    e.pending=true
    local function step()
     if selectedItem~=e or not e.recipesOpen or InCombatLockdown() or A.Inspecting and not A.Inspecting() then e.pending=nil;return end
     local waiting=false
     for line in pairs(levels) do
      local t=lookup[line]
      if t and t.job then
       local ok=coroutine.resume(t.job)
       if not ok then t.failed=true;note('itemRecipes','failed',line,nil,'schematic read') end
       if coroutine.status(t.job)=='dead' then t.job=nil else waiting=true end
       break
      end
     end
     if not waiting then for line in pairs(levels) do if lookup[line] and lookup[line].job then waiting=true end end end
     if waiting then RunNextFrame(step) else e.pending=nil;A.Changed('Plan') end
    end
    RunNextFrame(step)
   end
   return nil,'Reading profession records…'
  end
  return subset
 end

 local function objectives(d,e,s,info)
  for _,g in pairs(d.goals) do
   if type(g)=='table' and not g.done then
    local q=type(g.materials)=='table' and g.materials[e.id]
    local need=valid(q) and q or g.pattern==e.id and 1
    local why=need and 'Required' or g.id==e.id and (g.recipe and 'Recipe output' or 'Tracked item')
    if not why and type(g.alternatives)=='table' then
     for _,group in ipairs(g.alternatives) do
      for _,item in ipairs(group) do if item==e.id then why='Alternative × '..(group.count or '?') end end
     end
    end
    if why then
     local n=owned(s,e.id).total
     local label=(d.active==g.key and 'Active • ' or '')..why
     if need then label=label..' × '..need..' • known '..(n or '?')..' • gap '..(n and math.max(0,need-n) or '?') end
     if g.standing then label=label..' • '..(_G['FACTION_STANDING_LABEL'..g.standing] or 'standing '..g.standing) end
     info('Tracked objectives',label..' • '..(g.name or 'Goal'),{jump='Goals',query=g.name},'Based on known quantities, including cached stores')
    end
   end
  end
 end
 local function estimate(v,info,s,output,schematic,uncertain)
  local total,credit,missing,stale=0,0,{},false
  local previous=0
  local known=true
  local authority
  local api=CPAPI.AuctionArchive
  for id,q in pairs(v.materials or {}) do
   local have=owned(s,id).total
   local name=read(C_Item.GetItemNameByID,id) or 'Item '..id
   info('Materials',name..' × '..(valid(q) and q or '?')..' • known '..(have or '?'),{inspectID=id,icon=read(C_Item.GetItemIconByID,id)},'Inspect ingredient • known counts include saved storage')
   local a=api and read(api.Inspect,id)
   if not a or not valid(a.unit) or not valid(q) or authority and authority~=a.scope then missing[#missing+1]=name
   else
    authority=a.scope;stale=stale or a.stale
    total=total+q*a.unit
    previous=previous and a.stats and a.stats.avg and previous+q*a.stats.avg or nil
    if have then credit=credit+math.min(q,have)*a.unit else known=false end
   end
  end
  for _,group in ipairs(v.alternatives or {}) do
   for _,id in ipairs(group) do info('Choose ingredients',(read(C_Item.GetItemNameByID,id) or 'Item '..id)..' • option for '..group.count,{inspectID=id}) end
  end
  if not next(v.materials or {}) and not v.alternatives and not uncertain then return end
  if uncertain or next(v.alternatives or {}) or #missing>0 then
   local why=uncertain and 'unresolved reagent slots' or v.alternatives and 'ingredient choice required' or 'missing or incompatible prices'
   info('Crafting estimate','Incomplete • '..why..(#missing>0 and ' • '..missing[1] or ''),nil,why..' '..table.concat(missing,', '))
   note('itemRecipes','unverified',v.recipe,#missing,why)
   return
  end
  local label='Crafting estimate'
  info(label,'Listed materials • '..money(total)..(stale and ' • older than 24h' or ''),nil,authority..' • required materials only, optional extras excluded')
  if previous then info(label,'7-day reference inputs • '..money(math.floor(previous+.5))) end
  if known then
   info(label,'Owned value '..money(credit)..' • gap '..money(total-credit),nil,'Known inventory and cached banks. Gap uses listed unit prices.')
  else info(label,'Owned value and gap unknown') end
  local n=schematic and schematic.quantityMin
  if valid(n) and n==schematic.quantityMax then
   info(label,'Output × '..n..' • cost each '..money(math.floor(total/n+.5)))
   local recipe=read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo,v.recipe)
   if output and output.unit and output.scope==authority and not schematic.isRecraft
    and not (recipe and (recipe.supportsQualities or recipe.qualityItemIDs and #recipe.qualityItemIDs>1))
    and not (schematic.outputItemID and schematic.outputItemID~=v.id) then
    local diff=output.unit*n-total
    info(label,'Gross difference '..(diff<0 and '−' or '+')..money(math.abs(diff))..(output.stale and ' • stale' or ''),nil,'Listed output less materials. No fees or sale assumed.')
   end
  else info(label,'Variable or unknown output • no per-item estimate') end
  note('itemRecipes','projected',v.recipe,total,'listed input value')
 end
 local function relatedCrafts(d,e,s,info,output)
  local lines,names=learned()
  local possible=false
  for k in pairs(lines) do if next(d.recipes[k] or {}) or reference and reference.recipes[k] then possible=true end end
  if not possible and not (CPAPI.IsRetailVersion and not primed and next(lines) and C_TradeSkillUI) then return end
  local function toggle()
   if selectedItem~=e or InCombatLockdown() then return end
   e.recipesOpen=not e.recipesOpen
   if e.recipesOpen and not possible then P.PrimeRecipes() end
  end
  if not e.recipesOpen then info('Crafting','Check recipe links',{command=toggle,icon=134939});return end
  local subset,why=links(d,e)
  if not subset then info('Crafting',why,{command=toggle});return end
  local list={}
  professionRows(d,function(v)
   if v.recipe then list[#list+1]=v end
  end,subset)
  if #list==0 then note('itemRecipes','unverified',e.id,0,'no matching records in available catalogue');return end
  table.sort(list,function(a,b)return a.recipe<b.recipe end)
  local outputFound
		info('Crafting','Hide recipe links • '..#list,{command=toggle})
  for _,v in ipairs(list) do
   local making=v.id==e.id
			if making then outputFound=true end
   local label=making and 'Crafting' or v.pattern==e.id and 'Teaches' or 'Used in'
   local schema,incomplete=materials(v)
   local req=v.materials and v.materials[e.id]
   local ownAll,unknown=true,false
   for id,amount in pairs(v.materials or {}) do
    local have=owned(s,id).total
    if not have or not valid(amount) then unknown=true elseif have<amount then ownAll=false end
   end
   local choice
   for _,g in ipairs(v.alternatives or {}) do for _,id in ipairs(g) do if id==e.id then choice=g.count end end end
   local known=v.learned==true and 'Learned' or v.learned==false and 'Unlearned' or 'Learn status unknown'
   local readiness=v.unmet or v.disabled and 'Unavailable' or v.rank and v.skill and v.rank>v.skill and 'Skill too low' or v.future and 'Requirement unmet'
   local stockText=(unknown or incomplete or not next(v.materials or {}) or v.alternatives) and 'Materials unverified' or ownAll and 'Materials covered' or 'Materials short'
   local summary=known..(v.rank and ' • skill '..(v.skill or '?')..'/'..v.rank or '')..' • '..(readiness or stockText)
   local title=(v.name or 'Recipe '..v.recipe)..(req and ' × '..req or choice and ' • option × '..choice or '')
   local prof=names[v.parentLine] or v.category or 'Recipe'
   if making or req or choice or v.pattern==e.id then
    info(label,title,{jump='Recipes',query=tostring(v.recipe),icon=v.icon,recipeTarget=v.recipe},prof..' • '..summary..' • '..stockText..' • '..(v.source or 'Source unknown'))
    if making then
     info(label,prof..' • '..summary,nil,v.source or 'Source unknown')
     if v.source and v.source~=prof then info(label,v.source) end
     estimate(v,info,s,output,schema,incomplete)
    end
   end
  end
  note('itemRecipes','projected',e.id,#list,'learned professions only')
		return outputFound
 end


 function guide.detail(d,add)
  local e=selectedItem
  if not e then return end
  local id=e.id
  local name,link,quality,ilvl,minimum,kind,sub,_,slot,icon,sell=read(C_Item.GetItemInfo,e.link or id)
  local held=e.link or link
  local gid='item:'..id
  local i=0
  local function info(group,text,extra,detail)
   i=i+1
   line(add,'fact:'..i,text,group,detail or text,i+2,extra)
  end
  local title=name or e.name or 'Item '..id
  add({id=id,link=held,name=title,key='detail:'..id,icon=icon,category='Item Intelligence',order=0,
   source='Item '..id..' • native tooltip and related actions',inspect=true})
  if not name then
   if not e.requested then e.requested=true;read(C_Item.RequestLoadItemDataByID,id) end
   note('itemIntelligence','unverified',id,nil,'awaiting metadata')
   info('Item Intelligence','Item data unavailable')
  else
   local q=quality and _G['ITEM_QUALITY'..quality..'_DESC']
   info('Item Intelligence',table.concat({sub or kind or title,slot and _G[slot] or '',q or '',ilvl and 'Level '..ilvl or ''},'  '))
   if minimum and minimum>1 then info('Item Intelligence','Requires level '..minimum) end
  end
  if e.bag and e.slot then
   local r=read(C_Container and C_Container.GetContainerItemInfo,e.bag,e.slot)
   if not r or r.itemID~=id or e.link and r.hyperlink~=e.link then
    e.moved=true;info('Ownership','Original stack no longer verified');note('itemIntelligence','unverified',id,nil,'original slot changed')
   else e.count=r.stackCount;e.bound=r.isBound;e.moved=nil end
  end
  local inventory=stock()
  local n=owned(inventory,id).carried
  local worn=0
  for s=1,19 do
   local l=read(GetInventoryItemLink,'player',s)
   if type(l)=='string' and tonumber(l:match('item:(%d+)'))==id then worn=worn+1 end
  end
  describeStock(inventory,e,info,worn)
  if slot and slot~='' then
   info('Equipment','Compare equipment',{command=function()desired={id=id,link=held,name=title,slot=slot};A.Open('Plan','Equipment','')end})
  end
  local sets=membership(id)
  if #sets>0 then info('Ownership','Equipment set IDs match • '..table.concat(sets,', '),{jump='Equipment'}) end
  local output=name and market(e,info,n)
  objectives(d,e,inventory,info)
  local tracked=d.goals[gid]
  local track=tracked and (tracked.done and 'View completed goal' or 'View tracked goal') or 'Create item goal'
  info('Character Goals',track,{command=function()
   if selectedItem~=e or data()~=d then return end
   if e.bag then
    local actual=read(C_Container and C_Container.GetContainerItemInfo,e.bag,e.slot)
    if not actual or actual.itemID~=id or e.link and actual.hyperlink~=e.link then note('itemIntelligence','cancelled',id,nil,'slot changed');return end
   end
   if not d.goals[gid] then
    P.Toggle({id=id,name=title,link=held,source=e.source,instance=e.instance,instanceID=e.instanceID,boss=e.boss,mapID=e.mapID,
     faction=e.faction,standing=e.standing,category=e.category})
   end
   local g=d.goals[gid]
   if g then A.Open('Plan',g.done and 'Completed' or 'Goals',g.name) end
  end})
  if CPAPI.AdventureReserve(id) then info('Character Goals','Reserved for a goal',{jump='Preparation'}) end
  if sell and sell>0 then info('Value','Vendor per item • '..money(sell)) end
  local unit,at,estimate
  if not CPAPI.AuctionArchive and name and not e.bound and not e.moved then unit,at,estimate=price(id,held) end
  if unit then
   info('Cached value',(estimate and 'Approximate unit • ' or 'Unit • ')..money(unit)..' • '..stamp(at))
   if valid(e.count) and e.count>1 and not e.bag then info('Cached value','Selected stack × '..e.count..' • '..money(unit*e.count)) end
   if e.bag and e.count and e.count>1 then
    local b=read(C_Container and C_Container.GetContainerItemInfo,e.bag,e.slot)
    if b and b.itemID==id and b.hyperlink==e.link then info('Cached value','Selected stack × '..e.count..' • '..money(unit*e.count)) end
   end
   if n and n>0 then info('Cached value','Carried estimate by ID • '..money(n*unit),nil,'Excludes bank snapshots • variants may differ') end
  end
  local found={}
  local function source(text,x,detail)
   if text and text~='' and not found[text] then found[text]=true;info('Acquisition',text,x,detail) end
  end
  if e.quest then
   local what=read(C_QuestLog and C_QuestLog.GetTitleForQuestID,e.quest)
   source(what or 'Quest '..e.quest,{jump='Quests',query=what},'Quest '..e.quest)
  end
  if e.source and (e.instance or e.faction or e.quest) then source(e.source,nil,'Selected record') end
  factsFor(id,function(zone,owner,where,fid,rank)
   if fid and not faction(fid) then return end
   source(zone..' • '..owner..(rank and ' • '..(_G['FACTION_STANDING_LABEL'..rank] or rank) or ''),
    {jump=fid and 'Reputation' or 'Armory',query=tostring(id)},'Catalogue • '..where)
  end)
  local function lootSource(r)
   if r.id==id then source(r.source,{jump='Armory',query=tostring(id)},r.time and 'Observed • '..stamp(r.time) or 'Encounter Journal') end
  end
  for _,r in pairs(d.loot) do lootSource(r) end
  for _,set in pairs(visits) do for _,r in pairs(set) do lootSource(r) end end
  for _,r in pairs(d.vendors) do
   if r.id==id and faction(r.faction) then source(r.source..' • standing '..r.standing,{jump='Reputation',query=tostring(id)},'Vendor • '..stamp(r.time)) end
  end
  local s=d.suppliers and d.suppliers[id]
  if s then source(s.name..' • '..(s.area or 'Area unknown'),{jump='Settlements',query=s.name},'Seen • '..stamp(s.time)) end
  local crafted=relatedCrafts(d,e,inventory,info,output)
  if not crafted and not next(found) then info('Acquisition','No known acquisition source') end
  note('itemIntelligence',name and 'projected' or 'unverified',id,i,'details by item ID')
 end

 -- Focus-time suggestions only for actions already owned by the active ring.
 local function safeContext()
  return not InCombatLockdown() and not read(UnitInVehicle,'player') and not read(HasOverrideActionBar)
   and not read(HasVehicleActionBar) and not read(UnitIsDeadOrGhost,'player')
 end
 function CPAPI.AdventureContext(kind,value,set)
  if not safeContext() then return end
  local d=ConsolePortExpedition
  local g=type(d)=='table' and type(d.goals)=='table' and expedition(d)
  if kind=='item' then
   local id=tonumber(value) or type(value)=='string' and tonumber(value:match('item:(%d+)'))
   if not id then return end
   if (own(id) or 0)>0 and read(C_Item.IsUsableItem,id) and C_QuestLog and GetQuestLogSpecialItemInfo then
    for i=1,read(C_QuestLog.GetNumQuestLogEntries) or 0 do
     local info=read(C_QuestLog.GetInfo,i)
     if info and info.questID and not info.isHeader and read(C_QuestLog.IsComplete,info.questID)~=true then
      local link=read(GetQuestLogSpecialItemInfo,i)
      if type(link)=='string' and tonumber(link:match('item:(%d+)'))==id then return 'Active quest item • '..(info.title or info.questID) end
     end
    end
   end
   return CPAPI.AdventureHint(id)
  end
  if not g or type(set)~='table' or not next(set) then return end
  if kind=='Professions' and g.skillLine then
   local skill,_,name=skillOf(g.skillLine)
   if not skill or not name then return end
   for _,v in ipairs(set) do
    local spell=v.spell
    if spell and read(IsPlayerSpell,spell) and (v.professionName==name or read(C_Spell and C_Spell.GetSpellName,spell)==name) then
     return name..' • '..g.name
    end
   end
  elseif kind=='Travel' and not read(UnitOnTaxi,'player') then
   local to=destination or g.mapID
   local path=to and read(CPAPI.AdventureJourney,here(),to)
   local spell=path and path[1] and path[1].spell
   if spell and read(IsPlayerSpell,spell) and read(C_Spell and C_Spell.IsSpellUsable,spell) then
    for _,v in ipairs(set) do if v.spell==spell then return 'Planned route • '..(read(C_Spell.GetSpellName,spell) or spell) end end
   end
  elseif kind=='~Equipment' and g.id and (slotOf(g.link or g.id) or '')~='' then
   return 'Review equipment for '..g.name
  end
 end
 function P.ContextRow()
  if not safeContext() then return end
  local d=data()
  if not d then return end
  local label,r=suggest(d)
  if label then return label..' • '..r.name,function()
   if available(r) and need(d,r,expedition(d))==label then A.Open('Plan','Settlements',r.name)
   else note('serviceNeed','cancelled',r.kind,nil,'stale service') end
  end end
  local g=expedition(d)
  if g and samePlace(g) then return 'Dungeon Companion • '..g.name,function()A.Open('Plan','Dungeon','')end end
  if g and shortage(g) then return 'Review missing materials • '..g.name,function() A.Open('Plan','Preparation','') end end
 end
 function guide.context()
  return safe('serviceNeed',P.ContextRow)
 end
 P.ContextRowSafe=guide.context
 guide.views={Settlements=guide.settlements,Companions=guide.people,Item=guide.detail}
 function guide.show(tab,d,add,search)
  local ok=pcall(guide.views[tab],d,function(r)add(r,search and tab or nil)end)
  if not ok then note('adventurePlan','failed',tab,nil,'guide projection') end
 end
 function P.Visible(view,filter,count)
  if view~='Plan' then return end
  if guide.opening==filter and count>0 then
   guide.opening=nil;note('adventureResume','observed',filter,count,'return view populated')
  end
  local k=filter=='Item' and 'itemIntelligence' or filter=='Companions' and 'adventureHistory' or filter=='Preparation' and 'adventureReady' or filter=='Settlements' and 'settlement'
  if k then note(k,count>0 and 'observed' or 'unverified',filter,count,'visible projection only') end
 end
 function guide.clear()
  archive=nil;selectedItem=nil
 end
end

local function indexed(tab,emit,query,provider)
 local cached=index[tab]
 local needle=query:lower()
 local function output(r)
  if r[1]:find(needle,1,true) then emit(r[2],tab) end
 end
 if cached then for _,r in ipairs(cached) do output(r) end;return end
 local batch,token,bytes={},revision,0
 provider(tab,'Index',function(v)
  local link=v.link or v.id
  local name,kind,sub,slot
  if link then
   local n,_,_,_,_,ty,sy,_,loc=read(C_Item.GetItemInfo,link)
   name,kind,sub,slot=n,ty,sy,loc
  end
  local text=table.concat({v.name or name or '',v.id or '',v.recipe or '',v.category or '',v.source or '',v.instance or '',
   v.area or '',v.kind or kind or '',sub or '',slot and _G[slot] or ''},' '):lower()
  bytes=bytes+#text
  local row={text,v}
  if batch and #batch<4096 and bytes<=600000 then batch[#batch+1]=row else batch=nil end
  output(row)
 end)
 if token==revision then index[tab]=batch end
end
local function list(view,filter,add,room,query,fold)
 local d=data()
 if not d then return end
 if view=='Plan' and guide.views[filter] then guide.show(filter,d,add);return end
 if view=='Armory' then
  journalRows(d,add,filter,room,query,fold)
 elseif view=='Recipes' then
  professionRows(d,add)
 elseif view=='Reputation' then
  standingRows(d,add)
  renown(add)
  for _,e in pairs(d.vendors) do
   local f=read(C_Reputation and C_Reputation.GetFactionDataByID,e.faction)
   if factionAllowed(e.faction,f) and f.reaction then
    local r={};for k,v in pairs(e) do r[k]=v end
    r.future=f.reaction<e.standing
    add(r)
   end
  end
 elseif filter=='Equipment' or filter=='Preparation' then
  local prep=filter=='Preparation'
  local scope=prep and expedition(d)
  if scope and scope.mapID then
   add({key='prepare:route',name='Travel to '..(scope.instance or scope.area or scope.name),source='Journey for '..scope.name,
    order=-1,category='Expedition',icon=132057,inspect=true,command=function()
     if scope==expedition(d) and not scope.done then guide.destination(scope.mapID);A.Open('Plan','Travel','') end
    end})
  end
  inventory(add,prep,scope)
  if prep then
   if scope then
    add({key='scope',name=scope.name,source='Selected objective • only recorded requirements are mandatory',category='Expedition',inspect=true,order=0})
    if scope.quest then
     local index=read(C_QuestLog and C_QuestLog.GetLogIndexForQuestID,scope.quest)
     local link=index and read(GetQuestLogSpecialItemInfo,index)
     local id=link and tonumber(link:match('item:(%d+)'))
     if id then add({id=id,link=link,source=scope.name,category='Quest use item • '..scope.name,inspect=true}) end
     for _,objective in ipairs(read(C_QuestLog and C_QuestLog.GetQuestObjectives,scope.quest) or {}) do
      if not objective.finished and objective.text then
       add({key='objective:'..objective.text,name=objective.text,category='Required • active quest',source=scope.name,inspect=true})
      end
     end
    end
   end
   local seen={}
   for _,g in pairs(d.goals) do
    local route,id,step
    if not g.done and relates(scope,g) then route,id,step=gate(g) end
    if route and not seen[route.id] then
     seen[route.id]=true
     add({id=route.item,instanceID=route.id,instance=g.instance,raid=route.raid,category='Access • '..route.name,
      source=route.hint..(step and ' • '..step[1]..' / '..step[4] or ''),inspect=true})
    end
   end
   local damaged,total=guide.durability()
   if total and total>0 then add({key='durability',name='Equipped durability • '..(total-damaged)..' / '..total,
    category='Equipment',source=damaged>0 and 'Repairs available' or 'Fully repaired',icon=132765,inspect=true}) end
   if P.Buffs then P.Buffs(add) end
   local needed=guide.needed(d,scope)
   local assessment
   if scope then
    assessment=guide.assess(d,scope,add,needed)
    guide.settlements(d,add,true)
   end
   for _,g in pairs(d.goals) do
    if not g.done and relates(scope,g) and g.alternatives then
     for i,choice in ipairs(g.alternatives) do
      local labels={}
      for _,item in ipairs(choice) do labels[#labels+1]=(read(C_Item.GetItemNameByID,item) or '#'..item)..' × '..(own(item) or '?') end
      add({key=g.key..'/choice/'..i,name=g.name..' • choose '..choice.count,category='Alternative reagents',
       source='In bags • '..table.concat(labels,' / '),inspect=true})
     end
    end
   end
   for id,n in pairs(needed) do
    local count=own(id)
    local bank,kind=saved(id)
    local need=count and math.max(0,n-count)
    local line=need and 'Missing from bags • '..need or 'Bag count unavailable'
    if need and bank then line=line..' • after bank snapshot '..math.max(0,need-bank) end
    local unit,_,_,paid=read(CPAPI.CleanupMarketPrice,id)
    if need and need>0 and not paid and unit and type(unit)=='number' and unit>0 and GetMoneyString and not read(CPAPI.ExcludeMarketPrice,id) then
     line=line..' • cached estimate '..GetMoneyString(need*unit)
    end
    local vendor=d.suppliers and d.suppliers[id]
    if vendor and need and need>0 then
     line=line..' • seen at '..vendor.name..(vendor.area and ' / '..vendor.area or '')..' • '..date('%b %d',vendor.time)
     if vendor.price and vendor.price>0 and vendor.stack and vendor.stack>0 and GetMoneyString then
      line=line..' • seen '..GetMoneyString(vendor.price)..' per '..vendor.stack
     end
    end
    local short=assessment and assessment.short[id]
    local category=short=='blocked' and 'Mandatory requirement missing' or short and 'Requirement unknown' or 'Reagents'
    add({id=id,order=short and 1 or nil,category=category,count=n,source=line,inspect=true,mapID=vendor and vendor.mapID,
      bankKind=short and kind or nil,jump=short and not kind and 'Search' or nil,query=tostring(id)})

   end
  end
 elseif filter=='Quests' then
  listQuests(add)
  local access=env.ForeverAccess
  if access then
   local faction=read(UnitFactionGroup,'player')
   for _,route in ipairs(access.routes or {}) do
    local steps=route[faction] or route.Both
    for _,id in ipairs(steps or {}) do
     local step=access.steps[id]
     if step and read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted,id)==false then
      add({quest=id,name=step[1],instance=route.name,instanceID=route.id,accessStep=true,raid=route.raid,icon=132049,category='Attunement • '..route.name,source=route.hint})
      break
     end
    end
   end
  end
 elseif filter=='Travel' then journey(add,true)
 elseif filter=='Legacy' then
  history(add)
  local book=read(A.Chronicle and A.Chronicle.Data)
  if book and book.days and next(book.days) then
   add({key='legacy:companions',name='Companion History',category='Explore the record',jump='Companions',inspect=true,source='Shared encounters and assistance'})
  end
  for _,g in pairs(d.goals) do if g.done then add(g) end end
 elseif filter=='Search' then
  for _,v in ipairs({'Settlements','Companions'}) do guide.show(v,d,add,true) end
  for _,tab in ipairs({'Armory','Recipes','Reputation'}) do
   if not pcall(indexed,tab,add,query,list) then note('adventurePlan','failed',tab,nil,'search source') end
  end
  for _,kind in ipairs({'Personal','Warband','Reagents'}) do
   local bank=read(A.BankData,kind)
   for _,r in ipairs(bank and bank.rows or {}) do
    local id=r.link and tonumber(r.link:match('item:(%d+)'))
    if id then add({id=id,link=r.link,count=r.count,source=kind..' bank snapshot',category='Bank',bag=r.bag,slot=r.slot},kind) end
   end
  end
  inventory(function(r)add(r,'Equipment')end,false)
  listQuests(function(r)add(r,'Quests')end)
  journey(function(r)add(r,'Travel')end)
  history(add,query)
  for _,g in pairs(d.goals) do add(g,g.done and 'Completed' or 'Goals') end
 else
  local instance,kind=read(GetInstanceInfo)
  local activeQuests={}
  if filter=='Dungeon' and (kind=='party' or kind=='raid') then
   listQuests(function(e)
    activeQuests[e.quest]=true
    if not e.accessStep and samePlace(e) then e.category='Active in '..instance;add(e) end
   end)
   note('adventurePlan','observed',instance,nil,'filtered current dungeon objectives')
   local visit=CPAPI.EncounterProgress and CPAPI.EncounterProgress.View()
   if visit then
    for id,row in pairs(visit.list) do
     if row.state=='defeated' and row.name then
      add({key=id==visit.last and 'recentBoss' or 'boss:'..id,name=row.name,category=instance,
       source='Defeated in this instance',icon=134400,inspect=true})
     end
    end
   end
  end
  for _,e in pairs(d.goals) do
   if filter=='Completed' and e.done or not e.done and (filter=='Goals' or filter=='Dungeon' and not activeQuests[e.quest] and
      (kind=='party' or kind=='raid') and samePlace(e)) then add(e) end
  end
 end
end
P.groups={
 Armory={'Current','Dungeons','Raids','Weapons','Armor','Previous','Future','All','Filters'},
 Recipes={'Current','Learned','Future','All'},
 Reputation={'Current','Future','All'},
 Plan={'Goals','Quests','Equipment','Preparation','Dungeon','Travel','Completed','Legacy','Search','Settlements','Companions'},
}
P.empty={Armory='Open the Encounter Journal or observe encounter loot.',Recipes='Open your learned professions to save recipe information.',Reputation='No eligible rewards observed for this filter.',Plan='Choose an item or quest to track it.'}
-- Group observed sources and native loot by instance without mutating EJ selections.
local selected={}
if reference then
 function CPAPI.AdventureEntrance(site,open)
  if type(site)~='table' or not site[5] or not A.Open or InCombatLockdown() then return end
  local zone,count
  for name,entry in pairs(reference.places) do
   if entry[1]==site[5] then zone=name;count=(count or 0)+1 end
  end
  if not zone then return end
  local wing=site[5]==189 and ({'Graveyard','Library','Armory','Cathedral'})[site[6]] or site[5]==429 and ({[1]='North',[2]='West',[5]='East'})[site[6]]
  if count>1 then
   local route=gate({instanceID=site[5]})
   if not route then return end
   zone=wing and route.name..': '..wing or route.name
  end
  if open then
   A.Open('Armory','All',zone)
   note('armorySource','requested',site[5],site[6],'entrance shortcut')
  end
  return zone
 end
end
function P.FocusItem(item) desired=item end
function P.Compared() return desired end
function CPAPI.AdventureHint(id)
 local d=ConsolePortExpedition
 if not id or not d or type(d.goals)~='table' then return end
 local g=d.goals[d.active]
 if g and not g.done and (g.id==id or g.pattern==id or g.materials and g.materials[id]) then
  return 'Active objective • '..g.name
 end
 if CPAPI.AdventureReserve(id) then return 'Adventure • reserved for a goal' end
end
function P.Reset(filter,instance) selected[filter]=instance end
function P.Selection(filter) return selected[filter] end
-- Secondary activation opens a contextual list inside the same grid.
-- Actions close over stable objective keys, never over a recycled frame.
function P.Related(e,rows,back,open,collapse,choice,adjust)
 local d=data()
 if not d or not e then return end
 local id=e.id or e.link and tonumber(e.link:match('item:(%d+)'))
 local function put(name,action,detail)
  local uid='related:'..(#rows+1)
  rows[#rows+1]={section='Related information',label=name,sort=uid,source=detail or name,
   item={key=uid,name=name,source=detail or name,inspect=true,command=action,icon=132763},fn=action}
 end
 put('Back',back)
 if collapse then put('Collapse section',collapse) end
 if e.guildOnly then return end
 if id and not tostring(e.key):match('^detail:') then
  put('Item Intelligence',function() if not InCombatLockdown() and guide.inspect(e) then open('Plan','Item','',{key='detail:'..P.Inspected().id}) end end,e.name or 'Inspect item')
 end
 if e.firstDay and e.firstDay~=e.day and A.Chronicle and A.Chronicle.OpenDay then
  put('First recorded day',function()open('Chronicle',nil,'');A.Chronicle.OpenDay(e.firstDay)end)
 end
 if e.recipe and e.patternFaction and e.pattern then
  local f=read(C_Reputation and C_Reputation.GetFactionDataByID,e.patternFaction)
  if factionAllowed(e.patternFaction,f) then
   put('Pattern reward • '..(f.name or tostring(e.patternFaction)),function()open('Reputation','All',tostring(e.pattern))end)
  end
 end
 if e.recipe and e.skillLine then
  local line=e.skillLine
  local current,cap,name=skillOf(line)
  local function offer(m,n)
   local target=milestone(line,m,n)
   if target and not d.goals[target.key] then
    put(target.name,function() P.Milestone(line,m,n);back() end)
   end
  end
  if current and cap and cap>0 then
   offer('skill',current+1)
   if cap~=current+1 then offer('skill',cap) end
   if e.rank and e.rank~=cap and e.rank~=current+1 then offer('skill',e.rank) end
   if e.rank and cap<e.rank then offer('rank',e.rank) end
   if adjust and current<cap then
    local aim=math.max(current+1,math.min(cap,choice or current+1))
    local function step(delta)
     local n=aim+delta
     if n>current and n<=cap then
      put(('Skill goal • %d  →  %d'):format(aim,n),function() adjust(n) end,'Adjust the target. Select reach skill to record it.')
     end
    end
    if aim~=cap and aim~=current+1 and aim~=e.rank then offer('skill',aim) end
    step(-10);step(-1);step(1);step(10)
   end
  end
 end
 local k=key(e)
 local g=k and d.goals[k]
 put('Review preparation',function()
  if g and g==d.goals[k] and not g.done and d.active~=k then d.active=k;guide.focus(d) end
  open('Plan','Preparation','')
 end)
 put('Character Goals',function()open('Plan','Goals','')end)
 if id and not g and not e.inspect and (e.instance or e.recipe) then
  put('Plan adventure',function()
   if InCombatLockdown() or d.goals[k]~=g then return end
   if e.recipe then materials(e) end
   P.Toggle(e)
   if d.goals[k] then open('Plan',d.goals[k].done and 'Goals' or 'Preparation','') end
  end,e.source)
 end
 if g and not g.done then
  put('Prioritize this goal',function()
   if d.goals[k]==g and not g.done then d.active=k;guide.focus(d);note('adventureGoal','observed',k,nil,'active goal') end
   back()
  end)
 end
 if g and not g.done then
  for _,other in pairs(d.goals) do
   if other~=g and not other.done then
    local label
    if g.instance and g.instance==other.instance then label='Same instance'
    elseif g.faction and g.faction==other.faction then label='Same faction'
    elseif g.mapID and g.mapID==other.mapID then label='Same area'
    else
     for item in pairs(g.materials or {}) do if other.materials and other.materials[item] then label='Shared materials';break end end
    end
    if label then put(label..' • '..other.name,function()open('Plan','Goals',other.name)end) end
   end
  end
 end
 local route,req,step=gate(e)
 if route and step then
  put(route.kind..' • '..step[1],function()
   if not d.goals['quest:'..req] and not reached({quest=req}) then
    P.Toggle({quest=req,name=step[1],source=step[4],category=route.kind,instance=e.instance,instanceID=route.id,accessStep=true,raid=route.raid})
   end
   back()
  end,route.hint..' • '..step[4]..' • '..step[5])
 end
 if e.instance and (not e.quest or e.instanceID) then
  put('Browse '..e.instance,function()
   local category=e.raid and 'Raids' or 'Dungeons'
   selected[category]=e.instance
   open('Armory',category,'')
  end)
 end
 if e.mapID then
  local info=read(C_Map and C_Map.GetMapInfo,e.mapID)
  if info then put('Plan route • '..info.name,function() guide.destination(e.mapID);open('Plan','Travel','') end) end
 end
 for _,map in ipairs(e.buffMaps or {}) do
  local info=read(C_Map and C_Map.GetMapInfo,map)
  local target=map
  if info and info.name then put('Plan buff • '..info.name,function()
   guide.destination(target);open('Plan','Travel','')
  end,e.acquire..' • availability unknown') end
 end
 if e.correct then
  put(e.manual and 'Remove personal time note' or 'Record sighting now',function() e.correct();back() end,'Only your note changes. No change to aura status or timers.')
 end
 if e.quest then
  local instanceID,instance,raid=identifyQuest(e.quest,e.mapID)
  if instance and not e.instance and instanceID then
   put('Browse '..instance,function() local type=raid and 'Raids' or 'Dungeons';selected[type]=instance;open('Armory',type,'') end)
  end
  local reason=read(CPAPI.AdventureQuestRestriction,e.quest)
  if reason then put('Requirement • '..reason,back) end
  local _,all,any,nextID=read(CPAPI.AdventureQuestInfo,e.quest)
  local seen={}
  local function requirement(i,kind)
   if type(i)~='number' or i<=0 or seen[i] then return end
   seen[i]=true
   local title=read(CPAPI.AdventureQuestInfo,i) or read(C_QuestLog and C_QuestLog.GetTitleForQuestID,i) or ('Quest #'..i)
   local q={quest=i,name=title,source=kind,category='Quest chain',icon=132049}
   local complete=reached(q)
   put(kind..' • '..title..(complete and ' (complete)' or d.goals[key(q)] and ' (tracked)' or ' • track'),function()
    if not reached(q) and not d.goals[key(q)] then P.Toggle(q) end
    back()
   end)
  end
  for _,i in pairs(type(all)=='table' and all or {}) do requirement(i,'Requires all') end
  for _,i in pairs(type(any)=='table' and any or {}) do requirement(i,'One alternative') end
  requirement(nextID,'Next')
 end
 if id then
  local title=read(C_Item.GetItemNameByID,id) or e.name or tostring(id)
  local slot=slotOf(e.link or id)
  if slot and slot~='' then
   put('Compare equipment',function()
    desired={id=id,slot=slot,link=e.link,name=e.name}
    open('Plan','Equipment','')
   end)
   local stats=read(C_Item.GetItemStats,e.link or id)
   if stats then
    local keys={}
    for k,n in pairs(stats) do if type(k)=='string' and type(n)=='number' and n>0 then keys[#keys+1]=k end end
    table.sort(keys)
    for _,stat in ipairs(keys) do
     local k=stat
     put((k==d.priority and 'Clear priority • ' or 'Compare by • ')..(_G[k] or k),function()
      if d.priority==k then d.priority=nil else d.priority=k end
      back()
     end)
    end
   end
  end
  put('Find other sources',function()open('Plan','Search',tostring(id))end,title)
  local found={}
  local function relatedRecipe(rec)
   if not rec or found[rec.recipe] then return end
   found[rec.recipe]=true
   put('Recipe • '..rec.name,function()open('Recipes','All',tostring(rec.recipe))end)
  end
  for line in pairs(learned()) do
   local book=recipeRecords(line)
   for _,rec in pairs(book) do
    if rec.id==id or rec.pattern==id or rec.materials and rec.materials[id] then relatedRecipe(rec) end
   end
   for _,rec in pairs(d.recipes[line] or {}) do
    if rec.id==id or rec.materials and rec.materials[id] then relatedRecipe(rec) end
   end
  end
  factsFor(id,function(zone,owner,where,faction)
   if faction and not factionAllowed(faction,read(C_Reputation and C_Reputation.GetFactionDataByID,faction)) then return end
   if faction then put('Rewards • '..zone,function()open('Reputation','All',zone)end,owner..' / '..where)
   else put(zone..' • '..owner,function()open('Armory','All',zone)end,where) end
  end)
 end
 
end

local facet
function P.Filter(value) facet=value end
function P.Filtered() return facet end
local function facets(e)
 local v=e.link or e.id
 if not v then return {} end
 local _,kind,sub,slot=read(C_Item.GetItemInfoInstant,v)
 local _,_,_,_,level,cat,ty,_,equip=read(C_Item.GetItemInfo,v)
 kind,sub,slot=kind or cat,sub or ty,slot or equip or e.kind
 local fit=read(C_PlayerInfo and C_PlayerInfo.CanUseItem,e.id)
 local specs=read(C_Item.GetItemSpecInfo,v)
 local spec=character().spec
 local suitable
 if spec and specs and #specs>0 then
  suitable='Other specializations'
  for _,s in ipairs(specs) do if s==spec then suitable='Current specialization' end end
 end
 return {Slot=slot and slot~='' and (_G[slot] or slot) or nil,Type=kind,Subtype=sub,Level=level and level>0 and tostring(level) or nil,
  Difficulty=e.difficulty and (read(GetDifficultyInfo,e.difficulty) or tostring(e.difficulty)),Build=suitable,
  Usability=fit==true and 'Currently usable' or fit==false and 'Not currently usable' or nil}
end
-- Read the native class sets without selecting an encounter or changing filters.
local function setItems(add)
 local api=C_LootJournal
 if not api then return end
 local _,_,class=read(UnitClass,'player')
 if not class then return end
 for _,set in ipairs(read(api.GetItemSets,class,nil) or {}) do
  for _,item in ipairs(read(api.GetItemSetItems,set.setID) or {}) do
   if item.itemID then add({id=item.itemID,icon=item.icon,category=set.name,source=set.name or 'Loot Journal'}) end
  end
 end
end
local lastSource={}
local function sourceRows(view,filter,rows,d,instances,allow)
 local armor=view=='Armory'
 local key=armor and 'armorySource' or 'adventureRecipes'
 local state=filter..'/'..#rows
 if lastSource[key]~=state then
  lastSource[key]=state
  note(key,#rows>0 and 'observed' or 'unverified',filter,#rows,'catalogue rows before source links')
 end
 if not allow then return end
 local function link(id,label,icon)
  local function open()
   if InCombatLockdown() then note(key,'combatRestricted',id);return end
   local panel
   if armor then
    if read(CanShowEncounterJournal)==false then note(key,'unverified',id,nil,'guide unavailable');return end
    if not EncounterJournal_OpenJournal then read(EncounterJournal_LoadUI) end
    if not EncounterJournal_OpenJournal then note(key,'unverified',id,nil,'guide unavailable');return end
    note(key,'requested',id)
    read(EncounterJournal_OpenJournal,nil,id)
    panel=EncounterJournal
    if id and journalInstance()~=id then panel=nil end
    queueCapture()
   else
    if not learned()[id] then note(key,'unverified',id,nil,'profession changed');return end
    note(key,'requested',id)
    read(OpenProfessionUIToSkillLine or C_TradeSkillUI.OpenTradeSkill,id)
    panel=ProfessionsFrame
    if ownerLine(read(C_TradeSkillUI.GetBaseProfessionInfo))~=id then panel=nil end
   end
   local shown=panel and read(panel.IsShown,panel)
   note(key,shown and 'observed' or 'unverified',id,nil,'native window only')
   if shown and ConsolePortAdventurePanel then ConsolePortAdventurePanel:Hide() end
  end
  rows[#rows+1]={section='Native sources',label=label,wide=true,sort=label,fn=open,
  item={name=label,key='native:'..view..tostring(id),icon=icon or 134400,inspect=true,command=open,source=label}}
 end
 if armor then
  if not (EncounterJournal_LoadUI or EncounterJournal_OpenJournal) then return end
  if filter=='Dungeons' or filter=='Raids' then
   for index=1,100 do
    local id,name,_,_,image=read(EJ_GetInstanceByIndex,index,filter=='Raids')
    if not id or not name then break end
    if not instances[name] then link(id,'Open '..name,image or 236333) end
   end
  end
  if #rows==0 then link(nil,'Open Adventure Guide',236333) end
 elseif C_TradeSkillUI and (OpenProfessionUIToSkillLine or C_TradeSkillUI.OpenTradeSkill) then
  local lines,names=learned()
  for id in pairs(lines) do
   if not next(d.recipes[id] or {}) then link(id,'Open '..names[id],134941) end
  end
 end
end
function P.Rows(view,filter,match,rows,changed,term,ui)
 local d=data()
 if not d then return 'Plan unavailable • original saved data preserved' end
 local seen,counts,instances={},{},{}
 if term=='' then term=nil end
 if view=='Plan' and filter=='Search' and not term then return 'Search by name, source, item ID or recipe ID' end
 local options={}
 local grouped=ui and (view=='Armory' or view=='Recipes' or view=='Reputation') and filter=='Current' and not term
 local choose=view=='Armory' and not facet and browseByRoom(filter,term)
 local function option(group,label)
  local tag=group..' • '..label
  if options[tag] then return end
  options[tag]=true
  local function apply()
   if group=='Reset' then facet=nil else facet={key=group,value=label} end
   selected.All=nil;A.Open('Armory','All','')
  end
  rows[#rows+1]={label=tag,sort=tag,section=group,item={name=tag,command=apply,key=tag,inspect=true,icon=132092},fn=apply}
 end
 if filter=='Filters' then option('Reset','Show all items') end
 local selectedName=choose and selected[filter] or nil
 local levelNow=read(UnitLevel,'player')
 local eligibility={}
 local function add(e,provider)
  local source=e.source or e.category or view
  local id=key(e)
  if not id then return end
  if not provider and e.day and filter=='Companions' then
   if not term or match(e.name..' '..source..' '..e.category) then
    if not e.viewRow then
     e.viewRow={item=e,section=e.category,label=e.name,source=source,sort=e.order..'/'..e.category..'/'..e.name..'/'..id,
      fn=function()A.Open('Chronicle',nil,'');if A.Chronicle.OpenDay then A.Chronicle.OpenDay(e.day) end end}
    end
    rows[#rows+1]=e.viewRow
   end
   return
  end
  local k=(provider or '')..'/'..id..'/'..source..'/'..(e.difficulty or '')
  if choose and selectedName and e.instance~=selectedName then return end
  if seen[k] then return end
  local name,link,quality,level,min,kind,sub,_,slot
  if view=='Armory' and (filter=='Filters' or facet) then
   local traits=facets(e)
   if filter=='Filters' then for k,v in pairs(traits) do if v and v~='' then option(k,v) end end;return end
   if traits[facet.key]~=facet.value then return end
  end
  if e.listed then instances[e.instance]=(instances[e.instance] or 0)+e.listed;return end
  if e.reference and e.name then kind=e.kind
  elseif e.link or e.id then name,link,quality,level,min,kind,sub,_,slot=read(C_Item.GetItemInfo,e.link or e.id) end
  if filter=='Dungeons' and e.raid~=false or filter=='Raids' and not e.raid then return end
  if filter=='Weapons' or filter=='Armor' then
   local _,_,_,_,_,class=read(C_Item.GetItemInfoInstant,e.id)
   if class~=(filter=='Weapons' and 2 or 4) then return end
  end
  name=e.name or name or e.link or id
  if not e.bookMatch and not (provider=='Armory' or provider=='Recipes' or provider=='Reputation') and not (term and (e.id and term==tostring(e.id) or e.recipe and term==tostring(e.recipe))) and not match(name..' '..source..' '..(e.category or '')..' '..(kind or '')..' '..(sub or '')..' '..(slot and _G[slot] or '')) then return end
    local future=e.future or (not e.recipe and min and levelNow and min>levelNow)
  local allowed
  if not future and e.id and C_PlayerInfo and C_PlayerInfo.CanUseItem then
   allowed=eligibility[e.id]
   if allowed==nil then allowed=read(C_PlayerInfo.CanUseItem,e.id);eligibility[e.id]=allowed end
  end
  local status=future and 'Requirement not yet met' or allowed==false and 'Not currently usable' or allowed==true and 'Usable' or 'Requirements unknown'
  if filter=='Previous' and not e.previous or not grouped and filter=='Current' and (e.previous or future or e.learned and e.canSkillUp==false) or filter=='Future' and not future or filter=='Learned' and not e.learned then return end
  seen[k]=true
  if choose and not selectedName and e.instance then
   instances[e.instance]=(instances[e.instance] or 0)+1
   return
  end
  local related=e.instance or source
  counts[related]=(counts[related] or 0)+1
  local g=d.goals[id]
  local title=e.category or e.instance or source
  if view=='Reputation' then title=title..' • '..(e.standing and _G['FACTION_STANDING_LABEL'..e.standing] or source) end
  if view=='Armory' and not choose and e.instance then title=e.instance..' • '..title end
  local tier=future and 3 or (e.previous or e.learned and e.canSkillUp==false) and 2 or 1
  if view=='Recipes' then
   title=e.category or 'Recipes'
   if source~=title and (source=='Trainer' or source==TRAINER or source==TRADE_SKILL_SOURCE_TRAINER) then title=title..' • '..source end
  end
  if grouped then
   title=(tier==1 and 'Current' or tier==3 and 'Future' or view=='Recipes' and 'Learned' or 'Previous')..' • '..title
  end
  local sort
  if view=='Recipes' then sort=(grouped and tier or 1)..'/'..title..'/'..name..'/'..id
  else
   sort=(e.step and ('!2%04d'):format(e.step) or e.key=='route' and '!1' or e.instance or '')..'/'..('%04d'):format(e.order or 999)..title..'/'..source..'/'..name..'/'..id
   if grouped then sort=tier..'/'..sort end
  end
  local r={item=e,section=title,compact=(view=='Armory' or view=='Recipes') and not provider,collapsed=grouped and tier>1,sort=sort,
   label=name,goal=g,source=related,status=status}
  local serial=revision
  if provider then
   r.destination=function(open)
    if revision~=serial then note('adventurePlan','cancelled',id,nil,'obsolete result');changed();return end
    local target=e.recipe or e.id or e.quest
    if provider=='Personal' or provider=='Warband' or provider=='Reagents' then
     open('Bank',provider,e.link:match('%[(.-)%]') or e.link,e)
    elseif provider=='Armory' or provider=='Recipes' or provider=='Reputation' then
     open(provider,'All',tostring(target),e)
    else
     if provider=='Equipment' then desired={id=e.id,link=e.link,name=name,slot=slotOf(e.link or e.id)} end
     open('Plan',provider,e.name or name,e)
    end
   end
  elseif e.inspectID then
   r.destination=function(open)
    if revision==serial and not InCombatLockdown() and guide.inspect({id=e.inspectID}) then open('Plan','Item','',{key='detail:'..P.Inspected().id}) end
   end
  elseif e.jump or e.bankKind then
   r.destination=function(open)
    if revision~=serial or InCombatLockdown() then note('adventurePlan','cancelled',id,nil,'stale detail');return end
    if e.bankKind then open('Bank',e.bankKind,e.query or '')
    elseif e.recipeTarget then open('Recipes','All',e.query,{key='recipe:'..e.recipeTarget})
    elseif e.jump=='Armory' or e.jump=='Recipes' or e.jump=='Reputation' then open(e.jump,'All',e.query or '')
    else open('Plan',e.jump,e.query or '') end
   end
  end
  r.fn=function()
   if e.inspectMarket then if revision==serial then e.inspectMarket() end;return end
   if r.destination then return r.destination(function(v,f,t) A.Open(v,f,t) end) end
   if e.command then if not InCombatLockdown() then e.command();changed() end;return end
   if e.day then A.Open('Chronicle',nil,'');if A.Chronicle.OpenDay then A.Chronicle.OpenDay(e.day) end;return end
   if e.map and not InCombatLockdown() and C_Map.OpenWorldMap then
    local ok=pcall(C_Map.OpenWorldMap,e.map)
    local actual=WorldMapFrame and read(WorldMapFrame.GetMapID,WorldMapFrame)
    local visible=WorldMapFrame and read(WorldMapFrame.IsShown,WorldMapFrame)
    note('roadOpen',not ok and 'rejected' or visible and actual==e.map and 'observed' or 'unverified',e.map,actual)
    return
   end
   if e.inspect then return end
   if e.recipe then materials(e) end
   P.Toggle(e)
   changed()
  end
  rows[#rows+1]=r
 end
 local all=grouped or view=='Armory' and facet
 list(view,all and 'Progression' or filter,add,selectedName,term and term~="" and term,grouped and not facet and type(ui)=='function' and ui)
 if CPAPI.IsRetailVersion and view=='Armory' and not choose and (filter=='All' or filter=='Current' or filter=='Armor' or filter=='Weapons' or filter=='Filters') then setItems(add) end
 if choose then
 local function line(name,n)
   local label=name and name..'  •  '..n..' listed' or 'Back to '..filter
   local function selectInstance()
    selected[filter]=name
    note('armorySource','requested',name or filter,n)
    changed(nil,true)
   end
   rows[#rows+1]={section=selectedName or filter,sort=name or '',label=label,
    item={name=label,key='list:'..label,icon=name and 236333 or 132092,inspect=true,command=selectInstance,
     source='Native and observed loot • Forever reference where available'},fn=selectInstance}
  end
  if selectedName then line(nil) else for name,n in pairs(instances) do line(name,n) end end
 end
 if ui and CPAPI.IsRetailVersion and (view=='Armory' or view=='Recipes') then
 sourceRows(view,filter,rows,d,instances,not term and not selectedName and (view=='Recipes' or not facet and (choose or filter=='All' or filter=='Current')))
 end
 table.sort(rows,function(a,b)
 if filter=='Goals' and counts[a.source]~=counts[b.source] then return counts[a.source]>counts[b.source] end
  if filter=='Equipment' and a.item.compare~=b.item.compare then return not not a.item.compare end
  if filter=='Equipment' and a.section==b.section and (a.item.value or -1)~=(b.item.value or -1) then return (a.item.value or -1)>(b.item.value or -1) end
  return a.sort<b.sort
 end)
 if ui and view=='Plan' and filter=='Goals' and not term then guide.resumeRows(d,add) end
 if #rows==0 then
  return ({Settlements='Visit a service to remember it here.',Companions='No recorded shared activity yet.',Item='Select an item to inspect it.'})[filter] or P.empty[view]
 end
 if filter=='Preparation' then return 'Adventure Readiness • review current requirements and optional supplies' end
 if guide.views[filter] then return 'Inspect details • choose a destination where available' end
 if view=='Armory' and facet then return facet.key..' • '..facet.value..'   /   Filters to change' end
 if filter=='Goals' and counts[rows[1].source]>1 then return counts[rows[1].source]..' goals • '..rows[1].source end
 if choose then return selectedName and 'Select an item to track it • inspect each source' or 'Select an instance • partial lists from observed and current Journal loot' end
 if filter=='Dungeon' then return read(GetInstanceInfo) or 'Dungeon' end
 return #rows..' entries • '..(filter=='Legacy' and 'Open Chronicle' or filter=='Travel' and 'Inspect route' or 'Select to track or remove a goal')
end
function P.Tooltip(b,tip,armory)
 local r=b.entry
 local e=r.item
 if not e.id and not e.link and not (r.compact and e.recipe and tip.NumLines and tip:NumLines()>0) then tip:SetText(r.label) end
 local function line(t) if t and t~='' then tip:AddLine(t,1,.84,.48,true) end end
 if r.compact and (e.id or e.recipe) then
  line(e.instance and e.instance..(e.category and e.category~=e.instance and ' / '..e.category or '') or e.category)
  if e.recipe then
   line(e.learned and 'Learned' or e.learned==false and 'Unlearned' or 'Learning status unknown')
   if e.rank then line('Skill '..(e.skill or '?')..' / '..e.rank) end
   for _,req in ipairs(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements,e.recipe) or {}) do
    if req.name then line((req.met and 'Available • ' or 'Required • ')..req.name) end
   end
  else
   local n=own(e.id)
   line('Bags '..(n or '?')..' • bank snapshot '..(saved(e.id) or '?'))
   if not armory and GameTooltip_ShowCompareItem and read(C_Item.IsEquippableItem,e.id) then read(GameTooltip_ShowCompareItem,tip) end
   if r.status~='Usable' then line(r.status) end
   if A.ItemComparison then
    local _,item,_,_,_,_,_,_,slot=read(C_Item.GetItemInfo,e.link or e.id)
    if item and slot and slot~='' then line(read(A.ItemComparison,item,slot)) end
   end
  end
  line(r.goal and 'Tracked' or not e.inspect and 'Select to track')
  if b.OnSpecialClick then line('Options • item details and planning') end
  return
 end
 line(e.category);line(e.source)
 if e.id and (e.compare or e.evaluation or read(C_Item.IsEquippableItem,e.id)) then
  line(e.evaluation or priorities(e.link or e.id))
  local sets=membership(e.id)
  if #sets>0 then line('Set item ID • '..table.concat(sets,', ')) end
 end
 if e.metric then
  local skill,cap=skillOf(e.skillLine)
  local n=e.metric=='rank' and cap or skill
  line((e.done and 'Completed • ' or n and 'Current • ' or 'Last observed • ')..(n or e.progress or '?')..' / '..e.threshold)
 end
 if e.manual then line('Personal sighting • '..date('%b %d %H:%M',e.manual)) end
 if e.instance then
  local _,reset=locked(e.instance,e.difficulty)
  if reset then line(('Recorded lockout • %d min remaining • check difficulty and loot eligibility'):format(math.ceil(reset/60))) end
 end
 if e.area then line(e.area) end
 local route,step,details=gate(e)
 if route then
  line(route.hint)
  if step then line('Next recorded step • '..details[1]..' • '..details[4]) end
 end
 if e.low and e.low>0 then line('Suggested levels • '..e.low..'–'..e.high) end
 if e.reference then line('Forever reference • check current availability') end
 if e.id and not e.recipe and e.reference and read(C_PlayerInfo and C_PlayerInfo.CanUseItem,e.id)==false then line('Not currently usable') end
 local count=0
 factsFor(e.pattern or not e.recipe and e.id,function(group,owner,where,faction,standing)
  if faction and not factionAllowed(faction,read(C_Reputation and C_Reputation.GetFactionDataByID,faction)) then return end
  if count>=5 or e.instance==group and owner==e.category or e.faction==faction and faction then return end
  local info=group..' / '..owner..' • '..where
  if standing then info=info..' • '..(_G['FACTION_STANDING_LABEL'..standing] or standing) end
  line(info);count=count+1
 end)
 if e.recipe then
  local pattern=e.pattern
  if pattern then factsFor(pattern,function(group,owner,where,faction,standing)
   if faction and factionAllowed(faction,read(C_Reputation and C_Reputation.GetFactionDataByID,faction)) then
    line('Pattern • '..group..' / '..owner..' / '..where..' • '..(_G['FACTION_STANDING_LABEL'..standing] or standing))
   end
  end) end
 end
 if e.pattern then line('Recipe item • '..(read(C_Item.GetItemNameByID,e.pattern) or e.pattern)) end
 if e.faction and not e.price then line('Price unknown') end
 if e.id then line(r.status) end
 if e.difficulty then line(read(GetDifficultyInfo,e.difficulty) or 'Difficulty '..e.difficulty) end
 for _,cost in ipairs(e.costs or {}) do line(cost) end
 if e.time then line('Observed '..date('%b %d %H:%M',e.time)) end
 if e.id and not e.inspect and (e.boss or e.instance) then line('Drop chance unknown') end
 if e.id and A.ItemComparison then
  local _,item,_,_,_,_,_,_,slot=read(C_Item.GetItemInfo,e.link or e.id)
  if item and slot and slot~='' then line(read(A.ItemComparison,item,slot)) end
 end
 if e.standing then line(_G['FACTION_STANDING_LABEL'..e.standing]) end
 if e.price then line(GetMoneyString(e.price)) end
 if e.recipe then
  line(e.learned and 'Learned' or e.learned==false and 'Unlearned' or 'Learning status unknown')
  if e.rank then line('Skill '..(e.skill or '?')..' / '..e.rank)
  elseif e.skill then line('Current profession skill • '..e.skill) end
  for _,req in ipairs(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements,e.recipe) or {}) do
   if req.name then line((req.met and 'Available • ' or 'Required • ')..req.name) end
  end
  materials(e)
  for _,choice in ipairs(e.alternatives or {}) do
   local options={}
   for _,item in ipairs(choice) do
    options[#options+1]=(read(C_Item.GetItemNameByID,item) or '#'..item)..' ('..(own(item) or '?')..' in bags)'
   end
   line('Choose '..choice.count..' • '..table.concat(options,' / '))
  end
  for id,n in pairs(e.materials or {}) do
   local info=read(C_Item.GetItemNameByID,id) or '#'..id
   local have=own(id)
   line(info..' × '..n..' • bags '..(have or '?')..' • bank snapshot '..(saved(id) or '?')..(have and ' • short '..math.max(0,n-have) or ''))
   local unit,_,_,paid=read(CPAPI.CleanupMarketPrice,id)
   if not read(CPAPI.ExcludeMarketPrice,id) and not paid and type(unit)=='number' and unit>0 and have and n>have and GetMoneyString then line('Cached cost for missing quantity • '..GetMoneyString(unit*(n-have))) end
  end
 end
 if e.id then
  -- The native item tooltip already uses Market's shared price hook.
  line('Bags '..(own(e.id) or '?')..' • bank snapshot '..(saved(e.id) or '?'))
  if not armory and GameTooltip_ShowCompareItem and read(C_Item.IsEquippableItem,e.id) then read(GameTooltip_ShowCompareItem,tip) end
 end
 if r.goal and r.goal.collection then
  line(r.goal.collection=='mount' and 'Requires a learned mount' or 'Requires a collected pet')
 end
 if e.attempts then line('Observed matching boss kills • '..e.attempts) end
 if e.command and e.id then line(e.name) end
 if e.compare then line('Selected item • same slot alternatives below') end
 if not e.inspect then line(r.goal and 'Remove goal' or 'Track goal') end
 if not e.command then line('Secondary click • related information') end
end
-- Use native recasts (additional operations) and the duration of this actual trade cast.
-- No polling unless a multi-craft is visible. A stale timer cannot paint a newer cast.
local batch,label,tick,continuation
local clocks={}
local function batchBar()
 local overlay=OverlayPlayerCastingBarFrame
 if overlay and overlay.CreateFontString and read(overlay.ShouldShowCastBar,overlay) then return overlay end
 return PlayerCastingBarFrame or CastingBarFrame
end
local function stopBatch()
 batch=nil
 if tick then tick:Cancel();tick=nil end
 if label then label:Hide() end
end
local function paintBatch()
 local t=batch
 local _,_,_,start,finish,trade,guid=read(UnitCastingInfo,'player')
 local left=trade and read(C_TradeSkillUI.GetRemainingRecasts)
 if not t or not start or not finish or finish<=start or not left or left<0 or t.id~=guid
    or finish<=GetTime()*1000 or left>t.max then return stopBatch() end
 t.finish=finish
 local seconds=math.ceil(finish/1000-GetTime()+left*(finish-start)/1000)
 local bar=batchBar()
 if not bar then return stopBatch() end
 if not clocks[bar] then
  local display=bar:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  display:SetPoint('BOTTOM',bar,'TOP',0,2)
  clocks[bar]=display
 end
 if label and label~=clocks[bar] then label:Hide() end
 label=clocks[bar]
 local text=('Remaining: %dm %02ds'):format(math.floor(seconds/60),seconds%60)
 label:SetText(text)
 label:Show()
 local rendered=read(label.GetText,label)==text and read(label.IsVisible,label)
 if t.owner~=bar or t.rendered~=rendered then
  t.owner,t.rendered=bar,rendered
  note('craftETA',rendered and 'observed' or 'unverified',left,seconds,bar==OverlayPlayerCastingBarFrame and 'profession overlay' or 'player cast bar')
 end
end
local function cast(event,unit,guid)
 if unit~='player' then return end
 if event=='UNIT_SPELLCAST_START' then
  local bar=batchBar()
  local _,_,_,start,finish,trade,id,_,spell=read(UnitCastingInfo,'player')
  local left=trade and read(C_TradeSkillUI.GetRemainingRecasts)
  local last=batch and batch.spell==spell and batch.max==1 or
   continuation and continuation.spell==spell and start and start>=continuation.finish-100 and start<=continuation.finish+1000
  continuation=nil
  stopBatch()
  if not bar or not start or not finish or not left or left<0 or left==0 and not last or not id then
   if trade and (not left or left>0 or last) then note('craftETA','unverified',left,nil,'missing bar, recast count or cast identity') end
   return
  end
  note('craftETA','requested',left,nil,'trade cast')
  batch={id=id,max=left,spell=spell,finish=finish}
  paintBatch()
  if batch then
   local current=batch
   tick=C_Timer.NewTicker(1,function() if batch==current then paintBatch() end end)
  end
 elseif batch and (not guid or batch.id==guid) then
  if event=='UNIT_SPELLCAST_DELAYED' then paintBatch()
  else
   if event=='UNIT_SPELLCAST_STOP' and batch.max==1 and batch.spell and GetTime()*1000>=batch.finish-100 then
    continuation={spell=batch.spell,finish=batch.finish,id=batch.id}
   end
   stopBatch()
  end
 elseif continuation and (not guid or continuation.id==guid) and (event=='UNIT_SPELLCAST_INTERRUPTED' or event=='UNIT_SPELLCAST_FAILED') then
  continuation=nil
 end
end

local function rewards()
 local q=QuestInfoFrame
 local buttons=q and q.rewardsFrame and q.rewardsFrame.RewardButtons
 if not buttons then return end
 local top,pending,index,values=0,false,0,{}
 for _,b in ipairs(buttons) do
  if b.cpValueCoin then b.cpValueCoin:Hide() end
  if b.type=='choice' and b:IsShown() then
   index=index+1
   local typ
   if q.questLog then typ=read(GetQuestLogChoiceInfoLootType,index)
   else typ=read(GetQuestItemInfoLootType,'choice',index) end
   if typ==0 or typ==nil and not GetQuestItemInfoLootType and not GetQuestLogChoiceInfoLootType then
    local _,_,qty,_,_,id
    if q.questLog then _,_,qty,_,_,id=read(GetQuestLogChoiceInfo,index,b.questID)
    else _,_,qty,_,_,id=read(GetQuestItemInfo,'choice',index) end
    local link=id or (q.questLog and read(GetQuestLogItemLink,'choice',index,b.questID) or not q.questLog and read(GetQuestItemLink,'choice',index))
    local price=link and select(11,read(C_Item.GetItemInfo,link))
    if price and qty then values[b]=price*qty;top=math.max(top,values[b]) else pending=true end
   end
  end
 end
 if pending or top<=0 then return pending end
 for b,total in pairs(values) do
  if total==top then
   if not b.cpValueCoin then
    local coin=b:CreateTexture(nil,'OVERLAY',nil,7)
    coin:SetTexture('Interface\\MoneyFrame\\UI-GoldIcon')
    coin:SetPoint('TOPLEFT',-2,2);coin:SetSize(14,14)
    b.cpValueCoin=coin
   end
   b.cpValueCoin:Show()
  end
 end
end
local driver=CreateFrame('Frame')
local function listen(e)
 if CPAPI.IsEventValid(e) then driver:RegisterEvent(e) end
end
local waiting,queued
local function display()
 waiting=rewards()
 if waiting then listen('ITEM_DATA_LOAD_RESULT') else driver:UnregisterEvent('ITEM_DATA_LOAD_RESULT') end
end
local refresh={BAG_UPDATE_DELAYED=true,QUEST_TURNED_IN=true,TRADE_SKILL_LIST_UPDATE=true,NEW_MOUNT_ADDED=true,NEW_PET_ADDED=true,NEW_RECIPE_LEARNED=true}
if CPAPI.IsRetailVersion and C_TradeSkillUI then
refresh.TRADE_SKILL_SHOW=true
refresh.TRADE_SKILL_DATA_SOURCE_CHANGED=true
end
local recipesQueued
local auraPending
local rebuild={PLAYER_LEVEL_UP=true,SKILL_LINES_CHANGED=true,PLAYER_SPECIALIZATION_CHANGED=true,
 TRAIT_CONFIG_UPDATED=true,SPELLS_CHANGED=true,PLAYER_TALENT_UPDATE=true,PLAYER_ROLES_ASSIGNED=true,
 EQUIPMENT_SETS_CHANGED=true,ACTIVE_TALENT_GROUP_CHANGED=true}
for event in pairs(rebuild) do listen(event) end
local progress=CPAPI.EncounterProgress
local identityEvents={PLAYER_TARGET_CHANGED=true,NAME_PLATE_UNIT_ADDED=true,UPDATE_MOUSEOVER_UNIT=true,INSTANCE_ENCOUNTER_ENGAGE_UNIT=true}
local watching=false
local function watch()
 local need=progress.NeedsIdentity() or false
 if need==watching then return end
 watching=need
 for ev in pairs(identityEvents) do
  if need then listen(ev) elseif CPAPI.IsEventValid(ev) then driver:UnregisterEvent(ev) end
 end
end
local lifecycle={PLAYER_ENTERING_WORLD=true,PLAYER_LEAVING_WORLD=true,ZONE_CHANGED_NEW_AREA=true,
 UPDATE_INSTANCE_INFO=true,ENCOUNTER_START=true,BOSS_KILL=true,PLAYER_UNGHOST=true}
if progress then for ev in pairs(lifecycle) do if ev~='PLAYER_ENTERING_WORLD' then listen(ev) end end end
local function handle(e,...)
 if e=='PLAYER_LOGIN' then
  if ConsolePortExpedition and next(ConsolePortExpedition.goals or {}) then track(true) end
  return
 end
 if e=='TRAINER_SHOW' or e=='TRAINER_CLOSED' or e=='TRAINER_UPDATE' then
  local kind=Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Trainer
  if kind then guide.event(e=='TRAINER_CLOSED' and 'PLAYER_INTERACTION_MANAGER_FRAME_HIDE' or 'PLAYER_INTERACTION_MANAGER_FRAME_SHOW',kind) end
  return
 end
 if e=='PLAYER_INTERACTION_MANAGER_FRAME_SHOW' or e=='PLAYER_INTERACTION_MANAGER_FRAME_HIDE' or e=='MERCHANT_CLOSED' then
  guide.event(e,...);return
 elseif e=='PLAYER_ENTERING_WORLD' or e=='PLAYER_LEAVING_WORLD' or e=='ZONE_CHANGED_NEW_AREA' then guide.event(e) end
 if progress and (lifecycle[e] or identityEvents[e] or e=='ENCOUNTER_END') then
  local seeking=watching
  local fresh=true
  if e=='ENCOUNTER_END' then fresh=progress.Claim('goals',e,...)
  else progress.Event(e,...) end
  watch()
  if identityEvents[e] and not (seeking and not watching) then return end
  if (identityEvents[e] or e=='PLAYER_UNGHOST') and progress.RefreshMap then progress.RefreshMap() end
  if A.Changed and e~='PLAYER_LEAVING_WORLD' then A.Changed('Plan') end
  if not fresh then return end
 end
 if P.Invalidate then P.Invalidate(e) end
 if rebuild[e] then
  profile=nil
  if e=='SKILL_LINES_CHANGED' then
   if A.Changed then A.Changed('Armory') end
   if ConsolePortExpedition and next(ConsolePortExpedition.goals or {}) then track() end
   if A.Changed then A.Changed('Recipes') end
  elseif e=='PLAYER_LEVEL_UP' and A.Changed then A.Changed('Armory') end
  refreshPlan()
  return
 end
 if e=='UPDATE_FACTION' then observeStanding();if A.Changed then A.Changed('Recipes') end;refreshPlan();return end
 if e=='UNIT_AURA' or e=='PLAYER_ENTERING_WORLD' or e=='PLAYER_REGEN_ENABLED' then
  if not P.Buffs or auraPending or InCombatLockdown() then return end
  if e=='UNIT_AURA' then
   -- Registered only for player. The delta can be unreadable. The
   -- coalesced observer already takes its own current aura snapshot.
   local unit=...
   if CPAPI.Scrub(unit)~='player' then return end
  end
  auraPending=true
  RunNextFrame(function()
   auraPending=nil
   if InCombatLockdown() then return end
   if not pcall(P.Buffs) then note('worldBuff','failed','aura projection') end
  end)
  return
 end
 if e:find('^UNIT_SPELLCAST_') then return cast(e,...) end
 if e=='SKILL_LINES_CHANGED' then primed=nil end
 if e=='EJ_LOOT_DATA_RECIEVED' or e=='EJ_DIFFICULTY_UPDATE' then queueCapture();return end
 if e=='ITEM_DATA_LOAD_RESULT' then
  if waiting and not queued then queued=true;RunNextFrame(function() queued=nil;display() end) end
 elseif e=='ENCOUNTER_LOOT_RECEIVED' then loot(...)
 elseif e=='ENCOUNTER_END' then encounter(...)
 elseif e=='MERCHANT_SHOW' then merchant();observeStanding();guide.event(e)
 elseif refresh[e] then
  if e=='TRADE_SKILL_LIST_UPDATE' or e=='NEW_RECIPE_LEARNED' or e=='TRADE_SKILL_SHOW' or e=='TRADE_SKILL_DATA_SOURCE_CHANGED' then
   if recipesQueued then return end
   recipesQueued=true
   RunNextFrame(function()
    recipesQueued=nil
    P.Invalidate('TRADE_SKILL_LIST_UPDATE')
    local ok=pcall(profession)
   if not ok then note('adventureRecipes','failed','refresh') end
    if A.Changed then A.Changed('Recipes');A.Changed('Plan') end
    if ConsolePortExpedition and next(ConsolePortExpedition.goals or {}) then track() end
   end)
   return
  end
  if ConsolePortExpedition and next(ConsolePortExpedition.goals or {}) then track() end
 end
end
driver:SetScript('OnEvent',function(_,event,...)
 local ok,why=pcall(handle,event,...)
 if not ok then
  local value=CPAPI.Scrub(why)
  local location=type(value)=='string' and value:match('Expedition%.lua:(%d+):')
  note('adventurePlan','failed',event,tonumber(location),'observer failed')
 end
end)
listen('PLAYER_LOGIN');listen('PLAYER_ENTERING_WORLD');listen('UPDATE_FACTION')
for e in pairs(refresh) do listen(e) end
if C_TradeSkillUI and C_TradeSkillUI.GetRemainingRecasts and driver.RegisterUnitEvent then
 for _,key in ipairs({'START','STOP','INTERRUPTED','FAILED','DELAYED'}) do
  local e='UNIT_SPELLCAST_'..key
  if CPAPI.IsEventValid(e) then driver:RegisterUnitEvent(e,'player') end
 end
end
for _,e in ipairs({'ENCOUNTER_LOOT_RECEIVED','ENCOUNTER_END','MERCHANT_SHOW','PLAYER_INTERACTION_MANAGER_FRAME_SHOW','PLAYER_INTERACTION_MANAGER_FRAME_HIDE','MERCHANT_CLOSED','TRAINER_SHOW','TRAINER_CLOSED','TRAINER_UPDATE'}) do listen(e) end
if (EJ_GetCurrentInstance or CPAPI.IsRetailVersion) and C_EncounterJournal then listen('EJ_LOOT_DATA_RECIEVED');listen('EJ_DIFFICULTY_UPDATE') end
if QuestInfo_Display and hooksecurefunc then hooksecurefunc('QuestInfo_Display',display) end

-- A personal aura receipt
-- establishes neither a server-wide schedule nor the player's current layer.
if CPAPI.IsCamelotVersion then
 local groups={
  {"Rallying Cry of the Dragonslayer","Faction capitals",22888},
  {"Might of Stormwind","Faction capitals",460939},
  {"Warchief's Blessing","Faction capitals",16609},
  {"Songflower Serenade","Felwood",15366},
  {"Fengus' Ferocity","Dire Maul North",22817},
  {"Mol'dar's Moxie","Dire Maul North",22818},
  {"Slip'kik's Savvy","Dire Maul North",22820},
  {"Sayge's Dark Fortune","Darkmoon Faire",23768,23769,23767,23766,23738,23737,23735,23736},
 }
 local cities={Alliance={1453,1455,1457},Horde={1454,1456,1458}}
 local function locations(g)
  local side=read(UnitFactionGroup,'player')
  if g==groups[2] and side=='Horde' or g==groups[3] and side=='Alliance' then return false end
  if g==groups[1] or g==groups[2] or g==groups[3] then
   return cities[side],g==groups[1] and 'Onyxia head turn-in • receive in a capital' or 'Rend head turn-in • receive in a capital'
  end
  if g==groups[4] then return {1448},'Cleansed Songflower • verify the flower locally' end
  if g~=groups[8] then return {1444},'Dire Maul North • tribute run required' end
  return nil,'Verify the active Faire location'
 end
 local warning,deadline
 local known={}
 local function alert(t,nextTime)
  if deadline==nextTime then return end
  if warning then warning:Cancel();warning=nil end
  deadline=nextTime
  if not nextTime or not C_Timer or not C_Timer.NewTimer then return end
  warning=C_Timer.NewTimer(math.max(1,nextTime-time()),function()
   if deadline~=nextTime or t~=ConsolePortExpedition then return end
   deadline=nil;warning=nil
   if not InCombatLockdown() and not pcall(P.Buffs) then note('worldBuff','failed','alert read') end
  end)
 end
 if driver.RegisterUnitEvent and C_UnitAuras and C_UnitAuras.GetUnitAuras and CPAPI.IsEventValid('UNIT_AURA') then
  driver:RegisterUnitEvent('UNIT_AURA','player')
  listen('PLAYER_REGEN_ENABLED')
 end
 function P.Buffs(add)
  local t=data()
  if not t then return end
  local seen,nextTime={}
  local locale=GetLocale()
  local english=locale=='enUS' or locale=='enGB'
  for _,g in ipairs(groups) do
   for i=3,#g do
    local name=not g.resolved and read(C_Spell and C_Spell.GetSpellName,g[i])
    if name and (not english or name:find(g[1],1,true)==1) then known[name]=g end
   end
   if english then known[g[1]]=g;g.resolved=true end
  end
  local list=read(C_UnitAuras and C_UnitAuras.GetUnitAuras,'player','HELPFUL')
  local complete=list~=nil and not InCombatLockdown()
  for _,a in ipairs(list or {}) do
   local name=CPAPI.Scrub(a.name)
   if not name then complete=false
   else
    local g=known[name] or english and name:find("^Sayge's Dark Fortune") and groups[8]
    if g then seen[g]=a end
   end
  end
  t.buffs=t.buffs or {}
  for _,g in ipairs(groups) do
   local a=seen[g]
   local label=a and CPAPI.Scrub(a.name) or g[1]
   local state=complete and english and 'Missing' or 'Unknown'
   if a then
    local expires=CPAPI.Scrub(a.expirationTime)
    local id=CPAPI.Scrub(a.spellId)
    local left=expires and expires>0 and math.ceil(expires-GetTime())
    state=left and left>=0 and ('%dm %02ds'):format(math.floor(left/60),left%60) or 'Active'
    if id then
     local endAt=left and time()+left
     local prev=t.buffs[g[1]]
     if not prev or prev.id~=id or endAt and math.abs(endAt-(prev.finish or 0))>3 then
      local visits=prev and prev.history or {}
      if prev and not next(visits) then visits[1]=prev.at end
      if #visits>=8 then table.remove(visits,1) end
      visits[#visits+1]=time()
      t.buffs[g[1]]={at=time(),id=id,finish=endAt,count=(prev and prev.count or 0)+1,history=visits}
      note('worldBuff','observed',id,left,'personal aura only')
     end
     local saved=t.buffs[g[1]]
     if t.buffLead and endAt and left>0 and not saved.warned and not InCombatLockdown() then
      if left>t.buffLead then
       nextTime=math.min(nextTime or endAt,endAt-t.buffLead)
      elseif A.BuffNotice then
       saved.warned=true
       local ok=pcall(A.BuffNotice,label,state)
       note('worldBuff',ok and 'requested' or 'failed',id,left,'expiry reminder')
      end
     end
    end
   end
   local prev=t.buffs[g[1]]
   if add then
   local manual=t.buffNotes and t.buffNotes[g[3]]
   local function correct()
    if data()~=t or InCombatLockdown() then return end
    t.buffNotes=t.buffNotes or {}
    if t.buffNotes[g[3]]~=manual then return end
    local nextValue=not manual and time() or nil
    t.buffNotes[g[3]]=nextValue
    note('worldBuff',t.buffNotes[g[3]]==nextValue and 'observed' or 'mismatch',g[3],nextValue,'manual note only')
    if A.Changed then A.Changed('Adventure');A.Changed('Plan') end
   end
   local maps,rule=locations(g)
   if maps~=false then add({name=label,manual=manual,correct=correct,buffMaps=maps,acquire=rule,activeAura=a~=nil,
    source=g[2]..' • '..state..' • '..rule..' • world availability unknown'..(prev and ' • seen '..date('%b %d %H:%M',prev.at) or ''),state=state,
    category='World Buffs',key='buff:'..g[3],icon=a and CPAPI.Scrub(a.icon) or read(C_Spell and C_Spell.GetSpellTexture,prev and prev.id or g[3]) or read(C_Spell and C_Spell.GetSpellTexture,g[3]),inspect=true,visits=prev and prev.count,at=prev and prev.at}) end end
  end
  if complete then alert(t,nextTime) end
 end
 function P.Reminder(toggle)
  local t=data()
  if not t then return end
  if toggle then
   t.buffLead=({[0]=60,[60]=300,[300]=600})[t.buffLead or 0]
   P.Buffs()
   if A.Changed then A.Changed('Adventure') end
  end
  return t.buffLead and t.buffLead/60 ..' min' or 'Off'
 end
end
