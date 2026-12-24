--!strict
local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)
local Cooking = require(script.Parent.Parent.BakeryCooking)
local Oven = require(script.Parent.BakeryOven)
local ToppingStation = require(script.Parent.ToppingStation)

export type Definition = {
	displayName: string,
	template: string,
	methods: Cooking.Methods,
	presentation: Cooking.Presentation?,
	finishing: string?,
	install: (Model, (Vector3) -> ProximityPrompt) -> Cooking.Controls?,
}

-- Keys identify equipment types, never physical instances or purchases.
local catalog: { [string]: Definition } = {
	Oven = {
		displayName = Config.equipmentNames.Oven,
		template = "BakeOven",
		methods = { bake = true },
		install = Oven.install,
		presentation = {
			load = "Load oven",
			watch = "Watch bake",
			collect = "Pull tray",
			carry = "Load the oven",
			loading = "Loading the oven",
			ready = "Pull the baked tray",
			unloading = "Pulling the tray",
			busy = "Tray ready · oven occupied",
			watching = "Watch the oven",
		},
	},
	ToppingStation = {
		displayName = Config.equipmentNames.ToppingStation,
		template = "ToppingStation",
		methods = {},
		finishing = "Cocoa",
		install = ToppingStation.install,
	},
}

return catalog
