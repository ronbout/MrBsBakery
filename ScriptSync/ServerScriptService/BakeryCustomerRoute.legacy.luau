--!strict
-- Two counter positions share the entrance and exit. The second opens after the first sale.
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local bakery = workspace:WaitForChild("SprinkleBakery")
local route = bakery:WaitForChild("CustomerRoute")
local template = ServerStorage:WaitForChild("BakeryCustomer") :: Model

local stops: {BasePart} = {}
for _, marker in route:GetChildren() do
	if marker:IsA("BasePart") then
		table.insert(stops, marker)
	end
end
table.sort(stops, function(a, b)
	return a.Name < b.Name
end)
assert(#stops == 7, "Expected seven bakery route markers")

local function loadTrack(animator: Animator, id: number, priority: Enum.AnimationPriority): AnimationTrack
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. id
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

local secondCounter = Vector3.new(3.2, stops[4].Position.Y, 4.7)

local function follow(customer: Model, slot: number): (boolean, string?)
	local humanoid = customer:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = customer:WaitForChild("HumanoidRootPart") :: BasePart
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local idle = loadTrack(animator, 507766666, Enum.AnimationPriority.Idle)
	local walk = loadTrack(animator, 507777826, Enum.AnimationPriority.Movement)
	humanoid.WalkSpeed = 9
	walk:Play(.15)
	for i = 2, #stops do
		local stop = stops[i]
		local target = if i == 4 and slot == 2 then secondCounter else stop.Position
		humanoid:MoveTo(target)
		local reached = humanoid.MoveToFinished:Wait()
		if not reached and humanoid.Health > 0 then
			humanoid:MoveTo(target)
			reached = humanoid.MoveToFinished:Wait()
		end
		if not reached or humanoid.Health <= 0 then return false, stop.Name end
		if i == 4 then
			customer:PivotTo(CFrame.lookAt(root.Position, Vector3.new(root.Position.X, root.Position.Y, 1)))
			walk:Stop(.15)
			idle:Play(.15)
			customer:SetAttribute("AtCounter", true)
			repeat
				task.wait(.12)
			until customer:GetAttribute("Served") == true or humanoid.Health <= 0 or not customer.Parent
			if humanoid.Health <= 0 or not customer.Parent then return false, "Counter" end
			task.wait(2.3)
			idle:Stop(.15)
			walk:Play(.15)
		end
	end
	return true, nil
end

local upcoming = {
	{"Cookie", ""}, {"Cupcake","Strawberry"}, {"Donut","Strawberry"},
	{"Cookie",""}, {"Donut","Vanilla"}, {"Cupcake","Strawberry"},
}
local nextOrder = 0
local function work(slot: number)
	while true do
		nextOrder += 1
		local menu = upcoming[(nextOrder-1) % #upcoming + 1]
		if route:GetAttribute("CocoaUnlocked")==true and nextOrder%5==0 then
			menu={"Donut","Cocoa"}
		end
		local customer = template:Clone()
		customer.Name = "BakeryCustomer" .. slot
		customer:SetAttribute("OrderId", nextOrder)
		customer:SetAttribute("CounterSlot", slot)
		customer:SetAttribute("Recipe", menu[1])
		customer:SetAttribute("Flavor", menu[2])
		for _, part in customer:GetDescendants() do
			if part:IsA("BasePart") then part.CollisionGroup = CUSTOMER_GROUP end
		end
		if slot == 2 then
			local hat = customer:FindFirstChild("Beret")
			if hat and hat:IsA("BasePart") then hat.Color = Color3.fromRGB(84,133,110) end
			local stem = customer:FindFirstChild("BeretStem")
			if stem and stem:IsA("BasePart") then stem.Color = Color3.fromRGB(84,133,110) end
		end
		local start = stops[1].Position + Vector3.new((slot-1)*1.35,3.1,0)
		customer:PivotTo(CFrame.lookAt(start, Vector3.new(start.X,start.Y,stops[2].Position.Z)))
		customer.Parent = bakery
		local root = customer:WaitForChild("HumanoidRootPart") :: BasePart
		root:SetNetworkOwner(nil)
		local ran, completed, failedStop = pcall(follow, customer, slot)
		customer:Destroy()
		if ran and completed then
			route:SetAttribute("CompletedCycles", (route:GetAttribute("CompletedCycles") :: number) + 1)
		else
			route:SetAttribute("FailedCycles", (route:GetAttribute("FailedCycles") :: number) + 1)
			warn("[Bakery customer route]", if ran then failedStop else completed)
		end
		task.wait(1.2)
	end
end

route:SetAttribute("CompletedCycles", 0)
route:SetAttribute("FailedCycles", 0)
task.wait(1)
task.spawn(work, 1)
while (route:GetAttribute("Sales") :: number? or 0) == 0 do task.wait(.2) end
task.spawn(work, 2)
