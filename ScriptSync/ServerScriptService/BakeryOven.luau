--!strict
local TweenService = game:GetService("TweenService")

local bakery = workspace:WaitForChild("SprinkleBakery")
local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)
local Cooking = require(script.Parent.BakeryCooking)
local Tray = require(script.Parent.CookieVisuals)
local Pastry = require(script.Parent.PastryVisuals)
local OvenFactory = { upgrade = "Oven" }
type PromptFactory = (string, Vector3, string) -> ProximityPrompt

local function createOven(
	ovenModel: Model,
	placement: CFrame,
	ovenIndex: number,
	orderProps: Instance,
	createPrompt: PromptFactory
): Cooking.Appliance
	local door = ovenModel:WaitForChild("Door") :: Model
	local heatingElement = ovenModel:WaitForChild("HeatElement") :: BasePart
	local ovenLight = ovenModel:WaitForChild("LampMount"):WaitForChild("BakeLight") :: PointLight
	local closedDoorPivot = door:GetPivot()
	local openDoorPivot = closedDoorPivot * CFrame.Angles(math.rad(88), 0, 0)
	local doorPivot = Instance.new("CFrameValue")
	doorPivot.Value = closedDoorPivot
	doorPivot.Parent = ovenModel
	doorPivot:GetPropertyChangedSignal("Value"):Connect(function()
		door:PivotTo(doorPivot.Value)
	end)
	-- Keep the baker outside the casing while the noncolliding pan can enter.
	local ovenFootprint = Instance.new("Part")
	ovenFootprint.Name = "OvenFootprint"
	ovenFootprint.Size = Vector3.new(7.32, 4.61, 4.70)
	ovenFootprint.CFrame = placement * CFrame.new(4.8, 2.305, -13.67)
	ovenFootprint.Transparency = 1
	ovenFootprint.Anchored = true
	ovenFootprint.CanTouch = false
	ovenFootprint.Parent = ovenModel
	local activeDoorTween: Tween? = nil
	local ovenSlot = {
		exit = placement:VectorToWorldSpace(Vector3.zAxis),
		inside = placement * CFrame.new(4.8, 1.82, -12.7),
		mouth = placement * CFrame.new(4.8, 1.82, -9.54),
		transfer = placement * CFrame.new(4.8, 1.82, -6.87),
	}
	function ovenSlot.moveDoor(isOpen: boolean)
		if activeDoorTween then
			activeDoorTween:Cancel()
		end
		local doorTween =
			TweenService:Create(doorPivot, TweenInfo.new(0.33, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
				Value = if isOpen then openDoorPivot else closedDoorPivot,
			})
		activeDoorTween = doorTween
		doorTween:Play()
		return doorTween.Completed:Wait() == Enum.PlaybackState.Completed
	end
	function ovenSlot.light(mode: string)
		ovenLight.Enabled = mode ~= "Idle"
		ovenLight.Brightness = if mode == "Ready" then 2.1 else 1.5
		ovenLight.Color = if mode == "Ready" then Color3.fromRGB(255, 218, 159) else Color3.fromRGB(255, 183, 114)
		heatingElement.Transparency = if mode == "Baking" then 0.07 elseif mode == "Idle" then 0.7 else 0.35
	end
	function ovenSlot.reset()
		if activeDoorTween then
			activeDoorTween:Cancel()
		end
		doorPivot.Value = closedDoorPivot
		ovenSlot.light("Idle")
	end
	local interactionPosition = placement:PointToWorldSpace(Vector3.new(4.8, 3, -9.7))
	local applianceId = "Oven" .. ovenIndex
	local ovenPrompt = createPrompt(applianceId, interactionPosition, if ovenIndex == 1 then "Oven" else "Second oven")
	ovenPrompt.UIOffset = Vector2.new(106, -24)
	local customerRoute = bakery:WaitForChild("CustomerRoute")
	local orderAttribute = if ovenIndex == 1 then "OvenOrder" else "SecondOvenOrder"
	return {
		id = applianceId,
		label = "Oven " .. ovenIndex,
		method = "bake",
		prompt = ovenPrompt,
		view = {
			target = interactionPosition,
			fov = 54,
			exit = ovenSlot.exit,
			handoffHeight = 2.5,
			point = placement * CFrame.lookAt(Vector3.new(5.65, 4.08, -6.25), Vector3.new(4.8, 2.16, -11.8)),
		},
		load = function(batch, isBatchActive)
			customerRoute:SetAttribute(orderAttribute, batch.id)
			ovenSlot.light("Load")
			local tray = batch.tray
			Tray.place(tray, ovenSlot.transfer)
			if not ovenSlot.moveDoor(true) or not isBatchActive() then
				return
			end
			Tray.place(tray, ovenSlot.mouth)
			Tray.slide(tray, ovenSlot.inside, 0.52).Completed:Wait()
			if not isBatchActive() then
				return
			end
			Tray.place(tray, ovenSlot.inside)
			ovenSlot.moveDoor(false)
		end,
		cook = function(batch, _, cookSeconds)
			ovenSlot.light("Baking")
			if batch.recipe == "Cookie" then
				Tray.bake(batch.tray, cookSeconds * 0.85)
			else
				Pastry.bake(batch.tray, cookSeconds * 0.85)
			end
		end,
		ready = function()
			ovenSlot.light("Ready")
		end,
		unload = function(batch, isBatchActive, handoffTray)
			local tray = batch.tray
			if not ovenSlot.moveDoor(true) or not isBatchActive() then
				return
			end
			Tray.slide(tray, ovenSlot.mouth, 0.45).Completed:Wait()
			if not isBatchActive() then
				return
			end
			Tray.steam(orderProps, ovenSlot.mouth)
			if not handoffTray(ovenSlot.exit) then
				Tray.slide(tray, ovenSlot.inside, 0.35).Completed:Wait()
				if not isBatchActive() then
					return
				end
				Tray.place(tray, ovenSlot.inside)
			end
			ovenSlot.moveDoor(false)
		end,
		reset = function()
			customerRoute:SetAttribute(orderAttribute, nil)
			ovenSlot.reset()
		end,
	}
end

function OvenFactory.setup(
	orderProps: Instance,
	createPrompt: PromptFactory,
	installedEquipment: Folder
): () -> () -> ()
	local firstOven = bakery:WaitForChild("Kitchen"):WaitForChild("BakeOven")
	assert(firstOven:IsA("Model"), "Expected BakeOven to be a model")
	local secondOvenTemplate = firstOven:Clone()
	Cooking.register(createOven(firstOven, CFrame.identity, 1, orderProps, createPrompt))
	return function()
		local secondOvenModel = secondOvenTemplate:Clone()
		secondOvenModel.Name = "SecondOven"
		secondOvenModel:PivotTo(Config.secondOvenTransform * secondOvenModel:GetPivot())
		secondOvenModel.Parent = installedEquipment
		local secondOven = createOven(secondOvenModel, Config.secondOvenTransform, 2, orderProps, createPrompt)
		Cooking.register(secondOven)
		return function()
			Cooking.unregister(secondOven)
			local promptPoint = secondOven.prompt.Parent
			if promptPoint then
				promptPoint:Destroy()
			end
		end
	end
end

return OvenFactory
