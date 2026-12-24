--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Tray = require(script.Parent.CookieVisuals)
local Pastry = require(script.Parent.PastryVisuals)
local Equipment = require(script.Parent.BakeryEquipment)
local Effects = require(script.Parent.BakeryStationEffects)
local Progress = require(script.Parent.BakeryProgress)
local Config = require(ReplicatedStorage.source.BakeryConfig)
local bakery = workspace:WaitForChild("SprinkleBakery")
local customerRoute = bakery:WaitForChild("CustomerRoute")
local Cooking = require(script.Parent.BakeryCooking)

local prepTrayFrame = CFrame.new(-4.1, 3.57, -13.3)
local mixingBowlFrame = prepTrayFrame * CFrame.new(-2.8, 0.05, 0)
local finishTrayFrame = CFrame.new(17.35, 3.41, -12.73)
local waitingTrayFrame = CFrame.new(21.0, 3.465, -13.65) * CFrame.Angles(0, math.pi / 2, 0)
local handoffFrames = {
	CFrame.new(-4.61, 3.50, 1.0) * CFrame.Angles(0, math.pi / 2, 0),
	CFrame.new(-2.61, 3.50, 1.0) * CFrame.Angles(0, math.pi / 2, 0),
}
local recoveryFrames = { CFrame.new(-22.55, 3.13, -2.2), CFrame.new(-22.55, 3.13, -4.65) }
local pantryPosition = Vector3.new(-19.7, 3.45, -11.9)

local Recipes = require(ReplicatedStorage.source.BakeryRecipes)
local Preparation = require(script.Parent.BakeryPreparation)
local CustomerMenu = require(script.Parent.BakeryCustomerMenu)
local recipeDefinitions = Recipes.definitions
type RecipeId = Recipes.Id
type BakeryOrder = {
	id: number,
	slot: number,
	recipe: RecipeId,
	flavor: string,
	phase: string,
	step: string,
	customer: Model,
	tray: Tray.Batch?,
	filled: { [number]: boolean },
	count: number,
	duration: number,
	endsAt: number,
	mixStartedAt: number?,
	recoveryPhase: string?,
	preparation: Preparation.State,
	mixProgress: number?,
	mixAngle: number?,
	savedFinishPhase: string?,
	waitingTrayTarget: Part?,
	glaze: string?,
	pickupDetector: ClickDetector?,
	frost: { number },
	pipingWellIndex: number?,
	pipingRevision: number?,
}
local Orders = {}

function Orders.start(): Equipment.Connections
	local waitingCustomersBySlot: { [number]: Model } = {}
	local nextOrderId = 0
	local ordersBySlot: { [number]: BakeryOrder } = {}
	local saleCount = 0
	local baker: Player? = nil
	local selectedOrderId: number? = nil
	local swappingTrays = false

	local bakeryActionRemote = Instance.new("RemoteEvent")
	bakeryActionRemote.Name = "BakeryAction"
	bakeryActionRemote.Parent = ReplicatedStorage
	local orderProps = Instance.new("Folder")
	orderProps.Name = "OrderProps"
	orderProps.Parent = bakery

	local function createOrderPart(
		name: string,
		size: Vector3,
		color: Color3,
		partFrame: CFrame,
		shape: Enum.PartType?
	): Part
		return Tray.part(name, orderProps, size, color, partFrame, shape)
	end

	local function createStationPrompt(
		name: string,
		position: Vector3,
		objectText: string,
		parentModel: Model?
	): ProximityPrompt
		local promptPoint =
			Tray.part(name .. "Point", parentModel or orderProps, Vector3.one, Color3.new(), CFrame.new(position), nil)
		promptPoint.Transparency = 1
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = name
		prompt.ObjectText = objectText
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 6.25
		prompt.Enabled = false
		prompt.Parent = promptPoint
		return prompt
	end

	local takeOrderPrompts = {
		createStationPrompt("TakeLeft", Vector3.new(-3.4, 3.45, -1.55), "Customer"),
		createStationPrompt("TakeRight", Vector3.new(3.2, 3.45, -1.55), "Customer"),
	}
	for _, takeOrderPrompt in takeOrderPrompts do
		takeOrderPrompt.MaxActivationDistance = 4.75
	end
	local prepPrompt = createStationPrompt("Prep", Vector3.new(-4.1, 3.5, -11.6), "Prep bench")
	local pantryPrompt = createStationPrompt("Pantry", pantryPosition, "Pantry")
	local stationEffects = Effects.new(orderProps, pantryPrompt.Parent :: BasePart)
	local shopPrompt = createStationPrompt("Upgrades", Config.shopPosition, "Equipment")
	local finishPrompt = createStationPrompt("Finish", Vector3.new(17.35, 3.48, -11.55), "Finishing bench")
	local servePrompt = createStationPrompt("Serve", Vector3.new(-3.4, 3.35, -1.2), "Pickup counter")
	servePrompt.MaxActivationDistance = 4.9
	local recoveryPrompts = {
		createStationPrompt("RecoverLeft", recoveryFrames[1].Position - Vector3.new(1.2, 0, 0), "Tray shelf"),
		createStationPrompt("RecoverRight", recoveryFrames[2].Position - Vector3.new(1.2, 0, 0), "Tray shelf"),
	}

	local doughBowl = createOrderPart(
		"PrepBowl",
		Vector3.new(1.65, 0.63, 1.5),
		Color3.fromRGB(186, 155, 200),
		mixingBowlFrame,
		Enum.PartType.Ball
	)
	local cookieDough = createOrderPart(
		"PrepDough",
		Vector3.new(1.38, 0.27, 1.26),
		Color3.fromRGB(240, 193, 121),
		mixingBowlFrame * CFrame.new(0, 0.19, 0),
		Enum.PartType.Ball
	)
	doughBowl.CanQuery = true
	cookieDough.CanQuery = true
	local cookieMixIns = Instance.new("Folder")
	cookieMixIns.Name = "MixIns"
	cookieMixIns.Parent = orderProps

	local recoveryShelf = createOrderPart(
		"RecoveryShelf",
		Vector3.new(4.25, 0.22, 5.12),
		Color3.fromRGB(245, 223, 196),
		CFrame.new(-22.55, 2.92, -3.42),
		nil
	)
	recoveryShelf.CanCollide = true
	for _, z in { -1.6, -5.35 } do
		local shelfLeg = createOrderPart(
			"ShelfLeg",
			Vector3.new(0.36, 2.8, 0.47),
			Color3.fromRGB(143, 192, 170),
			CFrame.new(-23.2, 1.4, z),
			nil
		)
		shelfLeg.CanCollide = true
	end

	local function hasAvailableEquipment(order: BakeryOrder): boolean
		return Cooking.available(recipeDefinitions[order.recipe].cooking.method)
	end

	local function getCharacterRoot(player: Player): BasePart?
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and characterRoot and characterRoot:IsA("BasePart") then
			return characterRoot
		end
		return nil
	end

	local function isWithinPromptRange(player: Player, prompt: ProximityPrompt): boolean
		local characterRoot = getCharacterRoot(player)
		return characterRoot ~= nil
			and (characterRoot.Position - (prompt.Parent :: BasePart).Position).Magnitude
				<= prompt.MaxActivationDistance + 0.35
	end

	local function findFirstOrder(predicate: (BakeryOrder) -> boolean): BakeryOrder?
		local leftOrder = ordersBySlot[1]
		local rightOrder = ordersBySlot[2]
		if
			leftOrder
			and predicate(leftOrder)
			and (not rightOrder or not predicate(rightOrder) or leftOrder.id < rightOrder.id)
		then
			return leftOrder
		end
		if rightOrder and predicate(rightOrder) then
			return rightOrder
		end
		return nil
	end

	local function isSelectable(order: BakeryOrder): boolean
		return order.phase ~= "Paid"
	end

	local function resolveOrderSelection(isEligible: (BakeryOrder) -> boolean): (BakeryOrder?, boolean)
		local leftOrder, rightOrder = ordersBySlot[1], ordersBySlot[2]
		local eligibleLeftOrder = if leftOrder and isEligible(leftOrder) then leftOrder else nil
		local eligibleRightOrder = if rightOrder and isEligible(rightOrder) then rightOrder else nil
		if eligibleLeftOrder and eligibleRightOrder then
			if selectedOrderId == eligibleLeftOrder.id then
				return eligibleLeftOrder, false
			end
			if selectedOrderId == eligibleRightOrder.id then
				return eligibleRightOrder, false
			end
			return nil, true
		end
		return eligibleLeftOrder or eligibleRightOrder, false
	end

	local function findEligibleOrder(phase: string): (BakeryOrder?, boolean)
		return resolveOrderSelection(function(order)
			return order.phase == phase
		end)
	end

	local function getCarriedOrder(): BakeryOrder?
		return findFirstOrder(function(order)
			return string.sub(order.phase, 1, 5) == "Carry"
		end)
	end

	local function getPrepOrder(): BakeryOrder?
		return findFirstOrder(function(order)
			return order.phase == "Prep" or order.phase == "Settling" or order.phase == "Raw"
		end)
	end

	local function getFinishOrder(): BakeryOrder?
		return findFirstOrder(function(order)
			return order.phase == "Finish"
				or order.phase == "Dipping"
				or order.phase == "Decorating"
				or order.phase == "Finished"
		end)
	end

	local function getWaitingFinishOrder(): BakeryOrder?
		return findFirstOrder(function(order)
			return order.phase == "FinishWaiting"
		end)
	end

	local function getOrderTitle(order: BakeryOrder): string
		return Recipes.title(recipeDefinitions[order.recipe], order.flavor)
	end

	local function setCustomerSign(customer: Model, message: string?)
		local previousSign = customer:FindFirstChild("CounterSign")
		if previousSign then
			previousSign:Destroy()
		end
		if not message then
			return
		end
		local head = customer:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			return
		end
		local customerSign = Instance.new("BillboardGui")
		customerSign.Size = UDim2.fromOffset(175, 34)
		customerSign.StudsOffset = Vector3.new(0, 2.07, 0)
		customerSign.MaxDistance = 18
		customerSign.AlwaysOnTop = true
		customerSign.Adornee = head
		customerSign.Name = "CounterSign"
		customerSign.Parent = customer
		local messageLabel = Instance.new("TextLabel")
		messageLabel.Size = UDim2.fromScale(1, 1)
		messageLabel.BackgroundColor3 = Color3.fromRGB(255, 241, 222)
		messageLabel.TextColor3 = Color3.fromRGB(115, 44, 67)
		messageLabel.Font = Enum.Font.GothamBold
		messageLabel.TextSize = 13
		messageLabel.Text = message
		messageLabel.Parent = customerSign
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 11)
		corner.Parent = messageLabel
	end

	local function setPromptAction(prompt: ProximityPrompt, action: string?)
		prompt.Enabled = action ~= nil
		if action then
			prompt.ActionText = action
		end
	end

	local function equipmentInstruction(order: BakeryOrder): (string?, string?)
		local phase = order.phase
		if
			phase ~= "Raw"
			and phase ~= "CarryRaw"
			and phase ~= "Loading"
			and phase ~= "Cooking"
			and phase ~= "Unloading"
			and phase ~= "Ready"
		then
			return nil, nil
		end
		local presentation =
			Cooking.presentation(order.id, recipeDefinitions[order.recipe].cooking.method, phase == "CarryRaw")
		if not presentation then
			return nil, nil
		end
		if phase == "Raw" then
			return presentation.busy, nil
		elseif phase == "CarryRaw" then
			return presentation.carry, nil
		elseif phase == "Loading" then
			return presentation.loading, nil
		elseif phase == "Ready" then
			return presentation.ready, nil
		elseif phase == "Unloading" then
			return presentation.unloading, nil
		end
		return nil, presentation.watching
	end

	local function publishOrderState()
		local selectedOrder = resolveOrderSelection(isSelectable)
		selectedOrderId = if selectedOrder then selectedOrder.id else nil
		local carriedOrder = getCarriedOrder()
		local prepOrder = getPrepOrder()
		local finishOrder = getFinishOrder()
		local stockedOrder, needsPrepSelection = findEligibleOrder("Stocked")
		local pantryOrder, needsPantrySelection = findEligibleOrder("Accepted")
		setPromptAction(
			pantryPrompt,
			if pantryOrder then "Collect ingredients" elseif needsPantrySelection then "Choose an order ticket" else nil
		)
		local prepAction: string? = nil
		if prepOrder then
			if prepOrder.phase == "Prep" and not carriedOrder then
				prepAction = "Prepare " .. recipeDefinitions[prepOrder.recipe].product
			end
			if prepOrder.phase == "Raw" and not carriedOrder and hasAvailableEquipment(prepOrder) then
				prepAction = "Pick up tray"
			end
		elseif not carriedOrder then
			if stockedOrder then
				prepAction = "Start " .. recipeDefinitions[stockedOrder.recipe].product
			elseif needsPrepSelection then
				prepAction = "Choose an order ticket"
			end
		end
		setPromptAction(prepPrompt, prepAction)
		local carriedCookingMethod = if carriedOrder and carriedOrder.phase == "CarryRaw"
			then recipeDefinitions[carriedOrder.recipe].cooking.method
			else nil
		Cooking.refresh(carriedCookingMethod, carriedOrder == nil)
		local finishAction: string? = nil
		finishPrompt.ObjectText = "Finishing bench"
		if carriedOrder and carriedOrder.phase == "CarryCooked" then
			if finishOrder then
				finishPrompt.ObjectText = "Finishing bench occupied"
				if not getWaitingFinishOrder() then
					finishAction = "Set spare tray aside"
				end
			else
				finishAction = "Set tray down"
			end
		elseif not carriedOrder then
			if finishOrder and finishOrder.phase == "Finish" then
				finishAction = "Finish pastries"
			elseif not finishOrder and getWaitingFinishOrder() then
				finishAction = "Finish waiting tray"
			end
		end
		setPromptAction(finishPrompt, if not swappingTrays then finishAction else nil)
		setPromptAction(
			servePrompt,
			if carriedOrder and carriedOrder.phase == "CarryDone"
				then "Serve " .. recipeDefinitions[carriedOrder.recipe].product
				else nil
		)

		local orderSnapshots = {}
		local activeOrderCount = 0
		for counterSlot = 1, 2 do
			local order = ordersBySlot[counterSlot]
			setPromptAction(
				takeOrderPrompts[counterSlot],
				if (not carriedOrder or carriedOrder.phase ~= "CarryDone") and waitingCustomersBySlot[counterSlot]
					then "Take order"
					else nil
			)
			setPromptAction(
				recoveryPrompts[counterSlot],
				if order
						and order.phase == "Recover"
						and not carriedOrder
						and (order.recoveryPhase ~= "CarryRaw" or hasAvailableEquipment(order))
					then "Recover tray"
					else nil
			)
			if order then
				if order.phase ~= "Paid" then
					activeOrderCount += 1
				end
				local instruction, watching = equipmentInstruction(order)
				table.insert(orderSnapshots, {
					equipmentInstruction = instruction,
					watching = watching,
					id = order.id,
					slot = counterSlot,
					recipe = order.recipe,
					flavor = order.flavor,
					name = getOrderTitle(order),
					phase = order.phase,
					step = order.step,
					glaze = order.glaze,
					endsAt = order.endsAt,
					duration = order.duration,
					equipment = Cooking.label(order.id),
					stocked = Preparation.stocked(order.preparation, recipeDefinitions[order.recipe]),
					selected = order.id == selectedOrderId,
					mixProgress = order.mixProgress or 0,
					filled = { order.filled[1] == true, order.filled[2] == true, order.filled[3] == true },
					count = order.count,
					frost = order.frost,
				})
			end
		end
		customerRoute:SetAttribute("ActiveOrders", activeOrderCount)
		customerRoute:SetAttribute("Sales", saleCount)
		local encodedWaitingSlots =
			HttpService:JSONEncode({ waitingCustomersBySlot[1] ~= nil, waitingCustomersBySlot[2] ~= nil })
		for _, player in Players:GetPlayers() do
			player:SetAttribute("BakeryWaiting", encodedWaitingSlots)
			player:SetAttribute("BakeryOrders", HttpService:JSONEncode(orderSnapshots))
			player:SetAttribute(
				"HasFreeEquipment",
				Cooking.available(if prepOrder then recipeDefinitions[prepOrder.recipe].cooking.method else nil)
			)
		end
	end

	local function isOrderActive(order: BakeryOrder): boolean
		return ordersBySlot[order.slot] == order and order.tray ~= nil
	end

	local function parkTray(order: BakeryOrder, previousPhase: string)
		local tray = order.tray
		if not tray then
			return
		end
		Tray.place(tray, recoveryFrames[order.slot])
		order.phase = "Recover"
		order.recoveryPhase = previousPhase
	end

	local function carryTray(order: BakeryOrder, player: Player, newPhase: string, exitDirection: Vector3?): boolean
		local characterRoot = getCharacterRoot(player)
		local tray = order.tray
		if not characterRoot or not tray or getCarriedOrder() then
			return false
		end
		Tray.carry(tray, characterRoot, exitDirection)
		order.phase = newPhase
		order.recoveryPhase = nil
		return true
	end

	local function focusStation(player: Player, order: BakeryOrder, stationKey: string, isUnloading: boolean?)
		if stationKey == "Prep" or stationKey == "PrepMix" or stationKey == "Finish" then
			selectedOrderId = order.id
			publishOrderState()
		end
		bakeryActionRemote:FireClient(player, "Focus", order.id, stationKey, isUnloading)
	end

	local function releaseOrder(order: BakeryOrder)
		Cooking.release(order.id)
		if order == getPrepOrder() then
			cookieMixIns:ClearAllChildren()
			order.mixStartedAt = nil
			doughBowl.Transparency = 0
			if order.recipe == "Cupcake" then
				stationEffects.run(false)
				stationEffects.mix(0, 0, false)
			end
		end
		if order.tray then
			order.tray.model:Destroy()
			order.tray = nil
		end
		order.pickupDetector = nil
		order.mixStartedAt = nil
	end

	-- Bind a submission to the customer at this counter, never to a client-provided slot.
	local function submitOrder(counterSlot: number, customer: Model, product: CustomerMenu.Product): boolean
		if
			waitingCustomersBySlot[counterSlot] ~= customer
			or ordersBySlot[counterSlot]
			or customer.Parent ~= bakery
		then
			return false
		end
		if not CustomerMenu.available(product, Equipment.owns, Equipment.supports) then
			return false
		end
		local recipe = recipeDefinitions[product.recipe]
		nextOrderId += 1
		local order: BakeryOrder = {
			id = nextOrderId,
			slot = counterSlot,
			recipe = product.recipe,
			flavor = product.flavor,
			phase = "Accepted",
			step = "",
			customer = customer,
			filled = {},
			frost = table.create(recipe.batchSize, 0),
			preparation = Preparation.new(),
			count = 0,
			duration = recipe.cooking.gameSeconds,
			endsAt = 0,
		}
		waitingCustomersBySlot[counterSlot] = nil
		ordersBySlot[counterSlot] = order
		setCustomerSign(customer, nil)
		publishOrderState()
		return true
	end

	for counterSlot, takeOrderPrompt in takeOrderPrompts do
		takeOrderPrompt.Triggered:Connect(function(player)
			local customer = waitingCustomersBySlot[counterSlot]
			if not customer or ordersBySlot[counterSlot] or player ~= baker or not Progress.current(player) then
				return
			end
			local characterRoot = getCharacterRoot(player)
			local carriedOrder = getCarriedOrder()
			if
				not characterRoot
				or characterRoot.Position.Z > 0
				or (carriedOrder and carriedOrder.phase == "CarryDone")
				or not isWithinPromptRange(player, takeOrderPrompt)
			then
				return
			end
			CustomerMenu.requestNpcOrder(Equipment.owns, Equipment.supports, function(product)
				return submitOrder(counterSlot, customer, product)
			end)
		end)
	end

	pantryPrompt.Triggered:Connect(function(player)
		if player ~= baker or not isWithinPromptRange(player, pantryPrompt) then
			return
		end
		local order = findEligibleOrder("Accepted")
		local characterRoot = getCharacterRoot(player)
		if not characterRoot or not order then
			return
		end
		selectedOrderId = order.id
		Preparation.collect(order.preparation, recipeDefinitions[order.recipe])
		order.phase = "Stocked"
		stationEffects.collect(characterRoot, order.recipe, false)
		publishOrderState()
	end)

	prepPrompt.Triggered:Connect(function(player)
		if player ~= baker or getCarriedOrder() or not isWithinPromptRange(player, prepPrompt) then
			return
		end
		local prepOrder = getPrepOrder()
		local order = prepOrder or findEligibleOrder("Stocked")
		if not order then
			return
		end
		if not prepOrder then
			if not Preparation.stocked(order.preparation, recipeDefinitions[order.recipe]) then
				return
			end
			selectedOrderId = order.id
			local tray = Tray.make(orderProps, prepTrayFrame, order.recipe)
			order.tray = tray
			tray.model.Name = "Tray_" .. order.id
			tray.model:SetAttribute("Recipe", order.recipe)
			order.phase = "Prep"
			order.step = recipeDefinitions[order.recipe].prep[1].action
			cookieMixIns:ClearAllChildren()
			cookieDough.Transparency = if order.recipe == "Cookie" then 0 else 1
			doughBowl.Transparency = if order.recipe == "Cupcake" then 1 else 0
			if order.recipe == "Cupcake" then
				stationEffects.mix(0, 0, true)
			end
			if order.recipe ~= "Cookie" then
				Pastry.prepare(tray, order.recipe)
			end
			publishOrderState()
		end
		if order.phase == "Prep" then
			focusStation(player, order, if order.recipe == "Cupcake" then "PrepMix" else "Prep")
		elseif order.phase == "Raw" and hasAvailableEquipment(order) and carryTray(order, player, "CarryRaw") then
			cookieMixIns:ClearAllChildren()
			doughBowl.Transparency = 0
			publishOrderState()
		end
	end)

	local function settleTray(order: BakeryOrder, nextPhase: string, waitSeconds: number)
		local transitionPhase = if nextPhase == "Raw" then "Settling" else "Decorating"
		order.phase = transitionPhase
		publishOrderState()
		task.delay(waitSeconds, function()
			if isOrderActive(order) and order.phase == transitionPhase then
				order.phase = nextPhase
				publishOrderState()
			end
		end)
	end

	Cooking.bind(function(player, appliance, occupyingOrderId)
		if player ~= baker or not isWithinPromptRange(player, appliance.controls.prompt) then
			return
		end
		local carriedOrder = getCarriedOrder()
		local function focusAppliance(order: BakeryOrder, cameraMode: string, isUnloading: boolean?)
			if appliance.controls.view then
				bakeryActionRemote:FireClient(
					player,
					"Focus",
					order.id,
					cameraMode,
					isUnloading,
					appliance.controls.view
				)
			end
		end
		local function finishTransfer(order: BakeryOrder, isCarryingTray: boolean?)
			if appliance.controls.view then
				bakeryActionRemote:FireClient(player, "TransferDone", order.id, "Transfer", isCarryingTray)
			end
		end
		if not occupyingOrderId then
			if not carriedOrder or carriedOrder.phase ~= "CarryRaw" or not carriedOrder.tray then
				return
			end
			local cookingBatch: Cooking.Batch = {
				id = carriedOrder.id,
				recipe = carriedOrder.recipe,
				tray = carriedOrder.tray,
				count = carriedOrder.count,
				preparation = carriedOrder.preparation,
				animate = if carriedOrder.recipe == "Cookie" then Tray.bake else Pastry.bake,
			}
			Cooking.dispatch(appliance, cookingBatch, function()
				return saleCount == 0
			end, function(cookingPhase, cookingSeconds)
				carriedOrder.phase = cookingPhase
				if cookingPhase == "Cooking" then
					finishTransfer(carriedOrder)
					carriedOrder.duration = assert(cookingSeconds, "Expected a duration for the cooking batch")
					carriedOrder.endsAt = workspace:GetServerTimeNow() + carriedOrder.duration
				elseif cookingPhase == "Ready" then
					carriedOrder.endsAt = 0
				end
				publishOrderState()
				if cookingPhase == "Loading" then
					focusAppliance(carriedOrder, "Transfer")
				end
			end)
			return
		end
		local order = findFirstOrder(function(candidate)
			return candidate.id == occupyingOrderId
		end)
		if not order then
			return
		end
		if order.phase == "Cooking" then
			focusAppliance(order, "Watch")
		elseif order.phase == "Ready" and not carriedOrder then
			order.phase = "Unloading"
			publishOrderState()
			focusAppliance(order, "Transfer", true)
			local trayTransferred = Cooking.collect(appliance, order.id, function(exitDirection)
				local nextPhase = if Recipes.finish(recipeDefinitions[order.recipe], order.flavor)
					then "CarryCooked"
					else "CarryDone"
				if
					not isWithinPromptRange(player, appliance.controls.prompt)
					or not carryTray(order, player, nextPhase, exitDirection)
				then
					return false
				end
				publishOrderState()
				finishTransfer(order, true)
				return true
			end)
			if not isOrderActive(order) then
				return
			end
			if not trayTransferred then
				order.phase = "Ready"
				finishTransfer(order)
			end
			publishOrderState()
		end
	end)

	local function disarmPickup(order: BakeryOrder)
		if order.pickupDetector then
			local pickupSurface = order.pickupDetector.Parent
			if pickupSurface then
				pickupSurface:Destroy()
			end
			order.pickupDetector = nil
		end
	end

	local function pickupFinished(player: Player, order: BakeryOrder)
		local tray = order.tray
		local characterRoot = getCharacterRoot(player)
		if
			player ~= baker
			or not characterRoot
			or not tray
			or not order.pickupDetector
			or getFinishOrder() ~= order
			or (characterRoot.Position - tray.base.Position).Magnitude > 8
		then
			return
		end
		local isGlazed = order.recipe == "Donut" and order.phase == "Finish" and order.glaze ~= nil
		local isFrosted = order.recipe == "Cupcake" and order.phase == "Finished"
		if not isGlazed and not isFrosted then
			return
		end
		if getCarriedOrder() then
			bakeryActionRemote:FireClient(player, "HandsFull")
			return
		end
		if isGlazed and order.glaze ~= order.flavor then
			bakeryActionRemote:FireClient(player, "CheckTicket", order.id)
			return
		end
		disarmPickup(order)
		if carryTray(order, player, "CarryDone") then
			publishOrderState()
		end
	end

	local function armFinishedPickup(order: BakeryOrder)
		local tray = order.tray
		if not tray or order.pickupDetector then
			return
		end
		local pickupHeight = if order.recipe == "Cupcake" then 0.98 else 0.64
		local pickupSurface = Tray.part(
			"PickupSurface",
			tray.model,
			Vector3.new(3.92, pickupHeight, 1.94),
			Color3.new(),
			tray.base.CFrame * CFrame.new(0, pickupHeight / 2 - 0.06, 0),
			nil
		)
		pickupSurface.Transparency = 1
		pickupSurface.CanQuery = true
		pickupSurface:SetAttribute("OrderId", order.id)
		local pickupDetector = Instance.new("ClickDetector")
		pickupDetector.MaxActivationDistance = 8
		pickupDetector.Parent = pickupSurface
		order.pickupDetector = pickupDetector
		pickupDetector.MouseClick:Connect(function(player)
			pickupFinished(player, order)
		end)
	end

	local swapFinishTrays: (Player, BakeryOrder) -> ()

	local function clearWaitingTarget(order: BakeryOrder)
		if order.waitingTrayTarget then
			order.waitingTrayTarget:Destroy()
			order.waitingTrayTarget = nil
		end
	end

	local function armWaitingTarget(order: BakeryOrder)
		local tray = order.tray
		if not tray or order.waitingTrayTarget then
			return
		end
		local waitingTrayTarget = Tray.part(
			"WaitingTraySurface",
			tray.model,
			Vector3.new(3.88, 0.85, 1.90),
			Color3.new(),
			tray.base.CFrame * CFrame.new(0, 0.36, 0),
			nil
		)
		waitingTrayTarget.Transparency = 1
		waitingTrayTarget.CanQuery = true
		waitingTrayTarget:SetAttribute("OrderId", order.id)
		order.waitingTrayTarget = waitingTrayTarget
		local swapDetector = Instance.new("ClickDetector")
		swapDetector.MaxActivationDistance = 12
		swapDetector.Parent = waitingTrayTarget
		swapDetector.MouseClick:Connect(function(player)
			swapFinishTrays(player, order)
		end)
	end

	local function placeAtFinish(order: BakeryOrder)
		local tray = order.tray
		if not tray then
			return
		end
		clearWaitingTarget(order)
		Tray.place(tray, finishTrayFrame)
		order.phase = order.savedFinishPhase or "Finish"
		order.savedFinishPhase = nil
		local finishSpec = assert(Recipes.finish(recipeDefinitions[order.recipe], order.flavor))
		order.step = finishSpec.step.action
		if order.phase == "Finished" or (order.recipe == "Donut" and order.glaze) then
			armFinishedPickup(order)
		end
		publishOrderState()
	end

	finishPrompt.Triggered:Connect(function(player)
		if player ~= baker or swappingTrays or not isWithinPromptRange(player, finishPrompt) then
			return
		end
		local finishOrder = getFinishOrder()
		local carriedOrder = getCarriedOrder()
		if carriedOrder then
			if carriedOrder.phase ~= "CarryCooked" or not carriedOrder.tray then
				return
			end
			if finishOrder then
				if getWaitingFinishOrder() then
					return
				end
				Tray.place(carriedOrder.tray, waitingTrayFrame)
				carriedOrder.phase = "FinishWaiting"
				armWaitingTarget(carriedOrder)
				publishOrderState()
				bakeryActionRemote:FireClient(player, "TraySetAside")
				return
			end
			placeAtFinish(carriedOrder)
			focusStation(player, carriedOrder, "Finish")
		elseif finishOrder then
			if finishOrder.phase == "Finish" then
				focusStation(player, finishOrder, "Finish")
			end
		else
			local waitingOrder = getWaitingFinishOrder()
			if waitingOrder then
				placeAtFinish(waitingOrder)
				focusStation(player, waitingOrder, "Finish")
			end
		end
	end)

	for counterSlot, recoveryPrompt in recoveryPrompts do
		recoveryPrompt.Triggered:Connect(function(player)
			local order = ordersBySlot[counterSlot]
			if
				player ~= baker
				or not order
				or order.phase ~= "Recover"
				or not order.recoveryPhase
				or not isWithinPromptRange(player, recoveryPrompt)
			then
				return
			end
			if order.recoveryPhase == "CarryRaw" and not hasAvailableEquipment(order) then
				return
			end
			if carryTray(order, player, order.recoveryPhase) then
				publishOrderState()
			end
		end)
	end

	servePrompt.Triggered:Connect(function(player)
		local order = getCarriedOrder()
		local characterRoot = getCharacterRoot(player)
		if
			player ~= baker
			or not characterRoot
			or characterRoot.Position.Z > 0
			or not order
			or order.phase ~= "CarryDone"
			or not order.tray
			or not isWithinPromptRange(player, servePrompt)
		then
			return
		end
		if order.recipe == "Donut" and order.glaze ~= order.flavor then
			return
		end
		if not order.customer.Parent then
			return
		end
		local recipe = recipeDefinitions[order.recipe]
		if not Preparation.complete(order.preparation, recipe, order.flavor) then
			return
		end
		local finishSpec = Recipes.finish(recipe, order.flavor)
		local price = (finishSpec and finishSpec.price) or recipe.price
		if not Progress.reward(player, price) then
			return
		end
		order.phase = "Paid"
		Tray.place(order.tray, handoffFrames[order.slot])
		local servedTray = order.tray
		task.delay(1.65, function()
			if order.tray == servedTray and order.phase == "Paid" then
				servedTray.model:Destroy()
				order.tray = nil
			end
		end)
		saleCount += 1
		player:SetAttribute("BakeryLastPrice", price)
		player:SetAttribute("BakerySales", saleCount)
		setCustomerSign(order.customer, "Thank you!")
		order.customer:SetAttribute("Served", true)
		publishOrderState()
	end)

	local function stopPipe(order: BakeryOrder)
		if not order.pipingWellIndex then
			return
		end
		order.pipingWellIndex = nil
		order.pipingRevision = (order.pipingRevision or 0) + 1
		if order.tray then
			Pastry.clearPipe(order.tray)
		end
	end

	swapFinishTrays = function(player: Player, waitingOrder: BakeryOrder)
		if
			player ~= baker
			or swappingTrays
			or getCarriedOrder()
			or not isWithinPromptRange(player, finishPrompt)
			or not isOrderActive(waitingOrder)
			or getWaitingFinishOrder() ~= waitingOrder
		then
			return
		end
		local finishOrder = getFinishOrder()
		if not finishOrder then
			placeAtFinish(waitingOrder)
			selectedOrderId = waitingOrder.id
			focusStation(player, waitingOrder, "Finish")
			return
		end
		if finishOrder.phase ~= "Finish" and finishOrder.phase ~= "Finished" then
			return
		end
		local outgoingTray, incomingTray = finishOrder.tray, waitingOrder.tray
		if not outgoingTray or not incomingTray then
			return
		end

		swappingTrays = true
		stopPipe(finishOrder)
		disarmPickup(finishOrder)
		clearWaitingTarget(waitingOrder)
		finishOrder.savedFinishPhase = finishOrder.phase
		finishOrder.phase = "Swapping"
		waitingOrder.phase = "Swapping"
		publishOrderState()

		-- Lift the spare clear while the outgoing tray moves across the bench.
		Tray.slide(incomingTray, waitingTrayFrame + Vector3.new(0, 1.77, 0), 0.22)
		task.wait(0.24)
		if isOrderActive(finishOrder) then
			Tray.slide(outgoingTray, waitingTrayFrame + Vector3.new(0, 0.17, 0), 0.37)
			task.wait(0.39)
		end
		if isOrderActive(waitingOrder) then
			Tray.slide(incomingTray, finishTrayFrame + Vector3.new(0, 1.45, 0), 0.33)
			task.wait(0.35)
			if isOrderActive(waitingOrder) then
				Tray.slide(incomingTray, finishTrayFrame, 0.21)
				task.wait(0.23)
			end
		end
		swappingTrays = false
		if isOrderActive(finishOrder) then
			Tray.place(outgoingTray, waitingTrayFrame)
			finishOrder.phase = "FinishWaiting"
			armWaitingTarget(finishOrder)
		end
		if isOrderActive(waitingOrder) then
			placeAtFinish(waitingOrder)
			selectedOrderId = waitingOrder.id
			if player == baker and isWithinPromptRange(player, finishPrompt) then
				focusStation(player, waitingOrder, "Finish")
				return
			end
		end
		publishOrderState()
	end

	local function startPipe(order: BakeryOrder, player: Player, cupcakeIndex: number)
		if order.pipingWellIndex == cupcakeIndex or order.frost[cupcakeIndex] >= 1 then
			return
		end
		stopPipe(order)
		local tray = order.tray
		if not tray then
			return
		end
		order.pipingWellIndex = cupcakeIndex
		local pipingRevision = (order.pipingRevision or 0) + 1
		order.pipingRevision = pipingRevision
		task.spawn(function()
			local lastPipeTime = workspace:GetServerTimeNow()
			while
				isOrderActive(order)
				and order.phase == "Finish"
				and order.pipingRevision == pipingRevision
				and order.pipingWellIndex == cupcakeIndex
				and isWithinPromptRange(player, finishPrompt)
			do
				local now = workspace:GetServerTimeNow()
				order.frost[cupcakeIndex] =
					math.min(1, order.frost[cupcakeIndex] + math.max(0, now - lastPipeTime) / 1.02)
				lastPipeTime = now
				local recipe = recipeDefinitions[order.recipe]
				local totalFrosting = 0
				for _, frostingProgress in order.frost do
					totalFrosting += frostingProgress
				end
				Preparation.coat(
					order.preparation,
					assert(Recipes.finish(recipe, order.flavor)),
					totalFrosting / recipe.batchSize
				)
				Pastry.pipe(tray, cupcakeIndex, order.frost[cupcakeIndex])
				if order.frost[cupcakeIndex] >= 1 then
					stopPipe(order)
					if totalFrosting >= recipe.batchSize then
						order.phase = "Decorating"
						publishOrderState()
						task.delay(0.63, function()
							if not isOrderActive(order) or order.phase ~= "Decorating" then
								return
							end
							order.phase = "Finished"
							armFinishedPickup(order)
							publishOrderState()
						end)
						return
					end
					break
				end
				publishOrderState()
				task.wait(0.09)
			end
			if order.pipingRevision == pipingRevision then
				stopPipe(order)
			end
			if isOrderActive(order) then
				publishOrderState()
			end
		end)
	end

	local function stopMix(order: BakeryOrder)
		if not order.mixStartedAt then
			return
		end
		order.mixStartedAt = nil
		stationEffects.run(false)
	end

	local function startMix(order: BakeryOrder, player: Player)
		if order.mixStartedAt or not order.tray then
			return
		end
		local tray = order.tray
		local mixStartedAt = workspace:GetServerTimeNow()
		order.mixStartedAt = mixStartedAt
		stationEffects.run(true)
		local function isCurrentMix(): boolean
			return order.mixStartedAt == mixStartedAt
		end
		task.spawn(function()
			local lastMixTime = mixStartedAt
			while
				isOrderActive(order)
				and order.phase == "Prep"
				and isCurrentMix()
				and isWithinPromptRange(player, prepPrompt)
			do
				local now = workspace:GetServerTimeNow()
				local mixProgress = math.min(1, (order.mixProgress or 0) + (now - lastMixTime) / 4.35)
				local mixerSpeed = 0.28 + 0.72 * math.min(1, (now - mixStartedAt) / 0.64)
				local mixAngle = (order.mixAngle or 0) + (now - lastMixTime) * mixerSpeed * 19
				order.mixAngle = mixAngle
				lastMixTime = now
				order.mixProgress = mixProgress
				stationEffects.motorSpeed(mixerSpeed)
				stationEffects.mix(mixProgress, mixAngle, true)
				if mixProgress >= 1 then
					order.mixStartedAt = nil
					order.phase = "Settling"
					order.step = recipeDefinitions[order.recipe].prep[2].action
					publishOrderState()
					for i = 1, 6 do
						task.wait(0.043)
						if not isOrderActive(order) then
							return
						end
						local deceleration = 1 - i / 6
						local settlingAngle = (order.mixAngle or 0) + deceleration * 0.73
						order.mixAngle = settlingAngle
						stationEffects.motorSpeed(deceleration)
						stationEffects.mix(1, settlingAngle, true)
					end
					stationEffects.run(false)
					Pastry.fill(tray, Config.mixerBowl, stationEffects.batterRemaining)
					if not isOrderActive(order) then
						return
					end
					order.count = recipeDefinitions[order.recipe].batchSize
					Preparation.portion(order.preparation, recipeDefinitions[order.recipe], order.count)
					order.phase = "Raw"
					publishOrderState()
					return
				end
				publishOrderState()
				task.wait(0.055)
			end
			if isCurrentMix() then
				stopMix(order)
			end
		end)
	end

	bakeryActionRemote.OnServerEvent:Connect(function(player, orderId, action, actionValue)
		if player ~= baker or typeof(orderId) ~= "number" or typeof(action) ~= "string" then
			return
		end
		if action == "Buy" then
			return
		end
		local order = findFirstOrder(function(candidate)
			return candidate.id == orderId
		end)
		if not order then
			return
		end
		if action == "Select" then
			if isSelectable(order) and selectedOrderId ~= orderId then
				selectedOrderId = orderId
				publishOrderState()
			end
			return
		end
		if action == "SwapWaitingTray" then
			swapFinishTrays(player, order)
			return
		end
		if action == "PickupFinishedTray" then
			pickupFinished(player, order)
			return
		end
		if not order.tray then
			return
		end
		if action == "MixStop" then
			if order.step == "Mix" then
				stopMix(order)
			end
			return
		end
		if action == "PipeStop" and order.step == "Pipe" then
			stopPipe(order)
			return
		end
		local tray = order.tray
		local editingPrep = order.phase == "Prep" and isWithinPromptRange(player, prepPrompt)
		local editingFinish = order.phase == "Finish"
			and getFinishOrder() == order
			and not getCarriedOrder()
			and isWithinPromptRange(player, finishPrompt)
		if not editingPrep and not editingFinish then
			return
		end
		if action == "Chips" and editingPrep and order.step == "Chips" then
			order.step = "ChipsFalling"
			stationEffects.dispense()
			Tray.addChips(cookieMixIns, mixingBowlFrame, Config.chipOutlet)
			task.delay(0.54, function()
				if isOrderActive(order) and order.phase == "Prep" and order.step == "ChipsFalling" then
					order.step = recipeDefinitions[order.recipe].prep[2].action
					Tray.guide(tray, order.filled)
					publishOrderState()
				end
			end)
		elseif
			action == "Well"
			and editingPrep
			and (order.step == "Scoop" or order.step == "Cut")
			and (actionValue == 1 or actionValue == 2 or actionValue == 3)
			and not order.filled[actionValue]
		then
			order.filled[actionValue] = true
			order.count += 1
			Preparation.portion(order.preparation, recipeDefinitions[order.recipe], order.count)
			if order.step == "Scoop" then
				Tray.scoop(tray, actionValue, mixingBowlFrame)
				Tray.guide(tray, order.filled)
			else
				Pastry.cut(tray, actionValue)
			end
			if order.count == recipeDefinitions[order.recipe].batchSize then
				settleTray(order, "Raw", 0.58)
				return
			end
		elseif action == "MixStart" and editingPrep and order.step == "Mix" then
			startMix(order, player)
			return
		elseif
			action == "PipeStart"
			and editingFinish
			and order.step == "Pipe"
			and (actionValue == 1 or actionValue == 2 or actionValue == 3)
		then
			startPipe(order, player, actionValue)
			return
		elseif
			action == "Glaze"
			and editingFinish
			and order.step == "Glaze"
			and typeof(actionValue) == "string"
			and recipeDefinitions[order.recipe].finishes[actionValue]
			and CustomerMenu.available(
				{ recipe = order.recipe, flavor = actionValue },
				Equipment.owns,
				Equipment.supports
			)
		then
			order.phase = "Dipping"
			disarmPickup(order)
			publishOrderState()
			if Pastry.dip(tray, actionValue) and isOrderActive(order) then
				Preparation.coat(order.preparation, recipeDefinitions[order.recipe].finishes[actionValue], 1)
				order.glaze = actionValue
				order.phase = "Finish"
				armFinishedPickup(order)
				publishOrderState()
			end
			return
		else
			return
		end
		publishOrderState()
	end)

	local function registerCustomer(customer: Model)
		local counterSlot = customer:GetAttribute("CounterSlot")
		if typeof(counterSlot) ~= "number" or (counterSlot ~= 1 and counterSlot ~= 2) then
			return
		end
		local function onArrival()
			if customer:GetAttribute("AtCounter") ~= true or customer.Parent ~= bakery then
				return
			end
			if
				ordersBySlot[counterSlot]
				or waitingCustomersBySlot[counterSlot]
				or customer:GetAttribute("Served") == true
			then
				return
			end
			waitingCustomersBySlot[counterSlot] = customer
			setCustomerSign(customer, "Ready to order")
			publishOrderState()
		end
		customer:GetAttributeChangedSignal("AtCounter"):Connect(onArrival)
		onArrival()
	end

	bakery.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			registerCustomer(child)
		end
	end)
	bakery.ChildRemoved:Connect(function(child)
		for counterSlot, customer in waitingCustomersBySlot do
			if customer == child then
				waitingCustomersBySlot[counterSlot] = nil
				publishOrderState()
				return
			end
		end
		local order = findFirstOrder(function(candidate)
			return candidate.customer == child
		end)
		if not order then
			return
		end
		releaseOrder(order)
		ordersBySlot[order.slot] = nil
		publishOrderState()
	end)
	for _, child in bakery:GetChildren() do
		if child:IsA("Model") then
			registerCustomer(child)
		end
	end

	local function setupPlayer(player: Player)
		player:SetAttribute("BakerySales", 0)
		player.CharacterRemoving:Connect(function()
			if player ~= baker then
				return
			end
			for _, order in ordersBySlot do
				stopMix(order)
				stopPipe(order)
			end
			local order = getCarriedOrder()
			if order then
				parkTray(order, order.phase)
			end
			publishOrderState()
		end)
		publishOrderState()
	end

	Players.PlayerAdded:Connect(setupPlayer)
	local function setBaker(player: Player?)
		baker = player
		if player then
			publishOrderState()
			return
		end
		for _, order in ordersBySlot do
			stopMix(order)
			stopPipe(order)
		end
		selectedOrderId = nil
		for counterSlot, order in ordersBySlot do
			if order.phase ~= "Paid" then
				releaseOrder(order)
				ordersBySlot[counterSlot] = nil
				waitingCustomersBySlot[counterSlot] = order.customer
				setCustomerSign(order.customer, "Ready to order")
			end
		end
		saleCount = 0
		publishOrderState()
	end
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	local function cancelBatch(orderId: number)
		local order = findFirstOrder(function(candidate)
			return candidate.id == orderId
		end)
		if order then
			if baker and (order.phase == "Loading" or order.phase == "Unloading") then
				bakeryActionRemote:FireClient(baker, "TransferDone", order.id, "Transfer")
			end
			releaseOrder(order)
			ordersBySlot[order.slot] = nil
			waitingCustomersBySlot[order.slot] = order.customer
			setCustomerSign(order.customer, "Ready to order")
			publishOrderState()
		end
	end

	return {
		remote = bakeryActionRemote,
		shopPrompt = shopPrompt,
		createPrompt = createStationPrompt,
		inRange = isWithinPromptRange,
		ownerChanged = setBaker,
		equipmentChanged = publishOrderState,
		cancelBatch = cancelBatch,
	}
end

return Orders
