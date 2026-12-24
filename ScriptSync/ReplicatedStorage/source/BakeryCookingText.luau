--!strict
local Recipes = require(script.Parent.BakeryRecipes)

export type Presentation = { name: string, instruction: string }
local presentationByMethod: { [Recipes.CookingMethod]: Presentation } = {
	bake = { name = "Baking", instruction = "Bake for %d seconds (%d before your first sale)." },
	deepFry = { name = "Deep frying", instruction = "Deep fry for %d seconds (%d before your first sale)." },
	griddle = { name = "Griddling", instruction = "Griddle for %d seconds (%d before your first sale)." },
	steam = { name = "Steaming", instruction = "Steam for %d seconds (%d before your first sale)." },
}

return table.freeze(presentationByMethod)
