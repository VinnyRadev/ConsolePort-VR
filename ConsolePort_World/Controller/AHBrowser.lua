-- Historical market browser. All reads below are local snapshot or item metadata reads.
local env = CPAPI.GetEnv(...)
if not env.AuctionArchiveScope then return end
local client = CPAPI.IsRetailVersion and 'retail' or 'forever'
local function receipt(key,phase,want,got,detail)
	if CPAPI.JournalCheckpoint then pcall(CPAPI.JournalCheckpoint,key,phase,want,got,detail) end
end
local function dictionary(v) if type(v)=='table' then return v end end
local function natural(n)
	if type(n)=='number' and n>0 and n<9007199254740992 and n%1==0 then return n end
end
local function keyOf(k)
	if type(k)=='string' then
		if client=='retail' and #k<100 then
			local a,b,c,h,p,s=k:match('^battlepet:(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)$')
			if a and natural(tonumber(a)) and natural(tonumber(b)) and tonumber(c)<=8 and natural(tonumber(h)) then return k end
		end
		if not k:match('^%d+$') then return end
		k=tonumber(k)
	end
	if natural(k) and k<2147483648 then return k end
end
local function field(t,k)
	if dictionary(t) then return t[k] or t[tostring(k)] end
end
local function snapshot()
	local regionKey,region=env:AuctionArchiveScope()
	local cache=dictionary(ConsolePortMarketCache) or {}
	local fk='browserFavorites/'..client..'/'..regionKey
	local s={scope=regionKey,fkey=fk,favorites=dictionary(cache[fk]) or {},now=GetServerTime()}
	local record=cache[regionKey]
	if record~=nil then
		if not dictionary(record) or not dictionary(record.prices)
			or not natural(record.time) or record.time>s.now
			or record.archiveClient and record.archiveClient~=client
			or record.archiveScope and record.archiveScope~=regionKey then
			s.invalid=true
		else
			s.at=record.time
			s.archiveMarket=record.archiveMarket
			s.primary=record.prices
			s.variants=dictionary(record.variants)
			s.lots=dictionary(record.lots)
			s.units=dictionary(record.units)
			s.regional=dictionary(record.regional)
			s.expected=natural(record.count)
			if not s.regional then s.legacy=dictionary(cache['commodity/'..region]) end
		end
	elseif dictionary(cache['browse/'..regionKey]) then
		-- Browse fallback is a rolling collection of observations, not a replication.
		s.partial=dictionary(cache['browse/'..regionKey])
	else s.missing=true end
	return s
end
local function quote(s,id)
	local t=s.at
	local n=natural(field(type(id)=='string' and s.variants or s.primary,id)) or natural(field(s.regional,id))
	if not n and s.legacy then
		local data=dictionary(field(s.legacy,id))
		if data and data.time==t then n=natural(data.price) end
	end
	local observation=dictionary(field(s.partial,id))
	if observation and natural(observation.time) and observation.time<=s.now then
		return nil,nil,nil,observation.time,natural(observation.price)
	end
	if n then return n,natural(field(s.lots,id)),natural(field(s.units,id)),t end
end
-- Stable public keys are numeric item IDs or exact retail pet stat keys.
-- Return value copies only. Callers must never receive the mutable SavedVariables.
local Archive={}
CPAPI.AuctionArchive=Archive
function Archive.Get(key)
	local s=snapshot()
	key=keyOf(key)
	if not key then return end
	local unit,lot,qty,at,indicative=quote(s,key)
	return {key=key,client=client,scope=s.scope,time=at,unit=unit,buyout=lot,quantity=qty,
		observed=indicative,favorite=s.favorites[key]==true,partial=s.partial~=nil,invalid=s.invalid}
end
local function favorite(s,id)
	if s.scope~=env:AuctionArchiveScope() then return end
	if ConsolePortMarketCache==nil then ConsolePortMarketCache={} end
	local t=dictionary(ConsolePortMarketCache)
	if not t or t[s.fkey]~=nil and t[s.fkey]~=s.favorites then return end
	t[s.fkey]=s.favorites
	local want=not s.favorites[id]
	s.favorites[id]=want or nil
	local ok=Archive.Get(id).favorite==want
	receipt('ahBrowseItem',ok and 'observed' or 'mismatch',want,not not s.favorites[id],'favorite readback')
	return ok
end

local item=C_Item or {}
local lower=strlower or string.lower
local function safe(fn,...)
	if not fn then return end
	local ok,a,b,c,d,e,f,g,h,i,j,k,l,m,n=pcall(fn,...)
	if ok then return CPAPI.Scrub(a,b,c,d,e,f,g,h,i,j,k,l,m,n) end
end
local classes={[0]='Consumables',[1]='Containers',[2]='Weapons',[3]='Gems',[4]='Armor',[5]='Reagents',
	[6]='Projectiles',[7]='Trade Goods',[8]='Enhancements',[9]='Recipes',[11]='Quivers',[12]='Quest Items',
	[13]='Keys',[16]='Glyphs',[17]='Battle Pets',[18]='WoW Token',[19]='Professions'}
local function category(class,sub)
	if class==15 and sub==5 then return 'Mounts' end
	if class==15 and sub==2 then return 'Companions' end
	if class==8 then return 'Enchantments' end
	return class and (classes[class] or 'Miscellaneous') or 'Unknown'
end
local function describe(r)
	if type(r.key)=='string' then
		local species,level,quality=r.key:match('^battlepet:(%d+):(%d+):(%d+)')
		r.species,r.petLevel,r.quality=tonumber(species),tonumber(level),tonumber(quality)
		r.category='Battle Pets'
		r.name,r.icon=safe(C_PetJournal and C_PetJournal.GetPetInfoBySpeciesID,r.species)
	else
		local id,kind,sub,slot,icon,class,subID=safe(item.GetItemInfoInstant or GetItemInfoInstant,r.key)
		r.icon,r.sub,r.slot=icon,sub,slot~='' and slot or nil
		r.category=category(class,subID)
	end
end
local function metadata(r)
	if r.species then
		if not r.name then describe(r) end
	else
		local name,_,q,il,req,_,sub,_,slot,icon,_,class,subID=safe(item.GetItemInfo or GetItemInfo,r.key)
		if type(name)~='string' or name=='' then return end
		r.name,r.quality,r.il,r.req=name,q,natural(il),natural(req)
		r.icon,r.sub,r.slot=icon or r.icon,sub or r.sub,slot and slot~='' and slot or r.slot
		if class then r.category=category(class,subID) end
	end
	if type(r.name)=='string' then r.fold=lower(r.name);return true end
end
local function usable(r)
	if r.species or not r.name then return end
	local f=item.IsUsableItem or IsUsableItem
	local can,lacks=safe(f,r.key)
	if type(can)=='boolean' then return can and 'Usable' or lacks and 'Low power' or 'Not usable' end
end
-- Versioned, client/market-scoped time series. Only the validated scanner
-- publishes samples. Reading a favourite, a quote or a browse row never writes.
local H={day=86400,revision=0,periods={1,7}}
env.AHHistory=H
do
local floor,min,max=math.floor,math.min,math.max
local day=H.day
local function scope()
	local realm,region=env:AuctionArchiveScope()
	local faction=client=='forever' and UnitFactionGroup and UnitFactionGroup('player')
	if client=='forever' and not faction then return end
	return client..'/'..realm..(faction and '/'..faction or ''),client..'/regional/'..region
end
H.scope=scope
-- Printable variable-width integers. Avoid quotes, backslashes and control
-- characters in SavedVariables. Values 0..43 occupy one byte.
local digits={}
for i=0,87 do digits[i]=string.char(35+i+(i>=57 and 1 or 0)) end
local function put(t,n)
	assert(n>=0 and n%1==0 and n<9007199254740992)
	while n>=44 do t[#t+1]=digits[44+n%44];n=floor(n/44) end
	t[#t+1]=digits[n]
end
local function take(s,i)
	local n,f=0,1
	repeat
		local x=s:byte(i)-35
		if x>=57 then x=x-1 end
		assert(x>=0 and x<88 and f<9007199254740992)
		n=n+(x%44)*f;i=i+1
		if x<44 then return n,i end
		f=f*44
	until false
end
-- Per observation: UTC, floor, quantity, range, listed copper, listing count.
-- Singleton/uniform prices omit the redundant range and total where exact.
local function pack(a)
	local simple=a.listings==1 and a.cost==a.low*a.q
	local t={simple and '|' or '~'}
	put(t,a.t);put(t,a.low);put(t,a.q)
	if not simple then
		put(t,a.high-a.low);put(t,a.listings)
		put(t,a.cost==a.low*a.q and 0 or a.cost)
	end
	return table.concat(t)
end
local function unpackPoint(s,i,reuse)
	local marker=s:sub(i,i)
	assert(marker=='|' or marker=='~')
	local a=reuse or {n=1}
	a.t,i=take(s,i+1);a.low,i=take(s,i);a.q,i=take(s,i)
	assert(a.low>0 and a.t>0)
	a.last=a.low
	if marker=='~' then
		a.high,i=take(s,i);a.high=a.high+a.low
		a.listings,i=take(s,i);a.cost,i=take(s,i)
	else a.high,a.listings,a.cost=a.low,1,0 end
	if a.cost==0 then a.cost=a.low*a.q end
	return a,i
end
-- Series are newest first. Locate the first expired marker without decoding
-- or rewriting the remaining points. Neither delimiter is an integer digit.
local function compact(s,now)
	local cut=now-7*day
	if take(s,2)<=cut then return '' end
	local last=s:match('.*()[|~]')
	if take(s,last+1)>cut then return s end
	local lo,hi=2,last
	while lo<hi do
		local mid=floor((lo+hi)/2)
		local pos=s:find('[|~]',mid)
		if take(s,pos+1)<=cut then hi=mid else lo=pos+1 end
	end
	local i=s:find('[|~]',lo)
	return s:sub(1,i-1)
end
-- An item group indexes exact auction identities; bare commodity and pet
-- series need no subsidiary table. Never use a pooled item-ID quantity for gear.
local function append(t,key,point)
	local prev=t[key] or ''
	if prev~='' then
		local prior=take(prev,2)
		if prior>point.t then return false,'stale' end
		if prior==point.t then
			local head=pack(point)
			local boundary=prev:sub(#head+1,#head+1)
			if prev:sub(1,#head)==head and (boundary=='' or boundary=='|' or boundary=='~') then return false,'replay' end
			return false,'conflict'
		end
	end
	t[key]=pack(point)..prev
	return true
end
local function save(t,key,a)
	local old=t[key]
	if type(old)=='table' then return append(old,a.variant,a) end
	if a.variant==key then return append(t,key,a) end
	local variants={[key]=old}
	local ok=append(variants,a.variant,a)
	t[key]=variants
	return ok
end
-- Only sums are staged, never rows or sellers. Record an independent floor
-- per variant. Unpriced listings are absent from both numerator and denominator.
function H.add(batch,key,variant,quantity,buyout,unit)
	if not key or not quantity or quantity<=0 or not buyout or buyout<=0 or not unit or unit<=0 then return end
	local k=variant or key
	if type(variant)=='string' and variant=='item:'..key then k=key end
	local a=batch[k]
	if not a then
		batch[k]={id=key,variant=k,low=unit,high=unit,q=quantity,cost=buyout,listings=1,regional=not variant and client=='retail'}
	else
		a.low,a.high=min(unit,a.low),max(unit,a.high)
		a.q=a.q+quantity;a.cost=a.cost+buyout;a.listings=a.listings+1
	end
end
local function legacy(old,a,t)
	if not old or old.archiveClient~=client or old.archiveScope~=t or not natural(old.time) then return end
	-- Old realm-wide tables have no faction or per-variant quantities.
	local value
	if a.regional then value=field(old.regional,a.id)
	elseif client=='retail' and type(a.id)=='string' then value=field(old.variants,a.id) end
	if natural(value) then return {t=old.time,low=value,high=value,variant=a.variant,q=0,cost=0,listings=0} end
end
local function validGroup(group)
	return type(group)=='table' and type(group.items)=='table'
		and (group.pruned==nil or group.pruned==0 or natural(group.pruned))
end
local function maintain(store,at,step,realm,region)
	local rejected,seriesErrors,where=0,0,nil
	for key,group in pairs(store) do
		if not validGroup(group) then
			rejected=rejected+1
			local role=key==realm and 'realm' or key==region and 'region' or 'other'
			where=where and where~=role and 'multiple' or role
			step()
		elseif (group.pruned or 0)<at then
			local function prune(t,k,v)
				local ok,s=pcall(compact,v,at)
				if ok then t[k]=s~='' and s or nil
				else seriesErrors=seriesErrors+1 end
				step()
			end
			for k,v in pairs(group.items) do
				if type(v)=='table' then
					for id,str in pairs(v) do prune(v,id,str) end
					if not next(v) then group.items[k]=nil end
				else prune(group.items,k,v) end
			end
			group.pruned=at
		end
	end
	return rejected,seriesErrors,where
end
local jobs={}
local function pump()
	local job=jobs[1]
	local ok,err=coroutine.resume(job)
	if not ok then receipt('ahHistory','failed',nil,nil,'history aggregation') end
	if coroutine.status(job)=='dead' then table.remove(jobs,1) end
	if jobs[1] then RunNextFrame(pump) end
end
function H.commit(batch,record,old,owner)
	local cache=ConsolePortMarketCache
	local realm,region=scope()
	if record.partial or not realm or realm~=owner or client~=record.archiveClient or record.archiveScope~=env:AuctionArchiveScope()
		or not cache or cache[record.archiveScope]~=record or not natural(record.time) or record.time>GetServerTime() or not next(batch) then
		receipt('ahHistory','unverified',nil,nil,'scope or commit unavailable');return
	end
	local at=record.time
	if #jobs>=3 then receipt('ahHistory','failed',nil,nil,'commit backlog');return end
	receipt('ahHistory','attempt',at,nil,'validated replication')
	jobs[#jobs+1]=coroutine.create(function()
		local ticks,start=0,debugprofilestop and debugprofilestop()
		local function step()
			ticks=ticks+1
			if ticks>=512 or ticks%8==0 and start and debugprofilestop()-start>=(InCombatLockdown() and .25 or 1.1) then
				coroutine.yield();ticks=0;start=debugprofilestop and debugprofilestop()
			end
		end
		if cache.ahHistory1~=nil and type(cache.ahHistory1)~='table' then
			receipt('ahHistory','failed',nil,nil,'invalid history root preserved');return
		end
		local store=cache.ahHistory1 or {}
		cache.ahHistory1=store
		local invalid,broken,role=maintain(store,at,step,realm,region)
		local saved,duplicates,failed,stale,conflicts=0,0,0,0,0
		for k,a in pairs(batch) do
			local scopeKey=a.regional and region or realm
			local group=store[scopeKey]
			if group~=nil and not validGroup(group) then
				failed=failed+1
			else
				if group==nil then group={items={},pruned=at};store[scopeKey]=group end
				a.t=at
				if not group.items[a.id] then
					local v=legacy(old,a,record.archiveScope)
					if v and v.t<at and v.t>at-7*day then
						save(group.items,a.id,v)
					end
				end
				local ok,added,reason=pcall(save,group.items,a.id,a)
				if not ok then failed=failed+1
				elseif added then
					local v=group.items[a.id]
					if type(v)=='table' then v=v[k] end
					local check=unpackPoint(v,1)
					if check.t==at and check.low==a.low and check.q==a.q then saved=saved+1 else failed=failed+1 end
				elseif reason=='stale' then stale=stale+1
				elseif reason=='conflict' then conflicts=conflicts+1
				else duplicates=duplicates+1 end
			end
			step()
		end
		H.revision=H.revision+1
		local problem=failed+stale+conflicts+invalid+broken>0
		local detail='series readback / duplicate '..duplicates
		if invalid>0 then detail=detail..' / invalid group '..role..' '..invalid end
		if broken>0 then detail=detail..' / invalid series '..broken end
		if stale>0 then detail=detail..' / stale '..stale end
		if conflicts>0 then detail=detail..' / conflict '..conflicts end
		receipt('ahHistory',problem and 'failed' or 'observed',saved+failed+stale+conflicts,saved,detail)
		if H.changed then H.changed() end
	end)
	if #jobs==1 then RunNextFrame(pump) end
end

local function choose(group,key,choices,prefix)
	local series=group and group.items and group.items[key]
	if not series then return end
	local function push(id,value)
		if type(value)~='string' then return end
		local at,i=take(value,2)
		choices[#choices+1]={key=id,str=value,t=at,price=take(value,i),scope=prefix}
	end
	if type(series)=='table' then for id,v in pairs(series) do push(id,v) end
	else push(key,series) end
end
local function selectSeries(key,now)
	local realm,region=scope()
	local store=ConsolePortMarketCache and ConsolePortMarketCache.ahHistory1
	local choices={}
	if realm and store then
		choose(store[realm],key,choices,realm)
		choose(store[region],key,choices,region)
	end
	for i=#choices,1,-1 do
		local age=now-choices[i].t
		if age<0 or age>=7*day then table.remove(choices,i) end
	end
	table.sort(choices,function(a,b)
		if a.t~=b.t then return a.t>b.t end
		if a.price~=b.price then return a.price<b.price end
		return tostring(a.key)<tostring(b.key)
	end)
	return choices
end
function H.choices(key,now)
	local ok,t=pcall(selectSeries,key,now)
	if ok then return t end
	receipt('ahHistory','failed',nil,nil,'invalid history index')
	return {}
end
local function delta(v,b)
	if v and b and b>0 then return (v-b)*100/b end
end
-- Use the same math for chart and ordering. The list needs only four
-- numbers per row, so never materialize the whole graph during a sort.
local function calculate(str,now,days,st)
	local sum,quantity,qn,mean,m2,n=0,0,0,0,0,0
	local latest,q,previous,priorQ,oldest
	local i,cut=1,now-min(days,7)*day
	local scratch=not st and {}
	while i<=#str do
		local a;a,i=unpackPoint(str,i,scratch)
		if a.t<=cut then break end
		if a.t<=now then
			n=n+1;oldest=a.t
			if st then
				st.points[n]=a
				st.low=min(st.low or a.low,a.low);st.high=max(st.high or a.high,a.high)
			end
			if n==1 then latest,q=a.low,a.q
			else
				if n==2 then previous,priorQ=a.low,a.q end
				sum=sum+a.low
				if a.q>0 then quantity=quantity+a.q;qn=qn+1 end
			end
			local diff=a.low-mean
			mean=mean+diff/n;m2=m2+diff*(a.low-mean)
		end
	end
	local avg=n>1 and sum/(n-1) or nil
	if st then
		st.avg,st.latest,st.count=avg,st.points[1],n
		if qn>0 then st.quantity=quantity/qn end
	end
	return delta(latest,avg),delta(latest,previous),n>=3 and math.sqrt(max(0,m2/n))/mean or nil,delta(q,priorQ),oldest
end
function H.stats(entry,now,days)
	local st={points={}}
	local ok
	ok,st.diff,st.change,st.stability,st.availability=pcall(calculate,entry and entry.str or '',now,days,st)
	if not ok then receipt('ahHistory','failed',nil,nil,'invalid time series');return {points={},count=0} end
	return st
end
local function rank(r,s,now)
	local data=s.data
	local store=ConsolePortMarketCache and ConsolePortMarketCache.ahHistory1
	if not store then return end
	if not data.histRealm then data.histRealm,data.histRegion=scope() end
	local group=store[field(data.regional,r.key) and data.histRegion or data.histRealm]
	local str=group and group.items[r.key]
	if type(str)=='table' then
		local entry=H.choices(r.key,now)[1]
		str=entry and entry.str
	end
	if not str then return end
	local at,i=take(str,2)
	if at~=r.at or take(str,i)~=r.unit then return end
	return calculate(str,now,7)
end
function H.metrics(r,s)
	local now=s.working and s.data.now or GetServerTime()
	if r.inspected then
		local a=r.inspected
		local t=a.unit and not a.stale and a.stats.latest and a.stats.latest.t==a.time and a.stats
		r.diff,r.change,r.stability,r.availability=t and t.diff or nil,t and t.change or nil,t and t.stability or nil,t and t.availability or nil
		return
	end
	if r.revision==H.revision and r.untilTime and now<r.untilTime then return end
	r.revision,r.untilTime=H.revision,nil
	r.diff,r.change,r.stability,r.availability=nil,nil,nil,nil
	if not r.unit or not r.at or now-r.at>=day or s.data.partial then return end
	local ok,diff,change,stability,availability,oldest=pcall(rank,r,s,now)
	if not ok then receipt('ahHistory','failed',nil,nil,'invalid rank series');return end
	if oldest then r.untilTime=min(r.at+day,oldest+7*day) end
	r.diff,r.change,r.stability,r.availability=diff,change,stability,availability
end
function H.percent(v,color)
	if not v then return '—' end
	local neutral=math.abs(v)<.5
	local label=neutral and '~0%' or ('%+.1f%%'):format(v)
	return color and (neutral and '|cffcccccc' or v<0 and '|cff49df87' or '|cffff786b')..label..'|r' or label
end
end


local function makeRow(s,key)
	local unit,buy,qty,at,price=quote(s,key)
	local r={key=key,unit=unit,buy=buy,qty=qty,at=at,price=price}
	describe(r)
	return r
end
local sorts={{'unit','Unit price'},{'buy','Buyout'},{'fold','Name'},{'il','Item level'},
	{'req','Required level'},{'qty','Quantity'},{'quality','Rarity'},
	{'diff','7d Below avg'},{'diff','7d Above avg',true},{'change','7d Increase',true},
	{'change','7d Decrease'},{'stability','7d Stable'},{'availability','7d Qty change',true}}
local function accepts(r,f,fav)
	local price=r.unit or r.price
	return (not f.name or r.fold and r.fold:find(f.name,1,true))
		and (not f.category or f.category=='Favorites' and fav or f.category==r.category)
		and (not f.fav or fav) and (not f.slot or f.slot==r.slot) and (not f.sub or f.sub==r.sub)
		and (not f.quality or f.quality==r.quality) and (not f.min or price and price>=f.min)
		and (not f.max or price and price<=f.max) and (not f.level or r.req and r.req<=f.level)
		and (not f.il or r.il and r.il>=f.il) and (not f.use or usable(r)=='Usable')
end
local function before(field,desc)
	return function(a,b)
		local x,y=a[field],b[field]
		if field=='unit' then x,y=x or a.price,y or b.price end
		if x==y then
			if type(a.key)==type(b.key) then return a.key<b.key end
			return type(a.key)=='number'
		end
		if x==nil then return false elseif y==nil then return true end
		if desc then return x>y end
		return x<y
	end
end
-- Bound both the native table.sort runs and the subsequent merge steps.
local function order(list,less,step)
	local size=#list
	if size<=384 then table.sort(list,less);return list end
	local width,tmp=384,{}
	for i=1,size,width do
		local run={}
		for j=i,math.min(i+width-1,size) do run[#run+1]=list[j] end
		table.sort(run,less)
		for j=1,#run do list[i+j-1]=run[j] end
		step()
	end
	while width<size do
		for i=1,size,2*width do
			local a,b=i,i+width
			local last=math.min(size,i+2*width-1)
			for k=i,last do
				if b>last or a<i+width and less(list[a],list[b]) then tmp[k]=list[a];a=a+1
				else tmp[k]=list[b];b=b+1 end
				step()
			end
		end
		list,tmp=tmp,list
		width=width*2
	end
	return list
end

local PAGE=10
local frame,state,tipOwner
local draw,query,reload,openOptions,closeOptions,pageBy,showTip,mark,build
local function active(s) return s and s==state and frame:IsShown() and not InCombatLockdown() end
local function later(fn)
	if RunNextFrame then RunNextFrame(fn) else C_Timer.After(0,fn) end
end
local function current() return ConsolePortCursor and ConsolePortCursor:GetCurrentNode() end
local function focus(b)
	if not active(state) or not b or not b:IsVisible() or not ConsolePortCursor then return end
	ConsolePortCursor:SetCurrentNode(b,true)
	receipt('ahBrowseFocus',current()==b and 'observed' or 'unverified',true,current()==b,'panel focus')
end
local function money(v) return v and env:FormatMarketMoney(v) or '—' end
local function age(at)
	if not at then return 'Time unavailable' end
	local n=math.max(0,GetServerTime()-at)
	local elapsed=n>=86400 and math.floor(n/86400)..'d' or n>=3600 and math.floor(n/3600)..'h' or n>=60 and math.floor(n/60)..'m' or '<1m'
	return date('%Y-%m-%d %H:%M',at)..'  ('..elapsed..' ago)'..(n>=86400 and '  •  Older than 24h' or '')
end
function H.trend(value)
	return value and (math.abs(value)<.5 and 'Flat' or value>0 and 'Rising' or 'Falling') or 'Unknown'
end
-- Read only one item from the browser's own snapshot and retained series.
-- A full item link can be narrower than the pooled listing row.
function Archive.Inspect(id,link,bound)
	if not natural(id) or bound or not C_Item or not C_Item.GetItemInfo then return end
	local name,_,_,_,_,_,_,_,equip,_,_,class,_,bind=safe(C_Item.GetItemInfo,link or id)
	if not name or bind~=0 and bind~=2 and bind~=3 or class==12 or id==82800 then return end
	if not CPAPI.ExcludeMarketPrice or safe(CPAPI.ExcludeMarketPrice,id,link,bound)~=false then return end
	local identity=env.AuctionIdentity(id,link)
	if not identity then return end
	local s=snapshot()
	local r=Archive.Get(id)
	if not r or s.invalid then return end
	local realm,region=H.scope()
	if not realm or s.archiveMarket and s.archiveMarket~=realm then return end
	local regional=client=='retail' and natural(field(s.regional,id))~=nil
	local series=H.choices(id,s.now)
	local entry
	for _,v in ipairs(series) do
		if v.key==identity and (not r.unit or v.scope==(regional and region or realm)) then entry=v;break end
	end
	r.identity=identity
	r.scope=entry and entry.scope or (regional and region or realm)
	r.snapshot=s.at
	r.coverage=s.missing and 'No snapshot' or s.partial and 'Partial browse' or s.units and 'Completed scan' or 'Coverage unknown'
	r.stats=H.stats(entry,s.now,7)
	local point=r.stats.latest
	local exact=r.unit and point and point.t==s.at and point.q>0
	local narrow=identity~=id or equip and equip~='' or #series>1
	local fenced=client=='forever' and s.archiveMarket~=realm and not exact
	local absent=not r.unit and not r.observed and not fenced
	if exact then
		if point.q~=r.quantity then
			r.buyout=point.listings==1 and point.cost or nil
		end
		r.unit,r.quantity,r.time=point.low,point.q,point.t
	elseif not absent and (narrow or fenced) or #series==1 and series[1].key~=identity then
		r.unit,r.buyout,r.quantity,r.observed=nil,nil,nil,nil
		r.uncertain=true
	end
	if not r.unit and not r.observed then
		r.reason=s.partial and 'Not confirmed by partial browse' or s.missing and 'No saved scan'
			or not field(s.primary,id) and not regional and s.units and not fenced and 'No priced listing recorded in this scan'
			or r.uncertain and 'No verified variant or market match'
			or s.units and 'No priced listing recorded in this scan' or 'No comparable observation'
	end
	r.stale=r.time and s.now-r.time>=H.day
	r.asOf=r.time and age(r.time)
	r.period=7
	r.difference=H.percent(r.stats.diff,true)
	r.change=H.percent(r.stats.change,false)
	r.trend=H.trend(r.stats.change)
	return r
end


local comparison
local function compareTip()
	local b=tipOwner
	local r=b and b.row
	if not r or not GameTooltip:IsOwned(b) or not GameTooltip:IsShown() then return end
	local want=r.slot and r.name and IsShiftKeyDown and IsShiftKeyDown() and true or false
	if comparison==want then return end
	comparison=want
	local fn=want and GameTooltip_ShowCompareItem or not want and GameTooltip_HideShoppingTooltips
	local ok=fn and pcall(fn,GameTooltip)
	local t=ShoppingTooltip1
	local visible=t and t.IsShown and t:IsShown()
	receipt('ahCompare',not ok and 'unverified' or visible==want and 'observed' or 'unverified',want,visible,'browser owner / shopping visibility')
end
local function hideTip()
	comparison=nil
	if tipOwner and GameTooltip:IsOwned(tipOwner) then
		GameTooltip:Hide()
		if GameTooltip_HideShoppingTooltips then GameTooltip_HideShoppingTooltips(GameTooltip) end
	end
	tipOwner=nil
end
local function acquire(s,r)
	if r.species or r.name or s.requested[r.key] then return end
	if safe(item.IsItemDataCachedByID,r.key) and metadata(r) then return end
	s.requested[r.key]=true
	if item.RequestLoadItemDataByID then pcall(item.RequestLoadItemDataByID,r.key)
	else metadata(r) end
end
local function nameOf(r)
	return r.name or (r.species and 'Pet #'..r.species or 'Item #'..r.key)
end
-- Only use public artwork. Never load the auction UI or inherit its event handlers.
local function hasAtlas(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end
local function art(parent,layer,name,x,y,w,h)
	if not hasAtlas(name) then return end
	local t=parent:CreateTexture(nil,layer)
	t:SetAtlas(name,false)
	if x then t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h) else t:SetAllPoints() end
	return t
end
local function paintFavorite(b,on)
	if b.favorite then
		local atlas=on and 'auctionhouse-icon-favorite' or 'auctionhouse-icon-favorite-off'
		b.favorite:SetAtlas(atlas,false)
		if b.favorite.GetAtlas and b.favorite:GetAtlas()~=atlas then
			receipt('ahBrowseItem','mismatch',atlas,b.favorite:GetAtlas(),'favorite artwork')
		end
	end
end
showTip=function(b)
	hideTip()
	local r=b.row
	if not active(state) or state.overlay or not r then return end
	state.selected=r.key
	for _,row in ipairs(frame.rows) do
		if row.selected then row.selected:SetShown(row==b) end
	end
	local tip=GameTooltip
	if tip:IsForbidden() then return end
	tipOwner=b
	tip:SetOwner(b,'ANCHOR_LEFT')
	if GameTooltip_SuppressAutomaticCompareItem then GameTooltip_SuppressAutomaticCompareItem(tip) end
	if r.species then
		local _,_,_,hp,power,speed=r.key:match('^battlepet:(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)$')
		tip:SetText(nameOf(r))
		tip:AddLine(('Level %d    Health %s    Power %s    Speed %s'):format(r.petLevel,hp,power,speed))
	else
		acquire(state,r)
		local link=state.inspection and state.inspection.link
		local ok
		if link and tip.SetHyperlink then ok=pcall(tip.SetHyperlink,tip,link) else ok=pcall(tip.SetItemByID,tip,r.key) end
		if not ok or not r.name then tip:SetText(nameOf(r)) end
	end
	if r.unit then
		tip:AddLine('Snapshot  •  Lowest unit '..money(r.unit),1,.82,.22)
		if r.buy then tip:AddLine('Lowest lot '..money(r.buy)..'    Total units '..(r.qty or '—')) end
	elseif r.price then tip:AddLine('Browse minimum '..money(r.price)..'    '..age(r.at))
	else tip:AddLine('No price in this snapshot',.8,.8,.8) end
	if r.req then tip:AddLine(UnitLevel('player')>=r.req and 'Level requirement met' or 'Below required level') end
	tip:AddLine('7 days vs prior floors  '..H.percent(r.diff,true)..'   •   Special: Price History',.9,.8,.55)
	tip:AddLine('Historical prices only. Current availability unknown.',.75,.75,.75)
	tip:Show()
	compareTip()
	receipt('ahBrowseItem',tip:IsOwned(b) and tip:IsShown() and 'observed' or 'unverified',true,not not r.name,'tooltip ownership / metadata')
end
local function updateRow(b,r)
	b.row=r
	b:SetShown(r~=nil)
	if not r then return end
	if not r.name then acquire(state,r) end
	b.icon:SetTexture(r.icon or 134400)
	if b.selected then b.selected:SetShown(state.selected==r.key) end
	if b.favorite then paintFavorite(b,state.data.favorites[r.key])
	else b.star:SetText(state.data.favorites[r.key] and '★' or '') end
	b.title:SetText(nameOf(r))
	local c=r.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality]
	b.title:SetTextColor(c and c.r or 1,c and c.g or 1,c and c.b or 1)
	local sub=r.species and 'Pet level '..r.petLevel or (r.sub or r.category)..'   •   '..(usable(r) or 'Use unknown')
	if not r.unit and not r.price then sub='Absent from saved prices' end
	b.note:SetText(sub)
	b.level:SetText(r.il and 'iLvl '..r.il or '')
	b.required:SetText(r.req and 'Req. '..r.req or '')
	b.buy:SetText(money(r.buy))
	b.buy:SetShown(r.buy~=nil)
	b.unit:SetSize(158,r.buy and 18 or 37)
	H.metrics(r,state)
	b.comparison:SetText('7d '..H.percent(r.diff,true))
	if r.qty then b.count:SetTextColor(1,.82,.18) else b.count:SetTextColor(.55,.53,.49) end
	b.unit:SetText(money(r.unit or r.price))
	b.count:SetText(r.qty or '—')
end
local function status(s)
	local d=s.data
	local limited=s.damaged or d.expected and s.total<d.expected
	local mode=s.inspection and 'Linked item • Reset for all' or d.invalid and 'Invalid snapshot' or d.missing and 'No snapshot' or d.partial and 'Partial browse'
		or limited and 'Partial data' or d.units and 'Completed scan' or 'Saved scan • coverage unknown'
	frame.status:SetText(client=='retail' and 'Retail  •  '..d.scope..'     '..mode..'     '..age(d.at)
		or 'Forever  •  '..d.scope..'     '..mode..'     '..age(d.at))
	frame.summary:SetText(('%d matches • %d saved • %d/%d'):format(#s.list,s.total,s.page,math.max(1,math.ceil(#s.list/PAGE))))
	frame.hint:SetText(s.working and 'Updating snapshot view…' or s.pending and 'Item details pending • select Refresh to retry missing data'
		or d.partial and 'Browse prices vary by scan. Lot size and unit basis unknown.'
		or not d.units and 'Older snapshot  •  Lot price and quantity were not saved.' or 'Lowest lot and unit prices may come from different auctions.')
end
-- The catalogue is local. Derive only branches supported by the snapshot.
local nav={limit=20}
local priority={}
for i,name in ipairs({'Weapons','Armor','Containers','Consumables','Glyphs','Trade Goods','Reagents','Recipes','Gems','Enchantments','Enhancements','Professions','Battle Pets','Companions','Mounts','Quest Items','Miscellaneous'}) do priority[name]=i end
local function syncBar(bar,count,visible,offset)
	if not bar then return end
	bar.sync=true
	if bar.SetPanExtentPercentage then bar:SetPanExtentPercentage(1/math.max(1,count-visible)) end
	bar:SetVisibleExtentPercentage(math.min(1,visible/math.max(1,count)))
	bar:SetScrollPercentage(offset/math.max(1,count-visible),true)
	bar.sync=nil
end
function nav.rebuild(s)
	local f=s.filter
	local tree={}
	local function add(name,parent,sub,slot)
		tree[#tree+1]={label=name,parent=parent,sub=sub,slot=slot}
	end
	for _,name in ipairs(s.categories) do
		add(name,name)
		local group=s.branches and s.branches[name]
		if group and s.expanded==name then
			local skip=#group==1 and not group.hasDirect
			for _,sub in ipairs(group) do
				local slots=group.bySub[sub]
				if not skip then add(sub,name,sub) end
				if (skip or f.sub==sub) and f.category==name and (#slots>1 or group.direct[sub]) then
					for _,slot in ipairs(slots) do add(_G[slot] or slot,name,sub,slot) end
				end
			end
		end
	end
	s.tree=tree
	s.offset=math.max(0,math.min(s.offset or 0,#tree-nav.limit))
end
function nav.paint(s)
	if not s.tree then nav.rebuild(s) end
	local f=s.filter
	local g=s.branches and s.branches[f.category]
	local sub=f.sub or g and #g==1 and not g.hasDirect and g[1]
	local slots=sub and g and g.bySub[sub]
	local slot=f.slot or slots and #slots==1 and not g.direct[sub] and slots[1]
	local crumb=f.category or 'All Items'
	if sub then crumb=crumb..' / '..sub end
	if slot then crumb=crumb..' / '..(_G[slot] or slot) end
	frame.nhead:SetText(crumb)
	-- Select the deepest matching branch, falling back to its visible parent.
	local selected
	for _,entry in ipairs(s.tree) do
		if entry.parent==(f.category or 'All Items') and (not entry.sub or entry.sub==f.sub) and (not entry.slot or entry.slot==f.slot) then
			selected=entry
		end
	end
	for i,b in ipairs(frame.categories) do
		local e=s.tree[i+s.offset]
		b.branch=e
		b:SetShown(e~=nil)
		if e then
			b.value=e.label
			local chosen=e==selected
			if b.normal then
				local prefix=e.sub and 'auctionhouse-nav-button-secondary' or 'auctionhouse-nav-button'
				b.normal:SetAtlas(prefix,false)
				b.hover:SetAtlas(prefix..'-highlight',false)
				b.selected:SetAtlas(prefix..'-select',false)
				b.selected:SetShown(chosen)
				if b.lines then b.lines:SetShown(e.slot~=nil) end
			elseif chosen then b:LockHighlight() else b:UnlockHighlight() end
			b:SetText((e.slot and '       ' or e.sub and '   ' or '')..e.label)
			if b.caption then
				if chosen then b.caption:SetTextColor(1,.94,.66)
				elseif e.sub then b.caption:SetTextColor(.90,.87,.79)
				else b.caption:SetTextColor(1,.82,.22) end
			end
		end
	end
	syncBar(frame.catBar,#s.tree,nav.limit,s.offset)
end
function nav.scroll(s,offset)
	if not active(s) or s.overlay or not s.tree then return end
	local at=math.max(0,math.min(#s.tree-nav.limit,offset))
	if at==s.offset then return end
	s.offset=at
	nav.paint(s)
end
function nav.select(b)
	local s=state
	if not active(s) or s.overlay or not b.branch then return end
	local e,f=b.branch,s.filter
	local same=e.parent==f.category
	local wasChild=f.sub
	if s.treeSlot then f.slot=nil;s.treeSlot=nil end
	f.category=e.parent~='All Items' and e.parent or nil
	f.sub=e.sub;s.treeSub=e.sub
	if e.slot then f.slot=e.slot;s.treeSlot=true end
	s.expanded=(e.sub or not same or wasChild or s.expanded~=e.parent) and e.parent or nil
	s.tree=nil
	nav.rebuild(s)
	for i,v in ipairs(s.tree) do
		if v.parent==e.parent and v.sub==e.sub and v.slot==e.slot then
			s.offset=math.max(0,math.min(s.offset,i-1))
			if i==s.offset+nav.limit and i<#s.tree and s.tree[i+1].parent==e.parent then s.offset=s.offset+1 end
			nav.paint(s)
			if current()==b then focus(frame.categories[i-s.offset]) end
			break
		end
	end
	if b.selected and b.selected.GetHeight and b.selected:GetHeight()>b:GetHeight()+.5 then
		receipt('ahBrowse','mismatch',b:GetHeight(),b.selected:GetHeight(),'category highlight exceeds row')
	end
	local crumb=frame.nhead:GetText()
	local visible=crumb and crumb:sub(1,#e.parent)==e.parent and (not e.sub or crumb:find(e.sub,1,true))
	receipt('ahCategory',visible and 'observed' or 'mismatch',true,not not visible,'breadcrumb readback')
	receipt('ahBrowse','attempt',nil,nil,e.slot and 'equipment slot' or e.sub and 'subcategory' or 'category')
	query(s,true)
end
local filters={'sub','quality','slot','level','il','min','max','use','fav'}
local function paintControls(s)
	local f=s.filter
	nav.paint(s)
	syncBar(frame.resultBar,math.ceil(#s.list/PAGE),1,s.page-1)
	local n=0
	for _,key in ipairs(filters) do if f[key] then n=n+1 end end
	frame.filters:SetText(n>0 and 'Filters ('..n..')' or 'Filters')
	frame.sort:SetText((s.data.partial and s.sort==1 and 'Browse min.' or sorts[s.sort][2]))
	frame.reverse:SetText(s.desc and 'Desc' or 'Asc')
	local label=s.data.partial and 'Browse min.' or 'Unit price'
	frame.uhead:SetText(s.data.lots and label..' / Lot' or label)
	if frame.uhead.arrow then
		local h=(s.sort<=2 or s.sort>7 and s.sort~=13) and frame.uhead or (s.sort==6 or s.sort==13) and frame.qhead or frame.nhead
		for _,b in ipairs(frame.headers) do b.arrow:SetShown(h==b) end
		frame.arrow=h.arrow
		frame.arrow:SetTexCoord(0,1,s.desc and 0 or 1,s.desc and 1 or 0)
	end
end
draw=function(s)
	if not active(s) then return end
	local who=current()
	local here=who and who.ahRow
	local hovered=tipOwner
	hideTip()
	local start=(s.page-1)*PAGE
	for i,b in ipairs(frame.rows) do updateRow(b,s.list[start+i]) end
	paintControls(s)
	status(s)
	frame.empty:SetText(#s.list>0 and '' or s.working and 'Reading saved prices…' or s.data.invalid and 'This snapshot cannot be read. Visit the Auction House for a new scan.'
		or (s.data.missing or s.total==0) and 'No saved prices. Visit the Auction House and let the existing scan complete.'
		or 'No matches. Change category or reset filters.')
	if s.history then H.render(s);return end
	if not s.overlay and not frame.search:HasFocus() then
		local target=s.restore and frame.rows[s.restore]
		s.restore=nil
		if target and target.row then focus(target)
		elseif target and frame.rows[1].row then focus(frame.rows[1])
		elseif here and not who.row then focus(frame.rows[1].row and frame.rows[1] or frame.search)
		elseif who and who.ahCategory and not who:IsShown() then focus(frame.categories[1]) end
		local b=current()
		if b and b.ahRow and b.row and tipOwner~=b then showTip(b)
		elseif not tipOwner and hovered and hovered.ahRow and hovered.row and hovered:IsMouseOver() then showTip(hovered) end
	end
end
local function run(s,fn)
	local job=coroutine.create(fn)
	s.job=job;s.working=true
	frame.hint:SetText('Updating snapshot view…')
	local function pump()
		if not active(s) or s.job~=job then return end
		local ok,why=coroutine.resume(job)
		if not ok then
			s.job=nil;s.working=nil;s.building=nil
			frame.empty:SetText('Unable to read this snapshot.')
			frame.hint:SetText('Snapshot unavailable. Choose Refresh to retry.')
			receipt('ahBrowse','failed',true,false,tostring(why):sub(1,100))
		elseif coroutine.status(job)~='dead' then later(pump)
		elseif s.job==job then s.job=nil;s.working=nil;status(s) end
	end
	later(pump)
end
local function budget(ranking)
	local n,start=0,debugprofilestop and debugprofilestop()
	return function(force)
		n=n+1
		if force or n>=(start and 8192 or 768) or start and n%(ranking and 4 or 32)==0 and debugprofilestop()-start>=1.35 then
			coroutine.yield()
			n,start=0,debugprofilestop and debugprofilestop()
		end
	end
end
local function index(s,step)
	local d=s.data
	local function add(k,expected)
		local id=keyOf(k)
		if id and not s.by[id] then
			local r=makeRow(d,id)
			if r.unit or r.price or d.favorites[id]==true then
				if r.unit or r.price then s.total=s.total+1 end
				if d.partial and r.at and (not d.at or r.at>d.at) then d.at=r.at end
				s.by[id]=r;s.all[#s.all+1]=r
				if r.species then s.pets=s.pets or {};s.pets[id]=r end
				if not r.species and safe(item.IsItemDataCachedByID,id) then metadata(r) end
			elseif expected then s.damaged=true end
		elseif not id and expected then s.damaged=true end
		step()
	end
	if s.inspection then
		local t=s.inspection
		local a=Archive.Inspect(t.id,t.link,t.bound)
		if a and (a.unit or a.observed or t.graph and a.stats.latest) then
			local r=makeRow(d,t.id)
			r.unit,r.buy,r.qty,r.price,r.at=a.unit,a.buyout,a.quantity,a.observed,a.time
			r.inspected=a
			s.by[t.id]=r;s.all[1]=r;s.total=1
			if safe(item.IsItemDataCachedByID,t.id) then metadata(r) end
		end
		return
	end
	for k in pairs(d.primary or d.partial or {}) do add(k,true) end
	for k in pairs(d.regional or {}) do add(k,true) end
	for k,v in pairs(d.legacy or {}) do
		if dictionary(v) and v.time==d.at then add(k,true) else step() end
	end
	if client=='retail' then
		for k in pairs(d.variants or {}) do
			if type(k)=='string' and k:sub(1,10)=='battlepet:' then add(k,true) else step() end
		end
	end
	for k,v in pairs(d.favorites) do if v==true then add(k) end end
end
local function options(s,step)
	local groups={sub={},quality={},slot={},category={}}
	local branches={}
	-- Uncached qualities remain selectable without requesting the entire library.
	for i=0,8 do if _G['ITEM_QUALITY'..i..'_DESC'] then groups.quality[i]=true end end
	for _,r in ipairs(s.all) do
		for key,set in pairs(groups) do if r[key] and r[key]~='' then set[r[key]]=true end end
		if r.category then
			local g=branches[r.category]
			if not g then g={bySub={},direct={}};branches[r.category]=g end
			if not r.sub or r.sub=='' or r.sub=='All' or r.sub==ALL or r.sub==ALL_ITEMS then
				g.hasDirect=true
			else
				local slots=g.bySub[r.sub]
				if not slots then slots={};g.bySub[r.sub]=slots;g[#g+1]=r.sub end
				if not r.slot or r.slot=='All' or r.slot==ALL or r.slot==ALL_ITEMS then g.direct[r.sub]=true
				elseif not slots[r.slot] then slots[r.slot]=true;slots[#slots+1]=r.slot end
			end
		end
		step()
	end
	for k,t in pairs(groups) do
		local a={}
		for x in pairs(t) do a[#a+1]=x end
		table.sort(a)
		s[k..'Options']=a
	end
	for _,g in pairs(branches) do
		table.sort(g)
		for _,slots in pairs(g.bySub) do table.sort(slots) end
	end
	s.branches=branches;s.tree=nil
	local f=s.filter
	local g=branches[f.category]
	if g and f.sub and s.treeSub then
		local slots=g.bySub[f.sub]
		if s.treeSlot and slots and #slots==1 and not g.direct[f.sub] and slots[1]==f.slot then
			f.slot=nil;s.treeSlot=nil
		end
		if not s.treeSlot and #g==1 and not g.hasDirect and g[1]==f.sub then f.sub=nil;s.treeSub=nil end
	end
	s.categories=s.categoryOptions
	table.sort(s.categories,function(a,b)
		local x,y=priority[a] or 100,priority[b] or 100
		if x==y then return a<b end
		return x<y
	end)
	table.insert(s.categories,1,'Favorites');table.insert(s.categories,1,'All Items')
end
local function project(s)
	local step=budget(s.sort>7)
	local ordered=s.ordered and s.orderKey==s.sort and s.orderDesc==s.desc and s.ordered
	local f=s.filter
	local field=sorts[s.sort][1]
	if s.sort>7 then
		local now=GetServerTime()
		if now~=s.data.now then ordered=nil end
		s.data.now=now
	end
	local out,missing,requests={},0,0
	local needs=f.use or f.name or f.il or f.level or f.quality or field=='fold' or field=='il' or field=='req' or field=='quality'
	s.dirty=nil
	for _,r in ipairs(ordered or s.all) do
		if not r.name and needs and (not f.category or f.category==r.category or f.category=='Favorites' and s.data.favorites[r.key]) then
			if not r.species and not s.requested[r.key] then
				acquire(s,r);requests=requests+1
				if requests%12==0 then step(true) end
			end
			if not r.name then missing=missing+1 end
		end
		if accepts(r,f,s.data.favorites[r.key]) then
			if s.sort>7 and not ordered then H.metrics(r,s) end
			out[#out+1]=r
		end
		step()
	end
	s.pending=missing>0
	if not s.indexed or s.optionsDirty then options(s,step);s.optionsDirty=nil;s.indexed=true end
	local result=ordered and out or order(out,before(field,s.desc),step)
	if #result==#s.all and not s.dirty then s.orderKey,s.orderDesc,s.ordered=s.sort,s.desc,result end
	local pos
	if s.selected then
		for i,r in ipairs(result) do if r.key==s.selected then pos=i;break end;step() end
	end
	if s.dirty then return query(s) end
	s.list=result
	if pos then
		s.page=math.ceil(pos/PAGE)
		local b=current()
		if s.restore or b and b.ahRow then s.restore=(pos-1)%PAGE+1 end
	else s.page=math.min(s.page,math.max(1,math.ceil(#result/PAGE))) end
	s.working=nil
	draw(s)
	local expected=result[(s.page-1)*PAGE+1]
	local shown=frame.rows[1]:IsShown() and frame.rows[1].row or nil
	local phase=s.data.invalid and 'unavailable' or expected~=shown and 'mismatch' or 'observed'
	receipt('ahBrowse',phase,#result,s.total,s.data.invalid and 'invalid snapshot' or s.data.partial and 'partial observations' or 'historical rows / visible page readback')
	if s.waitForFilters then s.waitForFilters=nil;if current()==frame.filters then openOptions() end end
end
query=function(s,reset)
	if not active(s) then return end
	if reset then s.selected=nil;s.page=1 end
	if s.building then return end
	run(s,function() project(s) end)
end

local function cancelEditor()
	frame.search:ClearFocus()
	for _,e in ipairs(frame.editors) do e:ClearFocus() end
end
local function expose(v)
	frame.main:Show()
	frame.refine:SetShown(not v)
end
local function stop(s)
	if s.timer then s.timer:Cancel();s.timer=nil end
	if s.refreshItems then s.refreshItems:Cancel();s.refreshItems=nil end
	s.job=nil
end
reload=function(old)
	if not active(old) then return end
	stop(old)
	hideTip()
	local s={source=old.source,inspection=old.inspection,selected=old.selected,page=old.page or 1,filter=old.filter or {},
		sort=old.sort or 1,desc=old.desc,by={},all={},list={},total=0,requested={},building=true,
		expanded=old.expanded,treeSub=old.treeSub,treeSlot=old.treeSlot,offset=old.offset,history=old.history,overlay=old.overlay,draft=old.draft,data=snapshot(),categories={'All Items','Favorites'}}
	state=s
	local b=current()
	for _,row in ipairs(frame.rows) do row.row=nil;row:Hide() end
	if b and b.ahRow then s.restore=b.ahRow;focus(frame.categories[1]) end
	frame.empty:SetText('Reading saved prices…')
	paintControls(s);status(s)
	receipt('ahBrowse','attempt',nil,nil,s.data.scope)
	run(s,function()
		index(s,budget())
		s.building=nil
		project(s)
		if s.inspection and active(s) then
			local b=frame.rows[1]
			if not s.by[s.inspection.id] then
				receipt('itemMarket','unavailable',s.inspection.id,nil,'quote changed');frame:Hide()
			elseif not s.overlay and b.row and b.row.key==s.inspection.id then
				focus(b)
				if s.inspection.graph then H.open(b) end
				receipt('itemMarket',b.row.key==s.inspection.id and (not s.inspection.graph or s.history and frame.history:IsVisible()) and 'observed' or 'unverified',s.inspection.id,b.row.key,'linked item readback')
			end
		end
	end)
end
function env.AuctionArchiveChanged(kind)
	if env.Adventure and env.Adventure.QuoteChanged then pcall(env.Adventure.QuoteChanged) end
	local s=state
	if not active(s) or s.refresh or kind=='browse' and s.data.primary then return end
	s.refresh=true
	later(function() if active(s) then reload(s) end end)
end
pageBy=function(delta,edge)
	local s=state
	if not active(s) or s.overlay then return end
	local n=math.min(math.max(1,math.ceil(#s.list/PAGE)),math.max(1,s.page+delta))
	if s.page==n then return end
	s.page=n;s.selected=nil;s.restore=edge
	draw(s)
end
mark=function(b)
	local s=state
	local r=b.row
	if not r or not active(s) then return end
	if not favorite(s.data,r.key) then frame.hint:SetText('Cannot save favorites for this market.');return end
	if s.filter.fav or s.filter.category=='Favorites' or not r.unit and not r.price then
		if not r.unit and not r.price then reload(s) else query(s) end
	else
		if b.favorite then paintFavorite(b,s.data.favorites[r.key])
		else b.star:SetText(s.data.favorites[r.key] and '★' or '') end
		frame.hint:SetText(s.data.favorites[r.key] and 'Added to Favorites' or 'Removed from Favorites')
	end
end
local function back()
	if not state then return end
	if state.history then H.close()
	elseif state.overlay then closeOptions(false)
	elseif state.expanded and state.filter.category then
		local s,f=state,state.filter
		local g=s.branches and s.branches[f.category]
		local parent=f.category
		if s.treeSlot then
			f.slot=nil;s.treeSlot=nil
			if g and #g==1 and not g.hasDirect then f.sub=nil end
		elseif f.sub then f.sub=nil
		else s.expanded=nil;f.category=nil end
		s.tree=nil;nav.rebuild(s)
		for i,e in ipairs(s.tree) do
			if e.parent==parent and e.sub==f.sub and not e.slot then
				s.offset=math.max(0,math.min(i-1,math.max(s.offset,i-nav.limit)))
				nav.paint(s);focus(frame.categories[i-s.offset]);break
			end
		end
		query(s,true)
	else frame:Hide() end
end
local function delayed(s)
	if s.timer then s.timer:Cancel() end
	s.timer=C_Timer.NewTimer(.18,function()
		if active(s) then s.timer=nil;query(s,true) end
	end)
end
local function event(_,e,id,success)
	if e=='PLAYER_REGEN_DISABLED' then frame:Hide();return end
	local s=state
	if not active(s) then return end
	if e=='MODIFIER_STATE_CHANGED' then
		if id=='LSHIFT' or id=='RSHIFT' or id=='SHIFT' then compareTip() end
		return
	end
	if e=='DISPLAY_SIZE_CHANGED' or e=='UI_SCALE_CHANGED' then frame.fit();return end
	if e=='PLAYER_LEVEL_UP' or e=='PLAYER_EQUIPMENT_CHANGED' then
		if s.filter.use then query(s) elseif not s.building then draw(s) end
		return
	end
	if e=='PET_JOURNAL_LIST_UPDATE' then
		for _,r in pairs(s.pets or {}) do if not r.name and metadata(r) then s.dirty=true end end
		if s.dirty then s.ordered=nil;if not s.working then query(s) end end
		return
	end
	id=CPAPI.Scrub(id)
	local r=id and s.by[id]
	if not r or r.name then return end
	if not success or not metadata(r) then
		if s.requested[id] then
			s.pending=true
			if not s.working then status(s) end
			if not s.missingReported then
				s.missingReported=true
				receipt('ahBrowseItem','unverified',true,false,'metadata unavailable')
			end
		end
		return
	end
	s.optionsDirty=true
	if s.orderKey and s.orderKey>=3 then s.ordered=nil end
	if r.quality and s.qualityOptions then
		local seen=false
		for _,q in ipairs(s.qualityOptions) do if q==r.quality then seen=true end end
		if not seen then table.insert(s.qualityOptions,r.quality);table.sort(s.qualityOptions) end
	end
	if s.building then return end
	if s.history and s.history.row.key==id then H.render(s) end
	local field=sorts[s.sort][1]
	local f=s.filter
	if f.name or f.il or f.level or f.quality or f.category or f.sub or f.slot or f.use or field=='fold' or field=='il' or field=='req' or field=='quality' then
		if s.working then s.dirty=true
		elseif not s.refreshItems then
			s.refreshItems=C_Timer.NewTimer(.2,function()
				if active(s) then s.refreshItems=nil;query(s) end
			end)
		end
	else
		for _,b in ipairs(frame.rows) do
			if b.row==r then updateRow(b,r);if tipOwner==b then showTip(b) end;break end
		end
	end
end
local function text(parent,font,x,y,w,h,align)
	local t=parent:CreateFontString(nil,'OVERLAY',font)
	t:SetPoint('TOPLEFT',x,-y);t:SetSize(w,h or 18);t:SetJustifyH(align or 'LEFT')
	t:SetWordWrap(false)
	return t
end
local function button(parent,title,x,y,w,h,fn)
	local b
	if title=='Category' and hasAtlas('auctionhouse-nav-button') and hasAtlas('auctionhouse-nav-button-secondary') and hasAtlas('auctionhouse-nav-button-highlight') and hasAtlas('auctionhouse-nav-button-select') and hasAtlas('auctionhouse-nav-button-secondary-highlight') and hasAtlas('auctionhouse-nav-button-secondary-select') then
		b=CreateFrame('Button',nil,parent)
		b.normal=art(b,'BACKGROUND','auctionhouse-nav-button',-2,0,136,h)
		b.lines=art(b,'ARTWORK','auctionhouse-nav-button-tertiary-filterline',13,0,12,17)
		b.hover=art(b,'HIGHLIGHT','auctionhouse-nav-button-highlight',-2,0,136,h)
		b.selected=art(b,'BORDER','auctionhouse-nav-button-select',-2,0,136,h)
		if b.selected then b.selected:SetBlendMode('ADD') end
		b.caption=text(b,'GameFontNormalSmall',4,0,w-8,h)
		b:SetFontString(b.caption)
	elseif title=='Filters' and hasAtlas('common-dropdown-b-button') then
		b=CreateFrame('Button',nil,parent)
		art(b,'BACKGROUND','common-dropdown-b-button',-4,-4,w+8,h+8)
		b:SetFontString(text(b,'GameFontHighlightSmall',7,0,w-27,h))
		b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
	else
		b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
	end
	b:SetPoint('TOPLEFT',x,-y);b:SetSize(w,h);b:SetText(title);b.cpAdventureAction=title
	b:SetScript('OnClick',fn);b.OnCancelClick=back
	return b
end
local function edit(parent,title,x,y,w)
	local e=CreateFrame('EditBox',nil,parent,title=='Search' and 'SearchBoxTemplate' or 'InputBoxTemplate')
	e:SetSize(w,23);e:SetPoint('TOPLEFT',x,-y);e:SetAutoFocus(false);e:SetMaxLetters(58)
	e.cpAdventureAction=title
	local function done(self) self:ClearFocus();focus(self) end
	e:SetScript('OnEnterPressed',done);e:SetScript('OnEscapePressed',done)
	e.OnCancelClick=function() if e:HasFocus() then done(e) else back() end end
	return e
end
local function move(node,dir)
	local s=state
	if not active(s) or not node or not node.ahLine or node.ahOverlay~=s.overlay then return end
	if node.HasFocus and node:HasFocus() then return end
	local lane,index=node.ahLine,node.ahIndex
	local step=dir=='DOWN' and 1 or dir=='UP' and -1
	if node.ahCategory and step and s.tree then
		if step>0 and index==nav.limit and index+s.offset<#s.tree or step<0 and index==1 and s.offset>0 then
			nav.scroll(s,s.offset+step);return true
		end
	end
	if node.ahRow and step then
		if step>0 and index==PAGE and s.page*PAGE<#s.list then pageBy(1,1);return true end
		if step<0 and index==1 and s.page>1 then pageBy(-1,PAGE);return true end
	end
	local b
	if step then
		local nextNode=lane[index+step]
		if nextNode and nextNode:IsShown() then b=nextNode
		else b=step>0 and lane.bottom or lane.top end
	else
		local dest=dir=='LEFT' and lane.left or dir=='RIGHT' and lane.right
		if dest then
			for i=math.min(index,#dest),1,-1 do if dest[i]:IsShown() then b=dest[i];break end end
		end
	end
	if b and b:IsVisible() then focus(b) end
	return true
end
local function wire(lane,overlay)
	for i,b in ipairs(lane) do b.ahLine,b.ahIndex,b.ahOverlay=lane,i,overlay end
end
local dimensions={{'sub','Subcategory'},{'quality','Rarity'},{'slot','Equipment slot'},{'use','Usable only'},{'fav','Favorites only'}}
local ranges={{'level','Required level at most'},{'il','Item level at least'},{'min','Min. price (gold)'},{'max','Max. price (gold)'}}
local function caption(k,v)
	if v==nil then return 'Any' end
	if k=='quality' then return _G['ITEM_QUALITY'..v..'_DESC'] or tostring(v) end
	if k=='slot' then return _G[v] or v end
	return type(v)=='boolean' and 'Yes' or v
end
local function describeOptions(s)
	for i,p in ipairs(dimensions) do
		local v=s.draft[p[1]]
		if i>=4 then
			frame.choices[i]:SetText((v and '|TInterface\\Buttons\\UI-CheckBox-Check:16|t ' or '|TInterface\\Buttons\\UI-CheckBox-Up:16|t ')..p[2])
		else
			local label='|cffffd177'..p[2]..'|r'
			frame.choices[i]:SetText(label..'    '..caption(p[1],v)..'  |cffb49d75›|r')
		end
	end
	for i,b in ipairs(frame.rarity) do
		local id=i-1
		local label=_G['ITEM_QUALITY'..id..'_DESC'] or ({'Poor','Common','Uncommon','Rare','Epic','Legendary','Artifact','Heirloom','Token'})[i]
		local c=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[id]
		b:SetText((s.draft.quality==id and '|TInterface\\Buttons\\UI-CheckBox-Check:15|t ' or '|TInterface\\Buttons\\UI-CheckBox-Up:15|t ')..(c and c.hex or '')..label..'|r')
	end
end
openOptions=function()
	local s=state
	if not active(s) then return end
	if not s.subOptions then frame.hint:SetText('Preparing filter choices…');s.waitForFilters=true;return end
	s.overlay=true;s.draft={}
	for k,v in pairs(s.filter) do s.draft[k]=v end
	frame.warning:SetText('Gold per unit • up to 4 decimals')
	for i,p in ipairs(ranges) do
		local val=s.draft[p[1]]
		frame.editors[i]:SetText(val and (i>2 and ('%.4f'):format(val/10000) or tostring(val)) or '')
	end
	describeOptions(s);hideTip();cancelEditor();expose(false);focus(frame.choices[1])
	receipt('ahBrowseFocus',frame.dropdown:IsVisible() and 'observed' or 'mismatch',true,frame.dropdown:IsVisible(),'filter dropdown visibility')
end
closeOptions=function(apply)
	local s=state
	if not active(s) then return end
	if apply then
		for i,p in ipairs(ranges) do
			local t=frame.editors[i]:GetText():match('^%s*(.-)%s*$'):gsub(',','.')
			local n=tonumber(t)
			if t~='' and (not n or n>1000000000 or not (t:match('^%d+$') or i>2 and t:match('^%d+%.%d%d?%d?%d?$'))) then
				frame.warning:SetText('Enter a non-negative number for '..p[2]);focus(frame.editors[i]);return
			end
			s.draft[p[1]]=n and (i>2 and math.floor(n*10000+.5) or n)
		end
		if s.draft.min and s.draft.max and s.draft.min>s.draft.max then
			frame.warning:SetText('Minimum price exceeds maximum.');focus(frame.editors[3]);return
		end
		if s.draft.slot~=s.filter.slot or s.draft.sub~=s.filter.sub then s.treeSlot=nil;s.treeSub=nil end
		s.filter=s.draft;s.tree=nil
	end
	cancelEditor();s.overlay=nil;s.draft=nil;expose(true);focus(frame.filters)
	receipt('ahBrowseFocus',frame.dropdown:IsVisible() and 'mismatch' or 'restored',false,frame.dropdown:IsVisible(),apply and 'applied menu closed' or 'cancelled menu closed')
	if apply then query(s,true) end
end
local function reset()
	local s=state
	if not active(s) then return end
	if s.timer then s.timer:Cancel();s.timer=nil end
	local single=s.inspection;s.inspection=nil
	s.filter={};s.sort=1;s.desc=false;s.tree=nil;s.expanded=nil;s.offset=0;s.treeSlot=nil
	frame.search:SetText('')
	if single then reload(s);return end
	query(s,true)
end
local function refine()
	local shade=frame.refine
	shade:EnableMouse(true)
	shade:SetScript('OnMouseDown',function() closeOptions(false) end)
	local parent=CreateFrame('Frame',nil,shade,'BackdropTemplate')
	frame.dropdown=parent
	parent:SetPoint('TOPLEFT',505,-61);parent:SetSize(284,418);parent:EnableMouse(true)
	if parent.SetBackdrop then
		parent:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
		parent:SetBackdropColor(.045,.039,.031,1)
		if parent.SetBackdropBorderColor then parent:SetBackdropBorderColor(.83,.71,.46,1) end
	end
	frame.choices={};frame.editors={};frame.rarity={}
	for _,y in ipairs({88,188,336}) do
		local rule=parent:CreateTexture(nil,'BORDER')
		rule:SetPoint('TOPLEFT',14,-y);rule:SetSize(256,1);rule:SetColorTexture(.74,.58,.31,.38)
	end
	text(parent,'GameFontNormal',14,8,252):SetText('Level and price')
	local function option(label,x,y,w,fn)
		local b=CreateFrame('Button',nil,parent)
		b:SetPoint('TOPLEFT',x,-y);b:SetSize(w,22)
		if b.SetFontString then b:SetFontString(text(b,'GameFontHighlightSmall',2,0,w-4,22)) end
		b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD')
		b:SetScript('OnClick',fn);b.OnCancelClick=back;b.cpAdventureAction=label
		return b
	end
	for i,p in ipairs(dimensions) do
		local key=p[1]
		local function cycle(_,click)
			local s=state
			if not s or not s.draft then return end
			if key=='use' or key=='fav' then s.draft[key]=not s.draft[key] or nil
			else
				local vals=s[key..'Options'] or {}
				local pos=0
				for j,v in ipairs(vals) do if v==s.draft[key] then pos=j;break end end
				s.draft[key]=vals[(pos+(click=='RightButton' and -1 or 1))%(#vals+1)]
			end
			describeOptions(s)
		end
		local positions={94,193,116,138,160}
		local b=option(p[2],12,positions[i],260,cycle)
		b:RegisterForClicks('LeftButtonUp','RightButtonUp')
		frame.choices[i]=b
	end
	for i,p in ipairs(ranges) do
		local x=(i%2==1) and 14 or 146
		local y=i<=2 and 28 or 56
		local labels={'Max req.','Min iLvl','Min gold','Max gold'}
		text(parent,'GameFontHighlightSmall',x,y,58,22):SetText(labels[i])
		frame.editors[i]=edit(parent,p[2],x+65,y,57)
	end
	for id=0,8 do
		local quality=id
		local b=option('Rarity',12+(id%2)*131,217+math.floor(id/2)*23,128,function()
			local s=state
			if not active(s) or not s.draft then return end
			if s.draft.quality==quality then s.draft.quality=nil else s.draft.quality=quality end
			describeOptions(s)
		end)
		frame.rarity[id+1]=b
	end
	frame.warning=text(parent,'GameFontHighlightSmall',14,339,256,34)
	frame.warning:SetWordWrap(true)
	local apply=button(parent,'Apply filters',12,376,128,29,function() closeOptions(true) end)
	local cancel=button(parent,'Cancel',144,376,128,29,back)
	local c=frame.choices
	local choices={c[1],c[3],c[4],c[5],c[2]}
	wire(choices,true);wire(frame.editors,true)
	choices.right=frame.rarity;choices.top=frame.editors[4]
	frame.editors.bottom=frame.choices[1]
	choices.bottom=frame.rarity[1]
	for i,b in ipairs(frame.rarity) do
		local other=i%2==0 and frame.rarity[i-1] or frame.rarity[i+1]
		wire({b,top=frame.rarity[i-2] or frame.choices[2],bottom=frame.rarity[i+2] or (i%2==1 and apply or cancel),
			left={i%2==0 and other or frame.choices[2]},right={i%2==1 and other or cancel}},true)
	end
	wire({apply,top=frame.rarity[9],right={cancel}},true)
	wire({cancel,top=frame.rarity[8],left={apply}},true)
end

-- The detail view belongs to this panel. The cursor's existing special
-- click owns entry; no binding or native auction context is acquired.
do
local periods={'24 hours','7 days'}
local function coin(v) return v and money(math.max(1,math.floor(v+.5))) or '—' end
local function stamp(t) return date('%b %d %H:%M',t) end
local function surface(parent,x,y,w,h,r,g,b)
	local t=parent:CreateTexture(nil,'ARTWORK')
	t:SetSize(w,h);t:SetPoint('TOPLEFT',x,-y);t:SetColorTexture(r,g,b,.95)
	return t
end
local function line(parent,r,g,b)
	if not parent.CreateLine then return end
	local l=parent:CreateLine(nil,'ARTWORK')
	l:SetThickness(1.5);l:SetColorTexture(r,g,b,.85)
	return l
end
local function segment(l,p,x,y,x2,y2)
	if not l then return end
	l:SetStartPoint('TOPLEFT',p,x,-y);l:SetEndPoint('TOPLEFT',p,x2,-y2);l:Show()
end
local function inspect(v)
	local u=frame.history
	local a=v.stats.points[v.index]
	if not a then
		u.point:SetText('No comparable observation in this period.');u.sample:SetText('Successful future scans add data.');u.dot:Hide();return
	end
	u.point:SetText(('Scan   %d/%d    %s    •    Lowest unit   %s'):format(v.index,#v.stats.points,stamp(a.t),coin(a.last)))
	u.sample:SetText('Range  '..coin(a.low)..' – '..coin(a.high)..'    •    '..(a.q>0 and 'Unit mean  '..coin(a.cost/a.q) or 'Floor only')
		..'    •    Qty '..(a.q>0 and a.q or '—')..'    •    Listings '..(a.listings>0 and a.listings or '—'))
	u.dot:ClearAllPoints();u.dot:SetPoint('TOPLEFT',u,a.x-4,-a.y+4);u.dot:Show()
end
local function chart(v,now,days)
	local u=frame.history
	local p=v.stats.points
	local from=now-days*H.day
	local low,high=math.huge,0
	for _,a in ipairs(p) do low=math.min(low,a.last);high=math.max(high,a.last) end
	if #p==0 then low=0 end
	local pad=math.max(1,high*.025,(high-low)*.07)
	low=math.max(0,low-pad);high=high+pad
	local function y(n)return 344-112*(n-low)/(high-low) end
	u.top:SetText(#p>0 and coin(high) or '')
	u.bottom:SetText(#p>0 and (low==0 and '0' or coin(low)) or '')
	u.start:SetText(stamp(from));u.finish:SetText(stamp(now))
	for _,o in ipairs(u.pool) do
		o.dot:Hide();if o.line then o.line:Hide() end
	end
	if u.mean then
		u.mean:Hide()
		if v.stats.avg then segment(u.mean,u,138,y(v.stats.avg),755,y(v.stats.avg)) end
	end
	-- Time buckets bound the artwork, never the number of inspectable scans.
	local prev,lastbin,n
	n=0
	for _,a in ipairs(p) do
		a.x=138+617*(a.t-from)/(now-from);a.y=y(a.last)
		local bin=math.floor((a.x-138)/5)
		if bin~=lastbin then
			n=n+1
			local o=u.pool[n]
			if not o then
				o={dot=surface(u,0,0,4,4,1,.75,.22),line=line(u,.93,.62,.18)}
				u.pool[n]=o
			end
			o.dot:ClearAllPoints();o.dot:SetPoint('TOPLEFT',u,a.x-2,-a.y+2);o.dot:Show()
			local maxGap=math.min(days*3600,86400)
			if prev and prev.t-a.t<=maxGap then segment(o.line,u,a.x,a.y,prev.x,prev.y) end
			lastbin,prev=bin,a
		end
	end
	inspect(v)
end
local function drawHistory(s)
	local u,v=frame.history,s.history
	local r=s.by[v.row.key] or v.row
	local now=GetServerTime()
	v.series=H.choices(r.key,now)
	if r.inspected then
		for i=#v.series,1,-1 do
			local t=v.series[i]
			if t.key~=r.inspected.identity or t.scope~=r.inspected.scope then table.remove(v.series,i) end
		end
	end
	v.variant=1
	for i,e in ipairs(v.series) do if e.key==v.key and e.scope==v.scope then v.variant=i;break end end
	local e=v.series[v.variant]
	v.key,v.scope=e and e.key,e and e.scope
	local days=H.periods[v.period]
	local a=H.stats(e,now,days)
	v.stats=a;v.index=math.min(math.max(1,v.index),math.max(1,#a.points))
	local last=a.latest
	u.icon:SetTexture(r.icon or 134400)
	local c=r.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality]
	u.title:SetText(nameOf(r));u.title:SetTextColor(c and c.r or 1,c and c.g or 1,c and c.b or 1)
	u.scope:SetText((e and e.scope or s.data.scope)..'    •    '..tostring(v.key or r.key))
	u.variant:SetText(#v.series>1 and ('Variant %d/%d'):format(v.variant,#v.series) or 'Single series')
	for i,b in ipairs(u.periods) do if v.period==i then b:LockHighlight() else b:UnlockHighlight() end end
	local fallback=e and e.price or r.unit
	u.latest:SetText('Last unit   '..coin(last and last.last or fallback)..'     '..(last and age(last.t) or e and age(e.t) or r.at and age(r.at) or ''))
	u.range:SetText('Low   '..coin(a.low)..'      High   '..coin(a.high)..'      Prior mean   '..coin(a.avg))
	local trend=H.trend(a.change)
	u.trend:SetText('vs mean   '..H.percent(a.diff,true)..'      Previous   '..H.percent(a.change,false)..'      Trend   '..trend)
	u.quantity:SetText('Qty   '..(last and last.q>0 and last.q or '—')..'    Prior mean   '..(a.quantity and ('%.1f'):format(a.quantity) or '—')..'    Change   '..H.percent(a.availability,false))
	u.legend:SetText(periods[v.period]..'    |cffffc64bLast listed floor|r    |cff69d2edPrior mean|r     '..a.count..' scans')
	u.info:SetText(a.count<2 and ('Insufficient history. Future successful scans add data.'..(r.price and '   Browse only: '..coin(r.price) or '')) or 'Listed buyouts only • gaps are unobserved • price and quantity do not indicate sales.')
	chart(v,now,days)
	receipt('ahHistoryView',u:IsVisible() and u.title:GetText()==nameOf(r) and 'observed' or 'unverified',a.count,#a.points,'history panel / retained scans')
end
local function stepPoint(delta)
	local v=state and state.history
	if not v then return end
	v.index=math.max(1,math.min(#v.stats.points,v.index+delta));inspect(v)
end
local function buildHistory()
	local u=CreateFrame('Frame',nil,frame)
	frame.history=u;u:SetAllPoints(frame);u.pool={};u.periods={}
	u.icon=u:CreateTexture(nil,'ARTWORK');u.icon:SetSize(42,42);u.icon:SetPoint('TOPLEFT',74,-33)
	local function label(x,y,w,font,align)return text(u,font or 'GameFontHighlight',x,y,w,21,align) end
	u.title=label(127,30,480,'GameFontNormalLarge');u.scope=label(127,53,480,'GameFontHighlightSmall')
	u.variant=button(u,'Variant',611,38,151,27,function()
		local v=state.history
		if #v.series<2 then return end
		local e=v.series[v.variant%#v.series+1];v.key=e.key;v.scope=e.scope;v.index=1;drawHistory(state)
	end)
	for i,name in ipairs(periods) do
		local k=i
		u.periods[i]=button(u,name,32+(i-1)*370,84,364,26,function()
			local v=state.history;v.period=k;v.index=1;drawHistory(state)
		end)
	end
	u.latest=label(34,116,730,'GameFontNormal')
	u.range=label(34,140,730)
	u.trend=label(34,164,373,'GameFontHighlightSmall');u.quantity=label(412,164,361,'GameFontHighlightSmall')
	u.legend=label(34,195,730,'GameFontNormalSmall')
	for i=0,4 do surface(u,138,232+i*28,617,1,.22,.21,.17) end
	u.top=label(12,221,119,'GameFontHighlightSmall','RIGHT')
	u.bottom=label(12,333,119,'GameFontHighlightSmall','RIGHT')
	u.start=label(138,351,240,'GameFontDisableSmall');u.finish=label(515,351,240,'GameFontDisableSmall','RIGHT')
	u.mean=line(u,.3,.82,.96);u.dot=surface(u,0,0,8,8,1,1,1)
	u.point=label(35,378,735,'GameFontNormal');u.sample=label(35,401,735,'GameFontHighlightSmall')
	u.info=label(35,432,735,'GameFontHighlightSmall')
	u.older=button(u,'Older',40,478,173,30,function()stepPoint(1)end)
	u.newer=button(u,'Newer',218,478,173,30,function()stepPoint(-1)end)
	u.back=button(u,'Back to listings',562,478,196,30,back)
	local controls={u.older,u.newer,u.back}
	for i,b in ipairs(controls) do wire({b,left={controls[i-1]},right={controls[i+1]},top=u.periods[math.min(2,i)]},'history') end
	for i,b in ipairs(u.periods) do wire({b,left={u.periods[i-1]},right={u.periods[i+1]},top=u.variant,bottom=u.older},'history') end
	wire({u.variant,bottom=u.periods[2]},'history')
end
function H.open(b,_,down)
	local s=state
	if down or not active(s) or s.overlay or not b.row then return end
	receipt('ahHistoryView','attempt',b.row.key,nil,'cursor special')
	if not frame.history then buildHistory() end
	hideTip();cancelEditor()
	s.selected=b.row.key;s.history={row=b.row,period=2,index=1};s.overlay='history'
	frame.main:Hide();frame.status:Hide();frame.summary:Hide();frame.history:Show()
	drawHistory(s);focus(frame.history.periods[2])
end
function H.close()
	local s=state
	if not s or not s.history then return end
	if s.inspection and s.inspection.graph then frame:Hide();return end
	local key=s.history.row.key
	s.history=nil;s.overlay=nil
	frame.history:Hide();expose(true);frame.status:Show();frame.summary:Show()
	local target
	for _,b in ipairs(frame.rows) do if b.row and b.row.key==key then target=b end end
	focus(target or frame.rows[1].row and frame.rows[1] or frame.categories[1])
	receipt('ahHistoryView',target and current()==target and 'restored' or 'unverified',key,target and target.row.key,'return to item')
end
function H.changed()
	if env.Adventure and env.Adventure.QuoteChanged then pcall(env.Adventure.QuoteChanged) end
	local s=state
	if not active(s) or s.building then return end
	if s.inspection then reload(s);return end
	s.data.now=GetServerTime()
	if s.sort>7 then s.ordered=nil;query(s) elseif not s.working then draw(s) end
end
H.render=drawHistory
end


local function createRow(parent,i)
	local b=CreateFrame('Button',nil,parent)
	b:SetSize(605,37);b:SetPoint('TOPLEFT',172,-93-(i-1)*38)
	b.ahRow=i;b.cpAdventureAction='Toggle favorite';b.OnCancelClick=back;b.OnSpecialClick=H.open
	b:RegisterForClicks('LeftButtonUp','RightButtonUp')
	b.stripe=art(b,'BACKGROUND',i%2==1 and 'auctionhouse-rowstripe-1' or 'auctionhouse-rowstripe-2')
	if not b.stripe then
		local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints()
		bg:SetColorTexture(.14,.12,.08,i%2==1 and .8 or .48)
	end
	b.selected=art(b,'BORDER','auctionhouse-ui-row-select')
	if b.selected then b.selected:SetBlendMode('ADD') end
	local highlight=art(b,'HIGHLIGHT','auctionhouse-ui-row-highlight')
	if highlight then highlight:SetBlendMode('ADD')
	else b:SetHighlightTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight','ADD') end
	b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetPoint('LEFT',178,0);b.icon:SetSize(32,32)
	b.rim=art(b,'OVERLAY','auctionhouse-itemicon-small-border',177,1.5,34,34)
	if hasAtlas('auctionhouse-icon-favorite-off') then
		b.favorite=art(b,'ARTWORK','auctionhouse-icon-favorite',213,10,16,16)
	end
	if not b.favorite then b.star=text(b,'GameFontNormal',213,0,17,37) end
	b.title=text(b,'GameFontHighlight',233,1,218,18)
	b.note=text(b,'GameFontDisableSmall',233,18,132,17)
	b.comparison=text(b,'GameFontHighlightSmall',366,18,84,17,'RIGHT')
	b.level=text(b,'GameFontHighlightSmall',452,1,77,18,'RIGHT')
	b.required=text(b,'GameFontDisableSmall',452,18,77,17,'RIGHT')
	b.buy=text(b,'GameFontDisableSmall',3,18,158,17,'RIGHT')
	b.unit=text(b,'GameFontHighlightSmall',3,0,158,37,'RIGHT')
	b.count=text(b,'GameFontNormalSmall',536,0,61,37,'RIGHT')
	b:SetScript('OnEnter',showTip)
	b:SetScript('OnLeave',function(self) if tipOwner==self then hideTip() end end)
	b:SetScript('OnClick',function(self,key) if key=='RightButton' then H.open(self) else mark(self) end end)
	return b
end
build=function()
	frame=CreateFrame('Frame','ConsolePortAHBrowser',UIParent,'PortraitFrameTemplate')
	frame:Hide();frame:SetSize(800,538);frame:SetPoint('CENTER');frame:EnableMouse(true)
	frame:SetFrameStrata('FULLSCREEN_DIALOG')
	local title='Cached Auction House  |cffc7b89a•  Saved prices only|r'
	if frame.SetTitle then frame:SetTitle(title) else frame.TitleText:SetText(title) end
	if frame.SetPortraitToAsset then frame:SetPortraitToAsset('Interface\\Icons\\INV_Misc_Coin_01') end
	frame.fit=function() frame:SetScale(math.min(1,UIParent:GetWidth()*.96/800,UIParent:GetHeight()*.93/538)) end
	local bg=frame:CreateTexture(nil,'BACKGROUND')
	bg:SetPoint('TOPLEFT',6,-22);bg:SetPoint('BOTTOMRIGHT',-6,6)
	bg:SetTexture('Interface\\FrameGeneral\\UI-Background-Rock');bg:SetVertexColor(.32,.29,.26)
	frame.status=text(frame,'GameFontNormalSmall',10,513,399,18)
	frame.main=CreateFrame('Frame',nil,frame);frame.refine=CreateFrame('Frame',nil,frame)
	for _,child in ipairs({frame.main,frame.refine}) do
		child:SetPoint('TOPLEFT',0,0);child:SetSize(800,538)
	end
	if frame.refine.SetFrameLevel then frame.refine:SetFrameLevel(frame.main:GetFrameLevel()+15) end
	refine()
	local p=frame.main
	art(p,'BACKGROUND','auctionhouse-background-categories',4,70,168,438)
	art(p,'BACKGROUND','auctionhouse-background-index',172,70,624,438)
	frame.search=edit(p,'Search',203,38,241)
	frame.search:SetScript('OnTextChanged',function(e,user)
		if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(e,user) end
		local s=state
		if not active(s) then return end
		local value=lower(e:GetText()):match('^%s*(.-)%s*$')
		if (s.filter.name or '')==value then return end
		s.filter.name=value~='' and value or nil
		delayed(s)
	end)
	frame.filters=button(p,'Filters',553,38,93,22,openOptions)
	frame.find=button(p,'Search',656,38,132,22,function()
		local s=state
		if s.timer then s.timer:Cancel();s.timer=nil end
		frame.search:ClearFocus();query(s,true)
	end)
	frame.favorites=button(p,'Favorites',170,38,24,22,function()
		local s=state
		s.filter.category=s.filter.category~='Favorites' and 'Favorites' or nil
		s.filter.sub=nil;s.expanded=nil;s.offset=0;s.tree=nil
		if s.treeSlot then s.filter.slot=nil;s.treeSlot=nil end
		query(s,true)
	end)
	if art(frame.favorites,'ARTWORK','auctionhouse-icon-favorite',3,2,18,18) then frame.favorites:SetText('') else frame.favorites:SetText('*') end
	frame.sort=button(p,'Sort',174,478,116,24,function()
		local s=state
		repeat s.sort=s.sort%#sorts+1 until not (s.sort==2 and not s.data.lots or s.sort==6 and not s.data.units)
		if s.sort>7 then s.desc=not not sorts[s.sort][3] elseif s.sort==1 then s.desc=false end
		query(s,true)
	end)
	frame.reverse=button(p,'Low to high',292,478,56,24,function() state.desc=not state.desc;query(state,true) end)
	frame.reset=button(p,'Reset',450,38,94,22,reset)
	frame.refresh=button(p,'Refresh',72,38,89,22,function() reload(state) end)
	local function header(label,x,w,field)
		local b=CreateFrame('Button',nil,p,'ColumnDisplayButtonShortTemplate')
		b:SetPoint('TOPLEFT',x,-71);b:SetSize(w,21);b:SetText(label);b.cpAdventureAction=label
		b:SetScript('OnClick',function()
			local s=state
			if not active(s) or s.overlay or field==6 and not s.data.units then return end
			s.desc=s.sort==field and not s.desc or false
			s.sort=field;query(s,true)
		end)
		b.OnCancelClick=back
		return b
	end
	frame.uhead=header('Unit price',172,170,1)
	frame.nhead=header('Item name',340,370,3)
	frame.qhead=header('Qty',708,69,6)
	frame.headers={frame.uhead,frame.nhead,frame.qhead}
	for _,b in ipairs(frame.headers) do
		b.arrow=art(b,'OVERLAY','auctionhouse-ui-sortarrow')
		if b.arrow then
			b.arrow:ClearAllPoints();b.arrow:SetPoint('RIGHT',-7,0);b.arrow:SetSize(11,11)
		end
	end
	frame.categories={};frame.rows={}
	for i=1,nav.limit do
		local b=button(p,'Category',8,76+(i-1)*21,132,21,nav.select)
		b.ahCategory=i;frame.categories[i]=b
		b:EnableMouseWheel(true)
		b:SetScript('OnMouseWheel',function(_,d)nav.scroll(state,state.offset-(d>0 and 1 or -1))end)
	end
	local function scrollbar(x,y,h,scroll)
		if not (ScrollBarMixin and ScrollBarMixin.Event) then return end
		local bar=CreateFrame('EventFrame',nil,p,'MinimalScrollBar')
		bar:SetPoint('TOPLEFT',x,-y);bar:SetSize(12,h)
		bar:RegisterCallback(ScrollBarMixin.Event.OnScroll,function(value)
			if not bar.sync and active(state) and not state.overlay then scroll(state,value) end
		end)
		return bar
	end
	frame.catBar=scrollbar(149,76,421,function(s,v)
		if s.tree then nav.scroll(s,math.floor(v*math.max(0,#s.tree-nav.limit)+.5)) end
	end)
	frame.resultBar=scrollbar(782,94,378,function(s,v)
		pageBy(1+math.floor(v*math.max(0,math.ceil(#s.list/PAGE)-1)+.5)-s.page)
	end)
	for i=1,PAGE do frame.rows[i]=createRow(p,i) end
	frame.empty=text(p,'GameFontHighlight',184,232,580,60,'CENTER')
	frame.empty:SetWordWrap(true)
	frame.summary=text(frame,'GameFontNormalSmall',417,513,277,18,'RIGHT')
	frame.previous=button(p,'<',702,510,42,23,function() pageBy(-1) end)
	frame.next=button(p,'>',746,510,42,23,function() pageBy(1) end)
	frame.hint=text(p,'GameFontHighlightSmall',357,475,418,30,'RIGHT')
	frame.hint:SetWordWrap(true)
	local top={frame.refresh,frame.favorites,frame.search,frame.reset,frame.filters,frame.find}
	for i,b in ipairs(top) do
		wire({b,left={top[i-1]},right={top[i+1]},bottom=i==1 and frame.categories[1] or i<=3 and frame.uhead or frame.nhead})
	end
	for i,b in ipairs(frame.headers) do
		wire({b,left={frame.headers[i-1] or frame.categories[1]},right={frame.headers[i+1]},top=top[2*i],bottom=frame.rows[1]})
	end
	wire({frame.sort,top=frame.categories[1],right={frame.reverse}})
	wire({frame.reverse,top=frame.rows[1],left={frame.sort},right={frame.previous}})
	local cats,rows=frame.categories,frame.rows
	cats.top=frame.search;cats.right=rows;cats.bottom=frame.sort
	rows.top=frame.nhead;rows.left=cats;rows.bottom=frame.previous
	wire(cats);wire(rows)
	wire({frame.previous,right={frame.next},top=rows[1],left={frame.reverse}})
	wire({frame.next,left={frame.previous},top=rows[1]})
	frame.Navigate=move
	frame:EnableMouseWheel(true);frame:SetScript('OnMouseWheel',function(_,d) pageBy(d>0 and -1 or 1) end)
	frame:SetScript('OnEvent',event)
	frame:SetScript('OnHide',function(self)
		local s=state
		state=nil
		if frame.history then frame.history:Hide() end
		frame.status:Show();frame.summary:Show()
		if not s then return end
		stop(s);self:UnregisterAllEvents();hideTip();cancelEditor()
		frame.search:SetText('')
		for _,b in ipairs(self.rows) do b.row=nil end
		local node=s.source
		if node and ConsolePortCursor and not InCombatLockdown() and not node:IsForbidden() and CPAPI.Scrub(node:IsVisible()) then
			ConsolePortCursor:SetCurrentNode(node,true)
			receipt('ahBrowseFocus',current()==node and 'restored' or 'unverified',true,current()==node,'previous navigation')
		else receipt('ahBrowseFocus','unverified',nil,nil,'native stack or combat handoff') end
		receipt('ahBrowse',not self:IsShown() and not s.job and 'restored' or 'mismatch',false,self:IsShown(),'panel closed')
	end)
	table.insert(UISpecialFrames,frame:GetName())
	ConsolePort:AddInterfaceCursorFrame(frame)
end
local function openBrowser(inspection)
	if InCombatLockdown() then return end
	if not frame then build() end
	if frame:IsShown() then frame:Hide();return end
	state={source=current(),inspection=inspection}
	frame.fit();expose(true);frame:Show()
	for _,e in ipairs({'MODIFIER_STATE_CHANGED','PLAYER_REGEN_DISABLED','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','ITEM_DATA_LOAD_RESULT','PLAYER_LEVEL_UP','PLAYER_EQUIPMENT_CHANGED'}) do
		frame:RegisterEvent(e)
	end
	if client=='retail' then pcall(frame.RegisterEvent,frame,'PET_JOURNAL_LIST_UPDATE') end
	reload(state)
	local opened=state
	if inspection then
		if frame.Raise then frame:Raise() end
	else later(function() if active(opened) then focus(frame.categories[1]) end end) end
	return true
end

function CPAPI.ToggleAHBrowser() return openBrowser() end
function Archive.OpenItem(id,link,bound,graph)
	if InCombatLockdown() or state then return end
	local q=Archive.Inspect(id,link,bound)
	if not q or not (q.unit or q.observed or graph and q.stats.latest) then return end
	receipt('itemMarket','attempt',id,nil,graph and 'history' or 'listing')
	return openBrowser({id=id,link=link,bound=bound,graph=graph})
end
