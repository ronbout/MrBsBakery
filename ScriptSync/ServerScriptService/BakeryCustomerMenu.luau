--!strict
local Recipes = require(game:GetService("ReplicatedStorage").source.BakeryRecipes)

export type Product = { recipe: Recipes.Id, flavor: string }
export type Submit = (Product) -> boolean
type SupportsCookingMethod = (Recipes.CookingMethod) -> boolean
type OwnsUpgrade = (string) -> boolean

local CustomerMenu = {}
local menuRandom = Random.new()

function CustomerMenu.available(
	product: Product,
	ownsUpgrade: OwnsUpgrade,
	supportsMethod: SupportsCookingMethod
): boolean
	local recipe = Recipes.definitions[product.recipe]
	if not recipe or not supportsMethod(recipe.cooking.method) then
		return false
	end
	if next(recipe.finishes) == nil then
		return product.flavor == ""
	end
	local finish = recipe.finishes[product.flavor]
	if not finish then
		return false
	end
	local requiredUpgrade = finish.requiredUpgrade
	return not requiredUpgrade or ownsUpgrade(requiredUpgrade)
end

function CustomerMenu.products(ownsUpgrade: OwnsUpgrade, supportsMethod: SupportsCookingMethod): { Product }
	local availableProducts: { Product } = {}
	for recipeId, recipe in Recipes.definitions do
		if next(recipe.finishes) == nil then
			local product: Product = { recipe = recipeId, flavor = "" }
			if CustomerMenu.available(product, ownsUpgrade, supportsMethod) then
				table.insert(availableProducts, product)
			end
		else
			for flavor in recipe.finishes do
				local product: Product = { recipe = recipeId, flavor = flavor }
				if CustomerMenu.available(product, ownsUpgrade, supportsMethod) then
					table.insert(availableProducts, product)
				end
			end
		end
	end
	return availableProducts
end

-- The customer chooses a product. Only the receiving counter can create an order.
function CustomerMenu.requestNpcOrder(
	ownsUpgrade: OwnsUpgrade,
	supportsMethod: SupportsCookingMethod,
	submitOrder: Submit
): boolean
	local availableProducts = CustomerMenu.products(ownsUpgrade, supportsMethod)
	if #availableProducts == 0 then
		return false
	end
	return submitOrder(availableProducts[menuRandom:NextInteger(1, #availableProducts)])
end

return CustomerMenu
