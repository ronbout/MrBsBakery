--!strict
local Clearance={}

-- Prefer the normal support height. Each horizontal adjustment still has to
-- pass the same scenery and torso checks as the centered grip.
local carryOffsets: {CFrame}={}
Clearance.normalGrip=CFrame.new(0,.46,-1.60)
for _,height in {.46,.64} do
	for _,retreat in {0,.10,.20,.30} do
		table.insert(carryOffsets,CFrame.new(0,height,-1.60+retreat))
	end
	for _,turn in {26,48,64} do
		for _,side in {-1,1} do
			local angle=math.rad(turn)
			-- Rotate around the back of the pan so it can clear a counter corner.
			local sweep=CFrame.new(side*.46,height,-1.12)*CFrame.Angles(0,-side*angle,0)*CFrame.new(0,0,-.63)
			table.insert(carryOffsets,sweep)
		end
	end
end

local function regionClear(region: CFrame, size: Vector3, scenery: OverlapParams, torso: OverlapParams): boolean
	if #workspace:GetPartBoundsInBox(region,size,torso)>0 then return false end
	for _, part in workspace:GetPartBoundsInBox(region,size,scenery) do
		if part.CanCollide or part.Transparency<.9 then return false end
	end
	return true
end

function Clearance.clear(cf: CFrame, foodHeight: number, scenery: OverlapParams, torso: OverlapParams): boolean
	-- The pan is shallow. Only the middle of it has food above the rim.
	return regionClear(cf*CFrame.new(0,.074,0),Vector3.new(3.76,.28,1.78),scenery,torso)
		and regionClear(cf*CFrame.new(0,.19+foodHeight/2,0),Vector3.new(3.24,foodHeight,1.12),scenery,torso)
end

function Clearance.choose(rootFrame: CFrame, ahead: Vector3, foodHeight: number, scenery: OverlapParams, torso: OverlapParams, maxHeight: number?): CFrame?
	for _, offset in carryOffsets do
		if maxHeight and offset.Y>maxHeight+.001 then break end
		local target=rootFrame*offset
		if Clearance.clear(target,foodHeight,scenery,torso) and Clearance.clear(target+ahead,foodHeight,scenery,torso) then return offset end
	end
	return nil
end

function Clearance.params(tray: Model, character: Model): (OverlapParams, OverlapParams)
	local scenery=OverlapParams.new()
	scenery.FilterType=Enum.RaycastFilterType.Exclude
	scenery.FilterDescendantsInstances={tray,character}
	local torso=OverlapParams.new()
	torso.FilterType=Enum.RaycastFilterType.Include
	local bodyParts={}
	for _,name in {"UpperTorso","LowerTorso","Torso"} do
		local part=character:FindFirstChild(name)
		if part then table.insert(bodyParts,part) end
	end
	torso.FilterDescendantsInstances=bodyParts
	torso.MaxParts=1
	return scenery,torso
end

return Clearance
