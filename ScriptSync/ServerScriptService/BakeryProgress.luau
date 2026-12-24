--!strict
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)

type ProgressRecord = {
	version: number,
	coins: number,
	upgrades: { [string]: boolean },
	revision: number,
	session: string?,
	expires: number?,
	lastWriter: string?,
}
export type Session = {
	key: string,
	token: string,
	coins: number,
	upgrades: { [string]: boolean },
	revision: number,
	saved: number,
	leaseUntil: number,
	busy: boolean,
	closing: boolean,
	closed: boolean,
	saveQueued: boolean,
	player: Player,
}

local Progress = {}
local leaseSeconds = 120
local isStudio = RunService:IsStudio()
-- Studio playtests intentionally never open the production store.
local progressStore = if isStudio then nil else DataStoreService:GetDataStore("BakeryProgress")
local sessionsByPlayer: { [Player]: Session } = {}
local shuttingDown = false

local function validUpgrades(upgrades: { [string]: unknown }): boolean
	for _, upgrade in Config.upgrades do
		local owned = upgrades[upgrade.id]
		if owned ~= nil and typeof(owned) ~= "boolean" then
			return false
		end
	end
	return true
end

local function isValidRecord(record: any): boolean
	return typeof(record) == "table"
		and record.version == 1
		and typeof(record.coins) == "number"
		and record.coins >= 0
		and record.coins < math.huge
		and record.coins % 1 == 0
		and typeof(record.revision) == "number"
		and record.revision >= 0
		and record.revision < math.huge
		and record.revision % 1 == 0
		and typeof(record.upgrades) == "table"
		and validUpgrades(record.upgrades)
		and (record.session == nil or (typeof(record.session) == "string" and typeof(record.expires) == "number"))
end

local function defaultRecord(): ProgressRecord
	return { version = 1, coins = 0, upgrades = {}, revision = 0 }
end

local function updateRecord(
	profileKey: string,
	updateTransform: (any) -> ProgressRecord?,
	maxAttempts: number
): (boolean, any)
	local activeStore = progressStore
	if not activeStore then
		return false, nil
	end
	local lastError: any
	for attempt = 1, maxAttempts do
		local ok, result = pcall(function()
			return activeStore:UpdateAsync(profileKey, updateTransform)
		end)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < maxAttempts then
			task.wait(0.65 * 2 ^ (attempt - 1))
		end
	end
	warn("Bakery progress request failed", lastError)
	return false, nil
end

local function saveSession(session: Session, releaseLease: boolean): boolean
	if session.closed then
		return true
	end
	if session.busy or (session.closing and not releaseLease) then
		return false
	end
	if isStudio then
		session.saved = session.revision
		if releaseLease then
			session.closed = true
		end
		return true
	end

	session.busy = true
	local saveRevision, coinsToSave, upgradesToSave = session.revision, session.coins, table.clone(session.upgrades)
	local alreadySaved = false
	local ok, savedRecord = updateRecord(session.key, function(previousRecord)
		alreadySaved = false
		if not isValidRecord(previousRecord) then
			return nil
		end
		if
			releaseLease
			and previousRecord.session ~= session.token
			and previousRecord.lastWriter == session.token
			and previousRecord.revision == saveRevision
		then
			-- A previous request may have committed before its response was lost.
			alreadySaved = true
			return nil
		end
		if previousRecord.session ~= session.token or previousRecord.revision > saveRevision then
			return nil
		end
		return {
			version = 1,
			coins = coinsToSave,
			upgrades = upgradesToSave,
			revision = saveRevision,
			lastWriter = session.token,
			session = if releaseLease then nil else session.token,
			expires = if releaseLease then nil else os.time() + leaseSeconds,
		}
	end, if releaseLease then 4 else 3)
	session.busy = false
	if ok and (savedRecord or alreadySaved) then
		session.saved = saveRevision
		if releaseLease then
			session.closed = true
		else
			session.leaseUntil = savedRecord.expires
		end
		return true
	end
	if ok and not savedRecord then
		session.leaseUntil = 0
	end
	return false
end

function Progress.close(player: Player)
	local session = sessionsByPlayer[player]
	if not session or session.closing then
		return
	end
	session.closing = true
	while session.busy do
		task.wait(0.10)
	end
	if not saveSession(session, true) then
		warn("Bakery progress final save unconfirmed for", player.UserId)
	end
	sessionsByPlayer[player] = nil
end

function Progress.open(player: Player): Session?
	local profileKey = "player_" .. tostring(player.UserId)
	local sessionToken = HttpService:GenerateGUID(false)
	local record: ProgressRecord
	if isStudio then
		record = defaultRecord()
	else
		local leaseConflict = false
		local function claimLease(previousRecord: any): ProgressRecord?
			leaseConflict = false
			local currentRecord = if previousRecord == nil then defaultRecord() else previousRecord
			if not isValidRecord(currentRecord) then
				return nil
			end
			if
				currentRecord.session
				and currentRecord.session ~= sessionToken
				and currentRecord.expires > os.time()
			then
				leaseConflict = true
				return nil
			end
			local claimedRecord = table.clone(currentRecord)
			claimedRecord.session = sessionToken
			claimedRecord.expires = os.time() + leaseSeconds
			return claimedRecord
		end
		local ok, loadedRecord = updateRecord(profileKey, claimLease, 4)
		for attempt = 1, 3 do
			if not ok or loadedRecord or not leaseConflict or shuttingDown or not player.Parent then
				break
			end
			task.wait(attempt)
			ok, loadedRecord = updateRecord(profileKey, claimLease, 2)
		end
		if not ok or not loadedRecord then
			return nil
		end
		record = loadedRecord
	end
	local session: Session = {
		key = profileKey,
		token = sessionToken,
		coins = record.coins,
		upgrades = table.clone(record.upgrades),
		revision = record.revision,
		saved = record.revision,
		leaseUntil = record.expires or math.huge,
		busy = false,
		closing = false,
		closed = false,
		saveQueued = false,
		player = player,
	}
	sessionsByPlayer[player] = session
	if shuttingDown or not player.Parent then
		Progress.close(player)
		return nil
	end
	player:SetAttribute("BakeryCoins", session.coins)
	return session
end

function Progress.current(player: Player): Session?
	local session = sessionsByPlayer[player]
	if session and not shuttingDown and not session.closing and os.time() < session.leaseUntil then
		return session
	end
	return nil
end

local function markSessionChanged(session: Session)
	session.revision += 1
	session.player:SetAttribute("BakeryCoins", session.coins)
	if isStudio or session.saveQueued then
		return
	end
	session.saveQueued = true
	task.delay(10, function()
		session.saveQueued = false
		if session.revision ~= session.saved then
			saveSession(session, false)
		end
	end)
end

function Progress.reward(player: Player, amount: number): boolean
	local session = Progress.current(player)
	if not session then
		return false
	end
	session.coins += amount
	markSessionChanged(session)
	return true
end

function Progress.purchase(player: Player, upgrade: Config.Upgrade): boolean
	local session = Progress.current(player)
	if
		not session
		or not table.find(Config.upgrades, upgrade)
		or session.upgrades[upgrade.id]
		or session.coins < upgrade.cost
		or not Config.canUnlock(upgrade, session.upgrades)
	then
		return false
	end
	session.coins -= upgrade.cost
	session.upgrades[upgrade.id] = true
	markSessionChanged(session)
	return true
end

function Progress.start()
	if isStudio then
		return
	end
	task.spawn(function()
		while not shuttingDown do
			task.wait(35)
			if shuttingDown then
				break
			end
			for _, session in sessionsByPlayer do
				task.spawn(function()
					if session.revision ~= session.saved or session.leaseUntil - os.time() < 85 then
						saveSession(session, false)
					end
				end)
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		for player in sessionsByPlayer do
			task.spawn(Progress.close, player)
		end
		local shutdownDeadline = os.clock() + 26
		while next(sessionsByPlayer) and os.clock() < shutdownDeadline do
			task.wait(0.1)
		end
	end)
end

return Progress
