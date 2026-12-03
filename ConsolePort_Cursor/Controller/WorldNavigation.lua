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
	refresh()
end)
