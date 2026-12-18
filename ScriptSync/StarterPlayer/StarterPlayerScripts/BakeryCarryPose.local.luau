--!strict
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Clearance=require(game:GetService("ReplicatedStorage"):WaitForChild("source"):WaitForChild("BakeryTrayClearance"))

type Joint=Motor6D | AnimationConstraint
type Arm={shoulder: Joint, elbow: Joint, wrist: Joint, side: number}
type Pose={grip: Weld, arms: {Arm}, written: {[Joint]: CFrame}}
local active: {[Player]: Pose}={}

local function motor(part: Instance?, name: string): Joint?
	local item=part and part:FindFirstChild(name)
	if item and item:IsA("AnimationConstraint") and item.IsKinematic then return item end
	return if item and item:IsA("Motor6D") then item else nil
end

local function build(grip: Weld, character: Model): Pose
	local arms: {Arm}={}
	for _,side in {"Left","Right"} do
		local shoulder=motor(character:FindFirstChild(side.."UpperArm"),side.."Shoulder")
		local elbow=motor(character:FindFirstChild(side.."LowerArm"),side.."Elbow")
		local wrist=motor(character:FindFirstChild(side.."Hand"),side.."Wrist")
		if shoulder and elbow and wrist then
			table.insert(arms,{shoulder=shoulder,elbow=elbow,wrist=wrist,side=if side=="Left" then -1 else 1})
		end
	end
	return {grip=grip,arms=arms,written={}}
end

local function clearPose(pose: Pose)
	for joint,transform in pose.written do
		if joint.Parent and joint.Transform==transform then joint.Transform=CFrame.identity end
	end
end

local function orient(start: Vector3, finish: Vector3, a: Vector3, b: Vector3, root: CFrame): CFrame
	local direction=(finish-start).Unit
	local reference=if math.abs(direction:Dot(root.ZVector))>.96 then root.XVector else root.ZVector
	local limb=CFrame.lookAt(start,finish,reference)
	local bind=CFrame.lookAt(Vector3.zero,b-a,Vector3.zAxis)
	return limb*bind:Inverse()*CFrame.new(-a)
end

local function write(pose: Pose, joint: Joint, parent: CFrame, child: CFrame)
	local transform=(parent*joint.C0):ToObjectSpace(child*joint.C1)
	joint.Transform=transform
	pose.written[joint]=transform
end

local function solve(pose: Pose, arm: Arm, root: CFrame, torso: CFrame, tray: CFrame)
	local shoulder,elbow,wrist=arm.shoulder,arm.elbow,arm.wrist
	local start=(torso*shoulder.C0).Position
	local palm=tray*CFrame.new(arm.side*.92,-.16,.57)*CFrame.Angles(math.pi/2,0,0)
	local target=(palm*wrist.C1).Position
	local upperLength=(elbow.C0.Position-shoulder.C1.Position).Magnitude
	local lowerLength=(wrist.C0.Position-elbow.C1.Position).Magnitude
	local delta=target-start
	if math.min(delta.Magnitude,upperLength,lowerLength)<.001 then return end
	local line=delta.Unit
	local distance=math.clamp(delta.Magnitude,math.abs(upperLength-lowerLength)+.001,upperLength+lowerLength-.001)
	local bend=-root.YVector-root.LookVector*.22
	local projected=bend-line*bend:Dot(line)
	if projected.Magnitude<.001 then projected=root.XVector*arm.side end
	local along=(upperLength^2-lowerLength^2+distance^2)/(2*distance)
	local height=math.sqrt(math.max(0,upperLength^2-along^2))
	local elbowPoint=start+line*along+projected.Unit*height
	local wristPoint=start+line*distance
	local upper=orient(start,elbowPoint,shoulder.C1.Position,elbow.C0.Position,root)
	local lower=orient(elbowPoint,wristPoint,elbow.C1.Position,wrist.C0.Position,root)
	palm+=wristPoint-target
	write(pose,shoulder,torso,upper)
	write(pose,elbow,upper,lower)
	write(pose,wrist,lower,palm)
end

local function driven(parent: CFrame,joint: Joint): CFrame
	return parent*joint.C0*joint.Transform*joint.C1:Inverse()
end

RunService.PreSimulation:Connect(function()
	for _,player in Players:GetPlayers() do
		local character=player.Character
		local root=character and character:FindFirstChild("HumanoidRootPart")
		local torso=character and character:FindFirstChild("UpperTorso")
		local marker=root and root:FindFirstChild("BakeryTrayGrip")
		local grip=if marker and marker:IsA("ObjectValue") then marker.Value else nil
		local pose=active[player]
		if not (character and root and root:IsA("BasePart") and torso and torso:IsA("BasePart")
			and grip and grip:IsA("Weld") and grip.Part0==root and grip.Part1 and grip.Parent) then
			if pose then clearPose(pose); active[player]=nil end
			continue
		end
		if not pose or pose.grip~=grip then
			if pose then clearPose(pose) end
			pose=build(grip,character)
			active[player]=pose
		end
		-- Animator still drives the torso and legs. Solve both arm chains from the
		-- same replicated tray joint after Animator has evaluated this frame.
		local rootFrame=root.CFrame
		local lower=character:FindFirstChild("LowerTorso")
		local rootJoint=motor(lower,"Root")
		local waist=motor(torso,"Waist")
		local torsoFrame=if rootJoint and waist then driven(driven(rootFrame,rootJoint),waist) else torso.CFrame
		local trayFrame=rootFrame*grip.C0*grip.C1:Inverse()
		for _,arm in pose.arms do solve(pose,arm,rootFrame,torsoFrame,trayFrame) end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local pose=active[player]
	if pose then clearPose(pose); active[player]=nil end
end)

-- The tray is still massless. Stop only the input that would push it into
-- furniture once no supported grip can clear that approach.
local localPlayer=Players.LocalPlayer
local motionGrip: Weld?=nil
local scenery: OverlapParams?=nil
local body: OverlapParams?=nil

RunService:BindToRenderStep("BakeryTrayClearance",Enum.RenderPriority.Input.Value+2,function(dt)
	local pose=active[localPlayer]
	local grip=pose and pose.grip
	local character=localPlayer.Character
	local humanoid=character and character:FindFirstChildOfClass("Humanoid")
	local root=grip and grip.Part0
	local tray=grip and grip.Part1 and grip.Part1.Parent
	local marker=root and root:FindFirstChild("BakeryTrayGrip")
	if not (grip and character and humanoid and root and tray and tray:IsA("Model") and marker) then
		motionGrip=nil
		return
	end
	if grip~=motionGrip then
		motionGrip=grip
		scenery,body=Clearance.params(tray,character)
	end
	local sceneParams,bodyParams=scenery,body
	if not (sceneParams and bodyParams) then return end
	local direction=humanoid.MoveDirection*Vector3.new(1,0,1)
	if direction.Magnitude<.02 then return end
	local foodHeight=marker:GetAttribute("FoodHeight")
	if typeof(foodHeight)~="number" then return end
	local distance=math.clamp(math.max(humanoid.WalkSpeed,root.AssemblyLinearVelocity.Magnitude)*dt*2.5,.28,1.2)

	local function canMove(vector: Vector3): boolean
		if vector.Magnitude<.02 then return false end
		local facing=CFrame.lookAt(root.Position,root.Position+vector)
		local delta=vector*distance
		if Clearance.clear(facing*grip.C0+delta,foodHeight,sceneParams,bodyParams) then return true end
		return Clearance.choose(facing+delta,Vector3.zero,foodHeight,sceneParams,bodyParams)~=nil
	end

	if canMove(direction) then return end
	local x,z=Vector3.new(direction.X,0,0),Vector3.new(0,0,direction.Z)
	if canMove(x) then
		humanoid:Move(x,false)
	elseif canMove(z) then
		humanoid:Move(z,false)
	else
		humanoid:Move(Vector3.zero,false)
	end
end)
