--!strict
local TweenService = game:GetService("TweenService")

local Cooking = require(script.Parent.Parent.BakeryCooking)
local Tray = require(script.Parent.Parent.CookieVisuals)
local Oven = {}

function Oven.install(ovenModel: Model, createPrompt: (Vector3) -> ProximityPrompt): Cooking.Controls
	local placement = ovenModel:GetPivot()
	local door = ovenModel:FindFirstChild("Door")
	local heatingElement = ovenModel:FindFirstChild("HeatElement")
	local lampMount = ovenModel:FindFirstChild("LampMount")
	local ovenLight = lampMount and lampMount:FindFirstChild("BakeLight")
	assert(door and door:IsA("Model"), "Oven requires a door model")
	assert(heatingElement and heatingElement:IsA("BasePart"), "Oven requires a heat element")
	assert(ovenLight and ovenLight:IsA("PointLight"), "Oven requires a bake light")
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
	ovenFootprint.CFrame = placement * CFrame.new(0, 2.305, 0)
	ovenFootprint.Transparency = 1
	ovenFootprint.Anchored = true
	ovenFootprint.CanTouch = false
	ovenFootprint.Parent = ovenModel
	local activeDoorTween: Tween? = nil
	local activeTrayTween: Tween? = nil
	local ovenSlot = {
		exit = placement:VectorToWorldSpace(Vector3.zAxis),
		inside = placement * CFrame.new(0, 1.82, 0.97),
		mouth = placement * CFrame.new(0, 1.82, 4.13),
		transfer = placement * CFrame.new(0, 1.82, 6.8),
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
		if activeTrayTween then
			activeTrayTween:Cancel()
			activeTrayTween = nil
		end
		if activeDoorTween then
			activeDoorTween:Cancel()
		end
		doorPivot.Value = closedDoorPivot
		ovenSlot.light("Idle")
	end
	local function slideTray(tray: Tray.Batch, target: CFrame, duration: number)
		local slide = Tray.slide(tray, target, duration)
		activeTrayTween = slide
		slide.Completed:Wait()
		if activeTrayTween == slide then
			activeTrayTween = nil
		end
	end
	local interactionPosition = placement:PointToWorldSpace(Vector3.new(0, 3, 3.97))
	local ovenPrompt = createPrompt(interactionPosition)
	ovenPrompt.UIOffset = Vector2.new(106, -24)
	return {
		prompt = ovenPrompt,
		view = {
			target = interactionPosition,
			fov = 54,
			exit = ovenSlot.exit,
			handoffHeight = 2.5,
			point = placement * CFrame.lookAt(Vector3.new(0.85, 4.08, 7.42), Vector3.new(0, 2.16, 1.87)),
		},
		load = function(batch, isBatchActive)
			ovenSlot.light("Load")
			local tray = batch.tray
			Tray.place(tray, ovenSlot.transfer)
			if not ovenSlot.moveDoor(true) or not isBatchActive() then
				return
			end
			Tray.place(tray, ovenSlot.mouth)
			slideTray(tray, ovenSlot.inside, 0.52)
			if not isBatchActive() then
				return
			end
			Tray.place(tray, ovenSlot.inside)
			ovenSlot.moveDoor(false)
		end,
		cook = function(batch, _, cookSeconds)
			ovenSlot.light("Baking")
			batch.animate(batch.tray, cookSeconds * 0.85)
		end,
		ready = function()
			ovenSlot.light("Ready")
		end,
		unload = function(batch, isBatchActive, handoffTray)
			local tray = batch.tray
			if not ovenSlot.moveDoor(true) or not isBatchActive() then
				return
			end
			slideTray(tray, ovenSlot.mouth, 0.45)
			if not isBatchActive() then
				return
			end
			Tray.steam(ovenModel, ovenSlot.mouth)
			if not handoffTray(ovenSlot.exit) then
				slideTray(tray, ovenSlot.inside, 0.35)
				if not isBatchActive() then
					return
				end
				Tray.place(tray, ovenSlot.inside)
			end
			ovenSlot.moveDoor(false)
		end,
		reset = function()
			ovenSlot.reset()
		end,
	}
end

return Oven
