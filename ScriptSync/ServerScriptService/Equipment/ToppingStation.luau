--!strict
local ToppingStation = {}

function ToppingStation.install(station: Model): nil
	for _, componentName in { "CocoaBowl", "CocoaGlaze", "CocoaCrunchBin" } do
		local component = station:FindFirstChild(componentName)
		assert(component and component:IsA("BasePart"), "Missing topping component " .. componentName)
	end
	return nil
end

return ToppingStation
