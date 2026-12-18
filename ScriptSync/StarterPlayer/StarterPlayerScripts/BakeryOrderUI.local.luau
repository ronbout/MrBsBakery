--!strict
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("BakeryAction") :: RemoteEvent
local Config = require(ReplicatedStorage:WaitForChild("source"):WaitForChild("BakeryConfig"))
local cream = Color3.fromRGB(255, 243, 224)
local berry = Color3.fromRGB(116, 41, 64)
local pink = Color3.fromRGB(240, 174, 188)
local mint = Color3.fromRGB(185, 222, 196)
local shade = Color3.fromRGB(69, 39, 47)
local function screen(name: string, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function corners(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function panel(name: string, parent: Instance, size: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	corners(frame, 14)
	return frame
end

local function label(name: string, parent: Instance, size: UDim2, pos: UDim2, color: Color3, fontSize: number): TextLabel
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

local function button(name: string, parent: Instance, size: UDim2, color: Color3, ink: Color3): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.Size = size
	item.Text = name
	item.Font = Enum.Font.GothamBold
	item.TextSize = 16
	item.TextColor3 = ink
	item.BackgroundColor3 = color
	item.Parent = parent
	corners(item, 12)
	return item
end

local gui = screen("BakeryOrderHUD", Enum.ScreenInsets.CoreUISafeInsets)
local targetsGui = screen("PastryWells", Enum.ScreenInsets.DeviceSafeInsets)
targetsGui.Enabled = false

type Order = {
	id: number, slot: number, recipe: string, flavor: string, name: string, phase: string,
	step: string, glaze: string?, endsAt: number, duration: number, filled: {boolean}, count: number, frost: {number}, oven: number?,
	selected: boolean?, stocked: boolean?, mixProgress: number?,
}
type Ticket = {frame: Frame,title: TextLabel,stage: TextLabel,meter: Frame,fill: Frame,icon: Frame,mark: TextLabel,select: TextButton,outline: UIStroke,stock: TextLabel}
local orders: {Order} = {}
local tickets: {Ticket} = {}
local palette = {
	Cookie=Color3.fromRGB(200,133,69),
	Cupcake=Color3.fromRGB(195,103,139),
	Donut=Color3.fromRGB(172,120,153),
}
local marks = {Cookie="●",Cupcake="▲",Donut="○"}
local size = Vector2.new(215,72)

for i=1,2 do
	local card=panel("Ticket" .. i,gui,UDim2.fromOffset(size.X,size.Y),cream)
	card.AnchorPoint=Vector2.new(.5,0)
	local icon=panel("Food",card,UDim2.fromOffset(31,31),pink)
	icon.Position=UDim2.fromOffset(11,14)
	local mark=label("Kind",icon,UDim2.fromScale(1,1),UDim2.fromOffset(0,-1),cream,21)
	for j, point in {Vector2.new(8,9),Vector2.new(17,7),Vector2.new(11,17),Vector2.new(21,19)} do
		local chip=panel("Chip" .. j,icon,UDim2.fromOffset(4,4),shade)
		chip.Position=UDim2.fromOffset(point.X,point.Y)
	end
	local title=label("Recipe",card,UDim2.new(1,-53,0,20),UDim2.fromOffset(49,8),berry,14)
	title.TextXAlignment=Enum.TextXAlignment.Left
	title.TextTruncate=Enum.TextTruncate.AtEnd
	local stage=label("Stage",card,UDim2.new(1,-53,0,20),UDim2.fromOffset(49,27),shade,12)
	stage.Font=Enum.Font.GothamMedium
	stage.TextXAlignment=Enum.TextXAlignment.Left
	stage.TextTruncate=Enum.TextTruncate.AtEnd
	local meter=panel("BakeMeter",card,UDim2.new(1,-60,0,4),pink)
	meter.Position=UDim2.fromOffset(49,62)
	local fill=panel("Fill",meter,UDim2.fromScale(0,1),berry)
	local stock=label("Ingredients",card,UDim2.new(1,-58,0,15),UDim2.fromOffset(49,45),Color3.fromRGB(50,101,71),11)
	stock.Text="✓ Ingredients ready"
	stock.TextXAlignment=Enum.TextXAlignment.Left
	local outline=Instance.new("UIStroke")
	outline.Color=Color3.fromRGB(112,63,80)
	outline.Thickness=2
	outline.Transparency=.24
	outline.Parent=card
	local ticketAction=button("SelectOrder",card,UDim2.fromScale(1,1),cream,berry)
	ticketAction.Text=""
	ticketAction.AutoButtonColor=false
	ticketAction.BackgroundTransparency=1
	ticketAction.ZIndex=3
	ticketAction.Activated:Connect(function()
		local order=orders[i]
		if order and order.phase~="Offer" and order.phase~="Paid" then remote:FireServer(order.id,"Select") end
	end)
	tickets[i]={frame=card,title=title,stage=stage,meter=meter,fill=fill,icon=icon,mark=mark,
		select=ticketAction,outline=outline,stock=stock}
end

local walletBox=panel("Balance",gui,UDim2.fromOffset(90,32),berry)
walletBox.AnchorPoint=Vector2.new(1,0)
walletBox.Position=UDim2.new(1,-10,0,7)
local wallet=label("Coins",walletBox,UDim2.fromScale(1,1),UDim2.fromOffset(0,0),cream,13)
local receipt=panel("Receipt",gui,UDim2.fromOffset(240,32),mint)
receipt.AnchorPoint=Vector2.new(.5,0)
receipt.Position=UDim2.new(.5,0,0,81)
receipt.Visible=false
local paid=label("Paid",receipt,UDim2.fromScale(1,1),UDim2.fromOffset(0,0),shade,14)
local receipts=0

local control=panel("Station",gui,UDim2.fromOffset(324,90),cream)
control.AnchorPoint=Vector2.new(.5,1)
control.Position=UDim2.new(.5,0,1,-11)
control.Visible=false
local warningColor=Color3.fromRGB(255,224,181)
local warningStroke=Instance.new("UIStroke")
warningStroke.Color=Color3.fromRGB(161,81,43)
warningStroke.Transparency=.12
warningStroke.Enabled=false
warningStroke.Parent=control
local hint=label("Hint",control,UDim2.new(1,-16,0,27),UDim2.fromOffset(8,3),berry,14)
local status=label("Status",control,UDim2.fromOffset(210,37),UDim2.fromOffset(8,36),shade,14)
local exitButton=button("Step away",control,UDim2.fromOffset(88,39),pink,shade)
exitButton.TextSize=13
exitButton.Position=UDim2.fromOffset(227,37)
local holdMeter=panel("HoldMeter",control,UDim2.fromOffset(205,4),pink)
holdMeter.Position=UDim2.fromOffset(11,79)
local holdFill=panel("Fill",holdMeter,UDim2.fromScale(0,1),berry)

local wells: {TextButton} = {}
for i=1,3 do
	local target=button("Well" .. i,targetsGui,UDim2.fromOffset(51,50),cream,berry)
	target.Text=""
	target.BackgroundTransparency=1
	target.AutoButtonColor=false
	target.AnchorPoint=Vector2.new(.5,.5)
	wells[i]=target
end

local chipTarget=button("ChipDispenser",targetsGui,UDim2.fromOffset(84,80),cream,berry)
chipTarget.Text=""
chipTarget.BackgroundTransparency=1
chipTarget.AutoButtonColor=false
chipTarget.AnchorPoint=Vector2.new(.5,.5)
local chipLever=chipTarget:Clone()
chipLever.Name="ChipLever"
chipLever.Size=UDim2.fromOffset(48,46)
chipLever.ZIndex=chipTarget.ZIndex+1
chipLever.Parent=targetsGui
local mixerTarget=button("Mixer",targetsGui,UDim2.fromOffset(115,112),cream,berry)
mixerTarget.Text=""
mixerTarget.BackgroundTransparency=1
mixerTarget.AutoButtonColor=false
mixerTarget.AnchorPoint=Vector2.new(.5,.5)
local swapLabel=label("SwapHint",targetsGui,UDim2.fromOffset(116,21),UDim2.fromOffset(0,0),berry,12)
swapLabel.AnchorPoint=Vector2.new(.5,.5)
swapLabel.BackgroundColor3=cream
swapLabel.BackgroundTransparency=.07
corners(swapLabel,7)
swapLabel.Visible=false

local function ovenView(layout: CFrame)
	return {target=layout:PointToWorldSpace(Vector3.new(4.8,3,-9.7)),point=layout*CFrame.lookAt(Vector3.new(5.65,4.08,-6.25),Vector3.new(4.8,2.16,-11.8)),fov=54}
end
local ovenExits: {[string]: Vector3}={Oven1=Vector3.zAxis,Oven2=Config.secondOvenTransform:VectorToWorldSpace(Vector3.zAxis)}
local mainOvenView=ovenView(CFrame.identity)
local secondOvenView=ovenView(Config.secondOvenTransform)
local stations = {
	Prep={target=Vector3.new(-4.1,3.5,-11.6), point=CFrame.lookAt(Vector3.new(-4.95,8.35,-8.15),Vector3.new(-4.95,3.47,-13.3)),fov=53},
	PrepMix={target=Vector3.new(-4.1,3.5,-11.6),point=CFrame.lookAt(Vector3.new(-7.3,8.1,-7.1),Vector3.new(-7.3,3.95,-13.33)),fov=53},
	Finish={target=Vector3.new(17.35,3.48,-11.55),point=CFrame.lookAt(Vector3.new(16.75,8.75,-7.85),Vector3.new(16.75,3.48,-13.17)),fov=53},
	Oven1=mainOvenView, Watch1=mainOvenView,
	Oven2=secondOvenView, Watch2=secondOvenView,
}
local currentId: number?=nil
local station: string?=nil
local removalPan: BasePart?=nil
local originalCFrame: CFrame?=nil
local originalFocus: CFrame?=nil
local originalFov=70
local promptsWereEnabled=true
local hidden: {[BasePart]: number}={}
local cameraTween: Tween?=nil
local focusRevision=0
local mixInput: InputObject?=nil
local needsHold=false
local pipeInput: InputObject?=nil
local pipeIndex: number?=nil
local glazeMismatch=false

local function find(id: number?): Order?
	for _,order in orders do if order.id==id then return order end end
	return nil
end

local function send(action: string,value: any?)
	if currentId then remote:FireServer(currentId,action,value) end
end

local function cancelHold()
	if mixInput then send("MixStop") end
	mixInput=nil
end

local function stopPipe()
	if pipeIndex then send("PipeStop") end
	pipeIndex=nil
	pipeInput=nil
end

local function close(carriedFromOven: boolean?)
	if not station then return end
	local exit=if carriedFromOven then ovenExits[station] else nil
	local view=stations[station]
	cancelHold()
	stopPipe()
	focusRevision+=1
	station=nil
	removalPan=nil
	currentId=nil
	control.Visible=false
	control.BackgroundColor3=cream
	warningStroke.Enabled=false
	targetsGui.Enabled=false
	ProximityPromptService.Enabled=promptsWereEnabled
	for part,opacity in hidden do if part.Parent then part.LocalTransparencyModifier=opacity end end
	table.clear(hidden)
	if cameraTween then cameraTween:Cancel(); cameraTween=nil end
	local camera=workspace.CurrentCamera
	if camera then
		camera.FieldOfView=originalFov
		local character=player.Character
		local root=character and character:FindFirstChild("HumanoidRootPart")
		local tight=exit and root and root:IsA("BasePart") and view
			and (root.Position-view.target):Dot(exit)<1.35
		if tight and root and root:IsA("BasePart") and exit then
			local subject=root.Position+Vector3.new(0,.85,0)
			local side=exit:Cross(Vector3.yAxis)
			camera.CFrame=CFrame.lookAt(subject+exit*6.5+side*1.6+Vector3.new(0,2.5,0),subject)
			camera.Focus=CFrame.new(subject)
		else
			if originalCFrame then camera.CFrame=originalCFrame end
			if originalFocus then camera.Focus=originalFocus end
		end
		camera.CameraType=Enum.CameraType.Custom
	end
end
exitButton.Activated:Connect(function() close() end)
player.CharacterRemoving:Connect(function() close() end)

for i,well in wells do
	well.Activated:Connect(function()
		if station=="Prep" then send("Well",i) end
	end)
	well.InputBegan:Connect(function(input)
		local order=find(currentId)
		if station~="Finish" or not order or order.step~="Pipe" or order.phase~="Finish"
			or order.frost[i]>=1 or pipeInput then return end
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		pipeInput=input
		pipeIndex=i
		send("PipeStart",i)
	end)
	well.MouseLeave:Connect(function()
		if pipeIndex==i and pipeInput and pipeInput.UserInputType==Enum.UserInputType.MouseButton1 then stopPipe() end
	end)
end
UserInputService.InputEnded:Connect(function(input)
	if input==pipeInput then stopPipe() end
end)

-- In the close-up, use the same physical tray surface for mouse or touch.
-- Studio and touch input can move the pointer and activate it in one frame.
local trayPress: InputObject?=nil
local pressedSurface: BasePart?=nil
local function finishSurfaceAt(input: InputObject): BasePart?
	local camera=workspace.CurrentCamera
	local order=find(currentId)
	if not camera or station~="Finish" or not order
		or (order.phase~="Finish" and order.phase~="Finished") then return nil end
	local ray=camera:ScreenPointToRay(input.Position.X,input.Position.Y)
	local character=player.Character
	local params=RaycastParams.new()
	params.FilterType=Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances=if character then {character} else {}
	local result=workspace:Raycast(ray.Origin,ray.Direction*36,params)
	local surface=result and result.Instance
	return if surface and (surface.Name=="WaitingTraySurface" or surface.Name=="PickupSurface") then surface else nil
end

UserInputService.InputBegan:Connect(function(input,processed)
	if processed or trayPress then return end
	if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
	local surface=finishSurfaceAt(input)
	if surface then trayPress=input; pressedSurface=surface end
end)
UserInputService.InputEnded:Connect(function(input)
	if input~=trayPress then return end
	local surface=pressedSurface
	trayPress=nil
	pressedSurface=nil
	if not surface or finishSurfaceAt(input)~=surface then return end
	remote:FireServer(surface:GetAttribute("OrderId"),if surface.Name=="WaitingTraySurface" then "SwapWaitingTray" else "PickupFinishedTray")
end)

local glazeTargets: {[string]: TextButton}={}
local glazeLabels: {[string]: TextLabel}={}
for _,flavor in {"Strawberry","Vanilla","Cocoa"} do
	local target=button(flavor.."Bowl",targetsGui,UDim2.fromOffset(57,58),cream,shade)
	target.Text=""
	target.BackgroundTransparency=1
	target.AutoButtonColor=false
	target.ZIndex=3
	target.AnchorPoint=Vector2.new(.5,.5)
	target.Activated:Connect(function() glazeMismatch=false; send("Glaze",flavor) end)
	glazeTargets[flavor]=target
	local tag=label(flavor.."Label",targetsGui,UDim2.fromOffset(76,18),UDim2.fromOffset(0,0),if flavor=="Cocoa" then cream else shade,12)
	tag.Text=flavor
	tag.ZIndex=4
	tag.AnchorPoint=Vector2.new(.5,.5)
	tag.BackgroundColor3=Config.glazes[flavor].color
	tag.BackgroundTransparency=.05
	corners(tag,6)
	glazeLabels[flavor]=tag
end
local shop=panel("UpgradeShop",gui,UDim2.fromOffset(382,185),cream)
shop.AnchorPoint=Vector2.new(.5,.5)
shop.Position=UDim2.fromScale(.5,.49)
shop.ZIndex=5
shop.Visible=false
local shopScale=Instance.new("UIScale")
shopScale.Parent=shop
local shopTitle=label("Title",shop,UDim2.fromOffset(245,37),UDim2.fromOffset(15,7),berry,21)
shopTitle.Text="Bakery upgrades"
shopTitle.TextXAlignment=Enum.TextXAlignment.Left
shopTitle.ZIndex=6
local shopClose=button("Close",shop,UDim2.fromOffset(64,34),pink,shade)
shopClose.Position=UDim2.new(1,-76,0,11)
shopClose.TextSize=13
shopClose.ZIndex=6
local function closeShop()
	if not shop.Visible then return end
	shop.Visible=false
	ProximityPromptService.Enabled=true
end
shopClose.Activated:Connect(closeShop)
player.CharacterRemoving:Connect(closeShop)
local upgradeButtons: {[string]: TextButton}={}
for i,upgrade in Config.upgrades do
	local row=panel(upgrade.id,shop,UDim2.new(1,-22,0,58),Color3.fromRGB(250,228,208))
	row.Position=UDim2.fromOffset(11,48+(i-1)*63)
	row.ZIndex=6
	local name=label("Name",row,UDim2.fromOffset(215,21),UDim2.fromOffset(11,6),berry,15)
	name.Text=upgrade.name;name.TextXAlignment=Enum.TextXAlignment.Left;name.ZIndex=7
	local detail=label("Detail",row,UDim2.fromOffset(225,21),UDim2.fromOffset(11,28),shade,11)
	detail.Text=upgrade.detail;detail.TextXAlignment=Enum.TextXAlignment.Left;detail.ZIndex=7
	local buy=button("Buy",row,UDim2.fromOffset(106,35),berry,cream)
	buy.Position=UDim2.new(1,-116,0,11)
	buy.TextSize=12;buy.ZIndex=7
	buy.Activated:Connect(function() remote:FireServer(0,"Buy",upgrade.id) end)
	upgradeButtons[upgrade.id]=buy
end

local owned: {[string]: boolean}={}
local function refreshShop()
	local encoded=player:GetAttribute("BakeryUpgrades")
	if typeof(encoded)=="string" then owned=HttpService:JSONDecode(encoded) end
	local coins=player:GetAttribute("BakeryCoins") :: number? or 0
	shopScale.Scale=math.min(1, math.max(.65,(gui.AbsoluteSize.X-18)/382),math.max(.65,(gui.AbsoluteSize.Y-10)/185))
	for _,upgrade in Config.upgrades do
		local installed=owned[upgrade.id]==true
		local canBuy=not installed and coins>=upgrade.cost
		local buy=upgradeButtons[upgrade.id]
		buy.Text=if installed then "Installed" else tostring(upgrade.cost).." coins"
		buy.BackgroundColor3=if installed then mint elseif canBuy then berry else pink
		buy.TextColor3=if canBuy then cream else shade
		buy.Interactable=canBuy
	end
end

local function dispenseChips()
	local order=find(currentId)
	if order and order.step=="Chips" then send("Chips") end
end
chipTarget.Activated:Connect(dispenseChips)
chipLever.Activated:Connect(dispenseChips)

mixerTarget.InputBegan:Connect(function(input)
	if not needsHold or mixInput then return end
	if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
	mixInput=input
	send("MixStart")
end)
mixerTarget.MouseLeave:Connect(function()
	if mixInput and mixInput.UserInputType==Enum.UserInputType.MouseButton1 then cancelHold() end
end)
UserInputService.InputEnded:Connect(function(input)
	if input==mixInput then cancelHold() end
end)
UserInputService.WindowFocusReleased:Connect(function()
	cancelHold()
	stopPipe()
end)

local instructions: {[string]: string}={
	Offer="Take order · Staff side",Accepted="Collect ingredients at the pantry.",Stocked="Go to the prep bench",Prep="At the prep bench",
	Settling="Tray nearly ready",Raw="Pick up the tray",CarryRaw="Load the oven",Loading="Loading the oven",
	Baking="Baking",Ready="Pull the baked tray",Unloading="Pulling the tray",CarryBaked="Go to the finish bench",
	Finish="Finish the pastries",FinishWaiting="Set aside at finish bench",Swapping="Exchanging trays",Dipping="Dipping in glaze",Decorating="Setting the topping",Finished="Pick up finished tray",
	CarryDone="Serve at the pickup counter",Paid="Order served",Recover="Recover tray from shelf",
}

local function layoutTickets()
	local width=gui.AbsoluteSize.X
	local horizontal=width>=550
	for i,ticket in tickets do
		ticket.frame.Position=UDim2.new(.5,if horizontal and #orders==2 then (i-1.5)*223 else 0,
			0,7+(if not horizontal and #orders==2 then (i-1)*77 else 0))
	end
	receipt.Position=UDim2.new(.5,0,0,if not horizontal and #orders==2 then 158 else 88)
end

local function refresh()
	local encoded=player:GetAttribute("BakeryOrders")
	if typeof(encoded)=="string" then orders=HttpService:JSONDecode(encoded) end
	local ovenBusy=player:GetAttribute("HasFreeOven")==false
	refreshShop()
	layoutTickets()
	for i,ticket in tickets do
		local order=orders[i]
		ticket.frame.Visible=not shop.Visible and (order~=nil or i==1)
		ticket.title.Text=if order then order.name else Config.name
		ticket.stage.Text=if not order then "Waiting for a customer" elseif order.phase=="Raw" and ovenBusy then "Tray ready · oven occupied" else instructions[order.phase] or ""
		local pantryInstruction=order~=nil and order.phase=="Accepted"
		ticket.stage.TextWrapped=pantryInstruction
		ticket.stage.Size=UDim2.new(1,-53,0,if pantryInstruction then 32 else 20)
		ticket.outline.Enabled=order~=nil and order.selected==true
		ticket.frame.BackgroundColor3=if ticket.outline.Enabled then Color3.fromRGB(255,234,213) else cream
		ticket.stock.Visible=order~=nil and order.phase=="Stocked"
		ticket.select.Interactable=order~=nil and order.phase~="Offer" and order.phase~="Paid"
		ticket.meter.Visible=order~=nil and order.phase=="Baking"
		ticket.icon.BackgroundColor3=if order and order.recipe then palette[order.recipe] else pink
		ticket.mark.Text=if order and order.recipe=="Cookie" then "" elseif order and order.recipe then marks[order.recipe] else "·"
		for _,node in ticket.icon:GetChildren() do
			if node:IsA("Frame") then node.Visible=order~=nil and order.recipe=="Cookie" end
		end
	end
	wallet.Text=tostring(player:GetAttribute("BakeryCoins") or 0) .. " coins"
	local order=find(currentId)
	if not station or string.sub(station,1,4)=="Oven" then return end
	if string.sub(station,1,5)=="Watch" then
		if not order or order.phase~="Baking" then close(); return end
		status.Visible=false
		targetsGui.Enabled=false
		holdMeter.Visible=false
		exitButton.Visible=true
		hint.Text="Watch the oven"
		return
	end
	if not order or not (order.phase=="Prep" or order.phase=="Settling" or order.phase=="Finish" or order.phase=="Dipping" or order.phase=="Decorating" or order.phase=="Swapping" or order.phase=="Finished") then close(); return end

	local showWarning=order.phase=="Finish" and order.step=="Glaze" and glazeMismatch
	control.BackgroundColor3=if showWarning then warningColor else cream
	warningStroke.Enabled=showWarning
	local interactive=order.phase=="Prep" or order.phase=="Finish"
	local canWell=interactive and (order.step=="Scoop" or order.step=="Cut")
	local canFinish=order.step=="Glaze" or order.step=="Pipe"
	needsHold=interactive and order.step=="Mix"
	if not needsHold then cancelHold() end
	holdFill.Size=UDim2.fromScale(order.mixProgress or 0,1)
	holdMeter.Visible=needsHold
	exitButton.Visible=true
	status.Visible=true
	status.Text=if order.phase=="Finished" then (if UserInputService.PreferredInput==Enum.PreferredInput.Touch then "Tap" else "Click").." the tray to pick it up"
		elseif needsHold then tostring(math.floor((order.mixProgress or 0)*100)).."% mixed"
		elseif order.phase=="Swapping" then "Exchanging trays"
		elseif order.step=="Pipe" and interactive then
		tostring((if order.frost[1]>=1 then 1 else 0)+(if order.frost[2]>=1 then 1 else 0)+(if order.frost[3]>=1 then 1 else 0)).." / 3 frosted"
		elseif order.step=="Fill" then "Filling the cupcake molds"
		elseif order.step=="ChipsFalling" then "Adding chocolate chips"
		elseif order.phase=="Dipping" then "Glazing the donuts"
		elseif order.step=="Glaze" and glazeMismatch then "Choose a different glaze bowl"
		elseif order.step=="Glaze" and order.glaze then
			(if UserInputService.PreferredInput==Enum.PreferredInput.Touch then "Tap" else "Click").." the tray to pick it up"
		elseif order.step=="Glaze" then "Choose a glaze bowl"
		elseif interactive then tostring(order.count).." / 3" else "Tray nearly ready"
	local touch=UserInputService.PreferredInput==Enum.PreferredInput.Touch
	hint.Text=if order.phase=="Finished" then "Cupcakes ready" elseif order.phase=="Dipping" then "Dipping the rings" elseif not interactive then "Give it a moment"
		elseif order.step=="Chips" then "Use the chip dispenser"
		elseif order.step=="Scoop" then (if touch then "Tap" else "Click").." an empty spot on the tray"
		elseif order.step=="Cut" then "Press each dough center"
		elseif order.step=="Mix" then "Hold the mixer switch"
		elseif order.step=="Pipe" then "Hold over a cupcake to pipe the frosting."
		elseif glazeMismatch then "Check the order ticket and redip"
		else "Glaze the donuts"
	targetsGui.Enabled=control.Visible and (canWell or needsHold or (interactive and canFinish) or station=="Finish" or (interactive and order.step=="Chips"))
end

remote.OnClientEvent:Connect(function(action,id,key,removal)
	if action=="OvenDone" then
		if currentId==id and station==key then close(removal==true) end
		return
	elseif action=="Shop" then
		refreshShop(); ProximityPromptService.Enabled=false; shop.Visible=true; return
	elseif action=="CheckTicket" then
		if station=="Finish" and currentId==id then
			glazeMismatch=true
			refresh()
			warningStroke.Thickness=3
			TweenService:Create(warningStroke,TweenInfo.new(.36),{Thickness=1.6}):Play()
		else
			receipts+=1
			local revision=receipts
			paid.Text="Check the order ticket and redip"
			receipt.BackgroundColor3=warningColor
			receipt.Visible=not shop.Visible
			task.delay(2.6,function() if receipts==revision then receipt.Visible=false end end)
		end
		return
	elseif action=="Bought" or action=="HandsFull" or action=="TraySetAside" then
		receipts+=1
		local revision=receipts
		receipt.BackgroundColor3=mint
		paid.Text=if action=="Bought" then tostring(id).." installed" elseif action=="HandsFull" then "Set down your carried tray first" else "Spare tray set aside"
		receipt.Visible=not shop.Visible
		task.delay(2.6,function() if receipts==revision then receipt.Visible=false end end)
		return
	end
	if action~="Focus" then return end
	local camera=workspace.CurrentCamera
	local view=stations[key]
	if not camera or not view then return end
	glazeMismatch=false
	if station then close() end
	station=key
	currentId=id
	if removal then
		local bakery=workspace:FindFirstChild("SprinkleBakery")
		local props=bakery and bakery:FindFirstChild("OrderProps")
		local tray=props and props:FindFirstChild("Tray_"..id)
		local pan=tray and tray:FindFirstChild("Pan")
		if pan and pan:IsA("BasePart") then removalPan=pan end
	end
	focusRevision+=1
	local revision=focusRevision
	originalFov=camera.FieldOfView
	originalCFrame=camera.CFrame
	originalFocus=camera.Focus
	promptsWereEnabled=ProximityPromptService.Enabled
	ProximityPromptService.Enabled=false
	camera.CameraType=Enum.CameraType.Scriptable
	local character=player.Character
	if character then
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") then hidden[part]=part.LocalTransparencyModifier; part.LocalTransparencyModifier=1 end
		end
	end
	local point=view.point
	if key=="Prep" and UserInputService.TouchEnabled and camera.ViewportSize.Y<500 then
		-- Give the dispenser knob and tray room below the landscape order tickets.
		point=point+Vector3.new(0,.34,0)
	end
	cameraTween=TweenService:Create(camera,TweenInfo.new(.29,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=point,FieldOfView=view.fov})
	cameraTween:Play()
	cameraTween.Completed:Once(function(playback)
		if playback~=Enum.PlaybackState.Completed or focusRevision~=revision then return end
		control.Visible=string.sub(key,1,4)~="Oven"
		refresh()
	end)
	if string.sub(key,1,4)=="Oven" then task.delay(4,function() if focusRevision==revision then close() end end) end
end)

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
player:GetAttributeChangedSignal("BakeryOrders"):Connect(refresh)
player:GetAttributeChangedSignal("BakeryCoins"):Connect(refresh)
player:GetAttributeChangedSignal("BakeryUpgrades"):Connect(refresh)
shop:GetPropertyChangedSignal("Visible"):Connect(refresh)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() layoutTickets(); refreshShop() end)
player:GetAttributeChangedSignal("BakerySales"):Connect(function()
	local count=player:GetAttribute("BakerySales")
	local price=player:GetAttribute("BakeryLastPrice")
	if typeof(count)~="number" or count==0 or typeof(price)~="number" then return end
	receipts+=1
	local revision=receipts
	receipt.BackgroundColor3=mint
	paid.Text="+" .. price .. " coins"
	receipt.Visible=true
	task.delay(2.6,function() if receipts==revision then receipt.Visible=false end end)
end)

-- A replicated pan can reach the carrier before the completion event.
RunService:BindToRenderStep("BakeryOvenHandoff",Enum.RenderPriority.Camera.Value-1,function()
	if removalPan and (not removalPan.Anchored or removalPan.Position.Y>2.5) then close(true) end
end)

RunService.RenderStepped:Connect(function()
	for i,order in orders do
		if order.phase=="Baking" then
			local remaining=math.max(0,order.endsAt-workspace:GetServerTimeNow())
			tickets[i].fill.Size=UDim2.fromScale(math.clamp(1-remaining/order.duration,0,1),1)
			tickets[i].stage.Text=string.format("Oven %d · %ds",order.oven or 1,math.ceil(remaining))
		end
	end
	local char=player.Character
	local root=char and char:FindFirstChild("HumanoidRootPart")
	if shop.Visible and (not root or not root:IsA("BasePart") or (root.Position-Config.shopPosition).Magnitude>7.05) then
		closeShop()
	end
	if not station then return end
	local camera=workspace.CurrentCamera
	if not camera or not root or not root:IsA("BasePart") or (root.Position-stations[station].target).Magnitude>7.05 then close(); return end
	local order=find(currentId)
	if pipeInput and (pipeInput.UserInputState==Enum.UserInputState.End or pipeInput.UserInputState==Enum.UserInputState.Cancel) then stopPipe() end
	if mixInput and (mixInput.UserInputState==Enum.UserInputState.End or mixInput.UserInputState==Enum.UserInputState.Cancel) then cancelHold() end
	if order and targetsGui.Enabled then
		local chipPoint,chipVisible=camera:WorldToViewportPoint(Config.chipOutlet+Vector3.new(0,.50,.15))
		chipTarget.Position=UDim2.fromOffset(chipPoint.X,chipPoint.Y)
		chipTarget.Visible=station=="Prep" and order.step=="Chips" and chipVisible
		local leverPoint,leverVisible=camera:WorldToViewportPoint(Config.chipOutlet+Vector3.new(.49,.31,.20))
		chipLever.Position=UDim2.fromOffset(leverPoint.X,leverPoint.Y)
		chipLever.Visible=station=="Prep" and order.step=="Chips" and leverVisible
		local mixerPoint,mixerVisible=camera:WorldToViewportPoint(Config.mixerSwitch)
		local mixerScale=math.clamp(camera.ViewportSize.Y/520,.72,1.4)
		mixerTarget.Size=UDim2.fromOffset(60*mixerScale,58*mixerScale)
		mixerTarget.Position=UDim2.fromOffset(mixerPoint.X,mixerPoint.Y)
		mixerTarget.Visible=needsHold and mixerVisible
		local waiting=false
		for _,other in orders do if other.phase=="FinishWaiting" then waiting=true; break end end
		local sparePoint,spareVisible=camera:WorldToViewportPoint(Vector3.new(21,4.0,-12.0))
		swapLabel.Position=UDim2.fromOffset(sparePoint.X,sparePoint.Y+14)
		swapLabel.Text=if UserInputService.PreferredInput==Enum.PreferredInput.Touch then "Tap tray to swap" else "Click tray to swap"
		swapLabel.Visible=station=="Finish" and waiting and spareVisible and (order.phase=="Finish" or order.phase=="Finished")
		local piping=order.step=="Pipe" and order.phase=="Finish"
		local prepWells=station=="Prep" and (order.step=="Scoop" or order.step=="Cut")
		local glazing=order.step=="Glaze" and order.phase=="Finish"
		for i,well in wells do
			local point,visible=camera:WorldToViewportPoint(if piping then Vector3.new(17.35+(i-2)*1.08,4.04,-12.73)
				else Vector3.new(-4.1+(i-2)*1.08,3.67,-13.3))
			well.Position=UDim2.fromOffset(point.X,point.Y)
			well.Visible=visible and ((piping and order.frost[i]<1) or (prepWells and not order.filled[i]))
		end
		for flavor,target in glazeTargets do
			local position=Config.glazes[flavor].position
			local point,visible=camera:WorldToViewportPoint(position)
			local tag=camera:WorldToViewportPoint(position+Vector3.new(0,0,.64))
			target.Position=UDim2.fromOffset(point.X,point.Y)
			target.Visible=glazing and visible and (flavor~="Cocoa" or owned.Toppings==true)
			glazeLabels[flavor].Position=UDim2.fromOffset(tag.X,tag.Y)
			glazeLabels[flavor].Visible=target.Visible
		end

	end
end)
refresh()
