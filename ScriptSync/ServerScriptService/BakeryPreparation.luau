--!strict
local Recipes = require(game:GetService("ReplicatedStorage").source.BakeryRecipes)

local Ingredients = require(game:GetService("ReplicatedStorage").source.BakeryIngredients)

-- Each key identifies both the ingredient and its canonical unit.
type IngredientAmounts = { [Ingredients.Id]: number }
export type State = {
	collected: IngredientAmounts,
	processed: IngredientAmounts,
	cooked: number,
	cookedMethod: Recipes.CookingMethod?,
	finish: IngredientAmounts,
}

local Preparation = {}

function Preparation.new(): State
	return { collected = {}, processed = {}, cooked = 0, finish = {} }
end

local function matchesQuantities(actualAmounts: IngredientAmounts, requiredPortions: { Recipes.Portion }): boolean
	for _, portion in requiredPortions do
		local amount = actualAmounts[portion.id]
		if amount ~= portion.quantity then
			return false
		end
		if Ingredients[portion.id].unit == "each" and amount % 1 ~= 0 then
			return false
		end
	end
	return true
end

function Preparation.collect(state: State, recipe: Recipes.Recipe)
	for _, portion in recipe.ingredients do
		state.collected[portion.id] = portion.quantity
	end
end

function Preparation.stocked(state: State, recipe: Recipes.Recipe): boolean
	return matchesQuantities(state.collected, recipe.ingredients)
end

-- A partial tray accounts for the fraction of the batch that has been portioned.
function Preparation.portion(state: State, recipe: Recipes.Recipe, portionCount: number)
	local batchFraction = portionCount / recipe.batchSize
	for ingredientId, quantity in state.collected do
		state.processed[ingredientId] = quantity * batchFraction
	end
end

function Preparation.canCook(state: State, recipe: Recipes.Recipe, method: Recipes.CookingMethod): boolean
	return recipe.cooking.method == method
		and Preparation.stocked(state, recipe)
		and matchesQuantities(state.processed, recipe.ingredients)
end

-- The finishing bench supplies the topping. A redip replaces the previous coating.
function Preparation.coat(state: State, finish: Recipes.Finish, coatingFraction: number)
	table.clear(state.finish)
	for _, portion in finish.ingredients do
		state.finish[portion.id] = portion.quantity * coatingFraction
	end
end

function Preparation.complete(state: State, recipe: Recipes.Recipe, flavor: string): boolean
	local cookedMethod = state.cookedMethod
	if not cookedMethod or state.cooked ~= recipe.batchSize or not Preparation.canCook(state, recipe, cookedMethod) then
		return false
	end
	local finish = Recipes.finish(recipe, flavor)
	if finish then
		return matchesQuantities(state.finish, finish.ingredients)
	end
	return next(recipe.finishes) == nil
end

return Preparation
