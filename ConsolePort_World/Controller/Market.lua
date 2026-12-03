if not (CPAPI.IsRetailVersion or (CPAPI.ForeverFeatures and CPAPI.ForeverFeatures.market)) then return end
local env = CPAPI.GetEnv(...)
local frame = CreateFrame('Frame')
local api = C_AuctionHouse
local open, wanted, active, browseFallback
local retryTimer
local lastRequest = -math.huge
local status = 'No scan requested.'
local batchSize = 75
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
local function snapshot()
	return ConsolePortMarketCache and ConsolePortMarketCache[partition()]
end

local function itemString(link)
	return type(link) == 'string' and (link:match('|H(item:[^|]+)|h') or link:match('^(item:[%d:%-]+)$'))
end

-- Exclude link fields describing the viewer, not the auctioned item.
local function variant(link)
	local key = itemString(link)
	if not key then return end
	key = key:gsub('^(([^:]*:)[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:)[^:]*:[^:]*:[^:]*:', '%1:::')
	return key:gsub(':+$', '')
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

local function fail(job, message)
	if active ~= job then return end
	if job.deadline then job.deadline:Cancel(); job.deadline = nil end
	active = nil
	report(message .. ' Previous prices retained.')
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

local function request()
	if not open or not wanted or active then return end
	if not api or not api.ReplicateItems or not api.IsThrottledMessageSystemReady
		or not api.GetNumReplicateItems or not api.GetReplicateItemInfo or not api.GetReplicateItemLink then
		wanted = false
		return report('Auction replication is unavailable.')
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
		return
	end
	local job = {phase = 'waiting', partition = partition()}
	active, wanted, lastRequest = job, false, GetTime()
	report('Waiting for auction data.')
	local ok = pcall(api.ReplicateItems)
	if not ok then
		fail(job, 'Auction request failed.')
		return requestBrowse()
	end
	if active ~= job or job.phase ~= 'waiting' then return end
	job.deadline = C_Timer.NewTimer(30, function()
		job.deadline = nil
		if active == job and job.phase == 'waiting' then
			fail(job, 'Auction replication timed out.')
			requestBrowse()
		end
	end)
end

local function minimum(prices, key, value)
	if key and (not prices[key] or value < prices[key]) then prices[key] = value end
end

local function scan()
	local job = active
	if not open or not job or job.phase ~= 'waiting' then return end
	if job.deadline then job.deadline:Cancel(); job.deadline = nil end
	local ok, count = pcall(api.GetNumReplicateItems)
	if not ok or type(count) ~= 'number' or count <= 0 then
		fail(job, 'No auction rows were received.')
		return requestBrowse()
	end
	job.phase = 'reading'
	local offset, prices, variants, commodities, classified, items = 0, {}, {}, {}, {}, 0
	local function readBatch(limit)
		for index = offset, limit - 1 do
			local _, _, quantity, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = api.GetReplicateItemInfo(index)
			if type(id) == 'number' and id > 0 and type(quantity) == 'number' and quantity > 0
				and type(buyout) == 'number' and buyout > 0 then
				local price = math.ceil(buyout / quantity)
				if classified[id] == nil then
					local ok, info
					if api.GetItemKeyInfo and api.MakeItemKey then
						ok, info = pcall(function() return api.GetItemKeyInfo(api.MakeItemKey(id)) end)
					end
					classified[id] = ok and info and info.isCommodity or false
					items = items + 1
				end
				if classified[id] then
					minimum(commodities, id, price)
				else
					minimum(prices, id, price)
					minimum(variants, variant(api.GetReplicateItemLink(index)), price)
				end
			end
		end
	end
	local function step()
		if active ~= job or not open then return end
		local limit = math.min(count, offset + batchSize)
		local ok, problem = pcall(readBatch, limit)
		if not ok then return fail(job, 'Could not read auction rows: ' .. tostring(problem):sub(1, 220)) end
		offset = limit
		status = ('Processing auctions (%d/%d).'):format(offset, count)
		if offset < count then return RunNextFrame(step) end
		if items == 0 then
			fail(job, 'No priced auctions were received.')
			return requestBrowse()
		end
		ConsolePortMarketCache = ConsolePortMarketCache or {}
		local old = ConsolePortMarketCache[job.partition]
		local previous = old and old.prices
		ConsolePortMarketCache[job.partition] = {
			time = GetServerTime(), prices = prices, variants = variants, count = items,
			previousPrices = previous, previousTime = old and old.time,
		}
		if next(commodities) then
			local key = 'commodity/' .. region()
			local regional = ConsolePortMarketCache[key] or {}
			local time = GetServerTime()
			for id, price in pairs(commodities) do
				if not regional[id] or regional[id].time < time then regional[id] = {price = price, time = time} end
			end
			ConsolePortMarketCache[key] = regional
		end
		active = nil
		report(('Cached %d items from %d auction rows.'):format(items, count))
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

local syncEvents = CPAPI.CreateEventSubscription(frame, {
	always = {'AUCTION_HOUSE_SHOW'},
	open = {
		'AUCTION_HOUSE_CLOSED',
		'REPLICATE_ITEM_LIST_UPDATE',
		'COMMODITY_SEARCH_RESULTS_UPDATED',
		'AUCTION_HOUSE_THROTTLED_SYSTEM_READY',
		'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED',
		'AUCTION_HOUSE_BROWSE_RESULTS_ADDED',
		'ITEM_SEARCH_RESULTS_UPDATED',
		'ITEM_SEARCH_RESULTS_ADDED',
		'COMMODITY_SEARCH_RESULTS_ADDED',
		'AUCTION_HOUSE_PURCHASE_COMPLETED',
	},
}, function(group) return group == 'always' or open end)

local function opened()
	if open then return end
	open = true
	syncEvents()
	browseFallback = nil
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
	if event == 'AUCTION_HOUSE_SHOW' then opened()
	elseif event == 'AUCTION_HOUSE_CLOSED' then
		if active then fail(active, 'Scan cancelled when the Auction House closed.') end
		if retryTimer then retryTimer:Cancel(); retryTimer = nil end
		open, wanted, browseFallback = false, false, nil
		wipe(pendingPurchases)
		syncEvents()
	elseif event == 'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED' then pcall(receiveBrowse)
	elseif event == 'AUCTION_HOUSE_BROWSE_RESULTS_ADDED' then pcall(receiveBrowse, ...)
	elseif event == 'ITEM_SEARCH_RESULTS_UPDATED' or event == 'ITEM_SEARCH_RESULTS_ADDED' then pcall(receiveItemSearch, ...)
	elseif event == 'AUCTION_HOUSE_PURCHASE_COMPLETED' then purchaseCompleted(...)
	elseif event == 'COMMODITY_SEARCH_RESULTS_ADDED' and api then pcall(commodityUpdated, ...)
	elseif event == 'REPLICATE_ITEM_LIST_UPDATE' then scan()
	elseif event == 'COMMODITY_SEARCH_RESULTS_UPDATED' and api then pcall(commodityUpdated, ...)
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
	print('ConsolePort VR market: ' .. status, 'Realm key: ' .. partition(),
		home and ('Home: ' .. home) or '', 'Cached items: ' .. tostring(cache and cache.count or fallback and fallback.count or 0))
end

-- SellPrice is processed by Blizzard before this line callback. The
-- tooltip is still being laid out, so the price is included in its height.
local priced = setmetatable({}, {__mode = 'k'})
local function addPrice(tip, id, link, showEmpty)
	if priced[tip] or type(id) ~= 'number' or id <= 0 then return end
	local price, _, approximate, purchase, previous = env:GetMarketEstimate(id, link)
	if type(price) == 'number' and price > 0 then
		tip:AddDoubleLine('AH price', env:FormatMarketMoney(price) .. (purchase and ' (paid total)' or previous and ' (previous scan)' or approximate and ' (base item)' or ''))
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
	addPrice(tip, id, link, bagItem)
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
