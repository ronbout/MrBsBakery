--!strict
local Recipes = require(game:GetService("ReplicatedStorage").source.BakeryRecipes)
local Preparation = require(script.Parent.BakeryPreparation)
local Tray = require(script.Parent.CookieVisuals)

export type Batch = {
	id: number,
	recipe: Recipes.Id,
	tray: Tray.Batch,
	count: number,
	preparation: Preparation.State,
	animate: (Tray.Batch, number) -> (),
}
export type View = { target: Vector3, point: CFrame, fov: number, exit: Vector3?, handoffHeight: number? }
type IsBatchActive = () -> boolean
type TrayHandoff = (Vector3?) -> boolean
export type Methods = { [Recipes.CookingMethod]: boolean }
export type Presentation = {
	load: string,
	watch: string,
	collect: string,
	carry: string,
	loading: string,
	ready: string,
	unloading: string,
	busy: string,
	watching: string,
}
export type Appliance = {
	id: string,
	label: string,
	model: Model,
	methods: Methods,
	text: Presentation,
	controls: Controls,
}
export type Controls = {
	prompt: ProximityPrompt,
	view: View?,
	load: (Batch, IsBatchActive) -> (),
	cook: (Batch, Recipes.CookingSpec, number) -> (),
	ready: () -> (),
	unload: (Batch, IsBatchActive, TrayHandoff) -> (),
	reset: () -> (),
}
export type Phase = "Loading" | "Cooking" | "Ready" | "Unloading"
type CookingJob = { batch: Batch, phase: Phase, timer: thread? }
type RegistryEntry = { appliance: Appliance, promptConnection: RBXScriptConnection, job: CookingJob? }
local appliancesById: { [string]: RegistryEntry } = {}
local assignmentsByOrderId: { [number]: RegistryEntry } = {}
local interactionHandler: ((Player, Appliance, number?) -> ())? = nil
local Cooking = {}

function Cooking.bind(onInteract: (Player, Appliance, number?) -> ())
	assert(not interactionHandler, "Cooking interaction already bound")
	interactionHandler = onInteract
end

function Cooking.register(appliance: Appliance)
	assert(not appliancesById[appliance.id], "Duplicate cooking station " .. appliance.id)
	appliance.controls.prompt.Enabled = false
	local promptConnection = appliance.controls.prompt.Triggered:Connect(function(player)
		local entry = appliancesById[appliance.id]
		local onInteract = interactionHandler
		if entry and entry.appliance == appliance and onInteract then
			local job = entry.job
			onInteract(player, appliance, if job then job.batch.id else nil)
		end
	end)
	appliancesById[appliance.id] = { appliance = appliance, promptConnection = promptConnection }
end

function Cooking.release(orderId: number)
	local entry = assignmentsByOrderId[orderId]
	if not entry then
		return
	end
	assignmentsByOrderId[orderId] = nil
	local job = entry.job
	entry.job = nil
	if job and job.timer then
		task.cancel(job.timer)
	end
	entry.appliance.model:SetAttribute("OrderId", nil)
	entry.appliance.controls.reset()
end

function Cooking.unregister(appliance: Appliance): number?
	local entry = appliancesById[appliance.id]
	if not entry or entry.appliance ~= appliance then
		return nil
	end
	appliancesById[appliance.id] = nil
	entry.promptConnection:Disconnect()
	appliance.controls.prompt.Enabled = false
	local job = entry.job
	if job then
		Cooking.release(job.batch.id)
		return job.batch.id
	end
	return nil
end

function Cooking.supports(method: Recipes.CookingMethod): boolean
	for _, entry in appliancesById do
		if entry.appliance.methods[method] then
			return true
		end
	end
	return false
end

function Cooking.available(method: Recipes.CookingMethod?): boolean
	for _, entry in appliancesById do
		if not entry.job and (not method or entry.appliance.methods[method]) then
			return true
		end
	end
	return false
end

function Cooking.label(orderId: number): string?
	local entry = assignmentsByOrderId[orderId]
	return if entry then entry.appliance.label else nil
end

-- Before assignment, only suggest an appliance type if the compatible choices agree.
function Cooking.presentation(orderId: number, method: Recipes.CookingMethod, freeOnly: boolean): Presentation?
	local assigned = assignmentsByOrderId[orderId]
	if assigned then
		return assigned.appliance.text
	end
	local candidate: Presentation? = nil
	for _, entry in appliancesById do
		if entry.appliance.methods[method] and (not freeOnly or not entry.job) then
			if candidate and candidate ~= entry.appliance.text then
				return nil
			end
			candidate = entry.appliance.text
		end
	end
	return candidate
end

function Cooking.refresh(carriedMethod: Recipes.CookingMethod?, handsFree: boolean)
	for _, entry in appliancesById do
		local appliance, job = entry.appliance, entry.job
		local equipmentText = appliance.text
		local promptAction: string? = nil
		if not job and carriedMethod and appliance.methods[carriedMethod] then
			promptAction = equipmentText.load
		elseif job and job.phase == "Cooking" and appliance.controls.view then
			promptAction = equipmentText.watch
		elseif job and job.phase == "Ready" and handsFree then
			promptAction = equipmentText.collect
		end
		appliance.controls.prompt.Enabled = promptAction ~= nil
		if promptAction then
			appliance.controls.prompt.ActionText = promptAction
		end
	end
end

-- Reserve before the first yield. Job identity invalidates delayed work after cancellation or reuse.
function Cooking.dispatch(
	appliance: Appliance,
	batch: Batch,
	isIntroductoryBatch: () -> boolean,
	onPhaseChanged: (Phase, number?) -> ()
): boolean
	local entry = appliancesById[appliance.id]
	if not entry or entry.appliance ~= appliance or entry.job or assignmentsByOrderId[batch.id] then
		return false
	end
	local recipe = Recipes.definitions[batch.recipe]
	local method = recipe.cooking.method
	if
		not appliance.methods[method]
		or batch.count ~= recipe.batchSize
		or not Preparation.canCook(batch.preparation, recipe, method)
	then
		return false
	end
	local job: CookingJob = { batch = batch, phase = "Loading" }
	entry.job = job
	assignmentsByOrderId[batch.id] = entry
	appliance.model:SetAttribute("OrderId", batch.id)
	local function isCurrentJob(): boolean
		return entry.job == job
	end
	onPhaseChanged("Loading", nil)
	appliance.controls.load(batch, isCurrentJob)
	if not isCurrentJob() then
		return false
	end
	local cookSeconds = if isIntroductoryBatch() then Recipes.firstCookGameSeconds else recipe.cooking.gameSeconds
	job.phase = "Cooking"
	appliance.controls.cook(batch, recipe.cooking, cookSeconds)
	if not isCurrentJob() then
		return false
	end
	onPhaseChanged("Cooking", cookSeconds)
	job.timer = task.delay(cookSeconds, function()
		job.timer = nil
		if not isCurrentJob() then
			return
		end
		batch.preparation.cooked = batch.count
		batch.preparation.cookedMethod = method
		job.phase = "Ready"
		appliance.controls.ready()
		onPhaseChanged("Ready", nil)
	end)
	return true
end

function Cooking.collect(appliance: Appliance, orderId: number, handoffTray: TrayHandoff): boolean
	local entry = assignmentsByOrderId[orderId]
	if not entry or entry.appliance ~= appliance then
		return false
	end
	local job = entry.job
	if not job or job.phase ~= "Ready" then
		return false
	end
	job.phase = "Unloading"
	appliance.controls.prompt.Enabled = false
	local trayTransferred = false
	local function isCurrentJob(): boolean
		return entry.job == job
	end
	appliance.controls.unload(job.batch, isCurrentJob, function(exitDirection)
		if trayTransferred or not isCurrentJob() then
			return false
		end
		trayTransferred = handoffTray(exitDirection)
		return trayTransferred
	end)
	if not isCurrentJob() then
		return false
	end
	if trayTransferred then
		Cooking.release(orderId)
	else
		job.phase = "Ready"
	end
	return trayTransferred
end

return Cooking
