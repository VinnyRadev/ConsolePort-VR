local _, env = ...
if not env.GeographicMaps then return end
local function geographical(id)
	local first
	for depth=1,20 do
		local kind=env.GeographicMaps[id]
		if kind==nil then return end
		local info=C_Map.GetMapInfo(id)
		if not info or info.mapID~=id or info.mapType~=kind then return end
		first=first or info
		if kind<=1 then return first end
		id=info.parentMapID
		if not id or id==0 then return end
	end
end

EventUtil.ContinueOnAddOnLoaded('Blizzard_WorldMap', function()
	local map = WorldMapFrame
	if not map or not map.IsMaximized then return end
	local canvas = map.ScrollContainer
	local bar, active, destination, choices, index
	local generation = 0
	local pool,host,art,layer
	local waitingForLayer
	local function clearArt()
		if pool then pool:ReleaseAll() end
		art,layer=nil,nil
	end
	local function powerSize(n,limit)
		if n==limit then return limit end
		local size=16
		while size<n do size=size*2 end
		return size
	end
	local function reveal(id)
		waitingForLayer=nil
		if not id or not env.db('revealUnexploredMap') or not C_Map.GetMapArtID or not C_Map.GetMapArtLayers or not map.GetCanvasContainer or not map.EnumeratePinsByTemplate then
			if art then clearArt() end
			return
		end
		local pin
		for candidate in map:EnumeratePinsByTemplate('MapExplorationPinTemplate') do pin=candidate;break end
		local container=map:GetCanvasContainer()
		-- Maximize/Show may run before the canvas builds zoomLevels for the new map.
		if not container or not container.GetCurrentLayerIndex or not container.zoomLevels
			or not container.zoomLevels[1] or container.mapID and container.mapID~=id then
			if art then clearArt() end
			waitingForLayer=true
			return
		end
		local index=container:GetCurrentLayerIndex()
		local key=C_Map.GetMapArtID(id)
		if key==art and index==layer and pin==host then return end
		clearArt()
		local encoded=env.ExplorationArt[key]
		local layers=encoded and C_Map.GetMapArtLayers(id)
		local info=layers and layers[index]
		if not pin or not info or not info.tileWidth or not info.tileHeight then return end
		if host~=pin then host=pin;pool=CreateTexturePool(pin,'ARTWORK',-2) end
		art,layer=key,index
		for group in encoded:gmatch('[^;]+') do
			local values=group:gmatch('%-?%d+')
			local w,h,x,y,cols=tonumber(values()),tonumber(values()),tonumber(values()),tonumber(values()),tonumber(values())
			local tw,th=info.tileWidth,info.tileHeight
			if tw>0 and th>0 and cols==math.ceil(w/tw) then
				local i=0
				for file in values do
					local dx,dy=(i%cols)*tw,math.floor(i/cols)*th
					local width,height=math.min(tw,w-dx),math.min(th,h-dy)
					if height>0 then
						local tex=pool:Acquire()
						tex:ClearAllPoints()
						if map.AddMaskableTexture then map:AddMaskableTexture(tex) end
						tex:SetTexture(tonumber(file),nil,nil,'TRILINEAR')
						tex:SetSize(width,height)
						tex:SetTexCoord(0,width/powerSize(width,tw),0,height/powerSize(height,th))
						tex:SetPoint('TOPLEFT',pin,'TOPLEFT',x+dx,-y-dy)
						tex:Show()
					end
					i=i+1
				end
			end
		end
	end
	local function displayedGeography()
		if not InCombatLockdown() and map:IsVisible() then
			local id = map:GetMapID()
			local info = geographical(id)
			if info then return id, info end
		end
	end
	local function eligible()
		if map:IsMaximized() then return displayedGeography() end
	end
	local function move(dx, dy, factor)
		local scale = canvas:GetCanvasScale()
		if not scale or scale <= 0 or not canvas.zoomLevels or #canvas.zoomLevels == 0 then return end
		local low, high = canvas:GetScaleForMinZoom(), canvas:GetScaleForMaxZoom()
		if not low or not high or high < low then return end
		local target = Clamp(scale * factor, low, high)
		canvas:InstantPanAndZoom(target, (canvas:GetCurrentScrollX() or .5) + dx / scale,
			(canvas:GetCurrentScrollY() or .5) + dy / scale, true)
	end
	local function cycle(step)
		if not choices then
			local info = geographical(active)
			if not info then return end
			choices = {info}
			local seen={[active]=true}
			local function add(id,label)
				if seen[id] then return end
				local entry=geographical(id)
				if entry then
					seen[id]=true
					choices[#choices+1]={mapID=id,name=label or entry.name}
				end
			end
			add(info.parentMapID)
			local group=C_Map.GetMapGroupID and C_Map.GetMapGroupID(active)
			if group then
				for _,floor in ipairs(C_Map.GetMapGroupMembersInfo(group) or {}) do add(floor.mapID,floor.name) end
			end
			for _,link in ipairs(C_Map.GetMapLinksForMap and C_Map.GetMapLinksForMap(active) or {}) do add(link.linkedUiMapID,link.name) end
			for _,child in ipairs(C_Map.GetMapChildrenInfo(active) or {}) do add(child.mapID) end
		end
		index = (index + step - 1) % #choices + 1
		destination:SetText(choices[index].name)
	end
	local function create()
		bar = CreateFrame('Frame', nil, canvas)
		bar:SetFrameLevel(canvas:GetFrameLevel() + 12)
		bar:SetSize(630, 26)
		bar:SetPoint('BOTTOM', canvas, 'BOTTOM', 0, 8)
		local mark = bar:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
		mark:SetPoint('CENTER', canvas)
		mark:SetText('+')
		local x = 0
		local function button(label, width, fn)
			local b = CreateFrame('Button', nil, bar, 'UIPanelButtonTemplate')
			b:SetPoint('LEFT', bar, 'LEFT', x, 0)
			b:SetSize(width, 26)
			b:SetText(label)
			x = x + width
			local pressed
			b:HookScript('OnMouseDown', function() pressed = generation end)
			b:SetScript('OnClick', function()
				local stale = pressed and pressed ~= generation
				pressed = nil
				if stale then return end
				if not InCombatLockdown() and active and eligible() == active then fn() end
			end)
			return b
		end
		button('Left', 45, function() move(-.12, 0, 1) end)
		button('Up', 40, function() move(0, -.12, 1) end)
		button('Down', 48, function() move(0, .12, 1) end)
		button('Right', 47, function() move(.12, 0, 1) end)
		button('-', 30, function() move(0, 0, .8) end)
		button('+', 30, function() move(0, 0, 1.25) end)
		button('<', 30, function() cycle(-1) end)
		destination = button('', 190, function()
			if index == 1 then return end
			local id = choices[index].mapID
			if geographical(id) then C_Map.OpenWorldMap(id) end
		end)
		button('>', 30, function() cycle(1) end)
		button('Open',60,function()
			local x,y=canvas:GetCurrentScrollX(),canvas:GetCurrentScrollY()
			if not x or not y then return end
			local best,distance
			for _,link in ipairs(C_Map.GetMapLinksForMap and C_Map.GetMapLinksForMap(active) or {}) do
				local pos=link.position
				if pos and geographical(link.linkedUiMapID) then
					local px,py=pos:GetXY()
					local scale=canvas:GetCanvasScale()
					local dx=(px-x)*canvas:GetWidth()*scale
					local dy=(py-y)*canvas:GetHeight()*scale
					local squared=dx*dx+dy*dy
					if squared<=16*16 and (not distance or squared<distance) then best,distance=link.linkedUiMapID,squared end
				end
			end
			if best then C_Map.OpenWorldMap(best);return end
			local point=C_Map.GetMapInfoAtPosition(active,x,y)
			if point and point.mapID~=active and geographical(point.mapID) then C_Map.OpenWorldMap(point.mapID) end
		end)
		button('Waypoint',78,function()
			local x,y=canvas:GetCurrentScrollX(),canvas:GetCurrentScrollY()
			if x and y and C_Map.CanSetUserWaypointOnMap and C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap(active) then
				C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(active,Clamp(x,0,1),Clamp(y,0,1)))
			end
		end)
	end
	-- Only entries with individual entrance coordinates are in PortalSites. The
	-- floor ID is the map being viewed, never the player's current zone.
	local portalButtons, portalList, portalMap
	local portalCount
	local function readable(v) return not (issecretvalue and issecretvalue(v)) end
	local function xy(pos)
		if not readable(pos) or not pos then return end
		local x,y=pos.x,pos.y
		if not readable(x) or not readable(y) then return end
		if x==nil and type(pos.GetXY)=='function' then x,y=pos:GetXY() end
		if readable(x) and readable(y) and type(x)=='number' and type(y)=='number' then return x,y end
	end
	local function placePortal(b)
		local row,id=b.site,portalMap
		if not row or not id then return end
		local detail=('%d %.4f %.4f'):format(id,row[1],row[2])
		local function log(k) CPAPI.JournalAdventure('map','portalWaypoint',k..' '..detail) end
		if not map:IsVisible() or map:GetMapID()~=id then log('stale map');return end
		if InCombatLockdown() then log('combat');return end
		if not C_Map.CanSetUserWaypointOnMap or not C_Map.CanSetUserWaypointOnMap(id)
			or not C_Map.SetUserWaypoint or not UiMapPoint.CreateFromCoordinates then log('unavailable');return end
		log('attempt')
		local ok=pcall(C_Map.SetUserWaypoint,UiMapPoint.CreateFromCoordinates(id,row[1],row[2]))
		if not ok then log('request failed');return end
		local got,point=pcall(C_Map.GetUserWaypoint)
		local x,y
		if got and readable(point) and point and readable(point.uiMapID) and point.uiMapID==id then x,y=xy(point.position) end
		if not x or math.abs(x-row[1])>=.0001 or math.abs(y-row[2])>=.0001 then log('position unverified');return end
		log('position verified')
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
	end
	local groupedPOI={[6014]=true,[6015]=true,[7919]=true,[8309]=true,[8310]=true,[8545]=true,[8642]=true}
	local function researched(row)
		if row[19] and not (C_Covenants and C_Covenants.GetActiveCovenantID and C_Covenants.GetActiveCovenantID()==row[19]) then return false end
		if not row[18] then return true end
		local info=C_Garrison and C_Garrison.GetTalentInfo and C_Garrison.GetTalentInfo(row[18])
		return info and info.researched
	end
	local function portalLayout()
		if not portalMap then return end
		local parent=map:GetCanvas()
		local scale=canvas:GetCanvasScale()
		if not scale or scale<=0 then return end
		for i,site in ipairs(portalList) do
			local b=portalButtons[i]
			b:SetSize(36/scale,36/scale)
			b:ClearAllPoints()
			b:SetPoint('CENTER',parent,'TOPLEFT',site[1]*parent:GetWidth(),-site[2]*parent:GetHeight())
		end
	end
	local function portalRefresh()
		local id=map:IsVisible() and map:GetMapID()
		local rows=id and not InCombatLockdown() and env.db('showMissingPortals') and env.PortalSites[id]
		if not rows then
			if portalMap then for _,b in ipairs(portalButtons) do b:Hide();b.site=nil end end
			portalMap=nil;portalCount=nil
			return
		end
		local changed=portalMap~=id
		portalMap=id
		portalList=portalList or {};wipe(portalList)
		portalButtons=portalButtons or {}
		local pois,poiIDs={},{}
		for _,pid in ipairs(C_AreaPoiInfo.GetAreaPOIForMap(id) or {}) do
			local info=C_AreaPoiInfo.GetAreaPOIInfo(id,pid)
			if info and info.position and not groupedPOI[pid] then pois[pid]=info;poiIDs[pid]=true end
		end
		local links=C_Map.GetMapLinksForMap(id) or {}
		local faction,level=UnitFactionGroup('player'),UnitLevel('player')
		local _,class=UnitClass('player')
		local done=C_QuestLog.IsQuestFlaggedCompleted
		local candidates,hidden={},{}
		local function match(info)
			local x,y=xy(info.position)
			if not x then return end
			local name=(info.name or ''):lower()
			if name:find('portal room',1,true) or name:find(' and ',1,true) then return end
			local nearest,dist,tie
			for _,c in ipairs(candidates) do
				local row,title=c[1],c[2]
				local dx,dy=x-row[1],y-row[2]
				if math.abs(dx)<=.009 and math.abs(dy)<=.009 then
					local linked=info.linkedUiMapID
					local matched=linked and linked~=id and linked==row[3]
					if not linked or linked==row[3] then
						local label=title:lower()
						matched=matched or name=='portal to '..label or name==label and (linked~=nil or (info.atlasName or ''):lower():find('portal',1,true))
					end
					if matched then
						local d=dx*dx+dy*dy
						if not dist or d<dist-1e-12 then nearest,dist,tie=row,d,false
						elseif math.abs(d-dist)<1e-12 then tie=true end
					end
				end
			end
			if nearest and not tie then hidden[nearest]=true end
		end
		for _,row in ipairs(rows) do
			if researched(row) and (not row[5] or row[5]==faction) and (not row[6] or level>=row[6]) and
				(not row[7] or done(row[7]) or (row[15] and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(row[15])) or (row[10] and C_QuestLog.IsQuestFlaggedCompletedOnAccount and C_QuestLog.IsQuestFlaggedCompletedOnAccount(row[7]))) and (not row[8] or not done(row[8])) and (not row[9] or row[9]==class) and
				(not row[11] or (C_Map.GetMapArtID and C_Map.GetMapArtID(row[11])==row[12])) and
				(not row[13] or (PlayerHasToy and PlayerHasToy(row[13])) or (row[14] and C_Item and C_Item.GetItemCount and C_Item.GetItemCount(row[14])>0)) then
				local info=C_Map.GetMapInfo(row[3])
				local localized=info and info.name
				local title=row[4]~='' and row[4] or localized
				if title then
					candidates[#candidates+1]={row,title}
					for n=16,17 do if row[n] and poiIDs[row[n]] then hidden[row]=true;pois[row[n]]=nil end end
				end
			end
		end
		for _,info in pairs(pois) do match(info) end
		for _,info in ipairs(links) do match(info) end
		for _,c in ipairs(candidates) do
			local row,title=c[1],c[2]
			if not hidden[row] then
					local i=#portalList+1
					local b=portalButtons[i]
					if not b then
						b=CreateFrame('Button',nil,map:GetCanvas())
						b:SetFrameLevel(map:GetCanvas():GetFrameLevel()+20)
						b:SetHighlightTexture('Interface/Buttons/ButtonHilight-Square')
						local icon=b:CreateTexture(nil,'ARTWORK');icon:SetAllPoints()
						if C_Texture.GetAtlasInfo('portalblue') then icon:SetAtlas('portalblue')
						else icon:SetTexture(C_Spell.GetSpellTexture(10059)) end
						b:SetScript('OnEnter',function(self)
							GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(self.label)
							if portalMap and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(portalMap) then GameTooltip:AddLine('Select to set a waypoint.') end
							GameTooltip:Show()
						end)
						local function leave(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
						b:SetScript('OnLeave',leave);b:SetScript('OnHide',leave)
						b:SetScript('OnClick',placePortal);portalButtons[i]=b
					end
					b.site,b.label=row,'Portal to '..title
					portalList[i]=row;b:Show()
			end
		end
		for i=#portalList+1,#portalButtons do portalButtons[i]:Hide();portalButtons[i].site=nil end
		portalLayout()
		if changed or portalCount~=#portalList then
			portalCount=#portalList
			CPAPI.JournalAdventure('map','portalPinsShown',id..'/'..portalCount)
		end
	end
	local function refresh()
		local id, info = displayedGeography()
		reveal(id)
		-- The smaller quest-log map shares the native canvas, but retains native input.
		if id and not map:IsMaximized() then id=nil end
		if id == active then return end
		generation = generation + 1
		active, choices, index = id, nil, nil
		if id then
			if not bar then create() end
			index = 1
			destination:SetText(info.name)
			bar:Show()
		elseif bar then
			local cursor = env.Cursor
			local node = not InCombatLockdown() and cursor and cursor:GetCurrentNode()
			local returnFocus = node and not node:IsForbidden() and node:GetParent() == bar and cursor:IsShown()
			bar:Hide()
			if returnFocus then
				-- Let Blizzard finish releasing/acquiring pins before resolving hover.
				local revision = generation
				RunNextFrame(function()
					if revision ~= generation or InCombatLockdown() or not cursor:IsShown() then return end
					local current = cursor:GetCurrentNode()
					if not current or current == node then cursor:Refresh() end
				end)
			end
		end
	end
	if canvas.CreateZoomLevels then
		hooksecurefunc(canvas,'CreateZoomLevels',function()
			if waitingForLayer then
				waitingForLayer=nil
				RunNextFrame(refresh)
			end
		end)
	end
	map:HookScript('OnSizeChanged', refresh)
	map:HookScript('OnShow', refresh)
	map:HookScript('OnHide', refresh)
	hooksecurefunc(map, 'SetMapID', refresh)
	if map.OnCanvasScaleChanged then hooksecurefunc(map,'OnCanvasScaleChanged',refresh) end
	env.db:RegisterCallback('Settings/revealUnexploredMap',refresh)
	local events = CreateFrame('Frame')
	events:RegisterEvent('PLAYER_ENTERING_WORLD')
	events:RegisterEvent('MAP_EXPLORATION_UPDATED')
	events:RegisterEvent('PLAYER_REGEN_DISABLED')
	events:RegisterEvent('PLAYER_REGEN_ENABLED')
	events:SetScript('OnEvent', function() if map:IsVisible() then refresh() end end)
	EventRegistry:RegisterCallback('WorldMapMaximized', refresh, events)
	EventRegistry:RegisterCallback('WorldMapMinimized', refresh, events)
	if env.PortalSites and C_AreaPoiInfo and C_Map.GetUserWaypoint and C_QuestLog and UiMapPoint then
		map:HookScript('OnShow',portalRefresh);map:HookScript('OnHide',portalRefresh)
		map:HookScript('OnSizeChanged',portalLayout)
		hooksecurefunc(map,'SetMapID',portalRefresh)
		if map.OnCanvasScaleChanged then hooksecurefunc(map,'OnCanvasScaleChanged',portalLayout) end
		env.db:RegisterCallback('Settings/showMissingPortals',portalRefresh)
		local pe=CreateFrame('Frame')
		for _,ev in ipairs({'AREA_POIS_UPDATED','QUEST_TURNED_IN','QUEST_ACCEPTED','QUEST_REMOVED','GARRISON_TALENT_COMPLETE','COVENANT_CHOSEN','PLAYER_LEVEL_UP','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED'}) do pe:RegisterEvent(ev) end
		pe:SetScript('OnEvent',function() if map:IsVisible() then portalRefresh() end end)
		portalRefresh()
	end
	refresh()
end)
