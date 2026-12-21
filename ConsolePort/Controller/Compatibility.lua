-- Register only observed interactive HUD families. Permanent HUD widgets must
-- never enter the modal cursor stack, which would take over ordinary gameplay.
local ids = {}
for id in ([[Questie Spoken Plumber DBM-Core BigWigs HandyNotes DungeonJournal
 Auctionator Leatrix_Maps Leatrix_Plus Altoholic RXPGuides ZygorGuidesViewer
 TradeSkillMaster MythicDungeonTools MRT LayerSwap WeakAuras]]):gmatch('%S+') do ids[id] = id end
ids.ForeverDungeonJournal = 'DungeonJournal'
ids['DBM-GUI']='DBM-Core'
ids.BigWigs_Options='BigWigs'
ids.WeakAurasOptions='WeakAuras'
ids.MythicDungeonTools_UI='MythicDungeonTools'
local roots = {
 Questie = {'Questie_BaseFrame'};
 RXPGuides = {'RXPFrame'};
 Plumber = {'PlumberLootWindow'};
 Spoken = {'SpokenPlayerFrame','SpokenMinimalPlayerFrame','SpokenDialogueUIPlayerFrame',
           'SpokenMinimalPlayerMenu','SpokenMinimapMenu'};
}
local pointerRoots = {}
CPAPI.CompatibilityPointerRoots = pointerRoots
local seen, loadedTargets = {}, {}
local prefixes={}
local aliases={["DBM-Core"]="DBM",Leatrix_Maps="LeaMaps",Leatrix_Plus="LeaPlus",MythicDungeonTools="MDT"}
local hookedGUI
local function watchManagedWindows()
 local gui=LibStub and LibStub('AceGUI-3.0',true)
 if not gui or gui==hookedGUI or type(gui.RegisterAsContainer)~='function' then return end
 hookedGUI=gui
 hooksecurefunc(gui,'RegisterAsContainer',function(_,widget)
  if widget.type~='Frame' and widget.type~='Window' then return end
  local frame=widget.frame
  if not frame or frame:IsForbidden() then return end
  local function acquire()
   local stack=ConsolePortUIStackHandler
   if stack and stack.ObserveAddonWindow then stack:ObserveAddonWindow(frame) end
  end
  frame:HookScript('OnShow',acquire)
  CPAPI.Next(acquire)
 end)
end
local questieActivated
local function activateQuestie()
 if questieActivated then return end
 questieActivated=true
 CPAPI.JournalInterfaceState("Questie","initialization","ready")
 local function activate(id,start,eligible)
  local function report(stage,value) CPAPI.JournalInterfaceState(id,stage,value) end
  if C_AddOns.IsAddOnLoaded(id) or ((C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist(id) or select(1,C_AddOns.GetAddOnInfo(id))==id) and
    (C_AddOns.GetAddOnEnableState(id,UnitGUID('player')) or 0)>0) then
   report('activation','standalone owns feature');return
  end
  if not eligible then report('activation','unsupported Questie interfaces');return end
  local ok,err=pcall(start,report)
  if not ok then report('activation','initialization failed');geterrorhandler()(err) end
 end
 local api=Questie and Questie.API
 local modules=QuestieLoader and QuestieLoader._modules
 local q=modules and modules.QuestieQuest
 activate('QuestieAutoHide',CPAPI.StartQuestieAutoHide,q and type(q.HideQuest)=='function' and type(q.UnhideQuest)=='function'
  and Questie.db and Questie.db.char and type(Questie.db.char.hidden)=='table' and api and type(api.RegisterForQuestUpdates)=='function'
  and api.Enums and api.Enums.QuestUpdateTriggerReason and api.Enums.QuestUpdateTriggerReason.QUEST_ABANDONED)
 activate('QuestieDungeonIcons',CPAPI.StartQuestieDungeonIcons,modules and modules.QuestieDB and modules.QuestieMap and modules.QuestieFrame)
end
local function startQuestie()
 local api=Questie and Questie.API
 if api and api.isReady then activateQuestie()
 elseif api and type(api.RegisterOnReady)=='function' then
  CPAPI.JournalInterfaceState('Questie','initialization','waiting for readiness')
  api.RegisterOnReady(activateQuestie)
 else CPAPI.JournalInterfaceState('Questie','initialization','readiness unavailable') end
end
-- LayerSwap 1.14.84: only its published binding and slash commands own operations.
-- The two draggable mini buttons remain HUD roots, never permanent cursor panels.
local _, database = ...
local observer = CreateFrame('Frame')
local function enableLayers()
 if not CPAPI.IsCamelotVersion then return end
 local function note(key,stage,action,result,detail)
  if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(key,stage,action,result,detail) end
 end
 local function available()
  return C_AddOns.IsAddOnLoaded('LayerSwap') and type(LayerSwap_PanelKey)=='function'
   and type(LayerSwap_SwapKey)=='function' and SlashCmdList and type(SlashCmdList.LAYERSWAP)=='function'
 end
 if not available() then note('layerSwap','unavailable','Forever','incompatible interface');return end
 local api={Available=available}
 local actions={
  {'panel','Layer Swap panel','INV_Misc_Map_01'},
  {'swap','Request layer swap','Spell_Arcane_Blink'},
  {'stop','Stop asking for a swap','Spell_ChargeNegative'},
  {'host','Toggle hosting','INV_BannerPVP_02'},
  {'status','Show swap status','INV_Misc_Note_01'},
  {'mini','Toggle floating bar','INV_Misc_Spyglass_03'},
  {'guild','Request guild swap','INV_Shirt_GuildTabard_01'},
 }
 local commands={}
 api.entries={}
 for i,row in ipairs(actions) do
  commands[row[1]]=true
  api.entries[i]={type='custom',layerSwap=row[1],label=row[2],image='Interface\\Icons\\'..row[3]}
 end
 local panels={'LayerSwapPanel','LayerSwapMenu','LayerSwapSettingsMenu','LayerSwapOptions','LayerSwapBackBox'}
 roots.LayerSwap={'LayerSwapMini','LayerSwapMiniLogo','LibDBIcon10_LayerSwap',unpack(panels)}
 local function safe(f) return f and not f:IsForbidden() and not f:IsProtected() end
 local function shown(f) return safe(f) and f:IsVisible() or false end
 local function state()
  return (shown(LayerSwapPanel) and 'panel ' or '')..(shown(LayerSwapMenu) and 'menu ' or '')..
   (shown(LayerSwapMini) and 'mini' or 'mini hidden')
 end
 local watching={}
 local queued
 local function register()
  queued=nil
  local stack=ConsolePortUIStackHandler
  local cursor=database and database.Cursor
  for _,id in ipairs(panels) do
   local f=_G[id]
   if stack and stack.ObserveAddonWindow and safe(f) and not watching[f] then
    watching[f]=true
    stack:ObserveAddonWindow(f)
    local function changed()
     local visible=shown(f)
     note('layerPanel',visible and 'shown' or 'hidden',id,state())
     CPAPI.Next(function()
      local node=cursor and cursor.GetCurrentNode and cursor:GetCurrentNode()
      local focus=node and not node:IsForbidden() and node:IsVisible() and stack.GetVisibleOwner and stack:GetVisibleOwner(node)
      note('layerPanel','focus check',id,focus==f and 'inside' or focus and 'other visible window' or 'no visible focus',
       shown(f) and 'open' or 'closed')
     end)
    end
    f:HookScript('OnShow',changed)
    f:HookScript('OnHide',changed)
    if shown(f) then changed() end
   end
  end
  for _,f in pairs({LayerSwapMini,LayerSwapMiniLogo}) do
   if safe(f) then CPAPI.ObserveCompatibilityControl('LayerSwap',f) end
  end
 end
 function api.Refresh()
  if not queued then queued=true;CPAPI.Next(register) end
 end
 local ticket
 local function logRows()
  return type(LayerSwapDB)=='table' and type(LayerSwapDB.log)=='table' and LayerSwapDB.log
 end
 -- Never infer a swap from group membership, a pending request, or an invitation.
 -- Match only a fresh host/guest receipt for this two-person party. No names
 -- are copied into the Journal or retained after the event.
 function api.SwapParty(joined,stamp)
  local rows=logRows()
  if not rows then return false end
  local left
  for i=#rows,math.max(1,#rows-31),-1 do
   local e=rows[i]
   if type(e)=='table' and type(e.g)=='number' and e.g<=stamp and stamp-e.g<10 then
    if joined and stamp-e.g<.02 and (e.kind=='joinedHost' or e.kind=='joined') and GetNumGroupMembers()==2 and not IsInRaid() then
     local member=CPAPI.Scrub(UnitName('party1'))
     if member and e.a==member then
      if e.kind=='joined' and CPAPI.Scrub(UnitIsGroupLeader('player')) then return true end
      local book=LayerSwapDB.book
      local host=type(book)=='table' and book[member]
      if type(host)=='table' and type(host.hAt)=='number' and time()-host.hAt>=0 and time()-host.hAt<=60
       and CPAPI.Scrub(UnitIsGroupLeader('party1')) then return true end
     end
    elseif not joined then
     if e.kind=='joinedHost' or e.kind=='joined' then return false end
     if e.kind=='left' and stamp-e.g<.02 then left=true end
     if left and e.kind=='autoLeave' and e.c=='moved' then return true end
    end
   end
  end
  return false
 end
 local function finish(result)
  if not ticket then return end
  note('layerSwap',result=='request rejected or dropped' and 'rejected' or 'observation',ticket.action,result,'addon evidence only')
  ticket.timer:Cancel()
  ticket=nil
  observer:UnregisterEvent('GROUP_ROSTER_UPDATE')
  observer:UnregisterEvent('PLAYER_TARGET_CHANGED')
  observer:UnregisterEvent('PLAYER_ENTERING_WORLD')
 end
 function api.Observe()
  if not ticket then return end
  local rows=logRows()
  if not rows or #rows<ticket.mark then return finish('history unavailable') end
  for i=math.max(ticket.mark+1,#rows-31),#rows do
   local e=rows[i]
   if type(e)=='table' then
    if e.kind=='swapped' then return finish('addon observed layer change, attribution unverified') end
    if e.kind=='ask' then
     if e.a=='not asked' or e.a=='refused by the realm' or e.a=='dropped' then
      return finish('request rejected or dropped')
     elseif e.a=='sent' or e.a=='sent by you' or e.a=='sent in guild' then
      ticket.sent=true
    note('layerSwap','request',ticket.action,'sent, change unverified')
     end
    end
   end
  end
  ticket.mark=#rows
 end
 -- A layer request justifies showing the next invitation for review.
 -- It never authenticates the inviter or authorizes acceptance.
 function api.OfferPending()
  if not ticket or ticket.offered then return end
  api.Observe()
  if ticket and ticket.sent then ticket.offered=true;return true end
 end
 local function request(action)
  finish('superseded, unverified')
  local rows=logRows()
  if not rows then return end
  ticket={mark=#rows,action=action}
  observer:RegisterEvent('GROUP_ROSTER_UPDATE')
  observer:RegisterEvent('PLAYER_TARGET_CHANGED')
  observer:RegisterEvent('PLAYER_ENTERING_WORLD')
  ticket.timer=C_Timer.NewTimer(90,function() api.Observe();finish('no verified change') end)
 end
 function api.Widget(frame,edge,button)
  note('layerWidget',edge,frame:GetName() or 'control',button,state())
  if edge=='down' and button=='LeftButton' and not ticket and
   (frame==LayerSwapPanelSwapButton or (frame==LayerSwapMiniLogo and LayerSwapDB and LayerSwapDB.miniSwap~=false)) then
   request('widget intent')
  end
  if edge=='click' then api.Refresh();api.Observe() end
 end
 function api.Run(action)
  if not commands[action] or not available() or InCombatLockdown() then
   note('layerAction','restricted',action,InCombatLockdown() and 'combat' or 'unsupported')
   if UIErrorsFrame then UIErrorsFrame:AddMessage('Layer Swap unavailable or in combat.',1,.65,0) end
   return false
  end
  local initial=state()
  note('layerAction','input',action,initial)
  if action=='swap' or action=='guild' then request(action) end
  local ok,err
  if action=='panel' then ok,err=pcall(LayerSwap_PanelKey)
  else ok,err=pcall(SlashCmdList.LAYERSWAP,action) end
  if not ok then
   finish('interrupted')
   note('layerAction','rejected',action,'handler error')
   geterrorhandler()(err)
   return false
  end
  api.Refresh()
  api.Observe()
  if action=='stop' then finish('stop dispatched, result unverified') end
  local result=state()
  if action=='host' and type(LayerSwapDB)=='table' then
   result=LayerSwapDB.hosting==false and 'hosting preference off' or 'hosting preference on or default'
  end
  note('layerAction','dispatched',action,result,initial)
  return true
 end
 CPAPI.LayerSwap=api
 if hooksecurefunc then
  hooksecurefunc('LayerSwap_PanelKey',api.Refresh)
  hooksecurefunc('LayerSwap_SwapKey',api.Refresh)
 end
 note('layerSwap','ready','Forever','public interfaces available')
 api.Refresh()
 if database and database.TriggerEvent then database:TriggerEvent('OnLayerSwapReady') end
end
local function loaded(id)
 local key = ids[id]
 if not key or seen[id] then return end
 seen[id],loadedTargets[key] = true,true
 if id=="Questie" then startQuestie() end
 if id=="LayerSwap" then enableLayers() end
 watchManagedWindows()
 prefixes[aliases[id] or id]=key
 for _, name in ipairs(roots[key] or {}) do pointerRoots[name] = key end
 CPAPI.JournalInterfaceState(key,'availability','loaded')
 if id~=key and id~='ForeverDungeonJournal' then return end
 CPAPI.JournalInterfaceState(key,'package',id)
 CPAPI.JournalInterfaceState(key,'packageVersion',C_AddOns.GetAddOnMetadata(id,'Version') or 'unknown')
end
observer:RegisterEvent('PLAYER_LOGIN')
observer:RegisterEvent('ADDON_LOADED')
observer:SetScript('OnEvent',function(_,event,id)
 if event~='PLAYER_LOGIN' and event~='ADDON_LOADED' then
  if CPAPI.LayerSwap then CPAPI.LayerSwap.Observe();CPAPI.LayerSwap.Refresh() end
  return
 end
 if event=='ADDON_LOADED' then
  if ids[id] and IsLoggedIn() then loaded(id) end
  return
 end
 local count=C_AddOns.GetNumAddOns or GetNumAddOns
 local info=C_AddOns.GetAddOnInfo or GetAddOnInfo
 if not count or not info then CPAPI.JournalInterfaceState("catalog","availability","enumeration unavailable");return end
 local present = {}
 for i=1,count() do
  local name = info(i)
  if ids[name] then
   present[ids[name]]=true
   if C_AddOns.IsAddOnLoaded(name) then loaded(name)
   elseif not loadedTargets[ids[name]] then CPAPI.JournalInterfaceState(ids[name],'availability','installed, unloaded') end
  end
 end
 for id,key in pairs(ids) do
  if id==key and not present[key] then CPAPI.JournalInterfaceState(key,'availability','absent') end
 end
 observer:UnregisterEvent('PLAYER_LOGIN')
end)

-- Observe public widget state only. A received click alone cannot confirm
-- playback, a transaction, tracking, or another addon's private operation.
local watched = setmetatable({}, {__mode='k'})
function CPAPI.ObserveCompatibilityControl(id,node)
 if not id or not node or watched[node] or node:IsForbidden() or node:IsProtected() then return end
 if not node:IsObjectType('Button') or not node:GetScript('OnClick') then return end
 watched[node]=true
 local layer=id=='LayerSwap' and CPAPI.LayerSwap
 if layer and node:GetScript('OnDragStart') then
  node:HookScript('OnDragStart',function(f) layer.Widget(f,'drag','start') end)
  node:HookScript('OnDragStop',function(f) layer.Widget(f,'drag','stop') end)
 end
 local prior, hadPress
 node:HookScript('OnMouseDown',function(self,button)
  if layer then layer.Widget(self,'down',button) end
  hadPress=true
  prior=self.GetChecked and CPAPI.Scrub(self:GetChecked())
  CPAPI.JournalInterfaceState(id,'activation','press observed')
 end)
 node:HookScript('OnClick',function(self,button)
  if layer then layer.Widget(self,'click',button) end
  local now=self.GetChecked and CPAPI.Scrub(self:GetChecked())
  local changed=hadPress and type(prior)=='boolean' and type(now)=='boolean' and now~=prior
  prior,hadPress=nil,nil
  CPAPI.JournalInterfaceState(id,'activation',changed and 'checked state changed' or 'click received, outcome unverified')
 end)
end

function CPAPI.CompatibilityFocus(node)
 if not next(seen) then return end
 local frame=node
 while frame and frame~=UIParent and not frame:IsForbidden() do
  local name=CPAPI.Scrub(frame:GetName())
  if name then
   for prefix,id in pairs(prefixes) do
    if name:sub(1,#prefix)==prefix then
     CPAPI.JournalInterfaceState(id,'navigation','cursor focus acquired')
     if node:IsProtected() then
      CPAPI.JournalInterfaceState(id,'control','protected, outcome unverified')
     elseif node:IsObjectType('Button') and not node:GetScript('OnClick') then
      CPAPI.JournalInterfaceState(id,'control','no click handler observed')
     end
     CPAPI.ObserveCompatibilityControl(id,node)
     return id
    end
   end
  end
  frame=frame:GetParent()
 end
end
