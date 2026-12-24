--!strict
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local bakeryActionRemote = ReplicatedStorage:WaitForChild("BakeryAction") :: RemoteEvent
local Config = require(ReplicatedStorage:WaitForChild("source"):WaitForChild("BakeryConfig"))
local Recipes = require(ReplicatedStorage:WaitForChild("source"):WaitForChild("BakeryRecipes"))
local CookingText = require(ReplicatedStorage:WaitForChild("source"):WaitForChild("BakeryCookingText"))
local RecipeCard = require(script.Parent:WaitForChild("BakeryRecipeCard"))
local cream = Color3.fromRGB(255, 243, 224)
local berry = Color3.fromRGB(116, 41, 64)
local pink = Color3.fromRGB(240, 174, 188)
local mint = Color3.fromRGB(185, 222, 196)
local shade = Color3.fromRGB(69, 39, 47)
local function createScreenGui(name: string, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function addCorners(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function createPanel(name: string, parent: Instance, size: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	addCorners(frame, 14)
	return frame
end

local function createLabel(
	name: string,
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	fontSize: number
): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.Size = size
	item.Position = pos
	item.BackgroundTransparency = 1
	item.TextColor3 = color
	item.Font = Enum.Font.GothamBold
	item.TextSize = fontSize
	item.Parent = parent
	return item
end

local function createButton(name: string, parent: Instance, size: UDim2, color: Color3, ink: Color3): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.Size = size
	item.Text = name
	item.Font = Enum.Font.GothamBold
	item.TextSize = 16
	item.TextColor3 = ink
	item.BackgroundColor3 = color
	item.Parent = parent
	addCorners(item, 12)
	return item
end

local orderHUD = createScreenGui("BakeryOrderHUD", Enum.ScreenInsets.CoreUISafeInsets)
local stationTargetsGui = createScreenGui("PastryWells", Enum.ScreenInsets.DeviceSafeInsets)
stationTargetsGui.Enabled = false
local recipeCard = RecipeCard.new(player:WaitForChild("PlayerGui") :: PlayerGui)

type OrderSnapshot = {
	id: number,
	slot: number,
	recipe: Recipes.Id,
	flavor: string,
	name: string,
	phase: string,
	step: string,
	glaze: string?,
	endsAt: number,
	duration: number,
	filled: { boolean },
	count: number,
	frost: { number },
	equipment: string?,
	equipmentInstruction: string?,
	watching: string?,
	selected: boolean?,
	stocked: boolean?,
	mixProgress: number?,
}
type OrderTicket = {
	frame: Frame,
	productNameLabel: TextLabel,
	statusLabel: TextLabel,
	cookMeter: Frame,
	cookFill: Frame,
	productIcons: { [string]: Frame },
	donutIcing: Frame,
	selectionCheck: Frame,
	selectionOutline: UIStroke,
	selectButton: TextButton,
	recipeButton: TextButton,
	scale: UIScale,
}
local ordersBySlot: { [number]: OrderSnapshot } = {}
local waitingSlots: { boolean } = { false, false }
local orderTickets: { OrderTicket } = {}
local teal = Color3.fromRGB(34, 106, 91)
local paper = Color3.fromRGB(255, 249, 235)
local blush = Color3.fromRGB(255, 218, 221)
local ticketWidth, waitingWidth, ticketHeight = 304, 246, 66

-- Small illustrations made of solid shapes keep the HUD independent of external assets.
local function addDetail(
	parent: GuiObject,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	radius: number
): Frame
	local piece = Instance.new("Frame")
	piece.Name = "Detail"
	piece.Position = UDim2.fromOffset(x, y)
	piece.Size = UDim2.fromOffset(w, h)
	piece.BackgroundColor3 = color
	piece.BorderSizePixel = 0
	piece.Parent = parent
	addCorners(piece, radius)
	return piece
end

local function createTicketArt(ticketFrame: Frame)
	local productIcons: { [string]: Frame } = {}
	local function createIconPlate(name: string, color: Color3): Frame
		local disc = addDetail(ticketFrame, 10, 12, 42, 42, color, 21)
		disc.Name = name
		disc.Visible = false
		productIcons[name] = disc
		return disc
	end
	local gold = Color3.fromRGB(250, 190, 99)
	local crust = Color3.fromRGB(184, 99, 48)
	local chocolate = Color3.fromRGB(104, 52, 37)
	local icingPink = Color3.fromRGB(239, 103, 143)
	local cookieIcon = createIconPlate("Cookie", Color3.fromRGB(255, 230, 187))
	addDetail(cookieIcon, 4, 5, 34, 34, crust, 17)
	addDetail(cookieIcon, 5, 4, 32, 31, gold, 16)
	for _, chipPosition in
		{
			Vector2.new(11, 12),
			Vector2.new(23, 8),
			Vector2.new(18, 20),
			Vector2.new(28, 18),
			Vector2.new(10, 25),
			Vector2.new(24, 28),
		}
	do
		addDetail(cookieIcon, chipPosition.X, chipPosition.Y, 5, 5, chocolate, 2).Rotation = chipPosition.X * 3
	end
	local cupcakeIcon = createIconPlate("Cupcake", blush)
	addDetail(cupcakeIcon, 10, 20, 23, 17, berry, 5)
	for x = 13, 28, 5 do
		addDetail(cupcakeIcon, x, 24, 2, 10, pink, 1)
	end
	addDetail(cupcakeIcon, 6, 17, 31, 9, crust, 5)
	addDetail(cupcakeIcon, 6, 14, 31, 9, icingPink, 5)
	addDetail(cupcakeIcon, 9, 9, 25, 9, pink, 5)
	addDetail(cupcakeIcon, 14, 5, 15, 8, paper, 5)
	addDetail(cupcakeIcon, 19, 2, 6, 6, berry, 3)
	local donutIcon = createIconPlate("Donut", Color3.fromRGB(253, 226, 203))
	addDetail(donutIcon, 4, 5, 34, 34, crust, 17)
	addDetail(donutIcon, 4, 3, 34, 33, gold, 17)
	local donutIcing = addDetail(donutIcon, 5, 3, 32, 30, icingPink, 16)
	for i = 1, 8 do
		local sprinkleAngle = i * math.pi / 4
		addDetail(
			donutIcing,
			14 + 11 * math.cos(sprinkleAngle),
			14 + 10 * math.sin(sprinkleAngle),
			4,
			2,
			if i % 2 == 0 then mint else gold,
			1
		).Rotation = i
			* 65
	end
	addDetail(donutIcon, 15, 13, 12, 12, crust, 6)
	addDetail(donutIcon, 16, 16, 10, 9, donutIcon.BackgroundColor3, 5)
	local bellIcon = createIconPlate("Waiting", Color3.fromRGB(255, 229, 189))
	addDetail(bellIcon, 18, 6, 6, 6, berry, 3)
	addDetail(bellIcon, 8, 10, 26, 22, crust, 13)
	addDetail(bellIcon, 8, 10, 25, 20, gold, 12)
	addDetail(bellIcon, 13, 14, 4, 8, paper, 2).Rotation = 28
	addDetail(bellIcon, 5, 27, 32, 4, berry, 2)
	addDetail(bellIcon, 9, 32, 24, 2, crust, 1)
	local selectionCheck = addDetail(ticketFrame, 35, 38, 20, 20, teal, 10)
	selectionCheck.Name = "Selected"
	addDetail(selectionCheck, 4, 10, 7, 3, paper, 2).Rotation = 44
	addDetail(selectionCheck, 8, 8, 10, 3, paper, 2).Rotation = -48
	return productIcons, donutIcing, selectionCheck
end

for counterSlot = 1, 2 do
	local ticketFrame =
		createPanel("Ticket" .. counterSlot, orderHUD, UDim2.fromOffset(ticketWidth, ticketHeight), paper)
	ticketFrame.AnchorPoint = Vector2.new(0.5, 0)
	local ticketScale = Instance.new("UIScale")
	ticketScale.Parent = ticketFrame
	local productIcons, donutIcing, selectionCheck = createTicketArt(ticketFrame)
	local productNameLabel =
		createLabel("Recipe", ticketFrame, UDim2.fromOffset(178, 23), UDim2.fromOffset(61, 6), berry, 18)
	productNameLabel.Font = Enum.Font.FredokaOne
	productNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	productNameLabel.TextScaled = true
	local titleSizeLimit = Instance.new("UITextSizeConstraint")
	titleSizeLimit.MaxTextSize = 19
	titleSizeLimit.Parent = productNameLabel
	local statusLabel =
		createLabel("Stage", ticketFrame, UDim2.fromOffset(176, 32), UDim2.fromOffset(61, 26), shade, 14)
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextYAlignment = Enum.TextYAlignment.Center
	statusLabel.TextWrapped = true
	local cookMeter = createPanel("CookMeter", ticketFrame, UDim2.fromOffset(169, 5), blush)
	cookMeter.Position = UDim2.fromOffset(61, 50)
	local cookFill = createPanel("Fill", cookMeter, UDim2.fromScale(0, 1), teal)
	local selectionOutline = Instance.new("UIStroke")
	selectionOutline.Parent = ticketFrame
	local selectButton = createButton("SelectOrder", ticketFrame, UDim2.new(1, -60, 1, 0), paper, berry)
	selectButton.Text = ""
	selectButton.AutoButtonColor = false
	selectButton.BackgroundTransparency = 1
	selectButton.Activated:Connect(function()
		local order = ordersBySlot[counterSlot]
		if order and order.phase ~= "Paid" then
			bakeryActionRemote:FireServer(order.id, "Select")
		end
	end)

	local recipeButton = createButton("ViewRecipe", ticketFrame, UDim2.fromOffset(60, ticketHeight), blush, berry)
	recipeButton.Position = UDim2.new(1, -60, 0, 0)
	recipeButton.Text = ""
	recipeButton.AutoButtonColor = false
	addDetail(recipeButton, 0, 0, 13, ticketHeight, blush, 0)
	for y = 6, 59, 8 do
		addDetail(recipeButton, 0, y, 2, 4, Color3.fromRGB(206, 137, 144), 1)
	end
	for _, x in { 18, 31 } do
		local bookPage = addDetail(recipeButton, x, 14, 12, 17, berry, 3)
		bookPage.Rotation = if x == 18 then 6 else -6
		addDetail(bookPage, 2, 2, 8, 12, paper, 1)
		addDetail(bookPage, 4, 5, 5, 1, berry, 0)
		addDetail(bookPage, 4, 8, 5, 1, berry, 0)
	end
	createLabel("Caption", recipeButton, UDim2.fromOffset(60, 20), UDim2.fromOffset(1, 34), berry, 13).Text = "Recipe"
	recipeButton.Activated:Connect(function()
		local order = ordersBySlot[counterSlot]
		if order then
			recipeCard.open(order.id, order.recipe, order.flavor)
		end
	end)
	orderTickets[counterSlot] = {
		frame = ticketFrame,
		productNameLabel = productNameLabel,
		statusLabel = statusLabel,
		cookMeter = cookMeter,
		cookFill = cookFill,
		productIcons = productIcons,
		donutIcing = donutIcing,
		selectionCheck = selectionCheck,
		selectButton = selectButton,
		selectionOutline = selectionOutline,
		recipeButton = recipeButton,
		scale = ticketScale,
	}
end

local balancePanel = createPanel("Balance", orderHUD, UDim2.fromOffset(90, 32), berry)
balancePanel.AnchorPoint = Vector2.new(1, 0)
balancePanel.Position = UDim2.new(1, -10, 0, 7)
local coinLabel = createLabel("Coins", balancePanel, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), cream, 13)
local notificationPanel = createPanel("Receipt", orderHUD, UDim2.fromOffset(240, 32), mint)
notificationPanel.AnchorPoint = Vector2.new(0.5, 0)
notificationPanel.Position = UDim2.new(0.5, 0, 0, 81)
notificationPanel.Visible = false
local notificationLabel =
	createLabel("Paid", notificationPanel, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), shade, 14)
local notificationRevision = 0

local stationPanel = createPanel("Station", orderHUD, UDim2.fromOffset(324, 90), cream)
stationPanel.AnchorPoint = Vector2.new(0.5, 1)
stationPanel.Position = UDim2.new(0.5, 0, 1, -11)
stationPanel.Visible = false
local warningColor = Color3.fromRGB(255, 224, 181)
local warningStroke = Instance.new("UIStroke")
warningStroke.Color = Color3.fromRGB(161, 81, 43)
warningStroke.Transparency = 0.12
warningStroke.Enabled = false
warningStroke.Parent = stationPanel
local stationHintLabel = createLabel("Hint", stationPanel, UDim2.new(1, -16, 0, 27), UDim2.fromOffset(8, 3), berry, 14)
local stationStatusLabel =
	createLabel("Status", stationPanel, UDim2.fromOffset(210, 37), UDim2.fromOffset(8, 36), shade, 14)
local leaveStationButton = createButton("Step away", stationPanel, UDim2.fromOffset(88, 39), pink, shade)
leaveStationButton.TextSize = 13
leaveStationButton.Position = UDim2.fromOffset(227, 37)
local holdProgressBar = createPanel("HoldMeter", stationPanel, UDim2.fromOffset(205, 4), pink)
holdProgressBar.Position = UDim2.fromOffset(11, 79)
local holdProgressFill = createPanel("Fill", holdProgressBar, UDim2.fromScale(0, 1), berry)

local wellButtons: { TextButton } = {}
for wellIndex = 1, 3 do
	local wellButton = createButton("Well" .. wellIndex, stationTargetsGui, UDim2.fromOffset(51, 50), cream, berry)
	wellButton.Text = ""
	wellButton.BackgroundTransparency = 1
	wellButton.AutoButtonColor = false
	wellButton.AnchorPoint = Vector2.new(0.5, 0.5)
	wellButtons[wellIndex] = wellButton
end

local chipDispenserButton = createButton("ChipDispenser", stationTargetsGui, UDim2.fromOffset(84, 80), cream, berry)
chipDispenserButton.Text = ""
chipDispenserButton.BackgroundTransparency = 1
chipDispenserButton.AutoButtonColor = false
chipDispenserButton.AnchorPoint = Vector2.new(0.5, 0.5)
local chipLeverButton = chipDispenserButton:Clone()
chipLeverButton.Name = "ChipLever"
chipLeverButton.Size = UDim2.fromOffset(48, 46)
chipLeverButton.ZIndex = chipDispenserButton.ZIndex + 1
chipLeverButton.Parent = stationTargetsGui
local mixerSwitchButton = createButton("Mixer", stationTargetsGui, UDim2.fromOffset(115, 112), cream, berry)
mixerSwitchButton.Text = ""
mixerSwitchButton.BackgroundTransparency = 1
mixerSwitchButton.AutoButtonColor = false
mixerSwitchButton.AnchorPoint = Vector2.new(0.5, 0.5)
local swapTrayLabel =
	createLabel("SwapHint", stationTargetsGui, UDim2.fromOffset(116, 21), UDim2.fromOffset(0, 0), berry, 12)
swapTrayLabel.AnchorPoint = Vector2.new(0.5, 0.5)
swapTrayLabel.BackgroundColor3 = cream
swapTrayLabel.BackgroundTransparency = 0.07
addCorners(swapTrayLabel, 7)
swapTrayLabel.Visible = false

type StationView = { target: Vector3, point: CFrame, fov: number, exit: Vector3?, handoffHeight: number? }
local stationViews: { [string]: StationView } = {
	Prep = {
		target = Vector3.new(-4.1, 3.5, -11.6),
		point = CFrame.lookAt(Vector3.new(-4.95, 8.35, -8.15), Vector3.new(-4.95, 3.47, -13.3)),
		fov = 53,
	},
	PrepMix = {
		target = Vector3.new(-4.1, 3.5, -11.6),
		point = CFrame.lookAt(Vector3.new(-7.3, 8.1, -7.1), Vector3.new(-7.3, 3.95, -13.33)),
		fov = 53,
	},
	Finish = {
		target = Vector3.new(17.35, 3.48, -11.55),
		point = CFrame.lookAt(Vector3.new(16.75, 8.75, -7.85), Vector3.new(16.75, 3.48, -13.17)),
		fov = 53,
	},
}
local focusedOrderId: number? = nil
local activeStationKey: string? = nil
local unloadingPan: BasePart? = nil
local originalCameraFrame: CFrame? = nil
local originalFocus: CFrame? = nil
local originalFov = 70
local promptsWereEnabled = true
local hiddenParts: { [BasePart]: number } = {}
local stationCameraTween: Tween? = nil
local focusRevision = 0
local mixerInput: InputObject? = nil
local requiresMixerHold = false
local pipingInput: InputObject? = nil
local pipingWellIndex: number? = nil
local glazeMismatch = false

local function findOrder(orderId: number?): OrderSnapshot?
	for _, order in ordersBySlot do
		if order.id == orderId then
			return order
		end
	end
	return nil
end

local function sendOrderAction(action: string, actionValue: any?)
	if focusedOrderId then
		bakeryActionRemote:FireServer(focusedOrderId, action, actionValue)
	end
end

local function stopMixerHold()
	if mixerInput then
		sendOrderAction("MixStop")
	end
	mixerInput = nil
end

local function stopPiping()
	if pipingWellIndex then
		sendOrderAction("PipeStop")
	end
	pipingWellIndex = nil
	pipingInput = nil
end

local function closeStation(carriedFromStation: boolean?)
	if not activeStationKey then
		return
	end
	local view = stationViews[activeStationKey]
	local exitDirection = if carriedFromStation then view.exit else nil
	stopMixerHold()
	stopPiping()
	focusRevision += 1
	activeStationKey = nil
	unloadingPan = nil
	focusedOrderId = nil
	stationPanel.Visible = false
	stationPanel.BackgroundColor3 = cream
	warningStroke.Enabled = false
	stationTargetsGui.Enabled = false
	ProximityPromptService.Enabled = promptsWereEnabled
	for part, opacity in hiddenParts do
		if part.Parent then
			part.LocalTransparencyModifier = opacity
		end
	end
	table.clear(hiddenParts)
	if stationCameraTween then
		stationCameraTween:Cancel()
		stationCameraTween = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = originalFov
		local character = player.Character
		local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
		local nearStation = exitDirection
			and characterRoot
			and characterRoot:IsA("BasePart")
			and view
			and (characterRoot.Position - view.target):Dot(exitDirection) < 1.35
		if nearStation and characterRoot and characterRoot:IsA("BasePart") and exitDirection then
			local cameraSubjectPosition = characterRoot.Position + Vector3.new(0, 0.85, 0)
			local sideDirection = exitDirection:Cross(Vector3.yAxis)
			camera.CFrame = CFrame.lookAt(
				cameraSubjectPosition + exitDirection * 6.5 + sideDirection * 1.6 + Vector3.new(0, 2.5, 0),
				cameraSubjectPosition
			)
			camera.Focus = CFrame.new(cameraSubjectPosition)
		else
			if originalCameraFrame then
				camera.CFrame = originalCameraFrame
			end
			if originalFocus then
				camera.Focus = originalFocus
			end
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end
player.CharacterRemoving:Connect(recipeCard.dismiss)
leaveStationButton.Activated:Connect(function()
	closeStation()
end)
player.CharacterRemoving:Connect(function()
	closeStation()
end)

for wellIndex, wellButton in wellButtons do
	wellButton.Activated:Connect(function()
		if activeStationKey == "Prep" then
			sendOrderAction("Well", wellIndex)
		end
	end)
	wellButton.InputBegan:Connect(function(input)
		local order = findOrder(focusedOrderId)
		if
			activeStationKey ~= "Finish"
			or not order
			or order.step ~= "Pipe"
			or order.phase ~= "Finish"
			or order.frost[wellIndex] >= 1
			or pipingInput
		then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		pipingInput = input
		pipingWellIndex = wellIndex
		sendOrderAction("PipeStart", wellIndex)
	end)
	wellButton.MouseLeave:Connect(function()
		if
			pipingWellIndex == wellIndex
			and pipingInput
			and pipingInput.UserInputType == Enum.UserInputType.MouseButton1
		then
			stopPiping()
		end
	end)
end
UserInputService.InputEnded:Connect(function(input)
	if input == pipingInput then
		stopPiping()
	end
end)

-- In the close-up, use the same physical tray surface for mouse or touch.
-- Studio and touch input can move the pointer and activate it in one frame.
local trayPressInput: InputObject? = nil
local pressedSurface: BasePart? = nil
local function finishSurfaceAt(input: InputObject): BasePart?
	local camera = workspace.CurrentCamera
	local order = findOrder(focusedOrderId)
	if
		not camera
		or activeStationKey ~= "Finish"
		or not order
		or (order.phase ~= "Finish" and order.phase ~= "Finished")
	then
		return nil
	end
	local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
	local character = player.Character
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = if character then { character } else {}
	local raycastHit = workspace:Raycast(ray.Origin, ray.Direction * 36, raycastParams)
	local surface = raycastHit and raycastHit.Instance
	return if surface and (surface.Name == "WaitingTraySurface" or surface.Name == "PickupSurface")
		then surface
		else nil
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if recipeCard.orderId() or gameProcessed or trayPressInput then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local surface = finishSurfaceAt(input)
	if surface then
		trayPressInput = input
		pressedSurface = surface
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input ~= trayPressInput then
		return
	end
	local surface = pressedSurface
	trayPressInput = nil
	pressedSurface = nil
	if not surface or finishSurfaceAt(input) ~= surface then
		return
	end
	bakeryActionRemote:FireServer(
		surface:GetAttribute("OrderId"),
		if surface.Name == "WaitingTraySurface" then "SwapWaitingTray" else "PickupFinishedTray"
	)
end)

local glazeButtons: { [string]: TextButton } = {}
local glazeLabels: { [string]: TextLabel } = {}
for _, flavor in { "Strawberry", "Vanilla", "Cocoa" } do
	local glazeButton = createButton(flavor .. "Bowl", stationTargetsGui, UDim2.fromOffset(57, 58), cream, shade)
	glazeButton.Text = ""
	glazeButton.BackgroundTransparency = 1
	glazeButton.AutoButtonColor = false
	glazeButton.ZIndex = 3
	glazeButton.AnchorPoint = Vector2.new(0.5, 0.5)
	glazeButton.Activated:Connect(function()
		glazeMismatch = false
		sendOrderAction("Glaze", flavor)
	end)
	glazeButtons[flavor] = glazeButton
	local glazeLabel = createLabel(
		flavor .. "Label",
		stationTargetsGui,
		UDim2.fromOffset(76, 18),
		UDim2.fromOffset(0, 0),
		if flavor == "Cocoa" then cream else shade,
		12
	)
	glazeLabel.Text = flavor
	glazeLabel.ZIndex = 4
	glazeLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	glazeLabel.BackgroundColor3 = Config.glazes[flavor].color
	glazeLabel.BackgroundTransparency = 0.05
	addCorners(glazeLabel, 6)
	glazeLabels[flavor] = glazeLabel
end
local shopHeight = 59 + 63 * #Config.upgrades
local upgradeShop = createPanel("UpgradeShop", orderHUD, UDim2.fromOffset(382, shopHeight), cream)
upgradeShop.AnchorPoint = Vector2.new(0.5, 0.5)
upgradeShop.Position = UDim2.fromScale(0.5, 0.49)
upgradeShop.ZIndex = 5
upgradeShop.Visible = false
local shopScale = Instance.new("UIScale")
shopScale.Parent = upgradeShop
local shopTitleLabel = createLabel("Title", upgradeShop, UDim2.fromOffset(245, 37), UDim2.fromOffset(15, 7), berry, 21)
shopTitleLabel.Text = "Bakery upgrades"
shopTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
shopTitleLabel.ZIndex = 6
local closeShopButton = createButton("Close", upgradeShop, UDim2.fromOffset(64, 34), pink, shade)
closeShopButton.Position = UDim2.new(1, -76, 0, 11)
closeShopButton.TextSize = 13
closeShopButton.ZIndex = 6
local function closeShop()
	if not upgradeShop.Visible then
		return
	end
	upgradeShop.Visible = false
	ProximityPromptService.Enabled = true
end
closeShopButton.Activated:Connect(closeShop)
player.CharacterRemoving:Connect(closeShop)
local upgradeButtons: { [string]: TextButton } = {}
for i, upgrade in Config.upgrades do
	local upgradeRow = createPanel(upgrade.id, upgradeShop, UDim2.new(1, -22, 0, 58), Color3.fromRGB(250, 228, 208))
	upgradeRow.Position = UDim2.fromOffset(11, 48 + (i - 1) * 63)
	upgradeRow.ZIndex = 6
	local upgradeNameLabel =
		createLabel("Name", upgradeRow, UDim2.fromOffset(215, 21), UDim2.fromOffset(11, 6), berry, 15)
	upgradeNameLabel.Text = upgrade.name
	upgradeNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	upgradeNameLabel.ZIndex = 7
	local upgradeDetailLabel =
		createLabel("Detail", upgradeRow, UDim2.fromOffset(225, 21), UDim2.fromOffset(11, 28), shade, 11)
	upgradeDetailLabel.Text = upgrade.detail
	upgradeDetailLabel.TextXAlignment = Enum.TextXAlignment.Left
	upgradeDetailLabel.ZIndex = 7
	local buyButton = createButton("Buy", upgradeRow, UDim2.fromOffset(106, 35), berry, cream)
	buyButton.Position = UDim2.new(1, -116, 0, 11)
	buyButton.TextSize = 12
	buyButton.ZIndex = 7
	buyButton.Activated:Connect(function()
		bakeryActionRemote:FireServer(0, "Buy", upgrade.id)
	end)
	upgradeButtons[upgrade.id] = buyButton
end

local ownedUpgrades: { [string]: boolean } = {}
local function refreshShop()
	local encodedUpgrades = player:GetAttribute("BakeryUpgrades")
	if typeof(encodedUpgrades) == "string" then
		ownedUpgrades = HttpService:JSONDecode(encodedUpgrades)
	end
	local coins = player:GetAttribute("BakeryCoins") :: number? or 0
	shopScale.Scale = math.min(
		1,
		math.max(0.65, (orderHUD.AbsoluteSize.X - 18) / 382),
		math.max(0.65, (orderHUD.AbsoluteSize.Y - 10) / shopHeight)
	)
	for _, upgrade in Config.upgrades do
		local isInstalled = ownedUpgrades[upgrade.id] == true
		local canBuy = not isInstalled and coins >= upgrade.cost and Config.canUnlock(upgrade, ownedUpgrades)
		local buyButton = upgradeButtons[upgrade.id]
		buyButton.Text = if isInstalled then "Installed" else tostring(upgrade.cost) .. " coins"
		buyButton.BackgroundColor3 = if isInstalled then mint elseif canBuy then berry else pink
		buyButton.TextColor3 = if canBuy then cream else shade
		buyButton.Interactable = canBuy
	end
end

local function dispenseChips()
	local order = findOrder(focusedOrderId)
	if order and order.step == "Chips" then
		sendOrderAction("Chips")
	end
end
chipDispenserButton.Activated:Connect(dispenseChips)
chipLeverButton.Activated:Connect(dispenseChips)

mixerSwitchButton.InputBegan:Connect(function(input)
	if not requiresMixerHold or mixerInput then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	mixerInput = input
	sendOrderAction("MixStart")
end)
mixerSwitchButton.MouseLeave:Connect(function()
	if mixerInput and mixerInput.UserInputType == Enum.UserInputType.MouseButton1 then
		stopMixerHold()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == mixerInput then
		stopMixerHold()
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	stopMixerHold()
	stopPiping()
end)

local phaseInstructions: { [string]: string } = {
	Accepted = "Collect ingredients\nat the pantry",
	Stocked = "Ingredients ready\nGo to the prep bench",
	Prep = "At the prep bench",
	Settling = "Tray nearly ready",
	Raw = "Pick up the tray",
	CarryCooked = "Go to the finish bench",
	Finish = "Finish the pastries",
	FinishWaiting = "Set aside at finish bench",
	Swapping = "Exchanging trays",
	Dipping = "Dipping in glaze",
	Decorating = "Setting the topping",
	Finished = "Pick up finished tray",
	CarryDone = "Serve at the pickup counter",
	Paid = "Order served",
	Recover = "Recover tray from shelf",
}

local function cookingText(order: OrderSnapshot): CookingText.Presentation
	return CookingText[Recipes.definitions[order.recipe].cooking.method]
end

local function getOrderInstruction(order: OrderSnapshot, equipmentBusy: boolean): string
	local methodText = cookingText(order)
	local phase = order.phase
	if phase == "Raw" and equipmentBusy then
		return order.equipmentInstruction or "Tray ready · equipment busy"
	end
	if phase == "CarryRaw" then
		return order.equipmentInstruction or "Load cooking equipment"
	end
	if phase == "Loading" then
		return order.equipmentInstruction or "Loading tray"
	end
	if phase == "Cooking" then
		return methodText.name
	end
	if phase == "Ready" then
		return order.equipmentInstruction or "Collect tray"
	end
	if phase == "Unloading" then
		return order.equipmentInstruction or "Collecting tray"
	end
	return phaseInstructions[phase] or ""
end

local function layoutTickets()
	local hudWidth = orderHUD.AbsoluteSize.X
	local bothSlotsVisible = (ordersBySlot[1] ~= nil or waitingSlots[1]) and (ordersBySlot[2] ~= nil or waitingSlots[2])
	local sideBySide = bothSlotsVisible and hudWidth >= 548
	local stacked = bothSlotsVisible and not sideBySide
	local leftWidth = if ordersBySlot[1] then ticketWidth else waitingWidth
	local rightWidth = if ordersBySlot[2] then ticketWidth else waitingWidth
	local contentWidth = if sideBySide then leftWidth + rightWidth else math.max(leftWidth, rightWidth)
	local ticketGap = if sideBySide then 10 else 0
	local balanceReserve = if hudWidth >= contentWidth * 0.85 + ticketGap + 122 then 110 else 0
	local ticketScale = math.clamp((hudWidth - balanceReserve - ticketGap - 14) / contentWidth, 0.84, 1)
	local totalWidth = contentWidth * ticketScale + ticketGap
	local centerShift = if balanceReserve > 0 then math.min(0, (hudWidth - totalWidth) / 2 - balanceReserve) else 0
	local rowHeight = math.ceil(ticketHeight * ticketScale) + 9
	for i, ticket in orderTickets do
		ticket.scale.Scale = ticketScale
		local offset = if i == 1
			then -(rightWidth * ticketScale + ticketGap) / 2
			else (leftWidth * ticketScale + ticketGap) / 2
		local x = centerShift + (if sideBySide then offset else 0)
		ticket.frame.Position = UDim2.new(0.5, math.round(x), 0, 8 + (if stacked then (i - 1) * rowHeight else 0))
	end
	local belowTickets = 8 + (if stacked then 2 else 1) * rowHeight
	balancePanel.Position = UDim2.new(1, -10, 0, if balanceReserve > 0 then 8 else belowTickets)
	notificationPanel.Position =
		UDim2.new(0.5, 0, 0, belowTickets + (if balanceReserve == 0 and hudWidth < 452 then 37 else 0))
end

local function refreshOrderHUD()
	local previousCardOrder = findOrder(recipeCard.orderId())
	local encodedOrders = player:GetAttribute("BakeryOrders")
	if typeof(encodedOrders) == "string" then
		local orderSnapshots: { OrderSnapshot } = HttpService:JSONDecode(encodedOrders)
		table.clear(ordersBySlot)
		for _, order in orderSnapshots do
			ordersBySlot[order.slot] = order
		end
	end
	local encodedWaitingSlots = player:GetAttribute("BakeryWaiting")
	if typeof(encodedWaitingSlots) == "string" then
		waitingSlots = HttpService:JSONDecode(encodedWaitingSlots)
	end
	if previousCardOrder then
		local currentCardOrder = findOrder(previousCardOrder.id)
		if
			not currentCardOrder
			or previousCardOrder.recipe ~= currentCardOrder.recipe
			or previousCardOrder.flavor ~= currentCardOrder.flavor
		then
			recipeCard.dismiss()
		end
	end
	local equipmentBusy = player:GetAttribute("HasFreeEquipment") == false
	refreshShop()
	layoutTickets()
	for counterSlot, ticket in orderTickets do
		local order = ordersBySlot[counterSlot]
		local customerWaiting = not order and waitingSlots[counterSlot]
		local showIdleTicket = counterSlot == 1 and not ordersBySlot[2] and not waitingSlots[2]
		ticket.frame.Visible = not upgradeShop.Visible and (order ~= nil or customerWaiting or showIdleTicket)
		local iconKey = if order then order.recipe else "Waiting"
		for name, icon in ticket.productIcons do
			icon.Visible = name == iconKey
		end
		if order and order.recipe == "Donut" then
			ticket.donutIcing.BackgroundColor3 = if order.flavor == "Cocoa"
				then Color3.fromRGB(122, 63, 49)
				elseif order.flavor == "Vanilla" then paper
				else Color3.fromRGB(239, 103, 143)
		end
		ticket.frame.Size = UDim2.fromOffset(if order then ticketWidth else waitingWidth, ticketHeight)
		ticket.recipeButton.Visible = order ~= nil
		ticket.productNameLabel.Text = if order
			then order.name
			elseif customerWaiting then "Customer waiting"
			else Config.name
		ticket.statusLabel.Text = if customerWaiting
			then "Take order · Staff side"
			elseif not order then "Waiting for a customer"
			else getOrderInstruction(order, equipmentBusy)
		local isSelected = order ~= nil and order.selected == true
		ticket.selectionCheck.Visible = isSelected
		ticket.selectionOutline.Color = if isSelected then teal else Color3.fromRGB(212, 149, 147)
		ticket.selectionOutline.Thickness = if isSelected then 3 else 1
		ticket.frame.BackgroundColor3 = if isSelected then Color3.fromRGB(235, 251, 237) else paper
		ticket.selectButton.Interactable = order ~= nil and order.phase ~= "Paid"
		ticket.cookMeter.Visible = order ~= nil and order.phase == "Cooking"
	end
	coinLabel.Text = tostring(player:GetAttribute("BakeryCoins") or 0) .. " coins"
	local order = findOrder(focusedOrderId)
	if not activeStationKey or activeStationKey == "Transfer" then
		return
	end
	if activeStationKey == "Watch" then
		if not order or order.phase ~= "Cooking" then
			closeStation()
			return
		end
		stationStatusLabel.Visible = false
		stationTargetsGui.Enabled = false
		holdProgressBar.Visible = false
		leaveStationButton.Visible = true
		stationHintLabel.Text = order.watching or cookingText(order).name
		return
	end
	if
		not order
		or not (
			order.phase == "Prep"
			or order.phase == "Settling"
			or order.phase == "Finish"
			or order.phase == "Dipping"
			or order.phase == "Decorating"
			or order.phase == "Swapping"
			or order.phase == "Finished"
		)
	then
		closeStation()
		return
	end

	local showWarning = order.phase == "Finish" and order.step == "Glaze" and glazeMismatch
	stationPanel.BackgroundColor3 = if showWarning then warningColor else cream
	warningStroke.Enabled = showWarning
	local isInteractive = order.phase == "Prep" or order.phase == "Finish"
	local canUseWells = isInteractive and (order.step == "Scoop" or order.step == "Cut")
	local canFinish = order.step == "Glaze" or order.step == "Pipe"
	requiresMixerHold = isInteractive and order.step == "Mix"
	if not requiresMixerHold then
		stopMixerHold()
	end
	holdProgressFill.Size = UDim2.fromScale(order.mixProgress or 0, 1)
	holdProgressBar.Visible = requiresMixerHold
	leaveStationButton.Visible = true
	stationStatusLabel.Visible = true
	stationStatusLabel.Text = if order.phase == "Finished"
		then (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tap" else "Click")
			.. " the tray to pick it up"
		elseif requiresMixerHold then tostring(math.floor((order.mixProgress or 0) * 100)) .. "% mixed"
		elseif order.phase == "Swapping" then "Exchanging trays"
		elseif order.step == "Pipe" and isInteractive then tostring(
			(if order.frost[1] >= 1 then 1 else 0)
				+ (if order.frost[2] >= 1 then 1 else 0)
				+ (if order.frost[3] >= 1 then 1 else 0)
		) .. " / 3 frosted"
		elseif order.step == "Fill" then "Filling the cupcake molds"
		elseif order.step == "ChipsFalling" then "Adding chocolate chips"
		elseif order.phase == "Dipping" then "Glazing the donuts"
		elseif order.step == "Glaze" and glazeMismatch then "Choose a different glaze bowl"
		elseif order.step == "Glaze" and order.glaze then (if UserInputService.PreferredInput
				== Enum.PreferredInput.Touch
			then "Tap"
			else "Click") .. " the tray to pick it up"
		elseif order.step == "Glaze" then "Choose a glaze bowl"
		elseif isInteractive then tostring(order.count) .. " / 3"
		else "Tray nearly ready"
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	stationHintLabel.Text = if order.phase == "Finished"
		then "Cupcakes ready"
		elseif order.phase == "Dipping" then "Dipping the rings"
		elseif not isInteractive then "Give it a moment"
		elseif order.step == "Chips" then "Use the chip dispenser"
		elseif order.step == "Scoop" then (if isTouch then "Tap" else "Click") .. " an empty spot on the tray"
		elseif order.step == "Cut" then "Press each dough center"
		elseif order.step == "Mix" then "Hold the mixer switch"
		elseif order.step == "Pipe" then "Hold over a cupcake to pipe the frosting."
		elseif glazeMismatch then "Check the order ticket and redip"
		else "Glaze the donuts"
	stationTargetsGui.Enabled = stationPanel.Visible
		and (
			canUseWells
			or requiresMixerHold
			or (isInteractive and canFinish)
			or activeStationKey == "Finish"
			or (isInteractive and order.step == "Chips")
		)
end

bakeryActionRemote.OnClientEvent:Connect(
	function(action, orderIdOrUpgradeName, stationKey, isUnloading, applianceView: StationView?)
		if action == "Focus" or action == "Shop" then
			recipeCard.dismiss()
		end
		if action == "TransferDone" then
			if focusedOrderId == orderIdOrUpgradeName and activeStationKey == stationKey then
				closeStation(isUnloading == true)
			end
			return
		elseif action == "Shop" then
			refreshShop()
			ProximityPromptService.Enabled = false
			upgradeShop.Visible = true
			return
		elseif action == "CheckTicket" then
			if activeStationKey == "Finish" and focusedOrderId == orderIdOrUpgradeName then
				glazeMismatch = true
				refreshOrderHUD()
				warningStroke.Thickness = 3
				TweenService:Create(warningStroke, TweenInfo.new(0.36), { Thickness = 1.6 }):Play()
			else
				notificationRevision += 1
				local messageRevision = notificationRevision
				notificationLabel.Text = "Check the order ticket and redip"
				notificationPanel.BackgroundColor3 = warningColor
				notificationPanel.Visible = not upgradeShop.Visible
				task.delay(2.6, function()
					if notificationRevision == messageRevision then
						notificationPanel.Visible = false
					end
				end)
			end
			return
		elseif action == "Bought" or action == "HandsFull" or action == "TraySetAside" then
			notificationRevision += 1
			local messageRevision = notificationRevision
			notificationPanel.BackgroundColor3 = mint
			notificationLabel.Text = if action == "Bought"
				then tostring(orderIdOrUpgradeName) .. " installed"
				elseif action == "HandsFull" then "Set down your carried tray first"
				else "Spare tray set aside"
			notificationPanel.Visible = not upgradeShop.Visible
			task.delay(2.6, function()
				if notificationRevision == messageRevision then
					notificationPanel.Visible = false
				end
			end)
			return
		end
		if action ~= "Focus" then
			return
		end
		local camera = workspace.CurrentCamera
		if applianceView then
			stationViews[stationKey] = applianceView
		end
		local view = stationViews[stationKey]
		if not camera or not view then
			return
		end
		glazeMismatch = false
		if activeStationKey then
			closeStation()
		end
		activeStationKey = stationKey
		focusedOrderId = orderIdOrUpgradeName
		if isUnloading then
			local bakery = workspace:FindFirstChild("SprinkleBakery")
			local orderProps = bakery and bakery:FindFirstChild("OrderProps")
			local tray = orderProps and orderProps:FindFirstChild("Tray_" .. orderIdOrUpgradeName)
			local trayPan = tray and tray:FindFirstChild("Pan")
			if trayPan and trayPan:IsA("BasePart") then
				unloadingPan = trayPan
			end
		end
		focusRevision += 1
		local cameraRevision = focusRevision
		originalFov = camera.FieldOfView
		originalCameraFrame = camera.CFrame
		originalFocus = camera.Focus
		promptsWereEnabled = ProximityPromptService.Enabled
		ProximityPromptService.Enabled = false
		camera.CameraType = Enum.CameraType.Scriptable
		local character = player.Character
		if character then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					hiddenParts[part] = part.LocalTransparencyModifier
					part.LocalTransparencyModifier = 1
				end
			end
		end
		local cameraFrame = view.point
		if stationKey == "Prep" and UserInputService.TouchEnabled and camera.ViewportSize.Y < 500 then
			-- Give the dispenser knob and tray room below the landscape order tickets.
			cameraFrame = cameraFrame + Vector3.new(0, 0.34, 0)
		end
		stationCameraTween = TweenService:Create(
			camera,
			TweenInfo.new(0.29, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = cameraFrame, FieldOfView = view.fov }
		)
		stationCameraTween:Play()
		stationCameraTween.Completed:Once(function(playback)
			if playback ~= Enum.PlaybackState.Completed or focusRevision ~= cameraRevision then
				return
			end
			stationPanel.Visible = stationKey ~= "Transfer"
			refreshOrderHUD()
		end)
		if stationKey == "Transfer" then
			task.delay(4, function()
				if focusRevision == cameraRevision then
					closeStation()
				end
			end)
		end
	end
)

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshOrderHUD)
player:GetAttributeChangedSignal("BakeryWaiting"):Connect(refreshOrderHUD)
player:GetAttributeChangedSignal("BakeryOrders"):Connect(refreshOrderHUD)
player:GetAttributeChangedSignal("BakeryCoins"):Connect(refreshOrderHUD)
player:GetAttributeChangedSignal("BakeryUpgrades"):Connect(refreshOrderHUD)
upgradeShop:GetPropertyChangedSignal("Visible"):Connect(refreshOrderHUD)
orderHUD:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	layoutTickets()
	refreshShop()
end)
player:GetAttributeChangedSignal("BakerySales"):Connect(function()
	local saleCount = player:GetAttribute("BakerySales")
	local lastSalePrice = player:GetAttribute("BakeryLastPrice")
	if typeof(saleCount) ~= "number" or saleCount == 0 or typeof(lastSalePrice) ~= "number" then
		return
	end
	notificationRevision += 1
	local messageRevision = notificationRevision
	notificationPanel.BackgroundColor3 = mint
	notificationLabel.Text = "+" .. lastSalePrice .. " coins"
	notificationPanel.Visible = true
	task.delay(2.6, function()
		if notificationRevision == messageRevision then
			notificationPanel.Visible = false
		end
	end)
end)

-- A replicated pan can reach the carrier before the completion event.
RunService:BindToRenderStep("BakeryCookingHandoff", Enum.RenderPriority.Camera.Value - 1, function()
	local handoffHeight = activeStationKey and stationViews[activeStationKey].handoffHeight
	if unloadingPan and (not unloadingPan.Anchored or (handoffHeight and unloadingPan.Position.Y > handoffHeight)) then
		closeStation(true)
	end
end)

RunService.RenderStepped:Connect(function()
	for counterSlot, order in ordersBySlot do
		if order.phase == "Cooking" then
			local secondsRemaining = math.max(0, order.endsAt - workspace:GetServerTimeNow())
			orderTickets[counterSlot].cookFill.Size =
				UDim2.fromScale(math.clamp(1 - secondsRemaining / order.duration, 0, 1), 1)
			orderTickets[counterSlot].statusLabel.Text =
				string.format("%s · %ds", order.equipment or cookingText(order).name, math.ceil(secondsRemaining))
		end
	end
	local character = player.Character
	local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
	if
		upgradeShop.Visible
		and (
			not characterRoot
			or not characterRoot:IsA("BasePart")
			or (characterRoot.Position - Config.shopPosition).Magnitude > 7.05
		)
	then
		closeShop()
	end
	if not activeStationKey then
		return
	end
	local camera = workspace.CurrentCamera
	if
		not camera
		or not characterRoot
		or not characterRoot:IsA("BasePart")
		or (characterRoot.Position - stationViews[activeStationKey].target).Magnitude > 7.05
	then
		closeStation()
		return
	end
	local order = findOrder(focusedOrderId)
	if
		pipingInput
		and (
			pipingInput.UserInputState == Enum.UserInputState.End
			or pipingInput.UserInputState == Enum.UserInputState.Cancel
		)
	then
		stopPiping()
	end
	if
		mixerInput
		and (
			mixerInput.UserInputState == Enum.UserInputState.End
			or mixerInput.UserInputState == Enum.UserInputState.Cancel
		)
	then
		stopMixerHold()
	end
	if order and stationTargetsGui.Enabled then
		local chipPoint, chipVisible = camera:WorldToViewportPoint(Config.chipOutlet + Vector3.new(0, 0.50, 0.15))
		chipDispenserButton.Position = UDim2.fromOffset(chipPoint.X, chipPoint.Y)
		chipDispenserButton.Visible = activeStationKey == "Prep" and order.step == "Chips" and chipVisible
		local leverPoint, leverVisible = camera:WorldToViewportPoint(Config.chipOutlet + Vector3.new(0.49, 0.31, 0.20))
		chipLeverButton.Position = UDim2.fromOffset(leverPoint.X, leverPoint.Y)
		chipLeverButton.Visible = activeStationKey == "Prep" and order.step == "Chips" and leverVisible
		local mixerPoint, mixerVisible = camera:WorldToViewportPoint(Config.mixerSwitch)
		local mixerScale = math.clamp(camera.ViewportSize.Y / 520, 0.72, 1.4)
		mixerSwitchButton.Size = UDim2.fromOffset(60 * mixerScale, 58 * mixerScale)
		mixerSwitchButton.Position = UDim2.fromOffset(mixerPoint.X, mixerPoint.Y)
		mixerSwitchButton.Visible = requiresMixerHold and mixerVisible
		local hasWaitingTray = false
		for _, otherOrder in ordersBySlot do
			if otherOrder.phase == "FinishWaiting" then
				hasWaitingTray = true
				break
			end
		end
		local sparePoint, spareVisible = camera:WorldToViewportPoint(Vector3.new(21, 4.0, -12.0))
		swapTrayLabel.Position = UDim2.fromOffset(sparePoint.X, sparePoint.Y + 14)
		swapTrayLabel.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
			then "Tap tray to swap"
			else "Click tray to swap"
		swapTrayLabel.Visible = activeStationKey == "Finish"
			and hasWaitingTray
			and spareVisible
			and (order.phase == "Finish" or order.phase == "Finished")
		local piping = order.step == "Pipe" and order.phase == "Finish"
		local prepWells = activeStationKey == "Prep" and (order.step == "Scoop" or order.step == "Cut")
		local glazing = order.step == "Glaze" and order.phase == "Finish"
		for wellIndex, wellButton in wellButtons do
			local wellPoint, wellVisible = camera:WorldToViewportPoint(
				if piping
					then Vector3.new(17.35 + (wellIndex - 2) * 1.08, 4.04, -12.73)
					else Vector3.new(-4.1 + (wellIndex - 2) * 1.08, 3.67, -13.3)
			)
			wellButton.Position = UDim2.fromOffset(wellPoint.X, wellPoint.Y)
			wellButton.Visible = wellVisible
				and ((piping and order.frost[wellIndex] < 1) or (prepWells and not order.filled[wellIndex]))
		end
		for flavor, glazeButton in glazeButtons do
			local bowlPosition = Config.glazes[flavor].position
			local glazePoint, glazeVisible = camera:WorldToViewportPoint(bowlPosition)
			local glazeLabel = camera:WorldToViewportPoint(bowlPosition + Vector3.new(0, 0, 0.64))
			glazeButton.Position = UDim2.fromOffset(glazePoint.X, glazePoint.Y)
			local finish = Recipes.finish(Recipes.definitions[order.recipe], flavor)
			local requiredUpgrade = finish and finish.requiredUpgrade
			glazeButton.Visible = glazing
				and glazeVisible
				and finish ~= nil
				and (not requiredUpgrade or ownedUpgrades[requiredUpgrade] == true)
			glazeLabels[flavor].Position = UDim2.fromOffset(glazeLabel.X, glazeLabel.Y)
			glazeLabels[flavor].Visible = glazeButton.Visible
		end
	end
end)
refreshOrderHUD()
