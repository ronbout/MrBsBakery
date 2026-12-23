--!strict
local RunService = game:GetService("RunService")
local Clearance =
	require(game:GetService("ReplicatedStorage"):WaitForChild("source"):WaitForChild("BakeryTrayClearance"))
local TweenService = game:GetService("TweenService")

local COOKIE_BODY = Color3.fromRGB(240, 193, 121)
local GOLDEN_COOKIE = Color3.fromRGB(186, 97, 39)
local CHOCOLATE = Color3.fromRGB(81, 42, 34)
local PAPER = Color3.fromRGB(255, 235, 198)
local TRAY = Color3.fromRGB(102, 67, 71)

local chipOffsets = {
	Vector2.new(-0.18, -0.15),
	Vector2.new(0.15, -0.19),
	Vector2.new(0.21, 0.12),
	Vector2.new(-0.18, 0.15),
	Vector2.new(0.02, 0.03),
}

type CookiePortion = { body: Part, chips: { Part } }
export type Batch = {
	model: Model,
	base: Part,
	portions: { [number]: CookiePortion },
	carryWeld: Weld?,
	clearance: RBXScriptConnection?,
	carryMarker: ObjectValue?,
}

local CookieVisuals = {}

local function part(
	name: string,
	parent: Instance,
	size: Vector3,
	color: Color3,
	partFrame: CFrame,
	shape: Enum.PartType?
): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = partFrame
	item.Color = color
	if shape == Enum.PartType.Ball then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = item
	else
		item.Shape = shape or Enum.PartType.Block
	end
	item.Material = Enum.Material.SmoothPlastic
	item.Anchored = true
	item.CanCollide = false
	item.CanTouch = false
	item.CanQuery = false
	item.Massless = true
	item.Parent = parent
	return item
end

local function tween(item: BasePart | CFrameValue, duration: number, style: Enum.EasingStyle, goals: { [string]: any })
	local animation = TweenService:Create(item, TweenInfo.new(duration, style, Enum.EasingDirection.Out), goals)
	animation:Play()
	return animation
end

function CookieVisuals.make(parent: Instance, trayFrame: CFrame, recipeId: string?): Batch
	local trayModel = Instance.new("Model")
	trayModel.Name = "PastryTray"
	local trayBase = part("Pan", trayModel, Vector3.new(3.75, 0.12, 1.76), TRAY, trayFrame)
	trayModel.PrimaryPart = trayBase
	part("Parchment", trayModel, Vector3.new(3.52, 0.06, 1.52), PAPER, trayFrame * CFrame.new(0, 0.07, 0))
	for _, x in { -1.83, 1.83 } do
		part("PanRim", trayModel, Vector3.new(0.13, 0.21, 1.76), TRAY, trayFrame * CFrame.new(x, 0.1, 0))
	end
	for _, z in { -0.83, 0.83 } do
		part("PanRim", trayModel, Vector3.new(3.75, 0.21, 0.10), TRAY, trayFrame * CFrame.new(0, 0.1, z))
	end
	for i = 1, 3 do
		local trayWell = trayFrame * CFrame.new((i - 2) * 1.08, 0.11, 0) * CFrame.Angles(0, 0, math.pi / 2)
		if recipeId == nil or recipeId == "Cookie" then
			part(
				"WellRim" .. i,
				trayModel,
				Vector3.new(0.016, 0.86, 0.86),
				Color3.fromRGB(185, 105, 107),
				trayWell,
				Enum.PartType.Cylinder
			)
			part(
				"Well" .. i,
				trayModel,
				Vector3.new(0.021, 0.69, 0.69),
				Color3.fromRGB(255, 206, 156),
				trayWell,
				Enum.PartType.Cylinder
			)
		end
	end
	trayModel.Parent = parent
	return { model = trayModel, base = trayBase, portions = {} }
end

function CookieVisuals.place(batch: Batch, trayFrame: CFrame)
	if batch.carryMarker then
		batch.carryMarker:Destroy()
		batch.carryMarker = nil
	end
	if batch.clearance then
		batch.clearance:Disconnect()
		batch.clearance = nil
	end
	if batch.carryWeld then
		batch.carryWeld:Destroy()
		batch.carryWeld = nil
	end
	for _, item in batch.model:GetChildren() do
		if item:IsA("BasePart") then
			item.Anchored = true
		elseif item:IsA("WeldConstraint") then
			item:Destroy()
		end
	end
	batch.model:PivotTo(trayFrame)
end

function CookieVisuals.carry(batch: Batch, characterRoot: BasePart, exitDirection: Vector3?)
	local character = characterRoot.Parent :: Model
	local sceneryParams, torsoParams = Clearance.params(batch.model, character)
	local _, foodBounds = batch.model:GetBoundingBox()
	local foodHeight = math.clamp(foodBounds.Y - 0.22, 0.20, 0.85)
	local clearGripOffset = Clearance.choose(characterRoot.CFrame, Vector3.zero, foodHeight, sceneryParams, torsoParams)
	if not clearGripOffset and exitDirection then
		-- Face the aisle in place when standing against a station.
		local exitFrame = CFrame.lookAt(characterRoot.Position, characterRoot.Position + exitDirection)
		clearGripOffset = Clearance.choose(exitFrame, Vector3.zero, foodHeight, sceneryParams, torsoParams)
		if clearGripOffset then
			characterRoot.CFrame = exitFrame
		end
	end
	local gripOffset = clearGripOffset or Clearance.normalGrip
	CookieVisuals.place(batch, characterRoot.CFrame * gripOffset)
	for _, item in batch.model:GetChildren() do
		if item:IsA("BasePart") and item ~= batch.base then
			local trayWeld = Instance.new("WeldConstraint")
			trayWeld.Part0 = batch.base
			trayWeld.Part1 = item
			trayWeld.Parent = batch.model
			item.Anchored = false
		end
	end
	local trayGrip = Instance.new("Weld")
	trayGrip.Name = "TrayGrip"
	trayGrip.Part0 = characterRoot
	trayGrip.Part1 = batch.base
	trayGrip.C0 = gripOffset
	trayGrip.Parent = batch.model
	batch.carryWeld = trayGrip
	batch.base.Anchored = false
	local gripMarker = Instance.new("ObjectValue")
	gripMarker.Name = "BakeryTrayGrip"
	gripMarker.Value = trayGrip
	gripMarker:SetAttribute("FoodHeight", foodHeight)
	gripMarker.Parent = characterRoot
	batch.carryMarker = gripMarker
	local timeSinceClearanceCheck = 0
	batch.clearance = RunService.Heartbeat:Connect(function(dt)
		if not trayGrip.Parent or not characterRoot.Parent then
			if batch.clearance then
				batch.clearance:Disconnect()
				batch.clearance = nil
			end
			if batch.carryMarker then
				batch.carryMarker:Destroy()
				batch.carryMarker = nil
			end
			return
		end
		timeSinceClearanceCheck += dt
		if timeSinceClearanceCheck < 0.05 then
			return
		end
		local horizontalVelocity = characterRoot.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local predictedMovement = horizontalVelocity * math.min(0.11, 1.65 / math.max(1, horizontalVelocity.Magnitude))
		local rootFrame = characterRoot.CFrame
		-- Prediction should pick a reachable flat grip, never force a lift
		-- when the current chest-height pose still has physical clearance.
		local targetGripOffset = Clearance.choose(
			rootFrame,
			predictedMovement,
			foodHeight,
			sceneryParams,
			torsoParams,
			0.46
		) or Clearance.choose(rootFrame, Vector3.zero, foodHeight, sceneryParams, torsoParams, 0.46) or Clearance.choose(
			rootFrame,
			predictedMovement,
			foodHeight,
			sceneryParams,
			torsoParams,
			0.64
		) or Clearance.choose(rootFrame, Vector3.zero, foodHeight, sceneryParams, torsoParams, 0.64)
		if targetGripOffset and targetGripOffset ~= trayGrip.C0 then
			local smoothedOffset = trayGrip.C0:Lerp(targetGripOffset, math.min(1, timeSinceClearanceCheck * 16))
			trayGrip.C0 = if Clearance.clear(
					characterRoot.CFrame * smoothedOffset,
					foodHeight,
					sceneryParams,
					torsoParams
				)
				then smoothedOffset
				else targetGripOffset
		end
		timeSinceClearanceCheck = 0
	end)
end

function CookieVisuals.addChips(parent: Instance, bowlFrame: CFrame, chipOutlet: Vector3)
	for i, offset in chipOffsets do
		local landingPosition = bowlFrame * CFrame.new(offset.X * 1.9, 0.315, offset.Y * 1.9)
		local dropStart = CFrame.new(chipOutlet + Vector3.new(offset.X * 0.48, 0, offset.Y * 0.48))
		local chip = part("DoughMixIn", parent, Vector3.new(0.18, 0.10, 0.17), CHOCOLATE, dropStart, Enum.PartType.Ball)
		chip.Transparency = 1
		task.delay((i - 1) * 0.064, function()
			if chip.Parent then
				chip.Transparency = 0
				tween(chip, 0.26, Enum.EasingStyle.Quad, { CFrame = landingPosition })
			end
		end)
	end
end

function CookieVisuals.guide(batch: Batch, filled: { [number]: boolean })
	local highlightNextWell = true
	for i = 1, 3 do
		local wellRim = batch.model:FindFirstChild("WellRim" .. i)
		if not filled[i] and wellRim and wellRim:IsA("BasePart") then
			wellRim.Color = if highlightNextWell then Color3.fromRGB(95, 150, 116) else Color3.fromRGB(185, 105, 107)
			wellRim.Size = if highlightNextWell then Vector3.new(0.016, 0.96, 0.96) else Vector3.new(0.016, 0.86, 0.86)
			highlightNextWell = false
		end
	end
end

function CookieVisuals.scoop(batch: Batch, wellIndex: number, bowlFrame: CFrame)
	local wellFrame = batch.base.CFrame * CFrame.new((wellIndex - 2) * 1.08, 0.36, 0)
	for _, name in { "WellRim", "Well" } do
		local guide = batch.model:FindFirstChild(name .. wellIndex)
		if guide then
			guide:Destroy()
		end
	end
	local scoopStart = bowlFrame * CFrame.new(0, 0.37, 0)
	local aboveWell = wellFrame * CFrame.new(0, 0.75, 0)
	local cookieBody = part(
		"DoughScoop" .. wellIndex,
		batch.model,
		Vector3.new(0.62, 0.55, 0.62),
		COOKIE_BODY,
		scoopStart,
		Enum.PartType.Ball
	)
	local chips: { Part } = {}
	local chipFlights: { { item: Part, above: CFrame, landed: CFrame } } = {}
	for i, offset in chipOffsets do
		local chipOffset = CFrame.new(offset.X * 0.77, 0.235, offset.Y * 0.77)
		local chip = part(
			"ChocolateChip" .. i,
			batch.model,
			Vector3.new(0.112, 0.087, 0.118),
			CHOCOLATE,
			scoopStart * chipOffset,
			Enum.PartType.Ball
		)
		table.insert(chips, chip)
		table.insert(chipFlights, { item = chip, above = aboveWell * chipOffset, landed = wellFrame * chipOffset })
	end
	batch.portions[wellIndex] = { body = cookieBody, chips = chips }

	tween(cookieBody, 0.24, Enum.EasingStyle.Quad, { CFrame = aboveWell })
	for _, flight in chipFlights do
		tween(flight.item, 0.24, Enum.EasingStyle.Quad, { CFrame = flight.above })
	end
	task.delay(0.24, function()
		if not cookieBody.Parent then
			return
		end
		tween(cookieBody, 0.25, Enum.EasingStyle.Bounce, { CFrame = wellFrame, Size = Vector3.new(0.76, 0.53, 0.76) })
		for _, flight in chipFlights do
			tween(flight.item, 0.25, Enum.EasingStyle.Bounce, { CFrame = flight.landed })
		end
	end)
end

function CookieVisuals.slide(batch: Batch, targetFrame: CFrame, duration: number)
	local trayPivot = Instance.new("CFrameValue")
	trayPivot.Value = batch.base.CFrame
	trayPivot.Parent = batch.model
	trayPivot:GetPropertyChangedSignal("Value"):Connect(function()
		if batch.model.Parent then
			batch.model:PivotTo(trayPivot.Value)
		end
	end)
	local slideTween = tween(trayPivot, duration, Enum.EasingStyle.Quad, { Value = targetFrame })
	slideTween.Completed:Once(function()
		trayPivot:Destroy()
	end)
	return slideTween
end

function CookieVisuals.bake(batch: Batch, duration: number)
	for index, portion in batch.portions do
		local center = batch.base.CFrame * CFrame.new((index - 2) * 1.08, 0.22, 0)
		tween(portion.body, duration, Enum.EasingStyle.Sine, {
			CFrame = center,
			Size = Vector3.new(1.03, 0.22, 0.99),
			Color = GOLDEN_COOKIE,
		})
		for i, chip in portion.chips do
			local offset = chipOffsets[i]
			tween(chip, duration, Enum.EasingStyle.Sine, {
				CFrame = center * CFrame.new(offset.X * 1.5, 0.107, offset.Y * 1.5),
			})
		end
	end
end

function CookieVisuals.steam(parent: Instance, steamOrigin: CFrame)
	for i = -1, 1 do
		local start = steamOrigin * CFrame.new(i * 0.9, 0.34, 0)
		local steamPuff = part("CookieSteam", parent, Vector3.new(0.16, 0.17, 0.16), PAPER, start, Enum.PartType.Ball)
		steamPuff.Transparency = 0.46
		tween(steamPuff, 1.0, Enum.EasingStyle.Quad, {
			CFrame = start * CFrame.new(i * 0.2, 1.05, 0.15),
			Size = Vector3.new(0.39, 0.36, 0.39),
			Transparency = 1,
		}).Completed:Once(function()
			steamPuff:Destroy()
		end)
	end
end

CookieVisuals.part = part
CookieVisuals.tween = tween

return CookieVisuals
