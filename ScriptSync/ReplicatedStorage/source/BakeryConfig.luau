--!strict
local glazes: { [string]: { position: Vector3, color: Color3 } } = {
	Strawberry = { position = Vector3.new(13.67, 3.74, -13.24), color = Color3.fromRGB(234, 132, 162) },
	Vanilla = { position = Vector3.new(14.94, 3.74, -13.24), color = Color3.fromRGB(255, 228, 174) },
	Cocoa = { position = Vector3.new(12.4, 3.74, -13.24), color = Color3.fromRGB(133, 77, 57) },
}

local Config = {
	name = "Mr. B's Bakery",
	secondOvenTransform = CFrame.new(23.1, 0, -4.9) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-4.8, 0, 13.67),
	shopPosition = Vector3.new(21.4, 3.45, 7.2),
	mixerBowl = Vector3.new(-9.7, 4.02, -13.25),
	mixerSwitch = Vector3.new(-10.03, 5.05, -12.81),
	chipOutlet = Vector3.new(-6.9, 4.58, -13.31),
	glazes = glazes,
	upgrades = {
		{ id = "Oven", name = "Second oven", cost = 40, detail = "Bake two trays at the same time." },
		{ id = "Toppings", name = "Topping station", cost = 33, detail = "Unlock cocoa crunch donut orders." },
	},
}

return Config
