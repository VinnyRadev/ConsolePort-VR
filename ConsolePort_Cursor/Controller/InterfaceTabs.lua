-- Tab shortcuts for panels currently owned by the ConsolePort interface cursor.
-- Use the panel's own ordered controls; never treat purchase or action buttons as tabs.
local env, db = CPAPI.GetEnv(...)
local cursor, input, stack = env.Cursor, db.Input, ConsolePortUIStackHandler
local keys = {'PADLSHOULDER','PADRSHOULDER'}
local panels = {ConsolePortAdventurePanel=true,CharacterFrame=true,PlayerSpellsFrame=true,SpellBookFrame=true,PlayerTalentFrame=true,
	ProfessionsFrame=true,CollectionsJournal=true,AchievementFrame=true,LegacySystemFrame=true,BankFrame=true,
	AuctionHouseFrame=true,AuctionFrame=true,ConsolePortBugReader=true,EncounterJournal=true,
	PVEFrame=true,MerchantFrame=true,MailFrame=true,InspectFrame=true}
panels.FriendsFrame,panels.CommunitiesFrame,panels.QuestMapFrame,panels.SettingsPanel=true,true,true,true
local claims, hints, armed, nativeTargets = {}, {}, {}, {}
local function rootOf(node)
	if not node or node:IsForbidden() or InCombatLockdown() or cursor.isCombatPaused or not cursor:IsShown()
		or db.Mouse and (db.Mouse.desktopInput or db.Mouse.nativeQueuePointer)
		or stack:IsCursorObstructed() or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
		or Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu() then return end
	for _,name in ipairs(env.StaticPopupStack or {}) do
		if _G[name] and _G[name]:IsVisible() and not (env.IsDeferredOffer and env.IsDeferredOffer(_G[name])) then return end
	end
	if CPAPI.IsCamelotVersion then
		local panel,modal,native=stack:GetForeverPanel()
		if native or modal or stack.IsNativeNode(node) then return end
	end
	local bank = BankFrame and BankFrame.BankPanel
	if bank and bank.TabSettingsMenu and bank.TabSettingsMenu:IsVisible() then return end
	if CollectionsJournal and CollectionsJournal:IsVisible() then
		local parent=node
		while parent and not parent:IsForbidden() do
			if parent==CollectionsJournal then
				if CPAPI.IsNativeNavigationActive and CPAPI.IsNativeNavigationActive()
					and parent.TabIndicators and parent.TabIndicators:IsVisible() then return end
				return parent
			end
			parent=parent:GetParent()
		end
	end
	while node and not node:IsForbidden() and node:IsVisible() do
		if CPAPI.IsNativeNavigationActive and CPAPI.IsNativeNavigationActive() and node.TabIndicators and node.TabIndicators:IsVisible() then return end
		local name=node:GetName()
		if name and panels[name] and node==_G[name] then return node end
		-- Standard Blizzard tab-system owners also occur on embedded pages.
		if (node.TabSystem and node.GetTabButton and node.TabSystem.tabs) or node.bankPageTabPool then return node end
		if node==ConsolePortConfig or node==PetBattleFrame then return end
		node=node:GetParent()
	end
end

local function pageOrder(a,b)
	if a.bankType~=b.bankType then return a.bankType<b.bankType end
	return a.pageNumber<b.pageNumber
end
local function destinations(root)
 -- The tab strip owns shoulders as usual. Inside the book use the same
 -- press/release owner for page arrows, even at a chapter boundary.
 if root==ConsolePortAdventurePanel and root.BookTurns then
  local left,right,inside=root.BookTurns(cursor:GetCurrentNode())
  if inside then return left,right,nil,true end
 end
	local tabs, selected = root.Tabs, root.selectedTab
    local system=root.TabSystem or root.tabSystem
	if root==ConsolePortBugReader then
		tabs,selected=root.vrViewButtons,root.vrViewIndex
	elseif root==CollectionsJournal then
		selected=CollectionsJournal_GetTab and CollectionsJournal_GetTab(root) or root.selectedTab
		tabs={}
		for i=1,32 do
			local tab=_G['CollectionsJournalTab'..i] or root['Tab'..i] or root.Tabs and root.Tabs[i]
			if tab then tabs[#tabs+1]=tab end
		end
	elseif root==LegacySystemFrame then
		selected=root.currentPage
	elseif system and system.tabs then
        tabs,selected=system.tabs,system.selectedTabID
    elseif root==SettingsPanel and root.GameTab then
        tabs={root.GameTab, root.AddOnsTab}
        selected=root.tabsGroup and root.tabsGroup:GetSelectedButtons()[1]
    elseif root==QuestMapFrame and root.TabButtons then
        tabs=root.TabButtons
    elseif root==CommunitiesFrame and root.ChatTab then
        tabs={root.ChatTab,root.RosterTab,root.GuildBenefitsTab,root.GuildInfoTab}
	elseif root.ModeTabs and root.ModeTabs.Tabs then
		tabs,selected=root.ModeTabs.Tabs,nil
	elseif root.rightProfessionTabs then
		tabs,selected={root.ProfessionsOverviewTab},nil
		for _,tab in ipairs(root.rightProfessionTabs) do tabs[#tabs+1]=tab end
	elseif root.bankPageTabPool then
		tabs,selected={},nil
		for tab in root.bankPageTabPool:EnumerateActive() do
			if tab.pageNumber and tab.bankType then tabs[#tabs+1]=tab end
		end
		table.sort(tabs,pageOrder)
	elseif root==EncounterJournal and root.dungeonsTab then
		tabs={}
		for _,name in ipairs({'JourneysTab','MonthlyActivitiesTab','suggestTab','dungeonsTab','raidsTab','LootJournalTab','TutorialsTab'}) do
			if root[name] then tabs[#tabs+1]=root[name] end
		end
	elseif not tabs then
		tabs={}
		local name=root:GetName()
		for i=1,32 do
			local tab=root['Tab'..i] or (name and _G[name..'Tab'..i])
			if tab then tabs[#tabs+1]=tab end
		end
	end
	local previous,current
	for i,tab in ipairs(tabs or {}) do
		if tab and not tab:IsForbidden() then
			local id=tab.GetTabID and tab:GetTabID() or tab.GetID and tab:GetID()
			if not id or id==0 then id=i end
			if tab==selected or id==selected or (not selected and
                (tab.SelectedTexture and tab.SelectedTexture:IsShown() or tab.GetChecked and tab:GetChecked()
                or tab.IsSelected and tab:IsSelected())) then
				current=tab
			elseif tab:IsVisible() and (tab.Click or tab.customMouseUpHandler) and (not tab:IsProtected() or root==CollectionsJournal and CPAPI.IsRetailVersion)
				and not tab.isDisabled and (not tab.IsEnabled or tab:IsEnabled())
				and (not tab.IsForceDisabled or not tab:IsForceDisabled()) then
				if current then return previous,tab,current end
				previous=tab
			end
		end
	end
	if current then return previous,nil,current end
end

local function bindingAvailable(key)
    local effective=GetBindingAction(key,true)
    local saved=GetBindingAction(key)
    if effective==saved or db.Layers and db.Layers:GetAttribute('base-'..key)==effective then return true end
    -- Friendly targeting can be wrapped by the gameplay unit-menu hold shortcut.
    -- Match its actual button and bound action; other overrides keep ownership.
    local menu=db.UnitMenuSecure
    if menu then
        for _,entry in pairs(menu.Bindings) do
            if entry.binding==saved and entry.button and
                effective=='CLICK '..entry.button:GetName()..':'..key then return true end
        end
    end
    return false
end

local function available(key)
	if db.Gamepad.Index.Modifier.Owner[key] or db.Gamepad.IsNativeMouseClickKey and db.Gamepad:IsNativeMouseClickKey(key,'')
		or db.Gamepad.IsPointerClickChord and db.Gamepad:IsPointerClickChord(key)
		or GetCVar('GamePadCursorLeftClick')==key or GetCVar('GamePadCursorRightClick')==key then return false end
	for _,setting in ipairs({'UICursorLeftClick','UICursorRightClick','UICursorSpecial','UICursorCancel'}) do
		if key==db(setting) then return false end
	end
	return true
end

local function release(i)
	nativeTargets[i]=nil
	armed[i]=nil
	if hints[i] then hints[i]:Hide() end
	local widget=claims[i]
	claims[i]=nil
	if widget then
		widget:ClearOverride(env.InterfaceTabs)
		if CPAPI.JournalReadback then CPAPI.JournalReadback('tabRelease',widget,env.InterfaceTabs,i) end
	end
end

local function hint(i,target)
	local label=hints[i]
	if not target then if label then label:Hide() end;return end
	if label and label:GetParent()==target and label:IsShown() and label.tabDevice==db.Gamepad.Active then return end
	if not label then
		label=UIParent:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
		hints[i]=label
	end
	label.tabDevice=db.Gamepad.Active
	label:SetParent(target)
	label:ClearAllPoints()
	label:SetPoint('BOTTOM',target,'TOP',0,0)
	label:SetText(db.Hotkeys:GetButtonSlugForChord(keys[i]) or keys[i])
	label:Show()
end

local function press(i,down)
	local root=rootOf(cursor:GetCurrentNode())
	if CPAPI.IsRetailVersion and root and (root==EncounterJournal or root==CollectionsJournal) then armed[i]=nil;return end
	local left,right,_,book
	if root then left,right,_,book=destinations(root) end
	local target=i==1 and left or nil
	if i==2 then target=right end
	if down then
		armed[i]=target and {root=root,target=target,bankType=target.bankType,page=target.pageNumber}
		return
	end
	local start=armed[i]; armed[i]=nil
	if not start or not target or root~=start.root or target~=start.target or target.bankType~=start.bankType
		or target.pageNumber~=start.page or not available(keys[i]) then return end
	if root==LegacySystemFrame then
		target:OnMouseUp('LeftButton',true)
		if root.currentPage~=target:GetID() then
			CPAPI.JournalFinding('navigation','LEGACY_TAB_UNCHANGED',target:GetID(),root.currentPage,
				'confirmed failure','InterfaceTabs','warning')
		else CPAPI.JournalEvent('navigation','LEGACY_TAB_SELECTED',root.currentPage) end
	elseif target.Click then target:Click('LeftButton')
	else target:OnMouseUp('LeftButton',true) end
	if root==CollectionsJournal then
		local actual=CollectionsJournal_GetTab and CollectionsJournal_GetTab(root) or root.selectedTab
		if actual~=target:GetID() then
			CPAPI.JournalFinding('navigation','COLLECTION_TAB_UNCHANGED',target:GetID(),actual or 'unobservable',
				actual and 'confirmed failure' or 'insufficient evidence','InterfaceTabs','warning')
			cursor:UpdateInterfaceTabs(cursor:GetCurrentNode());return
		end
		CPAPI.JournalEvent('navigation','collections tab observed',actual)
	end
	-- The native tab handler may have opened a dialog or transferred focus.
	local node=cursor:GetCurrentNode()
	if not book and not (root==ConsolePortAdventurePanel and node and node.diary) and not target:IsForbidden() and rootOf(target)==root
		and (not node or not node:IsVisible() or rootOf(node)==root) then
		if not cursor:SetCurrentNode(target,true) then cursor:RefreshToFrame(root,true) end
	end
	cursor:UpdateInterfaceTabs(cursor:GetCurrentNode())
end

-- Observe the physical shoulder's target and read the selected page after release.
-- A tab callback alone can also come from a mouse click or a programmatic change.
local shoulderAttempts={}
function cursor:ObserveCollectionShoulder(button,up)
	local i=button==keys[1] and 1 or button==keys[2] and 2
	if not i then return end
	if not up then
		local target=nativeTargets[i]
		if target and CollectionsJournal and rootOf(self:GetCurrentNode())==CollectionsJournal then
			shoulderAttempts[i]=target:GetID()
		else shoulderAttempts[i]=nil end
		return
	end
	local expected=shoulderAttempts[i]
	if not expected then return end
	shoulderAttempts[i]=nil
	RunNextFrame(function()
		if not CollectionsJournal:IsVisible() then return end
		local actual=CollectionsJournal_GetTab and CollectionsJournal_GetTab(CollectionsJournal) or CollectionsJournal.selectedTab
		if actual~=expected then
			CPAPI.JournalFinding('navigation','COLLECTION_TAB_UNCHANGED',expected,actual or 'unobservable',
				actual and 'confirmed failure' or 'insufficient evidence','Collections shoulder release','warning')
		else CPAPI.JournalEvent('navigation','collections shoulder destination observed',actual) end
	end)
end
-- Panel travel uses the same command modifier as scroll. Never click a
-- candidate to acquire focus, including purchase and point-spending controls.
local paneClaims, paneArmed = {}, {}
local lastFocus = setmetatable({}, {__mode='kv'})
local function visible(f)
	return f and f.IsVisible and not f:IsForbidden() and CPAPI.Scrub(f:IsVisible())
end
local function under(f,parent)
	if not parent then return false end
	while f and f~=UIParent and not f:IsForbidden() do
		if f==parent then return true end
		f=f:GetParent()
	end
	return false
end
local function trace(phase,kind,reason)
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('panelTravel',phase,kind,reason) end
end
local function allowed(node)
	if not input.GetActiveWidget or not node or not node.IsVisible or not visible(node) or cursor.isCombatPaused or InCombatLockdown()
		or not cursor:IsShown() or cursor.mousePointerPriority or cursor.listingSession
		or db.Mouse and (db.Mouse.desktopInput or db.Mouse.nativeQueuePointer)
		or stack:IsCursorObstructed() or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
		or Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu()
		or env.ActiveTrainerMenu and env.ActiveTrainerMenu()
		or CPAPI.GetTalentPlannerPanel and CPAPI.GetTalentPlannerPanel()
		or CPAPI.IsNativeNavigationActive and CPAPI.IsNativeNavigationActive() then return false end
	if CPAPI.IsCamelotVersion and (cursor.foreverModal or stack.IsNativeNode(node)) then return false end
	for _,name in ipairs(env.StaticPopupStack or {}) do
		local popup=_G[name]
		if visible(popup) and not (env.IsDeferredOffer and env.IsDeferredOffer(popup)) then return false end
	end
	return true
end
local function section(node)
	if not allowed(node) then return end
	local f=node
	while f and f~=UIParent and not f:IsForbidden() do
		if f==StackSplitFrame then return 'Split',f end
		if f==ColorPickerFrame then return 'Color',f end
		if f==QuestMapFrame or f==WorldMapFrame then
			if not env.InteriorFocus and visible(WorldMapFrame) then return 'Map',WorldMapFrame end
			return
		end
		if f==ProfessionsFrame or f==ProfessionsCustomerOrdersFrame or f==ClassTrainerFrame then return 'Craft',f end
		if f==StableFrame or f==PetStableFrame then return 'Stable',f end
		if f==LegacySystemFrame and CPAPI.IsCamelotVersion then return 'Legacy',f end
		if f==TransmogFrame then
			if not visible(f.OutfitPopup) then return 'Appearance',f end
			return
		end
		if f==MerchantFrame or f==TradeFrame or f==ContainerFrameCombinedBags or f==KeyRingFrame
			or (f:GetName() or ''):match('^ContainerFrame%d+$') then return 'Bags',f end
		if f==BarberShopFrame or f==CharCustomizeFrame then return 'Barber',f end
		if f==FriendsFrame or f==CommunitiesFrame or f==RaidFrame or f==ChannelFrame then return 'Social',f end
		if f==PlayerSpellsFrame or f==SpellBookFrame or f==MacroFrame then return 'Book',f end
		f=f:GetParent()
	end
	-- A standalone slider may also be offered by Blizzard Settings.
	if SettingsPanel and under(node,SettingsPanel) and node:IsObjectType('Slider') then return 'Value',SettingsPanel end
end
-- Prefer an actual quest entry only on a fresh map acquisition. Respect
-- remembered focus, popups and map-only modes. Reuse this scan's node records.
function env.InitialQuestNode(records,proposed)
	if not records or not proposed or not visible(QuestMapFrame) or not visible(WorldMapFrame)
		or not under(proposed.node,WorldMapFrame) or not allowed(proposed.node) or env.InteriorFocus
		or visible(QuestMapFrame.DetailsFrame) or WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
	for _,entry in ipairs(records) do
		local item=entry.node
		if visible(item) and under(item,QuestMapFrame) and CPAPI.Scrub(item.questID)
			and (not item.IsEnabled or item:IsEnabled()) then return entry end
	end
end
local function panes(kind,root)
	local list={}
	local function add(f)
		if visible(f) then
			for i=1,#list do if list[i]==f then return end end
			list[#list+1]=f
		end
	end
	if kind=='Map' then
		local log=root.QuestLog or QuestMapFrame
		if visible(log) then add(log) end
		add(root.ScrollContainer)
		add(root.NavBar)
	elseif kind=='Bags' then
		add(MerchantFrame)
		if visible(TradeFrame) then
			add(TradeFrame)
			add(TradePlayerInputMoneyFrame)
			add(TradeFrameTradeButton)
		end
		add(ContainerFrameCombinedBags)
		for i=1,NUM_CONTAINER_FRAMES or 13 do add(_G['ContainerFrame'..i]) end
		add(KeyRingFrame)
	elseif kind=='Craft' then
		local page=root.CraftingPage
		if visible(page) then
			add(page.RecipeList);add(page.SchematicForm);add(page.CreateMultipleInputBox);add(page.CreateButton)
		end
		add(root.BookPage);add(root.SpecPage);add(root.OrdersPage)
		add(root.BrowseOrders);add(root.Form);add(root.MyOrdersPage)
		add(root.ScrollBox);add(root.TrainButton)
	elseif kind=='Stable' then
		if root==PetStableFrame then
			add(PetStableCurrentPet);add(PetStableStabledPet1);add(PetStableStabledPet2);add(root.purchaseButton)
		else
			add(root.ActivePetList);add(root.StabledPetList);add(root.PetInfo);add(root.PetModelScene)
		end
	elseif kind=='Legacy' then
		local challenges,tree=root.ChallengesPage,root.TreePage
		if visible(challenges) then add(challenges.CategoryList);add(challenges.DetailPane) end
		if visible(tree) then add(tree.LegacyTreeSelectionPanel);add(tree.LegacyTreeTraitPanel) end
		add(root.RewardTrackPage)
	elseif kind=='Appearance' then
		add(root.OutfitCollection);add(root.CharacterPreview);add(root.WardrobeCollection);add(root.ApplyButton)
	elseif kind=='Barber' then
		add(CharCustomizeFrame);add(BarberShopFrame and BarberShopFrame.BodyTypes)
		add(BarberShopFrame and BarberShopFrame.ResetButton);add(BarberShopFrame and BarberShopFrame.AcceptButton)
	elseif kind=='Book' then
		local book=root.SpellBookFrame or root
		add(book.CategoryTabSystem);add(book.PagedSpellsFrame);add(book.SpellBookFrame)
		add(root.MacroSelector);add(MacroFrameText);add(root.TabSystem)
	elseif kind=='Social' then
		add(root.CommunitiesList);add(root.MemberList);add(root.Chat);add(root.ChatTab);add(root.RosterTab)
		if root==FriendsFrame then add(FriendsListFrame);add(FriendsFrameAddFriendButton);add(FriendsFrameSendMessageButton) end
		add(root.ScrollBox);add(root.ChannelList);add(root.RosterFrame)
	end
	return list
end
local function valueKind(node,kind)
	if kind=='Split' then return 'Split' end
	if node:IsProtected() or node.IsEnabled and not node:IsEnabled() then return end
	if node:IsObjectType('Slider') and node.GetMinMaxValues and node.SetValue and node.GetValue then return 'Slider' end
	if node.Increment and node.Decrement and node.GetMinValue and node.GetMaxValue and node.GetValue then return 'Count' end
end
local function adjust(node,root,kind,step)
	if kind=='Split' then
		local arrow=root[step<0 and 'LeftButton' or 'RightButton']
		if not visible(arrow) or arrow:IsProtected() or not arrow:IsEnabled() then return end
		local old=root.split
		arrow:Click()
		return old and root.split and (root.split-old)*step>0
	end
	local before=CPAPI.Scrub(node:GetValue())
	local lo,hi
	if kind=='Slider' then lo,hi=node:GetMinMaxValues() else lo,hi=node:GetMinValue(),node:GetMaxValue() end
	lo,hi=CPAPI.Scrub(lo),CPAPI.Scrub(hi)
	if type(before)~='number' or type(lo)~='number' or type(hi)~='number' or hi<=lo then return end
	if step<0 and before<=lo or step>0 and before>=hi then return nil,'limit' end
	if kind=='Count' then
		if step<0 then node:Decrement() else node:Increment() end
	else
		local size=node.GetValueStep and CPAPI.Scrub(node:GetValueStep())
		if not size or size<=0 then size=(hi-lo)/100 end
		node:SetValue(math.max(lo,math.min(hi,before+size*step)))
	end
	local after=CPAPI.Scrub(node:GetValue())
	return type(after)=='number' and (after-before)*step>0
end
local function focusPane(node,kind,root,step)
	local nodes=LibStub('ConsolePortNode')
	local list=panes(kind,root)
	local count,start=#list,step>0 and 0 or 1
	for i,part in ipairs(list) do
		if under(node,part) then
			start=i
			if part~=TradeFrame or not (under(node,TradePlayerInputMoneyFrame) or under(node,TradeFrameTradeButton)) then
				lastFocus[part]=node
				break
			end
		end
	end
	for offset=1,count do
		local index=(start-1+step*offset)%count+1
		local target=list[index]
		if not under(node,target) or target==TradeFrame and index~=start then
			local best
			for _,record in ipairs(nodes(target)) do
				local candidate=record.node
				if visible(candidate) and under(candidate,target) and (not candidate.IsEnabled or candidate:IsEnabled())
					and (target~=TradeFrame or not (under(candidate,TradePlayerInputMoneyFrame) or under(candidate,TradeFrameTradeButton))) then
					if candidate==lastFocus[target] then best=candidate;break end
					if not best or (kind=='Map' and CPAPI.Scrub(candidate.questID) and not CPAPI.Scrub(best.questID)) then best=candidate end
				end
			end
			if best and cursor:SetCurrentNode(best,true) then
				return cursor:GetCurrentNode()==best and visible(best)
			end
		end
	end
	return nil,'no eligible destination'
end
local function marker(node,map,step)
	local nodes=LibStub('ConsolePortNode')
	local pins={}
	for _,pool in pairs(map.pinPools or {}) do
		for pin in pool:EnumerateActive() do
			if visible(pin) and pin:IsMouseEnabled() and nodes.IsRelevant(pin) and under(pin,map.ScrollContainer)
				and (pin:GetScript('OnEnter') or pin:GetScript('OnMouseUp') or pin:IsObjectType('Button')) then
				local x,y=CPAPI.Scrub(pin:GetCenter())
				if x and y and nodes.IsDrawn(pin,map.ScrollContainer) then
					pins[#pins+1]={pin=pin,x=x,y=y,order=#pins+1}
				end
			end
		end
	end
	table.sort(pins,function(a,b)
		if a.x~=b.x then return a.x<b.x end
		if a.y~=b.y then return a.y>b.y end
		return a.order<b.order
	end)
	local start=step>0 and 0 or 1
	for i,row in ipairs(pins) do if under(node,row.pin) then start=i;break end end
	for i=1,#pins do
		local pin=pins[(start-1+step*i)%#pins+1].pin
		if not under(node,pin) and cursor:SetCurrentNode(pin,true) then return cursor:GetCurrentNode()==pin end
	end
	return nil,'no alternate visible pin'
end
local function route(node,kind,root,action,step)
	if action=='Panel' then return focusPane(node,kind,root,step) end
	if action=='Pin' then return marker(node,root,step) end
	if action=='Zoom' then
		local canvas=root.ScrollContainer
		local before=canvas:GetCanvasScale()
		if step>0 then canvas:ZoomIn() else canvas:ZoomOut() end
		if canvas:GetCanvasScale()~=before then return true end
		return nil,'animated or at limit'
	end
	return adjust(node,root,action,step)
end
local function releasePane(i)
	local claim=paneClaims[i]
	paneClaims[i],paneArmed[i]=nil,nil
	if claim then
		claim.widget:ClearOverride(env.InterfaceTabs)
		if CPAPI.JournalReadback then CPAPI.JournalReadback('tabRelease',claim.widget,env.InterfaceTabs,i) end
	end
end
local function paneInput(i,down)
	local claim=paneClaims[i]
	if not claim then return end
	local node=cursor:GetCurrentNode()
	local kind,root=section(node)
	local armed=paneArmed[i]
	paneArmed[i]=nil
	if node~=claim.node or root~=claim.root or kind~=claim.kind or input:GetActiveWidget(claim.key,env.InterfaceTabs)~=claim.widget then
		trace('restricted',claim.action,'focus or binding changed');return
	end
	if down then
		paneArmed[i]=claim
		trace('input',claim.action,kind)
	elseif armed==claim then
		local action=claim.action
		if action~='Panel' and action~='Pin' and action~='Zoom' and valueKind(node,kind)~=action then
			trace('restricted',action,'control unavailable');return
		end
		trace('requested',action,kind)
		local ok,changed,limit=pcall(route,node,kind,root,action,claim.step)
		trace(not ok and 'rejected' or changed and 'observed' or 'unverified',action,ok and (limit or kind) or 'native control failure')
	end
end
local function configurePane(i,key,action,step,node,kind,root)
	local old=paneClaims[i]
	if old and old.key==key and old.action==action and old.root==root and old.kind==kind
		and available(key) and input:GetActiveWidget(key,env.InterfaceTabs)==old.widget then
		-- A marker or recipe change disarms the old press without rebinding the same chord.
		if old.node~=node then paneArmed[i]=nil;old.node=node end
		return
	end
	if old then releasePane(i) end
	if not key or not action or input:IsOverrideActive(key) or not available(key) or not bindingAvailable(key) then return end
	local widget=input:SetCommand(key,env.InterfaceTabs,true,'LeftButton','PanelTravel',
		function(_,down) paneInput(i,down) end,nil,function() paneArmed[i]=nil end)
	if widget then paneClaims[i]={key=key,action=action,node=node,kind=kind,root=root,step=step,widget=widget} end
end
function cursor:UpdatePanelTravel(node)
	local kind,root=section(node)
	if not kind and not next(paneClaims) then return end
	local mod=kind and db('UImodifierCommands')
	if type(mod)~="string" or mod=='' or mod=='NONE' then
		for i=1,6 do if paneClaims[i] then releasePane(i) end end
		return
	end
	local action=valueKind(node,kind)
	if not action and kind~='Split' and kind~='Color' then
		local choices=panes(kind,root)
		if #choices>1 or (#choices==1 and not under(node,choices[1])) then action='Panel' end
	end
	local map=kind=='Map' and root.ScrollContainer
	local canvas=map and under(node,map) and not map:IsProtected()
	local zoom=canvas and map.ZoomIn and map.ZoomOut and map.GetCanvasScale and 'Zoom'
	local pin=canvas and root.pinPools and 'Pin'
	if pin then
		for i=1,2 do if claims[i] then release(i) end end
	end
	configurePane(1,mod..'-PADDLEFT',action,-1,node,kind,root)
	configurePane(2,mod..'-PADDRIGHT',action,1,node,kind,root)
	configurePane(3,mod..'-PADDUP',zoom,1,node,kind,root)
	configurePane(4,mod..'-PADDDOWN',zoom,-1,node,kind,root)
	configurePane(5,keys[1],pin,-1,node,kind,root)
	configurePane(6,keys[2],pin,1,node,kind,root)
end
function cursor:PanelTravelHint(node,glyph)
	local text
	for i=1,6 do
		local claim=paneClaims[i]
		if claim and claim.node==node and input:GetActiveWidget(claim.key,env.InterfaceTabs)==claim.widget
			and CPAPI.GetBindingAction(claim.key,true)=='CLICK '..claim.widget:GetName()..':LeftButton' then
			local action=claim.action
			local name=action=='Panel' and 'Panel' or action=='Pin' and 'Marker' or action=='Zoom' and 'Zoom' or 'Value'
			local hint=glyph(claim.key,name..(claim.step<0 and ' -' or ' +'))
			if hint then text=text and text..'   '..hint or hint end
		end
	end
	return text
end
-- Only edge-pan from a drawn map node if ordinary navigation found no destination.
function cursor:PanMapEdge(node,direction)
	if not paneClaims[3] or paneClaims[3].node~=node or section(node)~='Map' then return end
	local canvas=WorldMapFrame.ScrollContainer
	if not canvas.SetPanTarget or canvas:IsProtected() or not canvas.CanPan or not canvas:CanPan() then return end
	local x,y=canvas.targetScrollX,canvas.targetScrollY
	if not x or not y or not canvas.scrollXExtentsMin or not canvas.scrollYExtentsMin then return end
	local dx=direction=='LEFT' and -1 or direction=='RIGHT' and 1 or 0
	local dy=direction=='UP' and -1 or direction=='DOWN' and 1 or 0
	local nx=Clamp(x+dx*.06,canvas.scrollXExtentsMin,canvas.scrollXExtentsMax)
	local ny=Clamp(y+dy*.06,canvas.scrollYExtentsMin,canvas.scrollYExtentsMax)
	if x~=nx or y~=ny then
		canvas:SetPanTarget(nx,ny)
		trace('requested','Pan','native camera interpolation')
	end
end
function env.PanelBack(node)
	if not node or not (QuestMapFrame and WorldMapFrame) or not under(node,QuestMapFrame) then return end
	local details=QuestMapFrame.DetailsFrame
	local button=visible(details) and details.BackFrame and details.BackFrame.BackButton
	if visible(button) and not button:IsProtected() and button:IsEnabled() and button.Click and allowed(node) then
		return function()
			if cursor:GetCurrentNode()~=node or not allowed(node) or not visible(button) or button:IsProtected() or not button:IsEnabled() then return end
			trace('requested','Back','quest details')
			button:Click('LeftButton')
			trace(visible(QuestMapFrame) and not visible(details) and 'observed' or 'unverified','Back','details visibility')
			if visible(QuestMapFrame) and not visible(details) and cursor:IsShown() and not InCombatLockdown()
				and (not cursor:GetCurrentNode() or cursor:GetCurrentNode()==node) then cursor:RefreshToFrame(QuestMapFrame,true) end
		end
	end
end

env.InterfaceTabs=CreateFrame('Frame',nil,cursor)
function cursor:UpdateInterfaceTabs(node)
	self:UpdatePanelTravel(node)
	local root=rootOf(node)
	local left,right,_,book
	if root then left,right,_,book=destinations(root) end
	for i,key in ipairs(keys) do
		local target=i==1 and left or nil
		if i==2 then target=right end
		local widget=claims[i]
		if widget and not widget:HasOwner(env.InterfaceTabs) then claims[i]=nil;widget=nil end
		local nativeTarget=CPAPI.IsRetailVersion and root and (root==EncounterJournal or root==CollectionsJournal) and target or nil
		if nativeTargets[i]~=nativeTarget and widget then release(i);widget=nil end
		if not (book or left or right) or not available(key) or widget and widget.activeOverride~=widget:GetOverride(true) then
			release(i)
		elseif widget or not input:IsOverrideActive(key) and bindingAvailable(key) then
			if not widget and nativeTarget then
				-- Keep the physical shoulder press in Blizzard's secure click path.
				claims[i]=input:SetButton(key,env.InterfaceTabs,nativeTarget,true,'LeftButton',true)
				nativeTargets[i]=nativeTarget
			elseif not widget then
				local direction=i
				local function clear() armed[direction]=nil;hint(direction,nil) end
				claims[i]=input:SetCommand(key,env.InterfaceTabs,true,'LeftButton','InterfaceTab',
					function(_,down) press(direction,down) end,nil,clear)
			end
			hint(i,target)
		end
	end
end
if EventRegistry then
	EventRegistry:RegisterCallback('CollectionsJournal.TabSet',function(_,root,reported)
		if root~=CollectionsJournal or InCombatLockdown() or not cursor:IsShown() then return end
		local selected=CollectionsJournal_GetTab and CollectionsJournal_GetTab(root) or root.selectedTab
		local tab=selected and (_G['CollectionsJournalTab'..selected] or root['Tab'..selected])
		if not tab or not tab:IsVisible() then return end
		local node=cursor:GetCurrentNode()
		if rootOf(tab)~=root then return end
		if node then
			if rootOf(node)~=root then return end
		elseif shoulderAttempts[1]~=selected and shoulderAttempts[2]~=selected then return end
		if selected==reported then CPAPI.JournalEvent('navigation','collections tab observed',selected) end
		cursor:SetCurrentNode(tab,true)
		cursor:UpdateInterfaceTabs(cursor:GetCurrentNode())
	end,cursor)
end
if CPAPI.IsRetailVersion then
	env.OnAddonLoaded('Blizzard_EncounterJournal',function()
		if type(EJ_ContentTab_Select)~='function' then return end
		hooksecurefunc('EJ_ContentTab_Select',function(id)
			if not InCombatLockdown() and rootOf(cursor:GetCurrentNode())==EncounterJournal then
				local selected=CPAPI.Scrub(EncounterJournal.selectedTab)
				if selected and selected==id then
					CPAPI.JournalEvent('navigation','encounter tab selected',selected)
				end
				cursor:UpdateInterfaceTabs(cursor:GetCurrentNode())
			end
		end)
	end)
end
function cursor:ClearInterfaceTabs()
	for i=1,6 do releasePane(i) end
	for i=1,2 do release(i) end
end
