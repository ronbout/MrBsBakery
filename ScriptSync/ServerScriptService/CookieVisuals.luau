--!strict
local RunService = game:GetService("RunService")
local Clearance=require(game:GetService("ReplicatedStorage"):WaitForChild("source"):WaitForChild("BakeryTrayClearance"))
local TweenService = game:GetService("TweenService")

local COOKIE_BODY = Color3.fromRGB(240, 193, 121)
local GOLDEN_COOKIE = Color3.fromRGB(186, 97, 39)
local CHOCOLATE = Color3.fromRGB(81, 42, 34)
local PAPER = Color3.fromRGB(255, 235, 198)
local TRAY = Color3.fromRGB(102, 67, 71)

local chipOffsets = {
	Vector2.new(-.18, -.15), Vector2.new(.15, -.19),
	Vector2.new(.21, .12), Vector2.new(-.18, .15), Vector2.new(.02, .03),
}

type Portion = { body: Part, chips: {Part} }
export type Batch = { model: Model, base: Part, portions: {[number]: Portion}, carryWeld: Weld?, clearance: RBXScriptConnection?, carryMarker: ObjectValue? }

local CookieVisuals = {}

local function part(name: string, parent: Instance, size: Vector3, color: Color3, cf: CFrame, shape: Enum.PartType?): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = cf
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

local function tween(item: BasePart, duration: number, style: Enum.EasingStyle, goals: {[string]: any})
	local animation = TweenService:Create(item, TweenInfo.new(duration, style, Enum.EasingDirection.Out), goals)
	animation:Play()
	return animation
end

function CookieVisuals.make(parent: Instance, cf: CFrame, recipe: string?): Batch
	local model = Instance.new("Model")
	model.Name = "PastryTray"
	local base = part("Pan", model, Vector3.new(3.75, .12, 1.76), TRAY, cf)
	model.PrimaryPart = base
	part("Parchment", model, Vector3.new(3.52, .06, 1.52), PAPER, cf * CFrame.new(0, .07, 0))
	for _, x in { -1.83, 1.83 } do
		part("PanRim", model, Vector3.new(.13, .21, 1.76), TRAY, cf * CFrame.new(x, .1, 0))
	end
	for _, z in { -.83, .83 } do
		part("PanRim", model, Vector3.new(3.75, .21, .10), TRAY, cf * CFrame.new(0, .1, z))
	end
	for i = 1, 3 do
		local well = cf * CFrame.new((i - 2) * 1.08, .11, 0) * CFrame.Angles(0, 0, math.pi / 2)
		if recipe == nil or recipe == "Cookie" then
			part("WellRim" .. i, model, Vector3.new(.016, .86, .86), Color3.fromRGB(185, 105, 107), well, Enum.PartType.Cylinder)
			part("Well" .. i, model, Vector3.new(.021, .69, .69), Color3.fromRGB(255, 206, 156), well, Enum.PartType.Cylinder)
		end
	end
	model.Parent = parent
	return { model = model, base = base, portions = {} }
end

function CookieVisuals.place(batch: Batch, cf: CFrame)
	if batch.carryMarker then batch.carryMarker:Destroy(); batch.carryMarker=nil end
	if batch.clearance then
		batch.clearance:Disconnect()
		batch.clearance=nil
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
	batch.model:PivotTo(cf)
end

function CookieVisuals.carry(batch: Batch, characterRoot: BasePart, ovenExit: Vector3?)
	local character=characterRoot.Parent :: Model
	local params,torso=Clearance.params(batch.model,character)
	local _,foodBounds=batch.model:GetBoundingBox()
	local foodHeight=math.clamp(foodBounds.Y-.22,.20,.85)
	local offset=Clearance.choose(characterRoot.CFrame,Vector3.zero,foodHeight,params,torso)
	if not offset and ovenExit then
		-- Face the aisle in place when standing against the oven.
		local facing=CFrame.lookAt(characterRoot.Position,characterRoot.Position+ovenExit)
		offset=Clearance.choose(facing,Vector3.zero,foodHeight,params,torso)
		if offset then characterRoot.CFrame=facing end
	end
	local gripOffset=offset or Clearance.normalGrip
	CookieVisuals.place(batch,characterRoot.CFrame*gripOffset)
	for _, item in batch.model:GetChildren() do
		if item:IsA("BasePart") and item ~= batch.base then
			local joint=Instance.new("WeldConstraint")
			joint.Part0=batch.base
			joint.Part1=item
			joint.Parent=batch.model
			item.Anchored=false
		end
	end
	local grip=Instance.new("Weld")
	grip.Name="TrayGrip"
	grip.Part0=characterRoot
	grip.Part1=batch.base
	grip.C0=gripOffset
	grip.Parent=batch.model
	batch.carryWeld=grip
	batch.base.Anchored=false
	local marker=Instance.new("ObjectValue")
	marker.Name="BakeryTrayGrip"
	marker.Value=grip
	marker:SetAttribute("FoodHeight",foodHeight)
	marker.Parent=characterRoot
	batch.carryMarker=marker
	local elapsed=0
	batch.clearance=RunService.Heartbeat:Connect(function(dt)
		if not grip.Parent or not characterRoot.Parent then
			if batch.clearance then batch.clearance:Disconnect(); batch.clearance=nil end
			if batch.carryMarker then batch.carryMarker:Destroy(); batch.carryMarker=nil end
			return
		end
		elapsed+=dt
		if elapsed<.05 then return end
		local velocity=characterRoot.AssemblyLinearVelocity*Vector3.new(1,0,1)
		local ahead=velocity*math.min(.11,1.65/math.max(1,velocity.Magnitude))
		local rootFrame=characterRoot.CFrame
		-- Prediction should pick a reachable flat grip, never force a lift
		-- when the current chest-height pose still has physical clearance.
		local choice=Clearance.choose(rootFrame,ahead,foodHeight,params,torso,.46)
			or Clearance.choose(rootFrame,Vector3.zero,foodHeight,params,torso,.46)
			or Clearance.choose(rootFrame,ahead,foodHeight,params,torso,.64)
			or Clearance.choose(rootFrame,Vector3.zero,foodHeight,params,torso,.64)
		if choice and choice~=grip.C0 then
			local eased=grip.C0:Lerp(choice,math.min(1,elapsed*16))
			grip.C0=if Clearance.clear(characterRoot.CFrame*eased,foodHeight,params,torso) then eased else choice
		end
		elapsed=0
	end)
end

function CookieVisuals.addChips(parent: Instance, bowl: CFrame, outlet: Vector3)
	for i, offset in chipOffsets do
		local position=bowl*CFrame.new(offset.X*1.9,.315,offset.Y*1.9)
		local start=CFrame.new(outlet+Vector3.new(offset.X*.48,0,offset.Y*.48))
		local chip=part("DoughMixIn",parent,Vector3.new(.18,.10,.17),CHOCOLATE,start,Enum.PartType.Ball)
		chip.Transparency=1
		task.delay((i-1)*.064,function()
			if chip.Parent then
				chip.Transparency=0
				tween(chip,.26,Enum.EasingStyle.Quad,{CFrame=position})
			end
		end)
	end
end

function CookieVisuals.guide(batch: Batch, filled: {[number]: boolean})
	local highlight=true
	for i=1,3 do
		local rim=batch.model:FindFirstChild("WellRim"..i)
		if not filled[i] and rim and rim:IsA("BasePart") then
			rim.Color=if highlight then Color3.fromRGB(95,150,116) else Color3.fromRGB(185,105,107)
			rim.Size=if highlight then Vector3.new(.016,.96,.96) else Vector3.new(.016,.86,.86)
			highlight=false
		end
	end
end

function CookieVisuals.scoop(batch: Batch, index: number, bowl: CFrame)
	local cf = batch.base.CFrame * CFrame.new((index - 2) * 1.08, .36, 0)
	for _, name in {"WellRim", "Well"} do
		local guide = batch.model:FindFirstChild(name .. index)
		if guide then guide:Destroy() end
	end
	local source = bowl * CFrame.new(0, .37, 0)
	local hover = cf * CFrame.new(0, .75, 0)
	local body = part("DoughScoop" .. index, batch.model, Vector3.new(.62, .55, .62), COOKIE_BODY, source, Enum.PartType.Ball)
	local chips: {Part} = {}
	local flights: {{item: Part, above: CFrame, landed: CFrame}} = {}
	for i, offset in chipOffsets do
		local delta = CFrame.new(offset.X * .77, .235, offset.Y * .77)
		local chip = part("ChocolateChip" .. i, batch.model, Vector3.new(.112, .087, .118), CHOCOLATE,
			source * delta, Enum.PartType.Ball)
		table.insert(chips, chip)
		table.insert(flights, { item = chip, above = hover * delta, landed = cf * delta })
	end
	batch.portions[index] = { body = body, chips = chips }

	tween(body, .24, Enum.EasingStyle.Quad, { CFrame = hover })
	for _, flight in flights do
		tween(flight.item, .24, Enum.EasingStyle.Quad, { CFrame = flight.above })
	end
	task.delay(.24, function()
		if not body.Parent then return end
		tween(body, .25, Enum.EasingStyle.Bounce, { CFrame = cf, Size = Vector3.new(.76, .53, .76) })
		for _, flight in flights do
			tween(flight.item, .25, Enum.EasingStyle.Bounce, { CFrame = flight.landed })
		end
	end)
end

function CookieVisuals.slide(batch: Batch, target: CFrame, duration: number)
	local pivot=Instance.new("CFrameValue")
	pivot.Value=batch.base.CFrame
	pivot.Parent=batch.model
	pivot:GetPropertyChangedSignal("Value"):Connect(function()
		if batch.model.Parent then batch.model:PivotTo(pivot.Value) end
	end)
	local movement=tween(pivot,duration,Enum.EasingStyle.Quad,{Value=target})
	movement.Completed:Once(function() pivot:Destroy() end)
	return movement
end

function CookieVisuals.bake(batch: Batch, duration: number)
	for index, portion in batch.portions do
		local center = batch.base.CFrame * CFrame.new((index - 2) * 1.08, .22, 0)
		tween(portion.body, duration, Enum.EasingStyle.Sine, {
			CFrame = center, Size = Vector3.new(1.03, .22, .99), Color = GOLDEN_COOKIE,
		})
		for i, chip in portion.chips do
			local offset = chipOffsets[i]
			tween(chip, duration, Enum.EasingStyle.Sine, {
				CFrame = center * CFrame.new(offset.X * 1.5, .107, offset.Y * 1.5),
			})
		end
	end
end

function CookieVisuals.steam(parent: Instance, cf: CFrame)
	for i = -1, 1 do
		local start = cf * CFrame.new(i * .9, .34, 0)
		local puff = part("CookieSteam", parent, Vector3.new(.16, .17, .16), PAPER, start, Enum.PartType.Ball)
		puff.Transparency = .46
		tween(puff, 1.0, Enum.EasingStyle.Quad, {
			CFrame = start * CFrame.new(i * .2, 1.05, .15),
			Size = Vector3.new(.39, .36, .39), Transparency = 1,
		}).Completed:Once(function()
			puff:Destroy()
		end)
	end
end

CookieVisuals.part = part
CookieVisuals.tween = tween

return CookieVisuals
