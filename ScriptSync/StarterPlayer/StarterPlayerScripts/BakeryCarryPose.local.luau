--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Clearance =
	require(game:GetService("ReplicatedStorage"):WaitForChild("source"):WaitForChild("BakeryTrayClearance"))

type Joint = Motor6D | AnimationConstraint
type Arm = { shoulder: Joint, elbow: Joint, wrist: Joint, side: number }
type Pose = { grip: Weld, arms: { Arm }, written: { [Joint]: CFrame } }
local posesByPlayer: { [Player]: Pose } = {}

local function findJoint(part: Instance?, name: string): Joint?
	local item = part and part:FindFirstChild(name)
	if item and item:IsA("AnimationConstraint") and item.IsKinematic then
		return item
	end
	return if item and item:IsA("Motor6D") then item else nil
end

local function buildCarryPose(grip: Weld, character: Model): Pose
	local arms: { Arm } = {}
	for _, side in { "Left", "Right" } do
		local shoulder = findJoint(character:FindFirstChild(side .. "UpperArm"), side .. "Shoulder")
		local elbow = findJoint(character:FindFirstChild(side .. "LowerArm"), side .. "Elbow")
		local wrist = findJoint(character:FindFirstChild(side .. "Hand"), side .. "Wrist")
		if shoulder and elbow and wrist then
			table.insert(
				arms,
				{ shoulder = shoulder, elbow = elbow, wrist = wrist, side = if side == "Left" then -1 else 1 }
			)
		end
	end
	return { grip = grip, arms = arms, written = {} }
end

local function clearPose(pose: Pose)
	for joint, transform in pose.written do
		if joint.Parent and joint.Transform == transform then
			joint.Transform = CFrame.identity
		end
	end
end

local function orientLimb(
	start: Vector3,
	finish: Vector3,
	localStart: Vector3,
	localEnd: Vector3,
	rootFrame: CFrame
): CFrame
	local direction = (finish - start).Unit
	local reference = if math.abs(direction:Dot(rootFrame.ZVector)) > 0.96 then rootFrame.XVector else rootFrame.ZVector
	local limbFrame = CFrame.lookAt(start, finish, reference)
	local bindFrame = CFrame.lookAt(Vector3.zero, localEnd - localStart, Vector3.zAxis)
	return limbFrame * bindFrame:Inverse() * CFrame.new(-localStart)
end

local function applyJointTransform(pose: Pose, joint: Joint, parentFrame: CFrame, childFrame: CFrame)
	local transform = (parentFrame * joint.C0):ToObjectSpace(childFrame * joint.C1)
	joint.Transform = transform
	pose.written[joint] = transform
end

local function solveArmPose(pose: Pose, arm: Arm, rootFrame: CFrame, torsoFrame: CFrame, trayFrame: CFrame)
	local shoulder, elbow, wrist = arm.shoulder, arm.elbow, arm.wrist
	local shoulderPosition = (torsoFrame * shoulder.C0).Position
	local palm = trayFrame * CFrame.new(arm.side * 0.92, -0.16, 0.57) * CFrame.Angles(math.pi / 2, 0, 0)
	local wristTarget = (palm * wrist.C1).Position
	local upperLength = (elbow.C0.Position - shoulder.C1.Position).Magnitude
	local lowerLength = (wrist.C0.Position - elbow.C1.Position).Magnitude
	local delta = wristTarget - shoulderPosition
	if math.min(delta.Magnitude, upperLength, lowerLength) < 0.001 then
		return
	end
	local line = delta.Unit
	local distance =
		math.clamp(delta.Magnitude, math.abs(upperLength - lowerLength) + 0.001, upperLength + lowerLength - 0.001)
	local bend = -rootFrame.YVector - rootFrame.LookVector * 0.22
	local projected = bend - line * bend:Dot(line)
	if projected.Magnitude < 0.001 then
		projected = rootFrame.XVector * arm.side
	end
	local along = (upperLength ^ 2 - lowerLength ^ 2 + distance ^ 2) / (2 * distance)
	local height = math.sqrt(math.max(0, upperLength ^ 2 - along ^ 2))
	local elbowPoint = shoulderPosition + line * along + projected.Unit * height
	local wristPoint = shoulderPosition + line * distance
	local upperArmFrame = orientLimb(shoulderPosition, elbowPoint, shoulder.C1.Position, elbow.C0.Position, rootFrame)
	local forearmFrame = orientLimb(elbowPoint, wristPoint, elbow.C1.Position, wrist.C0.Position, rootFrame)
	palm += wristPoint - wristTarget
	applyJointTransform(pose, shoulder, torsoFrame, upperArmFrame)
	applyJointTransform(pose, elbow, upperArmFrame, forearmFrame)
	applyJointTransform(pose, wrist, forearmFrame, palm)
end

local function drivenPartFrame(parent: CFrame, joint: Joint): CFrame
	return parent * joint.C0 * joint.Transform * joint.C1:Inverse()
end

RunService.PreSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local characterRoot = character and character:FindFirstChild("HumanoidRootPart")
		local upperTorso = character and character:FindFirstChild("UpperTorso")
		local gripMarker = characterRoot and characterRoot:FindFirstChild("BakeryTrayGrip")
		local grip = if gripMarker and gripMarker:IsA("ObjectValue") then gripMarker.Value else nil
		local pose = posesByPlayer[player]
		if
			not (
				character
				and characterRoot
				and characterRoot:IsA("BasePart")
				and upperTorso
				and upperTorso:IsA("BasePart")
				and grip
				and grip:IsA("Weld")
				and grip.Part0 == characterRoot
				and grip.Part1
				and grip.Parent
			)
		then
			if pose then
				clearPose(pose)
				posesByPlayer[player] = nil
			end
			continue
		end
		if not pose or pose.grip ~= grip then
			if pose then
				clearPose(pose)
			end
			pose = buildCarryPose(grip, character)
			posesByPlayer[player] = pose
		end
		-- Animator still drives the torso and legs. Solve both arm chains from the
		-- same replicated tray joint after Animator has evaluated this frame.
		local rootFrame = characterRoot.CFrame
		local lowerTorso = character:FindFirstChild("LowerTorso")
		local rootJoint = findJoint(lowerTorso, "Root")
		local waist = findJoint(upperTorso, "Waist")
		local torsoFrame = if rootJoint and waist
			then drivenPartFrame(drivenPartFrame(rootFrame, rootJoint), waist)
			else upperTorso.CFrame
		local trayFrame = rootFrame * grip.C0 * grip.C1:Inverse()
		for _, arm in pose.arms do
			solveArmPose(pose, arm, rootFrame, torsoFrame, trayFrame)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local pose = posesByPlayer[player]
	if pose then
		clearPose(pose)
		posesByPlayer[player] = nil
	end
end)

-- The tray is still massless. Stop only the input that would push it into
-- furniture once no supported grip can clear that approach.
local localPlayer = Players.LocalPlayer
local motionGrip: Weld? = nil
local cachedSceneryParams: OverlapParams? = nil
local cachedTorsoParams: OverlapParams? = nil

RunService:BindToRenderStep("BakeryTrayClearance", Enum.RenderPriority.Input.Value + 2, function(dt)
	local pose = posesByPlayer[localPlayer]
	local grip = pose and pose.grip
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local characterRoot = grip and grip.Part0
	local tray = grip and grip.Part1 and grip.Part1.Parent
	local gripMarker = characterRoot and characterRoot:FindFirstChild("BakeryTrayGrip")
	if not (grip and character and humanoid and characterRoot and tray and tray:IsA("Model") and gripMarker) then
		motionGrip = nil
		return
	end
	if grip ~= motionGrip then
		motionGrip = grip
		cachedSceneryParams, cachedTorsoParams = Clearance.params(tray, character)
	end
	local sceneryParams, torsoParams = cachedSceneryParams, cachedTorsoParams
	if not (sceneryParams and torsoParams) then
		return
	end
	local moveDirection = humanoid.MoveDirection * Vector3.new(1, 0, 1)
	if moveDirection.Magnitude < 0.02 then
		return
	end
	local foodHeight = gripMarker:GetAttribute("FoodHeight")
	if typeof(foodHeight) ~= "number" then
		return
	end
	local lookaheadDistance =
		math.clamp(math.max(humanoid.WalkSpeed, characterRoot.AssemblyLinearVelocity.Magnitude) * dt * 2.5, 0.28, 1.2)

	local function canMove(vector: Vector3): boolean
		if vector.Magnitude < 0.02 then
			return false
		end
		local facing = CFrame.lookAt(characterRoot.Position, characterRoot.Position + vector)
		local predictedMovement = vector * lookaheadDistance
		if Clearance.clear(facing * grip.C0 + predictedMovement, foodHeight, sceneryParams, torsoParams) then
			return true
		end
		return Clearance.choose(facing + predictedMovement, Vector3.zero, foodHeight, sceneryParams, torsoParams) ~= nil
	end

	if canMove(moveDirection) then
		return
	end
	local x, z = Vector3.new(moveDirection.X, 0, 0), Vector3.new(0, 0, moveDirection.Z)
	if canMove(x) then
		humanoid:Move(x, false)
	elseif canMove(z) then
		humanoid:Move(z, false)
	else
		humanoid:Move(Vector3.zero, false)
	end
end)
