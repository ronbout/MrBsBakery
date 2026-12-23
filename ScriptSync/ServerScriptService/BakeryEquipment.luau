--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Recipes = require(ReplicatedStorage.source.BakeryRecipes)
local Config = require(ReplicatedStorage.source.BakeryConfig)
local Progress = require(script.Parent.BakeryProgress)
local Tray = require(script.Parent.CookieVisuals)
local Cooking = require(script.Parent.BakeryCooking)
local bakery = workspace:WaitForChild("SprinkleBakery")
local installedEquipment = Instance.new("Folder")
installedEquipment.Name = "InstalledEquipment"
installedEquipment.Parent = bakery

local Equipment = {}
type UpgradeCleanup = () -> ()
local upgradeInstallers: { [string]: () -> UpgradeCleanup } = {}
local upgradeCleanups: { UpgradeCleanup } = {}

function Equipment.addUpgrade(upgradeId: string, installUpgrade: () -> UpgradeCleanup)
	assert(not upgradeInstallers[upgradeId], "Duplicate upgrade " .. upgradeId)
	upgradeInstallers[upgradeId] = installUpgrade
end

function Equipment.mounts(): Folder
	return installedEquipment
end
local equipmentOwner: Player? = nil
local shopStarted = false

local function createInstalledPart(name: string, size: Vector3, position: Vector3, color: Color3): Part
	return Tray.part(name, installedEquipment, size, color, CFrame.new(position), nil)
end

local function installUpgradeById(upgradeId: string)
	local upgradeInstaller = upgradeInstallers[upgradeId]
	if upgradeInstaller then
		table.insert(upgradeCleanups, upgradeInstaller())
	elseif upgradeId == "Toppings" then
		local cocoaBowlPosition = Config.glazes.Cocoa.position
		Tray.part(
			"CocoaBowl",
			installedEquipment,
			Vector3.new(0.36, 0.98, 0.98),
			Color3.fromRGB(135, 57, 79),
			CFrame.new(cocoaBowlPosition - Vector3.new(0, 0.17, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Enum.PartType.Cylinder
		)
		Tray.part(
			"CocoaGlaze",
			installedEquipment,
			Vector3.new(0.08, 0.86, 0.86),
			Config.glazes.Cocoa.color,
			CFrame.new(cocoaBowlPosition) * CFrame.Angles(0, 0, math.pi / 2),
			Enum.PartType.Cylinder
		)
		createInstalledPart(
			"CocoaCrunchBin",
			Vector3.new(0.77, 0.47, 0.69),
			cocoaBowlPosition + Vector3.new(0, 0.02, -0.82),
			Color3.fromRGB(151, 95, 67)
		)
	end
end

-- A busy station still makes its products available to customers.
function Equipment.supports(method: Recipes.CookingMethod): boolean
	return Cooking.supports(method)
end

function Equipment.owns(upgradeId: string): boolean
	local player = equipmentOwner
	local profile = player and Progress.current(player)
	return profile ~= nil and profile.upgrades[upgradeId] == true
end

function Equipment.start(
	bakeryActionRemote: RemoteEvent,
	shopPrompt: ProximityPrompt,
	isWithinPromptRange: (Player, ProximityPrompt) -> boolean,
	ownerChanged: (Player?) -> (),
	equipmentChanged: () -> ()
)
	assert(not shopStarted, "Bakery equipment lifecycle already started")
	shopStarted = true
	shopPrompt.ActionText = "Shop upgrades"

	local function replicateUpgrades(player: Player, profile: Progress.Session)
		player:SetAttribute("BakeryUpgrades", HttpService:JSONEncode(profile.upgrades))
	end

	local function activateKitchen(player: Player, profile: Progress.Session)
		if equipmentOwner or player.Parent ~= Players then
			return
		end
		for _, upgrade in Config.upgrades do
			if profile.upgrades[upgrade.id] then
				installUpgradeById(upgrade.id)
			end
		end
		equipmentOwner = player
		shopPrompt.Enabled = true
		ownerChanged(player)
	end

	local function canShop(player: Player): boolean
		return player == equipmentOwner
			and shopPrompt.Enabled
			and Progress.current(player) ~= nil
			and isWithinPromptRange(player, shopPrompt)
	end

	shopPrompt.Triggered:Connect(function(player)
		if canShop(player) then
			bakeryActionRemote:FireClient(player, "Shop")
		end
	end)

	bakeryActionRemote.OnServerEvent:Connect(function(player, orderId, action, upgradeId)
		if orderId ~= 0 or action ~= "Buy" or typeof(upgradeId) ~= "string" or not canShop(player) then
			return
		end
		for _, upgrade in Config.upgrades do
			if upgrade.id == upgradeId and Progress.purchase(player, upgradeId, upgrade.cost) then
				installUpgradeById(upgradeId)
				local profile = Progress.current(player)
				if profile then
					replicateUpgrades(player, profile)
				end
				equipmentChanged()
				bakeryActionRemote:FireClient(player, "Bought", upgrade.name)
				return
			end
		end
	end)

	local function loadPlayer(player: Player)
		local profile = Progress.open(player)
		if player.Parent ~= Players then
			return
		end
		if not profile then
			player:Kick("Your bakery progress could not be opened. Please rejoin in a moment.")
			return
		end
		replicateUpgrades(player, profile)
		activateKitchen(player, profile)
	end

	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(function(player)
		if player == equipmentOwner then
			equipmentOwner = nil
			shopPrompt.Enabled = false
			ownerChanged(nil)
			for _, removeUpgrade in upgradeCleanups do
				removeUpgrade()
			end
			table.clear(upgradeCleanups)
			installedEquipment:ClearAllChildren()
			equipmentChanged()
			for _, waitingPlayer in Players:GetPlayers() do
				local profile = if waitingPlayer ~= player then Progress.current(waitingPlayer) else nil
				if profile then
					activateKitchen(waitingPlayer, profile)
					break
				end
			end
		end
		task.spawn(Progress.close, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
end

return Equipment
