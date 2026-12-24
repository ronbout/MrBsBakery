--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Recipes = require(ReplicatedStorage.source.BakeryRecipes)
local CookingText = require(ReplicatedStorage.source.BakeryCookingText)
local Config = require(ReplicatedStorage.source.BakeryConfig)
local Progress = require(script.Parent.BakeryProgress)
local Cooking = require(script.Parent.BakeryCooking)
local Catalog = require(script.Parent.Equipment.Catalog)

type Installed = {
	model: Model,
	mount: string,
	label: string,
	appliance: Cooking.Appliance?,
}
export type Connections = {
	remote: RemoteEvent,
	shopPrompt: ProximityPrompt,
	createPrompt: (string, Vector3, string, Model?) -> ProximityPrompt,
	inRange: (Player, ProximityPrompt) -> boolean,
	ownerChanged: (Player?) -> (),
	equipmentChanged: () -> (),
	cancelBatch: (number) -> (),
}

local Equipment = {}
local installed: { [string]: Installed } = {}
local equipmentOwner: Player? = nil
local connections: Connections? = nil
local installedFolder: Instance? = nil

local function getTemplate(definition: Catalog.Definition): Model
	local templates = assert(ServerStorage:FindFirstChild("EquipmentTemplates"), "Missing EquipmentTemplates")
	local template = templates:FindFirstChild(definition.template)
	assert(
		template and template:IsA("Model") and template.Archivable,
		"Invalid equipment template " .. definition.template
	)
	return template
end

local function resolveInstallation(spec: Config.Installation): (Catalog.Definition, Model, CFrame, string)
	local definition = assert(Catalog[spec.typeId], "Unknown equipment type " .. spec.typeId)
	local mount = assert(Config.mounts[spec.mount], "Unknown equipment mount " .. spec.mount)
	assert(typeof(mount) == "CFrame", "Invalid mount " .. spec.mount)
	local template = getTemplate(definition)
	assert(
		type(spec.instanceId) == "string" and spec.instanceId ~= "" and spec.promptName ~= "",
		"Missing installation identity"
	)
	if spec.number then
		assert(spec.number > 0 and spec.number % 1 == 0, "Invalid equipment number for " .. spec.instanceId)
	end
	local label = definition.displayName .. (if spec.number then " " .. spec.number else "")
	return definition, template, mount, label
end

function Equipment.validate()
	for typeId, definition in Catalog do
		assert(
			typeId ~= "" and definition.displayName ~= "" and type(definition.install) == "function",
			"Invalid definition " .. typeId
		)
		getTemplate(definition)
		local cooks = next(definition.methods) ~= nil
		assert(cooks or (definition.finishing and definition.finishing ~= ""), "Missing capability for " .. typeId)
		assert(cooks == (definition.presentation ~= nil), "Inconsistent cooking metadata for " .. typeId)
		local presentation = definition.presentation
		if presentation then
			local function hasText(message: string): boolean
				return type(message) == "string" and message ~= ""
			end
			assert(
				hasText(presentation.load)
					and hasText(presentation.watch)
					and hasText(presentation.collect)
					and hasText(presentation.carry)
					and hasText(presentation.loading)
					and hasText(presentation.ready)
					and hasText(presentation.unloading)
					and hasText(presentation.busy)
					and hasText(presentation.watching),
				"Incomplete cooking messages for " .. typeId
			)
		end
		for method, supported in definition.methods do
			assert(supported and CookingText[method], "Invalid method for " .. typeId)
		end
	end
	local usedIds: { [string]: boolean } = {}
	local usedMounts: { [string]: boolean } = {}
	local labels: { [string]: boolean } = {}
	local function validateSpec(spec: Config.Installation)
		local _, _, _, label = resolveInstallation(spec)
		assert(not usedIds[spec.instanceId], "Duplicate equipment ID " .. spec.instanceId)
		assert(not usedMounts[spec.mount], "Duplicate mount " .. spec.mount)
		assert(not labels[label], "Duplicate equipment label " .. label)
		usedIds[spec.instanceId] = true
		usedMounts[spec.mount] = true
		labels[label] = true
	end
	for _, spec in Config.startingEquipment do
		validateSpec(spec)
	end
	local upgrades: { [string]: boolean } = {}
	for _, upgrade in Config.upgrades do
		assert(upgrade.id ~= "" and not upgrades[upgrade.id], "Invalid or duplicate upgrade " .. upgrade.id)
		assert(upgrade.name ~= "" and upgrade.cost > 0 and upgrade.cost % 1 == 0, "Invalid upgrade " .. upgrade.id)
		assert(Config.canUnlock(upgrade, upgrades), "Prerequisite must precede upgrade " .. upgrade.id)
		validateSpec(upgrade.installation)
		upgrades[upgrade.id] = true
	end
	for _, recipe in Recipes.definitions do
		for flavor, finish in recipe.finishes do
			if finish.requiredUpgrade then
				local requiredId = finish.requiredUpgrade
				local upgrade = assert(Config.findUpgrade(requiredId), "Unknown finish upgrade " .. requiredId)
				assert(
					Catalog[upgrade.installation.typeId].finishing == flavor,
					"Incompatible finish upgrade " .. requiredId
				)
			end
		end
	end
end

-- Factories are synchronous. Build off-world and own every created part under the clone.
function Equipment.install(spec: Config.Installation)
	local wiring = assert(connections, "Equipment has not started")
	local definition, template, mount, label = resolveInstallation(spec)
	assert(not installed[spec.instanceId], "Equipment already installed " .. spec.instanceId)
	for _, existing in installed do
		assert(
			existing.mount ~= spec.mount and existing.label ~= label,
			"Occupied mount or label for " .. spec.instanceId
		)
	end
	local model = template:Clone()
	local equipment: Installed = { model = model, mount = spec.mount, label = label }
	local ok, failure = pcall(function()
		model.Name = spec.instanceId
		model:SetAttribute("EquipmentType", spec.typeId)
		model:SetAttribute("EquipmentLabel", label)
		model:PivotTo(mount)
		local controls = definition.install(model, function(position)
			return wiring.createPrompt(spec.instanceId, position, spec.promptName or label, model)
		end)
		local presentation = definition.presentation
		if presentation then
			assert(controls and controls.prompt:IsDescendantOf(model), "Missing controls for " .. spec.instanceId)
			assert(
				controls.prompt:IsA("ProximityPrompt")
					and type(controls.load) == "function"
					and type(controls.cook) == "function"
					and type(controls.ready) == "function"
					and type(controls.unload) == "function"
					and type(controls.reset) == "function",
				"Incomplete cooking controls for " .. spec.instanceId
			)
			local appliance: Cooking.Appliance = {
				id = spec.instanceId,
				label = label,
				model = model,
				controls = controls,
				methods = definition.methods,
				text = presentation,
			}
			equipment.appliance = appliance
			Cooking.register(appliance)
		else
			assert(not controls, "Unexpected cooking controls for " .. spec.instanceId)
		end
		model.Parent = assert(installedFolder, "Missing InstalledEquipment")
	end)
	if not ok then
		if equipment.appliance then
			Cooking.unregister(equipment.appliance)
		end
		model:Destroy()
		error(tostring(failure))
	end
	installed[spec.instanceId] = equipment
end

function Equipment.remove(instanceId: string)
	local equipment = assert(installed[instanceId], "Unknown installed equipment " .. instanceId)
	local appliance = equipment.appliance
	if appliance then
		local orderId = Cooking.unregister(appliance)
		if orderId and connections then
			connections.cancelBatch(orderId)
		end
	end
	installed[instanceId] = nil
	equipment.model:Destroy()
end

-- A busy station still makes its products available to customers.
function Equipment.supports(method: Recipes.CookingMethod): boolean
	return Cooking.supports(method)
end

function Equipment.owns(upgradeId: string): boolean
	local player = equipmentOwner
	local profile = player and Progress.current(player)
	if not profile or not profile.upgrades[upgradeId] then
		return false
	end
	local upgrade = Config.findUpgrade(upgradeId)
	return upgrade ~= nil and installed[upgrade.installation.instanceId] ~= nil
end

local function clearUpgrades()
	for _, upgrade in Config.upgrades do
		local instanceId = upgrade.installation.instanceId
		if installed[instanceId] then
			Equipment.remove(instanceId)
		end
	end
end

local function tryInstall(spec: Config.Installation): boolean
	local ok, failure = pcall(Equipment.install, spec)
	if not ok then
		warn("Bakery installation failed", spec.instanceId, failure)
	end
	return ok
end

function Equipment.start(wiring: Connections)
	assert(not connections, "Bakery equipment lifecycle already started")
	Equipment.validate()
	connections = wiring
	local shopPrompt = wiring.shopPrompt
	local bakeryActionRemote = wiring.remote
	local bakery = assert(workspace:FindFirstChild("SprinkleBakery"), "Missing bakery")
	local folder = assert(bakery:FindFirstChild("InstalledEquipment"), "Missing InstalledEquipment")
	installedFolder = folder
	for _, preview in folder:GetChildren() do
		if preview:GetAttribute("EditorPreview") then
			preview:Destroy()
		end
	end
	for _, spec in Config.startingEquipment do
		Equipment.install(spec)
	end
	shopPrompt.ActionText = "Shop upgrades"

	local function replicateUpgrades(player: Player, profile: Progress.Session)
		player:SetAttribute("BakeryUpgrades", HttpService:JSONEncode(profile.upgrades))
	end

	local function activateKitchen(player: Player, profile: Progress.Session)
		if equipmentOwner or player.Parent ~= Players then
			return
		end

		for _, upgrade in Config.upgrades do
			if
				profile.upgrades[upgrade.id]
				and (not Config.canUnlock(upgrade, profile.upgrades) or not tryInstall(upgrade.installation))
			then
				clearUpgrades()
				player:Kick("Your bakery equipment could not be restored. Please rejoin in a moment.")
				return
			end
		end
		equipmentOwner = player
		shopPrompt.Enabled = true
		wiring.ownerChanged(player)
	end

	local function canShop(player: Player): boolean
		return player == equipmentOwner
			and shopPrompt.Enabled
			and Progress.current(player) ~= nil
			and wiring.inRange(player, shopPrompt)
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

		local profile = Progress.current(player)
		if not profile or profile.upgrades[upgradeId] then
			return
		end
		local upgrade = Config.findUpgrade(upgradeId)
		if not upgrade then
			return
		end
		if profile.coins < upgrade.cost or not Config.canUnlock(upgrade, profile.upgrades) then
			return
		end
		if not tryInstall(upgrade.installation) then
			return
		end
		if not Progress.purchase(player, upgrade) then
			Equipment.remove(upgrade.installation.instanceId)
			return
		end
		replicateUpgrades(player, profile)
		wiring.equipmentChanged()
		bakeryActionRemote:FireClient(player, "Bought", upgrade.name)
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
			wiring.ownerChanged(nil)
			clearUpgrades()
			wiring.equipmentChanged()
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
