-- Zapálení ohně: hráč, který dílek položil, vezme pochodeň do ruky, natáhne se k ohni, dřevo začne doutnat, vzplane a pak praská, dokud oheň stojí.
-- Trvá to 3 vteřiny a hráč při tom nic jiného nedělá (takeHands). Ostatní vidí stejný pohyb na jeho postavě (modul Postavicka).
-- Reaguje na dílek "Kus" s atributem Druh == "pochoden" v Site.Building (vyrábí KopaniServer), nic na serveru nemění.
-- Po dobu zapalování má hráč atribut Zapaluje, KonecClient na něj čeká s letem dronu.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

-- Vteřiny: pochodeň je v ruce, u ohně, začne doutnat, vzplane, pochodeň jde dolů, hráč má zase volné ruce, hotovo.
local TAKE, REACH, TOUCH, FLARE, BACK, FREE, DONE = 0.45, 1.25, 1.4, 2.3, 2.5, 3, 3.8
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

-- Kdo dílek položil, ten zapaluje (atribut Kdo dává KopaniServer). Bez něj oheň jen vzplane.
local function lighter(part: BasePart): Player?
	local id = part:GetAttribute("Kdo")
	return if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

-- Vlastní hráč při zapalování nic jiného nedělá: nechodí, neskáče, nepokládá. Platí pro klávesnici, dotyk i ovladač.
-- Atribut DrziPochoden čte KopaniClient (akce, nástroje a ruce v pohledu).
local freeHands: (() -> ())? = nil
local function takeHands(): () -> ()
	if freeHands then
		freeHands()
	end
	local stopped: { InputContext } = {}
	local inputs = ReplicatedStorage:FindFirstChild("Inputs")
	local playerScripts = player:FindFirstChild("PlayerScripts")
	for _, context in {
		inputs and inputs:FindFirstChild("PlayContext"),
		StarterPlayer:FindFirstChild("CharacterContext", true) or (playerScripts and playerScripts:FindFirstChild("CharacterContext", true)),
	} :: { any } do
		if context and context:IsA("InputContext") and context.Enabled then
			context.Enabled = false
			table.insert(stopped, context)
		end
	end
	player:SetAttribute("DrziPochoden", true)
	local released = false
	local function release()
		if released then
			return
		end
		released, freeHands = true, nil
		for _, context in stopped do
			context.Enabled = true
		end
		player:SetAttribute("DrziPochoden", nil)
	end
	freeHands = release
	task.delay(FREE + 1.5, release) -- pojistka: ať se stane cokoliv, ovládání se vrátí
	return release
end
player.CharacterAdded:Connect(function()
	if freeHands then
		freeHands()
	end
end)

-- Paže z první osoby, stejná jako v KopaniClient (arm). Střed je uprostřed předloktí, prsty míří dopředu (-Z).
local SLEEVE = Color3.fromRGB(70, 98, 148)
type Arm = { model: Model, parts: { [BasePart]: CFrame } }
local function makeArm(): Arm
	local colors = player.Character and player.Character:FindFirstChildOfClass("BodyColors")
	local skin = if colors then colors.RightArmColor3 else Color3.fromRGB(240, 190, 140)
	local model = Instance.new("Model")
	model.Name = "RukaSPochodni"
	local parts: { [BasePart]: CFrame } = {}
	local function add(size: Vector3, at: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size, part.Color, part.Material = size, color, Enum.Material.SmoothPlastic
		part.Parent = model
		parts[part] = at
	end
	local thick = 0.55
	add(Vector3.new(thick, thick, 1.45), CFrame.new(0, 0, -0.375), skin)
	add(Vector3.new(thick * 1.14, thick * 1.14, 3.4), CFrame.new(0, 0, 2), SLEEVE)
	add(Vector3.new(thick * 1.22, thick * 1.22, 0.16), CFrame.new(0, 0, 0.34), SLEEVE:Lerp(Color3.new(1, 1, 1), 0.25))
	add(Vector3.new(thick * 0.34, thick * 0.38, thick * 0.75), CFrame.new(-thick * 0.62, thick * 0.1, -0.68), skin) -- palec
	model.Parent = folder
	return { model = model, parts = parts }
end

local GRIP = 0.62 * SCALE -- rukojeť na ose Z modelu
local TIP = GRIP + SCALE -- od dlaně ke konci plamene
-- Pochodeň a paže v pohledu z první osoby: vyjede zdola, podrží ji před sebou, natáhne se k ohni a zase ji stáhne dolů.
local function ownPose(arm: Arm, camera: CFrame, target: Vector3, taken: number, way: number, poke: number): CFrame
	local shoulder = camera * Vector3.new(1, -0.8, -1.2)
	local ahead = if (target - shoulder).Magnitude > 0.1 then (target - shoulder).Unit else camera.LookVector
	local reached = shoulder + ahead * (math.clamp((target - shoulder).Magnitude - TIP, -0.3, 2.3) + math.abs(poke) * 0.05)
	local held = camera * Vector3.new(0.95, -0.8, -2.1)
	local low = camera * Vector3.new(0.9, -3.4, -1.7)
	local at = low:Lerp(held, taken):Lerp(reached, way)
	local function along(direction: Vector3): CFrame
		return CFrame.lookAlong(at, direction, camera.RightVector:Cross(direction))
	end
	local up = along(camera.LookVector * 0.35 - camera.RightVector * 0.12 + camera.UpVector)
	local grip = up:Lerp(along(ahead), way) * CFrame.Angles(math.rad(poke), math.rad(poke), 0)
	local elbow = camera * Vector3.new(1.75, -2.3, 0.6)
	local frame = CFrame.lookAt(at - (at - elbow).Unit * 0.85, at)
	for part, offset in arm.parts do
		part.CFrame = frame * offset
	end
	return grip * CFrame.new(0, 0, -GRIP)
end

-- O kolik se pohled nakloní k ohni (nebo o kousek couvne, když je oheň těsně před očima), aby kamera neprošla zdí.
local function leanFor(eye: Vector3, target: Vector3, character: Model): Vector3
	if GuiService.ReducedMotionEnabled then
		return Vector3.zero
	end
	local way = target - eye
	local want = math.clamp(way.Magnitude - TIP - 2.2, -1, 1.4)
	if math.abs(want) < 0.05 then
		return Vector3.zero
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character, folder }
	local ahead = way.Unit * math.sign(want)
	local wall = workspace:Raycast(eye, ahead * (math.abs(want) + 0.8), params)
	return ahead * (if wall then math.clamp(wall.Distance - 0.8, 0, math.abs(want)) else math.abs(want))
end

-- Kam ruka nedosáhne, tam z pochodně přeletí žhavá jiskra.
local function ember(from: Vector3, target: Vector3, t: number, part: BasePart?): BasePart
	local dot = part
	if not dot then
		local new = Instance.new("Part")
		new.Name, new.Shape, new.Size = "Jiskra", Enum.PartType.Ball, Vector3.one * 0.22
		new.Material, new.Color = Enum.Material.Neon, Color3.fromRGB(255, 170, 60)
		new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = true, false, false, false, false
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness = Color3.fromRGB(255, 160, 70), 8, 1.4
		lamp.Parent = new
		local tail = sparksOn(new, 0.7)
		tail.Speed, tail.Rate, tail.Enabled = NumberRange.new(0.2, 1), 60, true
		new.Parent = folder
		dot = new
	end
	local high = math.min(2, (target - from).Magnitude * 0.15)
	;(dot :: BasePart).Position = from:Lerp(target, t) + Vector3.new(0, 4 * high * t * (1 - t), 0)
	return dot :: BasePart
end

local burning = 0
local busy: { [Player]: boolean } = {} -- kdo zrovna zapaluje, další jeho oheň počká
local function light(part: BasePart)
	burning += 1
	player:SetAttribute("Zapaluje", true)
	local flame = part:WaitForChild("ohen", 3) :: BasePart?
	part:WaitForChild("Svetlo", 1)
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

	local who = lighter(part)
	local waited = os.clock()
	while who and busy[who] and os.clock() - waited < DONE * 2 do
		task.wait()
	end
	local body = who and who.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	local mine = who == player
	local from = if root then root.Position else Vector3.zero
	-- Zapaluje jen ten, kdo u ohně opravdu je. Když umře, odejde nebo ho kolo přenese jinam, ruka i ovládání se hned vrátí.
	local function here(): boolean
		return who ~= nil and body ~= nil and root ~= nil and humanoid ~= nil and who.Parent == Players and who.Character == body and root:IsDescendantOf(workspace)
			and humanoid.Health > 0 and (root.Position - from).Magnitude < 20 and not who:GetAttribute("VLobby") and not who:GetAttribute("NaZakladne")
			and workspace.Site:GetAttribute("Phase") ~= "Choose"
	end

	local target = foot.Position + Vector3.new(0, math.min(0.4, size.Y * 0.3), 0)
	local clock, stage = 0, 0
	local touch, jump = TOUCH, false
	local torch: Model?, tip: BasePart?, arm: Arm?, dot: BasePart? = nil, nil, nil, nil
	local relax: (() -> ())?, release: (() -> ())? = nil, nil
	local look: CFrame? = nil
	local lean = Vector3.zero
	local function taken(): number
		return smooth(clock / TAKE) * (1 - smooth((clock - BACK) / (FREE - BACK)))
	end
	local function way(): number
		return smooth((clock - TAKE) / (REACH - TAKE)) * (1 - smooth((clock - FLARE - 0.1) / 0.4))
	end
	local function poking(): number
		return if clock > REACH and clock < FLARE then math.sin((clock - REACH) * 9) * math.min(1, (clock - REACH) * 4) else 0
	end
	-- Pustí pochodeň a vrátí pohled i ovládání. Volá se vždycky, i po chybě.
	local function finish()
		if mine and torch then
			RunService:UnbindFromRenderStep("ZapalovaniPohled")
		end
		if torch then
			torch:Destroy()
			torch, tip = nil, nil
			if who then
				busy[who] = nil
			end
		end
		if arm then
			arm.model:Destroy()
			arm = nil
		end
		if relax then
			relax()
			relax = nil
		end
		if release then
			release()
			release = nil
		end
	end

	local ok, problem = pcall(function()
		if here() and who and body then
			busy[who] = true
			local model, top = makeTorch()
			torch, tip = model, top
			model.Parent = folder
			relax = Postavicka.start(body, target, mine, function()
				return taken(), way(), poking() * 4
			end)
			if mine then
				release = takeHands()
				-- konec rukojeti by v pohledu trčel ze hřbetu ruky, zkrátí se těsně za dlaň
				local stick = model:FindFirstChild("tyc")
				if stick and stick:IsA("BasePart") then
					local cut = 1.1 * SCALE - GRIP - 0.15
					stick.Size -= Vector3.new(cut, 0, 0)
					stick.CFrame += Vector3.new(0, 0, -cut / 2)
				end
				local made = makeArm()
				arm = made
				look = workspace.CurrentCamera.CFrame.Rotation
				lean = leanFor(workspace.CurrentCamera.CFrame.Position, target, body)
				-- Až po KopaniClient (Camera + 1), který pohybuje pohledem při chůzi.
				RunService:BindToRenderStep("ZapalovaniPohled", Enum.RenderPriority.Camera.Value + 2, function(delta)
					local camera = workspace.CurrentCamera
					if humanoid then
						humanoid:Move(Vector3.zero)
						humanoid.Jump = false
					end
					if camera.CameraType == Enum.CameraType.Custom and look then
						-- pohled se sám stočí na oheň, tím se k němu otočí i postava
						local away = target - camera.CFrame.Position
						if away.Magnitude > 0.5 and math.abs(away.Unit.Y) < 0.97 then
							look = look:Lerp(CFrame.lookAlong(Vector3.zero, away).Rotation, 1 - math.exp(-delta * 6))
						end
						camera.CFrame = CFrame.new(camera.CFrame.Position + lean * way()) * look
					end
					if model.Parent then
						model:PivotTo(ownPose(made, camera.CFrame, target, taken(), way(), poking()))
					end
				end)
			else
				local held = Postavicka.torch(body, target, 0, GRIP)
				model:PivotTo(held or CFrame.new(from))
			end
		else
			clock = touch -- nikdo tu není: rovnou začne doutnat
		end
		crackle(spot, size.Y * 0.8, FLARE)

		while clock < DONE and part.Parent do
			clock += RunService.RenderStepped:Wait()
			if torch and not here() then
				finish()
				clock = math.max(clock, touch)
			end
			if torch and body and not mine then
				-- pochodeň drží v ruce postavička toho, kdo zapaluje
				local held = Postavicka.torch(body, target, way(), GRIP)
				if held then
					torch:PivotTo(held * CFrame.new(0, 0, -math.abs(poking()) * 0.05))
				end
			end
			if torch and clock > FREE then
				finish()
			end
			if not jump and tip and clock > REACH then
				-- pochodeň už je natažená: buď se dřeva dotkne, nebo na něj z ní přeletí jiskra
				jump = true
				if (tip.Position - target).Magnitude > 1.1 then
					touch = REACH + 0.5
				end
			end
			if touch > TOUCH and tip and clock < touch then
				dot = ember(tip.Position, target, math.clamp((clock - REACH) / 0.5, 0, 1), dot)
			elseif dot then
				dot:Destroy()
				dot = nil
			end
			if stage == 0 and clock > touch then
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
			if clock > touch then
				local start2 = smooth((clock - touch) / (FLARE - touch))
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
	finish()
	if dot then
		dot:Destroy()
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
