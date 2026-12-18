--!strict
local TweenService = game:GetService("TweenService")

local OvenFactory = {}

function OvenFactory.new(oven: Model, layout: CFrame)
	local door = oven:WaitForChild("Door") :: Model
	local element = oven:WaitForChild("HeatElement") :: BasePart
	local lamp = oven:WaitForChild("LampMount"):WaitForChild("BakeLight") :: PointLight
	local closed = door:GetPivot()
	local open = closed * CFrame.Angles(math.rad(88),0,0)
	local pivot = Instance.new("CFrameValue")
	pivot.Value = closed
	pivot.Parent = oven
	pivot:GetPropertyChangedSignal("Value"):Connect(function() door:PivotTo(pivot.Value) end)
	-- Keep the baker outside the casing while the noncolliding pan can enter.
	local casing=Instance.new("Part")
	casing.Name="OvenFootprint"
	casing.Size=Vector3.new(7.32,4.61,4.70)
	casing.CFrame=layout*CFrame.new(4.8,2.305,-13.67)
	casing.Transparency=1
	casing.Anchored=true
	casing.CanTouch=false
	casing.Parent=oven
	local activeTween: Tween? = nil
	local ovenSlot = {
		exit = layout:VectorToWorldSpace(Vector3.zAxis),
		inside = layout*CFrame.new(4.8,1.82,-12.7),
		mouth = layout*CFrame.new(4.8,1.82,-9.54),
		transfer = layout*CFrame.new(4.8,1.82,-6.87),
	}
	function ovenSlot.moveDoor(isOpen: boolean)
		if activeTween then activeTween:Cancel() end
		local tween = TweenService:Create(pivot,TweenInfo.new(.33,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{
			Value = if isOpen then open else closed,
		})
		activeTween = tween
		tween:Play()
		return tween.Completed:Wait() == Enum.PlaybackState.Completed
	end
	function ovenSlot.light(mode: string)
		lamp.Enabled = mode~="Idle"
		lamp.Brightness = if mode=="Ready" then 2.1 else 1.5
		lamp.Color = if mode=="Ready" then Color3.fromRGB(255,218,159) else Color3.fromRGB(255,183,114)
		element.Transparency = if mode=="Baking" then .07 elseif mode=="Idle" then .7 else .35
	end
	function ovenSlot.reset()
		if activeTween then activeTween:Cancel() end
		pivot.Value = closed
		ovenSlot.light("Idle")
	end
	return ovenSlot
end

return OvenFactory
