--!strict
local Clearance = {}

-- Prefer the normal support height. Each horizontal adjustment still has to
-- pass the same scenery and torso checks as the centered grip.
local carryOffsets: { CFrame } = {}
Clearance.normalGrip = CFrame.new(0, 0.46, -1.60)
for _, height in { 0.46, 0.64 } do
	for _, retreat in { 0, 0.10, 0.20, 0.30 } do
		table.insert(carryOffsets, CFrame.new(0, height, -1.60 + retreat))
	end
	for _, turn in { 26, 48, 64 } do
		for _, side in { -1, 1 } do
			local angle = math.rad(turn)
			-- Rotate around the back of the pan so it can clear a counter corner.
			local sweep = CFrame.new(side * 0.46, height, -1.12)
				* CFrame.Angles(0, -side * angle, 0)
				* CFrame.new(0, 0, -0.63)
			table.insert(carryOffsets, sweep)
		end
	end
end

local function isRegionClear(
	region: CFrame,
	size: Vector3,
	sceneryParams: OverlapParams,
	torsoParams: OverlapParams
): boolean
	if #workspace:GetPartBoundsInBox(region, size, torsoParams) > 0 then
		return false
	end
	for _, part in workspace:GetPartBoundsInBox(region, size, sceneryParams) do
		if part.CanCollide or part.Transparency < 0.9 then
			return false
		end
	end
	return true
end

function Clearance.clear(
	trayFrame: CFrame,
	foodHeight: number,
	sceneryParams: OverlapParams,
	torsoParams: OverlapParams
): boolean
	-- The pan is shallow. Only the middle of it has food above the rim.
	return isRegionClear(trayFrame * CFrame.new(0, 0.074, 0), Vector3.new(3.76, 0.28, 1.78), sceneryParams, torsoParams)
		and isRegionClear(
			trayFrame * CFrame.new(0, 0.19 + foodHeight / 2, 0),
			Vector3.new(3.24, foodHeight, 1.12),
			sceneryParams,
			torsoParams
		)
end

function Clearance.choose(
	rootFrame: CFrame,
	predictedMovement: Vector3,
	foodHeight: number,
	sceneryParams: OverlapParams,
	torsoParams: OverlapParams,
	maxHeight: number?
): CFrame?
	for _, offset in carryOffsets do
		if maxHeight and offset.Y > maxHeight + 0.001 then
			break
		end
		local targetTrayFrame = rootFrame * offset
		if
			Clearance.clear(targetTrayFrame, foodHeight, sceneryParams, torsoParams)
			and Clearance.clear(targetTrayFrame + predictedMovement, foodHeight, sceneryParams, torsoParams)
		then
			return offset
		end
	end
	return nil
end

function Clearance.params(tray: Model, character: Model): (OverlapParams, OverlapParams)
	local sceneryParams = OverlapParams.new()
	sceneryParams.FilterType = Enum.RaycastFilterType.Exclude
	sceneryParams.FilterDescendantsInstances = { tray, character }
	local torsoParams = OverlapParams.new()
	torsoParams.FilterType = Enum.RaycastFilterType.Include
	local torsoParts = {}
	for _, name in { "UpperTorso", "LowerTorso", "Torso" } do
		local part = character:FindFirstChild(name)
		if part then
			table.insert(torsoParts, part)
		end
	end
	torsoParams.FilterDescendantsInstances = torsoParts
	torsoParams.MaxParts = 1
	return sceneryParams, torsoParams
end

return Clearance
