if not CPAPI.IsRetailVersion and not CPAPI.IsCamelotVersion then return end
local env, db = CPAPI.GetEnv(...)
local frame
local health = CPAPI.JournalHealth
local function mark(id,...) if health then health.Attempt(id,...) end end
local function enabled(key)
 if key:match('^skipService') or key=='manualComparison' or key=='travelTimers' then return db(key) end
	return (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures[key]) and db(key)
end

-- Service gossip uses the existing dialogue owner. The master control only
-- writes the individual settings when explicitly clicked in Settings.
local kinds={'Vendor','Banker','Trainer','TaxiNode','Auctioneer','StableMaster','GuildBanker','GuildTabardVendor','BattleMaster'}
local icons={[132060]=1,[132050]=2,[132058]=3,[132057]=4,[528409]=5,[132056]=8,[132051]=9}
local nativeTypes={'Vendor','Banker','Trainer','Taxinode','Auctioneer','Stablemaster','GuildBanker','GuildTabardVendor','Battlemaster'}
local updating,anyService,pending,optionLock
local function report(phase,expected,observed,detail)
 if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('serviceGossip',phase,expected,observed,detail) end
end
local serviceMask
local function updateServices(want)
 if updating then return end
 local all,mask=true,0
 anyService=false
 for i,key in ipairs(kinds) do
  if db('skipService'..key) then anyService=true;mask=mask+2^(i-1) else all=false end
 end
 if not not db('skipServiceAll')~=all then db('Settings/skipServiceAll',all) end
 if serviceMask~=mask or want~=nil then
  local expected=want==nil and mask or (want and 511 or 0)
  local ok=mask==expected and (not not db('skipServiceAll'))==all
  if CPAPI.JournalCheckpoint then
   pcall(CPAPI.JournalCheckpoint,'servicePrefs',ok and 'observed' or 'mismatch',expected,mask,
    want~=nil and 'All readback' or serviceMask and 'service change' or 'initial readback')
  end
  serviceMask=mask
 end
end
function CPAPI.SetAllServices(value)
 if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,'servicePrefs','attempt','All',value) end
 updating=true
 for _,key in ipairs(kinds) do db('Settings/skipService'..key,value) end
 updating=nil
 updateServices(value)
 if CPAPI.SyncServiceEvents then CPAPI.SyncServiceEvents() end
end
-- DB2 GossipNPCOption.GossipIndex 71427 / 71423, dedicated stable and guild service rows only.
local guildOrStable=CPAPI.IsCamelotVersion and {[96795]=6,[97653]=6,[98194]=6,[98694]=6,[125095]=6,[143611]=6,[143802]=6} or {[31653]=6,[31938]=6,[32693]=6,[34336]=6,[34632]=6,[35516]=6,[35762]=6,[36086]=6,[36256]=6,[36266]=6,[36378]=6,[36420]=6,[36421]=6,[36803]=6,[37314]=6,[38800]=6,[40221]=6,[43099]=6,[44940]=6,[44942]=7,[47840]=6,[53962]=6,[31191]=6,[32606]=6,[33650]=6,[35183]=6,[36816]=6,[39494]=6,[40816]=6,[40819]=6,[40822]=6,[40825]=6,[40828]=6,[41042]=6,[41278]=6,[41341]=6,[41592]=6,[41610]=6,[41825]=6,[42738]=6,[43001]=6,[43128]=6,[43544]=6,[44963]=6,[47782]=6,[48011]=6,[48034]=6,[48407]=6,[48568]=6,[49477]=6,[49523]=6,[49528]=6,[49530]=6,[50625]=6,[51753]=6,[52666]=6,[53355]=6,[53950]=6,[54427]=6,[55229]=6,[104166]=6,[104175]=6,[54984]=6,[55628]=6,[56146]=6,[107383]=6,[107785]=6,[107786]=6,[107993]=7,[122710]=6,[131399]=6,[133307]=6,[135642]=6,[137132]=6,[141659]=6}
local function identify(o)
 local icon=icons[o.icon]
 local t=o.gossipNpcOption
 local e=Enum and Enum.GossipNpcOption
 if t and e then
  for i,v in ipairs(nativeTypes) do
   if e[v]==t then return (not icon or icon==i or i==7 and icon==2) and kinds[i] or nil end
  end
  return
 end
 if o.overrideIconID and o.overrideIconID~=0 and o.overrideIconID~=o.icon then return end
 local special=o.gossipOptionID and guildOrStable[o.gossipOptionID]
 if special and (not icon or special==7 and icon==2) then return kinds[special] end
 return kinds[icon]
end
function CPAPI.ServiceOnly(key)
 return pending and pending.key==key and GetTime()-pending.start<=5
end
-- A gossip request owns selection only. Wait for the real merchant event and visible buy tab.
function CPAPI.MerchantWindowReady()
 if not CPAPI.IsMerchantAvailable or not MerchantFrame or not MerchantFrame:IsShown() then return false end
 if pending and pending.key=='Vendor' then
  if not pending.observed then report('observed','Vendor','MERCHANT_SHOW','merchant visit') end
  pending=nil
 end
 return true
end
local function receipt(id)
 if not pending or not Enum.PlayerInteractionType then return end
 local key=pending.key
 local n=Enum.PlayerInteractionType
 if id and (id==n[key] or key=='Vendor' and id==n.Merchant) then
  pending.observed=true
  report('observed',key,id,'native interaction opened')
 end
end
local function service(api,npc)
 if not api or not api.GetOptions then return end
 local opts=api.GetOptions()
 if not opts or not opts[1] then return end
 local key=identify(opts[1])
 if opts[2] and (key or anyService) then report('preserved','one choice',#opts,'ambiguous');return true end
 local o=opts[1]
 if not key then
  if anyService and (o.icon~=132053 or o.overrideIconID and o.overrideIconID~=0 or o.gossipNpcOption and o.gossipNpcOption~=0) then
   report('unverified','service',CPAPI.Scrub(o.icon),'unknown or override');return true
  end
  return
 end
 if not db('skipService'..key) or not npc or InCombatLockdown() then return true end
 if pending and pending.npc~=npc then pending=nil end
 if pending and pending.key==key and (key=='Banker' or key=='Vendor') and optionLock==nil then
  -- A new conversation can start before the old observation window expires.
  if not pending.observed then report('unverified',key,'previous visit ended') end
  pending=nil
 end
 if pending or optionLock==npc then return true end
 local active=api.GetActiveQuests and api.GetActiveQuests()
 local total=api.GetNumActiveQuests and api.GetNumActiveQuests()
 if not active or not total or total~=#active or not api.GetNumAvailableQuests or api.GetNumAvailableQuests()~=0 then
  report('preserved',key,'quest or incomplete data');return true
 end
 for _,q in ipairs(active) do
  if q.isComplete~=false then report('preserved',key,'complete or unknown quest');return true end
 end
 if o.status~=Enum.GossipOptionStatus.Available or (o.spellID and o.spellID~=0) or o.failureDescription and o.failureDescription~=''
  or next(o.rewards or {}) or o.cost and o.cost~=0 or o.confirmation or o.flags and o.flags~=0 then
  report('preserved',key,'unavailable or restricted');return true
 end
 local fn,id
 if o.gossipOptionID and api.SelectOption then fn,id=api.SelectOption,o.gossipOptionID
 else fn,id=api.SelectOptionByIndex,o.orderIndex end
 if not fn or not id then report('unverified',key,'no native selection');return true end
 local op={key=key,npc=npc,start=GetTime()}
 pending,optionLock=op,npc
 report('attempt',key,id,'sole option')
 local ok,result=pcall(fn,id)
 if not ok or result==false then
  pending=nil;report('rejected',key,id,'native selection');return true
 end
 C_Timer.After(5,function()
  if pending==op then
   if not op.observed then report('incomplete',key,id,'no matching interaction observed') end
   pending=nil
  end
 end)
 return true
end

-- Per-visit ownership. Do not mix a repair debit with pending vendor proceeds.
local repairVisit
local function receiptNote(operation,state,detail,value)
	if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,operation,state,detail,value) end
end
local function damage()
	if not GetInventoryItemDurability then return end
	local missing,observed=0,false
	for i=1,19 do
		local current,maximum=GetInventoryItemDurability(i)
		if current and maximum then missing=missing+maximum-current; observed=true end
	end
	return observed and missing or nil
end
local function checkRepair()
	local v=repairVisit
	if not v or v.done or InCombatLockdown() or CPAPI.ServiceOnly('Vendor') then return end
	if not MerchantFrame or not MerchantFrame:IsShown() or MerchantFrame.selectedTab and MerchantFrame.selectedTab~=1 then return end
 if InRepairMode and InRepairMode() then return end
	if CPAPI.MerchantSalePending and CPAPI.MerchantSalePending() then return end
	if not (enabled('retailGuildRepair') or enabled('retailPersonalRepair')) then return end
 if not CanMerchantRepair() then
  if not v.reason then v.reason='no repair service';receiptNote('repair','ineligible',v.reason) end
  return
 end
	local cost,possible=GetRepairAllCost()
	if v.sent then
		local now=damage()
		if cost==0 and now and v.before and now<v.before then
			v.done=true
			local paid=not v.guild and v.balance-GetMoney()==v.cost
			receiptNote('repair','observed',paid and 'durability and debit' or 'durability improved, payer unverified',v.cost)
		end
		return
	end
	if not possible or not cost or cost<=0 then
  local reason=cost==0 and 'no repair cost' or 'cost unavailable'
  if v.reason~=reason then v.reason=reason;receiptNote('repair','ineligible',reason,cost) end
  return
 end
	local guild=false
	if enabled('retailGuildRepair') and CanGuildBankRepair and CanGuildBankRepair() then
		local limit=GetGuildBankWithdrawMoney()
		guild=limit and (limit==-1 or limit>=cost) and (GetGuildBankMoney() or 0)>=cost or false
	end
	if not guild and (not enabled('retailPersonalRepair') or GetMoney()<cost) then
		if v.reason~='funds or payer' then v.reason='funds or payer';receiptNote('repair','ineligible',v.reason,cost) end;return
	end
	v.sent,v.before,v.balance,v.cost,v.guild=true,damage(),GetMoney(),cost,guild
	mark('repair')
	local diary=env and env.Adventure and env.Adventure.Chronicle
	if not guild and diary and diary.PersonalRepair then pcall(diary.PersonalRepair,cost) end
	receiptNote('repair','requested',guild and 'guild' or 'personal',cost)
	local ok,result=pcall(RepairAllItems,guild)
	if not ok or result==false then v.done=true;receiptNote('repair','rejected','native repair')
 else RunNextFrame(function() if repairVisit==v and not v.done then checkRepair() end end) end
end
CPAPI.AfterMerchantSale=checkRepair
local function merchant()
	if repairVisit then return end
	local visit={}
	repairVisit=visit
	RunNextFrame(function() if visit==repairVisit then checkRepair() end end)
end
local function merchantClosed()
	if repairVisit and not repairVisit.done then
  if repairVisit.sent then receiptNote('repair','unverified','visit ended')
  elseif not repairVisit.reason then receiptNote('repair','unverified','closed before readiness') end
 end
	repairVisit=nil
end

local function safeQuest()
	return GetNumQuestItems and GetNumQuestItems() == 0
		and GetNumQuestCurrencies and GetNumQuestCurrencies() == 0 and GetQuestMoneyToGet and GetQuestMoneyToGet() == 0
end
local dialogueUnit, dialogueTime, visited, dialogueSteps
local gossipTicket
local function gossip(completedOnly)
	if IsShiftKeyDown() then
		if anyService then report('preserved','dialogue','Shift') end
		return
	end
	local api = C_GossipInfo
	local npc = CPAPI.Scrub(UnitGUID('npc'))
	local now = GetTime()
	if npc ~= dialogueUnit or not dialogueTime or now - dialogueTime > 8 then
		dialogueUnit, visited, dialogueSteps = npc, {}, 0
	end
	dialogueTime = now
	if not completedOnly and (db('skipServiceBanker') or db('skipServiceVendor')) and api and api.GetOptions then
  local opts=api.GetOptions()
  local kind=opts and opts[1] and identify(opts[1])
  -- An NPC can have quests and no service choices at all.
  if (not opts or not opts[1]) and enabled('retailQuestTurnIn') and api.GetActiveQuests then
   for _,quest in ipairs(api.GetActiveQuests() or {}) do
    if quest.isComplete and quest.questID and not visited[quest.questID] then
     gossipTicket=nil
     return gossip(true)
    end
   end
  end
  if not opts or not opts[1] or (kind=='Banker' or kind=='Vendor') and (not npc or opts[1].status==nil or not api.GetActiveQuests or not api.GetActiveQuests()
   or api.GetNumActiveQuests and api.GetNumActiveQuests()==nil or api.GetNumAvailableQuests and api.GetNumAvailableQuests()==nil) then
   report('waiting',kind or 'service','gossip initialization')
   if not gossipTicket then
    local ticket={}
    gossipTicket=ticket
    RunNextFrame(function()
     if gossipTicket~=ticket then return end
     gossipTicket=nil
     if InCombatLockdown() or IsShiftKeyDown() then return end
     local live=CPAPI.Scrub(UnitGUID('npc'))
     local current=api.GetOptions()
     local target=current and current[1] and identify(current[1])
     if live and (not npc or live==npc) and (not kind or kind==target) and (target=='Banker' or target=='Vendor') then service(api,live) end
    end)
   end
   return
  end
 end
 if not completedOnly and (anyService or enabled('retailSingleGossip')) and service(api,npc) then return end
	if enabled('retailQuestTurnIn') then
		for _, quest in ipairs(api.GetActiveQuests() or {}) do
			if quest.isComplete and quest.questID and not visited[quest.questID] then
				visited[quest.questID] = true
				mark('questGossip',quest.questID); api.SelectActiveQuest(quest.questID)
				return
			end
		end
	end
	if completedOnly == true or dialogueSteps >= 6 or not enabled('retailSingleGossip') or not api.GetNumAvailableQuests or not api.GetNumActiveQuests
		or api.GetNumAvailableQuests()~=0 or api.GetNumActiveQuests()~=0 then return end
	local option
	for _, candidate in ipairs(api.GetOptions() or {}) do
		if candidate.status == Enum.GossipOptionStatus.Available then
			if option then return end
			option = candidate
		end
	end
	if not option or (option.failureDescription and option.failureDescription ~= '')
		or option.spellID or next(option.rewards or {}) then return end
	local ordinaryText = option.icon and GetFileIDFromPath and option.icon == GetFileIDFromPath('Interface\\GossipFrame\\GossipGossipIcon.blp')
	-- A native "sole option" hint cannot override an ambiguous service or a cost.
	if option.overrideIconID and option.overrideIconID~=0 or option.gossipNpcOption and option.gossipNpcOption~=0
		or option.cost and option.cost~=0 or option.confirmation or option.flags and option.flags~=0
		or option.icon and option.icon~=132053 and not ordinaryText then
		report('preserved','dialogue','ambiguous or restricted')
		return
	end
	if not option.selectOptionWhenOnlyOption and not ordinaryText then return end
	local id = option.gossipOptionID or option.orderIndex
	if not id or (not option.gossipOptionID and not api.SelectOptionByIndex) then return end
	local page = table.concat({id, api.GetText() or '', option.name or ''}, '|')
	if visited[page] then return end
	visited[page] = true
	dialogueSteps = dialogueSteps + 1
	if option.gossipOptionID then mark('gossip'); api.SelectOption(option.gossipOptionID)
	else mark('gossip'); api.SelectOptionByIndex(option.orderIndex) end
end

local function greeting()
	if IsShiftKeyDown() or not (GetNumActiveQuests and GetActiveQuestID and GetActiveTitle and SelectActiveQuest) then return end
	local npc=CPAPI.Scrub(UnitGUID('npc'))
	if npc~=dialogueUnit or not dialogueTime or GetTime()-dialogueTime>8 then
		dialogueUnit,visited,dialogueSteps=npc,{},0
	end
	dialogueTime=GetTime()
	for i=1,GetNumActiveQuests() do
		local id=GetActiveQuestID(i)
		local _,complete=GetActiveTitle(i)
		if id and complete and not visited[id] then
			visited[id]=true
			mark('questGossip',id)
			return SelectActiveQuest(i)
		end
	end
end

local resurrectionTimer
local function cancelResurrection()
	if resurrectionTimer then resurrectionTimer:Cancel(); resurrectionTimer = nil end
end

local function resurrect(corpse)
	cancelResurrection()
	if not enabled('retailResurrect') or not AcceptResurrect then return end
	if corpse==true and health then health.ResurrectionStage('corpseInRange') end
	local shown, lastStage
	local function report(stage, button)
		if health and lastStage ~= stage then health.ResurrectionStage(stage, button); lastStage = stage end
	end
	local delay = CPAPI.Scrub(GetCorpseRecoveryDelay()) or 0
	local expiry = GetTime() + delay + 60
	local function check()
		resurrectionTimer = nil
		if not enabled('retailResurrect') then return end
		local button, dialog = CPAPI.GetResurrectionButton()
		if GetTime() >= expiry then report('expired'); return end
		if not button then
			if shown then report('offerClosed'); return end
			report('waitingForDialog')
		elseif button:IsForbidden() then report('restricted'); return
		else
			if not shown then report('dialogVisible',button) end
			shown = true
			local available = CPAPI.Scrub(button:IsEnabled())
			if available then
				report(dialog, button)
				if health then health.Attempt('resurrect', dialog) end
				if dialog=='RECOVER_CORPSE' then RetrieveCorpse() else AcceptResurrect() end
				return
			end
			report('waitingForAccept', button)
		end
		local remaining = button and CPAPI.Scrub(GetCorpseRecoveryDelay()) or 0
		resurrectionTimer = C_Timer.NewTimer(math.max(0, math.min(expiry - GetTime(), math.max(button and 0.25 or 0.5, remaining or 0))), check)
	end
	resurrectionTimer = C_Timer.NewTimer(0, check)
end

local function groupSummon()
	local api = C_SummonInfo
	if not api or not api.GetSummonConfirmSummoner or not api.ConfirmSummon then return end
	if api.IsSummonSkippingStartExperience() or api.GetSummonConfirmTimeLeft() <= 0 then return end
	local sender = api.GetSummonConfirmSummoner()
	if sender and (UnitInParty(sender) or UnitInRaid(sender)) and not CPAPI.Gameplay.dead() then
		mark('summon'); api.ConfirmSummon()
	end
end


local mailVisit, mailTimer, observedMailButton, observedInbox
local function mailStatus(phase, detail, count)
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('mailVisit',phase,'eligible deliveries',count,detail) end
end
local function closeMail()
	local visit=mailVisit
	mailVisit=nil
	if mailTimer then mailTimer:Cancel(); mailTimer=nil end
	if not visit then return end
	local b=visit.owner
	-- A button already hidden by the gamepad footer gets no second OnHide.
	if b and b.timeUntilNextRetrieval and b.StopOpening and not b:IsVisible() then b:StopOpening() end
	if visit.pending or visit.waiting then mailStatus('unverified','visit ended while waiting') end
end

local function fullBags()
	return C_Container and C_Container.CalculateTotalNumberOfFreeBagSlots
		and C_Container.CalculateTotalNumberOfFreeBagSlots()==0
end
local function busyMail()
	return C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending()
end
local queueMail
local function observeMailButton()
	local button = InboxFrame and InboxFrame.OpenAllMail or OpenAllMail
	if button and button ~= observedMailButton and button.StartOpening then
		observedMailButton = button
		hooksecurefunc(button, 'StartOpening', function()
			if mailVisit then
				mailVisit.started = true
				if not mailVisit.dispatch then mailVisit.owner,mailVisit.overflow,mailVisit.pending=nil,nil,nil end
				CPAPI.JournalEvent('automation','native mail opening')
			end
		end)
		if button.StopOpening then
			hooksecurefunc(button,'StopOpening',function(self)
				local v=mailVisit
				if not v or v.owner~=self then return end
				v.owner=nil
				if fullBags() and InboxFrame:IsVisible() then v.overflow=true;queueMail() end
			end)
		end
	end
	return button
end

-- Native Open All stops *before* checking money or partial stacks when no
-- slot is empty. Continue only this visit, one acknowledged pickup at a time.
local function collectRemainder(v)
	if not (GetInboxHeaderInfo and GetInboxItem and GetInboxItemLink and ATTACHMENTS_MAX_RECEIVE and TakeInboxMoney and TakeInboxItem) then
		v.overflow=nil
		return mailStatus('unverified','attachment API unavailable')
	end
	local reserve, index, slot, kind, amount, remaining
	local pending=v.pending
	local function consider(i,j,key,link,count)
		if pending and key==pending.key then remaining=(remaining or 0)+1 end
		if key==kind then amount=amount+1;return end
		if kind or v.skipped[key] then return end
		if j>0 then
			if not link or not env.BagReservation then return end
			reserve=reserve or env:BagReservation()
			if not reserve(link,count,true) then return end
		end
		index,slot,kind,amount=i,j,key,1
	end
	for i=GetInboxNumItems(),1,-1 do
		local _,_,_,_,money,cod,_,items,_,_,_,_,gm=GetInboxHeaderInfo(i)
		if not gm and cod==0 then
			if money and money>0 then consider(i,0,'gold'..money) end
			if items and items>0 then
				for j=1,ATTACHMENTS_MAX_RECEIVE do
					local _,id,_,count,_,_,currency=GetInboxItem(i,j)
					if id and count and not currency then
						consider(i,j,id..':'..count,GetInboxItemLink(i,j),count)
					end
				end
			end
		end
	end
	if pending then
		if (remaining or 0)>=pending.amount then
			if not pending.failed and GetTime()<pending.deadline then
				-- Wait for an inbox change or a single deadline, never repeat a pickup.
				v.awaiting=true
				return queueMail()
			end
			v.skipped[pending.key]=true
			v.pending,v.awaiting=nil,nil
			mailStatus('incomplete',pending.failed and 'pickup rejected' or 'pickup unchanged',remaining)
			return queueMail()
		end
		v.pending,v.awaiting=nil,nil
		mailStatus('observed','attachment or money removed',remaining or 0)
	end
	if not index then v.overflow=nil;return end
	v.pending={key=kind,amount=amount,deadline=GetTime()+3}
	mailStatus('requested',slot==0 and 'money' or 'fitting stack',amount)
	if slot==0 then TakeInboxMoney(index) else TakeInboxItem(index,slot) end
	queueMail()
end

local function processMail(v)
	if mailVisit~=v then return end
	mailTimer=nil
	if InCombatLockdown() or not enabled('retailCollectMail') or not InboxFrame or not InboxFrame:IsVisible() then return end
	if busyMail() then
		-- An inbox event wakes us. Do not retry an outstanding command.
		v.waiting=true;mailStatus('waiting','native command pending');return
	end
	v.waiting=nil
	if v.overflow then return collectRemainder(v) end
	if v.started then
		local b=v.owner
		if not b or not b.timeUntilNextRetrieval or b:IsVisible() then return end
		-- Forever hides this button in gamepad mode. Its OnUpdate no longer
		-- runs. Advance the same native state machine after its own delay.
		if b.timeUntilNextRetrieval>0 and b.OnUpdate then
			v.steps=(v.steps or 0)+1
			if v.steps>v.initial*(ATTACHMENTS_MAX_RECEIVE+1) then
				v.owner=nil
				b:StopOpening()
				mailStatus('incomplete','native retrieval did not settle')
				return
			end
			b:OnUpdate(b.timeUntilNextRetrieval)
			queueMail()
		end
		return
	end
	local button=observeMailButton()
	if GetInboxNumItems()==0 then return mailStatus('waiting','empty or loading') end
	if not button or not button.OnClick then return mailStatus('incomplete','native Open All absent') end
	if not button:IsEnabled() then mailStatus('waiting','native button busy');return end
	if v.journalRequested then
		CPAPI.JournalFinding('automation','MAIL_REPEAT','One automatic open per mailbox visit',true,'confirmed failure','RetailServices.queueMail','warning')
		return
	end
	v.journalRequested=true
	v.started,v.dispatch,v.owner=true,true,button
	v.initial=GetInboxNumItems()
	v.remaining=v.initial -- The safety budget uses the entire visit, even as mail disappears.
	CPAPI.JournalEvent('automation','mail open requested')
	mailStatus('requested','native Open All',v.initial)
	mark('mail');button:OnClick()
	v.dispatch=nil
	queueMail()
end
queueMail=function()
	local v=mailVisit
	if not v or mailTimer then return end
	local delay=0.25
	if v.awaiting and v.pending then delay=math.max(delay,v.pending.deadline-GetTime()) end
	if v.started and not v.overflow then
		local b=v.owner
		if not b or not b.timeUntilNextRetrieval or b:IsVisible() or not b.OnUpdate then return end
		delay=math.max(delay,b.timeUntilNextRetrieval)
	end
	mailTimer=C_Timer.NewTimer(delay,function() processMail(v) end)
end
local function mailUpdated()
	local v=mailVisit
	if v and v.awaiting then
		v.awaiting=nil
		if mailTimer then mailTimer:Cancel();mailTimer=nil end
	end
	if v and v.initial and not busyMail() then
		local count=GetInboxNumItems()
		if count<v.remaining then mailStatus('observed','inbox count decreased',count);v.remaining=count end
	end
	queueMail()
end
local function onMailboxOpen()
	if mailVisit or not enabled('retailCollectMail') then return end
	mailVisit = {skipped={}}
	if InboxFrame and observedInbox ~= InboxFrame then
		observedInbox = InboxFrame
		InboxFrame:HookScript('OnShow', queueMail)
	end
	observeMailButton()
	mailStatus('opportunity','mailbox opened')
	queueMail()
end

local bankOpen
local function depositReagents(visit)
	if visit.queued or visit.sent or not enabled('retailDepositReagents') then return end
	visit.queued=true
	RunNextFrame(function()
		visit.queued=nil
		local api = C_Bank
		local bankType = Enum.BankType and Enum.BankType.Character
		if bankOpen ~= visit or visit.sent or not enabled('retailDepositReagents') or InCombatLockdown() or IsShiftKeyDown() then return end
		if api and bankType and api.CanUseBank and api.CanUseBank(bankType) and api.AutoDepositItemsIntoBank then
			if GetCursorInfo() then return end
			if BankFrame and BankFrame.IsShown and not BankFrame:IsShown() then return end
			visit.sent=true
			visit.before={}
			if C_Container and C_Container.GetContainerNumSlots and C_Item.GetItemCount then
				for bag=0,NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
					for slot=1,C_Container.GetContainerNumSlots(bag) do
						local id=C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag,slot)
						if id and not visit.before[id] then visit.before[id]={C_Item.GetItemCount(id),C_Item.GetItemCount(id,true)} end
					end
				end
			end
			mark('deposit')
			receiptNote('deposit','requested','character bank')
			local ok,result=pcall(api.AutoDepositItemsIntoBank,bankType)
			if not ok or result==false then visit.rejected=true;visit.before=nil;receiptNote('deposit','rejected','native deposit') end
		end
	end)
end

-- One pass per Warband Bank visit. Recheck the exact stack and the active
-- destination immediately before each move; leave refundable items for the player.
local bankGeneration, accountVisit = 0, false
local hookedPanel,hookedBank
local function endAccountVisit()
	if accountVisit then
		accountVisit = false
		bankGeneration = bankGeneration + 1
	end
end
local function accountBankActive()
	return bankOpen and enabled('retailDepositWarbound') and not InCombatLockdown() and
		BankFrame and BankFrame:IsShown() and BankFrame.GetActiveBankType and BankFrame:GetActiveBankType() == Enum.BankType.Account and
		C_Bank.CanUseBank(Enum.BankType.Account)
end
local function eligibleWarbound(bag, slot)
	local item = C_Container.GetContainerItemInfo(bag,slot)
	if not item or item.isLocked then return end
	local loc = ItemLocation:CreateFromBagAndSlot(bag,slot)
	if not C_Bank.IsItemAllowedInBankType(Enum.BankType.Account, loc) then return end
	if not (C_Item.IsBoundToAccountUntilEquip(loc) or C_Item.IsItemBindToAccount(item.hyperlink or item.itemID)) then return end
	if (C_Item.CanBeRefunded and C_Item.CanBeRefunded(loc)) or (BankUtil_IsAccountBankDepositRefundable and BankUtil_IsAccountBankDepositRefundable(loc)) then return end
	return C_Item.GetItemGUID(loc)
end
local function checkAccountBank()
	if not accountBankActive() then
		return endAccountVisit()
	end
	if accountVisit then return end
	accountVisit = true
	if IsShiftKeyDown() or GetCursorInfo() then return end
	local visit = bankGeneration
	local queue = {}
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local guid = eligibleWarbound(bag,slot)
			if guid then queue[#queue+1] = {bag=bag,slot=slot,guid=guid} end
		end
	end
	local index = 0
	local function moveNext()
		if visit ~= bankGeneration or not accountBankActive() or IsShiftKeyDown() or GetCursorInfo() then return end
		index = index + 1
		local entry = queue[index]
		if not entry then return end
		if eligibleWarbound(entry.bag,entry.slot) == entry.guid then
			mark('depositWarbound',entry.bag,entry.slot,entry.guid); C_Container.UseContainerItem(entry.bag,entry.slot,nil,Enum.BankType.Account,false)
		end
		if queue[index+1] then C_Timer.After(0.2,moveNext) end
	end
	moveNext()
end
local function bankOpened()
 if pending and pending.key=='Banker' then
  if not pending.observed then report('observed','Banker','BANKFRAME_OPENED','bank visit') end
  pending=nil
 end
	if bankOpen or not (enabled('retailDepositReagents') or enabled('retailDepositWarbound')) then return end
 bankOpen = {}
	depositReagents(bankOpen)
	local panel = BankFrame and BankFrame.BankPanel
	if BankFrame and BankFrame.HookScript and not hookedBank then
  hookedBank=true
  BankFrame:HookScript('OnShow',function() if bankOpen then depositReagents(bankOpen) end end)
 end
 if panel and panel.SetBankType and hookedPanel ~= panel then
		hookedPanel = panel
		hooksecurefunc(panel,'SetBankType',function()
			if not bankOpen then return end
			if accountBankActive() then RunNextFrame(checkAccountBank) else endAccountVisit() end
		end)
	end
	RunNextFrame(checkAccountBank)
end
local function bankReady()
	local v=bankOpen
	if not v then return end
	if not v.sent then depositReagents(v)
	elseif v.before and not v.observed then
		for id,prior in pairs(v.before) do
			local bags,total=C_Item.GetItemCount(id),C_Item.GetItemCount(id,true)
			if bags and prior[1] and prior[2] and bags<prior[1] and total==prior[2] then
				v.observed=true;v.before=nil
				receiptNote('deposit','observed','bag decrease and bank increase',id)
				break
			end
		end
	end
end
local function bankClosed()
	if bankOpen and not bankOpen.sent and enabled('retailDepositReagents') then
  receiptNote('deposit','unverified','bank closed before eligible dispatch')
 end
 if bankOpen and bankOpen.sent and not bankOpen.rejected and not bankOpen.observed then receiptNote('deposit','unverified','no paired counts') end
	bankOpen = nil
	endAccountVisit()
end

local function releasePvP()
	local _, kind = IsInInstance()
	if kind == 'pvp' and not IsShiftKeyDown() then
		RunNextFrame(function()
			local _, current = IsInInstance()
			if enabled('retailReleasePvP') and current == 'pvp' and UnitIsDead('player') then mark('release'); RepopMe() end
		end)
	end
end

local hiddenHeadParts = {}
local headAlpha
local function hideHeadPart(part)
	if part and part:IsShown() then
		hiddenHeadParts[part] = true
		part:Hide()
	end
end

local function updateTalkingHead()
	local head = TalkingHeadFrame
	if not head then return end
	if enabled('hideTalkingHead') then
		if not head:IsShown() then return end
		if headAlpha == nil then headAlpha = head:GetAlpha() end
		head:SetAlpha(0)
		hideHeadPart(head.MainFrame and head.MainFrame.Model)
		hideHeadPart(head.PortraitFrame)
		if CPAPI.JournalReadback then CPAPI.JournalReadback('talkingHead',head,0,false) end
	else
		for part in pairs(hiddenHeadParts) do
			part:Show()
			hiddenHeadParts[part] = nil
		end
		if headAlpha ~= nil then
			head:SetAlpha(headAlpha)
			if CPAPI.JournalReadback then CPAPI.JournalReadback('talkingHead',head,headAlpha,true) end
			headAlpha = nil
		end
	end
end

local function hideTalkingHead()
	RunNextFrame(updateTalkingHead)
end

local function visiblePopup(which, expectedData)
	local dialog = StaticPopup_FindVisible and StaticPopup_FindVisible(which)
	if not dialog and StaticPopup_Visible then
		local name = StaticPopup_Visible(which)
		if type(name) == 'string' then dialog = _G[name] end
	end
	if not dialog or not dialog:IsShown() or (expectedData and dialog.data ~= expectedData) then return end
	return dialog
end

local function popupButton(which, expectedData, expectedFrame, shareID)
	local dialog = visiblePopup(which, expectedData)
	if not dialog or (expectedFrame and dialog ~= expectedFrame) then
		if shareID and CPAPI.JournalStage then CPAPI.JournalStage('service.questShare','unverified','no matching dialog') end
		return
	end
	local button = dialog.GetButton1 and dialog:GetButton1() or dialog.button1
	if button and button:IsEnabled() and not button:IsProtected() then
		if shareID then mark('questShare',shareID) end
		button:Click()
	elseif shareID and CPAPI.JournalStage then
		CPAPI.JournalStage('service.questShare','restricted','missing, disabled or protected accept')
	end
end

local questOffer
local function acceptSharedQuest(sender, _, questID)
	questOffer = nil
	if InCombatLockdown() or type(sender) ~= 'string' or type(questID) ~= 'number' or (not UnitInParty(sender) and not UnitInRaid(sender))
		or IsShiftKeyDown() then return end
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('service.questShare','eligible',questID,true,'group request') end
	local offer = {}
	questOffer = offer
	RunNextFrame(function()
		if questOffer ~= offer then return end
		questOffer = nil
		if enabled('retailShareAccept') and not InCombatLockdown() and not IsShiftKeyDown()
			and (UnitInParty(sender) or UnitInRaid(sender)) then popupButton('QUEST_ACCEPT',nil,nil,questID)
		elseif CPAPI.JournalStage then CPAPI.JournalStage('service.questShare','cancelled','conditions changed') end
	end)
end

local discountPopup = 'CONFIRM_TRANSMOG_USABLE_DISCOUNT'
local popupRevision = {LOOT_BIND = 0, [discountPopup] = 0}
local function invalidateLoot()
	popupRevision.LOOT_BIND = popupRevision.LOOT_BIND + 1
end

if hooksecurefunc and StaticPopup_Show and (CPAPI.IsRetailVersion or CPAPI.ForeverFeatures.retailBindOnLoot or CPAPI.ForeverFeatures.retailTransmogDiscount) then
	hooksecurefunc('StaticPopup_Show', function(which, _, _, slot)
		if not popupRevision[which] then return end
		local revision = popupRevision[which] + 1
		popupRevision[which] = revision
		local loot = which == 'LOOT_BIND'
		local option = loot and 'retailBindOnLoot' or 'retailTransmogDiscount'
		if not enabled(option) or InCombatLockdown() or IsShiftKeyDown() then return end
		if loot and (type(slot) ~= 'number' or slot < 1) then return end
		local dialog = visiblePopup(which, slot)
		if not dialog then return end
		local link = loot and GetLootSlotLink(slot)
		if loot and not link then return end
		RunNextFrame(function()
			if popupRevision[which] ~= revision or not enabled(option) or InCombatLockdown() or IsShiftKeyDown() then return end
			if loot then
				if GetLootSlotLink(slot) ~= link then return end
			else
				local api = C_TransmogOutfitInfo
				if not (api and api.IsUsableDiscountAvailable and api.IsUsableDiscountAvailable()) then return end
			end
			popupButton(which, slot, dialog)
		end)
	end)
end

local submittedQuest
local function rewardQuest()
	local choices=GetNumQuestChoices()
	if not safeQuest() or not choices or choices>1 or IsShiftKeyDown() then
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('service.quest','cancelled',1,choices,'manual reward, cost or modifier') end
		return
	end
	local id=GetQuestID()
	if not id or id<=0 or submittedQuest==id then return end
	submittedQuest=id
	if health then health.QuestAttempt() end
	GetQuestReward(choices)
end
local actions = {
	CONFIRM_SUMMON = groupSummon,
	TALKINGHEAD_REQUESTED = hideTalkingHead,
	MAIL_SHOW = onMailboxOpen,
	MAIL_INBOX_UPDATE = mailUpdated,
	MAIL_SUCCESS = mailUpdated,
	MAIL_FAILED = function()
		if mailVisit and mailVisit.pending then mailVisit.pending.failed=true end
		mailUpdated()
	end,
	PLAYER_REGEN_ENABLED = function() queueMail() end,
	MAIL_CLOSED = closeMail,
	BANK_TABS_CHANGED = function() if bankOpen then bankReady();RunNextFrame(checkAccountBank) end end,
	BAG_UPDATE_DELAYED=bankReady, PLAYERBANKSLOTS_CHANGED=bankReady,
	BANKFRAME_OPENED = bankOpened,
	BANKFRAME_CLOSED = bankClosed,
	PLAYER_DEAD = releasePvP,
	QUEST_ACCEPT_CONFIRM = acceptSharedQuest,
	LOOT_CLOSED = invalidateLoot,
	READY_CHECK = function() if ConfirmReadyCheck and not IsShiftKeyDown() then mark('ready'); ConfirmReadyCheck(true) end end,
	MERCHANT_SHOW = merchant, MERCHANT_CLOSED=merchantClosed, MERCHANT_UPDATE=checkRepair,
	UPDATE_INVENTORY_DURABILITY=checkRepair, QUEST_GREETING = greeting, GOSSIP_SHOW = function() gossip() end, RESURRECT_REQUEST = function() resurrect(false) end,
	QUEST_PROGRESS = function() if safeQuest() and IsQuestCompletable() then mark('questProgress'); CompleteQuest() end end,
	QUEST_COMPLETE = rewardQuest,
	QUEST_TURNED_IN = function(id)
		local npc = CPAPI.Scrub(UnitGUID('npc'))
		if not npc or npc ~= dialogueUnit or not visited or not visited[id] then return end
		RunNextFrame(function()
			if not enabled('retailQuestTurnIn') or InCombatLockdown() or CPAPI.Scrub(UnitGUID('npc')) ~= npc then return end
			if QuestFrameGreetingPanel and QuestFrameGreetingPanel:IsVisible() then greeting()
			elseif GossipFrame and GossipFrame:IsVisible() and not (QuestFrame and QuestFrame:IsVisible()) then gossip(true) end
		end)
	end,
	QUEST_FINISHED = function() submittedQuest=nil end,
}
local settings = {
	retailGroupSummon = {'CONFIRM_SUMMON'},
	hideTalkingHead = {'TALKINGHEAD_REQUESTED'},
	retailDepositWarbound = {'BANKFRAME_OPENED','BANKFRAME_CLOSED','BANK_TABS_CHANGED'},
	retailDepositReagents = {'BANKFRAME_OPENED','BANKFRAME_CLOSED','BANK_TABS_CHANGED','BAG_UPDATE_DELAYED','PLAYERBANKSLOTS_CHANGED'},
	retailReleasePvP = {'PLAYER_DEAD'},
	retailAcceptReady = {'READY_CHECK'},
	retailCollectMail = {'MAIL_SHOW','MAIL_INBOX_UPDATE','MAIL_CLOSED','MAIL_SUCCESS','MAIL_FAILED','PLAYER_REGEN_ENABLED'},
	retailShareAccept = {'QUEST_ACCEPT_CONFIRM'},
	retailBindOnLoot = {'LOOT_CLOSED'},
	retailGuildRepair = {'MERCHANT_SHOW','MERCHANT_CLOSED','MERCHANT_UPDATE','UPDATE_INVENTORY_DURABILITY'}, retailPersonalRepair = {'MERCHANT_SHOW','MERCHANT_CLOSED','MERCHANT_UPDATE','UPDATE_INVENTORY_DURABILITY'},
	retailQuestTurnIn = {'GOSSIP_SHOW','QUEST_GREETING','QUEST_PROGRESS','QUEST_COMPLETE','QUEST_FINISHED','QUEST_TURNED_IN'}, retailSingleGossip = {'GOSSIP_SHOW'},
	retailResurrect = {'RESURRECT_REQUEST'},
}
if CPAPI.IsEventValid and CPAPI.IsEventValid('MAIL_OPEN_ALL_CANCELED') then
	table.insert(settings.retailCollectMail,'MAIL_OPEN_ALL_CANCELED')
	actions.MAIL_OPEN_ALL_CANCELED = function()
		if mailVisit then
			mailVisit.owner,mailVisit.overflow,mailVisit.pending=nil,nil,nil
			mailStatus('cancelled','native cancellation')
		end
	end
end
if RetrieveCorpse and CPAPI.IsEventValid('CORPSE_IN_RANGE') then
	table.insert(settings.retailResurrect,'CORPSE_IN_RANGE')
	actions.CORPSE_IN_RANGE=function() resurrect(true) end
end
if CPAPI.IsCamelotVersion then
	for option in pairs(settings) do
		if not CPAPI.ForeverFeatures[option] then settings[option] = nil end
	end
	if not next(settings) and not CPAPI.ForeverFeatures.retailTransmogDiscount then return end
end
for _,kind in ipairs(kinds) do
 settings['skipService'..kind]={'GOSSIP_SHOW','GOSSIP_CLOSED','PLAYER_INTERACTION_MANAGER_FRAME_SHOW'}
 if kind=='Banker' then table.insert(settings.skipServiceBanker,'BANKFRAME_OPENED') end
end
local function interaction(id)
 receipt(id)
 if id and Enum.PlayerInteractionType and id==Enum.PlayerInteractionType.Banker and bankOpen and not InCombatLockdown() then bankReady() end
end
actions.PLAYER_INTERACTION_MANAGER_FRAME_SHOW=interaction
actions.GOSSIP_CLOSED=function() gossipTicket=nil;optionLock=nil end
if env and env.Timing then
 settings.travelTimers={'TAXIMAP_OPENED','TAXIMAP_CLOSED','PLAYER_CONTROL_LOST','PLAYER_CONTROL_GAINED','PLAYER_ENTERING_WORLD','PLAYER_LEAVING_WORLD','LOADING_SCREEN_ENABLED','PLAYER_LOGOUT','ZONE_CHANGED_NEW_AREA','AREA_POIS_UPDATED','PLAYER_STOPPED_MOVING','PLAYER_STARTED_MOVING','PLAYER_REGEN_DISABLED'}
 for _,e in ipairs(settings.travelTimers) do actions[e]=env.Timing.event end
 db:RegisterCallback('Settings/travelTimers',env.Timing.set,frame or env.Timing)
 db:RegisterCallback('OnDataLoaded',env.Timing.set,env.Timing)
 env.Timing.set()
end
settings.manualComparison={'MODIFIER_STATE_CHANGED'}
actions.MODIFIER_STATE_CHANGED=function(key)
 if (key=='LSHIFT' or key=='RSHIFT' or key=='SHIFT') and CPAPI.RefreshItemComparison then CPAPI.RefreshItemComparison() end
end
frame = CreateFrame('Frame')
if health then health.SetOwner(frame) end
local syncEvents = CPAPI.CreateEventSubscription(frame, settings, enabled)
local function configure()
	if updating then return end
	updateServices()
	if CPAPI.RefreshItemComparison then CPAPI.RefreshItemComparison() end
	syncEvents()
	if not enabled('retailResurrect') then cancelResurrection() end
	if not enabled('retailCollectMail') then closeMail() end
	if not enabled('retailBindOnLoot') then invalidateLoot() end
	if not enabled('retailShareAccept') then questOffer = nil end
	if not enabled('retailDepositWarbound') then endAccountVisit() end

	if not enabled('retailDepositReagents') and not enabled('retailDepositWarbound') then bankClosed() end
	updateTalkingHead()
end
CPAPI.SyncServiceEvents=syncEvents
frame:SetScript('OnEvent',function(_,event,...)
	if env and env.Timing and actions[event]==env.Timing.event then return env.Timing.event(event) end
	if event=='MODIFIER_STATE_CHANGED' or event=='PLAYER_INTERACTION_MANAGER_FRAME_SHOW' or event=='GOSSIP_CLOSED' then return actions[event](...) end
	if event == 'QUEST_FINISHED' or event == 'RESURRECT_REQUEST' or event == 'CORPSE_IN_RANGE' or event == 'MAIL_SHOW' or event == 'MAIL_CLOSED' or event == 'LOOT_CLOSED' or event == 'QUEST_ACCEPT_CONFIRM'
		or event == 'MERCHANT_CLOSED' or event == 'BANKFRAME_CLOSED' or event == 'TALKINGHEAD_REQUESTED' or event == 'PLAYER_DEAD'
		or not InCombatLockdown() then
		if health then health.Handler(event) end
		actions[event](...)
	end
end)
for option in pairs(settings) do db:RegisterCallback('Settings/' .. option, configure, frame) end
if CPAPI.IsRetailVersion or CPAPI.ForeverFeatures.retailTransmogDiscount then
	db:RegisterCallback('Settings/retailTransmogDiscount', function()
		popupRevision[discountPopup] = popupRevision[discountPopup] + 1
	end, frame)
end
db:RegisterCallback('OnDataLoaded',function()
 if CPAPI.JournalCheckpoint and C_CVar and C_CVar.GetCVar then
  CPAPI.JournalCheckpoint('objectSparkle','unsupported','herb, ore and quest filter',
   C_CVar.GetCVar('outlineModeShowLootEffectWhenDisabled'), 'global only / outline '..tostring(C_CVar.GetCVar('graphicsOutlineMode')))
 end
 configure()
end, frame)
configure()
