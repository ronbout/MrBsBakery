--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local sharedSource = ReplicatedStorage:WaitForChild("source")
local Recipes = require(sharedSource:WaitForChild("BakeryRecipes"))
local CookingText = require(sharedSource:WaitForChild("BakeryCookingText"))
local Ingredients = require(sharedSource:WaitForChild("BakeryIngredients"))

local berry = Color3.fromRGB(116, 41, 64)
local teal = Color3.fromRGB(37, 96, 84)
local cream = Color3.fromRGB(255, 243, 224)
local ink = Color3.fromRGB(69, 39, 47)

local function addCorner(parent: GuiObject, radius: number)
	local shape = Instance.new("UICorner")
	shape.CornerRadius = UDim.new(0, radius)
	shape.Parent = parent
end

local function createLabel(parent: Instance, name: string, value: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = value
	label.Parent = parent
	return label
end

local function createColumn(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Parent = parent
	local columnLayout = Instance.new("UIListLayout")
	columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
	columnLayout.Padding = UDim.new(0, 4)
	columnLayout.Parent = frame
	return frame
end

local function addLine(parent: Frame, value: string, isHeading: boolean): TextLabel
	local lineLabel =
		createLabel(parent, if isHeading then "Heading" else "Instruction", value, 14, if isHeading then teal else ink)
	lineLabel.Size = UDim2.new(1, 0, 0, if isHeading then 23 else 18)
	lineLabel.AutomaticSize = Enum.AutomaticSize.Y
	lineLabel.TextWrapped = true
	lineLabel.LayoutOrder = #parent:GetChildren()
	if isHeading then
		lineLabel.Font = Enum.Font.GothamBold
	end
	return lineLabel
end

local function addIngredientRows(parent: Frame, portions: { Recipes.Portion })
	for _, portion in portions do
		local ingredient = Ingredients[portion.id]
		local ingredientLabel = addLine(parent, ingredient.name, false)
		ingredientLabel.Name = portion.id
		ingredientLabel.Size = UDim2.new(1, -58, 0, 19)
		local quantityLabel =
			createLabel(ingredientLabel, "Amount", tostring(portion.quantity) .. " " .. ingredient.unit, 14, berry)
		quantityLabel.Font = Enum.Font.GothamBold
		quantityLabel.TextXAlignment = Enum.TextXAlignment.Right
		quantityLabel.Position = UDim2.fromScale(1, 0)
		quantityLabel.Size = UDim2.fromOffset(58, 19)
	end
end

local function addMethodStep(parent: Frame, step: Recipes.Step)
	addLine(parent, step.equipment, true)
	addLine(parent, step.instruction, false)
end

local RecipeCard = {}

function RecipeCard.new(playerGui: PlayerGui)
	local recipeBookGui = Instance.new("ScreenGui")
	recipeBookGui.Name = "BakeryRecipeBook"
	recipeBookGui.ResetOnSpawn = false
	recipeBookGui.DisplayOrder = 20
	recipeBookGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	recipeBookGui.Enabled = false
	recipeBookGui.Parent = playerGui

	local dismissBackdrop = Instance.new("TextButton")
	dismissBackdrop.Name = "Dismiss"
	dismissBackdrop.Text = ""
	dismissBackdrop.Size = UDim2.fromScale(1, 1)
	dismissBackdrop.BackgroundColor3 = ink
	dismissBackdrop.BackgroundTransparency = 0.42
	dismissBackdrop.AutoButtonColor = false
	dismissBackdrop.Parent = recipeBookGui

	local recipePanel = Instance.new("Frame")
	recipePanel.Name = "RecipeCard"
	recipePanel.Active = true
	recipePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	recipePanel.Position = UDim2.fromScale(0.5, 0.5)
	recipePanel.Size = UDim2.new(1, -18, 1, -16)
	recipePanel.BackgroundColor3 = cream
	recipePanel.Parent = recipeBookGui
	addCorner(recipePanel, 19)
	local cardSizeLimit = Instance.new("UISizeConstraint")
	cardSizeLimit.MaxSize = Vector2.new(648, 396)
	cardSizeLimit.Parent = recipePanel

	local recipeTitleLabel = createLabel(recipePanel, "Title", "", 23, berry)
	recipeTitleLabel.Font = Enum.Font.FredokaOne
	recipeTitleLabel.Position = UDim2.fromOffset(19, 10)
	recipeTitleLabel.Size = UDim2.new(1, -108, 0, 31)
	recipeTitleLabel.TextScaled = true
	local titleSizeLimit = Instance.new("UITextSizeConstraint")
	titleSizeLimit.MaxTextSize = 24
	titleSizeLimit.Parent = recipeTitleLabel
	local yieldLabel = createLabel(recipePanel, "Yield", "", 13, teal)
	yieldLabel.Position = UDim2.fromOffset(20, 41)
	yieldLabel.Size = UDim2.new(1, -40, 0, 20)
	yieldLabel.Font = Enum.Font.GothamBold

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "Close"
	closeButton.Text = "Close"
	closeButton.TextColor3 = cream
	closeButton.BackgroundColor3 = berry
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextSize = 14
	closeButton.Size = UDim2.fromOffset(68, 37)
	closeButton.Position = UDim2.new(1, -83, 0, 14)
	closeButton.Parent = recipePanel
	addCorner(closeButton, 14)

	local directionsScroll = Instance.new("ScrollingFrame")
	directionsScroll.Name = "Directions"
	directionsScroll.BackgroundTransparency = 1
	directionsScroll.BorderSizePixel = 0
	directionsScroll.Position = UDim2.fromOffset(19, 70)
	directionsScroll.Size = UDim2.new(1, -32, 1, -84)
	directionsScroll.ScrollBarThickness = 4
	directionsScroll.ScrollBarImageColor3 = berry
	directionsScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	directionsScroll.CanvasSize = UDim2.new()
	directionsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	directionsScroll.Parent = recipePanel
	local ingredientsColumn = createColumn(directionsScroll, "Ingredients")
	local methodColumn = createColumn(directionsScroll, "Method")
	local function layout()
		local useTwoColumns = directionsScroll.AbsoluteSize.X >= 520
		ingredientsColumn.Size = if useTwoColumns then UDim2.new(0.44, -10, 0, 0) else UDim2.new(1, -10, 0, 0)
		methodColumn.Size = if useTwoColumns then UDim2.new(0.56, -22, 0, 0) else UDim2.new(1, -10, 0, 0)
		methodColumn.Position = if useTwoColumns
			then UDim2.new(0.44, 12, 0, 0)
			else UDim2.fromOffset(0, ingredientsColumn.AbsoluteSize.Y + 14)
	end
	directionsScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	ingredientsColumn:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local displayedOrderId: number? = nil
	local function dismiss()
		displayedOrderId = nil
		recipeBookGui.Enabled = false
	end
	dismissBackdrop.Activated:Connect(dismiss)
	closeButton.Activated:Connect(dismiss)

	local function open(orderId: number, recipeId: Recipes.Id, flavor: string)
		local recipe = Recipes.definitions[recipeId]
		local finish = Recipes.finish(recipe, flavor)
		for _, frame in { ingredientsColumn, methodColumn } do
			for _, child in frame:GetChildren() do
				if child:IsA("TextLabel") then
					child:Destroy()
				end
			end
		end
		recipeTitleLabel.Text = Recipes.title(recipe, flavor)
		yieldLabel.Text = string.format("Makes %d %s", recipe.batchSize, recipe.product)
		addLine(ingredientsColumn, "Pantry", true)
		addIngredientRows(ingredientsColumn, recipe.ingredients)
		if finish then
			addLine(ingredientsColumn, "Finishing station", true)
			addIngredientRows(ingredientsColumn, finish.ingredients)
		end
		addLine(methodColumn, "Collect the batch at the pantry.", false)
		for _, step in recipe.prep do
			addMethodStep(methodColumn, step)
		end
		local cooking = recipe.cooking
		local methodText = CookingText[cooking.method]
		addLine(methodColumn, string.format("%s  ·  %d °C", methodText.equipment, cooking.temperatureC), true)
		addLine(
			methodColumn,
			string.format(methodText.instruction, cooking.gameSeconds, Recipes.firstCookGameSeconds),
			false
		)
		if finish then
			addMethodStep(methodColumn, finish.step)
		end
		addLine(methodColumn, "Serve at the pickup counter.", false)
		displayedOrderId = orderId
		recipeBookGui.Enabled = true
		layout()
		directionsScroll.CanvasPosition = Vector2.zero
	end
	return {
		open = open,
		dismiss = dismiss,
		orderId = function(): number?
			return displayedOrderId
		end,
	}
end

return RecipeCard
