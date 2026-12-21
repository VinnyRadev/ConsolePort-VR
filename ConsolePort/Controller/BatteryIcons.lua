local _,db=...

-- Native terrain and tracking remain children of the original minimap.
do
 local edges,old,applied,under,ring,changing
 local function style()
  if changing or not Minimap or not Minimap.SetMaskTexture then return end
  if InCombatLockdown() then db:RunSafeKey(style,style);return end
  local square=db('squareMinimap')
  if not square and not applied then return end
  local m=Minimap
  local a,b=MinimapCompassTexture,MinimapCompassTextureUnderlay
  if square and not applied then
   old=m.GetMaskTexture and m:GetMaskTexture() or 'ui-hud-minimap-frame-generic-mask'
   ring,under=a and a:GetAlpha(),b and b:GetAlpha()
  end
  local mask=square and 'Interface\\Buttons\\WHITE8X8' or old
  changing=true
  local ok=pcall(m.SetMaskTexture,m,mask)
  changing=false
  if not ok then
   if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('squareMap','rejected',square,nil,'native mask') end
   return
  end
  if not edges then
   edges={}
   for i=1,4 do
    local e=m:CreateTexture(nil,'OVERLAY',nil,7)
    edges[i]=e;e:SetColorTexture(0,0,0,1)
   end
  end
  local size=2/m:GetEffectiveScale()
  for i,e in ipairs(edges) do
   e:ClearAllPoints()
   if i<=2 then
    local k=i==1 and 'TOP' or 'BOTTOM'
    e:SetHeight(size);e:SetPoint(k..'LEFT',m,k..'LEFT');e:SetPoint(k..'RIGHT',m,k..'RIGHT')
   else
    local k=i==3 and 'LEFT' or 'RIGHT'
    e:SetWidth(size);e:SetPoint('TOP'..k,m,'TOP'..k);e:SetPoint('BOTTOM'..k,m,'BOTTOM'..k)
   end
   e:SetShown(square)
  end
  if a and ring then a:SetAlpha(square and 0 or ring) end
  if b and under then b:SetAlpha(square and 0 or under) end
  applied=square
  local matches=edges[1]:IsShown()==square and (not a or a:GetAlpha()==(square and 0 or ring))
  if CPAPI.JournalCheckpoint then
   local seen=m.GetMaskTexture and m:GetMaskTexture()
   CPAPI.JournalCheckpoint('squareMap',not matches and 'mismatch' or seen==mask and 'observed' or 'unverified',mask,seen,'frame '..tostring(matches)..' / terrain needs client')
  end
 end
 CPAPI.UpdateSquareScale=style
 db:RegisterCallback('OnDataLoaded',function()
  if MinimapCluster and MinimapCluster.UpdateMinimapConfig and hooksecurefunc then
   hooksecurefunc(MinimapCluster,'UpdateMinimapConfig',style)
  end
  db:RegisterCallback('Settings/squareMinimap',style)
  style()
 end)
end
local pad=C_GamePad
if not CPAPI.IsModernVersion or not pad or not pad.GetAllDeviceIDs or not pad.GetDeviceRawState then return end

local primary,secondary
local levels=Enum and Enum.GamePadPowerLevel or {}
local function reading(value)
	if value==nil then return end
	if value==levels.Critical then return 'Crit',1,1,.18,.16 end
	if value==levels.Low then return 'Low',2,1,.55,.12 end
	if value==levels.Medium then return 'Med',3,.85,.85,.18 end
	if value==levels.High then return 'High',4,.25,1,.4 end
	if value==levels.Wired then return 'USB',0,.8,.8,.8 end
end

local function prepare(button)
	button:SetSize(43,27)
	button.back=button:CreateTexture(nil,'BACKGROUND')
	button.back:SetAllPoints()
	button.back:SetColorTexture(.04,.04,.05,.94)
	button.bars={}
	for i=1,4 do
		local bar=button:CreateTexture(nil,'ARTWORK')
		bar:SetSize(7,6);bar:SetPoint('TOPLEFT',3+(i-1)*10,-3)
		button.bars[i]=bar
	end
	button.label=button:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
	button.label:SetPoint('BOTTOM',0,1)
	button.badge=button:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
	button.badge:SetPoint('BOTTOMRIGHT',1,0)
end

local function draw(button,slot,id,raw)
	local value=CPAPI.FeedbackDevices:Power(id)
	local name=raw and raw.name
	if button.drawn and button.deviceID==id and button.power==value and button.deviceName==name then return end
	button.drawn,button.deviceID,button.power,button.deviceName=true,id,value,name
	local text,count,r,g,b=reading(value)
	local player='P'..slot
	button.deviceDescription=id and ('Controller %d: %s (device %d) — %s'):format(slot,name or 'Gamepad',id,text or 'Battery unknown') or 'No controller connected'
	button.batteryStatus,button.batteryCount,button.batteryRed,button.batteryGreen,button.batteryBlue=text,count,r,g,b
	button.journalLogo:SetShown(not text)
	button.back:SetShown(text~=nil)
	button.label:SetShown(text~=nil)
	button.badge:SetShown(id~=nil and not text)
	button.badge:SetText(player)
	if text then button.label:SetText(player..' '..text) end
	for i,bar in ipairs(button.bars) do
		bar:SetShown(text~=nil and value~=levels.Wired)
		if count and i<=count then bar:SetColorTexture(r,g,b,1) else bar:SetColorTexture(.28,.28,.28,1) end
	end
	if GameTooltip:IsOwned(button) then button:GetScript('OnEnter')(button) end
	if slot==1 then db:TriggerEvent('OnJournalIconChanged') end
end

local function refresh()
	if not primary then return end
    local devices=CPAPI.FeedbackDevices
    local byID,ids,first,second=devices.physical,devices.ids,devices.first,devices.second
    draw(primary,1,first,byID[first])
	if second and not secondary then
		secondary=CreateFrame('Button',nil,primary)
		secondary:SetPoint('BOTTOM',primary,'TOP',0,3)
		secondary.journalLogo=secondary:CreateTexture(nil,'ARTWORK')
		secondary.journalLogo:SetSize(27,27);secondary.journalLogo:SetPoint('CENTER')
		secondary.journalLogo:SetTexture(primary.journalLogo:GetTexture())
		secondary:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
		for _,script in ipairs({'OnEnter','OnLeave','OnClick'}) do secondary:SetScript(script,primary:GetScript(script)) end
		prepare(secondary)
		primary.partner=secondary
	end
	if secondary then
		secondary:SetShown(second~=nil)
		if second then draw(secondary,2,second,byID[second]) end
	end
	if CPAPI.JournalCheckpoint then
		local two=secondary and secondary:IsShown() or false
		CPAPI.JournalCheckpoint('battery',two==(second~=nil) and 'observed' or 'mismatch',second~=nil,two,primary.batteryCount)
	end
	if primary.dockCount~=#ids then primary.dockCount=#ids;primary.RefreshDock() end
end

db:RegisterCallback('OnFeedbackRoute',refresh)
db:RegisterCallback('OnDataLoaded',function()
	if not Minimap then return end
	primary=CPAPI.GetMinimapButton()
	prepare(primary)
	primary.journalLogo:ClearAllPoints();primary.journalLogo:SetSize(27,27);primary.journalLogo:SetPoint('CENTER')
	primary:SetScript('OnEvent',function(...) primary.RefreshDock(...);if CPAPI.UpdateSquareScale then CPAPI.UpdateSquareScale() end end)
    CPAPI.RegisterFrameForEvents(primary,{'UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED'})
    refresh()
end)
