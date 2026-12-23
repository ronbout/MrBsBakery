--!strict
-- Two counter positions share the entrance and exit. The second opens after the first sale.
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local bakery = workspace:WaitForChild("SprinkleBakery")
local customerRoute = bakery:WaitForChild("CustomerRoute")
local customerTemplate = ServerStorage:WaitForChild("BakeryCustomer") :: Model

local routeStops: { BasePart } = {}
for _, marker in customerRoute:GetChildren() do
	if marker:IsA("BasePart") then
		table.insert(routeStops, marker)
	end
end
table.sort(routeStops, function(firstStop: BasePart, secondStop: BasePart)
	return firstStop.Name < secondStop.Name
end)
assert(#routeStops == 7, "Expected seven bakery route markers")

local function loadAnimationTrack(
	animator: Animator,
	animationId: number,
	priority: Enum.AnimationPriority
): AnimationTrack
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. animationId
	local track = animator:LoadAnimation(animation)
	animation:Destroy()
	track.Priority = priority
	track.Looped = true
	return track
end

local CUSTOMER_GROUP = "BakeryCustomers"
if not PhysicsService:IsCollisionGroupRegistered(CUSTOMER_GROUP) then
	PhysicsService:RegisterCollisionGroup(CUSTOMER_GROUP)
end
PhysicsService:CollisionGroupSetCollidable(CUSTOMER_GROUP, CUSTOMER_GROUP, false)

local secondCounterPosition = Vector3.new(3.2, routeStops[4].Position.Y, 4.7)

local function followCustomerRoute(customer: Model, counterSlot: number): (boolean, string?)
	local humanoid = customer:FindFirstChildOfClass("Humanoid") :: Humanoid
	local customerRoot = customer:WaitForChild("HumanoidRootPart") :: BasePart
	local existingAnimator = humanoid:FindFirstChildOfClass("Animator")
	local animator = existingAnimator or Instance.new("Animator")
	if not existingAnimator then
		animator.Parent = humanoid
	end
	local idleTrack = loadAnimationTrack(animator, 507766666, Enum.AnimationPriority.Idle)
	local walkTrack = loadAnimationTrack(animator, 507777826, Enum.AnimationPriority.Movement)
	humanoid.WalkSpeed = 9
	walkTrack:Play(0.15)
	for i = 2, #routeStops do
		local stop = routeStops[i]
		local stopPosition = if i == 4 and counterSlot == 2 then secondCounterPosition else stop.Position
		humanoid:MoveTo(stopPosition)
		local reachedStop = humanoid.MoveToFinished:Wait()
		if not reachedStop and humanoid.Health > 0 then
			humanoid:MoveTo(stopPosition)
			reachedStop = humanoid.MoveToFinished:Wait()
		end
		if not reachedStop or humanoid.Health <= 0 then
			return false, stop.Name
		end
		if i == 4 then
			customer:PivotTo(
				CFrame.lookAt(customerRoot.Position, Vector3.new(customerRoot.Position.X, customerRoot.Position.Y, 1))
			)
			walkTrack:Stop(0.15)
			idleTrack:Play(0.15)
			customer:SetAttribute("AtCounter", true)
			repeat
				task.wait(0.12)
			until customer:GetAttribute("Served") == true or humanoid.Health <= 0 or not customer.Parent
			if humanoid.Health <= 0 or not customer.Parent then
				return false, "Counter"
			end
			task.wait(2.3)
			idleTrack:Stop(0.15)
			walkTrack:Play(0.15)
		end
	end
	return true, nil
end

local function runCustomerSlot(counterSlot: number)
	while true do
		local customer = customerTemplate:Clone()
		customer.Name = "BakeryCustomer" .. counterSlot
		customer:SetAttribute("CounterSlot", counterSlot)
		for _, part in customer:GetDescendants() do
			if part:IsA("BasePart") then
				part.CollisionGroup = CUSTOMER_GROUP
			end
		end
		if counterSlot == 2 then
			local beret = customer:FindFirstChild("Beret")
			if beret and beret:IsA("BasePart") then
				beret.Color = Color3.fromRGB(84, 133, 110)
			end
			local beretStem = customer:FindFirstChild("BeretStem")
			if beretStem and beretStem:IsA("BasePart") then
				beretStem.Color = Color3.fromRGB(84, 133, 110)
			end
		end
		local spawnPosition = routeStops[1].Position + Vector3.new((counterSlot - 1) * 1.35, 3.1, 0)
		customer:PivotTo(
			CFrame.lookAt(spawnPosition, Vector3.new(spawnPosition.X, spawnPosition.Y, routeStops[2].Position.Z))
		)
		customer.Parent = bakery
		local customerRoot = customer:WaitForChild("HumanoidRootPart") :: BasePart
		customerRoot:SetNetworkOwner(nil)
		local routeCallSucceeded, routeCompleted, failedStop = pcall(followCustomerRoute, customer, counterSlot)
		customer:Destroy()
		if routeCallSucceeded and routeCompleted then
			customerRoute:SetAttribute("CompletedCycles", (customerRoute:GetAttribute("CompletedCycles") :: number) + 1)
		else
			customerRoute:SetAttribute("FailedCycles", (customerRoute:GetAttribute("FailedCycles") :: number) + 1)
			warn("[Bakery customer route]", if routeCallSucceeded then failedStop else routeCompleted)
		end
		task.wait(1.2)
	end
end

customerRoute:SetAttribute("CompletedCycles", 0)
customerRoute:SetAttribute("FailedCycles", 0)
task.wait(1)
task.spawn(runCustomerSlot, 1)
while (customerRoute:GetAttribute("Sales") :: number? or 0) == 0 do
	task.wait(0.2)
end
task.spawn(runCustomerSlot, 2)
