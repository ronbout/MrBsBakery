--!strict
local Tray = require(script.Parent.CookieVisuals)
local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)

local Pastry = {}
local flour = Color3.fromRGB(245, 209, 149)
local bakedColor = Color3.fromRGB(203, 127, 59)
local wrapperColor = Color3.fromRGB(185, 144, 199)
local strawberry = Color3.fromRGB(234, 132, 162)
local berry = Color3.fromRGB(160, 44, 68)
local cream = Color3.fromRGB(255, 228, 174)
local metal = Color3.fromRGB(203, 166, 154)

local function wellFrame(tray: Tray.Batch, wellIndex: number): CFrame
	return tray.base.CFrame * CFrame.new((wellIndex - 2) * 1.08, 0, 0)
end

local function createDisc(
	name: string,
	parent: Instance,
	partFrame: CFrame,
	diameter: number,
	height: number,
	color: Color3
): Part
	return Tray.part(
		name,
		parent,
		Vector3.new(height, diameter, diameter),
		color,
		partFrame * CFrame.Angles(0, 0, math.pi / 2),
		Enum.PartType.Cylinder
	)
end

local function createRoundPart(name: string, parent: Instance, partFrame: CFrame, size: Vector3, color: Color3): Part
	return Tray.part(name, parent, size, color, partFrame, Enum.PartType.Ball)
end

function Pastry.prepare(tray: Tray.Batch, recipeId: string)
	for i = 1, 3 do
		local moldFrame = wellFrame(tray, i)
		if recipeId == "Cupcake" then
			createDisc("Liner", tray.model, moldFrame * CFrame.new(0, 0.19, 0), 0.68, 0.24, wrapperColor)
			createDisc("LinerLip", tray.model, moldFrame * CFrame.new(0, 0.30, 0), 0.78, 0.12, wrapperColor)
		else
			createDisc("DonutBlank" .. i, tray.model, moldFrame * CFrame.new(0, 0.19, 0), 0.91, 0.17, flour)
			createDisc("CutterMark" .. i, tray.model, moldFrame * CFrame.new(0, 0.28, 0), 0.31, 0.014, metal)
		end
	end
end

function Pastry.fill(tray: Tray.Batch, bowl: Vector3, updateBatterRemaining: (number) -> ())
	local bowlFrame = CFrame.new(bowl + Vector3.new(0, 0.30, 0))
	local portionCup = createRoundPart(
		"BatterPortionCup",
		tray.model,
		bowlFrame,
		Vector3.new(0.44, 0.30, 0.38),
		Color3.fromRGB(184, 143, 158)
	)
	local batterPortion = createRoundPart(
		"BatterPortion",
		tray.model,
		bowlFrame * CFrame.new(0, 0.13, 0),
		Vector3.new(0.38, 0.09, 0.31),
		flour
	)
	local aisleSide = bowlFrame * CFrame.new(0, 0.08, 0.92)
	Tray.tween(batterPortion, 0.12, Enum.EasingStyle.Quad, { CFrame = aisleSide * CFrame.new(0, 0.13, 0) })
	Tray.tween(portionCup, 0.12, Enum.EasingStyle.Quad, { CFrame = aisleSide }).Completed:Wait()
	for i = 1, 3 do
		if not portionCup.Parent then
			return
		end
		local mold = wellFrame(tray, i)
		local pourFrame = mold * CFrame.new(0, 0.99, 0.04) * CFrame.Angles(0, 0, math.rad(-22))
		local moveTime = if i == 1 then 0.25 else 0.115
		Tray.tween(batterPortion, moveTime, Enum.EasingStyle.Quad, { CFrame = pourFrame * CFrame.new(0, 0.13, 0) })
		Tray.tween(portionCup, moveTime, Enum.EasingStyle.Quad, { CFrame = pourFrame }).Completed:Wait()
		if not portionCup.Parent then
			return
		end
		local cupLip = (pourFrame * CFrame.new(0.16, 0.012, 0)).Position
		local moldBottom = (mold * CFrame.new(0.11, 0.38, 0.04)).Position
		local batterStream = createRoundPart(
			"BatterStream",
			tray.model,
			CFrame.lookAt((cupLip + moldBottom) / 2, cupLip) * CFrame.Angles(math.pi / 2, 0, 0),
			Vector3.new(0.12, (cupLip - moldBottom).Magnitude + 0.08, 0.11),
			flour
		)
		local batter = createRoundPart(
			"CupcakeBatter",
			tray.model,
			mold * CFrame.new(0, 0.34, 0),
			Vector3.new(0.18, 0.055, 0.18),
			flour
		)
		updateBatterRemaining((3 - i) / 3)
		Tray.tween(batter, 0.18, Enum.EasingStyle.Quad, { Size = Vector3.new(0.74, 0.18, 0.74) }).Completed:Wait()
		batterStream:Destroy()
	end
	portionCup:Destroy()
	batterPortion:Destroy()
end

function Pastry.cut(tray: Tray.Batch, wellIndex: number)
	local doughRound = tray.model:FindFirstChild("DonutBlank" .. wellIndex)
	local cutGuide = tray.model:FindFirstChild("CutterMark" .. wellIndex)
	if doughRound then
		doughRound:Destroy()
	end
	if cutGuide then
		cutGuide:Destroy()
	end
	local donutFrame = wellFrame(tray, wellIndex)
	for partIndex = 1, 14 do
		local angle = partIndex * math.pi / 7
		local offset = CFrame.new(math.cos(angle) * 0.294, 0.215, math.sin(angle) * 0.294)
		createRoundPart("DonutDough", tray.model, donutFrame * offset, Vector3.new(0.35, 0.205, 0.35), flour):SetAttribute(
			"Ring",
			wellIndex
		)
	end
	local donutCenter = createRoundPart(
		"DonutCutout",
		tray.model,
		donutFrame * CFrame.new(0, 0.24, 0),
		Vector3.new(0.30, 0.16, 0.30),
		flour
	)
	Tray.tween(donutCenter, 0.44, Enum.EasingStyle.Quad, {
		CFrame = donutFrame * CFrame.new(0, 0.73, -0.4),
		Transparency = 1,
	}).Completed
		:Once(function()
			donutCenter:Destroy()
		end)
end

function Pastry.bake(tray: Tray.Batch, duration: number)
	for _, item in tray.model:GetChildren() do
		if item:IsA("BasePart") and item.Name == "CupcakeBatter" then
			Tray.tween(item, duration, Enum.EasingStyle.Sine, {
				CFrame = item.CFrame * CFrame.new(0, 0.12, 0),
				Size = Vector3.new(0.81, 0.45, 0.81),
				Color = bakedColor,
			})
		elseif item:IsA("BasePart") and item.Name == "DonutDough" then
			Tray.tween(item, duration, Enum.EasingStyle.Sine, {
				CFrame = item.CFrame * CFrame.new(0, 0.025, 0),
				Size = Vector3.new(0.37, 0.25, 0.37),
				Color = bakedColor,
			})
		end
	end
end

local function coatRing(
	tray: Tray.Batch,
	wellIndex: number,
	flavor: string,
	dipOffset: Vector3,
	ringParts: { [BasePart]: CFrame }
)
	local ringFrame = wellFrame(tray, wellIndex)
	local glaze = Config.glazes[flavor].color
	local function registerRingPart(item: BasePart, restFrame: CFrame)
		item:SetAttribute("Ring", wellIndex)
		item:SetAttribute("Glaze", flavor)
		ringParts[item] = restFrame
	end
	for partIndex = 1, 14 do
		local angle = partIndex * math.pi / 7
		local restFrame = ringFrame * CFrame.new(math.cos(angle) * 0.294, 0.31, math.sin(angle) * 0.294)
		local icing =
			createRoundPart("FinishGlaze", tray.model, restFrame + dipOffset, Vector3.new(0.36, 0.14, 0.36), glaze)
		registerRingPart(icing, restFrame)
	end
	local toppingCount = if flavor == "Cocoa" then 8 else 4
	local toppingColor = if flavor == "Vanilla"
		then metal
		elseif flavor == "Cocoa" then Color3.fromRGB(64, 35, 31)
		else cream
	for j = 1, toppingCount do
		local angle = j * 2 * math.pi / toppingCount + wellIndex * 0.21
		local restFrame = ringFrame
			* CFrame.new(math.cos(angle) * 0.31, 0.391, math.sin(angle) * 0.31)
			* CFrame.Angles(0, angle, 0)
		registerRingPart(
			Tray.part(
				"FinishDrizzle",
				tray.model,
				Vector3.new(0.12, 0.032, 0.047),
				toppingColor,
				restFrame + dipOffset,
				nil
			),
			restFrame
		)
	end
end

function Pastry.dip(tray: Tray.Batch, flavor: string): boolean
	local glazeBowl = Config.glazes[flavor].position
	for wellIndex = 1, 3 do
		if not tray.model.Parent then
			return false
		end
		local ringParts: { [BasePart]: CFrame } = {}
		for _, item in tray.model:GetChildren() do
			if item:IsA("BasePart") and item:GetAttribute("Ring") == wellIndex then
				ringParts[item] = item.CFrame
			end
		end
		local center = wellFrame(tray, wellIndex).Position + Vector3.new(0, 0.24, 0)
		local dipOffset = glazeBowl - center - Vector3.new(0, 0.13, 0)
		local liftOffset = dipOffset + Vector3.new(0, 0.55, 0)
		local function moveRing(offset: Vector3, duration: number)
			for item, restFrame in ringParts do
				Tray.tween(item, duration, Enum.EasingStyle.Sine, { CFrame = restFrame + offset })
			end
		end
		moveRing(liftOffset, 0.28)
		task.wait(0.29)
		if not tray.model.Parent then
			return false
		end
		moveRing(dipOffset, 0.14)
		task.wait(0.15)
		if not tray.model.Parent then
			return false
		end

		-- Replace only this ring's coating while it is in the bowl.
		for item in ringParts do
			if item:GetAttribute("Glaze") then
				ringParts[item] = nil
				item:Destroy()
			end
		end
		coatRing(tray, wellIndex, flavor, dipOffset, ringParts)
		moveRing(liftOffset, 0.14)
		task.wait(0.15)
		if not tray.model.Parent then
			return false
		end
		moveRing(Vector3.zero, 0.26)
		task.wait(0.27)
	end
	return tray.model.Parent ~= nil
end

local function getOrCreateRoundPart(name: string, parent: Model, partFrame: CFrame, size: Vector3, color: Color3): Part
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Part") then
		return existing
	end
	return createRoundPart(name, parent, partFrame, size, color)
end

function Pastry.clearPipe(tray: Tray.Batch)
	for _, name in { "PipingBag", "PipingTip" } do
		local item = tray.model:FindFirstChild(name)
		if item then
			item:Destroy()
		end
	end
end

function Pastry.pipe(tray: Tray.Batch, wellIndex: number, progress: number)
	local cupcakeFrame = wellFrame(tray, wellIndex)
	for tier = 1, 3 do
		local fraction = math.clamp(progress * 3 - (tier - 1), 0, 1)
		if fraction > 0 then
			local width = 0.78 - (tier - 1) * 0.178
			local base = Vector3.new(0.07, 0.06, 0.07)
			local final = Vector3.new(width, 0.24, width)
			local icingFrame = cupcakeFrame * CFrame.new(0, 0.64 + (tier - 1) * 0.135, 0)
			local icing = getOrCreateRoundPart(
				("Frost%d_%d"):format(wellIndex, tier),
				tray.model,
				icingFrame,
				base,
				strawberry:Lerp(cream, (tier - 1) * 0.095)
			)
			Tray.tween(icing, 0.08, Enum.EasingStyle.Quad, { Size = base:Lerp(final, fraction) })
		end
	end
	if progress >= 1 then
		local fruit = getOrCreateRoundPart(
			"Berry" .. wellIndex,
			tray.model,
			cupcakeFrame * CFrame.new(0, 1.04, 0),
			Vector3.new(0.20, 0.27, 0.20),
			berry
		)
		getOrCreateRoundPart(
			"Leaf" .. wellIndex,
			tray.model,
			fruit.CFrame * CFrame.new(0, 0.14, 0.025),
			Vector3.new(0.14, 0.04, 0.11),
			Color3.fromRGB(95, 138, 85)
		)
		Pastry.clearPipe(tray)
		return
	end
	local angle = progress * math.pi * 5
	local center = cupcakeFrame
		* CFrame.new(
			math.cos(angle) * (0.20 - 0.13 * progress),
			0.77 + progress * 0.32,
			math.sin(angle) * (0.20 - 0.13 * progress)
		)
	local bagFrame = center * CFrame.new(0.12, 0.41, 0) * CFrame.Angles(0, 0, -0.28)
	local pipingBag = getOrCreateRoundPart(
		"PipingBag",
		tray.model,
		bagFrame,
		Vector3.new(0.37, 0.66, 0.39),
		Color3.fromRGB(251, 204, 219)
	)
	local pipingTip = getOrCreateRoundPart("PipingTip", tray.model, center, Vector3.new(0.11, 0.19, 0.11), metal)
	Tray.tween(pipingBag, 0.075, Enum.EasingStyle.Linear, { CFrame = bagFrame })
	Tray.tween(pipingTip, 0.075, Enum.EasingStyle.Linear, { CFrame = center })
end

return Pastry
