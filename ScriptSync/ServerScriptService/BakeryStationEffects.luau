--!strict
local Tray=require(script.Parent.CookieVisuals)
local Config=require(game:GetService("ReplicatedStorage").source.BakeryConfig)

local Effects={}
local pink=Color3.fromRGB(232,146,168)
local berry=Color3.fromRGB(133,55,78)
local porcelain=Color3.fromRGB(245,233,218)
local steel=Color3.fromRGB(174,164,171)
local mint=Color3.fromRGB(134,180,158)

local function audio(part: BasePart,name: string,id: string,volume: number,loop: boolean): AudioPlayer
	local emitter=Instance.new("AudioEmitter")
	emitter.Name=name.."Emitter"
	emitter.Parent=part
	local source=Instance.new("AudioPlayer")
	source.Name=name
	source.Asset="rbxassetid://"..id
	source.Volume=volume
	source.Looping=loop
	source.Parent=part
	local wire=Instance.new("Wire")
	wire.SourceInstance=source
	wire.TargetInstance=emitter
	wire.Parent=source
	return source
end

local function faceText(part: BasePart, message: string, color: Color3)
	local face=Instance.new("SurfaceGui")
	face.Face=Enum.NormalId.Back
	face.CanvasSize=Vector2.new(160,66)
	face.Parent=part
	local text=Instance.new("TextLabel")
	text.Size=UDim2.fromScale(1,1)
	text.BackgroundTransparency=1
	text.Text=message
	text.TextColor3=color
	text.Font=Enum.Font.GothamBold
	text.TextScaled=true
	text.Parent=face
end

local function dispenser(parent: Instance, outlet: Vector3)
	local model=Instance.new("Model")
	model.Name="ChipDispenser"
	model.Parent=parent
	local chocolate=Color3.fromRGB(92,51,43)
	Tray.part("DispenserStand",model,Vector3.new(.18,1.93,.21),mint,CFrame.new(outlet+Vector3.new(0,-.24,-.70)))
	local hopper=Tray.part("ChocolateHopper",model,Vector3.new(.90,.73,.64),chocolate,CFrame.new(outlet+Vector3.new(0,.52,-.14)))
	faceText(hopper,"CHIPS",porcelain)
	Tray.part("DispenserLid",model,Vector3.new(1.02,.10,.75),mint,CFrame.new(outlet+Vector3.new(0,.92,-.14)))
	Tray.part("DispenserChute",model,Vector3.new(.40,.27,.33),steel,CFrame.new(outlet+Vector3.new(0,.13,0)))
	local lever=Tray.part("DispenserLever",model,Vector3.new(.18,.20,.24),pink,CFrame.new(outlet+Vector3.new(.49,.31,.20)),Enum.PartType.Ball)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then item.CanQuery=true end
	end
	local home=lever.CFrame
	return function()
		Tray.tween(lever,.10,Enum.EasingStyle.Quad,{CFrame=home*CFrame.new(0,-.10,0)}).Completed:Once(function()
			if lever.Parent then Tray.tween(lever,.16,Enum.EasingStyle.Quad,{CFrame=home}) end
		end)
	end
end

function Effects.new(props: Instance, pantryPoint: BasePart)
	local pantrySound=audio(pantryPoint,"IngredientRustle","9117233449",.32,false)
	pantrySound.PlaybackSpeed=1.35

 	local dispense=dispenser(props,Config.chipOutlet)
	local equipment=Instance.new("Model")
	equipment.Name="StandMixer"
	equipment.Parent=props
	local center=Config.mixerBowl
	local function piece(name: string,size: Vector3,color: Color3,delta: CFrame,shape: Enum.PartType?)
		return Tray.part(name,equipment,size,color,CFrame.new(center)*delta,shape)
	end
	local base=piece("Pedestal",Vector3.new(2.54,.25,1.77),pink,CFrame.new(-.29,-.53,-.05),Enum.PartType.Ball)
	piece("Column",Vector3.new(.61,1.79,.83),pink,CFrame.new(-1.15,.19,-.25),Enum.PartType.Ball)
	piece("MotorHead",Vector3.new(2.18,.64,.98),pink,CFrame.new(-.47,1.01,-.15),Enum.PartType.Ball)
	piece("Badge",Vector3.new(.49,.17,.03),berry,CFrame.new(-.69,1.04,.329))
	local switch=Tray.part("MixerSwitch",equipment,Vector3.new(.45,.26,.13),mint,CFrame.new(Config.mixerSwitch))
	faceText(switch,"ON",berry)
	piece("Bowl",Vector3.new(1.43,.70,1.44),porcelain,CFrame.new(0,-.145,0),Enum.PartType.Ball)
	local axis=CFrame.Angles(0,0,math.pi/2)
	piece("BowlRim",Vector3.new(.09,1.43,1.43),steel,CFrame.new(0,.125,0)*axis,Enum.PartType.Cylinder)
	piece("BowlInterior",Vector3.new(.02,1.27,1.27),Color3.fromRGB(199,181,170),CFrame.new(0,.174,0)*axis,Enum.PartType.Cylinder)
	local batter=piece("Batter",Vector3.new(1.24,.17,1.23),porcelain,CFrame.new(0,.154,0),Enum.PartType.Ball)
	local swirl={}
	for i=1,5 do
		swirl[i]=piece("BatterFold",Vector3.new(.29,.036,.13),Color3.fromRGB(255,235,192),CFrame.identity,Enum.PartType.Ball)
	end
	local shaft=piece("BeaterSpindle",Vector3.new(.12,.44,.12),steel,CFrame.new(0,.58,0),nil)
	local beater={}
	for i=1,4 do
		beater[i]=piece("BeaterLoop",Vector3.new(.05,.32,.065),porcelain,CFrame.identity,Enum.PartType.Ball)
	end
	local motor=audio(base,"MixerMotor","9113457404",.23,true)
	motor.PlaybackSpeed=.85

	local function update(progress: number,angle: number,active: boolean)
		batter.Transparency=if active then 0 else 1
		batter.Color=Color3.fromRGB(249,241,220):Lerp(Color3.fromRGB(245,199,126),progress)
		batter.Size=Vector3.new(1.14+.10*progress,.125+.06*progress,1.14+.10*progress)
		for i,fold in swirl do
			local theta=angle*.6+i*math.pi*2/#swirl
			local radius=.32-.09*progress
			fold.CFrame=CFrame.new(center)*CFrame.Angles(0,theta,0)*CFrame.new(radius,.23,0)*CFrame.Angles(0,-.6,0)
			fold.Transparency=if active then .13+progress*.34 else 1
		end
		local axle=shaft.CFrame*CFrame.Angles(0,angle,0)
		for i,wire in beater do
			wire.CFrame=axle*CFrame.Angles(0,i*math.pi/2,0)*CFrame.new(.105,-.28,0)*CFrame.Angles(0,0,.26)
		end
	end
	for _, item in equipment:GetChildren() do
		if item:IsA("BasePart") then item.CanQuery=true end
	end
	update(0,0,false)
	return {
		mix=update,
		dispense=dispense,
		motorSpeed=function(speed: number)
			motor.PlaybackSpeed=.50+.45*speed
			motor.Volume=.05+.18*speed
		end,
		batterRemaining=function(fraction: number)
			batter.Size=Vector3.new(1.24,.17,1.24)*(.48+.52*fraction)
			batter.Transparency=if fraction==0 then 1 else 0
			for _, fold in swirl do fold.Transparency=1 end
		end,
		run=function(running: boolean)
			switch.Color=if running then Color3.fromRGB(209,128,147) else mint
			if running then motor.PlaybackSpeed=.50; motor.Volume=.05; motor:Play() else motor:Stop() end
		end,
		collect=function(root: BasePart,recipe: string,upgraded: boolean)
			local source=pantryPoint.Position+Vector3.new(if upgraded then -.8 else 0,if upgraded then .55 else 2.08,if upgraded then -2.95 else -2.2)
			local destination=Vector3.new(root.Position.X,root.Position.Y+.7,root.Position.Z):Lerp(source,.24)
			local accent=if recipe=="Cookie" then berry elseif recipe=="Cupcake" then pink else mint
			pantrySound.TimePosition=0
			pantrySound:Play()
			for i=1,2 do
				local packet=Instance.new("Model")
				packet.Name="IngredientPacket"
				packet.Parent=props
				local cf=CFrame.new(source+Vector3.new((i-1.5)*.59,0,0))*CFrame.Angles(0,-.25,(i-1.5)*.32)
				Tray.part("PaperPacket",packet,Vector3.new(.48,.65,.28),porcelain,cf,Enum.PartType.Ball)
				Tray.part("LabelBand",packet,Vector3.new(.47,.17,.242),accent,cf,Enum.PartType.Ball)
				for _,item in packet:GetChildren() do
					local body=item :: BasePart
					local offset=body.CFrame-cf.Position
					Tray.tween(body,.18,Enum.EasingStyle.Quad,{CFrame=offset+source+Vector3.new((i-1.5)*.6,.48,.22)})
					task.delay(.18,function()
						if body.Parent then Tray.tween(body,.3,Enum.EasingStyle.Quad,{
							CFrame=offset+destination+Vector3.new((i-1.5)*.55,0,0),Transparency=1,
						}) end
					end)
				end
				task.delay(.53,function() packet:Destroy() end)
			end
		end,
	}
end

return Effects