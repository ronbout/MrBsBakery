--!strict
local Ingredients = require(script.Parent.BakeryIngredients)

export type Id = "Cookie" | "Cupcake" | "Donut"
export type CookingMethod = "bake" | "deepFry" | "griddle" | "steam"
export type CookingSpec = {
	method: CookingMethod,
	temperatureC: number,
	realMinutes: number,
	gameSeconds: number,
}
export type Portion = { id: Ingredients.Id, quantity: number }
export type Step = {
	action: "Chips" | "Scoop" | "Mix" | "Fill" | "Cut" | "Pipe" | "Glaze",
	equipment: string,
	instruction: string,
}
export type Finish = { step: Step, ingredients: { Portion }, name: string?, price: number?, requiredUpgrade: string? }
export type Recipe = {
	name: string,
	product: string,
	batchSize: number,
	price: number,
	ingredients: { Portion },
	prep: { Step },
	cooking: CookingSpec,
	finishes: { [string]: Finish },
}

local function ingredientPortion(ingredientId: Ingredients.Id, quantity: number): Portion
	assert(Ingredients[ingredientId] and quantity > 0, "Invalid portion for " .. ingredientId)
	assert(Ingredients[ingredientId].unit ~= "each" or quantity % 1 == 0, "Expected whole pieces of " .. ingredientId)
	return { id = ingredientId, quantity = quantity }
end

local function donutGlaze(flavor: string, ingredients: { Portion }, price: number?, requiredUpgrade: string?): Finish
	return {
		name = flavor .. " donuts",
		price = price,
		requiredUpgrade = requiredUpgrade,
		ingredients = ingredients,
		step = {
			action = "Glaze",
			equipment = "Glaze bowls",
			instruction = "Dip the rings in " .. string.lower(flavor) .. " glaze, then pick up the tray.",
		},
	}
end

local definitions: { [Id]: Recipe } = {
	Cookie = {
		name = "Chocolate-chip cookies",
		product = "cookies",
		batchSize = 3,
		price = 12,
		ingredients = {
			ingredientPortion("flour", 36),
			ingredientPortion("butter", 24),
			ingredientPortion("brownSugar", 18),
			ingredientPortion("sugar", 9),
			ingredientPortion("egg", 10),
			ingredientPortion("vanilla", 1.1),
			ingredientPortion("soda", 0.4),
			ingredientPortion("salt", 0.5),
			ingredientPortion("chips", 26),
		},
		prep = {
			{ action = "Chips", equipment = "Chip dispenser", instruction = "Add the chips to the prepared dough." },
			{ action = "Scoop", equipment = "Cookie tray", instruction = "Scoop dough into each empty circle." },
		},
		cooking = { method = "bake", temperatureC = 180, realMinutes = 12, gameSeconds = 13 },
		finishes = {},
	},
	Cupcake = {
		name = "Strawberry cupcakes",
		product = "cupcakes",
		batchSize = 3,
		price = 16,
		ingredients = {
			ingredientPortion("flour", 42),
			ingredientPortion("butter", 32),
			ingredientPortion("sugar", 36),
			ingredientPortion("egg", 30),
			ingredientPortion("milk", 19.5),
			ingredientPortion("powder", 1.5),
			ingredientPortion("salt", 0.4),
			ingredientPortion("vanilla", 1.1),
		},
		prep = {
			{ action = "Mix", equipment = "Stand mixer", instruction = "Hold the switch until the batter is smooth." },
			{ action = "Fill", equipment = "Cupcake pan", instruction = "The mixer fills the molds automatically." },
		},
		cooking = { method = "bake", temperatureC = 175, realMinutes = 18, gameSeconds = 14 },
		finishes = {
			Strawberry = {
				ingredients = { ingredientPortion("buttercream", 60) },
				step = {
					action = "Pipe",
					equipment = "Piping bag",
					instruction = "Hold over each cupcake to pipe a strawberry swirl.",
				},
			},
		},
	},
	Donut = {
		name = "Baked donuts",
		product = "donuts",
		batchSize = 3,
		price = 15,
		ingredients = {
			ingredientPortion("flour", 78),
			ingredientPortion("sugar", 22),
			ingredientPortion("butter", 14),
			ingredientPortion("milk", 25),
			ingredientPortion("egg", 18),
			ingredientPortion("powder", 2.5),
			ingredientPortion("salt", 0.7),
			ingredientPortion("vanilla", 1.1),
		},
		prep = {
			{
				action = "Cut",
				equipment = "Ring cutter",
				instruction = "Press the center of each dough round to cut the rings.",
			},
		},
		cooking = { method = "bake", temperatureC = 180, realMinutes = 10, gameSeconds = 13 },
		finishes = {
			Vanilla = donutGlaze("Vanilla", { ingredientPortion("vanillaGlaze", 36) }),
			Strawberry = donutGlaze("Strawberry", { ingredientPortion("berryGlaze", 36) }),
			Cocoa = donutGlaze(
				"Cocoa crunch",
				{ ingredientPortion("cocoaGlaze", 36), ingredientPortion("crunch", 24) },
				21,
				"Toppings"
			),
		},
	},
}

-- The existing pan models have three wells. Fail early if a definition cannot fit.
for _, recipe in definitions do
	assert(recipe.batchSize == 3 and #recipe.prep > 0, "Expected a three-piece batch with preparation steps")
	local cooking = recipe.cooking
	assert(
		cooking.temperatureC > 0 and cooking.realMinutes > 0 and cooking.gameSeconds > 0,
		"Expected positive cooking temperature and durations"
	)
	local seenIngredientIds: { [string]: boolean } = {}
	for _, portion in recipe.ingredients do
		assert(not seenIngredientIds[portion.id], "Repeated ingredient " .. portion.id)
		seenIngredientIds[portion.id] = true
	end
end

local Recipes = { definitions = definitions, firstCookGameSeconds = 8 }

function Recipes.finish(recipe: Recipe, flavor: string): Finish?
	return recipe.finishes[flavor]
end

function Recipes.title(recipe: Recipe, flavor: string): string
	local finish = Recipes.finish(recipe, flavor)
	return (finish and finish.name) or recipe.name
end

return table.freeze(Recipes)
