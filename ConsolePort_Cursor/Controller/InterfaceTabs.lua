-- Tab shortcuts for panels currently owned by the ConsolePort interface cursor.
-- Use the panel's own ordered controls; never treat purchase or action buttons as tabs.
local env, db = CPAPI.GetEnv(...)
local cursor, input, stack = env.Cursor, db.Input, ConsolePortUIStackHandler
local keys = {'PADLSHOULDER','PADRSHOULDER'}
local panels = {CharacterFrame=true,PlayerSpellsFrame=true,SpellBookFrame=true,PlayerTalentFrame=true,
	ProfessionsFrame=true,CollectionsJournal=true,AchievementFrame=true,LegacySystemFrame=true,BankFrame=true,
	AuctionHouseFrame=true,AuctionFrame=true,ConsolePortBugReader=true,EncounterJournal=true,
	PVEFrame=true,MerchantFrame=true,MailFrame=true,InspectFrame=true}
panels.FriendsFrame,panels.CommunitiesFrame,panels.QuestMapFrame,panels.SettingsPanel=true,true,true,true
local claims, hints, armed = {}, {}, {}
local function rootOf(node)
	if not node or node:IsForbidden() or InCombatLockdown() or cursor.isCombatPaused or not cursor:IsShown()
		or db.Mouse and (db.Mouse.desktopInput or db.Mouse.nativeQueuePointer)
		or stack:IsCursorObstructed() or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
		or Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu() then return end
	for _,name in ipairs(env.StaticPopupStack or {}) do
		if _G[name] and _G[name]:IsVisible() then return end
	end
	if CPAPI.IsCamelotVersion then
		local panel,modal,native=stack:GetForeverPanel()
		if native or modal or stack.IsNativeNode(node) then return end
	end
	local bank = BankFrame and BankFrame.BankPanel
	if bank and bank.TabSettingsMenu and bank.TabSettingsMenu:IsVisible() then return end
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
	local tabs, selected = root.Tabs, root.selectedTab
    local system=root.TabSystem or root.tabSystem
	if root==ConsolePortBugReader then
		tabs,selected=root.vrViewButtons,root.vrViewIndex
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
			elseif tab:IsVisible() and (tab.Click or tab.customMouseUpHandler) and not tab:IsProtected()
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
	armed[i]=nil
	if hints[i] then hints[i]:Hide() end
	local widget=claims[i]
	claims[i]=nil
	if widget then widget:ClearOverride(env.InterfaceTabs) end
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
	local left,right
	if root then left,right=destinations(root) end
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
	-- The native tab handler may have opened a dialog or transferred focus.
	local node=cursor:GetCurrentNode()
	if not target:IsForbidden() and rootOf(target)==root
		and (not node or not node:IsVisible() or rootOf(node)==root) then
		if not cursor:SetCurrentNode(target,true) then cursor:RefreshToFrame(root,true) end
	end
	cursor:UpdateInterfaceTabs(cursor:GetCurrentNode())
end

env.InterfaceTabs=CreateFrame('Frame',nil,cursor)
function cursor:UpdateInterfaceTabs(node)
	local root=rootOf(node)
	local left,right
	if root then left,right=destinations(root) end
	for i,key in ipairs(keys) do
		local target=i==1 and left or nil
		if i==2 then target=right end
		local widget=claims[i]
		if widget and not widget:HasOwner(env.InterfaceTabs) then claims[i]=nil;widget=nil end
		if not (left or right) or not available(key) or widget and widget.activeOverride~=widget:GetOverride(true) then
			release(i)
		elseif widget or not input:IsOverrideActive(key) and bindingAvailable(key) then
			if not widget then
				local direction=i
				local function clear() armed[direction]=nil;hint(direction,nil) end
				claims[i]=input:SetCommand(key,env.InterfaceTabs,true,'LeftButton','InterfaceTab',
					function(_,down) press(direction,down) end,nil,clear)
			end
			hint(i,target)
		end
	end
end
function cursor:ClearInterfaceTabs()
	for i=1,2 do release(i) end
end
