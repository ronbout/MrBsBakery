--!strict
local glazes: { [string]: { position: Vector3, color: Color3 } } = {
	Strawberry = { position = Vector3.new(13.67, 3.74, -13.24), color = Color3.fromRGB(234, 132, 162) },
	Vanilla = { position = Vector3.new(14.94, 3.74, -13.24), color = Color3.fromRGB(255, 228, 174) },
	Cocoa = { position = Vector3.new(12.4, 3.74, -13.24), color = Color3.fromRGB(133, 77, 57) },
}

export type Installation = {
	typeId: string,
	instanceId: string,
	mount: string,
	number: number?,
	promptName: string?,
}

export type Upgrade = {
	id: string,
	name: string,
	cost: number,
	detail: string,
	requires: { string },
	installation: Installation,
}

local mounts: { [string]: CFrame } = {
	backWall = CFrame.new(4.8, 0, -13.67),
	sideWall = CFrame.new(23.1, 0, -4.9) * CFrame.Angles(0, -math.pi / 2, 0),
	cocoaBowl = CFrame.new(glazes.Cocoa.position),
}

local equipmentNames = { Oven = "Oven", ToppingStation = "Topping station" }
local secondOvenName = "Second oven"

local startingEquipment: { Installation } = {
	{ typeId = "Oven", instanceId = "Oven1", mount = "backWall", number = 1, promptName = equipmentNames.Oven },
}

local upgrades: { Upgrade } = {
	{
		id = "Oven",
		name = secondOvenName,
		cost = 40,
		detail = "Bake two trays at the same time.",
		requires = {},
		installation = {
			typeId = "Oven",
			instanceId = "Oven2",
			mount = "sideWall",
			number = 2,
			promptName = secondOvenName,
		},
	},
	{
		id = "Toppings",
		name = equipmentNames.ToppingStation,
		cost = 33,
		detail = "Unlock cocoa crunch donut orders.",
		requires = {},
		installation = { typeId = "ToppingStation", instanceId = "Toppings", mount = "cocoaBowl" },
	},
}

local Config = {
	name = "Mr. B's Bakery",
	mounts = mounts,
	equipmentNames = equipmentNames,
	startingEquipment = startingEquipment,
	shopPosition = Vector3.new(21.4, 3.45, 7.2),
	mixerBowl = Vector3.new(-9.7, 4.02, -13.25),
	mixerSwitch = Vector3.new(-10.03, 5.05, -12.81),
	chipOutlet = Vector3.new(-6.9, 4.58, -13.31),
	glazes = glazes,
	upgrades = upgrades,
}

function Config.findUpgrade(upgradeId: string): Upgrade?
	for _, upgrade in Config.upgrades do
		if upgrade.id == upgradeId then
			return upgrade
		end
	end
	return nil
end

function Config.canUnlock(upgrade: Upgrade, owned: { [string]: boolean }): boolean
	for _, requiredId in upgrade.requires do
		if not owned[requiredId] then
			return false
		end
	end
	return true
end

return Config
