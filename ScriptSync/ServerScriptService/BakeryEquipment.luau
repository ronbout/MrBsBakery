--!strict
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")

local Config=require(ReplicatedStorage.source.BakeryConfig)
local Progress=require(script.Parent.BakeryProgress)
local Tray=require(script.Parent.CookieVisuals)
local OvenFactory=require(script.Parent.BakeryOven)
local bakery=workspace:WaitForChild("SprinkleBakery")
local route=bakery:WaitForChild("CustomerRoute")
local firstOven=bakery:WaitForChild("Kitchen"):WaitForChild("BakeOven") :: Model
local secondOvenTemplate=firstOven:Clone()
local ovens: {[number]: typeof(OvenFactory.new(firstOven,CFrame.identity))} = {[1]=OvenFactory.new(firstOven,CFrame.identity)}
local equipment=Instance.new("Folder")
equipment.Name="InstalledEquipment"
equipment.Parent=bakery

local Equipment={ovens=ovens}
local owner: Player?=nil
local cocoaPending=false
local started=false

local function installedPart(name: string, size: Vector3, position: Vector3, color: Color3): Part
	return Tray.part(name,equipment,size,color,CFrame.new(position),nil)
end

local function install(id: string, restored: boolean?)
	if id=="Oven" then
		local model=secondOvenTemplate:Clone()
		model.Name="SecondOven"
		model:PivotTo(Config.secondOvenTransform*model:GetPivot())
		model.Parent=equipment
		ovens[2]=OvenFactory.new(model,Config.secondOvenTransform)
	elseif id=="Toppings" then
		local bowl=Config.glazes.Cocoa.position
		Tray.part("CocoaBowl",equipment,Vector3.new(.36,.98,.98),Color3.fromRGB(135,57,79),
			CFrame.new(bowl-Vector3.new(0,.17,0))*CFrame.Angles(0,0,math.pi/2),Enum.PartType.Cylinder)
		Tray.part("CocoaGlaze",equipment,Vector3.new(.08,.86,.86),Config.glazes.Cocoa.color,
			CFrame.new(bowl)*CFrame.Angles(0,0,math.pi/2),Enum.PartType.Cylinder)
		installedPart("CocoaCrunchBin",Vector3.new(.77,.47,.69),bowl+Vector3.new(0,.02,-.82),Color3.fromRGB(151,95,67))
		route:SetAttribute("CocoaUnlocked",true)
		cocoaPending=not restored
	end
end


function Equipment.owns(id: string): boolean
	local player=owner
	local profile=player and Progress.current(player)
	return profile~=nil and profile.upgrades[id]==true
end

function Equipment.takeCocoaOrder(): boolean
	local pending=cocoaPending
	cocoaPending=false
	return pending
end

function Equipment.start(remote: RemoteEvent, shop: ProximityPrompt, within: (Player, ProximityPrompt) -> boolean,
	ownerChanged: (Player?) -> (), equipmentChanged: () -> ())
	assert(not started, "Bakery equipment lifecycle already started")
	started=true
	shop.ActionText="Shop upgrades"

	local function replicate(player: Player, profile: Progress.Session)
		player:SetAttribute("BakeryUpgrades",HttpService:JSONEncode(profile.upgrades))
	end

	local function activate(player: Player, profile: Progress.Session)
		if owner or player.Parent~=Players then return end
		for _,id in {"Oven","Toppings"} do
			if profile.upgrades[id] then install(id,true) end
		end
		owner=player
		shop.Enabled=true
		ownerChanged(player)
	end

	local function canShop(player: Player): boolean
		return player==owner and shop.Enabled and Progress.current(player)~=nil and within(player,shop)
	end

	shop.Triggered:Connect(function(player)
		if canShop(player) then remote:FireClient(player,"Shop") end
	end)

	remote.OnServerEvent:Connect(function(player, orderId, action, id)
		if orderId~=0 or action~="Buy" or typeof(id)~="string" or not canShop(player) then return end
		for _,upgrade in Config.upgrades do
			if upgrade.id==id and Progress.purchase(player,id,upgrade.cost) then
				install(id)
				local profile=Progress.current(player)
				if profile then replicate(player,profile) end
				equipmentChanged()
				remote:FireClient(player,"Bought",upgrade.name)
				return
			end
		end
	end)

	local function loadPlayer(player: Player)
		local profile=Progress.open(player)
		if player.Parent~=Players then return end
		if not profile then
			player:Kick("Your bakery progress could not be opened. Please rejoin in a moment.")
			return
		end
		replicate(player,profile)
		activate(player,profile)
	end

	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(function(player)
		if player==owner then
			owner=nil
			shop.Enabled=false
			ownerChanged(nil)
			equipment:ClearAllChildren()
			ovens[2]=nil
			cocoaPending=false
			route:SetAttribute("CocoaUnlocked",false)
			equipmentChanged()
			for _,waiting in Players:GetPlayers() do
				local profile=if waiting~=player then Progress.current(waiting) else nil
				if profile then activate(waiting,profile); break end
			end
		end
		task.spawn(Progress.close,player)
	end)
	for _,player in Players:GetPlayers() do task.spawn(loadPlayer,player) end
end

return Equipment
