--!strict
local Tray = require(script.Parent.CookieVisuals)
local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)

local Effects = {}
local pink = Color3.fromRGB(232, 146, 168)
local berry = Color3.fromRGB(133, 55, 78)
local porcelain = Color3.fromRGB(245, 233, 218)
local steel = Color3.fromRGB(174, 164, 171)
local mint = Color3.fromRGB(134, 180, 158)

local function createAudioPlayer(
	part: BasePart,
	name: string,
	audioAssetId: string,
	volume: number,
	looped: boolean
): AudioPlayer
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = name .. "Emitter"
	emitter.Parent = part
	local audioPlayer = Instance.new("AudioPlayer")
	audioPlayer.Name = name
	audioPlayer.Asset = "rbxassetid://" .. audioAssetId
	audioPlayer.Volume = volume
	audioPlayer.Looping = looped
	audioPlayer.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audioPlayer
	wire.TargetInstance = emitter
	wire.Parent = audioPlayer
	return audioPlayer
end

local function addFaceLabel(part: BasePart, message: string, color: Color3)
	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Face = Enum.NormalId.Back
	surfaceGui.CanvasSize = Vector2.new(160, 66)
	surfaceGui.Parent = part
	local faceLabel = Instance.new("TextLabel")
	faceLabel.Size = UDim2.fromScale(1, 1)
	faceLabel.BackgroundTransparency = 1
	faceLabel.Text = message
	faceLabel.TextColor3 = color
	faceLabel.Font = Enum.Font.GothamBold
	faceLabel.TextScaled = true
	faceLabel.Parent = surfaceGui
end

local function setupChipDispenser(parent: Instance, chipOutlet: Vector3)
	local dispenserModel = Instance.new("Model")
	dispenserModel.Name = "ChipDispenser"
	dispenserModel.Parent = parent
	local chocolateColor = Color3.fromRGB(92, 51, 43)
	Tray.part(
		"DispenserStand",
		dispenserModel,
		Vector3.new(0.18, 1.93, 0.21),
		mint,
		CFrame.new(chipOutlet + Vector3.new(0, -0.24, -0.70))
	)
	local hopper = Tray.part(
		"ChocolateHopper",
		dispenserModel,
		Vector3.new(0.90, 0.73, 0.64),
		chocolateColor,
		CFrame.new(chipOutlet + Vector3.new(0, 0.52, -0.14))
	)
	addFaceLabel(hopper, "CHIPS", porcelain)
	Tray.part(
		"DispenserLid",
		dispenserModel,
		Vector3.new(1.02, 0.10, 0.75),
		mint,
		CFrame.new(chipOutlet + Vector3.new(0, 0.92, -0.14))
	)
	Tray.part(
		"DispenserChute",
		dispenserModel,
		Vector3.new(0.40, 0.27, 0.33),
		steel,
		CFrame.new(chipOutlet + Vector3.new(0, 0.13, 0))
	)
	local dispenserLever = Tray.part(
		"DispenserLever",
		dispenserModel,
		Vector3.new(0.18, 0.20, 0.24),
		pink,
		CFrame.new(chipOutlet + Vector3.new(0.49, 0.31, 0.20)),
		Enum.PartType.Ball
	)
	for _, item in dispenserModel:GetChildren() do
		if item:IsA("BasePart") then
			item.CanQuery = true
		end
	end
	local leverRestFrame = dispenserLever.CFrame
	return function()
		Tray.tween(dispenserLever, 0.10, Enum.EasingStyle.Quad, { CFrame = leverRestFrame * CFrame.new(0, -0.10, 0) }).Completed
			:Once(function()
				if dispenserLever.Parent then
					Tray.tween(dispenserLever, 0.16, Enum.EasingStyle.Quad, { CFrame = leverRestFrame })
				end
			end)
	end
end

function Effects.new(orderProps: Instance, pantryPoint: BasePart)
	local pantrySound = createAudioPlayer(pantryPoint, "IngredientRustle", "9117233449", 0.32, false)
	pantrySound.PlaybackSpeed = 1.35

	local dispenseChips = setupChipDispenser(orderProps, Config.chipOutlet)
	local standMixer = Instance.new("Model")
	standMixer.Name = "StandMixer"
	standMixer.Parent = orderProps
	local mixerBowlPosition = Config.mixerBowl
	local function createMixerPart(name: string, size: Vector3, color: Color3, delta: CFrame, shape: Enum.PartType?)
		return Tray.part(name, standMixer, size, color, CFrame.new(mixerBowlPosition) * delta, shape)
	end
	local mixerBase = createMixerPart(
		"Pedestal",
		Vector3.new(2.54, 0.25, 1.77),
		pink,
		CFrame.new(-0.29, -0.53, -0.05),
		Enum.PartType.Ball
	)
	createMixerPart("Column", Vector3.new(0.61, 1.79, 0.83), pink, CFrame.new(-1.15, 0.19, -0.25), Enum.PartType.Ball)
	createMixerPart(
		"MotorHead",
		Vector3.new(2.18, 0.64, 0.98),
		pink,
		CFrame.new(-0.47, 1.01, -0.15),
		Enum.PartType.Ball
	)
	createMixerPart("Badge", Vector3.new(0.49, 0.17, 0.03), berry, CFrame.new(-0.69, 1.04, 0.329))
	local mixerSwitch =
		Tray.part("MixerSwitch", standMixer, Vector3.new(0.45, 0.26, 0.13), mint, CFrame.new(Config.mixerSwitch))
	addFaceLabel(mixerSwitch, "ON", berry)
	createMixerPart("Bowl", Vector3.new(1.43, 0.70, 1.44), porcelain, CFrame.new(0, -0.145, 0), Enum.PartType.Ball)
	local axis = CFrame.Angles(0, 0, math.pi / 2)
	createMixerPart(
		"BowlRim",
		Vector3.new(0.09, 1.43, 1.43),
		steel,
		CFrame.new(0, 0.125, 0) * axis,
		Enum.PartType.Cylinder
	)
	createMixerPart(
		"BowlInterior",
		Vector3.new(0.02, 1.27, 1.27),
		Color3.fromRGB(199, 181, 170),
		CFrame.new(0, 0.174, 0) * axis,
		Enum.PartType.Cylinder
	)
	local batter =
		createMixerPart("Batter", Vector3.new(1.24, 0.17, 1.23), porcelain, CFrame.new(0, 0.154, 0), Enum.PartType.Ball)
	local batterFolds = {}
	for i = 1, 5 do
		batterFolds[i] = createMixerPart(
			"BatterFold",
			Vector3.new(0.29, 0.036, 0.13),
			Color3.fromRGB(255, 235, 192),
			CFrame.identity,
			Enum.PartType.Ball
		)
	end
	local beaterSpindle =
		createMixerPart("BeaterSpindle", Vector3.new(0.12, 0.44, 0.12), steel, CFrame.new(0, 0.58, 0), nil)
	local beaterLoops = {}
	for i = 1, 4 do
		beaterLoops[i] = createMixerPart(
			"BeaterLoop",
			Vector3.new(0.05, 0.32, 0.065),
			porcelain,
			CFrame.identity,
			Enum.PartType.Ball
		)
	end
	local mixerMotor = createAudioPlayer(mixerBase, "MixerMotor", "9113457404", 0.23, true)
	mixerMotor.PlaybackSpeed = 0.85

	local function updateMixer(mixProgress: number, beaterAngle: number, isMixing: boolean)
		batter.Transparency = if isMixing then 0 else 1
		batter.Color = Color3.fromRGB(249, 241, 220):Lerp(Color3.fromRGB(245, 199, 126), mixProgress)
		batter.Size = Vector3.new(1.14 + 0.10 * mixProgress, 0.125 + 0.06 * mixProgress, 1.14 + 0.10 * mixProgress)
		for i, fold in batterFolds do
			local theta = beaterAngle * 0.6 + i * math.pi * 2 / #batterFolds
			local radius = 0.32 - 0.09 * mixProgress
			fold.CFrame = CFrame.new(mixerBowlPosition)
				* CFrame.Angles(0, theta, 0)
				* CFrame.new(radius, 0.23, 0)
				* CFrame.Angles(0, -0.6, 0)
			fold.Transparency = if isMixing then 0.13 + mixProgress * 0.34 else 1
		end
		local spindleFrame = beaterSpindle.CFrame * CFrame.Angles(0, beaterAngle, 0)
		for i, wire in beaterLoops do
			wire.CFrame = spindleFrame
				* CFrame.Angles(0, i * math.pi / 2, 0)
				* CFrame.new(0.105, -0.28, 0)
				* CFrame.Angles(0, 0, 0.26)
		end
	end
	for _, item in standMixer:GetChildren() do
		if item:IsA("BasePart") then
			item.CanQuery = true
		end
	end
	updateMixer(0, 0, false)
	return {
		mix = updateMixer,
		dispense = dispenseChips,
		motorSpeed = function(speed: number)
			mixerMotor.PlaybackSpeed = 0.50 + 0.45 * speed
			mixerMotor.Volume = 0.05 + 0.18 * speed
		end,
		batterRemaining = function(fraction: number)
			batter.Size = Vector3.new(1.24, 0.17, 1.24) * (0.48 + 0.52 * fraction)
			batter.Transparency = if fraction == 0 then 1 else 0
			for _, fold in batterFolds do
				fold.Transparency = 1
			end
		end,
		run = function(running: boolean)
			mixerSwitch.Color = if running then Color3.fromRGB(209, 128, 147) else mint
			if running then
				mixerMotor.PlaybackSpeed = 0.50
				mixerMotor.Volume = 0.05
				mixerMotor:Play()
			else
				mixerMotor:Stop()
			end
		end,
		collect = function(characterRoot: BasePart, recipeId: string, upgraded: boolean)
			local pantryPosition = pantryPoint.Position
				+ Vector3.new(
					if upgraded then -0.8 else 0,
					if upgraded then 0.55 else 2.08,
					if upgraded then -2.95 else -2.2
				)
			local collectionPosition =
				Vector3.new(characterRoot.Position.X, characterRoot.Position.Y + 0.7, characterRoot.Position.Z)
					:Lerp(pantryPosition, 0.24)
			local packetColor = if recipeId == "Cookie" then berry elseif recipeId == "Cupcake" then pink else mint
			pantrySound.TimePosition = 0
			pantrySound:Play()
			for i = 1, 2 do
				local packet = Instance.new("Model")
				packet.Name = "IngredientPacket"
				packet.Parent = orderProps
				local packetFrame = CFrame.new(pantryPosition + Vector3.new((i - 1.5) * 0.59, 0, 0))
					* CFrame.Angles(0, -0.25, (i - 1.5) * 0.32)
				Tray.part(
					"PaperPacket",
					packet,
					Vector3.new(0.48, 0.65, 0.28),
					porcelain,
					packetFrame,
					Enum.PartType.Ball
				)
				Tray.part(
					"LabelBand",
					packet,
					Vector3.new(0.47, 0.17, 0.242),
					packetColor,
					packetFrame,
					Enum.PartType.Ball
				)
				for _, item in packet:GetChildren() do
					local packetPart = item :: BasePart
					local offset = packetPart.CFrame - packetFrame.Position
					Tray.tween(
						packetPart,
						0.18,
						Enum.EasingStyle.Quad,
						{ CFrame = offset + pantryPosition + Vector3.new((i - 1.5) * 0.6, 0.48, 0.22) }
					)
					task.delay(0.18, function()
						if packetPart.Parent then
							Tray.tween(packetPart, 0.3, Enum.EasingStyle.Quad, {
								CFrame = offset + collectionPosition + Vector3.new((i - 1.5) * 0.55, 0, 0),
								Transparency = 1,
							})
						end
					end)
				end
				task.delay(0.53, function()
					packet:Destroy()
				end)
			end
		end,
	}
end

return Effects
