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
local route = bakery:WaitForChild("CustomerRoute")
local ovens=Equipment.ovens

local PREP = CFrame.new(-4.1,3.57,-13.3)
local BOWL = PREP * CFrame.new(-2.8,.05,0)
local FINISH = CFrame.new(17.35,3.41,-12.73)
local FINISH_WAIT = CFrame.new(21.0,3.465,-13.65)*CFrame.Angles(0,math.pi/2,0)
local HANDOFF = {
	CFrame.new(-4.61,3.50,1.0)*CFrame.Angles(0,math.pi/2,0),
	CFrame.new(-2.61,3.50,1.0)*CFrame.Angles(0,math.pi/2,0),
}
local PARK = {CFrame.new(-22.55,3.13,-2.2), CFrame.new(-22.55,3.13,-4.65)}
local PANTRY = Vector3.new(-19.7,3.45,-11.9)

local menu = {
	Cookie = {name="Chocolate-chip cookies", price=12, bake=13},
	Cupcake = {name="Strawberry cupcakes", price=16, bake=14},
	Donut = {name="Frosted donuts", price=15, bake=13},
}
type Recipe = "Cookie" | "Cupcake" | "Donut"
type Order = {
	id: number, slot: number, recipe: Recipe, flavor: string, phase: string, step: string,
	customer: Model, bubble: BillboardGui?, tray: Tray.Batch?, filled: {[number]: boolean},
	count: number, duration: number, endsAt: number, holdAt: number?, recovery: string?,
	stocked: boolean?, mixProgress: number?, mixAngle: number?, finishPhase: string?, waitingTarget: Part?,
	glaze: string?, pickup: ClickDetector?, oven: number?, frost: {number}, pipeIndex: number?, pipeRevision: number?,
}
local orders: {[number]: Order} = {}
local ovenOrders: {[number]: Order} = {}
local saleCount = 0
local baker: Player? = nil
local selectedId: number?=nil
local explicitId: number?=nil
local swapping=false

local remote = Instance.new("RemoteEvent")
remote.Name = "BakeryAction"
remote.Parent = ReplicatedStorage
local props = Instance.new("Folder")
props.Name = "OrderProps"
props.Parent = bakery

local function part(name: string, size: Vector3, color: Color3, cf: CFrame, shape: Enum.PartType?): Part
	return Tray.part(name, props, size, color, cf, shape)
end

local function prompt(name: string, position: Vector3, title: string): ProximityPrompt
	local point = part(name .. "Point",Vector3.one,Color3.new(),CFrame.new(position),nil)
	point.Transparency = 1
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ObjectText = title
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = 6.25
	p.Enabled = false
	p.Parent = point
	return p
end

local orderPrompts = {
	prompt("TakeLeft",Vector3.new(-3.4,3.45,-1.55),"Customer"),
	prompt("TakeRight",Vector3.new(3.2,3.45,-1.55),"Customer"),
}
for _,p in orderPrompts do p.MaxActivationDistance=4.75 end
local prepPrompt = prompt("Prep",Vector3.new(-4.1,3.5,-11.6),"Prep bench")
local ovenPrompts = {
	prompt("Oven1",Vector3.new(4.8,3,-9.7),"Oven"),
	prompt("Oven2",Config.secondOvenTransform:PointToWorldSpace(Vector3.new(4.8,3,-9.7)),"Second oven"),
}
for _,p in ovenPrompts do p.UIOffset=Vector2.new(106,-24) end
local pantryPrompt = prompt("Pantry",PANTRY,"Pantry")
local effects=Effects.new(props,pantryPrompt.Parent :: BasePart)
local shopPrompt = prompt("Upgrades",Config.shopPosition,"Equipment")
local finishPrompt = prompt("Finish",Vector3.new(17.35,3.48,-11.55),"Finishing bench")
local servePrompt = prompt("Serve",Vector3.new(-3.4,3.35,-1.2),"Pickup counter")
servePrompt.MaxActivationDistance=4.9
local recoverPrompts = {
	prompt("RecoverLeft",PARK[1].Position-Vector3.new(1.2,0,0),"Tray shelf"),
	prompt("RecoverRight",PARK[2].Position-Vector3.new(1.2,0,0),"Tray shelf"),
}

local doughBowl=part("PrepBowl",Vector3.new(1.65,.63,1.5),Color3.fromRGB(186,155,200),BOWL,Enum.PartType.Ball)
local dough = part("PrepDough",Vector3.new(1.38,.27,1.26),Color3.fromRGB(240,193,121),BOWL*CFrame.new(0,.19,0),Enum.PartType.Ball)
doughBowl.CanQuery=true
dough.CanQuery=true
local mixIns = Instance.new("Folder")
mixIns.Name = "MixIns"
mixIns.Parent = props

local shelf = part("RecoveryShelf",Vector3.new(4.25,.22,5.12),Color3.fromRGB(245,223,196),CFrame.new(-22.55,2.92,-3.42),nil)
shelf.CanCollide = true
for _, z in {-1.6,-5.35} do
	local leg = part("ShelfLeg",Vector3.new(.36,2.8,.47),Color3.fromRGB(143,192,170),CFrame.new(-23.2,1.4,z),nil)
	leg.CanCollide = true
end

local function hasFreeOven(): boolean
	return ovenOrders[1]==nil or (ovens[2]~=nil and ovenOrders[2]==nil)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then return root end
	return nil
end

local function within(player: Player, p: ProximityPrompt): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - (p.Parent :: BasePart).Position).Magnitude <= p.MaxActivationDistance + .35
end

local function firstWith(predicate: (Order) -> boolean): Order?
	local left = orders[1]
	local right = orders[2]
	if left and predicate(left) and (not right or not predicate(right) or left.id < right.id) then return left end
	if right and predicate(right) then return right end
	return nil
end

local function selectable(order: Order): boolean
	return order.phase~="Offer" and order.phase~="Paid"
end

local function selected(): Order?
	local focus=firstWith(function(order) return order.id==selectedId and selectable(order) end)
	return focus or firstWith(selectable)
end

local function eligibleFor(phase: string): (Order?, boolean)
	local left,right=orders[1],orders[2]
	local first=if left and left.phase==phase then left else nil
	local second=if right and right.phase==phase then right else nil
	if first and second then
		if explicitId==first.id then return first,false end
		if explicitId==second.id then return second,false end
		return nil,true
	end
	return first or second,false
end

local function carrying(): Order?
	return firstWith(function(order) return string.sub(order.phase,1,5) == "Carry" end)
end

local function onPrep(): Order?
	return firstWith(function(order) return order.phase=="Prep" or order.phase=="Settling" or order.phase=="Raw" end)
end

local function onFinish(): Order?
	return firstWith(function(order) return order.phase=="Finish" or order.phase=="Dipping" or order.phase=="Decorating" or order.phase=="Finished" end)
end

local function waitingAtFinish(): Order?
	return firstWith(function(order) return order.phase=="FinishWaiting" end)
end

local function title(order: Order): string
	return if order.recipe~="Donut" then menu[order.recipe].name elseif order.flavor=="Cocoa" then "Cocoa crunch donuts" else order.flavor .. " donuts"
end

local function sign(order: Order, message: string)
	if order.bubble then order.bubble:Destroy() end
	local head = order.customer:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(175,34)
	bubble.StudsOffset = Vector3.new(0,2.07,0)
	bubble.MaxDistance = 18
	bubble.AlwaysOnTop = true
	bubble.Adornee = head
	bubble.Parent = order.customer
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1,1)
	label.BackgroundColor3 = Color3.fromRGB(255,241,222)
	label.TextColor3 = Color3.fromRGB(115,44,67)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.Text = message
	label.Parent = bubble
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0,11)
	corner.Parent = label
	order.bubble = bubble
end

local function setPrompt(p: ProximityPrompt, action: string?)
	p.Enabled = action ~= nil
	if action then p.ActionText=action end
end

local function publish()
	local focus=selected()
	selectedId=if focus then focus.id else nil
	if explicitId~=selectedId then explicitId=nil end
	local held = carrying()
	local prep = onPrep()
	local finish = onFinish()
	local waiting,choosePrep=eligibleFor("Stocked")
	local ingredients,choosePantry=eligibleFor("Accepted")
	setPrompt(pantryPrompt,if ingredients then "Collect ingredients" elseif choosePantry then "Choose an order ticket" else nil)
	local prepAction: string? = nil
	if prep then
		if prep.phase=="Prep" and not held then prepAction="Prepare " .. string.lower(prep.recipe=="Cookie" and "cookies" or prep.recipe.."s") end
		if prep.phase=="Raw" and not held and hasFreeOven() then prepAction="Pick up tray" end
	elseif not held then
		if waiting then
			prepAction="Start " .. string.lower(if waiting.recipe=="Cookie" then "cookies" else waiting.recipe.."s")
		elseif choosePrep then
			prepAction="Choose an order ticket"
		end
	end
	setPrompt(prepPrompt,prepAction)
	for i,p in ovenPrompts do
		local occupying=ovenOrders[i]
		local ovenAction: string? = nil
		if ovens[i] then
			if not occupying and held and held.phase=="CarryRaw" then ovenAction="Load oven"
			elseif occupying and occupying.phase=="Baking" then ovenAction="Watch bake"
			elseif occupying and occupying.phase=="Ready" and not held then ovenAction="Pull tray" end
		end
		setPrompt(p,ovenAction)
	end
	local finishAction: string? = nil
	finishPrompt.ObjectText="Finishing bench"
	if held and held.phase=="CarryBaked" then
		if finish then
			finishPrompt.ObjectText="Finishing bench occupied"
			if not waitingAtFinish() then finishAction="Set spare tray aside" end
		else
			finishAction="Set tray down"
		end
	elseif not held then
		if finish and finish.phase=="Finish" then finishAction="Finish pastries"
		elseif not finish and waitingAtFinish() then finishAction="Finish waiting tray" end
	end
	setPrompt(finishPrompt,if not swapping then finishAction else nil)
	setPrompt(servePrompt,if held and held.phase=="CarryDone" then "Serve " .. string.lower(if held.recipe=="Cookie" then "cookies" else held.recipe.."s") else nil)

	local snapshot = {}
	local active = 0
	for slot=1,2 do
		local order = orders[slot]
		setPrompt(orderPrompts[slot],if (not held or held.phase~="CarryDone") and order and order.phase=="Offer" then "Take order" else nil)
		setPrompt(recoverPrompts[slot],if order and order.phase=="Recover" and not held and (order.recovery~="CarryRaw" or hasFreeOven()) then "Recover tray" else nil)
		if order then
			if order.phase~="Offer" and order.phase~="Paid" then active += 1 end
			if order.phase=="Offer" then
				table.insert(snapshot,{id=order.id,slot=slot,phase="Offer",name="Customer waiting"})
			else
				table.insert(snapshot,{id=order.id,slot=slot,recipe=order.recipe,flavor=order.flavor,name=title(order),
					phase=order.phase,step=order.step,glaze=order.glaze,endsAt=order.endsAt,duration=order.duration,oven=order.oven,
					stocked=order.stocked==true,selected=order.id==selectedId,mixProgress=order.mixProgress or 0,
					filled={order.filled[1]==true,order.filled[2]==true,order.filled[3]==true},count=order.count,frost=order.frost})
			end
		end
	end
	route:SetAttribute("ActiveOrders",active)
	route:SetAttribute("OvenOrder",if ovenOrders[1] then ovenOrders[1].id else nil)
	route:SetAttribute("SecondOvenOrder",if ovenOrders[2] then ovenOrders[2].id else nil)
	route:SetAttribute("Sales",saleCount)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("BakeryOrders",HttpService:JSONEncode(snapshot))
		player:SetAttribute("HasFreeOven",hasFreeOven())
	end
end

local function stillActive(o: Order): boolean
	return orders[o.slot]==o and o.tray ~= nil
end

local function park(o: Order, previous: string)
	local tray = o.tray
	if not tray then return end
	Tray.place(tray,PARK[o.slot])
	o.phase="Recover"
	o.recovery=previous
end

local function carry(o: Order, player: Player, newPhase: string, ovenExit: Vector3?): boolean
	local root = rootOf(player)
	local tray = o.tray
	if not root or not tray or carrying() then return false end
	Tray.carry(tray,root,ovenExit)
	o.phase=newPhase
	o.recovery=nil
	return true
end

local function open(player: Player, order: Order, station: string, removal: boolean?)
	if station=="Prep" or station=="PrepMix" or station=="Finish" then
		selectedId=order.id
		publish()
	end
	remote:FireClient(player,"Focus",order.id,station,removal)
end

local function release(order: Order)
		local slot=order.oven
	if slot and ovenOrders[slot]==order then
		ovenOrders[slot]=nil
		ovens[slot].reset()
		order.oven=nil
	end
	if order==onPrep() then
		mixIns:ClearAllChildren()
		order.holdAt=nil
		doughBowl.Transparency=0
		if order.recipe=="Cupcake" then effects.run(false); effects.mix(0,0,false) end
	end
	if order.tray then order.tray.model:Destroy(); order.tray=nil end
	order.pickup=nil
	order.holdAt=nil
end

for slot, p in orderPrompts do
	p.Triggered:Connect(function(player)
		local order=orders[slot]
		local root=rootOf(player)
		local held=carrying()
		if player~=baker or not Progress.current(player) or not root or root.Position.Z>0 or (held and held.phase=="CarryDone") or not order or order.phase~="Offer" or not within(player,p) then return end
		if Equipment.takeCocoaOrder() then
			order.recipe="Donut"
			order.flavor="Cocoa"
			order.duration=menu.Donut.bake
			order.customer:SetAttribute("Recipe","Donut")
			order.customer:SetAttribute("Flavor","Cocoa")
		end
		order.phase="Accepted"
		if order.bubble then order.bubble:Destroy(); order.bubble=nil end
		publish()
	end)
end

pantryPrompt.Triggered:Connect(function(player)
	if player~=baker or not within(player,pantryPrompt) then return end
	local order=eligibleFor("Accepted")
	local root=rootOf(player)
	if not root or not order then return end
	selectedId=order.id
	order.phase="Stocked"
	order.stocked=true
	effects.collect(root,order.recipe,false)
	publish()
end)

prepPrompt.Triggered:Connect(function(player)
	if player~=baker or carrying() or not within(player,prepPrompt) then return end
	local order=onPrep()
	if not order then
		order=eligibleFor("Stocked")
		if not order then return end
		selectedId=order.id
		order.tray=Tray.make(props,PREP,order.recipe)
		order.tray.model.Name="Tray_" .. order.id
		order.tray.model:SetAttribute("Recipe",order.recipe)
		order.phase="Prep"
		order.step=if order.recipe=="Cookie" then "Chips" elseif order.recipe=="Cupcake" then "Mix" else "Cut"
		mixIns:ClearAllChildren()
		dough.Transparency=if order.recipe=="Cookie" then 0 else 1
		doughBowl.Transparency=if order.recipe=="Cupcake" then 1 else 0
		if order.recipe=="Cupcake" then effects.mix(0,0,true) end
		if order.recipe~="Cookie" then Pastry.prepare(order.tray,order.recipe) end
		publish()
	end
	if order.phase=="Prep" then open(player,order,if order.recipe=="Cupcake" then "PrepMix" else "Prep")
	elseif order.phase=="Raw" and hasFreeOven() and carry(order,player,"CarryRaw") then
		mixIns:ClearAllChildren()
		doughBowl.Transparency=0
		publish()
	end
end)

local function settle(o: Order, state: string, waitSeconds: number)
	local transition = if state=="Raw" then "Settling" else "Decorating"
	o.phase=transition
	publish()
	task.delay(waitSeconds,function()
		if stillActive(o) and o.phase==transition then o.phase=state; publish() end
	end)
end

local function startBake(order: Order, player: Player, slot: number)
	local tray = order.tray
	if not tray then return end
	local oven=ovens[slot]
	ovenOrders[slot]=order
	order.oven=slot
	order.phase="Loading"
	oven.light("Load")
	publish()
	open(player,order,"Oven"..slot)
	-- Keep the tray outside the door swing until the hinge is fully down.
	Tray.place(tray,oven.transfer)
	if not oven.moveDoor(true) or not stillActive(order) then return end
	Tray.place(tray,oven.mouth)
	Tray.slide(tray,oven.inside,.52).Completed:Wait()
	if not stillActive(order) then return end
	Tray.place(tray,oven.inside)
	if not oven.moveDoor(false) or not stillActive(order) then return end
	remote:FireClient(player,"OvenDone",order.id,"Oven"..slot)
	order.phase="Baking"
	order.duration=if saleCount==0 then 8 else menu[order.recipe].bake
	order.endsAt=workspace:GetServerTimeNow()+order.duration
	oven.light("Baking")
	if order.recipe=="Cookie" then Tray.bake(tray,order.duration*.85) else Pastry.bake(tray,order.duration*.85) end
	publish()
	task.delay(order.duration,function()
		if not stillActive(order) or ovenOrders[slot]~=order or order.phase~="Baking" then return end
		order.phase="Ready"
		order.endsAt=0
		oven.light("Ready")
		publish()
	end)
end

local function pull(order: Order, player: Player, slot: number)
	local tray = order.tray
	if not tray then return end
	local oven=ovens[slot]
	order.phase="Unloading"
	publish()
	open(player,order,"Oven"..slot,true)
	if not oven.moveDoor(true) or not stillActive(order) then return end
	Tray.slide(tray,oven.mouth,.45).Completed:Wait()
	if not stillActive(order) then return end
	Tray.steam(props,oven.mouth)
	local nextPhase=if order.recipe=="Cookie" then "CarryDone" else "CarryBaked"
	if not within(player,ovenPrompts[slot]) or not carry(order,player,nextPhase,oven.exit) then
		-- Walking away, resetting, or picking up other work leaves this batch in its oven.
		Tray.slide(tray,oven.inside,.35).Completed:Wait()
		if not stillActive(order) then return end
		Tray.place(tray,oven.inside)
		if not oven.moveDoor(false) or not stillActive(order) then return end
		order.phase="Ready"
		publish()
		remote:FireClient(player,"OvenDone",order.id,"Oven"..slot)
		return
	end
	publish()
	remote:FireClient(player,"OvenDone",order.id,"Oven"..slot,true)
	if not oven.moveDoor(false) or not stillActive(order) then return end
	ovenOrders[slot]=nil
	order.oven=nil
	oven.light("Idle")
	publish()
end

for slot,p in ovenPrompts do
	p.Triggered:Connect(function(player)
		if player~=baker or not ovens[slot] or not within(player,p) then return end
		local held=carrying()
		local occupying=ovenOrders[slot]
		if not occupying and held and held.phase=="CarryRaw" then startBake(held,player,slot)
		elseif occupying and occupying.phase=="Ready" and not held then pull(occupying,player,slot)
		elseif occupying and occupying.phase=="Baking" then open(player,occupying,"Watch"..slot) end
	end)
end

local function disarmPickup(order: Order)
	if order.pickup then
		local surface=order.pickup.Parent
		if surface then surface:Destroy() end
		order.pickup=nil
	end
end

local function pickupFinished(player: Player, order: Order)
	local tray=order.tray
	local root=rootOf(player)
	if player~=baker or not root or not tray or not order.pickup or onFinish()~=order
		or (root.Position-tray.base.Position).Magnitude>8 then return end
	local glazed=order.recipe=="Donut" and order.phase=="Finish" and order.glaze~=nil
	local frosted=order.recipe=="Cupcake" and order.phase=="Finished"
	if not glazed and not frosted then return end
	if carrying() then remote:FireClient(player,"HandsFull"); return end
	if glazed and order.glaze~=order.flavor then remote:FireClient(player,"CheckTicket",order.id); return end
	disarmPickup(order)
	if carry(order,player,"CarryDone") then publish() end
end

local function armFinishedPickup(order: Order)
	local tray=order.tray
	if not tray or order.pickup then return end
	local height=if order.recipe=="Cupcake" then .98 else .64
	local surface=Tray.part("PickupSurface",tray.model,Vector3.new(3.92,height,1.94),
		Color3.new(),tray.base.CFrame*CFrame.new(0,height/2-.06,0),nil)
	surface.Transparency=1
	surface.CanQuery=true
	surface:SetAttribute("OrderId",order.id)
	local detector=Instance.new("ClickDetector")
	detector.MaxActivationDistance=8
	detector.Parent=surface
	order.pickup=detector
	detector.MouseClick:Connect(function(player) pickupFinished(player,order) end)
end

local exchange: (Player, Order) -> ()

local function clearWaitingTarget(order: Order)
	if order.waitingTarget then order.waitingTarget:Destroy(); order.waitingTarget=nil end
end

local function armWaitingTarget(order: Order)
	local tray=order.tray
	if not tray or order.waitingTarget then return end
	local target=Tray.part("WaitingTraySurface",tray.model,Vector3.new(3.88,.85,1.90),Color3.new(),
		tray.base.CFrame*CFrame.new(0,.36,0),nil)
	target.Transparency=1
	target.CanQuery=true
	target:SetAttribute("OrderId",order.id)
	order.waitingTarget=target
	local detector=Instance.new("ClickDetector")
	detector.MaxActivationDistance=12
	detector.Parent=target
	detector.MouseClick:Connect(function(player) exchange(player,order) end)
end

local function placeAtFinish(order: Order)
	local tray=order.tray
	if not tray then return end
	clearWaitingTarget(order)
	Tray.place(tray,FINISH)
	order.phase=order.finishPhase or "Finish"
	order.finishPhase=nil
	order.step=if order.recipe=="Cupcake" then "Pipe" else "Glaze"
	if order.phase=="Finished" or (order.recipe=="Donut" and order.glaze) then armFinishedPickup(order) end
	publish()
end

finishPrompt.Triggered:Connect(function(player)
	if player~=baker or swapping or not within(player,finishPrompt) then return end
	local occupant=onFinish()
	local held=carrying()
	if held then
		if held.phase~="CarryBaked" or not held.tray then return end
		if occupant then
			if waitingAtFinish() then return end
			Tray.place(held.tray,FINISH_WAIT)
			held.phase="FinishWaiting"
			armWaitingTarget(held)
			publish()
			remote:FireClient(player,"TraySetAside")
			return
		end
		placeAtFinish(held)
		open(player,held,"Finish")
	elseif occupant then
		if occupant.phase=="Finish" then open(player,occupant,"Finish") end
	else
		local waiting=waitingAtFinish()
		if waiting then
			placeAtFinish(waiting)
			open(player,waiting,"Finish")
		end
	end
end)

for slot,p in recoverPrompts do
	p.Triggered:Connect(function(player)
		local order=orders[slot]
		if player~=baker or not order or order.phase~="Recover" or not order.recovery or not within(player,p) then return end
		if order.recovery=="CarryRaw" and not hasFreeOven() then return end
		if carry(order,player,order.recovery) then publish() end
	end)
end

servePrompt.Triggered:Connect(function(player)
	local order=carrying()
	local root=rootOf(player)
	if player~=baker or not root or root.Position.Z>0 or not order or order.phase~="CarryDone" or not order.tray or not within(player,servePrompt) then return end
	if order.recipe=="Donut" and order.glaze~=order.flavor then return end
	if not order.customer.Parent then return end
	local price=if order.flavor=="Cocoa" and order.recipe=="Donut" then 21 else menu[order.recipe].price
	if not Progress.reward(player,price) then return end
	order.phase="Paid"
	Tray.place(order.tray,HANDOFF[order.slot])
	local servedTray=order.tray
	task.delay(1.65,function()
		if order.tray==servedTray and order.phase=="Paid" then servedTray.model:Destroy(); order.tray=nil end
	end)
	saleCount+=1
	player:SetAttribute("BakeryLastPrice",price)
	player:SetAttribute("BakerySales",saleCount)
	sign(order,"Thank you!")
	order.customer:SetAttribute("Served",true)
	publish()
end)

local function stopPipe(order: Order)
	if not order.pipeIndex then return end
	order.pipeIndex=nil
	order.pipeRevision=(order.pipeRevision or 0)+1
	if order.tray then Pastry.clearPipe(order.tray) end
end

exchange=function(player: Player, waiting: Order)
	if player~=baker or swapping or carrying() or not within(player,finishPrompt)
		or not stillActive(waiting) or waitingAtFinish()~=waiting then return end
	local occupant=onFinish()
	if not occupant then
		placeAtFinish(waiting)
		selectedId=waiting.id
		open(player,waiting,"Finish")
		return
	end
	if occupant.phase~="Finish" and occupant.phase~="Finished" then return end
	local outgoing,incoming=occupant.tray,waiting.tray
	if not outgoing or not incoming then return end

	swapping=true
	stopPipe(occupant)
	disarmPickup(occupant)
	clearWaitingTarget(waiting)
	occupant.finishPhase=occupant.phase
	occupant.phase="Swapping"
	waiting.phase="Swapping"
	publish()

	-- Lift the spare clear while the outgoing tray moves across the bench.
	Tray.slide(incoming,FINISH_WAIT+Vector3.new(0,1.77,0),.22)
	task.wait(.24)
	if stillActive(occupant) then
		Tray.slide(outgoing,FINISH_WAIT+Vector3.new(0,.17,0),.37)
		task.wait(.39)
	end
	if stillActive(waiting) then
		Tray.slide(incoming,FINISH+Vector3.new(0,1.45,0),.33)
		task.wait(.35)
		if stillActive(waiting) then
			Tray.slide(incoming,FINISH,.21)
			task.wait(.23)
		end
	end
	swapping=false
	if stillActive(occupant) then
		Tray.place(outgoing,FINISH_WAIT)
		occupant.phase="FinishWaiting"
		armWaitingTarget(occupant)
	end
	if stillActive(waiting) then
		placeAtFinish(waiting)
		selectedId=waiting.id
		if player==baker and within(player,finishPrompt) then
			open(player,waiting,"Finish")
			return
		end
	end
	publish()
end

local function startPipe(order: Order, player: Player, index: number)
	if order.pipeIndex==index or order.frost[index]>=1 then return end
	stopPipe(order)
	local tray=order.tray
	if not tray then return end
	order.pipeIndex=index
	local revision=(order.pipeRevision or 0)+1
	order.pipeRevision=revision
	task.spawn(function()
		local last=workspace:GetServerTimeNow()
		while stillActive(order) and order.phase=="Finish" and order.pipeRevision==revision
			and order.pipeIndex==index and within(player,finishPrompt) do
			local now=workspace:GetServerTimeNow()
			order.frost[index]=math.min(1,order.frost[index]+math.max(0,now-last)/1.02)
			last=now
			Pastry.pipe(tray,index,order.frost[index])
			if order.frost[index]>=1 then
				stopPipe(order)
				if order.frost[1]>=1 and order.frost[2]>=1 and order.frost[3]>=1 then
					order.phase="Decorating"
					publish()
					task.delay(.63,function()
						if not stillActive(order) or order.phase~="Decorating" then return end
						order.phase="Finished"
						armFinishedPickup(order)
						publish()
					end)
					return
				end
				break
			end
			publish()
			task.wait(.09)
		end
		if order.pipeRevision==revision then stopPipe(order) end
		if stillActive(order) then publish() end
	end)
end

local function stopMix(order: Order)
	if not order.holdAt then return end
	order.holdAt=nil
	effects.run(false)
end

local function startMix(order: Order,player: Player)
	if order.holdAt or not order.tray then return end
	local tray=order.tray
	local started=workspace:GetServerTimeNow()
	order.holdAt=started
	effects.run(true)
	task.spawn(function()
		local last=started
		while stillActive(order) and order.phase=="Prep" and order.holdAt==started and within(player,prepPrompt) do
			local now=workspace:GetServerTimeNow()
			local progress=math.min(1,(order.mixProgress or 0)+(now-last)/4.35)
			local speed=.28+.72*math.min(1,(now-started)/.64)
			order.mixAngle=(order.mixAngle or 0)+(now-last)*speed*19
			last=now
			order.mixProgress=progress
			effects.motorSpeed(speed)
			effects.mix(progress,order.mixAngle,true)
			if progress>=1 then
				order.holdAt=nil
				order.phase="Settling"
				order.step="Fill"
				publish()
				for i=1,6 do
					task.wait(.043)
					if not stillActive(order) then return end
					local deceleration=1-i/6
					order.mixAngle=(order.mixAngle or 0)+deceleration*.73
					effects.motorSpeed(deceleration)
					effects.mix(1,order.mixAngle,true)
				end
				effects.run(false)
				Pastry.fill(tray,Config.mixerBowl,effects.batterRemaining)
				if not stillActive(order) then return end
				order.count=3
				order.phase="Raw"
				publish()
				return
			end
			publish()
			task.wait(.055)
		end
		if order.holdAt==started then stopMix(order) end
	end)
end

remote.OnServerEvent:Connect(function(player, id, action, value)
	if player~=baker or typeof(id)~="number" or typeof(action)~="string" then return end
	if action=="Buy" then return end
	local order=firstWith(function(o) return o.id==id end)
	if not order then return end
	if action=="Select" then
		if selectable(order) and explicitId~=id then
			selectedId=id
			explicitId=id
			publish()
		end
		return
	end
	if action=="SwapWaitingTray" then exchange(player,order); return end
	if action=="PickupFinishedTray" then pickupFinished(player,order); return end
	if not order.tray then return end
	if action=="MixStop" then
		if order.step=="Mix" then stopMix(order) end
		return
	end
	if action=="PipeStop" and order.step=="Pipe" then stopPipe(order); return end
	local tray=order.tray
	local editingPrep=order.phase=="Prep" and within(player,prepPrompt)
	local editingFinish=order.phase=="Finish" and onFinish()==order and not carrying() and within(player,finishPrompt)
	if not editingPrep and not editingFinish then return end
	if action=="Chips" and editingPrep and order.step=="Chips" then
		order.step="ChipsFalling"
		effects.dispense()
		Tray.addChips(mixIns,BOWL,Config.chipOutlet)
		task.delay(.54,function()
			if stillActive(order) and order.phase=="Prep" and order.step=="ChipsFalling" then
				order.step="Scoop"
				Tray.guide(tray,order.filled)
				publish()
			end
		end)
	elseif action=="Well" and editingPrep and (order.step=="Scoop" or order.step=="Cut")
		and (value==1 or value==2 or value==3) and not order.filled[value] then
		order.filled[value]=true
		order.count+=1
		if order.step=="Scoop" then
			Tray.scoop(tray,value,BOWL)
			Tray.guide(tray,order.filled)
		else Pastry.cut(tray,value) end
		if order.count==3 then settle(order,"Raw",.58); return end
	elseif action=="MixStart" and editingPrep and order.step=="Mix" then
		startMix(order,player)
		return
	elseif action=="PipeStart" and editingFinish and order.step=="Pipe" and (value==1 or value==2 or value==3) then
		startPipe(order,player,value)
		return
	elseif action=="Glaze" and editingFinish and order.step=="Glaze"
		and (value=="Vanilla" or value=="Strawberry" or (value=="Cocoa" and Equipment.owns("Toppings"))) then
		order.phase="Dipping"
		disarmPickup(order)
		publish()
		if Pastry.dip(tray,value) and stillActive(order) then
			order.glaze=value
			order.phase="Finish"
			armFinishedPickup(order)
			publish()
		end
		return
	else
		return
	end
	publish()
end)

local function registerCustomer(customer: Model)
	local slot=customer:GetAttribute("CounterSlot")
	local id=customer:GetAttribute("OrderId")
	local recipe=customer:GetAttribute("Recipe") :: Recipe
	if (slot~=1 and slot~=2) or typeof(id)~="number" or not menu[recipe] then return end
	local function ready()
		if customer:GetAttribute("AtCounter") ~= true or orders[slot] or not customer.Parent then return end
		local order: Order={
			id=id,slot=slot,recipe=recipe,flavor=customer:GetAttribute("Flavor") :: string,
			phase="Offer",step="",customer=customer,filled={},frost={0,0,0},count=0,duration=menu[recipe].bake,endsAt=0,
		}
		orders[slot]=order
		sign(order,"Ready to order")
		publish()
	end
	customer:GetAttributeChangedSignal("AtCounter"):Connect(ready)
	ready()
end

bakery.ChildAdded:Connect(function(child) if child:IsA("Model") then registerCustomer(child) end end)
bakery.ChildRemoved:Connect(function(child)
	local order=firstWith(function(o) return o.customer==child end)
	if not order then return end
	release(order)
	orders[order.slot]=nil
	publish()
end)
for _,child in bakery:GetChildren() do if child:IsA("Model") then registerCustomer(child) end end

local function setup(player: Player)
	player:SetAttribute("BakerySales",0)
	player.CharacterRemoving:Connect(function()
		if player~=baker then return end
		for _, order in orders do stopMix(order); stopPipe(order) end
		local order=carrying()
		if order then park(order,order.phase) end
		publish()
	end)
	publish()
end

Players.PlayerAdded:Connect(setup)
local function setBaker(player: Player?)
	baker=player
	if player then publish(); return end
	for _, order in orders do stopMix(order); stopPipe(order) end
	selectedId=nil
	explicitId=nil
	for _, o in orders do
		if o.phase~="Offer" and o.phase~="Paid" then
			release(o)
			o.phase="Offer"; o.step=""; o.count=0; o.filled={}; o.frost={0,0,0}; o.glaze=nil; o.endsAt=0
			o.stocked=nil; o.mixProgress=nil; o.mixAngle=nil; o.finishPhase=nil; o.waitingTarget=nil
			sign(o,"Ready to order")
		end
	end
	saleCount=0
	publish()
end
for _,player in Players:GetPlayers() do setup(player) end
Equipment.start(remote,shopPrompt,within,setBaker,publish)
