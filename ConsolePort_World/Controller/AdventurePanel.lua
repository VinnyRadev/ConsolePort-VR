local env,db=CPAPI.GetEnv(...)
local A=env.Adventure
local access=CPAPI.IsCamelotVersion and A.Access
local guild=A.Guild
local function check(...)
 if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(...) end
end
local log=CPAPI.JournalAdventure
local frame,search,heading,source
local rows,tabs={},{}
local view,page,filter='Adventure',1,'Personal'
local groups={Bank={}}
local plan=A.Plan
local tabNames={'Adventure','Bank','Chronicle'}
if plan then
	for _,key in ipairs(plan.tabs) do
		groups[key]=plan.groups[key]
		tabNames[#tabNames+1]=key
	end
end
local function bankGroups()
	local list={'Personal'}
	if guild then list[#list+1]='Guild' end
	if CPAPI.IsCamelotVersion then return list end
	if C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType and Enum.BankType.Account then list[#list+1]='Warband' end
	if REAGENTBANK_CONTAINER and IsReagentBankUnlocked then list[#list+1]='Reagents' end
	return list
end
local category, defaultIcon
local sidebar,cards,arrows={},{},{}
local emptyIcon,emptyTitle,placeholder
local labels={Settlements='Settlement Guide',Companions='Companion History',Preparation='Readiness',Guild='Guild bank',Personal='Personal bank',Warband='Warband bank',Reagents='Reagent storage'}
local art={Armory=132334,Recipes=134939,Reputation=236681,Plan=132763,Chronicle=133743,Guild=133785,Adventure=134269,Bank=133785,Personal=133785,Warband=133784,Reagents=132907}
local function atlas(name)
	return name and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and name or nil
end
local function row(text,link,fn,icon,current,target,done)
	rows[#rows+1]={text=text,link=link,fn=fn,section=category,icon=icon or defaultIcon,current=current,target=target,done=done}
end
local function section(name,icon) category,defaultIcon=name,icon end
local function text(parent,font,point,x,y)
	local label=parent:CreateFontString(nil,'OVERLAY',font)
	label:SetPoint(point,x,y);return label
end
local function texture(parent,path,size,point,x,y)
	local icon=parent:CreateTexture(nil,'ARTWORK');icon:SetSize(size,size);icon:SetPoint(point,x,y);icon:SetTexture(path);return icon
end
local function tint(parent,r,g,b,a)
	local bg=parent:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(r,g,b,a);return bg
end
local function control(parent,title,icon,width,fn,iconOnly)
	local b=CreateFrame('Button',nil,parent);b:SetSize(width,30);b:SetScript('OnClick',fn)
	b.fill=tint(b,.11,.095,.07,.87);b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2','ADD')
	b.pic=texture(b,icon,iconOnly and 26 or 20,iconOnly and 'CENTER' or 'LEFT',iconOnly and 0 or 6,0)
	b.caption=text(b,width==98 and 'GameFontHighlightSmall' or 'GameFontHighlight','LEFT',width==98 and 29 or 32,0)
 if width==98 then b.caption:SetWidth(67);b.caption:SetJustifyH('LEFT') end
 b.caption:SetText(iconOnly and '' or title)
	b.label=title;b.cpAdventureAction=title
	b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(self.label);GameTooltip:Show() end)
	local function release(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
	b:SetScript('OnLeave',release)
	b:SetScript('OnHide',release)
	return b
end
local function selectControl(b,selected)
	b.fill:SetColorTexture(selected and .36 or .11,selected and .25 or .095,selected and .085 or .07,.92)
	b.caption:SetTextColor(1,selected and .83 or .95,selected and .45 or .85)
end
local function adventure()
	local vault=C_WeeklyRewards
	if CPAPI.IsRetailVersion and vault and vault.GetActivities then
		local types=Enum.WeeklyRewardChestThresholdType or {}
		local activities=vault.GetActivities() or {}
		local claim=vault.CanClaimRewards and vault.CanClaimRewards()
		local available=vault.HasAvailableRewards and vault.HasAvailableRewards()
		do
			section('Great Vault')
			local canOpen=WeeklyRewards_ShowUI or WeeklyRewardsFrame or C_AddOns and C_AddOns.LoadAddOn
			local function openVault()
				if InCombatLockdown() then return end
				if not WeeklyRewards_ShowUI and not WeeklyRewardsFrame and C_AddOns then C_AddOns.LoadAddOn('Blizzard_WeeklyRewards') end
				if WeeklyRewards_ShowUI then WeeklyRewards_ShowUI()
				elseif WeeklyRewardsFrame and ShowUIPanel then ShowUIPanel(WeeklyRewardsFrame) end
				local opened=WeeklyRewardsFrame and WeeklyRewardsFrame:IsShown()
				if opened then frame:Hide() end
				log('vault',opened and 'nativeWindowShown' or 'openUnverified')
			end
			row(claim and 'Ready to claim' or available and 'Reward available' or #activities>0 and 'Weekly progress' or 'No progress reported',nil,canOpen and openVault)
			local visible,previews=0,0
			for _,group in ipairs({{'Raid','Raids'},{'Activities','Dungeons'},{'World','World activities'},{'RankedPvP','Rated PvP'}}) do
				local slots={}
				for _,a in ipairs(activities) do
					if types[group[1]] and a.type==types[group[1]] and a.threshold and a.threshold>0 and a.progress then slots[#slots+1]=a end
				end
				table.sort(slots,function(a,b)return (a.index or a.threshold)<(b.index or b.threshold) end)
				for _,a in ipairs(slots) do
					section('Great Vault')
					local unlocked=a.progress>=a.threshold
					local sample=unlocked and a.id and vault.GetExampleRewardItemHyperlinks and vault.GetExampleRewardItemHyperlinks(a.id)
					local rewardID,itemID
					for _,reward in ipairs(a.rewards or {}) do
						if Enum.CachedRewardType and reward.type==Enum.CachedRewardType.Item and reward.itemDBID and
							not (C_Item and C_Item.IsItemKeystoneByID and C_Item.IsItemKeystoneByID(reward.id)) then
							rewardID,itemID=reward.itemDBID,reward.id;break
						end
					end
					local item=itemID or sample
					local icon=item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
					row(('%s   %d / %d'):format(unlocked and 'Unlocked' or a.progress==0 and 'Locked' or 'In progress',a.progress,a.threshold),nil,nil,
						icon or atlas(unlocked and 'activities-icon-checkmark' or 'evergreen-weeklyrewards-reward-locked'),a.progress,a.threshold,unlocked)
					if icon then previews=previews+1 end
					local entry=rows[#rows];entry.vault=true;entry.group=group[2];entry.slot=a.index;entry.preview=sample;entry.rewardID=rewardID
					visible=visible+1
				end
			end
			log('vault','slotsProvided',visible);log('vault','previewIconsResolved',previews)
		end
	end
	section('Weekly Activities')
	local quests=C_QuestLog
	local weekly=Enum.QuestFrequency and Enum.QuestFrequency.Weekly
	local seen,count={},0
	local function activity(q,offer)
		local id=q and q.questID
		if not id or id<=0 or seen[id] or q.frequency~=weekly or not weekly or q.isHeader or q.isHidden or q.isInternalOnly
			or q.readyForTranslation==false or not q.title or q.title=='' then return end
		seen[id]=true;count=count+1
		local complete=not offer and quests.IsComplete and quests.IsComplete(id)
		local state=offer and 'Available' or complete and 'Completed' or 'In progress'
		if not offer and not complete and quests.GetQuestObjectives then
			for _,obj in ipairs(quests.GetQuestObjectives(id) or {}) do
				if not obj.finished and obj.numRequired and obj.numRequired>0 and obj.numFulfilled then
					state=state..('   %d / %d'):format(obj.numFulfilled,obj.numRequired);break
				end
			end
		end
		local navigate=not offer and QuestMapFrame_OpenToQuestDetails and function() frame:Hide();QuestMapFrame_OpenToQuestDetails(id) end
		row(q.title..'    '..state,nil,navigate,atlas(complete and 'activities-icon-checkmark' or offer and 'Repeatableavailablequesticon' or 'RepeatableInProgressquesticon'),nil,nil,complete)
		local entry=rows[#rows]
		if not offer and QuestUtil and QuestUtil.ApplyQuestIconActiveToTextureForQuestID then entry.quest=id end
	end
	if weekly and quests and quests.GetNumQuestLogEntries and quests.GetInfo then
		for i=1,quests.GetNumQuestLogEntries() do activity(quests.GetInfo(i),false) end
	end
	if weekly and C_GossipInfo and C_GossipInfo.GetAvailableQuests and GossipFrame and GossipFrame:IsShown() then
		for _,q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do activity(q,true) end
	end
	if count==0 and not access then row('No weekly activities reported') end
	if plan and plan.Recommend then
  local recommendation=plan.Recommend()
  if recommendation then
   section('Your plan',132763)
   row(recommendation,nil,function() A.Open('Plan','Goals') end,132763)
   row('Review supplies and equipment',nil,function() A.Open('Plan','Preparation') end,134400)
  end
 end
 if plan and plan.ResumeLabel then
  local label,run=plan.ResumeLabel()
  local suggestion,checkService=plan.ContextRowSafe()
  if label or suggestion then
   section('Adventure')
   if label then row(label,nil,run,132763) end
   if suggestion then row(suggestion,nil,checkService,134269) end
  end
 end
 if plan and plan.Buffs then
  section('World Buffs',136116)
  plan.Buffs(function(e)
   local mark=e.manual and ' • clear note '..date('%H:%M',e.manual) or e.correct and ' • note sighting' or ''
   row(e.name..' • '..e.state..' / '..e.source:match('^[^•]+')..(e.at and ' • '..date('%b %d %H:%M',e.at) or '')..mark,nil,e.correct,e.icon)
  end)
  if plan.Reminder then row('Personal expiry reminder • '..(plan.Reminder() or 'Off'),nil,function() plan.Reminder(true) end,134377) end
 end
 if access then access.Build(section,rows) end
	log('weekly','displayedCount',count)
end
local function matches(name)
	local term=search:GetText():lower()
	return term=='' or name:lower():find(term,1,true)
end
local cells,status,launcher={},nil,nil
-- The Forever stats ScrollBox clips its children. Keep the existing anchor
-- and follow the actual stats pane instead of relying on sidebar numbers.
local pendingHide
local function focusedLauncher()
	return ConsolePortCursor and ConsolePortCursor:IsShown() and ConsolePortCursor:GetCurrentNode()==launcher
end
local function syncLauncher()
	if not launcher then return end
	local stats=CharacterFrame.GetStatsPane and CharacterFrame:GetStatsPane()
	local wanted=stats and stats:IsVisible() and PaperDollFrame:IsVisible() and not (frame and frame:IsShown()) or false
	launcher:SetShown(wanted)
	local pane=PaperDollFrame.currentSideBar
	local tab=wanted and 'stats' or frame and frame:IsShown() and 'dashboard' or
		not PaperDollFrame:IsVisible() and 'closed' or pane==PaperDollFrame.EquipmentManagerPane and 'equipment' or
		pane==PaperDollFrame.TitleManagerPane and 'titles' or 'other'
	local focus=focusedLauncher()
	-- A parent may already be invisible while its child's OnHide and
	-- the cursor release are still pending in this very same dispatch.
	if not wanted and focus and not launcher:IsVisible() then
		if not pendingHide then
			pendingHide=true
			check('adventureLauncher','pending',false,false,tab..' releasing')
			C_Timer.After(0,function()
				if not pendingHide then return end
				pendingHide=nil
				local held=focusedLauncher()
				check('adventureLauncher',(held or launcher:IsVisible()) and 'mismatch' or 'confirmed',
					false,launcher:IsVisible(),held and 'hidden focus retained' or 'released')
			end)
		end
		return
	end
	pendingHide=nil
	local ok=launcher:IsVisible()==wanted and (wanted or not focus)
	check('adventureLauncher',ok and 'confirmed' or 'mismatch',wanted,launcher:IsVisible(),tab..(focus and ' focused' or ''))
end
local function bank(mode,snapshot)
	local data,live
	if filter=='Guild' then
		data=snapshot
		if not data then
			emptyTitle:SetText(mode=='Not loaded' and 'Tab not yet loaded' or mode or 'Guild Bank unavailable')
			status:SetText('Open an accessible tab at the Guild Bank to save its contents.')
			return
		end
		local prefix=mode=='Live' and 'Live' or mode=='Cached' and 'Cached' or mode..'  -  previous snapshot'
		status:SetText(prefix..'   '..date('%Y-%m-%d %H:%M',data.time))
		if #data.rows==0 then emptyTitle:SetText(mode=='Live' and 'Tab is empty' or 'Saved tab was empty') end
	else
		data,live=A.BankData(filter)
	if not data then emptyTitle:SetText('Bank not yet synchronized');status:SetText('Visit this storage at your bank to save its contents.');log('bank','noSnapshot',filter);return end
	log('bank',#data.rows==0 and 'emptySnapshot' or 'cachedContents',filter)
	if #data.rows==0 then emptyTitle:SetText('Storage is empty') end
	status:SetText((live and 'Saved this visit' or 'Cached snapshot')..'   '..date('%Y-%m-%d %H:%M',data.time))
	end
	for _,e in ipairs(data.rows) do
		local name=e.link:match('%[(.-)%]') or e.link
		if matches(name) or search:GetText()==e.link:match('item:(%d+)') then
   local _,kind,sub
   if C_Item and C_Item.GetItemInfoInstant then _,kind,sub=C_Item.GetItemInfoInstant(e.link) end
   row(nil,e.link)
   local r=rows[#rows]
   r.item=e;r.label=name;r.section=kind and kind~='' and kind or 'Stored items'
   r.sort=r.section..'/'..string.format('%06d/%06d',e.bag or 0,e.slot or #rows)
  end
 end
 table.sort(rows,function(x,y)return x.sort<y.sort end)
end
local rememberGrid
local focusResult
local secondary,related,returnTo,revision,folded=nil,nil,nil,0,{}
local returnFromGrid
local function adventureBack()
	if InCombatLockdown() then return end
	if related then related.back()
	elseif returnTo then returnFromGrid(returnTo)
	elseif view=='Armory' and rows[1] and rows[1].item and rows[1].item.key=='list:Back to '..filter then rows[1].fn() end
end
local function adventureOptions(node)
	if not InCombatLockdown() and node.entry and node.entry.item and not node.entry.item.command and not related then secondary(node) end
end
-- Armory owns only the current cell's shopping tips. Leave the primary
-- and other panels' comparison preferences alone when Shift changes.
local function armoryCompare(b)
 local tip=GameTooltip
 if view~='Armory' or not b or not tip:IsOwned(b) or not tip:IsShown() then return end
 local e=b.entry and b.entry.item
 if not e or not e.id or not C_Item.IsEquippableItem or not CPAPI.Scrub(C_Item.IsEquippableItem(e.id)) then return end
 local function visible()
  for _,side in ipairs(tip.shoppingTooltips or {}) do
   if side:IsShown() and side:IsOwned(tip) then return true end
  end
  return false
 end
 local held=not not IsShiftKeyDown()
 if held then
  if not visible() and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(tip) end
 else
  if TooltipComparisonManager and TooltipComparisonManager.tooltip==tip then TooltipComparisonManager:Clear(tip) end
  for _,side in ipairs(tip.shoppingTooltips or {}) do
   if side:IsShown() and side:IsOwned(tip) then side:Hide() end
  end
 end
 local shown=visible()
 check('itemCompare',shown==held and 'observed' or held and 'unverified' or 'incomplete',held,shown,'Armory')
end
local function tooltip(b)
	local e=b.entry and b.entry.item
	if not e then return end
	if guild and filter=='Guild' and not related and not e.command then
  local _,id,_,tab=guild.View()
		if id~=e.bag or not tab then
			if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
			A.Changed('Bank');return
		end
	end
	GameTooltip:SetOwner(b,'ANCHOR_RIGHT')
 if view=='Armory' and e.id and GameTooltip_SuppressAutomaticCompareItem then
  GameTooltip_SuppressAutomaticCompareItem(GameTooltip)
 end
	if e.link then GameTooltip:SetHyperlink(e.link) elseif e.id then GameTooltip:SetItemByID(e.id)
 elseif e.recipe and e.pattern then GameTooltip:SetItemByID(e.pattern)
 elseif e.recipe and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(e.recipe) end
	if (view~='Bank' or related or e.command) and plan then plan.Tooltip(b,GameTooltip,view=='Armory')
 elseif view=='Bank' and GameTooltip.AddLine then GameTooltip:AddLine((labels[filter] or filter)..' • '..(status:GetText() or ''),1,.84,.48,true) end
	if GameTooltip.NumLines and CPAPI.Scrub(GameTooltip:NumLines())==0 then GameTooltip:Hide();return end
	GameTooltip:Show()
	armoryCompare(b)
	if guild and filter=='Guild' and not related and not e.command then
		local owned=GameTooltip:IsOwned(b) and GameTooltip:IsShown()
		check('guildTooltip',owned and 'observed' or 'unverified',e.bag,e.slot,'item owner and visibility')
	end
	log(view:lower(),GameTooltip:IsOwned(b) and GameTooltip:IsShown() and 'tooltipShown' or 'tooltipUnverified')
end
local function cell(i)
	local b=cells[i]
	if b then return b end
	b=CreateFrame('ItemButton',nil,frame)
	b.cpBankCell=i
	b:SetSize(40,40);b:SetPoint('TOPLEFT',199+((i-1)%10)*48,-131-math.floor((i-1)/10)*47)
	b.up=b:CreateTexture(nil,'OVERLAY');b.up:SetSize(15,15);b.up:SetPoint('TOPLEFT')
	b.up:SetAtlas('bags-greenarrow')
	b:SetScript('OnEnter',function(node) if rememberGrid then rememberGrid(node) end;tooltip(node) end);b.cpAdventureAction='Inspect'
	local function release(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
	b:SetScript('OnLeave',release)
	b:SetScript('OnHide',release)
	if plan and b.RegisterForClicks then b:RegisterForClicks('LeftButtonUp','RightButtonUp') end
 b:SetScript('OnClick',function(self,button)
  if InCombatLockdown() or not self.entry then return end
  if rememberGrid and not related then rememberGrid(self) end
  if button=='RightButton' then
   if related then related.back()
   elseif filter=='Guild' and self.entry.section and not self.entry.item.command and plan then
    secondary(self)
   elseif secondary and filter~='Guild' and self.entry.item and not self.entry.item.command then secondary(self) end
   return
  end
  if self.entry.destination or self.entry.item.day then secondary(self,true);return end
  if self.entry and self.entry.fn then self.entry.fn() else tooltip(self) end
	end)
	cells[i]=b
	return b
end
-- Only six dashboard lanes or seven inventory rows are visible at once.
local lanes={}
local function layoutDashboard()
	wipe(lanes)
	local last,lane
	for _,entry in ipairs(rows) do
		if entry.section~=last then
			last=entry.section;lanes[#lanes+1]={title=last};lane=nil
		end
		if not entry.vault or not lane or lane.group~=entry.group or #lane==3 then
			lane={group=entry.group};lanes[#lanes+1]=lane
		end
		lane[#lane+1]=entry
	end
end
local function laneHeight(lane)
	if lane[1] and lane[1].detail then return 55 end
	return lane.title and 23 or lane.group and 48 or 37
end
local function lastDashboardOffset()
	local height=0
	for i=#lanes,1,-1 do
		height=height+laneHeight(lanes[i])
		if height>380 then return i+1 end
	end
	return 1
end
-- The shared cursor scales a copy of every highlight, including full-width
-- textures. Only access cards opt out. Clip one local copy at the actual row.
local pulse
local function releasePulse(button)
	if not pulse or not pulse.owner or button and pulse.owner~=button then return end
	pulse.anim:Stop()
	pulse:Hide();pulse:ClearAllPoints();pulse.owner=nil
end
local function highlight(b)
	local cursor=ConsolePortCursor
	if not (b.entry and b.entry.access and cursor and cursor:IsShown() and cursor:GetCurrentNode()==b) then return end
	local scale=cursor.ScaleInOut
	if not scale or not scale.Enlarge then return end
	if not pulse then
		pulse=CreateFrame('Frame',nil,frame)
		pulse:SetClipsChildren(true)
		pulse:SetFrameLevel(b:GetFrameLevel()+1)
		local motion=CreateFrame('Frame',nil,pulse)
		motion:SetPoint('CENTER')
		local overlay=motion:CreateTexture(nil,'OVERLAY')
		overlay:SetTexture('Interface\\Buttons\\UI-Listbox-Highlight2')
		overlay:SetBlendMode('ADD');overlay:SetAllPoints()
		local anim=motion:CreateAnimationGroup()
		pulse.overlay,pulse.anim=motion,anim
		for i,key in ipairs({'Enlarge','Shrink'}) do
			local step=anim:CreateAnimation('Scale')
			step:SetOrder(i);step:SetOrigin('CENTER',0,0);step:SetSmoothing(i==1 and 'OUT' or 'IN')
			pulse[key]=step
		end
		anim:SetScript('OnFinished',function() releasePulse() end)
	end
	releasePulse()
	local sx,sy=scale.Enlarge:GetScale()
	local w,h=b:GetSize()
	if not sx or not sy or sx<=0 or sy<=0 or w<=0 or h<=0 then
		check('accessPulse','mismatch',w,h,'invalid cursor dimensions');return
	end
	pulse.owner=b
	pulse:SetAllPoints(b)
	pulse.overlay:SetSize(w/math.max(1,sx),h/math.max(1,sy))
	for _,key in ipairs({'Enlarge','Shrink'}) do
		local src=scale[key]
		pulse[key]:SetScale(src:GetScale())
		pulse[key]:SetDuration(src:GetDuration())
		pulse[key]:SetStartDelay(src:GetStartDelay())
	end
	pulse:Show();pulse.anim:Play()
	local x,y=pulse:GetCenter()
	local a,d=b:GetCenter()
	local ok=x and a and math.abs(x-a)<1 and math.abs(y-d)<1 and math.abs(pulse:GetWidth()-w)<1
		and math.abs(pulse:GetHeight()-h)<1 and b:GetLeft()>=frame:GetLeft()-1 and b:GetRight()<=frame:GetRight()+1
		and pulse:DoesClipChildren() and b:GetAttribute('nodeignoremime') and b:IsVisible()
	check('accessPulse',not (x and a) and 'unverified' or ok and 'observed' or 'mismatch',w,h,b.entry.detail and 'detail bounds' or 'route bounds')
end
local function card(i)
	if cards[i] then return cards[i] end
	local b=CreateFrame('Button',nil,frame);cards[i]=b
	b:SetSize(329,48);b:SetPoint('TOPLEFT',22+((i-1)%2)*337,-102-math.floor((i-1)/2)*58)
	b:SetScript('OnEnter',function(self)
		if self.entry and self.entry.access then highlight(self) end
		local reward=self.entry and self.entry.rewardID
		if reward and GameTooltip.SetWeeklyReward then
			GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetWeeklyReward(reward);GameTooltip:Show();return
		end
		local link=self.entry and self.entry.preview
		if link then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetHyperlink(link);GameTooltip:AddLine('Example reward');GameTooltip:Show() end
	end)
	b:SetScript('OnLeave',function(self) if access then releasePulse(self) end;if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
	if access then b:SetScript('OnHide',function(self) releasePulse(self) end) end
	b.fill=tint(b,.13,.12,.095,.86);b.pic=texture(b,nil,33,'LEFT',7,0)
	b.caption=text(b,'GameFontHighlight','LEFT',49,1);b.caption:SetWidth(270);b.caption:SetJustifyH('LEFT')
	b.progress=CreateFrame('StatusBar',nil,b);b.progress:SetPoint('BOTTOMLEFT',49,2);b.progress:SetSize(267,3)
	b.progress:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar');b.progress:SetStatusBarColor(.67,.48,.19)
	b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2','ADD')
	b:SetScript('OnClick',function(self)
		if self.entry and self.entry.access then A.ToggleAccess(self)
		elseif self.entry and self.entry.fn then self.entry.fn() end
	end)
	return b
end
-- Preserve logical selection across pooled card reuse, even if a weekly
-- activity or a quest objective moved the row. Use the existing page window.
local function visibleLane(n)
	local total=0
	if n<page then page=n end
	for i=page,n do total=total+laneHeight(lanes[i]) end
	while total>380 and page<n do total=total-laneHeight(lanes[page]);page=page+1 end
end
local function locate(id,tag)
	local fallback
	for i,lane in ipairs(lanes) do
		local e=lane[1]
		if e and e.access==id then
			if e.tag==tag then return i end
			if e.tag=='route' then fallback=i end
		end
	end
	return fallback
end
local function focusLane(n,replay)
	for _,b in ipairs(cards) do
		if b.lane==n and b:IsVisible() and b:IsEnabled() then
			if ConsolePortCursor:GetCurrentNode()~=b then ConsolePortCursor:SetCurrentNode(b,true) end
			local ok=ConsolePortCursor:GetCurrentNode()==b and b.entry==lanes[n][1]
			if ok and replay and b.entry.access and (not pulse or pulse.owner~=b) then highlight(b) end
			check('accessFocus',ok and 'observed' or 'mismatch',n,page,'visible dashboard card')
			return
		end
	end
	check('accessFocus','incomplete',n,page,'missing card')
end
local function paintAccess(b,e)
	local code=e.state
	local done=code=='Completed' or code=='done'
	local active=code=='In Progress' or code=='active'
	local grey=code=='Not Started' or code=='later'
	local r,g,v=.78,.84,.91
	if done then r,g,v=.46,.95,.54 elseif active then r,g,v=1,.82,.32 elseif grey then r,g,v=.68,.68,.68 end
	b.caption:SetTextColor(r,g,v)
	if not e.detail then
		if not b.amount then
			b.amount=text(b,'GameFontHighlight','RIGHT',-10,1)
			b.amount:SetWidth(214);b.amount:SetJustifyH('RIGHT')
		end
		b.amount:SetText(e.amount);b.amount:SetTextColor(r,g,v);b.amount:Show()
		b.caption:SetWidth(377)
		b.progress:SetStatusBarColor(r,g,v)
		if not b.track then
			b.track=b:CreateTexture(nil,'BORDER')
			b.track:SetAllPoints(b.progress);b.track:SetColorTexture(.06,.05,.04,.9)
		end
		b.track:SetShown(e.target~=nil)
	end
	local ok=b:IsShown() and b.caption:GetText()==e.text and (e.detail or b.amount:GetText()==e.amount)
	if e.target and b.progress.GetValue then ok=ok and b.progress:IsShown() and b.progress:GetValue()==e.current end
	if not ok then check('accessCard','mismatch',e.access,e.tag,'text or progress') end
end
local bankScroll, bankRange, syncingScroll
local gridLines,headers,memory={},{},{}
local cols,depth=10,7
rememberGrid=function(focused)
 if related or not groups[view] then return end
 local node=focused or ConsolePortCursor and ConsolePortCursor:GetCurrentNode()
 local entry=node and node.entry
 local last=memory[view] or {}
 if last.filter~=filter then last.key,last.index=nil,nil end
 last.page,last.filter=page,filter
 if entry and entry.item then last.key=entry.sort or entry.item.link;last.index=node.cpBankCell end
 memory[view]=last
end
local function arrange()
 wipe(gridLines)
 if not groups[view] then return end
 local sectioned=view~='Bank' or related~=nil or rows[1] and rows[1].section~=nil
 cols=math.max(1,math.min(10,(((frame.GetWidth and frame:GetWidth()) or 742)-240)/48))
 cols=math.floor(cols)
 depth=sectioned and 5 or 7
 local line
 for _,entry in ipairs(rows) do
  local e=entry.item
  local title=sectioned and (entry.section or e.category or e.instance or e.source or view) or filter
  local wide=sectioned and not e.id and not e.link and not e.recipe
  if not line or line.title~=title or line.wide~=wide or #line>=(wide and 1 or cols) then
   line={title=title,wide=wide};gridLines[#gridLines+1]=line
  end
  line[#line+1]=entry
 end
end
local function listPage(preferred)
	local grid=groups[view]~=nil
	local size=depth*cols
	local current=ConsolePortCursor and ConsolePortCursor:GetCurrentNode()
	local old=current and current.entry and current.entry.item
	local match,nearest
	local maxOffset=math.max(1,grid and (#gridLines-depth+1) or lastDashboardOffset())
	page=math.max(1,math.min(page,maxOffset))
	if bankScroll then
		syncingScroll=true
		bankRange=grid and maxOffset or 1
		bankScroll:SetShown(bankRange>1)
		if bankRange>1 then
			bankScroll:SetVisibleExtentPercentage(depth/#gridLines)
			bankScroll:SetPanExtentPercentage(1/(bankRange-1))
			bankScroll:SetScrollPercentage((page-1)/(bankRange-1),true)
			local observed=1+math.floor(bankScroll:GetScrollPercentage()*(bankRange-1)+.5)
			log('bank',observed==page and 'scrollPositionObserved' or 'scrollPositionMismatch',observed)
		end
		syncingScroll=false
	end
	local window={}
 for _,head in ipairs(headers) do head:Hide() end
 if grid then
  for line=page,math.min(#gridLines,page+depth-1) do
   local r=gridLines[line]
   local slot=line-page
   if depth==5 and (slot==0 or gridLines[line-1].title~=r.title) then
    local h=headers[slot+1]
    if not h then
     h=text(frame,'GameFontNormalSmall','TOPLEFT',199,-115-64*slot)
     h:SetWidth(465);h:SetJustifyH('LEFT');headers[slot+1]=h
    end
    h:SetText(r.title);h:Show()
   end
   for column,entry in ipairs(r) do
    entry.gridLine,entry.column,entry.wide=line,column,r.wide
    window[#window+1]=entry
   end
  end
 end
	if view=='Adventure' then
		local used,index=0,0
		for n=page,#lanes do
			local lane=lanes[n]
			if used+laneHeight(lane)>380 then break end
			local width=lane.group and 166 or 661
			for col=lane.group and 0 or 1,math.max(1,#lane) do
			index=index+1
			local b=card(index);b:ClearAllPoints()
			local slot=lane[col] and lane[col].slot or col
			if slot<1 or slot>3 then slot=col end
			b:SetPoint('TOPLEFT',lane.group and (col==0 and 22 or 170+(slot-1)*174) or 22,-78-used)
			b:SetSize(col==0 and 140 or width,laneHeight(lane)-3)
			local entry,title=lane[col],col==0 and lane.group or lane.title
			if b.entry~=entry and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
			if access then
					if pulse and pulse.owner==b and (b.entry~=entry or b.lane~=n) then releasePulse(b) end
					local localRow=entry and entry.access and true or nil
					if b.localRow~=localRow then b.localRow=localRow;b:SetAttribute('nodeignoremime',localRow) end
				end
				b.entry=entry;b:SetShown(not not (entry or title))
			if entry or title then
				local action=entry and (entry.fn~=nil or entry.access)
				b.lane=n
				if b.amount then b.amount:Hide() end
				if b.track then b.track:Hide() end
				b.cpAdventureAction=entry and entry.access and (entry.action or 'Collapse') or action and (entry.section=='Great Vault' and 'Open Great Vault' or 'Open') or nil
				b:SetEnabled(not not action);b:EnableMouse(not not action)
				if b.SetMouseMotionEnabled then b:SetMouseMotionEnabled(not not (action or entry and (entry.preview or entry.rewardID))) end
				b.fill:SetShown(not title);b.pic:SetShown(not not (entry and (entry.icon or entry.quest)))
				b.caption:ClearAllPoints();b.caption:SetPoint('LEFT',title and 2 or (entry.icon or entry.quest) and 49 or 9,1)
				b.caption:SetWidth((col==0 and 140 or width)-(entry and (entry.icon or entry.quest) and 55 or 14));b.progress:SetWidth(width-56)
				b.caption:SetText(title or entry.text)
				if title then b.caption:SetTextColor(1,.80,.41)
				elseif entry.done then b.caption:SetTextColor(.48,1,.54)
				else b.caption:SetTextColor(.94,.91,.83) end
				if entry and (entry.icon or entry.quest) then
					if entry.quest then QuestUtil.ApplyQuestIconActiveToTextureForQuestID(b.pic,entry.quest,entry.done)
					elseif type(entry.icon)=='string' then b.pic:SetAtlas(entry.icon) else b.pic:SetTexture(entry.icon) end
				end
				local progress=entry and entry.target and entry.target>0 and entry.current
				b.progress:SetShown(not not progress)
				if progress then b.progress:SetMinMaxValues(0,entry.target);b.progress:SetValue(entry.current) end
				if entry and entry.access then paintAccess(b,entry) end
			end
			end
			used=used+laneHeight(lane)
		end
		for j=index+1,#cards do cards[j]:Hide();cards[j].entry=nil end
		if current and current.progress and (not current:IsShown() or not current:IsEnabled()) then
			for _,b in ipairs(cards) do
				if b==current then ConsolePortCursor:SetCurrentNode(tabs[1],true);break end
			end
		end
	else for _,b in ipairs(cards) do b:Hide();b.entry=nil end end
	local shown=0
	for i=1,math.max(#cells,grid and math.min(size,#window) or 0) do
		local b=cell(i)
		local entry=grid and window[i] or nil
		local e=entry and entry.item
		b.entry=entry;b.cpAdventureAction='Inspect'
		b.OnSpecialClick=e and plan and not related and not e.command and (view=='Armory' or view=='Recipes' or view=='Plan') and adventureOptions or nil
		b.OnCancelClick=e and (related or returnTo or view=='Armory' and rows[1] and rows[1].item and rows[1].item.key=='list:Back to '..filter) and adventureBack or nil
		b:SetShown(e~=nil)
		if e then
			local stride=depth==7 and 47 or 64
   local y=-131-(entry.gridLine-page)*stride
   b:ClearAllPoints()
   b:SetPoint('TOPLEFT',199+(entry.column-1)*48,y)
   if entry.wide and not b.description then
    b.description=text(b,'GameFontHighlight','LEFT',46,0)
    b.description:SetWidth(397);b.description:SetJustifyH('LEFT')
   end
   if b.description then
    b.description:SetShown(not not entry.wide)
    if entry.wide then b.description:SetText(entry.label) end
   end
   local key=e.link or e.id or e.pattern
			local icon=e.icon or key and C_Item.GetItemIconByID and C_Item.GetItemIconByID(key)
			local quality=e.quality or key and select(3,C_Item.GetItemInfo(key))
			if b.iconID~=icon or not b.painted then SetItemButtonTexture(b,icon or 134400);b.iconID=icon end
			if b.stack~=e.count or not b.painted then SetItemButtonCount(b,e.count or 1);b.stack=e.count end
			if b.gridQuality~=quality or b.gridLink~=e.link or not b.painted then SetItemButtonQuality(b,quality,e.link,true);b.gridQuality,b.gridLink=quality,e.link end
			b.painted=true
			b.up:SetShown(e.hint~=nil or entry.goal~=nil)
			if view=='Bank' and not related then b.cpAdventureAction=e.command and e.name or 'Inspect' else b.cpAdventureAction=e.inspectMarket and 'Open' or entry.destination and 'View details' or e.destination and 'Plan route' or e.command and e.name or e.map and 'Open map' or e.day and 'Read chapter' or entry.goal and 'Remove goal' or e.inspect and 'Inspect' or 'Track goal' end
			shown=shown+1
			if old and (view=='Bank' and old.bag==e.bag and old.slot==e.slot and old.link==e.link or view~='Bank' and (old==e or old.id and old.id==e.id and old.source==e.source)) then match=b end
			if GameTooltip:IsOwned(b) then tooltip(b) end
		elseif GameTooltip:IsOwned(b) then GameTooltip:Hide() end
		if b==current then nearest=cells[math.min(i,shown)] end
	end
	if old and grid then
		local target=preferred and cells[math.min(preferred,shown)] or match or nearest or cells[1]
		if not target or not target:IsShown() then target=filter=='Guild' and sidebar[2] or sidebar[1] end
		if target and target~=current then
   ConsolePortCursor:SetCurrentNode(target,true)
   if ConsolePortCursor:GetCurrentNode()~=target and target:IsShown() and frame:IsShown() and not InCombatLockdown() then
    -- One fallback for an invalidated cell. Never steal focus from another interface.
    local got=ConsolePortCursor:GetCurrentNode()
    if not got or got==current and not current:IsShown() then
     local fallback=sidebar[1]
     if fallback and fallback:IsShown() then
      ConsolePortCursor:SetCurrentNode(fallback,true)
      check('adventureGrid',ConsolePortCursor:GetCurrentNode()==fallback and 'restored' or 'mismatch',true,ConsolePortCursor:GetCurrentNode()==fallback,'invalidated cell')
     end
    end
   end
  end
		log(view:lower(),ConsolePortCursor:GetCurrentNode()==target and 'gridFocusObserved' or 'gridFocusUnverified')
	end
	if grid then
		if guild and filter=='Guild' and old then
			local now=ConsolePortCursor:GetCurrentNode()
			local valid=now==sidebar[2] or now and now.cpBankCell and now:IsVisible() and now.entry and now.entry.item
			check('guildFocus',valid and 'observed' or 'mismatch',page,shown,'grid restoration')
		end
		log(view:lower(),'gridVisible',shown)
	end
	for i,b in ipairs(arrows) do b:SetShown(not grid and maxOffset>1);b:SetEnabled(i==1 and page>1 or i==2 and page<maxOffset);b:SetAlpha(b:IsEnabled() and 1 or .35) end
end
-- Reuse the visible cell at the edge when the next logical row is offscreen.
function A.NavigateBank(node,direction)
	if view=='Chronicle' then
  local ok,value=pcall(A.Chronicle.Navigate,node,direction)
  if ok then return value end
  check('diaryView','failed','navigation')
  return
 end
	if access and view=='Adventure' and frame:IsShown() and node and (direction=='UP' or direction=='DOWN') then
		local step=direction=='DOWN' and 1 or -1
		local n=node==tabs[1] and 0 or node.lane
		if type(n)~='number' or n==0 and step<0 or n>0 and (not node.entry or not lanes[n] or lanes[n][1]~=node.entry) then return end
		for i=n+step,step>0 and #lanes or 1,step do
			local e=lanes[i][1]
			if e and (e.access or e.fn) then
				visibleLane(i);listPage();focusLane(i,true)
				return true
			end
		end
		if step<0 and n>0 then page=1;listPage();ConsolePortCursor:SetCurrentNode(tabs[1],true);return true end
		if n>0 then return true end
	end
	local i=node and node.cpBankCell
	if not groups[view] or not i or cells[i]~=node or not frame:IsShown() then return end
	local step
	local l=node.entry and node.entry.gridLine
 if not l then return end
 if direction=='UP' and l==page and page>1 then step=-1
 elseif direction=='DOWN' and l==page+depth-1 and l<#gridLines then step=1 end
 if not step then return end
 local before=0
 page=page+step
 for j=page,l+step-1 do before=before+#gridLines[j] end
 listPage(before+math.min(node.entry.column,#gridLines[l+step]))
 return true
end
local render
function A.Inspecting() return frame and frame:IsShown() and view=='Plan' and filter=='Item' and not related end
local function foldKey(title)
 local inspected=filter=='Item' and plan and plan.Inspected and plan.Inspected()
 return view..'/'..filter..'/'..(inspected and inspected.id..'/' or '')..(title or '')
end
returnFromGrid=function(source)
 if not source or returnTo~=source then return end
 returnTo=source.prior
 if source.inspected and plan.RestoreInspection then plan.RestoreInspection(source.inspected) end
 if source.view=='Armory' then plan.Reset(source.filter,source.instance) end
 if plan and plan.FocusItem then plan.FocusItem(source.compare);plan.Filter(source.facet) end
 A.Open(source.view,source.filter,source.query,source.page,source.slot)
 if source.inspected and ConsolePortCursor then
  local node=ConsolePortCursor:GetCurrentNode()
  local seen=node and node.entry and node.entry.item
  check('itemIntelligence',seen and seen.key==source.key and plan.Inspected()==source.inspected and 'restored' or 'unverified',source.slot,node and node.cpBankCell,'linked return / item and row')
 end
end
secondary=function(node,navigate)
 if not plan or not plan.Related then return end
 local e=node.entry.item
 local slot,pos=node.cpBankCell,page
 local title=node.entry.section
 local original={key=e.key,inspected=filter=='Item' and plan.Inspected and plan.Inspected(),facet=plan.Filtered and plan.Filtered(),compare=plan.Compared and plan.Compared(),view=view,filter=filter,page=page,query=search:GetText(),slot=slot,prior=returnTo,
  instance=view=='Armory' and plan.Selection and plan.Selection(filter)}
 -- Keep navigation state, never retain a button or an expired item callback.
 local tail=original
 for i=2,8 do if not tail.prior then break end;tail=tail.prior end
 tail.prior=nil
 local function back()
  related=nil;page=pos;render(slot)
 end
 local function open(v,k,term,entry)
  focusResult=entry
  related=nil
  returnTo=original
  if plan.Filter then plan.Filter(nil) end
  A.Open(v,k,term,entry and 1,entry and 2)
 end
 if navigate then
  if e.day then
   open('Chronicle',nil,'')
   local ok,seen=pcall(A.Chronicle.OpenDay,e.day,function() returnFromGrid(original) end)
   if not ok or not seen then
    check('diaryView','incomplete','linked day')
    returnFromGrid(original)
   end
  else node.entry.destination(open) end
  return
 end
 related={item=filter=='Guild' and {guildOnly=true} or e,back=back,open=open,collapse=title and function()
  folded[foldKey(title)]=true
  back()
 end}
 page=1;render(1)
end
local function sectionClosed(title,default)
 local value=folded[foldKey(title)]
 return value==true or value==nil and default
end
local function selectCategory(key)
 if plan and plan.FocusItem then plan.FocusItem(nil) end
 related=nil;returnTo=nil
	if type(key)=='number' and guild then guild.Select(key);key='Guild' end
	if plan and view=='Armory' then plan.Reset(key);if plan.Filter and key~='Filters' then plan.Filter(nil) end end
 filter=key;page=1;if plan and plan.RememberView then plan.RememberView(view,key) end;log(view:lower(),'categorySelected',key);render()
end
render=function(preferred,reset)
 if frame then frame.refresh=nil end
 if reset then page=1;preferred=1 end
	if not frame or not frame:IsShown() or InCombatLockdown() then return end
	local current=access and view=='Adventure' and ConsolePortCursor and ConsolePortCursor:IsShown() and ConsolePortCursor:GetCurrentNode()
	local old=current and current.entry
	wipe(rows);wipe(lanes)
	local grid=groups[view]~=nil
	emptyTitle:SetText('');status:SetText('');status:SetShown(grid);emptyIcon:Hide()
	for i,b in ipairs(tabs) do selectControl(b,b.label==view);if b.label==view then frame.selectedTab=i end end
	if CPAPI.JournalReadback then CPAPI.JournalReadback('adventureTabs',tabs,view,frame.selectedTab,tabNames) end
	local list,chosen,mode,snapshot
	if guild then
		guild.Inspect(grid and filter=='Guild')
		if grid and filter=='Guild' then list,chosen,mode,snapshot=guild.View() end
	end
	local focused=guild and ConsolePortCursor and ConsolePortCursor:IsShown() and ConsolePortCursor:GetCurrentNode()
	for i=1,math.max(#sidebar,grid and (#groups[view]+(list and #list or 0)) or 0) do
		local tab=list and list[i-#groups[view]]
		local key=tab and tab.id or grid and groups[view][i]
		local b=sidebar[i]
		if not b then
			b=control(frame,'',nil,156,function(self)selectCategory(self.key)end);sidebar[i]=b
			
		end
		b:SetShown(not not key)
  if key then
   b:ClearAllPoints()
   b:SetPoint('TOPLEFT',22,(#groups[view]>3 and -115 or -125)-(i-1)*(view=='Plan' and 28 or 31))
  end
		if key then
			if not tab then b:SetEnabled(true);b:SetAlpha(1) end
			b.key=key
			b.label=tab and (tab.view and tab.name or tab.name..(tab.view==false and ' locked' or ' pending')) or labels[key] or key
			b.cpAdventureAction=b.label;b.caption:SetText(b.label);b.pic:SetTexture(tab and tab.icon or art[key] or art[view] or art.Guild)
			if tab then
				b.caption:SetWidth(118);b.caption:SetJustifyH('LEFT');b.caption:SetMaxLines(1)
				b:SetEnabled(not not tab.view);b:SetAlpha(tab.view and 1 or .6)
			end
			selectControl(b,key==filter or key==chosen)
		elseif guild and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
		if grid and focused==b and (not key or tab and not tab.view) then ConsolePortCursor:SetCurrentNode(sidebar[2],true) end
	end
	search:SetShown(grid);placeholder:SetShown(grid and search:GetText()=='')
	heading:SetText(view=='Bank' and 'Bank   -   Read-only' or '')
	if related and grid then
  heading:SetText('Related information')
  local ok=pcall(plan.Related,related.item,rows,related.back,related.open,related.collapse,related.skill,function(n)
   if related then related.skill=n;render(1) end
  end)
  if not ok then
   check('adventureGrid','failed',view,filter,'related projection')
   local go=related.back;related=nil;go();return
  end
 elseif view=='Adventure' then adventure();layoutDashboard()
	elseif grid and view~='Bank' and plan then
		heading:SetText(view..'   /   '..filter)
		local started=debugprofilestop and debugprofilestop()
  local ok,summary=pcall(plan.Rows,view,filter,matches,rows,render,search:GetText(),sectionClosed)
  if started then
   local cost=math.max(0,debugprofilestop()-started)
   -- Back off passive refresh for a heavy view. Active navigation and bank reads always run immediately.
   frame.projectDelay=cost>=4 and math.min(.12,cost*.005) or nil
   if cost>=16 and not frame.costReported then
    frame.costReported=true;log('adventurePlan','slowProjection',view..' / '..filter..' / '..math.floor(cost)..' ms')
   end
  end
		if not ok then
			wipe(rows);status:SetText('Source unavailable')
			check('adventurePlan','failed',view,filter,tostring(summary):sub(1,120))
		else
			status:SetText(summary or '')
			check('adventurePlan','projected',view,#rows,filter)
		end
	elseif view=='Bank' then
		bank(mode,snapshot)
		if guild then
			local ok=sidebar[1].key=='Personal' and sidebar[2].key=='Guild' and sidebar[2]:IsShown()
			check('guildOptions',ok and 'observed' or 'mismatch',2,#groups.Bank,CPAPI.IsRetailVersion and 'Retail Personal and Guild' or 'Forever Personal and Guild')
		end
	end
	if grid and not related then
  if focusResult then
   local t=focusResult;focusResult=nil
   for i,r in ipairs(rows) do
    local x=r.item
    if (t.bag and t.bag==x.bag and t.slot==x.slot and t.link==x.link) or
      (not t.bag and (t==x or t.key and t.key==x.key or (t.id or t.quest or t.recipe) and t.id==x.id and t.recipe==x.recipe and t.quest==x.quest and t.source==x.source and t.difficulty==x.difficulty)) then
     table.remove(rows,i);table.insert(rows,1,r)
     folded[foldKey(r.section)]=false
     check('adventurePlan','observed',view,filter,'matched destination')
     break
    end
   end
  end
  if next(folded) or filter=='Current' then
   local cursor,closed,sizes=1,{},{}
  for _,entry in ipairs(rows) do
   local name=entry.section or ''
   sizes[name]=(sizes[name] or 0)+(entry.item.groupSize or 1)
  end
   for i=1,#rows do
    local entry=rows[i]
    local key=foldKey(entry.section)
    if folded[key]==nil and entry.collapsed then folded[key]=true end
    if not folded[key] or view~='Bank' and sizes[entry.section or '']==1 then rows[cursor]=entry;cursor=cursor+1
    elseif not closed[key] then
     closed[key]=true
     local label='Expand • '..(entry.section or filter)
     local function expand() folded[key]=false;render() end
     rows[cursor]={item={key=key,name=label,command=expand,inspect=true,icon=132092},section=entry.section,
      label=label,fn=expand,sort=key};cursor=cursor+1
    end
   end
   for i=#rows,cursor,-1 do rows[i]=nil end
  end
  if returnTo then
   local source=returnTo
   local function go() returnFromGrid(source) end
   table.insert(rows,1,{item={key='back',name='Back to '..source.view,command=go,inspect=true,icon=132092},
    label='Back to '..source.view,section='Return',fn=go,sort='back'})
  end
 end
 if grid and #rows==0 then
		if (emptyTitle:GetText() or '')=='' then emptyTitle:SetText('No matching items') end
		emptyIcon:SetTexture(art[view]);emptyIcon:Show()
	end
	local target
	if access and view=='Adventure' then
		if preferred and (not old or not old.access or old.access==preferred) then target=locate(preferred,'route')
		elseif old and old.access then target=locate(old.access,old.tag) end
		if target then
			local after=lanes[target+1] and lanes[target+1][1]
			if preferred and after and after.access==preferred and after.detail then visibleLane(target+1) end
			visibleLane(target)
		end
	end
	arrange()
 listPage(grid and type(preferred)=='number' and preferred or nil)
 if plan and plan.Visible and frame:IsShown() and not related then plan.Visible(view,filter,#rows) end
	local diaryRows
	if A.Chronicle then
  local ok,value=pcall(A.Chronicle.Show,view=='Chronicle',frame,control,selectControl,tabs[3])
  if ok then diaryRows=value
  else
   check('diaryView','failed',view,nil,'reader projection')
   if view=='Chronicle' then emptyTitle:SetText('Chronicle unavailable');emptyTitle:Show() end
  end
 end
	if target and current and old and old.access then focusLane(target,preferred~=nil) end
	if view=='Chronicle' then log('chronicle',diaryRows and 'displayed' or 'dataUnverified',diaryRows)
	else log(view:lower(),'displayed',#rows) end
end
function A.ToggleAccess(button)
	if not access or InCombatLockdown() or view~='Adventure' or not button:IsVisible() then return end
	local id=button.entry.access
	local want=access.Toggle(id)
	render(id)
	local n=locate(id,'route')
	local nextEntry=n and lanes[n+1] and lanes[n+1][1]
	local open=not not (nextEntry and nextEntry.access==id and nextEntry.detail)
	check('accessExpand',n and open==(want==id) and 'observed' or 'mismatch',id,open,'detail lanes')
end
local function schedule()
 if frame.refresh then return end
 local generation=revision
 local ticket={}
 frame.refresh=ticket
 C_Timer.After(frame.projectDelay or 0,function()
  if frame.refresh~=ticket then return end
  frame.refresh=nil
  if generation==revision and frame:IsShown() then render() end
 end)
end
function A.QuoteChanged()
 if A.Inspecting() then schedule() end
end
local function questChanged(id)
	if frame and frame:IsShown() and view=='Adventure' and access then access.Invalidate(id);schedule() end
end
function A.HistoryReady()
 if frame and frame:IsShown() and view=='Plan' and (filter=='Companions' or filter=='Search') then schedule() end
end
function A.Changed(which)
	if frame and frame:IsShown() and view==which then
  if frame.projectDelay then schedule() else render() end
 end
end
local resettingSearch
local function fitPanel()
	local scale=math.min(1,UIParent:GetWidth()/768,UIParent:GetHeight()/512)
	frame:SetScale(scale)
	if frame.GetScale then
		local seen=CPAPI.Scrub(frame:GetScale())
		check('adventureFit',not seen and 'unverified' or math.abs(scale-seen)<.001 and 'observed' or 'mismatch',scale,seen,view)
	end
end
local function setup()
	frame=CreateFrame('Frame','ConsolePortAdventurePanel',UIParent,'BasicFrameTemplateWithInset')
	frame:Hide();frame:SetSize(742,490);frame:SetPoint('CENTER');frame:SetFrameStrata('FULLSCREEN_DIALOG');frame:EnableMouse(true)
	frame.TitleText:SetText('Adventure');tinsert(UISpecialFrames,frame:GetName())
	local bg=frame:CreateTexture(nil,'BACKGROUND');bg:SetPoint('TOPLEFT',6,-22);bg:SetPoint('BOTTOMRIGHT',-6,6)
	bg:SetTexture('Interface\\FrameGeneral\\UI-Background-Rock');bg:SetVertexColor(.32,.29,.26)
	heading=text(frame,'GameFontNormalLarge','TOPLEFT',22,-78)
	status=text(frame,'GameFontHighlightSmall','BOTTOM',0,15)
	emptyTitle=text(frame,'GameFontNormalLarge','CENTER',82,-28);emptyIcon=texture(frame,nil,42,'CENTER',82,18)
	for i,label in ipairs(tabNames) do
		local b=control(frame,label,art[label],plan and 98 or 157,function() A.Open(label) end);tabs[i]=b;b:SetPoint('TOPLEFT',18+(i-1)*(plan and 101 or 170),-31)
	end
	frame.Tabs=tabs
	frame.NavigateBank=A.NavigateBank
	bankScroll=CreateFrame('EventFrame',nil,frame,'MinimalScrollBar')
	bankScroll:SetPoint('TOPRIGHT',-18,-131);bankScroll:SetPoint('BOTTOMRIGHT',-18,38)
	bankScroll:Hide()
	bankScroll:RegisterCallback(ScrollBarMixin.Event.OnScroll,function(_,value)
		if syncingScroll or not groups[view] or not bankRange or bankRange<=1 then return end
		local nextPage=1+math.floor(value*(bankRange-1)+.5)
		if nextPage~=page then page=nextPage;listPage() end
	end,frame)
	search=CreateFrame('EditBox',nil,frame,'InputBoxTemplate');search:SetAutoFocus(false);search:SetSize(185,23);search:SetPoint('TOPRIGHT',-53,-77)
	search.cpAdventureAction='Search';texture(search,'Interface\\Common\\UI-Searchbox-Icon',16,'LEFT',-21,0)
	placeholder=text(search,'GameFontDisableSmall','LEFT',4,0);placeholder:SetText('Search items')
	search:SetScript('OnTextChanged',function() page=1;if not resettingSearch and frame:IsShown() then if view=='Plan' and filter=='Search' and plan and plan.Invalidate then plan.Invalidate('query') end;log('search','filterChanged');if view=='Bank' then render() else schedule() end end end)
	search:SetScript('OnEscapePressed',search.ClearFocus)
	for i,delta in ipairs({-1,1}) do
		local b=control(frame,delta<0 and 'Scroll up' or 'Scroll down','Interface\\ChatFrame\\UI-ChatIcon-Scroll'..(delta<0 and 'Up' or 'Down')..'-Up',29,function() page=page+delta;listPage() end,true)
		b:SetPoint('RIGHT',-10,delta<0 and 30 or -30);arrows[i]=b
	end
	frame:EnableMouseWheel(true)
	frame:SetScript('OnMouseWheel',function(_,delta) if view=='Chronicle' then
  if not pcall(A.Chronicle.Scroll,delta) then check('diaryView','failed','scroll') end
  return
 end;page=page+(delta<0 and 1 or -1);listPage() end)
	frame:SetScript('OnHide',function(self)
		syncLauncher()
		if pulse then
			releasePulse()
			check('accessPulse',pulse:IsShown() and 'mismatch' or 'restored',false,pulse:IsShown(),'panel closed')
		end
		if guild then guild.Inspect(false) end
  if plan and plan.Invalidate then plan.Invalidate();plan.FocusItem(nil);plan.Filter(nil) end
  rememberGrid();wipe(gridLines);related=nil;returnTo=nil;revision=revision+1;frame.refresh=nil;frame.projectDelay=nil;frame.costReported=nil;wipe(folded)
		if groups[view] then
			local held=false
			for _,b in ipairs(cells) do
				if GameTooltip:IsOwned(b) then
					GameTooltip:Hide()
					held=held or GameTooltip:IsOwned(b)
				end
				b.entry=nil;b:Hide()
			end
			wipe(rows)
			check(filter=='Guild' and 'guildView' or 'bankView',held and 'mismatch' or 'restored',0,#rows,held and 'tooltip still owned' or 'panel closed')
		end
		if access then access.Close() end
		if A.Chronicle and not pcall(A.Chronicle.Show,false) then check('diaryView','failed','close') end
		self:UnregisterAllEvents();search:ClearFocus();log(view:lower(),'closed')
		if source and not source:IsForbidden() and not InCombatLockdown() and CPAPI.Scrub(source:IsVisible()) and ConsolePortCursor then
			ConsolePortCursor:SetCurrentNode(source,true)
			log(view:lower(),ConsolePortCursor:GetCurrentNode()==source and 'focusRestored' or 'focusUnverified')
		end
		source=nil
	end)
	frame:SetScript('OnEvent',function(_,event,id)
  if event=='MODIFIER_STATE_CHANGED' then
   if id=='LSHIFT' or id=='RSHIFT' or id=='SHIFT' then
    local b=GameTooltip:GetOwner()
    if b and not b:IsForbidden() and b.cpBankCell and cells[b.cpBankCell]==b then armoryCompare(b) end
   end
   return
  end
		if event=='PLAYER_REGEN_DISABLED' then frame:Hide()
  elseif event=='UNIT_AURA' then schedule()
		elseif event=='DISPLAY_SIZE_CHANGED' or event=='UI_SCALE_CHANGED' then fitPanel()
		elseif not access or view~='Adventure' or access.Event(event,id) then
   if plan and plan.Invalidate and (event=='ITEM_DATA_LOAD_RESULT' or event=='QUEST_LOG_UPDATE' or event=='MAJOR_FACTION_RENOWN_LEVEL_CHANGED') then plan.Invalidate(event) end
   schedule() end
	end)
	ConsolePort:AddInterfaceCursorFrame(frame)
end
local events={Armory={'MODIFIER_STATE_CHANGED','SKILL_LINES_CHANGED','ENCOUNTER_END','ENCOUNTER_LOOT_RECEIVED','EJ_LOOT_DATA_RECIEVED','ITEM_DATA_LOAD_RESULT','PLAYER_LEVEL_UP'},
 Recipes={'SKILL_LINES_CHANGED','NEW_RECIPE_LEARNED','ITEM_DATA_LOAD_RESULT'},Reputation={'UPDATE_FACTION','MERCHANT_SHOW','ITEM_DATA_LOAD_RESULT','MAJOR_FACTION_RENOWN_LEVEL_CHANGED'},
 Plan={'SKILL_LINES_CHANGED','MERCHANT_SHOW','TRADE_SKILL_LIST_UPDATE','NEW_RECIPE_LEARNED','ENCOUNTER_LOOT_RECEIVED','EJ_LOOT_DATA_RECIEVED','EJ_DIFFICULTY_UPDATE','MAJOR_FACTION_RENOWN_LEVEL_CHANGED','ZONE_CHANGED_NEW_AREA','ENCOUNTER_END','BAG_UPDATE_DELAYED','QUEST_LOG_UPDATE','ITEM_DATA_LOAD_RESULT','PLAYER_EQUIPMENT_CHANGED','UPDATE_FACTION'},Bank={'ITEM_DATA_LOAD_RESULT'},Adventure={'ITEM_DATA_LOAD_RESULT','WEEKLY_REWARDS_UPDATE','WEEKLY_REWARDS_ITEM_CHANGED','QUEST_LOG_UPDATE','GOSSIP_SHOW','GOSSIP_CLOSED'}}
if CPAPI.IsRetailVersion and C_LootJournal then table.insert(events.Armory,'LOOT_JOURNAL_ITEM_UPDATE') end
function A.Open(which,group,query,restorePage,restoreSlot)
	if InCombatLockdown() then log('adventure','combatRestricted',which);return end
	if not frame then setup() end
	if which=='Bank' then groups.Bank=bankGroups();if group and not tContains(groups.Bank,group) then log('bank','storageUnavailable',group);group=nil end end
	local opening=not frame:IsShown()
 revision=revision+1;frame.refresh=nil;frame.projectDelay=nil;frame.costReported=nil
 if query==nil then returnTo=nil;if plan and plan.FocusItem then plan.FocusItem(nil) end end
 if related then related=nil elseif not opening and query==nil then rememberGrid() end
 -- Route old Atlas links to the first live Plan page.
 if which=='Plan' and group=='Atlas' then group='Goals' end
 local last=memory[which]
 if last and not group and groups[which] and tContains(groups[which],last.filter) then group=last.filter end
	if opening then source=ConsolePortCursor and ConsolePortCursor:GetCurrentNode() end
	view=groups[which] and which or which=='Chronicle' and A.Chronicle and 'Chronicle' or 'Adventure';page=1;filter=group or (groups[view] and groups[view][1]) or 'All'
	if view=='Recipes' and plan and plan.PrimeRecipes then plan.PrimeRecipes() end
	if restorePage then page=restorePage elseif query==nil and last and filter==last.filter then page=last.page or 1 end
 frame:UnregisterAllEvents();frame:RegisterEvent('PLAYER_REGEN_DISABLED')
	if view~='Chronicle' then
		if CPAPI.IsEventValid('DISPLAY_SIZE_CHANGED') then frame:RegisterEvent('DISPLAY_SIZE_CHANGED') end
		if CPAPI.IsEventValid('UI_SCALE_CHANGED') then frame:RegisterEvent('UI_SCALE_CHANGED') end
	end
	for _,event in ipairs(events[view] or groups[view] and events.Bank or {}) do if CPAPI.IsEventValid(event) then frame:RegisterEvent(event) end end
	if access then
		if view=='Adventure' then
			access.Open(questChanged)
			for _,event in ipairs(access.events) do if CPAPI.IsEventValid(event) then frame:RegisterEvent(event) end end
		else access.Close() end
	end
	if view=='Adventure' and plan and plan.Buffs and frame.RegisterUnitEvent then frame:RegisterUnitEvent('UNIT_AURA','player') end
 if launcher then launcher:Hide() end
 log('navigation','tabSelected',view)
	fitPanel()
	search:ClearFocus()
	if search:GetText()~='' then
		resettingSearch=true
		search:SetText('')
		resettingSearch=nil
		local cleared=search:GetText()=='' and not (search.HasFocus and search:HasFocus())
		check('bankFilter',not cleared and 'mismatch' or search.HasFocus and 'restored' or 'unverified',true,cleared,'tab change')
	end
	if query and query~='' then resettingSearch=true;search:SetText(query);resettingSearch=nil end
 if restorePage and filter=='Item' then page=restorePage end
 if plan and plan.RememberView then plan.RememberView(view,filter) end
 frame:Show()
 render(restoreSlot)
	if ConsolePortCursor and ConsolePortCursor:IsShown() then
		for _,b in ipairs(tabs) do if b.label==view then
    local cell=last and last.index and cells[last.index]
    local focus=cell and cell:IsShown() and cell.entry and (cell.entry.sort or cell.entry.item.link)==last.key and cell or b
    if restoreSlot and cells[restoreSlot] and cells[restoreSlot]:IsShown() then focus=cells[restoreSlot] end
   ConsolePortCursor:SetCurrentNode(focus,true);log('navigation',ConsolePortCursor:GetCurrentNode()==focus and 'tabFocused' or 'focusUnverified',view);break end end
		if view=='Chronicle' and A.Chronicle.Focus and not pcall(A.Chronicle.Focus) then check('diaryView','failed','focus') end
	end
end
CPAPI.OpenAdventure=A.Open
local function attach()
	if not CharacterFrame or not PaperDollFrame or CharacterFrame.ConsolePortAdventure then return end
	local entry=CreateFrame('Button',nil,PaperDollFrame)
	entry:SetSize(104,24)
	entry:SetPoint('BOTTOMRIGHT',CharacterFrame,'BOTTOMRIGHT',-13,5)
	entry:SetFrameLevel(math.max(PaperDollFrame:GetFrameLevel(),CharacterFrame:GetFrameLevel())+4)
	entry.fill=tint(entry,.17,.14,.085,.98)
	local edge=entry:CreateTexture(nil,'ARTWORK');edge:SetColorTexture(.74,.57,.27,1);edge:SetHeight(1)
	edge:SetPoint('BOTTOMLEFT');edge:SetPoint('BOTTOMRIGHT')
	local label=text(entry,'GameFontNormal','CENTER',0,0);label:SetText('Adventure')
	entry:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2','ADD')
	entry:SetPushedTexture('Interface\\Buttons\\UI-Quickslot-Depress')
	entry.cpAdventureAction='Open Adventure'
	entry:SetScript('OnClick',function(self) if self:IsVisible() then A.Open('Adventure') end end)
	launcher=entry
	entry:HookScript('OnHide',function(self)
		local cursor=ConsolePortCursor
		if cursor and cursor:GetCurrentNode()==self then cursor:Refresh() end
		log('character',cursor and cursor:GetCurrentNode()==self and 'launcherFocusUnverified' or 'launcherHidden')
	end)
	entry:HookScript('OnShow',function(self)
		log('character',self:IsVisible() and self:GetHighlightTexture() and self:GetPushedTexture() and label:GetText()=='Adventure' and 'launcherRegionsReady' or 'launcherRegionsUnverified')
	end)
	CharacterFrame.ConsolePortAdventure=entry
	local stats=CharacterFrame.GetStatsPane and CharacterFrame:GetStatsPane()
	if stats then
		stats:HookScript('OnHide',syncLauncher)
		stats:HookScript('OnShow',syncLauncher)
	end
	PaperDollFrame:HookScript('OnHide',syncLauncher)
	PaperDollFrame:HookScript('OnShow',syncLauncher)
	if PaperDollFrame_SetSidebar then hooksecurefunc('PaperDollFrame_SetSidebar',syncLauncher) end
	syncLauncher()
	log('character',entry:IsVisible() and entry:GetHighlightTexture() and entry:GetPushedTexture() and label:GetText()=='Adventure' and 'launcherRegionsReady' or 'launcherRegionsUnverified')
end
if CharacterFrame and PaperDollFrame then attach() elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
	EventUtil.ContinueOnAddOnLoaded('Blizzard_CharacterUI',attach)
end
SLASH_CPVRADVENTURE1='/cpadventure';SlashCmdList.CPVRADVENTURE=function() A.Open('Adventure') end
