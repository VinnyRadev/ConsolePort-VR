local _,options=...
CPAPI.StartQuestieDungeonIcons=function(report)
-- Companion for Questie 12.9.0 / WoW Forever; changes presentation only.

local settings, database, map, frameModule, zones
local installed = false
local checklistConnected = false
local hooked = setmetatable({}, {__mode = "k"})
local purple = {0.8, 0.25, 1}
local green = {0.25, 1, 0.25}
local red = {1, 0.15, 0.15}
local coloring = false
local classifications={}
local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function say(text) DEFAULT_CHAT_FRAME:AddMessage("|cffdd66ffQuestieDungeonIcons:|r " .. text) end
-- Derive the graph from the already corrected Questie records. Never walk
-- forward from a dungeon into arbitrary follow-ups. No edits to Questie.db.
local chain, generation, refresh, pendingRefresh={},0
local function read(fn,...)
    if type(fn)~='function' then return end
    local ok,a,b,c,d=pcall(fn,...)
    if ok and public(a) then return a,b,c,d end
end
local function field(id,key)
    return read(database.QueryQuestSingle,id,key)
end
-- Only direct dungeon areas establish a destination. A predecessor may
-- legitimately be purple without being an objective in that dungeon.
local function dungeonName(id)
    if not zones or not database then return end
    local area=field(id,'zoneOrSort')
    if type(area)=='number' and area>0 and read(zones.IsDungeonZone,area) then
        return read(zones.GetLocalizedDungeonName,zones,area)
    end
end
CPAPI.AdventureQuestDungeon=dungeonName
local function colorOn()
    return settings.enabled and (not options or options('questDungeonColors')~=false)
end
local function hideOn()
    return options and options('questEligibility')~=false
end
local function schedule()
    if pendingRefresh then return end
    if not RunNextFrame then return refresh() end
    pendingRefresh=true
    RunNextFrame(function() pendingRefresh=nil;refresh() end)
end
local function rebuild(restarted)
    generation=generation+1
    chain={}
    local token,pointers,at=generation,database.QuestPointers
    if not colorOn() or type(pointers)~='table' or not database.QueryQuestSingle or not RunNextFrame then return end
    local edges,queue,seen,count={},{},{},0
    local function seed(id)
        if type(id)=='number' and id>0 and not seen[id] then seen[id]=true;queue[#queue+1]=id end
    end
    local function link(id,parent)
        if type(parent)=='number' and parent>0 and id~=parent then
            local priors=edges[id] or {}; edges[id]=priors;priors[parent]=true
        end
    end
    local first=1
    local function propagate()
        if token~=generation or not colorOn() then return end
        for i=1,64 do
            if first>#queue then
                chain=seen
                report('graph',count..' records / '..#queue..' dungeon paths')
                schedule()
                return
            end
            for parent in pairs(edges[queue[first]] or {}) do seed(parent) end
            first=first+1
        end
        RunNextFrame(propagate)
    end
    local function piece()
        if token~=generation or not colorOn() then return end
        if database.QuestPointers~=pointers or at and pointers[at]==nil then
            report('graph','corrected source changed')
            if not restarted then rebuild(true) end
            return
        end
        for i=1,64 do
            at=next(pointers,at)
            if not at then return propagate() end
            if type(at)=='number' then
                count=count+1
                for _,key in ipairs({'preQuestSingle','preQuestGroup'}) do
                    local set=field(at,key)
                    if type(set)=='table' then for _,id in pairs(set) do link(at,id) end end
                end
                local child=field(at,'nextQuestInChain')
                if type(child)=='number' and child>0 then link(child,at) end
                local tag=read(C_QuestLog and C_QuestLog.GetQuestTagInfo,at)
                local kind=type(tag)=='table' and tag.tagID or read(GetQuestTagInfo,at)
                local tags=database.questTagIds or {}
                -- Do not call Questie's live tag resolver for thousands of uncached
                -- quests. It schedules retries for every nil tag. Visible pins
                -- still use Questie's own corrected classification.
                if dungeonName(at) or kind and (kind==tags.DUNGEON or kind==tags.RAID or kind==tags.HEROIC or
                    kind==tags.RAID_10 or kind==tags.RAID_25) then seed(at) end
            end
        end
        RunNextFrame(piece)
    end
    RunNextFrame(piece)
end
local reasons={requiredClasses=true,requiredRaces=true,requiredLevel=true,requiredMaxLevel=true,
    requiredRanks=true,requiredSkill=true,requiredSpecialization=true,requiredSpell=true,requiredMinRep=true,
    requiredMaxRep=true,preQuestGroup=true,preQuestSingle=true,exclusiveTo=true,disabledByQuest=true}
local function professionGate(need)
    if type(need)~='table' or type(need[1])~='number' or type(need[2])~='number'
        or need[1]<=0 or need[2]<0 or not GetProfessions or not GetProfessionInfo then return end
    local slots={GetProfessions()}
    local complete=next(slots)~=nil
    for _,index in pairs(slots) do
        local _,_,level,_,_,_,line=GetProfessionInfo(index)
        if not line then complete=false
        elseif line==need[1] then
            if type(level)=='number' and level<need[2] then return 'requiredSkill' end
            return
        end
    end
    if complete then return 'profession' end
end
local function blocked(id)
    if not id or not database then return end
    local on=read(C_QuestLog and C_QuestLog.IsOnQuest,id)
    if on then return end
    if on==nil then
        local index=read(GetQuestLogIndexByID,id)
        if index==nil or index>0 then return end
    end
    local _,_,_,req=read(database.IsDoableVerbose,id,false,false,true)
    local examined=false
    for _,r in ipairs(type(req)=='table' and req or {}) do
        if type(r)=='table' and r.field=='requiredSkill' then
            examined=true
            if r.isMet==false then
                local reason=professionGate(r.value)
                if reason then return reason end
            end
        elseif type(r)=='table' and r.isMet==false and r.value~=nil and reasons[r.field] then
            return r.field
        end
    end
    if not examined then return professionGate(field(id,'requiredSkill')) end
end
-- Both map eligibility and expedition planning use the same read-only decision.
function CPAPI.AdventureQuestRestriction(id)
    return read(blocked,id)
end
CPAPI.AdventureQuestInfo=function(id)
    return field(id,'name'),field(id,'preQuestGroup'),field(id,'preQuestSingle'),field(id,'nextQuestInChain'),chain[id],CPAPI.AdventureQuestRestriction(id)
end
local masked=setmetatable({},{__mode='k'})
local function eligibility(icon)
    local data=icon.data
    local id=data and (data.QuestData and data.QuestData.Id or data.Id)
    local hide=hideOn() and data and not icon.isManualIcon and not data.IsObjectiveNote and data.Type=='available'
        and type(id)=='number' and CPAPI.AdventureQuestRestriction(id)
    local old=masked[icon]
    if old and (old.texture~=icon.texture or old.data~=data) then
        if old.texture==icon.texture and data then old.texture:Show() end
        if old.mouse and icon.EnableMouse and not (icon.IsProtected and icon:IsProtected()) then icon:EnableMouse(true) end
        masked[icon]=nil;old=nil
    end
    if hide and not old and icon.texture and icon.texture.Hide and icon.texture.IsShown and icon.texture:IsShown() then
        local mouse=icon.IsMouseEnabled and icon:IsMouseEnabled()
        masked[icon]={mouse=mouse,texture=icon.texture,data=data}
        icon.texture:Hide()
        if mouse and icon.EnableMouse and not (icon.IsProtected and icon:IsProtected()) then icon:EnableMouse(false) end
        report('eligibility',id..' '..hide..(icon.texture:IsShown() and ' unverified' or ' hidden'))
    elseif hide and old then
        if old.texture:IsShown() then old.texture:Hide() end
    elseif not hide and old then
        masked[icon]=nil
        if old.texture==icon.texture then old.texture:Show() end
        if old.mouse and icon.EnableMouse and not (icon.IsProtected and icon:IsProtected()) then icon:EnableMouse(true) end
    end
end
local function markerColor(frame)
    if not settings or not colorOn() or not database then return false end
    local data = frame and frame.data
    if not data or frame.isManualIcon or (data.Type ~= "available" and data.Type ~= "complete") or data.IsObjectiveNote then return false end
    local id = data.QuestData and data.QuestData.Id or data.Id
    if type(id) ~= "number" then return false end
    if not public(id) then return end
    local category=classifications[id]
    if category==nil then
        local knownPvP,pvp=pcall(database.IsPvPQuest,id)
        local ok,dungeon=pcall(database.IsDungeonQuest,id)
        if not knownPvP or not ok or not public(pvp) or not public(dungeon) then return end
        category=pvp==true and 'pvp' or dungeon==true and 'dungeon' or false
        classifications[id]=category
    end
    if category=='pvp' then return red end
    if category=='dungeon' or chain[id] then return purple end
    local checklist = DungeonQuestChecklist
    if checklist and type(checklist.IsInstanceChainQuest) == "function" then
        local ok,value=pcall(checklist.IsInstanceChainQuest,id);if ok and public(value) and value==true then return purple end
    end
    if data.Type == "complete" and type(database.IsComplete) == "function" then
        local known, state = pcall(database.IsComplete, id)
        if known and public(state) and state == 1 then return green end
    end
end
local function recolor(frame, alpha)
    if coloring or not public(alpha) then return end
    local color = markerColor(frame)
    if not color then return end
    local texture = frame.texture
    if alpha == nil then
        local _, _, _, currentAlpha = texture:GetVertexColor()
        alpha = currentAlpha
    end
    coloring = true
    texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    coloring = false
end
local function decorate(frame)
    if masked[frame] or hideOn() then eligibility(frame) end
    if not markerColor(frame) or not frame.texture then return end
    -- Neutral textures allow category colors without a yellow color cast.
    local neutral = Questie.icons and (frame.data.Type == "complete" and Questie.icons.incomplete or Questie.icons.available_gray)
    if not neutral then return end
    frame.texture:SetTexture(neutral)
    recolor(frame)
    local r,g,b=frame.texture:GetVertexColor()
    local expected=markerColor(frame)
    if expected and public(r) and public(g) and public(b) and type(r)=="number" and type(g)=="number" and type(b)=="number" then
        local match=math.abs(r-expected[1])<0.005 and math.abs(g-expected[2])<0.005 and math.abs(b-expected[3])<0.005
        report("marker",match and "vertex color observed" or "vertex color mismatch")
    end
end
local function hookFrame(frame)
    if not frame or hooked[frame] or not frame.texture or type(frame.UpdateTexture) ~= "function" then return end
    hooked[frame] = true
    hooksecurefunc(frame, "UpdateTexture", function(self) decorate(self) end)
    hooksecurefunc(frame.texture, "SetVertexColor", function(_, _, _, _, alpha)
        -- Keep the selected color through Questie's fade and color-setting updates,
        -- retaining its original alpha (especially minimap fade logic).
        recolor(frame, alpha)
    end)
end
refresh=function()
    if not installed then return end
    classifications={}
    for _, names in pairs(map.questIdFrames or {}) do
        for _, name in pairs(names) do
            local icon = type(name) == "string" and _G[name] or nil
            if icon and icon.data and icon.UpdateTexture then
                hookFrame(icon)
                -- Always redraw through Questie's method; off restores its normal
                -- texture and color, without changing data or visibility.
                icon:UpdateTexture(Questie.usedIcons[icon.data.Icon])
            end
        end
    end
end
local function install()
    if installed or not settings or not Questie or not Questie.API or not Questie.API.isReady or not QuestieLoader then return end
    local okDB,db=pcall(QuestieLoader.ImportModule,QuestieLoader,"QuestieDB")
    local okMap,mp=pcall(QuestieLoader.ImportModule,QuestieLoader,"QuestieMap")
    local okFrame,fm=pcall(QuestieLoader.ImportModule,QuestieLoader,"QuestieFrame")
    if not okDB or not okMap or not okFrame then return end
    database,map,frameModule=db,mp,fm
    local ok,z=pcall(QuestieLoader.ImportModule,QuestieLoader,'ZoneDB')
    if ok and type(z)=='table' then zones=z end
    if type(database)~="table" or type(map)~="table" or type(frameModule)~="table" then return end
    if type(database.IsDungeonQuest) ~= "function" or type(database.IsPvPQuest) ~= "function" or type(frameModule.CreateIconFrame) ~= "function"
        or not Questie.icons or not Questie.icons.available_gray or not Questie.icons.incomplete or not Questie.usedIcons then return end
    hooksecurefunc(frameModule, "CreateIconFrame", function(id)
        hookFrame(_G["QuestieFrame" .. id])
    end)
    -- Frame names are sequential in Questie's pool, including unused frames.
    local id = 1
    while _G["QuestieFrame" .. id] do
        hookFrame(_G["QuestieFrame" .. id]); id = id + 1
    end
    if type(database.RefreshAfterCorrectionApply)=="function" then
        hooksecurefunc(database,"RefreshAfterCorrectionApply",function() classifications={};rebuild();schedule() end)
    end
    installed = true
    if options and options.RegisterCallback then
        local events
        local function change()
            if events then events:UnregisterAllEvents() end
            if hideOn() and CreateFrame then
                events=events or CreateFrame('Frame')
                for _,event in ipairs({'PLAYER_LEVEL_UP','SKILL_LINES_CHANGED','UPDATE_FACTION','LEARNED_SPELL_IN_SKILL_LINE','QUEST_ACCEPTED','QUEST_REMOVED','QUEST_TURNED_IN'}) do
                    if not CPAPI.IsEventValid or CPAPI.IsEventValid(event) then events:RegisterEvent(event) end
                end
                events:SetScript('OnEvent',schedule)
            end
            schedule()
        end
        options:RegisterCallback('Settings/questEligibility',change)
        options:RegisterCallback('Settings/questDungeonColors',function() settings.enabled=true;rebuild();schedule() end)
        change()
    end
    rebuild()
    local checklist = DungeonQuestChecklist
    if checklist and type(checklist.RegisterOnReady) == "function" then
        checklist.RegisterOnReady(refresh)
        checklistConnected = true
    end
    refresh()
end
if type(ConsolePortVRQuestIcons)~="table" then ConsolePortVRQuestIcons={} end
settings=ConsolePortVRQuestIcons
if type(settings.enabled)~="boolean" then settings.enabled=true end
install()
report("activation",installed and "icon hooks installed" or "unsupported Questie interfaces")
if not installed then return end
SLASH_QUESTIEDUNGEONICONS1 = "/qdi"
SlashCmdList.QUESTIEDUNGEONICONS = function(message)
    if not settings then say("Wait until login is complete."); return end
    local command = (message or ""):match("^%s*(.-)%s*$"):lower()
    if command == "on" or command == "off" then
        settings.enabled = command == "on"
        install(); rebuild(); refresh()
        say(settings.enabled and "Purple dungeon, red PvP, and green normal quest turn-in markers enabled." or "Normal Questie icons restored.")
    elseif command == "refresh" then
        install(); rebuild(); refresh(); say(installed and "Icons refreshed." or "Waiting for compatible Questie initialization.")
    elseif command == "status" or command == "" then
        say("Dungeon Quest Coloring • " .. (settings.enabled and "enabled" or "disabled") .. "; "
            .. (installed and "connected to Questie." or "waiting for compatible Questie initialization."))
        if checklistConnected then
            say(DungeonQuestChecklist.ready and "Dungeon/raid chain coloring connected." or "Waiting for Dungeon Quest Checklist's chain index.")
        end
    else say("/qdi on | off | refresh | status") end
end

end
