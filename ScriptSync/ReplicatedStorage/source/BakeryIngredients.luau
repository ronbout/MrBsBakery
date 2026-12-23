--!strict
export type Unit = "g" | "ml" | "each"
export type Kind = "Flour" | "Fat" | "Sweetener" | "Liquid" | "Binder" | "Leavener" | "Flavor" | "Inclusion" | "Finish"
export type Ingredient = { read name: string, read kind: Kind, read unit: Unit }
local function ingredient(name: string, kind: Kind, unit: Unit): Ingredient
	return table.freeze({ name = name, kind = kind, unit = unit } :: Ingredient)
end

-- Keys are stable identifiers. Quantities are always expressed in the ingredient's unit.
local ingredients = {
	flour = ingredient("All-purpose flour", "Flour", "g"),
	butter = ingredient("Unsalted butter", "Fat", "g"),
	sugar = ingredient("Granulated sugar", "Sweetener", "g"),
	brownSugar = ingredient("Brown sugar", "Sweetener", "g"),
	egg = ingredient("Beaten egg", "Binder", "g"),
	milk = ingredient("Whole milk", "Liquid", "ml"),
	vanilla = ingredient("Vanilla extract", "Flavor", "ml"),
	salt = ingredient("Fine salt", "Flavor", "g"),
	soda = ingredient("Baking soda", "Leavener", "g"),
	powder = ingredient("Baking powder", "Leavener", "g"),
	chips = ingredient("Chocolate chips", "Inclusion", "g"),
	buttercream = ingredient("Strawberry buttercream", "Finish", "g"),
	vanillaGlaze = ingredient("Vanilla glaze", "Finish", "g"),
	berryGlaze = ingredient("Strawberry glaze", "Finish", "g"),
	cocoaGlaze = ingredient("Cocoa glaze", "Finish", "g"),
	crunch = ingredient("Chocolate crunch pieces", "Inclusion", "each"),
}
export type Id = keyof<typeof(ingredients)>
local catalog: { [Id]: Ingredient } = ingredients
return table.freeze(catalog)
