--!strict
local DataStoreService=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local RunService=game:GetService("RunService")

type Record = {version: number, coins: number, upgrades: {[string]: boolean}, revision: number,
	session: string?, expires: number?, lastWriter: string?}
export type Session = {key: string, token: string, coins: number, upgrades: {[string]: boolean},
	revision: number, saved: number, leaseUntil: number, busy: boolean, closing: boolean, closed: boolean,
	saveQueued: boolean, player: Player}

local Progress={}
local leaseSeconds=120
local studio=RunService:IsStudio()
-- Studio playtests intentionally never open the production store.
local dataStore=if studio then nil else DataStoreService:GetDataStore("BakeryProgress")
local active: {[Player]: Session} = {}
local shuttingDown=false

local function valid(value: any): boolean
	return typeof(value)=="table" and value.version==1
		and typeof(value.coins)=="number" and value.coins>=0 and value.coins<math.huge and value.coins%1==0
		and typeof(value.revision)=="number" and value.revision>=0 and value.revision<math.huge and value.revision%1==0
		and typeof(value.upgrades)=="table"
		and (value.upgrades.Oven==nil or typeof(value.upgrades.Oven)=="boolean")
		and (value.upgrades.Toppings==nil or typeof(value.upgrades.Toppings)=="boolean")
		and (value.session==nil or (typeof(value.session)=="string" and typeof(value.expires)=="number"))
end

local function defaults(): Record
	return {version=1,coins=0,upgrades={},revision=0}
end

local function update(key: string, transform: (any) -> Record?, attempts: number): (boolean, any)
	if not dataStore then return false,nil end
	local lastError: any
	for attempt=1,attempts do
		local ok,result=pcall(function()
			return dataStore:UpdateAsync(key,transform)
		end)
		if ok then return true,result end
		lastError=result
		if attempt<attempts then task.wait(.65*2^(attempt-1)) end
	end
	warn("Bakery progress request failed",lastError)
	return false,nil
end

local function save(session: Session, release: boolean): boolean
	if session.closed then return true end
	if session.busy or (session.closing and not release) then return false end
	if studio then
		session.saved=session.revision
		if release then session.closed=true end
		return true
	end

	session.busy=true
	local revision,coins,upgrades=session.revision,session.coins,table.clone(session.upgrades)
	local acknowledged=false
	local ok,result=update(session.key,function(previous)
		acknowledged=false
		if not valid(previous) then return nil end
		if release and previous.session~=session.token and previous.lastWriter==session.token and previous.revision==revision then
			-- A previous request may have committed before its response was lost.
			acknowledged=true
			return nil
		end
		if previous.session~=session.token or previous.revision>revision then return nil end
		return {
			version=1,coins=coins,upgrades=upgrades,revision=revision,lastWriter=session.token,
			session=if release then nil else session.token,
			expires=if release then nil else os.time()+leaseSeconds,
		}
	end,if release then 4 else 3)
	session.busy=false
	if ok and (result or acknowledged) then
		session.saved=revision
		if release then session.closed=true else session.leaseUntil=result.expires end
		return true
	end
	if ok and not result then session.leaseUntil=0 end
	return false
end

function Progress.close(player: Player)
	local session=active[player]
	if not session or session.closing then return end
	session.closing=true
	while session.busy do task.wait(.10) end
	if not save(session,true) then warn("Bakery progress final save unconfirmed for",player.UserId) end
	active[player]=nil
end

function Progress.open(player: Player): Session?
	local key="player_"..tostring(player.UserId)
	local token=HttpService:GenerateGUID(false)
	local record: Record
	if studio then
		record=defaults()
	else
		local conflict=false
		local function claim(previous: any): Record?
			conflict=false
			local current=if previous==nil then defaults() else previous
			if not valid(current) then return nil end
			if current.session and current.session~=token and current.expires>os.time() then
				conflict=true
				return nil
			end
			local claimed=table.clone(current)
			claimed.session=token
			claimed.expires=os.time()+leaseSeconds
			return claimed
		end
		local ok,result=update(key,claim,4)
		for attempt=1,3 do
			if not ok or result or not conflict or shuttingDown or not player.Parent then break end
			task.wait(attempt)
			ok,result=update(key,claim,2)
		end
		if not ok or not result then return nil end
		record=result
	end
	local session: Session={
		key=key,token=token,coins=record.coins,upgrades=table.clone(record.upgrades),revision=record.revision,
		saved=record.revision,leaseUntil=record.expires or math.huge,busy=false,closing=false,closed=false,
		saveQueued=false,player=player,
	}
	active[player]=session
	if shuttingDown or not player.Parent then Progress.close(player); return nil end
	player:SetAttribute("BakeryCoins",session.coins)
	return session
end

function Progress.current(player: Player): Session?
	local session=active[player]
	if session and not shuttingDown and not session.closing and os.time()<session.leaseUntil then return session end
	return nil
end

local function changed(session: Session)
	session.revision+=1
	session.player:SetAttribute("BakeryCoins",session.coins)
	if studio or session.saveQueued then return end
	session.saveQueued=true
	task.delay(10,function()
		session.saveQueued=false
		if session.revision~=session.saved then save(session,false) end
	end)
end

function Progress.reward(player: Player, amount: number): boolean
	local session=Progress.current(player)
	if not session then return false end
	session.coins+=amount
	changed(session)
	return true
end

function Progress.purchase(player: Player, id: string, cost: number): boolean
	local session=Progress.current(player)
	if not session or (id~="Oven" and id~="Toppings") or session.upgrades[id] or session.coins<cost then return false end
	session.coins-=cost
	session.upgrades[id]=true
	changed(session)
	return true
end

if not studio then
	task.spawn(function()
		while not shuttingDown do
			task.wait(35)
			if shuttingDown then break end
			for _,session in active do
				task.spawn(function()
					if session.revision~=session.saved or session.leaseUntil-os.time()<85 then save(session,false) end
				end)
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown=true
		for player in active do task.spawn(Progress.close,player) end
		local deadline=os.clock()+26
		while next(active) and os.clock()<deadline do task.wait(.1) end
	end)
end

return Progress
