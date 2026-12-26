-- Zapálení ohně: pochodeň přijede k ohni, dřevo začne doutnat, vzplane a pak praská, dokud oheň stojí.
-- Reaguje na dílek "Kus" s atributem Druh == "pochoden" v Site.Building (vyrábí KopaniServer), nic na serveru nemění.
-- Po dobu zapalování má hráč atribut Zapaluje, KonecClient na něj čeká s letem dronu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LIFT, REACH, TOUCH, FLARE, DONE = 0.4, 1.1, 1.3, 2.5, 4 -- vteřiny: pochodeň v ruce, u ohně, začne doutnat, vzplane, hotovo
local SCALE = 1.45 -- o kolik je pochodeň větší než ta nesená, ať je vidět
local MAX_CRACKLES = 5 -- víc praskajících ohňů najednou by byl jen šum
local CRACKLE = { "rbxassetid://9112780193", "rbxassetid://9112780462" } -- Fireplace Constant Burning Flame, Pro Sound Effects
local WHOOSH = "rbxassetid://9114658419" -- Gravel Slide zpomalený a ztlumený na hluboké zafunění
local FLAME = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 150)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 150, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 40, 10)),
})

local player = Players.LocalPlayer
local building = workspace:WaitForChild("Site"):WaitForChild("Building")
local Kousky = ReplicatedStorage:WaitForChild("Kousky")

local Postavicka = require(script:WaitForChild("Postavicka")) :: any

local folder = Instance.new("Folder")
folder.Name = "ZapalovaniOhne"
folder.Parent = workspace

local function soundsOn(): boolean
	return player:GetAttribute("Nast_zvuky") ~= 2
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Zvuk na místě ohně. Zmizí i s dílkem.
local function sound(spot: Attachment, id: string, cutoff: number?): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset, audio.Volume = id, 0
	audio.Parent = spot
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [8] = 1, [25] = 0.4, [60] = 0 })
	emitter.Parent = spot
	local last: Instance = audio
	if cutoff then
		local filter = Instance.new("AudioFilter")
		filter.FilterType, filter.Frequency = Enum.AudioFilterType.Lowpass12dB, cutoff
		filter.Parent = spot
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = last, filter
		wire.Parent = spot
		last = filter
	end
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = last, emitter
	wire.Parent = spot
	return audio
end

local function particles(parent: Instance, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	for name, value in props do
		(emitter :: any)[name] = value
	end
	emitter.Parent = parent
	return emitter
end
local function sparksOn(parent: Instance, size: number): ParticleEmitter
	return particles(parent, {
		Name = "Jiskry", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = FLAME, LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16 * size), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1.5), Speed = NumberRange.new(3 * size, 8 * size), SpreadAngle = Vector2.new(38, 38),
		Acceleration = Vector3.new(0, 1.5, 0), Drag = 1.6, Rate = 4,
	})
end

local crackles = 0
local function crackle(spot: Attachment, size: number, fade: number)
	if crackles >= MAX_CRACKLES then
		return
	end
	crackles += 1
	local loud = 2.6 * math.clamp(size / 1.5, 0.45, 1.2)
	local audio = sound(spot, CRACKLE[math.random(#CRACKLE)])
	audio.Looping = true
	audio.PlaybackSpeed = 0.95 + math.random() * 0.1
	audio.TimePosition = math.random() * 20
	audio:Play()
	TweenService:Create(audio, TweenInfo.new(fade), { Volume = if soundsOn() then loud else 0 }):Play()
	local link = player:GetAttributeChangedSignal("Nast_zvuky"):Connect(function()
		audio.Volume = if soundsOn() then loud else 0
	end)
	audio.Destroying:Once(function()
		crackles -= 1
		link:Disconnect()
	end)
end

-- Pochodeň z modelu, který hráč nosí v ruce. Konec s plamenem je na straně -Z.
local function makeTorch(): (Model, BasePart)
	local model = Instance.new("Model")
	local root: BasePart
	for _, template in Kousky:WaitForChild("pochoden"):GetChildren() do
		if template:IsA("BasePart") then
			local part = template:Clone()
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Transparency = 0
			if part.Name == "plamen" then
				part.Color = Color3.fromRGB(255, 140, 40)
			end
			part.Parent = model
			if part.Name == "tyc" then
				root = part
			end
		end
	end
	local tip = Instance.new("Part")
	tip.Name, tip.Size, tip.Transparency = "Spicka", Vector3.one * 0.2, 1
	tip.Anchored, tip.CanCollide, tip.CanQuery, tip.CanTouch = true, false, false, false
	tip.CFrame = CFrame.new(0, 0, -0.98)
	tip.Parent = model
	model.WorldPivot = CFrame.new()
	model:ScaleTo(SCALE)
	-- Plamínek drží na špičce (LockedToPart), při pohybu se netrhá.
	local upright = Instance.new("Attachment")
	upright.Name = "Plamen"
	upright.Parent = tip
	local fire = particles(upright, {
		Texture = "rbxasset://textures/particles/fire_main.dds", Color = FLAME, LightEmission = 0.45, LightInfluence = 0, Brightness = 1.5, LockedToPart = true,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0.15) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(1.2, 2), SpreadAngle = Vector2.new(10, 10),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Rate = 45,
	})
	fire.Enabled = true
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 160, 70), 12, 1.6
	light.Parent = tip
	return model, tip
end

-- Kdo v poslední chvíli nesl pochodeň, ten zapaluje.
local carriedAt: { [Player]: number } = {}
local function watchCarry(other: Player)
	local had = other:GetAttribute("Carry") == "pochoden"
	other:GetAttributeChangedSignal("Carry"):Connect(function()
		if had then
			carriedAt[other] = os.clock()
		end
		had = other:GetAttribute("Carry") == "pochoden"
	end)
end
Players.PlayerAdded:Connect(watchCarry)
Players.PlayerRemoving:Connect(function(other)
	carriedAt[other] = nil
end)
for _, other in Players:GetPlayers() do
	watchCarry(other)
end

-- Nejbližší hráč u ohně, přednost má ten s pochodní.
local function nearest(at: Vector3): Player?
	local best, distance = nil, 24
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = if root then (root.Position - at).Magnitude else math.huge
		if d < 24 and (other:GetAttribute("Carry") == "pochoden" or os.clock() - (carriedAt[other] or -9) < 1.5) then
			d -= 100
		end
		if d < distance then
			best, distance = other, d
		end
	end
	return best
end
local function hand(who: Player?, foot: Vector3): CFrame
	if who == player then
		local camera = workspace.CurrentCamera.CFrame
		local from = (camera * CFrame.new(1.15, -0.75, -2.9)).Position
		return CFrame.lookAt(from, from + camera.LookVector * 0.5 - camera.RightVector * 0.15 + Vector3.new(0, 0.85, 0))
	end
	local character = who and who.Character
	local arm = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local from = if arm then arm.Position else foot + Vector3.new(3, 3, 3)
	return CFrame.lookAt(from, foot + Vector3.new(0, 3, 0))
end

-- Ruka z první osoby, která pochodeň drží: kopie pravé ruky z KopaniClient natažená od ramene k pochodni.
type Arm = { palm: BasePart, sleeve: BasePart, model: Model }
local function rightHand(): Model?
	local camera = workspace.CurrentCamera
	for _, model in camera:GetChildren() do
		local first = model.Name == "PohledRuka" and model:FindFirstChildWhichIsA("BasePart")
		if first and camera.CFrame:PointToObjectSpace(first.Position).X > 0 then
			return model :: Model
		end
	end
	return nil
end
local function showHand(shown: boolean)
	local model = rightHand()
	for _, part in if model then model:GetDescendants() else {} do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if shown then 0 else 1
		end
	end
end
local function makeArm(): Arm?
	local real = rightHand()
	local parts = if real then real:GetChildren() else {}
	local skin, cloth = parts[1], parts[2]
	if not skin or not cloth or not skin:IsA("BasePart") or not cloth:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "RukaSPochodni"
	local palm, sleeve = skin:Clone(), cloth:Clone()
	palm.Size, sleeve.Size = Vector3.new(0.6, 0.6, 1.3), Vector3.new(0.7, 0.7, 1.5)
	for _, part in { palm, sleeve } do
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.LocalTransparencyModifier = 0
		part.Parent = model
	end
	model.Parent = folder
	return { palm = palm, sleeve = sleeve, model = model }
end
local function poseArm(arm: Arm, torch: CFrame)
	local grip = (torch * CFrame.new(0, 0, 0.62 * SCALE)).Position
	local shoulder = (workspace.CurrentCamera.CFrame * CFrame.new(2.5, -2.1, 0.3)).Position
	local length = (grip - shoulder).Magnitude
	local line = CFrame.lookAt(shoulder, grip)
	arm.palm.CFrame = line * CFrame.new(0, 0, -(length + 0.2 - 0.65))
	local cuff = math.max(0.3, length - 1)
	arm.sleeve.Size = Vector3.new(0.7, 0.7, cuff)
	arm.sleeve.CFrame = line * CFrame.new(0, 0, -cuff / 2)
end

local burning = 0
local function light(part: BasePart)
	local flame = part:WaitForChild("ohen", 3) :: BasePart?
	local source = part:WaitForChild("Svetlo", 1)
	local lamp = part:FindFirstChildWhichIsA("PointLight", true)
	local fire = part:FindFirstChildWhichIsA("Fire", true)
	local size = if flame then flame.Size else part.Size
	local foot = (if flame then flame.CFrame else part.CFrame) * CFrame.new(0, -size.Y / 2, 0)
	local bright = if lamp then lamp.Brightness else 0
	local fireOn = fire ~= nil and fire.Enabled
	local clear = if flame then flame.Transparency else 0

	local spot = Instance.new("Attachment")
	spot.Name = "Praskani"
	spot.Parent = part
	spot.WorldCFrame = CFrame.new(foot.Position + Vector3.new(0, 0.15, 0))
	local sparks = sparksOn(spot, math.clamp(size.Y / 1.5, 0.5, 1.3))
	local smoke = particles(spot, {
		Name = "Kour", Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(150, 146, 142)),
		Size = NumberSequence.new(0.5 * size.Y, 2 * size.Y), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(1.5, 2.5), SpreadAngle = Vector2.new(14, 14), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Rate = 14,
	})
	if flame then
		flame.Transparency = 1
	end
	if lamp then
		lamp.Brightness = 0
	end
	if fire then
		fire.Enabled = false
	end

	local who = nearest(foot.Position)
	local torch, tip = makeTorch()
	local start = hand(who, foot.Position)
	local root = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local side = ((if root then root.Position else start.Position) - foot.Position) * Vector3.new(1, 0, 1)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	-- Špička míří šikmo dolů do dřeva zprava od hráče, aby pochodeň nezakrývala ruka.
	local right = (-side):Cross(Vector3.yAxis)
	local target = foot.Position + (side * 0.15 + right * 0.2) * size.X + Vector3.new(0, 0.4, 0)
	local slope = CFrame.lookAt(target + side * 0.9 + right * 2 + Vector3.new(0, 1.35, 0), target).Rotation
	local aim = slope + target - slope.LookVector * SCALE
	torch:PivotTo(start)
	torch.Parent = folder
	local mine = who == player
	local arm = if mine then makeArm() else nil

	burning += 1
	player:SetAttribute("Zapaluje", true)
	local clock, stage = 0, 0
	local function poking(): number
		return if clock > REACH and clock < FLARE then math.sin((clock - REACH) * 9) else 0
	end
	local body = who and who.Character
	local relax = if body then Postavicka.start(body, foot.Position, function()
		return smooth((clock - LIFT * 0.5) / (REACH - LIFT * 0.5)) * (1 - smooth((clock - FLARE) / 0.7))
	end, function()
		return poking() * 4
	end) else nil
	crackle(spot, size.Y * 0.8, FLARE)
	local ok, problem = pcall(function()
		while clock < DONE and part.Parent do
			clock += RunService.RenderStepped:Wait()
			if torch.Parent then
				local held = if body and not mine then Postavicka.torch(body, target, smooth((clock - LIFT) / (REACH - LIFT)) * (1 - smooth((clock - FLARE) / 0.5)), 0.62 * SCALE) else nil
				if held then
					-- kamarád: pochodeň drží v ruce jeho postavička
					torch:PivotTo(held)
					if clock > FLARE + 0.7 then
						torch:Destroy()
					end
				elseif clock < FLARE then
					-- vyjede zdola do ruky, pak k ohni a tam trochu šťouchá do dřeva
					local rise = (1 - smooth(clock / LIFT)) * 1.6
					local poke = if clock > REACH then math.sin((clock - REACH) * 9) * 0.06 else 0
					local way = smooth((clock - LIFT) / (REACH - LIFT))
					torch:PivotTo((hand(who, foot.Position) - Vector3.new(0, if mine then rise else 0, 0)):Lerp(aim, way) * CFrame.new(poke, 0, -math.abs(poke)))
				else
					-- plamen vyšlehne, pochodeň ucukne zpátky do ruky a zmizí
					local back = (clock - FLARE) / 0.5
					local down = if mine then Vector3.new(0, 2.4 * smooth(back), 0) else Vector3.zero
					torch:PivotTo(aim:Lerp(hand(who, foot.Position), smooth(back)) - down)
					if back >= 1 then
						torch:Destroy()
					end
				end
				if arm then
					showHand(false)
					poseArm(arm, torch:GetPivot())
					if not torch.Parent then
						arm.model:Destroy()
						showHand(true)
					end
				end
			end
			if stage == 0 and clock > TOUCH then
				stage = 1
				smoke.Enabled, sparks.Enabled = true, true
				sparks:Emit(5)
			elseif stage == 1 and clock > FLARE - 0.18 then
				stage = 2
				local whoosh = sound(spot, WHOOSH, 900)
				whoosh.PlaybackSpeed, whoosh.TimePosition = 0.55, 0.15
				whoosh:Play()
				if soundsOn() then
					TweenService:Create(whoosh, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0.75 }):Play()
				end
				task.delay(0.35, function()
					TweenService:Create(whoosh, TweenInfo.new(1.1), { Volume = 0 }):Play()
					task.wait(1.2)
					whoosh:Stop()
				end)
			elseif stage == 2 and clock > FLARE then
				stage = 3
				smoke.Enabled = false
				sparks:Emit(38)
				if fire then
					fire.Enabled = fireOn
				end
			end

			local grown, glow = 0, 0
			if clock > TOUCH then
				local start2 = smooth((clock - TOUCH) / (FLARE - TOUCH))
				grown, glow = 0.04 + 0.2 * start2, (0.1 + 0.25 * start2) * (0.8 + 0.2 * math.noise(clock * 14, 0.5))
			end
			if clock > FLARE then
				-- vyšlehne nad svou velikost a usadí se
				local t = clock - FLARE
				local wave = 1 + math.exp(-t * 3.2) * math.sin(t * 9) * 0.75
				grown = math.max(grown, smooth(t / 0.18) * wave)
				glow = math.max(glow, smooth(t / 0.12) * (1 + 1.6 * math.exp(-t * 3)))
			end
			if flame and grown > 0 then
				flame.Transparency = clear
				flame.Size = size * Vector3.new(math.min(grown, 1.15), grown, math.min(grown, 1.15))
				flame.CFrame = foot * CFrame.new(0, size.Y * grown / 2, 0)
			end
			if lamp then
				lamp.Brightness = bright * glow
			end
		end
	end)
	torch:Destroy()
	if relax then
		relax()
	end
	if arm then
		arm.model:Destroy()
		showHand(true)
	end
	if not ok then
		warn("OhenClient:", problem)
	end
	if part.Parent then
		if flame then
			flame.Transparency, flame.Size, flame.CFrame = clear, size, foot * CFrame.new(0, size.Y / 2, 0)
		end
		if lamp then
			lamp.Brightness = bright
		end
		if fire then
			fire.Enabled = fireOn
		end
		smoke.Enabled, sparks.Enabled, sparks.Rate = false, true, 3
	end
	burning -= 1
	if burning == 0 then
		player:SetAttribute("Zapaluje", nil)
	end
end

building.ChildAdded:Connect(function(part)
	if part.Name == "Kus" and part:IsA("BasePart") and part:GetAttribute("Druh") == "pochoden" then
		light(part)
	end
end)
-- Ohně, které hořely, než hráč přišel, jen praskají.
for _, part in building:GetChildren() do
	if part.Name == "Kus" and part:IsA("BasePart") and part:GetAttribute("Druh") == "pochoden" then
		local spot = Instance.new("Attachment")
		spot.Name = "Praskani"
		spot.Parent = part
		crackle(spot, part.Size.Y, 1)
	end
end
