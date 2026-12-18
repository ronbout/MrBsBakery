--!strict
local Tray = require(script.Parent.CookieVisuals)
local Config = require(game:GetService("ReplicatedStorage").source.BakeryConfig)

local Pastry = {}
local flour = Color3.fromRGB(245, 209, 149)
local baked = Color3.fromRGB(203, 127, 59)
local wrapper = Color3.fromRGB(185, 144, 199)
local strawberry = Color3.fromRGB(234, 132, 162)
local berry = Color3.fromRGB(160, 44, 68)
local cream = Color3.fromRGB(255, 228, 174)
local metal = Color3.fromRGB(203, 166, 154)

local function position(tray: Tray.Batch, index: number): CFrame
	return tray.base.CFrame * CFrame.new((index - 2) * 1.08, 0, 0)
end

local function disc(name: string, parent: Instance, cf: CFrame, diameter: number, height: number, color: Color3): Part
	return Tray.part(name, parent, Vector3.new(height, diameter, diameter), color,
		cf * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
end

local function round(name: string, parent: Instance, cf: CFrame, size: Vector3, color: Color3): Part
	return Tray.part(name, parent, size, color, cf, Enum.PartType.Ball)
end

function Pastry.prepare(tray: Tray.Batch, recipe: string)
	for i = 1, 3 do
		local cf = position(tray, i)
		if recipe == "Cupcake" then
			disc("Liner", tray.model, cf * CFrame.new(0, .19, 0), .68, .24, wrapper)
			disc("LinerLip", tray.model, cf * CFrame.new(0, .30, 0), .78, .12, wrapper)
		else
			disc("DonutBlank" .. i, tray.model, cf * CFrame.new(0, .19, 0), .91, .17, flour)
			disc("CutterMark" .. i, tray.model, cf * CFrame.new(0, .28, 0), .31, .014, metal)
		end
	end
end

function Pastry.fill(tray: Tray.Batch, bowl: Vector3, remaining: (number) -> ())
	local source=CFrame.new(bowl+Vector3.new(0,.30,0))
	local cup=round("BatterPortionCup",tray.model,source,Vector3.new(.44,.30,.38),Color3.fromRGB(184,143,158))
	local loaded=round("BatterPortion",tray.model,source*CFrame.new(0,.13,0),Vector3.new(.38,.09,.31),flour)
	local aisleSide=source*CFrame.new(0,.08,.92)
	Tray.tween(loaded,.12,Enum.EasingStyle.Quad,{CFrame=aisleSide*CFrame.new(0,.13,0)})
	Tray.tween(cup,.12,Enum.EasingStyle.Quad,{CFrame=aisleSide}).Completed:Wait()
	for i=1,3 do
		if not cup.Parent then return end
		local mold=position(tray,i)
		local above=mold*CFrame.new(0,.99,.04)*CFrame.Angles(0,0,math.rad(-22))
		local moveTime=if i==1 then .25 else .115
		Tray.tween(loaded,moveTime,Enum.EasingStyle.Quad,{CFrame=above*CFrame.new(0,.13,0)})
		Tray.tween(cup,moveTime,Enum.EasingStyle.Quad,{CFrame=above}).Completed:Wait()
		if not cup.Parent then return end
		local lip=(above*CFrame.new(.16,.012,0)).Position
		local floor=(mold*CFrame.new(.11,.38,.04)).Position
		local stream=round("BatterStream",tray.model,CFrame.lookAt((lip+floor)/2,lip)*CFrame.Angles(math.pi/2,0,0),
			Vector3.new(.12,(lip-floor).Magnitude+.08,.11),flour)
		local batter=round("CupcakeBatter",tray.model,mold*CFrame.new(0,.34,0),Vector3.new(.18,.055,.18),flour)
		remaining((3-i)/3)
		Tray.tween(batter,.18,Enum.EasingStyle.Quad,{Size=Vector3.new(.74,.18,.74)}).Completed:Wait()
		stream:Destroy()
	end
	cup:Destroy()
	loaded:Destroy()
end

function Pastry.cut(tray: Tray.Batch, index: number)
	local blank = tray.model:FindFirstChild("DonutBlank" .. index)
	local mark = tray.model:FindFirstChild("CutterMark" .. index)
	if blank then blank:Destroy() end
	if mark then mark:Destroy() end
	local cf = position(tray,index)
	for partIndex = 1, 14 do
		local angle = partIndex * math.pi / 7
		local offset = CFrame.new(math.cos(angle)*.294, .215, math.sin(angle)*.294)
		round("DonutDough", tray.model, cf * offset, Vector3.new(.35,.205,.35), flour):SetAttribute("Ring", index)
	end
	local center = round("DonutCutout", tray.model, cf*CFrame.new(0,.24,0),Vector3.new(.30,.16,.30),flour)
	Tray.tween(center,.44,Enum.EasingStyle.Quad,{
		CFrame=cf*CFrame.new(0,.73,-.4), Transparency=1,
	}).Completed:Once(function() center:Destroy() end)
end

function Pastry.bake(tray: Tray.Batch, duration: number)
	for _, item in tray.model:GetChildren() do
		if item:IsA("BasePart") and item.Name == "CupcakeBatter" then
			Tray.tween(item, duration, Enum.EasingStyle.Sine, {
				CFrame = item.CFrame * CFrame.new(0,.12,0), Size = Vector3.new(.81,.45,.81), Color=baked,
			})
		elseif item:IsA("BasePart") and item.Name == "DonutDough" then
			Tray.tween(item, duration, Enum.EasingStyle.Sine, {
				CFrame = item.CFrame * CFrame.new(0,.025,0), Size=Vector3.new(.37,.25,.37), Color=baked,
			})
		end
	end
end

local function coatRing(tray: Tray.Batch, index: number, flavor: string, submerged: Vector3, parts: {[BasePart]: CFrame})
	local cf=position(tray,index)
	local glaze=Config.glazes[flavor].color
	local function register(item: BasePart, home: CFrame)
		item:SetAttribute("Ring",index)
		item:SetAttribute("Glaze",flavor)
		parts[item]=home
	end
	for partIndex=1,14 do
		local angle=partIndex*math.pi/7
		local home=cf*CFrame.new(math.cos(angle)*.294,.31,math.sin(angle)*.294)
		local icing=round("FinishGlaze",tray.model,home+submerged,Vector3.new(.36,.14,.36),glaze)
		register(icing,home)
	end
	local toppings=if flavor=="Cocoa" then 8 else 4
	local tint=if flavor=="Vanilla" then metal elseif flavor=="Cocoa" then Color3.fromRGB(64,35,31) else cream
	for j=1,toppings do
		local angle=j*2*math.pi/toppings+index*.21
		local home=cf*CFrame.new(math.cos(angle)*.31,.391,math.sin(angle)*.31)*CFrame.Angles(0,angle,0)
		register(Tray.part("FinishDrizzle",tray.model,Vector3.new(.12,.032,.047),tint,home+submerged,nil),home)
	end
end

function Pastry.dip(tray: Tray.Batch, flavor: string): boolean
	local bowl=Config.glazes[flavor].position
	for index=1,3 do
		if not tray.model.Parent then return false end
		local parts: {[BasePart]: CFrame}={}
		for _,item in tray.model:GetChildren() do
			if item:IsA("BasePart") and item:GetAttribute("Ring")==index then parts[item]=item.CFrame end
		end
		local center=position(tray,index).Position+Vector3.new(0,.24,0)
		local submerged=bowl-center-Vector3.new(0,.13,0)
		local lifted=submerged+Vector3.new(0,.55,0)
		local function moveRing(offset: Vector3, duration: number)
			for item,home in parts do
				Tray.tween(item,duration,Enum.EasingStyle.Sine,{CFrame=home+offset})
			end
		end
		moveRing(lifted,.28)
		task.wait(.29)
		if not tray.model.Parent then return false end
		moveRing(submerged,.14)
		task.wait(.15)
		if not tray.model.Parent then return false end

		-- Replace only this ring's coating while it is in the bowl.
		for item in parts do
			if item:GetAttribute("Glaze") then
				parts[item]=nil
				item:Destroy()
			end
		end
		coatRing(tray,index,flavor,submerged,parts)
		moveRing(lifted,.14)
		task.wait(.15)
		if not tray.model.Parent then return false end
		moveRing(Vector3.zero,.26)
		task.wait(.27)
	end
	return tray.model.Parent~=nil
end

local function roundOnce(name: string, parent: Model, cf: CFrame, size: Vector3, color: Color3): Part
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Part") then return existing end
	return round(name,parent,cf,size,color)
end

function Pastry.clearPipe(tray: Tray.Batch)
	for _,name in {"PipingBag","PipingTip"} do
		local item=tray.model:FindFirstChild(name)
		if item then item:Destroy() end
	end
end

function Pastry.pipe(tray: Tray.Batch, index: number, progress: number)
	local cf=position(tray,index)
	for tier=1,3 do
		local fraction=math.clamp(progress*3-(tier-1),0,1)
		if fraction>0 then
			local width=.78-(tier-1)*.178
			local base=Vector3.new(.07,.06,.07)
			local final=Vector3.new(width,.24,width)
			local at=cf*CFrame.new(0,.64+(tier-1)*.135,0)
			local icing=roundOnce(("Frost%d_%d"):format(index,tier),tray.model,at,base,strawberry:Lerp(cream,(tier-1)*.095))
			Tray.tween(icing,.08,Enum.EasingStyle.Quad,{Size=base:Lerp(final,fraction)})
		end
	end
	if progress>=1 then
		local fruit=roundOnce("Berry"..index,tray.model,cf*CFrame.new(0,1.04,0),Vector3.new(.20,.27,.20),berry)
		roundOnce("Leaf"..index,tray.model,fruit.CFrame*CFrame.new(0,.14,.025),Vector3.new(.14,.04,.11),Color3.fromRGB(95,138,85))
		Pastry.clearPipe(tray)
		return
	end
	local angle=progress*math.pi*5
	local center=cf*CFrame.new(math.cos(angle)*(.20-.13*progress),.77+progress*.32,math.sin(angle)*(.20-.13*progress))
	local bagCF=center*CFrame.new(.12,.41,0)*CFrame.Angles(0,0,-.28)
	local bag=roundOnce("PipingBag",tray.model,bagCF,Vector3.new(.37,.66,.39),Color3.fromRGB(251,204,219))
	local tip=roundOnce("PipingTip",tray.model,center,Vector3.new(.11,.19,.11),metal)
	Tray.tween(bag,.075,Enum.EasingStyle.Linear,{CFrame=bagCF})
	Tray.tween(tip,.075,Enum.EasingStyle.Linear,{CFrame=center})
end

return Pastry