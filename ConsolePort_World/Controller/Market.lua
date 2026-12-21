if not (CPAPI.IsRetailVersion or (CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.market)) then return end
local env = CPAPI.GetEnv(...)
local frame = CreateFrame('Frame')
local api = C_AuctionHouse
local open, wanted, active, browseFallback
local retryTimer, syncEvents
local nextReplication = 0
local lastRequest = -math.huge
local status = 'No scan requested.'
local batchSize, maxBatch = 75, 640
local refreshAge = 30 * 60

function env:FormatMarketMoney(copper)
	local formatter = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString
	if formatter then return formatter(copper) end
	return ('%dg %ds %dc'):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function region() return tostring(GetCurrentRegion()) end
local function partition() return region() .. '/' .. tostring(GetRealmID()) end

local function browseKey() return 'browse/' .. partition() end

-- A realm ID can differ from the home realm ID embedded in the player GUID.
-- Consult that specific alternate key rather than using arbitrary realm prices.
local function homePartition()
	if not UnitGUID then return end
	local guid = CPAPI.Scrub(UnitGUID('player'))
	local id = type(guid) == 'string' and guid:match('^Player%-(%d+)%-')
	if id then
		local key = region() .. '/' .. id
		if key ~= partition() then return key end
	end
end
-- Read the same market as the scanner. Do not mix in purchase or quote history.
function env:AuctionArchiveScope()
	return partition(), region()
end
local function changed(kind)
	if env.AuctionArchiveChanged then pcall(env.AuctionArchiveChanged,kind) end
end
local function snapshot()
	return ConsolePortMarketCache and ConsolePortMarketCache[partition()]
end

local function itemString(link)
	return type(link) == 'string' and (link:match('|H(item:[^|]+)|h') or link:match('^(item:[%d:%-]+)$'))
end

-- Retail auction results also carry specific battlepet links. These six
-- fields are the stats Blizzard unpacks for the individual pet tooltip.
-- A cage price, creature model or species alone cannot price this variant.
local cage=CPAPI.IsRetailVersion and 82800
local function petKey(link)
	if type(link)~='string' then return end
	local payload=link:match('|H(battlepet:[^|]+)|h') or link:match('^(battlepet:[^|]+)$')
	if not payload then return end
	local species,level,quality,hp,power,speed=(payload..':'):match('^battlepet:(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):')
	if not species or tonumber(species)<1 or tonumber(level)<1 or tonumber(hp)<1 then return end
	return table.concat({'battlepet',species,level,quality,hp,power,speed},':')
end

-- Exclude link fields describing the viewer, not the auctioned item.
local function variant(link)
	local key = itemString(link)
	if not key then return cage and petKey(link) or nil end
	local original=key
	key = key:gsub('^(([^:]*:)[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:)[^:]*:[^:]*:[^:]*:', '%1:::')
	return (key:gsub(':+$', '')),original
end

local function identityOf(id,exact,payload)
	local identity=exact
	if payload then
		-- A bare ID needs no separate variant index. Retain the native
		-- upgrade and bonus fields even when the quote key elides them.
		if not payload:find(':',6,true) then identity=id
		else
			payload=payload:gsub('^(item:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:)[^:]*:[^:]*:', '%1::')
			identity=payload:gsub(':+$','')
		end
	end
	return identity
end
function env.AuctionIdentity(id,link)
	if not link then return id end
	local exact,payload=variant(link)
	if not payload or tonumber(payload:match('^item:(%d+)'))~=id then return end
	local k=identityOf(id,exact,payload)
	return k=='item:'..id and id or k
end

local function previousPrice(saved, key, itemID)
	local cache = saved[key]
	local prices = cache and cache.previousPrices
	return prices and (prices[itemID] or prices[tostring(itemID)]), cache and cache.previousTime
end

local function getPartitionPrice(saved, key, itemID, exact)
	local cache = saved[key]
	local price = exact and cache and cache.variants and cache.variants[exact]
	if price then return price, cache.time end
	local sampled = saved['browse/' .. key]
	local entry = sampled and (sampled[itemID] or sampled[tostring(itemID)])
	if entry and (not cache or not cache.time or entry.time >= cache.time) then return entry.price, entry.time, true end
	local indicative = cache and cache.prices and (cache.prices[itemID] or cache.prices[tostring(itemID)])
	if indicative then return indicative, cache.time, true end
	if entry then return entry.price, entry.time, true end
end

local function getPurchase(saved, key, itemID, exact)
	local recent = saved['purchase/' .. key]
	local purchase = recent and (recent[itemID] or recent[tostring(itemID)])
	if purchase and (not purchase.variant or purchase.variant == exact) then return purchase end
end

function env:GetMarketEstimate(itemID, link)
	local saved = ConsolePortMarketCache
	if not saved then return end
	if cage and itemID==cage and not itemString(link) then
		local key=petKey(link)
		if not key then return end
		local current,home=partition(),homePartition()
		local cache=saved[current]
		if not (cache and cache.variants and cache.variants[key]) then cache=home and saved[home] end
		if cache and cache.variants and cache.variants[key] then return cache.variants[key],cache.time end
		local purchase=getPurchase(saved,current,itemID,key) or home and getPurchase(saved,home,itemID,key)
		if purchase and purchase.variant==key then return purchase.price,purchase.time,false,true end
		return
	end
	local regional = saved['commodity/' .. region()]
	local commodity = regional and (regional[itemID] or regional[tostring(itemID)])
	if commodity then return commodity.price, commodity.time end
	local current, home = partition(), homePartition()
	local exact = variant(link)
	local price, time, approximate = getPartitionPrice(saved, current, itemID, exact)
	if price then return price, time, approximate end
	if home then
		price, time, approximate = getPartitionPrice(saved, home, itemID, exact)
		if price then return price, time, approximate end
	end
	local purchase = getPurchase(saved, current, itemID, exact) or (home and getPurchase(saved, home, itemID, exact))
	if purchase then return purchase.price, purchase.time, false, true end
	price, time = previousPrice(saved, current, itemID)
	if not price and home then price, time = previousPrice(saved, home, itemID) end
	if price then return price, time, true, false, true end
end

function CPAPI.CleanupMarketPrice(id,link)
	return env:GetMarketEstimate(id,link)
end

local function report(message)
	status = message
	print('ConsolePort VR market: ' .. message)
end

-- Only the current request owns the listener, timers and temporary prices.
local scan, interrupt
local sending, loadingWorld
local function formatCount(n)
	local s = tostring(n)
	return (s:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,',''))
end

local function note(key, phase, expected, observed, detail)
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint(key,phase,expected,observed,detail) end
end

local function stamp(job, phase, detail)
	note('marketScan',phase,job.count,job.offset,detail)
end

local function progress(job)
	return job.offset and math.floor(100 * job.offset / job.count) or 0
end

local function announce(job)
	local reached = math.floor(progress(job)/10)*10
	if reached <= job.milestone then return end
	local marks = {}
	for n=job.milestone+10,reached,10 do marks[#marks+1]=n..'%' end
	job.milestone=reached
	note('marketProgress','observed',reached,job.offset,job.count)
	local message='Processing '..table.concat(marks,', ')..' ('..formatCount(job.offset)..'/'..formatCount(job.count)..').'
	if reached==100 then
		stamp(job,'pending','validating complete row count')
		message=message..' Validating results...'
	end
	report(message)
end

local function memory()
	if not collectgarbage then return end
	local ok,kb=pcall(collectgarbage,'count')
	if ok and type(kb)=='number' then return math.floor(kb) end
end

local function stopTimer(job,key)
	local t=job[key]
	if t then t:Cancel();job[key]=nil end
end

local function release(job,phase,reason)
	stopTimer(job,'deadline')
	stopTimer(job,'pauseTimer')
	active,loadingWorld=nil,nil
	job.wake,job.resume,job.loading,job.schedule=nil,nil,nil,nil
	syncEvents()
	local now=GetTime()
	local elapsed=math.floor((now-job.sent)*1000)
	note('marketElapsed',phase,elapsed,math.floor((job.work or 0)*1000),'elapsed ms / slice work us')
	if job.slices then
		note('marketIdentity','sample',job.count,job.signature,'resolved row fingerprint / no server ID')
		note('marketBudget','sample',job.slices,job.adjustments,('max %d reads / %d us'):format(job.peak,job.slowest*1000))
		note('marketIO','sample',job.reads,job.links,'row / link reads')
		note('marketMetadata','sample',job.loads,job.hits,'load requests / exact link reuses')
		note('marketRecovery','sample',job.deferred-job.recovered,
			math.floor(1000*(job.waited+(job.since and now-job.since or 0))),'pending / open recovery windows ms')
		note('marketHeap','sample',job.heap,job.high,'Lua heap KiB at start / sampled high')
	end
	local listening=frame.IsEventRegistered and frame:IsEventRegistered('REPLICATE_ITEM_LIST_UPDATE')
	note('marketCleanup',listening and 'mismatch' or listening==false and 'released' or 'unverified',false,listening,reason)
	stamp(job,phase,reason)
end

local function fail(job, message, reason)
	if active ~= job then return end
	local cancelled=reason=='closed' or reason=='logout' or reason=='expired' or reason=='new request'
	release(job,cancelled and 'cancelled' or 'incomplete',reason)
	note('market',cancelled and 'cancelled' or 'incomplete','prices refreshed',false,reason)
	report(message .. ' Previous prices retained.')
end

-- Replication events expose neither the request ID nor the server's total.
local function stage(job,phase,detail)
	if not CPAPI.JournalCheckpoint then return end
	local now=GetTime()
	CPAPI.JournalCheckpoint('marketResponse',phase,job.count,job.offset,detail)
	CPAPI.JournalCheckpoint('marketTimes',phase,math.floor(((job.received or now)-job.sent)*1000),
		job.received and math.floor((now-job.received)*1000),job.late and 'late response window' or 'initial window')
	if job.deferred then
		CPAPI.JournalCheckpoint('marketRows',phase,job.deferred,job.recovered,'extra updates '..job.updates)
		CPAPI.JournalCheckpoint('marketValidation',phase,job.offset,job.rejected or 0,'validated / rejected')
		if phase=='incomplete' then
			CPAPI.JournalCheckpoint('marketStop',phase,job.index,job.deferred-job.recovered,job.field or detail)
			CPAPI.JournalCheckpoint('marketVolume',phase,job.count,job.volume,detail)
		end
	end
end

local function receiveBrowse(results)
	if not open or not api then return end
	results = results or (api.GetBrowseResults and api.GetBrowseResults())
	if type(results) ~= 'table' or #results == 0 then return end
	ConsolePortMarketCache = ConsolePortMarketCache or {}
	local key = browseKey()
	local prices = ConsolePortMarketCache[key] or {}
	local now, observed = GetServerTime(), {}
	for _, result in ipairs(results) do
		local id = result.itemKey and CPAPI.Scrub(result.itemKey.itemID)
		local price = CPAPI.Scrub(result.minPrice)
		if type(id) == 'number' and type(price) == 'number' and price > 0
			and (not observed[id] or price < observed[id]) then observed[id] = price end
	end
	local count = 0
	for id, price in pairs(observed) do prices[id] = {price = price, time = now}; count = count + 1 end
	ConsolePortMarketCache[key] = prices
	if count>0 then changed("browse") end
	if browseFallback and count > 0 then
		browseFallback = nil
		report(('Full scan unavailable. Cached browse prices for %d items.'):format(count))
	end
end

local function receiveItemSearch(itemKey)
	if not open or type(itemKey) ~= 'table' or not api or not api.GetNumItemSearchResults
		or not api.GetItemSearchResultInfo then return end
	local id = CPAPI.Scrub(itemKey.itemID)
	if type(id) ~= 'number' or id < 1 then return end
	local cheapest
	for index = 1, api.GetNumItemSearchResults(itemKey) do
		local row = api.GetItemSearchResultInfo(itemKey, index)
		if row then
			local amount, quantity = CPAPI.Scrub(row.buyoutAmount, row.quantity)
			if type(amount) == 'number' and amount > 0 and type(quantity) == 'number' and quantity > 0 then
				local unit = math.ceil(amount / quantity)
				cheapest = cheapest and math.min(unit, cheapest) or unit
			end
		end
	end
	if cheapest then receiveBrowse({{itemKey = itemKey, minPrice = cheapest}}) end
end

local pendingPurchases = {}
if hooksecurefunc and api and api.PlaceBid and api.GetAuctionInfoByID then
	-- Observe a player-initiated bid. Publish only a matching confirmed buyout.
	hooksecurefunc(api, 'PlaceBid', function(auctionID, amount)
		if not open then return end
		auctionID, amount = CPAPI.Scrub(auctionID, amount)
		if type(auctionID) ~= 'number' or type(amount) ~= 'number' then return end
		local ok, row = pcall(api.GetAuctionInfoByID, auctionID)
		if not ok or not row or not row.itemKey then return end
		local id, buyout, link = CPAPI.Scrub(row.itemKey.itemID, row.buyoutAmount, row.itemLink)
		if type(id) ~= 'number' or type(buyout) ~= 'number' or buyout <= 0 or amount ~= buyout then return end
		local now = GetServerTime()
		for key, purchase in pairs(pendingPurchases) do
			if now - purchase.time > 30 then pendingPurchases[key] = nil end
		end
		pendingPurchases[auctionID] = {itemID = id, price = buyout, variant = variant(link),
			time = now, key = partition()}
	end)
end

local function purchaseCompleted(auctionID)
	local purchase = pendingPurchases[auctionID]
	if not purchase then return end
	pendingPurchases[auctionID] = nil
	if GetServerTime() - purchase.time > 30 then return end
	ConsolePortMarketCache = ConsolePortMarketCache or {}
	local key = 'purchase/' .. purchase.key
	local recent = ConsolePortMarketCache[key] or {}
	recent[purchase.itemID] = {price = purchase.price, time = purchase.time, variant = purchase.variant}
	ConsolePortMarketCache[key] = recent
end

local function requestBrowse()
	local ah = AuctionHouseFrame
	local buy = ah and ah.BuyFrame
	local box = buy and buy.SearchBar and buy.SearchBar.SearchBox
	if not open or browseFallback or not api.SendBrowseQuery or not buy or not buy:IsShown()
		or (box and box:GetText() ~= '') then return end
	local ready, available = pcall(api.IsThrottledMessageSystemReady)
	if not ready or not available then return end
	browseFallback = true
	local order = Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price
	local sorts = order and {{sortOrder = order, reverseSort = false}} or {}
	local ok = pcall(api.SendBrowseQuery, {searchString = '', sorts = sorts})
	if not ok then browseFallback = nil end
end

interrupt=function(job,reason)
	if job~=active then return end
	job.field=reason
	stage(job,'incomplete',reason)
	fail(job,'Scan cancelled ('..reason..').',reason)
end

-- The native list is shared. Any other submission breaks our claim to it,
-- even when the new result happens to contain the same number of rows.
if api and api.ReplicateItems and hooksecurefunc then
	hooksecurefunc(api,'ReplicateItems',function()
		if active and not sending then interrupt(active,'new request') end
	end)
end

local function pause(job,reason)
	if job.paused then return end
	if job.offset then announce(job) end
	job.paused=reason
	job.pauseAt=GetTime()
	stopTimer(job,'deadline')
	job.pauseTimer=C_Timer.NewTimer(120,function()
		if job==active and job.paused then interrupt(job,'expired') end
	end)
	stamp(job,'pending','paused '..reason)
	note('marketPause','paused',job.count,job.offset,reason)
	report(progress(job)==100 and 'Validation paused ('..reason..').' or ('Scan paused at %d%% (%s).'):format(progress(job),reason))
end

local function boundary(job)
	job.changed=true
	job.boundary=true
	if job.paused then job.recheck=true end
	if job.phase=='reading' then
		if not job.paused or open or job.paused=='loading screen' then job.schedule() end
	elseif job.arrival and not loadingWorld and (open or job.paused=='loading screen') then
		scan()
	end
end

local function resumed(job)
	if not job.paused then return end
	stopTimer(job,'pauseTimer')
	local why=job.paused
	job.paused=nil
	stamp(job,'pending','resumed '..why)
	note('marketResume','observed',job.offset,math.floor(1000*(GetTime()-job.pauseAt)),why)
	report(progress(job)==100 and 'Resuming validation.' or ('Resuming scan from %d%%.'):format(progress(job)))
end

local function request()
	if not open or not wanted or active then return end
	if not api or not api.ReplicateItems or not api.IsThrottledMessageSystemReady
		or not api.GetNumReplicateItems or not api.GetReplicateItemInfo or not api.GetReplicateItemLink then
		wanted = false
		return report('Auction replication is unavailable.')
	end
	-- A ready message queue does not bypass the account replication throttle.
	local cooldown = nextReplication - GetServerTime()
	if cooldown > 0 then
		wanted = false
		status = 'Waiting for the auction replication cooldown.'
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('market','cooldown',0,cooldown,'no request') end
		return
	end
	local remaining = 30 - (GetTime() - lastRequest)
	if remaining > 0 then
		if not retryTimer then
			retryTimer = C_Timer.NewTimer(remaining, function()
				retryTimer = nil
				request()
			end)
		end
		status = 'Waiting for the next auction request.'
		return
	end
	local success, ready = pcall(api.IsThrottledMessageSystemReady)
	if not success then
		wanted = false
		return report('Could not check the auction throttle.')
	end
	if not ready then
		status = 'Waiting for the auction throttle.'
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('market','throttled','ready',false) end
		return
	end
	local job = {phase = 'waiting', partition = partition(), sent = GetTime(), milestone=0, heap=memory()}
	active, wanted, lastRequest = job, false, GetTime()
	syncEvents()
	stamp(job,'requested','native replication')
	note('market','requested','auction snapshot')
	report('Requesting auction data...')
	sending=true
	local ok, result = pcall(api.ReplicateItems)
	sending=nil
	if CPAPI.JournalCheckpoint then
		CPAPI.JournalCheckpoint('marketRequest',ok and result~=false and 'returned' or 'rejected',
			'list event',nil,not ok and 'native error' or result==false and 'false return' or 'acceptance unverified')
	end
	if not ok or result==false then
		stage(job,'rejected','request')
		fail(job, 'Auction request failed.','request')
		return requestBrowse()
	end
	if active ~= job or job.phase ~= 'waiting' then return end
	stage(job,'request returned','arrival unverified')
	report('Waiting for auction data.')
	job.deadline = C_Timer.NewTimer(30, function()
		job.deadline = nil
		if active == job and job.phase == 'waiting' then
			-- Preserve late responses without a second request or a permanent listener.
			job.late=true
			job.deadline=C_Timer.NewTimer(150,function()
				if active==job and job.phase=='waiting' then interrupt(job,'expired') end
			end)
			stage(job,'delayed','no response at deadline')
			if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('market','delayed','prices refreshed',false,'timeout') end
			report('Auction data delayed. Previous prices retained while awaiting a response.')
			requestBrowse()
		end
	end)
end

local function minimum(prices, key, value)
	if key and (not prices[key] or value < prices[key]) then prices[key] = value end
end

-- The first event exposes the list. More events can mean individual items
-- finished loading. Keep a bounded window of unresolved rows, never a copy
-- of all auctions. A load notification only wakes validation of the same list.
scan=function()
	local job = active
	if not job then return end
	if job.phase == 'reading' then
		job.updates = job.updates + 1
		-- An unexpected update without cold rows may be an unobserved
		-- same-size replacement. Verify the resolved prefix once per burst.
		if job.deferred==job.recovered and not job.loading then job.inspect=true end
		job.changed = true
		if job.wake then job.wake() end
		return
	end
	if job.phase ~= 'waiting' or (job.paused and not open and job.paused~='loading screen') then return end
	if not job.arrival then
		job.received,job.arrival=GetTime(),true
		nextReplication=GetServerTime()+15*60
		note('marketSignal','observed',math.floor((job.received-job.sent)*1000),open,'event ms / house open')
	end
	stopTimer(job,'deadline')
	if loadingWorld then return pause(job,'loading screen') end
	local ok, count = pcall(api.GetNumReplicateItems)
	if (not ok or count==0 or not count) and not open then return pause(job,'list unavailable while closed') end
	job.count = ok and count or nil
	stage(job,'event received',job.late and 'late' or 'on time')
	if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('marketArrival','list event',nil,job.count,'server total and request ID unavailable') end
	if not ok or type(count) ~= 'number' or count <= 0 or count%1 ~= 0 then
		local reason = not ok and 'count read' or count == 0 and 'empty' or 'invalid count'
		stage(job,'incomplete',reason)
		fail(job, 'No auction rows were received.',reason)
		return requestBrowse()
	end
	-- No partial rows exist before the first readable list. Never claim
	-- restoration of a snapshot we could not fingerprint.
	if job.paused then
		stopTimer(job,'pauseTimer')
		job.paused=nil
		note('marketContinuity','observed',nil,count,'first readable list')
	end
	job.phase, job.offset, job.updates, job.deferred, job.recovered = 'reading', 0, 0, 0, 0
	stamp(job,'pending','replicated list received')
	report('Received '..formatCount(count)..' auctions.'..(not open and ' Processing in the background.' or ''))
	job.slices,job.work,job.peak,job.slowest,job.adjustments=0,0,0,0,0
	job.reads,job.links,job.loads,job.hits,job.waited=0,0,0,0,0
	local prices, variants, commodities, classified, items = {}, {}, {}, {}, 0
	-- Only successful priced rows reach these aggregates, after any metadata retry.
	local lots, units, regional = {}, {}, {}
	local history=env.AHHistory
	local sample,identities,market={}, {},history and history.scope()
	local cursor, pending, requested, limit = 0, {}, {}, 512
	local retry, rounds, notified, expired, final, before = nil, 0
	local pool, loaded, links, linkIDs, cached = {}, {}, {}, {}, 0
	local first, last = {}, {}
	local check, signature, variantIDs, serial = nil, 0, {}, 0
	local extended,variantGap,petRows
	local function evidence(row,phase,detail)
		note('marketRecord',phase,row.index,row.id,(row.reason or 'row')..' / '..(row.kind or 'metadata')
			..' / reads '..row.reads..' / '..detail)
	end
	-- Exact raw links only. The same item can have many sale variants.
	local function getVariant(index,id)
		job.field = 'GetReplicateItemLink'
		job.links=job.links+1
		local raw=api.GetReplicateItemLink(index)
		if raw and linkIDs[raw]==id then
			job.hits=job.hits+1
			return links[raw],identities[raw]
		end
		local exact,payload=variant(raw)
		if not exact then
			if cage then
				variantGap=not raw and 'nil link' or raw=='' and 'empty link'
					or type(raw)~='string' and 'invalid type'
					or (raw:match('|H([%a]+):') or raw:match('^([%a]+):') or 'invalid link'):sub(1,20)
			end
			return
		end
		if cage and exact:sub(1,10)=='battlepet:' then
			if id~=cage then return false end
		elseif tonumber(exact:match('^item:(%d+)'))~=id then return false end
		local identity=history and identityOf(id,exact,payload) or exact
		if cached<8192 then
			links[raw],linkIDs[raw],identities[raw]=exact,id,identity
			cached=cached+1
		end
		return exact,identity
	end
	-- Compact order-independent check of resolved positions. Recovery can
	-- finish out of order. An interrupted prefix is re-read without adding
	-- prices, counting progress twice or retaining an array of raw auctions.
	local function contribution(i,id,q,b,exact)
		local token=exact and variantIDs[exact] or 0
		local value=((id*65537+q)*251+b+token*8191)%16777213
		return value*((i*7919+71)%16777213)
	end
	local function wake()
		if job.paused then return end
		notified = true
		if job.resume and not job.paused then job.resume() end
	end
	job.wake = wake
	local function defer(index, id, quantity, buyout, reason, row)
		if not row then
			row=pool[#pool] or {}
			if #pool>0 then pool[#pool]=nil end
			row.index,row.id,row.quantity,row.buyout=index,id,quantity,buyout
			if cage then row.kind,row.reads=nil,1 end
			job.since=job.since or GetTime()
			pending[#pending+1] = row
			job.deferred = job.deferred + 1
			if job.deferred == 1 then
				job.loading = requested
				syncEvents()
				stage(job,'cache pending',reason)
				if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('marketFirstWait','awaiting data',index,id,reason) end
			end
		end
		row.reason = reason
		if cage and reason=='missing variant' then
			row.kind=variantGap
			if not job.firstVariant then
				job.firstVariant=index
				evidence(row,'pending','deferred')
			end
		end
		if id and not requested[id] then
			requested[id] = true
			if not loaded[id] and C_Item and C_Item.IsItemDataCachedByID and C_Item.RequestLoadItemDataByID then
				if C_Item.IsItemDataCachedByID(id) then loaded[id]=true
				else
					job.loads=job.loads+1
					C_Item.RequestLoadItemDataByID(id)
				end
			end
		end
	end
	local function read(index, row)
		job.index, job.field = index, 'GetReplicateItemInfo'
		job.reads=job.reads+1
		local _, _, quantity, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id, complete = api.GetReplicateItemInfo(index)
		if not open and (not id or id==0) and (not quantity or quantity==0) and not buyout then return 'unavailable' end
		if id ~= nil and (type(id)~='number' or id<0 or id%1~=0) then return 'invalid itemID' end
		if quantity ~= nil and (type(quantity)~='number' or quantity<0 or quantity%1~=0) then return 'invalid quantity' end
		if buyout ~= nil and (type(buyout)~='number' or buyout<0 or buyout%1~=0) then return 'invalid buyout' end
		if id == 0 then id = nil end
		if quantity == 0 then quantity = nil end
		if row then
			if cage then row.reads=row.reads+1 end
			if (row.id and id and row.id~=id) or (row.quantity and quantity and row.quantity~=quantity)
				or (row.buyout and buyout and row.buyout~=buyout) then return 'replacement event' end
			row.id, row.quantity, row.buyout = row.id or id, row.quantity or quantity, row.buyout or buyout
		end
		local missing = not id and 'itemID' or not quantity and 'quantity' or not buyout and 'buyout'
			or complete==false and 'hasAllInfo=false'
		if missing then return defer(index,id,quantity,buyout,missing,row) end
		local exact,identity
		if buyout > 0 then
			local price = math.ceil(buyout / quantity)
			if classified[id] == nil then
				local commodity = false
				if api.GetItemKeyInfo and api.MakeItemKey then
					job.field = 'item key'
					local info = api.GetItemKeyInfo(api.MakeItemKey(id))
					if not info or type(info.isCommodity) ~= 'boolean' then
						return defer(index,id,quantity,buyout,'item key',row)
					end
					commodity = info.isCommodity
				end
				classified[id] = commodity
				items = items + 1
			end
			if classified[id] then
				local entry=commodities[id]
				if not entry then commodities[id]={price=price}
				elseif entry.price>price then entry.price=price end
			else
				exact,identity=getVariant(index,id)
				if exact==false then return 'variant mismatch' end
				if not exact then return defer(index,id,quantity,buyout,'missing variant',row) end
				if not variantIDs[exact] then serial=serial+1;variantIDs[exact]=serial end
				if id==cage and exact:sub(1,10)=='battlepet:' then
					petRows=(petRows or 0)+1
				else minimum(prices, id, price) end
				minimum(variants, exact, price)
			end
			local key = id==cage and exact and exact:sub(1,10)=='battlepet:' and exact or id
			if history and market then history.add(sample,key,identity,quantity,buyout,price) end
			minimum(lots,key,buyout)
			units[key]=(units[key] or 0)+quantity
			if classified[id] then minimum(regional,id,price) end
		end
		signature=(signature+contribution(index,id,quantity,buyout,exact))%2147483647
		local a=first.index and last or first
		a.index,a.id,a.quantity,a.buyout,a.exact=index,id,quantity,buyout,exact
		job.offset = job.offset + 1
		if row then
			if cage and row.index==job.firstVariant then evidence(row,'observed','resolved') end
			pool[#pool+1]=row
			pending[retry] = pending[#pending]
			pending[#pending] = nil
			job.recovered = job.recovered + 1
		end
	end

	local function sameList()
		if partition()~=job.partition then return 'snapshot mismatch' end
		job.field = 'GetNumReplicateItems'
		job.volume = api.GetNumReplicateItems()
		if not job.volume or job.volume==0 then return 'unavailable' end
		if job.volume ~= count then return 'volume changed' end
	end

	local function verify(index,a)
		job.index,job.field=index,'list identity'
		job.reads=job.reads+1
		local _,_,q,_,_,_,_,_,_,b,_,_,_,_,_,_,id,complete=api.GetReplicateItemInfo(index)
		if not q or not id or not b then return 'unavailable' end
		if a and (a.id~=id or a.quantity~=q or a.buyout~=b) then return 'replacement event' end
		local exact
		if b>0 and not classified[id] then
			exact=getVariant(index,id)
			if exact==nil then return 'unavailable' end
			if not variantIDs[exact] then return 'replacement event' end
		end
		if a then
			if exact~=a.exact then return 'replacement event' end
		else
			if complete==false then return 'unavailable' end
			check.sum=(check.sum+contribution(index,id,q,b,exact))%2147483647
		end
	end

	local cap,budget=batchSize,1
	local function readBatch(start)
		local problem=sameList()
		if problem then return problem end
		-- A cache fill also fires a list update. Coalesce each burst, verify
		-- both ends and compare pending fields again at recovery.
		if job.changed or job.boundary then
			if first.index then
				problem=verify(first.index,first)
				if not problem and last.index then problem=verify(last.index,last) end
				if problem then return problem end
			end
			if job.boundary then
				note('marketContinuity','observed',count,job.volume,open and 'reopened' or 'background')
			end
			job.changed,job.boundary=nil,nil
		end
		if job.recheck then check=nil;job.recheck=nil end
		if (job.paused or job.inspect) and not check then
			job.inspect=nil
			if cursor>0 and not first.index and #pending==0 then return 'unidentified list' end
			check={index=0,sum=0,skip={}}
			for i=1,#pending do
				local row=pending[i]
				if not row.id and not row.quantity and not row.buyout then return 'unidentified list' end
				check.skip[row.index]=row
			end
		end
		local used=job.reads-job.priorReads
		while used < cap do
			if check and check.index==cursor then
				if check.sum~=signature then return 'replacement event' end
				check=nil
				job.inspect=nil
				notified=true
				resumed(job)
				break
			elseif check then
				local i=check.index
				local a=check.skip[i]
				if a then
					job.index,job.field=i,'list identity'
					job.reads=job.reads+1
					local _,_,q,_,_,_,_,_,_,b,_,_,_,_,_,_,id=api.GetReplicateItemInfo(i)
					if (a.id and id~=a.id) or (a.quantity and q~=a.quantity) or (a.buyout and b~=a.buyout) then return 'replacement event' end
				else
					problem=verify(i)
				end
				check.index=i+1
			elseif retry then
				if retry == 0 then break end
				local row = pending[retry]
				problem = read(row.index,row)
				if not problem then retry = retry - 1 end
			else
				if cursor == count or #pending >= limit then break end
				problem = read(cursor)
				if not problem then cursor = cursor + 1 end
			end
			if problem then return problem end
			used = used + 1
			if start and used%10==0 and debugprofilestop()-start>=budget then break end
		end
		if cursor == count and #pending == 0 and not check then return sameList() end
	end
	local function abort(reason)
		stage(job,'incomplete',reason)
		local why=reason
		if cage and reason=='incomplete row' and pending[1] then
			why=reason..' '..job.index..', '..job.field..(pending[1].kind and ' / '..pending[1].kind or '')
		end
		return fail(job,'Auction data incomplete ('..why..').',reason)
	end

	local function step()
		if active~=job or loadingWorld then return end
		if GetTime()-job.received>900 then return interrupt(job,'expired') end
		job.slices=job.slices+1
		if job.slices%30==1 then
			local fps=GetFramerate and GetFramerate()
			budget=math.max(.4,math.min(1.15,60/math.max(fps or 60,1)))
		end
		job.priorReads=job.reads
		local start=debugprofilestop and debugprofilestop()
		local success, problem = pcall(readBatch,start)
		if active~=job then return end
		local used=job.reads-job.priorReads
		job.signature=signature
		job.peak=math.max(job.peak,used)
		if start then
			local elapsed=math.max(0,debugprofilestop()-start)
			job.work=job.work+elapsed
			job.slowest=math.max(job.slowest,elapsed)
			-- Double at most once per slice. Contract immediately on a slow
			-- frame, but do not infer spare capacity from a short final batch.
			if elapsed>=budget or used>=cap then
				local target=math.floor(used*budget*.9/math.max(.001,elapsed))
				local nextCap=math.max(10,math.min(maxBatch,cap*2,target))
				if cap~=nextCap then cap=nextCap;job.adjustments=job.adjustments+1 end
			end
		else cap=batchSize end
		if not success or problem then
			local lost=problem=='unavailable' or not success and
				(job.field=='GetNumReplicateItems' or job.field=='GetReplicateItemInfo' or job.field=='list identity' or job.field=='GetReplicateItemLink')
			if not open and lost then
				check=nil
				job.changed=true
				return pause(job,'native data inaccessible')
			end
			if success then job.field = problem end
			if job.field ~= 'volume changed' and job.field ~= 'GetNumReplicateItems' then job.rejected = 1 end
			return abort(success and problem or 'row read')
		end
		if check then return job.schedule() end
		if job.milestone+10<=progress(job) then
			local kb=memory()
			if kb then job.high=math.max(job.high or job.heap or 0,kb) end
			announce(job)
			if active~=job then return end
		end
		if retry and retry > 0 then return job.schedule() end
		-- Progress across separate item arrivals is not a stale notification.
		if retry and #pending < before then rounds = 1 end
		if #pending > 0 and (retry or cursor == count or #pending >= limit) then
			if final and not open and not job.waitedClosed then
				job.waitedClosed=true
				expired,final,rounds=nil,nil,0
				return pause(job,'metadata unavailable while closed')
			end
			-- A cold key may consume almost the whole wait before a missing
			-- link is first visible. One final Retail link window per scan.
			-- Never issue another query or synthesize the missing attributes.
			if final and cage and not extended and pending[1].reason=='missing variant' then
				extended='waiting'
				evidence(pending[1],'pending','link grace')
				stopTimer(job,'deadline')
				expired,final,notified,rounds=nil,nil,nil,3
			end
			if final then
				if cage then evidence(pending[1],'incomplete','deadline / prices retained') end
				job.index, job.field = pending[1].index, pending[1].reason
				job.rejected = #pending
				return abort('incomplete row')
			end
			-- Bound rescans even if the client keeps notifying for the same
			-- cold item. No polling and no second replication request.
			local function resume()
				if active ~= job or job.paused or not job.resume or (not expired and rounds >= 4) then return end
				before = #pending
				job.resume, retry, notified, rounds, final = nil, before, nil, rounds + 1, expired
				job.schedule()
			end
			job.resume = resume
			if not job.deadline then
				job.deadline = C_Timer.NewTimer(extended=='waiting' and 10 or 30,function()
					expired = true
					if job.resume and not job.paused then job.resume() end
				end)
			end
			if expired or rounds == 0 or notified then resume() end
			return
		end
		if retry then
			if extended=='waiting' then extended='used' end
			if job.since then job.waited=job.waited+GetTime()-job.since;job.since=nil end
			if job.deadline then job.deadline:Cancel(); job.deadline = nil end
			wipe(requested)
			retry, rounds, notified, expired, final = nil, 0, nil, nil, nil
		end
		if cursor < count then return job.schedule() end
		if active~=job then return end
		if job.paused or loadingWorld then return end
		if job.boundary or job.changed or job.inspect then return job.schedule() end
		if job.offset ~= count or job.deferred~=job.recovered or partition() ~= job.partition then
			job.field = 'snapshot mismatch'
			return abort(job.field)
		end
		if items == 0 then
			job.field = 'unpriced'
			stage(job,'incomplete','unpriced')
			fail(job, 'No priced auctions were received.','unpriced')
			return requestBrowse()
		end
		if petRows then note('marketPets','observed',count,petRows,'specific stat variants') end
		local commitStart=debugprofilestop and debugprofilestop()
		local valid,why=pcall(sameList)
		if not valid or why then
			if not open and (not valid or why=='unavailable') then return pause(job,'validation unavailable') end
			return abort(why or 'validation read')
		end
		ConsolePortMarketCache = ConsolePortMarketCache or {}
		local old = ConsolePortMarketCache[job.partition]
		local previous = old and old.prices
		local replacement = {
			time = GetServerTime(), prices = prices, variants = variants, count = items,
		-- The regional quote cache can change independently after this commit.
		lots=lots, units=units, regional=regional, archiveScope=job.partition,
		archiveClient=CPAPI.IsRetailVersion and 'retail' or 'forever', archiveMarket=market,
			previousPrices = previous, previousTime = old and old.time,
		}
		if next(commodities) then
			local key = 'commodity/' .. region()
			-- Complete the private replacement before either published write.
			for _,entry in pairs(commodities) do entry.time=replacement.time end
			for id,entry in pairs(ConsolePortMarketCache[key] or {}) do
				if commodities[id] and (type(entry)~='table' or type(entry.time)~='number') then
					job.field='regional cache'
					return abort(job.field)
				end
				if not commodities[id] or entry.time>=replacement.time then commodities[id]=entry end
			end
			ConsolePortMarketCache[key] = commodities
		end
		ConsolePortMarketCache[job.partition] = replacement
		if snapshot() ~= replacement or next(commodities) and ConsolePortMarketCache['commodity/'..region()]~=commodities then
			job.field = 'cache write'; return abort(job.field)
		end
		local commitMS=commitStart and debugprofilestop()-commitStart
		if commitMS then job.work=job.work+commitMS end
		note('marketCommit','confirmed',items,commitMS and math.floor(commitMS*1000),'cache readback / commit us')
		release(job,'confirmed','validated snapshot read back')
		if history and not pcall(history.commit,sample,replacement,old,market) then note('ahHistory','failed',nil,nil,'commit rejected') end
		changed('scan')
		stage(job,'snapshot stored',items)
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('market','rows processed',count,items) end
		report(('Scan complete. %s market prices cached from %s auctions in %ds.'):format(formatCount(items),formatCount(count),GetTime()-job.sent))
	end
	local function nextSlice()
		job.queued=nil
		step()
	end
	function job.schedule()
		if job.queued or active~=job or loadingWorld then return end
		job.queued=true
		RunNextFrame(nextSlice)
	end
	step()
end

-- Capture the client's current regional commodity results without sending
-- competing searches while the player is browsing or posting auctions.
local function commodityUpdated(itemID)
	if not open or type(itemID) ~= 'number' or not api.HasFullCommoditySearchResults
		or not api.GetNumCommoditySearchResults or not api.GetCommoditySearchResultInfo
		or not api.HasFullCommoditySearchResults(itemID)
		or api.GetNumCommoditySearchResults(itemID) < 1 then return end
	local result = api.GetCommoditySearchResultInfo(itemID, 1)
	local price = result and result.unitPrice
	if type(price) ~= 'number' or price <= 0 then return end
	local key = 'commodity/' .. region()
	ConsolePortMarketCache = ConsolePortMarketCache or {}
	ConsolePortMarketCache[key] = ConsolePortMarketCache[key] or {}
	ConsolePortMarketCache[key][itemID] = {price = price, time = GetServerTime()}
end

-- Forever's sell frame updates once per money field, before SetSearchResultPrice.
-- CalculateCommodityDeposit is nullable. Neither the money display nor the
-- native button refresh accepts nil. StartPost also asks the live form again.
local sell,waiting,hiddenMoney,priorPrice,currentForm
local function saleNote(key,phase,want,seen,detail)
	if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,key,phase,want,seen,detail) end
end
-- A click, a post call, and a native creation receipt are different edges.
-- Blizzard owns all submissions, confirmation, clearing and multi-sell.
local attempt, serial, watch = nil,0,{}
local function safeListing(fn,...)
 local ok=pcall(fn,...)
 if not ok then saleNote('listingObserver','failed',serial,nil,'native evidence unreadable') end
end
local function readNumber(fn,...)
 if not fn then return end
 local ok,v=pcall(fn,...)
 if ok then
  v=CPAPI.Scrub(v)
  if type(v)=='number' then return v end
 end
end
local function record(a,phase)
 local e=a.e
 e.stage=phase
 if CPAPI.JournalAuctionSnapshot and not pcall(CPAPI.JournalAuctionSnapshot,a.serial,a.form.PostButton,e) then
  saleNote('listingObserver','failed',a.serial,nil,'sale snapshot unavailable')
 end
end
-- Observe only the selected source. Counts and lock changes cannot establish
-- where an item went, even when the original slot fills again.
local function slotState(a)
 if not (a.slot and C_Container and C_Container.GetContainerItemInfo) then return end
 local info=C_Container.GetContainerItemInfo(a.bag,a.slot)
 local e=a.e
 if not info then e.slotMissing=true;return end
 local id=CPAPI.Scrub(info.itemID)
 if not id then return end
 if id~=a.id then e.slotChanged=true;return end
 local locked=CPAPI.Scrub(info.isLocked)
 e.stack=CPAPI.Scrub(info.stackCount)
 if not e.initialStack then e.initialStack=e.stack end
 if locked then e.locked=true elseif locked==false and e.locked then e.unlocked=true end
 if e.slotMissing then e.reappeared=true end
end
local function inventory(a)
 safeListing(slotState,a)
 local e=a.e
 local n=a.id and readNumber(C_Item.GetItemCount,a.id)
 if not n then return end
 e.bags=n
 if not e.initial then e.initial=n end
 if n<e.initial then e.decreased=true end
 if e.decreased and n>=e.initial then e.returned=true end
end
local function releaseButton(a)
 if not a.disabled then return end
 a.disabled=nil
 if open and a.form:IsShown() and a.form:GetItem() then a.form:UpdatePostButtonState() end
end
local function endListing(reason,matched)
 local a=attempt
 if not a then return end
 attempt=nil
 if a.timer then a.timer:Cancel() end
 syncEvents()
 local e=a.e
 inventory(a)
 e.finished=reason
 if matched then
  e.matched=true
  saleNote('listingResult','observed',a.id,a.serial,'created ID '..a.created..' matches owned item / quantity / buyout')
 else
  if (e.returned or e.reappeared) and not a.created then
   e.fault=true
   saleNote('listingReturn','incomplete',a.id,a.serial,'bag count or slot recovered without receipt / cause unknown')
  elseif a.sent and not a.created and not a.confirm and not e.denial then
   e.fault=true
   saleNote('listingMissing','incomplete',a.id,a.serial,reason..' / no creation evidence')
  end
  saleNote('listingResult','unverified',a.id,a.serial,reason..(a.created and ' / unmatched creation' or ' / no associated creation'))
 end
 record(a,'finished')
 releaseButton(a)
end
local function checkOwned()
 local a=attempt
 if not (a and a.created and a.id and api.GetNumOwnedAuctions and api.GetOwnedAuctionInfo) then return end
 local n=api.GetNumOwnedAuctions()
 a.e.owned=n
 for i=1,math.min(256,n) do
  local r=api.GetOwnedAuctionInfo(i)
  if r and r.auctionID==a.created then
   if r.itemKey and r.itemKey.itemID==a.id and r.quantity==a.qty and a.buy and a.buy>0
    and r.buyoutAmount==a.buy and not a.ambiguous and not a.e.multi and not a.e.denial then
    endListing('matched native creation',true)
   else
    a.e.different=true
    saleNote('listingEvidence','unverified',a.id,a.serial,'owned details differ or overlapping submissions')
   end
   return
  end
 end
end
local processEvents={
 AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED='queued',AUCTION_HOUSE_THROTTLED_MESSAGE_SENT='sentToQueue',
 AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED='response',AUCTION_HOUSE_THROTTLED_SYSTEM_READY='systemReady',
}
local function journalListing(event,value,total)
 local a=attempt
 if not a then return end
 local e=a.e
 if event=='AUCTION_HOUSE_AUCTION_CREATED' then
  if type(value)~='number' or not a.sent or a.confirm then return end
  if a.created and a.created~=value then a.ambiguous=true end
  a.created=value;e.receipt=value;e.receiptAt=GetTime()-a.start;e.ambiguous=a.ambiguous
  saleNote('listingReceipt','unverified',a.id,value,'native ID / attempt '..a.serial)
  checkOwned()
  if attempt==a and not e.different then releaseButton(a) end
 elseif event=='OWNED_AUCTIONS_UPDATED' then checkOwned()
 elseif event=='ITEM_LOCK_CHANGED' then
  if not a.slot or value~=a.bag or total~=a.slot then return end
  slotState(a)
 elseif event=='AUCTION_HOUSE_POST_ERROR' or event=='AUCTION_MULTISELL_FAILURE' then
  e.denial=event;e.fault=true
  saleNote('listingDenied','blocked',a.id,a.serial,event)
  saleNote('listingFailure','rejected',a.id,a.serial,event)
  return endListing('native post error')
 elseif event=='AUCTION_HOUSE_POST_WARNING' then
  e.warning=true
  saleNote('listingWarning','observed',a.id,a.serial,'native confirmation required')
 elseif event=='AUCTION_HOUSE_SHOW_ERROR' or event=='AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED' then
  if event=='AUCTION_HOUSE_SHOW_ERROR' then e.errorID=CPAPI.Scrub(value) else e.dropped=true end
  saleNote('listingEvidence','unverified',a.id,value,event..' during attempt '..a.serial)
 elseif event=='BAG_UPDATE_DELAYED' then
  inventory(a)
  if not e.bag then saleNote('listingBag','unverified',a.id,a.serial,'inventory changed / no listing proof') end
  e.bag=true
 elseif event=='AUCTION_MULTISELL_START' then e.multi=value
 elseif event=='AUCTION_MULTISELL_UPDATE' then e.completed=value;e.multi=total
 elseif processEvents[event] then
  -- These are shared queue edges, never an acknowledgement of this post.
  e[processEvents[event]]=GetTime()-a.start
 else return end
 if attempt==a then record(a,event) end
end
local function samePending(f,item,id)
 local a=attempt
 if not (a and a.sent and a.form==f and id and id==a.id and (not a.created or a.e.different)) then return false end
 if a.confirm then
  local overlay=AuctionHouseFrame.DialogOverlay
  if not (overlay and overlay:IsShown()) then return false end
 end
 if a.slot and item.GetBagAndSlot then
  local bag,slot=item:GetBagAndSlot()
  return a.bag==bag and a.slot==slot
 end
 return item==a.item
end
local function startListing(f,kind,item,duration,qty,price,buy)
 local id=item and item:IsValid() and C_Item.GetItemID(item)
 if samePending(f,item,id) then
  local a=attempt
  a.e.repeatPress=true
  record(a,'duplicate press')
  saleNote('listingDuplicate','blocked',id,a.serial,'same source still pending')
  return
 end
 local overlap=attempt and attempt.sent and not attempt.confirm and not attempt.created and attempt.id==id
 endListing('superseded')
 serial=serial+1
 local e={kind=kind,id=id,duration=duration,quantity=qty,price=price,buy=buy,ambiguous=overlap}
 local a={id=id,serial=serial,form=f,item=item,qty=qty,buy=kind=='Commodity' and price and price*qty or buy,
  ambiguous=overlap,e=e,start=GetTime(),click=true}
 if id and item.GetBagAndSlot then a.bag,a.slot=item:GetBagAndSlot() end
 attempt=a
 a.timer=C_Timer.NewTimer(20,function() if a==attempt then safeListing(endListing,a.confirm and 'confirmation not observed' or a.created and 'owned match unavailable' or 'receipt timeout') end end)
 syncEvents()
 inventory(a)
 e.deposit=f.Deposit and readNumber(f.Deposit.GetAmount,f.Deposit)
 e.ready=api.IsThrottledMessageSystemReady()
 e.cached=id and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id)
 e.enabled=f.PostButton:IsEnabled()
 local context=watch[f]
 if type(context)=='table' then
  e.selection=context.selection
  context.presses=(context.presses or 0)+1
  e.press=context.presses
  e.warm=context.warm
  e.prepared=context.prepared
  e.preparation=context.phase
  e.cause=context.cause
  e.sourceReady=context.location
  e.classification=context.status
  e.keyReady=context.keyReady
  e.prepChanges=context.changes
  e.async=context.async
  e.prepTime=context.since and GetTime()-context.since
  e.firstBlock=context.firstBlock
  e.stale=context.stale
 end
 if kind=='Item' then
  e.fieldBuy=f.PriceInput and readNumber(f.PriceInput.GetAmount,f.PriceInput)
  e.selectedPrice=CPAPI.Scrub(f.searchResultPrice)
  local mode=f.BuyoutModeCheckButton
  if mode and mode.GetChecked then e.buyoutMode=CPAPI.Scrub(mode:GetChecked()) end
 end
 record(a,'click')
 saleNote('listingInput','attempt',id,serial,kind..' qty '..tostring(qty)..' duration '..tostring(duration)..' price '..tostring(price)..' buy '..tostring(buy))
 saleNote('listingQuote','observed',serial,e.deposit,'cached '..tostring(e.cached)..' ready '..tostring(e.ready)..' enabled '..tostring(e.enabled))
end
local function trackForm(f,kind)
 if not (f and f.PostButton and f.GetPostDetails and f.GetItem and f.ClearPost and f.CachePendingPost and C_Timer and C_Timer.NewTimer
  and f.PostButton.HasScript and f.PostButton:HasScript('PreClick') and not f:IsForbidden()) or watch[f] then return end
 local context={selection=0}
 watch[f]=context
 local function begin() startListing(f,kind,f:GetPostDetails()) end
 f.PostButton:HookScript('PreClick',function() if open then safeListing(begin) end end)
 local function mark(phase,item,duration,qty,price,buy)
  local a=attempt
  if not a or a.form~=f then return end
  local e=a.e
  if phase=='request' or phase=='confirm' then
   if phase=='request' and (not a.click or a.sent) or phase=='confirm' and not a.confirm then
    a.ambiguous=true;e.ambiguous=true
    saleNote('listingDuplicate','mismatch',a.id,a.serial,'unpaired native post')
    return
   end
   if item~=a.item or duration~=e.duration or qty~=a.qty or price~=e.price or buy~=e.buy then
    a.ambiguous=true;e.ambiguous=true
    saleNote('listingArguments','mismatch',a.id,a.serial,'request differs from button snapshot')
   end
   e[phase]=GetTime()-a.start
   a.sent=true;e.sent=true;a.confirm=nil
  elseif phase=='pending' then a.confirm=true;e.pending=true
  elseif phase=='cleared' then e.cleared=f:GetItem()==nil;e.clearAt=GetTime()-a.start
  elseif phase=='slot' then
   if f:GetItem() then return end
   e.empty=true
  elseif phase=='returned' then
   if not a.click then return end
   e.retained=f:GetItem()==a.item and a.item~=nil
   a.click=nil
   if CPAPI.JournalStage then CPAPI.JournalStage('listingInput','unverified','button returned / see sale outcome') end
   if not (a.sent or a.confirm) then
    e.fault=true
    saleNote('listingDispatch','unverified',a.id,a.serial,'no request observed / item retained '..tostring(f:GetItem()~=nil))
    if not e.block and e.enabled then saleNote('listingMissing','incomplete',a.id,a.serial,'enabled click / no post observed') end
    return endListing('gate stopped or unavailable')
   end
  end
  record(a,phase)
  saleNote('listing'..phase,'unverified',a.id,a.serial,kind..' / slot empty '..tostring(f:GetItem()==nil))
 end
 local function observe(obj,key,phase)
  if type(obj[key])=='function' then hooksecurefunc(obj,key,function(...) safeListing(mark,phase,...) end) end
 end
 observe(api,'Post'..kind,'request')
 observe(api,'ConfirmPost'..kind,'confirm')
 observe(f,'CachePendingPost','pending')
 observe(f,'ClearPost','cleared')
 observe(f,'SetItem','slot')
 f.PostButton:HookScript('PostClick',function() safeListing(mark,'returned') end)
end
local function attachListings()
 if not (AuctionHouseFrame and hooksecurefunc and api) then return end
 safeListing(trackForm,AuctionHouseFrame.CommoditiesSellFrame,'Commodity')
 safeListing(trackForm,AuctionHouseFrame.ItemSellFrame,'Item')
end
local guarded={}
local function clearWait(f)
 if not waiting or (f and f~=waiting.form) then return end
 if hiddenMoney then hiddenMoney:Show();hiddenMoney=nil end
 local owner=guarded[waiting.form]
 if owner then owner.request,owner.askedLocation=nil,nil end
 local b=waiting.form.PostButton
 if waiting.label and b:GetText()==waiting.message then b:SetText(waiting.label) end
 waiting=nil
 syncEvents()
end
local function cancelSale(f)
 if waiting and (not f or waiting.form==f) then
  saleNote('auctionReadiness','cancelled',waiting.id,nil,'sell form closed or replaced')
  clearWait(f)
 end
 if not f or f==sell then priorPrice=nil end
 if currentForm and (not f or f==currentForm) then currentForm=nil;syncEvents() end
end
-- Event payloads can arrive out of order. They only wake a fresh read of
-- the live form. Never commit an event's quantity, quote or price.
local function refreshSale(event,id,success)
 if not open then return end
 local f=currentForm or waiting and waiting.form
 if not f or not f:IsShown() then return end
 local item=f:GetItem()
 if not item then return cancelSale(f) end
 local ctx=guarded[f]
 local wanted=ctx and ctx.id or waiting and waiting.id
 if type(id)=='table' then id=id.itemID end
 if id and wanted and id~=wanted then
  if ctx and not ctx.stale then ctx.stale=true;saleNote('auctionResponse','ignored',wanted,id,'other item') end
  return
 end
 if ctx then
  if ctx.updating then return end
  ctx.cause=event
  ctx.async=(ctx.async or 0)+1
 end
 if waiting and waiting.form==f then
  waiting.event=event
  if event=='ITEM_DATA_LOAD_RESULT' and success==false then
   saleNote('auctionReadiness','rejected',id,waiting.reason,'load failed / retain until positive readback')
  end
 end
 f:UpdatePostState()
end
local function guardSale(f,commodity)
 if not f or guarded[f] then return end
 -- Older commodity-only owners keep the original nullable quote guard.
 local full=api.IsSellItemValid and api.GetAvailablePostCount
 if not full and not (CPAPI.IsCamelotVersion and commodity) then return end
 if not (f.GetDepositAmount and f.CanPostItem and f.GetItem and f.UpdatePostState and f.UpdatePostButtonState and f.UpdateTotalPrice
  and (not commodity or f.SetSearchResultPrice and f.GetUnitPrice) and f.GetQuantity and f.GetDuration
  and f.PostButton and f.Deposit and f.Deposit.GetAmount and f.Deposit.MoneyDisplayFrame and f.HookScript
  and C_Item and C_Item.GetItemID and (commodity and api.CalculateCommodityDeposit or not commodity and api.CalculateItemDeposit))
  or f:IsForbidden() or f:IsProtected() or not f.PostButton.IsProtected or f.PostButton:IsProtected() then
  saleNote('auctionForm','unverified','native UI refresh','unsupported or protected')
  return
 end
 local ctx=watch[f] or {selection=0}
 guarded[f]=ctx
 if commodity then sell=f end
 local update,button,eligible=f.UpdatePostState,f.UpdatePostButtonState,f.CanPostItem
 local function phase(state,reason)
  if state~=ctx.phase or reason~=ctx.reason then
   ctx.phase,ctx.reason=state,reason
   ctx.changes=(ctx.changes or 0)+1
   if state=='preparing' then ctx.firstBlock=ctx.firstBlock or reason;ctx.warm=reason end
   saleNote('auctionPreparation',state,ctx.id,ctx.selection,(reason or 'native predicate')..' / '..(ctx.cause or 'form'))
  end
 end
 local function selectItem(self,item)
  if waiting then clearWait() end
  ctx.item=item
  ctx.id=item:IsValid() and CPAPI.Scrub(C_Item.GetItemID(item)) or nil
  ctx.guid=nil
  ctx.selection=ctx.selection+1
  ctx.since=GetTime();ctx.cause='selection'
  ctx.prepared,ctx.warm,ctx.firstBlock,ctx.request,ctx.stale=nil,nil,nil,nil,nil
  ctx.location,ctx.keyReady,ctx.status,ctx.askedLocation=nil,nil,nil,nil
  ctx.changes,ctx.presses,ctx.async=0,0,0
  currentForm=self
  syncEvents()
  phase('selection')
 end
 if full and f.SetItem then
  hooksecurefunc(f,'SetItem',function(self)
   local item=self:GetItem()
   if not item then
    ctx.item=nil;cancelSale(self)
    return
   end
   -- Base SetItem refreshes before the subclass installs stack and price.
   -- The final native setter need not generate another text-change edge.
   if not rawequal(ctx.item,item) then selectItem(self,item) end
   if self:IsShown() then ctx.cause='selection committed';self:UpdatePostState() end
  end)
 end
 local function waitFor(self,item,id,reason,tooltip)
  self.PostButton:SetEnabled(false)
  self.PostButton:SetTooltip(tooltip or RETRIEVING_ITEM_INFO)
  local money=self.Deposit.MoneyDisplayFrame
  if money:IsShown() then hiddenMoney=money;money:Hide() end
  if attempt and attempt.form==self and attempt.click and not attempt.sent and attempt.e.eligible==nil then attempt.e.block=reason end
  if not waiting then waiting={id=id,item=item,form=self};syncEvents() end
  if waiting.reason~=reason then
   waiting.reason=reason
   saleNote('auctionReadiness','incomplete',id,reason,tostring(self:GetQuantity())..' / '..tostring(self:GetDuration()))
  end
  ctx.prepared=false
  phase('preparing',reason)
  local b=self.PostButton
  if not tooltip and b.GetText and b.SetText and RETRIEVING_ITEM_INFO then
   waiting.label=waiting.label or b:GetText()
   waiting.message=RETRIEVING_ITEM_INFO
   if waiting.label and b:GetText()~=waiting.message then b:SetText(waiting.message) end
  elseif waiting.label and b:GetText()==waiting.message then b:SetText(waiting.label) end
  if id and CPAPI.IsEventValid('ITEM_DATA_LOAD_RESULT') then
   if ctx.location==false and not ctx.askedLocation and C_Item.RequestLoadItemData then
    ctx.askedLocation=true;C_Item.RequestLoadItemData(item)
   elseif ctx.location~=false and not ctx.request and C_Item.IsItemDataCachedByID and C_Item.RequestLoadItemDataByID and
     (not C_Item.IsItemDataCachedByID(id) or reason=='classification pending') then
    ctx.request=true;C_Item.RequestLoadItemDataByID(id)
   end
  end
  return false,tooltip or RETRIEVING_ITEM_INFO
 end
 local function ready(self)
  local item=self:GetItem()
  if not item then ctx.item=nil;cancelSale(self);return true end
  if full and (not rawequal(ctx.item,item) or currentForm~=self) then selectItem(self,item) end
  if not item:IsValid() then
   if full or not commodity then return waitFor(self,item,ctx.id,'invalid location',AUCTION_HOUSE_SELL_FRAME_ERROR_ITEM) end
   cancelSale(self);return true
  end
  local id=CPAPI.Scrub(C_Item.GetItemID(item))
  if waiting and (waiting.form~=self or item~=waiting.item or id~=waiting.id) then clearWait() end
  if full then
   ctx.id=ctx.id or id
   local guid=C_Item.GetItemGUID and CPAPI.Scrub(C_Item.GetItemGUID(item))
   if ctx.id and id~=ctx.id or ctx.guid and guid and guid~=ctx.guid then
    return waitFor(self,item,ctx.id,'sell item changed',AUCTION_HOUSE_SELL_FRAME_ERROR_ITEM)
   end
   ctx.guid=ctx.guid or guid
   if not id or not self:GetDuration() or type(self:GetQuantity())~='number' then return waitFor(self,item,id,'form incomplete') end
   local status=Enum and Enum.ItemCommodityStatus
   if status and api.GetItemCommodityStatus then
    ctx.status=CPAPI.Scrub(api.GetItemCommodityStatus(item))
    if ctx.status==nil or ctx.status==status.Unknown then return waitFor(self,item,id,'classification pending') end
    if ctx.status~=(commodity and status.Commodity or status.Item) then
     return waitFor(self,item,id,'wrong sell form',AUCTION_HOUSE_SELL_FRAME_ERROR_ITEM)
    end
   end
   if C_Item.IsItemDataCached and C_Item.RequestLoadItemData then ctx.location=C_Item.IsItemDataCached(item) end
   if CPAPI.IsEventValid('ITEM_DATA_LOAD_RESULT') and (ctx.location==false or
    C_Item.IsItemDataCachedByID and C_Item.RequestLoadItemDataByID and C_Item.IsItemDataCachedByID(id)==false) then
    return waitFor(self,item,id,'item data pending')
   end
   ctx.request,ctx.askedLocation=nil,nil
   -- Native key info is optional list decoration, not a posting prerequisite.
   if ctx.keyReady~=true and api.GetItemKeyFromItem and api.GetItemKeyInfo then
    local key=api.GetItemKeyFromItem(item)
    ctx.keyReady=key~=nil and api.GetItemKeyInfo(key)~=nil
   end
  end
  local amount=CPAPI.Scrub(self:GetDepositAmount())
  if attempt and attempt.form==self and attempt.click and not attempt.sent and attempt.e.eligible==nil then attempt.e.quote=amount end
  if type(amount)~='number' or amount<0 then return waitFor(self,item,id,'deposit unavailable') end
  if waiting then
   saleNote('auctionReadiness','deposit available',id,amount,waiting.event or 'form update')
   clearWait(self)
  end
  return true
 end
 function f:UpdatePostState()
  local pending=waiting and waiting.form==self
  if not ready(self) then return self:UpdateTotalPrice() end
  ctx.updating=true
  local ok,err=pcall(update,self)
  ctx.updating=nil
  if not ok then error(err,0) end
  if full and self:GetItem() and not waiting then
   ctx.prepared=self.PostButton:IsEnabled()
   phase(ctx.prepared and 'ready' or 'restricted')
  end
  if pending and not waiting and self:GetItem() then
   saleNote('auctionForm','refreshed',commodity and self:GetUnitPrice() or self:GetTotalPrice(),self.Deposit:GetAmount(),
    self.PostButton:IsEnabled() and 'post enabled' or 'native restrictions')
  end
 end
 -- Validate at Blizzard's last synchronous predicate. Only the native owner can
 -- post. A refresh never replays input, edits price/quantity, or clears a slot.
 function f:CanPostItem(...)
  if waiting and waiting.form==self then return false,RETRIEVING_ITEM_INFO end
  local ok,reason=ready(self)
  if not ok then return false,reason end
  local item=self:GetItem()
  if item and item:IsValid() then
   local id=CPAPI.Scrub(C_Item.GetItemID(item))
   local e=attempt and attempt.form==self and attempt.click and not attempt.sent and attempt.e
   if samePending(self,item,id) then
    attempt.disabled=true
    self.PostButton:SetEnabled(false)
    self.PostButton:SetTooltip(ERR_GENERIC_THROTTLE)
    return false,ERR_GENERIC_THROTTLE
   end
   local valid=not full or api.IsSellItemValid(item,false)
   if e and e.eligible==nil then e.valid=valid end
   if not valid then
    return waitFor(self,item,id,'sell item changed or invalid',AUCTION_HOUSE_SELL_FRAME_ERROR_ITEM)
   end
   if api.GetAvailablePostCount then
    local available=CPAPI.Scrub(api.GetAvailablePostCount(item))
    if e and e.eligible==nil then e.available=available end
    if type(available)~='number' or self:GetQuantity()>available then
     saleNote('listingQuantity','blocked',self:GetQuantity(),available,'live sellable count changed')
     if full then return waitFor(self,item,id,'quantity unavailable',AUCTION_HOUSE_SELL_FRAME_ERROR_QUANTITY) end
     return false,AUCTION_HOUSE_SELL_FRAME_ERROR_QUANTITY
    end
   end
  end
  local allowed,why=eligible(self,...)
  if attempt and attempt.form==self and attempt.click and not attempt.sent then
   -- Native processing can refresh the disabled button inside PostItem,
   -- before the secure post-hook runs. Keep the original decision.
   if attempt.e.eligible~=nil then
    attempt.e.refreshEligible=not not allowed
    return allowed,why
   end
   attempt.e.eligible=not not allowed
   if not allowed then attempt.e.block='native eligibility' end
  end
  return allowed,why
 end
 function f:UpdatePostButtonState()
  if not ctx.updating and (waiting and waiting.form==self or full and self:GetItem()) then return self:UpdatePostState() end
  return button(self)
 end
 f:HookScript('OnHide',function() cancelSale(f) end)
 f:HookScript('OnShow',function(self)
  if self:GetItem() then self:UpdatePostState() end
 end)
 if full and f.SetSearchResultPrice and not (commodity and CPAPI.IsCamelotVersion) then
  hooksecurefunc(f,'SetSearchResultPrice',function(self)
   if open and self:IsShown() and self:GetItem() then ctx.cause='price committed';self:UpdatePostState() end
  end)
 end
 if not (commodity and CPAPI.IsCamelotVersion) then return end
	hooksecurefunc(f,'SetSearchResultPrice',function(self,price)
		if not open or not price or not self:IsShown() then return end
		local committed=self:GetUnitPrice()
		local key=priorPrice and 'auctionNextPrice' or 'auctionFirstPrice'
		priorPrice=price
		if committed~=price then return saleNote(key,'mismatch',price,committed,'price fields') end
		-- SetNumber on unchanged fields need not fire OnTextChanged. This is
		-- the one boundary after all three fields have been committed.
		ctx.cause='price committed'
		self:UpdatePostState()
		saleNote(key,waiting and 'incomplete' or 'committed',price,committed,
			waiting and 'deposit pending' or self.PostButton:IsEnabled() and 'post enabled' or 'native restrictions')
	end)
	if f.PostButton.HookScript then
		f.PostButton:HookScript('OnClick',function()
			if waiting then
				saleNote('auctionPostBlocked','blocked',waiting.id,'deposit unavailable',
					tostring(f:GetQuantity())..' / '..tostring(f:GetDuration()))
				return saleNote('auctionSubmit','blocked',waiting.id,'deposit unavailable','manual post required after refresh')
			end
			saleNote('auctionSubmit','handler returned','native listing',f.pendingPost and 'confirmation pending' or 'server outcome unverified')
		end)
	end
end

local function observeSell()
 attachListings()
 if not (AuctionHouseFrame and hooksecurefunc and api) then return end
 if not watch[AuctionHouseFrame] and AuctionHouseFrame.SetDialogOverlayShown then
  watch[AuctionHouseFrame]=true
  hooksecurefunc(AuctionHouseFrame,'SetDialogOverlayShown',function(_,shown)
   if not shown and attempt and attempt.confirm and attempt.e.warning then
    attempt.e.dialogClosed=true
    safeListing(endListing,'confirmation closed without observed submit')
   end
  end)
 end
 guardSale(AuctionHouseFrame.CommoditiesSellFrame,true)
 guardSale(AuctionHouseFrame.ItemSellFrame,false)
end

-- The sell form and the scan may independently need the same item event.
-- A non-nil key record can still lack its name. Blizzard has already
-- stopped listening in this case. Revisit only the current browse rows.
local browseRows={pending={}}
do
	local watched,queued
	local function present(name)
		return type(name)=='string' and name:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):find('%S')
	end
	local function render(cell,row,previous,nextSet)
		local key=row.itemKey
		local id=key.itemID
		if not id or cell.rowData~=row or not cell.HandleItemNameTruncation or not cell.Text or not cell.Icon then return end
		local text=cell.Text:GetText()
		if present(text) and not previous[id] then return end
		local info=api.GetItemKeyInfo(key,cell.restrictQualityToFilter)
		if info and not present(info.itemName) and (key.battlePetSpeciesID or 0)==0 and (key.itemSuffix or 0)==0
			and (key.itemLevel or 0)==0 and C_Item and C_Item.GetItemInfo then
			local name,_,quality,_,_,_,_,_,_,icon=C_Item.GetItemInfo(id)
			if present(name) and quality==info.quality and icon==info.iconFileID then
				local copy={}
				for k,v in pairs(info) do copy[k]=v end
				copy.itemName=name
				info=copy
			end
		end
		if cell.rowData~=row or row.itemKey~=key then return end
		if info and present(info.itemName) and info.quality and info.iconFileID then
			cell:UpdateDisplay(key,info)
			local match=cell.Text:GetText()
			local ok=match and match:find(info.itemName,1,true) and cell.Icon:GetTexture()==info.iconFileID
			saleNote('auctionRow',ok and 'observed' or 'mismatch',id,row.totalQuantity,'current key name and icon readback')
		else
			if not info and cell.ClearDisplay then cell:ClearDisplay() end
			if not previous[id] and not nextSet[id] then
				saleNote('auctionRow','unverified',id,row.totalQuantity,'waiting for complete item key')
				if C_Item and C_Item.RequestLoadItemDataByID and (key.battlePetSpeciesID or 0)==0 then
					C_Item.RequestLoadItemDataByID(id)
				end
			end
			nextSet[id]=true
		end
	end
	local function reconcile()
		local box=watched
		local pending={}
		if open and box and box:IsVisible() then
			for _,line in box:EnumerateFrames() do
				local row=line.rowData
				if row and row.itemKey then
					for _,cell in ipairs(line.cells or {}) do render(cell,row,browseRows.pending,pending) end
				end
			end
		end
		local toggle=(next(browseRows.pending)==nil)~=(next(pending)==nil)
		browseRows.pending=pending
		if toggle then syncEvents() end
	end
	function browseRows.refresh()
		if queued or not open or not watched then return end
		queued=true
		RunNextFrame(function()
			queued=nil
			if open and not pcall(reconcile) then saleNote('auctionRow','failed',nil,nil,'visible row refresh') end
		end)
	end
	function browseRows.attach()
		local view=AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
		local box=view and view.ItemList and view.ItemList.ScrollBox
		if not (box and box.EnumerateFrames and api and api.GetItemKeyInfo and RunNextFrame) then return end
		if watched~=box then
			watched=box
			local events=ScrollBoxListMixin and ScrollBoxListMixin.Event
			if box.RegisterCallback and events and events.OnScroll then
				box:RegisterCallback(events.OnScroll,browseRows.refresh,browseRows)
			end
			if box.HookScript then box:HookScript('OnShow',browseRows.refresh) end
			if hooksecurefunc and view.ItemList.RefreshScrollFrame then hooksecurefunc(view.ItemList,'RefreshScrollFrame',browseRows.refresh) end
		end
		browseRows.refresh()
	end
end

syncEvents = CPAPI.CreateEventSubscription(frame, {
	items = {'ITEM_DATA_LOAD_RESULT'},
	sale = {'PLAYER_MONEY','PLAYER_REGEN_ENABLED'},
	locks = {'ITEM_LOCK_CHANGED'},
	listing = {'AUCTION_MULTISELL_START','AUCTION_MULTISELL_UPDATE','AUCTION_MULTISELL_FAILURE',
		'AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED','AUCTION_HOUSE_THROTTLED_MESSAGE_SENT','AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED'},
	keys = {'ITEM_KEY_ITEM_INFO_RECEIVED'},
	always = {'AUCTION_HOUSE_SHOW'},
	scan = {'REPLICATE_ITEM_LIST_UPDATE','PLAYER_LOGOUT','PLAYER_LEAVING_WORLD','PLAYER_ENTERING_WORLD'},
	open = {
		'AUCTION_HOUSE_CLOSED',
		'COMMODITY_SEARCH_RESULTS_UPDATED',
		'AUCTION_HOUSE_THROTTLED_SYSTEM_READY',
		'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED',
		'AUCTION_HOUSE_BROWSE_RESULTS_ADDED',
		'ITEM_SEARCH_RESULTS_UPDATED',
		'ITEM_SEARCH_RESULTS_ADDED',
		'COMMODITY_SEARCH_RESULTS_ADDED',
		'AUCTION_HOUSE_PURCHASE_COMPLETED',
		'AUCTION_HOUSE_AUCTION_CREATED',
		'AUCTION_HOUSE_POST_ERROR','AUCTION_HOUSE_POST_WARNING','AUCTION_HOUSE_SHOW_ERROR',
		'OWNED_AUCTIONS_UPDATED','AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED','BAG_UPDATE_DELAYED',
	},
}, function(group)
	if group == 'listing' then return attempt~=nil end
	if group == 'scan' then return active~=nil end
	if group == 'locks' then return attempt~=nil or open and currentForm~=nil end
	if group == 'sale' then return open and currentForm~=nil end
	if (group=='items' or group=='keys') and open and next(browseRows.pending) then return true end
	if group == 'items' then return open and (waiting or currentForm) or active and active.loading end
	if group == 'keys' then return open and waiting or active and active.loading end
	return group == 'always' or open
end)

if EventUtil and EventUtil.ContinueOnAddOnLoaded then
	EventUtil.ContinueOnAddOnLoaded('Blizzard_AuctionHouseUI',observeSell)
end
local function opened()
	if open then return end
	open = true
	observeSell()
	browseRows.attach()
	syncEvents()
	browseFallback = nil
	if active then
		stamp(active,'pending','auction house reopened')
		boundary(active)
		return
	end
	local cache = snapshot()
	local timestamp = cache and tonumber(cache.time)
	wanted = not timestamp or GetServerTime() - timestamp >= refreshAge
	request()
end

local function configure()
	syncEvents()
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then opened() end
end
frame:SetScript('OnEvent', function(_, event, ...)
	if attempt then safeListing(journalListing,event,...) end
	if event=='AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' or event=='AUCTION_HOUSE_BROWSE_RESULTS_ADDED' then
		browseRows.refresh()
	elseif event=='AUCTION_HOUSE_CLOSED' then
		wipe(browseRows.pending)
	elseif (event=='ITEM_DATA_LOAD_RESULT' or event=='ITEM_KEY_ITEM_INFO_RECEIVED') and next(browseRows.pending) then
		local item=...
		if type(item)=='table' then item=item.itemID end
		if not item or browseRows.pending[item] then browseRows.refresh() end
	end
	if event=='ITEM_LOCK_CHANGED' and currentForm then
		local item=currentForm:GetItem()
		if item and item.GetBagAndSlot then
			local b,s=item:GetBagAndSlot()
			local bag,slot=...
			if b==bag and s==slot then refreshSale(event) end
		end
	end
	if event=='ITEM_LOCK_CHANGED' or processEvents[event] and event~='AUCTION_HOUSE_THROTTLED_SYSTEM_READY'
		or event=='AUCTION_MULTISELL_START' or event=='AUCTION_MULTISELL_UPDATE' or event=='AUCTION_MULTISELL_FAILURE' then return end
	if event=='PLAYER_MONEY' or event=='PLAYER_REGEN_ENABLED' then return refreshSale(event) end
	if event=='BAG_UPDATE_DELAYED' or event=='AUCTION_HOUSE_THROTTLED_SYSTEM_READY' then refreshSale(event)
	elseif event=='ITEM_SEARCH_RESULTS_UPDATED' or event=='ITEM_SEARCH_RESULTS_ADDED' then refreshSale(event,...) end
	if event == 'AUCTION_HOUSE_SHOW' then opened()
	elseif event == 'AUCTION_HOUSE_CLOSED' then
		if retryTimer then retryTimer:Cancel(); retryTimer = nil end
		open=false
		cancelSale()
		safeListing(endListing,'auction house closed')
		open, wanted, browseFallback = false, false, nil
		wipe(pendingPurchases)
		syncEvents()
		if active then
			stamp(active,'pending','auction house closed')
			note('marketWindow','closed',active.count,active.offset,active.phase)
			if not active.paused then
				report(active.phase=='waiting' and 'Waiting for auction data in the background.' or
					'Continuing in the background.')
			end
			boundary(active)
		end
	elseif event=='PLAYER_LOGOUT' then
		if active then interrupt(active,'logout') end
	elseif event=='PLAYER_LEAVING_WORLD' then
		if active then
			loadingWorld=true
			if active.phase=='reading' then active.recheck=true;pause(active,'loading screen') end
		end
	elseif event=='PLAYER_ENTERING_WORLD' then
		loadingWorld=nil
		if active then boundary(active) end
	elseif event == 'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' then pcall(receiveBrowse)
	elseif event == 'AUCTION_HOUSE_BROWSE_RESULTS_ADDED' then pcall(receiveBrowse, ...)
	elseif event == 'ITEM_SEARCH_RESULTS_UPDATED' or event == 'ITEM_SEARCH_RESULTS_ADDED' then pcall(receiveItemSearch, ...)
	elseif event == 'AUCTION_HOUSE_AUCTION_CREATED' then
		-- The event contains no originating press or listing token.
		if CPAPI.JournalCheckpoint then CPAPI.JournalCheckpoint('auctionCreated','observed','native auction created',true,'input attribution unverified') end
	elseif event == 'AUCTION_HOUSE_PURCHASE_COMPLETED' then purchaseCompleted(...)
	elseif event == 'COMMODITY_SEARCH_RESULTS_ADDED' and api then
		refreshSale(event,...)
		pcall(commodityUpdated, ...)
	elseif event == 'REPLICATE_ITEM_LIST_UPDATE' then scan()
	elseif event == 'ITEM_DATA_LOAD_RESULT' or event == 'ITEM_KEY_ITEM_INFO_RECEIVED' then
		local id = ...
		if active and active.loading and active.loading[id] then active.wake() end
		refreshSale(event,...)
	elseif event == 'COMMODITY_SEARCH_RESULTS_UPDATED' and api then
		refreshSale(event,...)
		pcall(commodityUpdated, ...)
	else request() end
end)
configure()

-- Retain the legacy command for reading status. Open the AH to refresh stale data.
SLASH_CPMARKET1 = '/cpmarket'
SlashCmdList.CPMARKET = function(input)
	local id = tonumber(input) or (type(input) == 'string' and tonumber(input:match('item:(%d+)')))
	if id and id > 0 then
		local value = env:GetMarketEstimate(id, input)
		print('ConsolePort VR market: item ' .. id, value and env:FormatMarketMoney(value) or 'No cached price')
		return
	end
	local cache = snapshot()
	local home = homePartition()
	local saved = ConsolePortMarketCache
	local fallback = saved and home and saved[home]
	local message=status
	if active and active.offset then
		message=('%s %d%% (%s/%s).'):format(active.paused and 'Paused at' or (open and 'Processing' or 'Background processing'),
			progress(active),formatCount(active.offset),formatCount(active.count))
	end
	print('ConsolePort VR market: ' .. message, 'Realm key: ' .. partition(),
		home and ('Home: ' .. home) or '', 'Cached items: ' .. tostring(cache and cache.count or fallback and fallback.count or 0))
end

-- SellPrice is processed by Blizzard before this line callback. The
-- tooltip is still being laid out, so the price is included in its height.
local priced = setmetatable({}, {__mode = 'k'})
-- A purchase receipt is a total. A scan estimate is a unit price.
function CPAPI.ExcludeMarketPrice(id,link,bound)
 if bound then return true end
 local bind=C_Item and C_Item.GetItemInfo and CPAPI.Scrub(select(14,C_Item.GetItemInfo(link or id)))
 return bind==1 or bind==4
end
local function addPrice(tip, id, link, showEmpty, stack, bound)
	if priced[tip] or type(id) ~= 'number' or id <= 0 then return end
	if CPAPI.ExcludeMarketPrice(id,link,bound) then return end
	local price, _, approximate, purchase, previous = env:GetMarketEstimate(id, link)
	if type(price) == 'number' and price > 0 then
		tip:AddDoubleLine('AH price', env:FormatMarketMoney(price) .. (not purchase and stack and stack>1 and ' each' or '') .. (purchase and ' (paid total)' or previous and ' (previous scan)' or approximate and ' (base item)' or ''))
		if not purchase then
			-- Never multiply one variant by the count of other item variants.
   local limit=C_Item and C_Item.GetItemMaxStackSizeByID and CPAPI.Scrub(C_Item.GetItemMaxStackSizeByID(id))
   local owned=limit and limit>1 and C_Item.GetItemCount and CPAPI.Scrub(C_Item.GetItemCount(id,false))
			if stack and stack>1 then tip:AddDoubleLine('Stack value ('..stack..')',env:FormatMarketMoney(stack*price)) end
			if type(owned)=='number' and owned>1 and owned~=stack then tip:AddDoubleLine('Total owned value ('..owned..')',env:FormatMarketMoney(owned*price)) end
		end
	elseif showEmpty then
		tip:AddDoubleLine('AH price', 'No cached price', 1, 1, 1, 0.65, 0.65, 0.65)
	else
		return
	end
	priced[tip] = true
end

local explicitSlots = setmetatable({}, {__mode = 'k'})
local function isBagGetter(name)
	return name == 'GetBagItem' or name == 'GetBagItemChild'
end

local function readBagSlot(tip, info)
	local explicit = explicitSlots[tip]
	if explicit then return explicit[1], explicit[2] end
	if info and isBagGetter(info.getterName) and info.getterArgs then
		local bag, slot = CPAPI.Scrub(info.getterArgs[1], info.getterArgs[2])
		if type(bag) == 'number' and type(slot) == 'number' and slot > 0 then return bag, slot end
	elseif info and info.getterName and info.getterName ~= 'GetHyperlink' then
		return
	end
	local owner = tip:GetOwner()
	if not owner then return end
	if owner.GetSlotAndBagID then
		local slot, bag = CPAPI.Scrub(owner:GetSlotAndBagID())
		if type(bag) == 'number' and type(slot) == 'number' and slot > 0 then return bag, slot end
	end
	if owner.GetBagID and owner.GetID then return CPAPI.Scrub(owner:GetBagID()), CPAPI.Scrub(owner:GetID()) end
	return CPAPI.Scrub(owner.bagID), CPAPI.Scrub(owner.slotIndex)
end

local function itemIDFromLink(link)
	local key = itemString(link)
	return key and tonumber(key:match('^item:(%d+)'))
end

local function priceTooltip(tip, data, phase, bag, slot)
	if priced[tip] or InCombatLockdown() or tip:IsForbidden() then return end
	local info = tip.GetProcessingTooltipInfo and tip:GetProcessingTooltipInfo()
	if not info and tip.GetPrimaryTooltipInfo then info = tip:GetPrimaryTooltipInfo() end
	if info and info.append then return end
	data = data or (info and info.tooltipData)
	if bag == nil then bag, slot = readBagSlot(tip, info) end
	local bagItem = type(bag) == 'number' and type(slot) == 'number' and slot > 0
	if not bagItem and (not data or CPAPI.Scrub(data.type) ~= Enum.TooltipDataType.Item) then return end
	local id, link
	if bagItem then
		-- The native slot APIs are authoritative for an occupied bag slot.
		if C_Container.GetContainerItemID then id = CPAPI.Scrub(C_Container.GetContainerItemID(bag, slot)) end
		if C_Container.GetContainerItemLink then link = CPAPI.Scrub(C_Container.GetContainerItemLink(bag, slot)) end
		if not id and C_Item and C_Item.GetItemID and ItemLocation then
			local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
			if C_Item.DoesItemExist and CPAPI.Scrub(C_Item.DoesItemExist(location)) then
				id = CPAPI.Scrub(C_Item.GetItemID(location))
			end
		end
		if not id or not link then
			local item = C_Container.GetContainerItemInfo(bag, slot)
			if item then
				id = id or CPAPI.Scrub(item.itemID)
				link = link or CPAPI.Scrub(item.hyperlink)
			end
		end
	end
	if not link and type(data) == 'table' then link = CPAPI.Scrub(data.hyperlink) end
	if not link and phase ~= 'sell' and tip.GetItem then
		local _, tooltipLink = tip:GetItem()
		link = CPAPI.Scrub(tooltipLink)
	end
	if not link and info and info.getterName == 'GetHyperlink' and info.getterArgs then
		link = CPAPI.Scrub(info.getterArgs[1])
	end
	id = id or itemIDFromLink(link) or (type(data) == 'table' and CPAPI.Scrub(data.id))
	-- The cursor calls this before adding its controls. The SellPrice callback
	-- handles native money rows and leaves subsequent item lines untouched.
	local stack=bagItem and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag,slot)
	addPrice(tip, id, link, bagItem,stack and CPAPI.Scrub(stack.stackCount),stack and CPAPI.Scrub(stack.isBound))
end

function ConsolePort:AddBagAuctionPrice(tip, data, bag, slot)
	priceTooltip(tip, data, nil, bag, slot)
end

function ConsolePort:SetVRBagTooltip(tip, bag, slot)
	explicitSlots[tip] = {bag, slot}
	tip:SetBagItem(bag, slot)
	explicitSlots[tip] = nil
end

function env:SetPricedLootTooltip(tip, slot)
	tip:SetLootItem(slot)
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipDataProcessor.AddTooltipPreCall then
	local allTypes = TooltipDataProcessor.AllTypes or Enum.TooltipDataType.Item
	TooltipDataProcessor.AddTooltipPreCall(allTypes, function(tip)
		if tip:IsForbidden() then return end
		local info = tip.GetProcessingTooltipInfo and tip:GetProcessingTooltipInfo()
		if not info or not info.append then priced[tip] = nil end
	end)
	if TooltipDataProcessor.AddLinePostCall and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice then
		TooltipDataProcessor.AddLinePostCall(Enum.TooltipDataLineType.SellPrice, function(tip)
			priceTooltip(tip, nil, 'sell')
		end)
	end
	TooltipDataProcessor.AddTooltipPostCall(allTypes, function(tip, data)
		priceTooltip(tip, data, 'final')
	end)
end

-- Native bag setters can produce tooltip data with a different classification
-- or omit data callbacks. Use the setter's actual slot for that display path.
if hooksecurefunc and GameTooltip and GameTooltip.SetBagItem then
	hooksecurefunc(GameTooltip, 'SetBagItem', function(tip, bag, slot)
		if tip:IsForbidden() or InCombatLockdown() or not tip:IsShown() then return end
		bag, slot = CPAPI.Scrub(bag, slot)
		if type(bag) ~= 'number' or type(slot) ~= 'number' or slot < 1 then return end
		local hadPrice = priced[tip]
		priceTooltip(tip, nil, 'final', bag, slot)
		if not hadPrice and priced[tip] and tip:IsShown() then tip:Show() end
	end)
end
