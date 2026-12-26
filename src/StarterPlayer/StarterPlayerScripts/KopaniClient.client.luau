-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Tabule v lobby, kopání, nošení materiálu, míření a nástroj, který se bere sám podle toho, co hráč dělá.
-- Texty na obrazovce (úkol, šipka, co držím) kreslí HudClient. Všechno je bílé, bez pozadí.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DIG_REACH = 12
local PLACE_REACH = 15
local ACTION_INTERVAL = 0.28
local PLACE_INTERVAL = 0.09 -- nejkratší pauza mezi dvěma dílky
local CLICK_MEMORY = 0.4 -- rychlý klik během pokládání se neztratí, položí se hned potom
local PLACE_SLOWER = { hlina = 0.13, drny = 0.24, koliky = 0.42, latka = 0.25, slama = 0.16 }
local PLACE_VERB = { hlina = "Smear the clay from the bottom up", drny = "Lay the turf", koliky = "Hammer in the stake", pochoden = "Light the fire" }

local player = Players.LocalPlayer
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Kousky = require(ReplicatedStorage:WaitForChild("Kousky"))
local site = workspace:WaitForChild("Site")
local cells = site:WaitForChild("Cells")
local ghosts = site:WaitForChild("Ghosts")
local depot = site:WaitForChild("Depot")
local digEvent = ReplicatedStorage:WaitForChild("DigEvent")
local placeEvent = ReplicatedStorage:WaitForChild("PlaceEvent")
local cartEvent = ReplicatedStorage:WaitForChild("CartEvent")
local workEvent = ReplicatedStorage:WaitForChild("WorkEvent")
local waterEvent = ReplicatedStorage:WaitForChild("WaterEvent")
local toolEvent = ReplicatedStorage:WaitForChild("ToolEvent")
local benchFolder = workspace:WaitForChild("PracovniStoly")
local action = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayContext"):WaitForChild("Dig")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

-- UI ------------------------------------------------------------------------
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local GREEN, ORANGE = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 184, 64)
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "KopaniHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function round(instance: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = instance
end

local function outline(instance: Instance, thickness: number, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.ApplyStrokeMode = if instance:IsA("TextLabel") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
end

-- Jemný stín, aby byl bílý text čitelný i na světlém pozadí.
local function soft(instance: Instance)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.6
	stroke.Parent = instance
end

local function label(parent: Instance, position: UDim2, size: UDim2, maxText: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Position = position
	text.Size = size
	text.BackgroundTransparency = 1
	text.FontFace = FONT
	text.TextColor3 = color
	text.TextScaled = true
	text.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxText
	limit.Parent = text
	return text
end

local crosshair = Instance.new("Frame")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.fromScale(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(5, 5)
crosshair.BackgroundColor3 = WHITE
crosshair.Parent = gui
round(crosshair, UDim.new(1, 0))
soft(crosshair)

local touchButton = Instance.new("TextButton")
touchButton.AnchorPoint = Vector2.new(1, 1)
touchButton.Position = UDim2.new(1, -130, 1, -40)
touchButton.Size = UDim2.fromOffset(92, 92)
touchButton.BackgroundColor3 = WHITE
touchButton.BackgroundTransparency = 0.85
touchButton.FontFace = FONT
touchButton.TextSize = 18
touchButton.TextColor3 = WHITE
touchButton.Parent = gui
round(touchButton, UDim.new(1, 0))
outline(touchButton, 2, WHITE)
action:WaitForChild("TouchBinding").UIButton = touchButton

-- Strom vylepšení ----------------------------------------------------------------
-- Obchod kreslí StromClient. Tenhle prázdný rám je jen přepínač: MenuClient ho hledá podle velikosti
-- a rozsvěcí, když je otevřené menu nebo strom. Dokud je „vidět“, nekope se ani nehlasuje.
local shop = Instance.new("Frame")
shop.Name = "Zaneprazdnen"
shop.Size = UDim2.fromOffset(560, 430)
shop.BackgroundTransparency = 1
shop.Visible = false
shop.Parent = gui
local nextAction = 0

-- „+12“ vedle zaměřovače, když hráč něco vydělá
task.spawn(function()
	local value = player:WaitForChild("leaderstats"):WaitForChild("Money")
	local last = value.Value
	local waiting = false
	value.Changed:Connect(function(now)
		if now < last then
			last = now -- nákup
			return
		elseif waiting then
			return
		end
		waiting = true
		task.wait(0.35) -- drobné výdělky těsně po sobě se sečtou do jednoho čísla
		waiting = false
		local gain = value.Value - last
		last = value.Value
		if gain <= 0 then
			return
		end
		local text = label(gui, UDim2.new(0.5, 24, 0.5, -40), UDim2.fromOffset(110, 26), 22, WHITE)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Text = `+{gain}`
		soft(text)
		local tween = TweenService:Create(text, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 24, 0.5, -110), TextTransparency = 1 })
		tween:Play()
		task.delay(0.7, text.Destroy, text)
	end)
end)

local function materialName(id: string?): string
	local def = id and Stavby.MATERIALS[id]
	return if def then def.name else ""
end

local lookedAt: string? = nil -- materiál obrysu, na který hráč míří
local atBench = false -- hráč míří na pracovní stůl

local function refresh()
	local phase = site:GetAttribute("Phase")
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	touchButton.Visible = touch and not player:GetAttribute("VLobby") and (phase == "Dig" or phase == "Build" or phase == "Water")
	-- Na tabletu je skok od Robloxu větší, tlačítko je vedle něj.
	touchButton.Position = if math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) > 500 then UDim2.new(1, -190, 1, -90) else UDim2.new(1, -130, 1, -40)
	touchButton.Text = if phase == "Dig" then "DIG" elseif phase == "Water" then "POUR" elseif atBench then "WORK" else "PLACE"

	local pushing = player:GetAttribute("Pushing")
	for _, pile in depot:GetChildren() do
		local pallet = pile:FindFirstChild("Paleta")
		local prompt = pallet and pallet:FindFirstChild("Prompt")
		if prompt then
			prompt.MaxActivationDistance = if pushing then 14 else 9 -- přes kolečko se blíž nedá dojít
			prompt.ActionText = if pushing then "Load" else "Take"
		end
	end
	for _, ladder in site:FindFirstChild("Zebriky") and site.Zebriky:GetChildren() or {} do
		local prompt = ladder:FindFirstChild("Zvednout", true)
		if prompt then
			prompt.Enabled = not pushing and not player:GetAttribute("Carry")
		end
	end
	-- Nabídka u stolu podle toho, co hráč zrovna má.
	local carried: string? = player:GetAttribute("Carry")
	local carriesRaw = carried ~= nil and Stavby.MATERIALS[carried].makes ~= nil
	for _, bench in benchFolder:GetChildren() do
		local top = bench:FindFirstChild("Deska")
		local prompt = top and top:FindFirstChild("Prompt")
		if prompt then
			prompt.MaxActivationDistance = if pushing then 14 else 9
			local onBench = bench:GetAttribute("Material")
			local isDone = onBench ~= nil and Stavby.MATERIALS[onBench].makes == nil
			local canPut = pushing or (carriesRaw and (onBench == nil or onBench == carried))
			local canTake = isDone and (pushing or carried == nil or carried == onBench)
			prompt.Enabled = phase == "Build" and (canPut or canTake) == true
			prompt.ActionText = if isDone then "Take" else "Put on bench"
			prompt.ObjectText = if isDone then materialName(onBench) else "Workbench"
		end
	end
end

task.spawn(function()
	while true do
		refresh()
		task.wait(0.1)
	end
end)

-- Prach ----------------------------------------------------------------------
local dustPoint = Instance.new("Attachment")
dustPoint.Parent = workspace.Terrain
local dust = Instance.new("ParticleEmitter")
dust.Rate = 0
dust.Speed = NumberRange.new(4, 10)
dust.SpreadAngle = Vector2.new(60, 60)
dust.Acceleration = Vector3.new(0, -30, 0)
dust.Lifetime = NumberRange.new(0.3, 0.6)
dust.Size = NumberSequence.new(0.35, 0)
dust.Color = ColorSequence.new(Color3.fromRGB(190, 145, 95))
dust.LightInfluence = 1
dust.Parent = dustPoint

-- Kopnutí: z hlíny jde měkký hnědý obláček, z kamene jiskry a světlý prach. Podle toho hráč hned pozná, co kope.
local puff = Instance.new("ParticleEmitter")
puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
puff.Rate = 0
puff.Speed = NumberRange.new(1, 3.5)
puff.SpreadAngle = Vector2.new(70, 70)
puff.Drag = 3
puff.Lifetime = NumberRange.new(0.35, 0.7)
puff.Rotation = NumberRange.new(0, 360)
puff.RotSpeed = NumberRange.new(-60, 60)
puff.Size = NumberSequence.new(0.5, 1.7)
puff.Transparency = NumberSequence.new(0.6, 1)
puff.LightInfluence = 1
puff.Parent = dustPoint
local sparks = Instance.new("ParticleEmitter")
sparks.Rate = 0
sparks.Speed = NumberRange.new(9, 18)
sparks.SpreadAngle = Vector2.new(75, 75)
sparks.Acceleration = Vector3.new(0, -45, 0)
sparks.Lifetime = NumberRange.new(0.12, 0.3)
sparks.Size = NumberSequence.new(0.22, 0)
sparks.Color = ColorSequence.new(Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 190, 110))
sparks.LightEmission = 1
sparks.LightInfluence = 0
sparks.Parent = dustPoint
local WORK_DUST = dust.Color
local STONE_DUST = ColorSequence.new(Color3.fromRGB(205, 208, 212))
local function digEffect(position: Vector3, isRock: boolean, color: Color3)
	dustPoint.WorldPosition = position
	local tint = if isRock then STONE_DUST else ColorSequence.new(color)
	dust.Color, puff.Color = tint, tint
	dust:Emit(if isRock then 6 else 10)
	puff:Emit(if isRock then 2 else 4)
	if isRock then
		sparks:Emit(12)
	end
end

-- Nástroj se bere sám --------------------------------------------------------------
-- Všechny nástroje má hráč od začátku. Tady se podle míření vybere ten správný a pošle se serveru.
-- Hned se s ním počítá i tady, aby se nečekalo na odezvu.
local TOOL_DELAY, HANDS_DELAY = 0.06, 0.7 -- nástroj vytáhne hned, schová ho až po chvilce
local chosen: string? = nil
local pendingTool: string?, pendingAt = nil, 0
local sentTool: string?, sentToolAt = nil, 0

local function handTool(): string?
	if player:GetAttribute("Carry") or player:GetAttribute("Pushing") then
		return nil
	end
	return chosen
end

local function pickTool(wanted: string?)
	if player:GetAttribute("VLobby") then
		wanted = nil -- v lobby se nástroj nedrží, i když ostatní staví
	end
	local now = os.clock()
	if wanted ~= pendingTool then
		pendingTool, pendingAt = wanted, now
	end
	if chosen ~= wanted and now - pendingAt >= (if wanted then TOOL_DELAY else HANDS_DELAY) then
		chosen = wanted
	end
	if player:GetAttribute("Carry") or player:GetAttribute("Pushing") then
		return
	end
	local missed = player:GetAttribute("Tool") ~= chosen and now - sentToolAt > 0.6
	if chosen ~= sentTool or missed then
		sentTool, sentToolAt = chosen, now
		toolEvent:FireServer(chosen or "") -- "" = jen schovat nástroj, nil by odložilo i materiál
	end
end

-- Q: odložit materiál nebo zaparkovat kolečko
ReplicatedStorage.Inputs.PlayContext:WaitForChild("VolneRuce").Pressed:Connect(function()
	if player:GetAttribute("Carry") or player:GetAttribute("Pushing") then
		toolEvent:FireServer(nil)
	end
end)

-- Co hráč drží ------------------------------------------------------------------
-- Lopatu má v ruce jen při kopání, při stavbě nosí materiál.
local function updateTool()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChild("Backpack")
	if not humanoid or not backpack or humanoid.Health <= 0 then
		return
	end
	local held = handTool()
	local digging = site:GetAttribute("Phase") == "Dig" and (held == "lopata" or held == "krumpac")
	local inHand = character:FindFirstChild("Lopata")
	if digging and not inHand then
		local shovel = backpack:FindFirstChild("Lopata")
		if shovel then
			humanoid:EquipTool(shovel)
		end
	elseif not digging and inHand then
		humanoid:UnequipTools()
	end
end

-- Pohled z první osoby: ruce a věc před kamerou. Skutečnou věc v ruce vidí jen ostatní.
local SWING_TIME = 0.3
local SHOVEL_REST = CFrame.new(1.1, -1.05, -2.3) * CFrame.Angles(math.rad(14), math.rad(14), 0)
local CARRY_REST = CFrame.new(0, -1.5, -2.9) * CFrame.Angles(math.rad(8), 0, 0)
local TOOL_REST = CFrame.new(1.5, -1.05, -2) * CFrame.Angles(math.rad(28), math.rad(6), 0)

-- Nástroje se drží vpravo, aby nezakrývaly zaměřovač. Krumpáč, sekera a kladivo sekají shora, lopata nabírá zespodu.
local function pose(x: number, y: number, z: number, pitch: number, yaw: number, roll: number): CFrame
	return CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw), math.rad(roll))
end
local CHOP_REST, CHOP_HIT = pose(2, -1.1, -1.8, 58, -6, -8), pose(1.35, -0.9, -2, -14, 10, 0)
local CHOP = { rest = CHOP_REST, { 0.3, CHOP_HIT }, { 0.42, CHOP_HIT }, { 1, CHOP_REST } }
local HAMMER_REST, HAMMER_HIT = pose(1.75, -1.1, -1.9, 48, 0, -6), pose(1.2, -0.95, -2.5, -10, 10, 0)
local DIG_REST = pose(1.9, -1.45, -2, -2, 3, 0)
local SWINGS = {
	krumpac = CHOP,
	sekera = CHOP,
	kladivo = { rest = HAMMER_REST, { 0.3, HAMMER_HIT }, { 0.42, HAMMER_HIT }, { 1, HAMMER_REST } },
	lopata = { rest = DIG_REST, { 0.28, pose(1.3, -1.75, -2.9, -8, 10, 0) }, { 0.62, pose(1.6, -1.5, -2.4, 26, 4, -25) }, { 1, DIG_REST } },
}
local swingLength = 0.36 -- při rychlém kopání se máchnutí zkrátí
local swingTool: string? = nil
local swingFrom, swingNow = DIG_REST, DIG_REST -- další máchnutí naváže tam, kde ruce zrovna jsou

local function swingPose(motionKeys: any, progress: number): CFrame
	local lastTime, last = 0, swingFrom
	for _, key in ipairs(motionKeys) do
		if progress < key[1] then
			local t = (progress - lastTime) / (key[1] - lastTime)
			return last:Lerp(key[2], t * t * (3 - 2 * t))
		end
		lastTime, last = key[1], key[2]
	end
	return motionKeys.rest
end
local BUCKET_REST = CFrame.new(1.2, -0.55, -2.6)
local toolModels = ReplicatedStorage:WaitForChild("Nastroje")
local view: Model? = nil
local viewKey = ""
local viewRest = SHOVEL_REST
local swingStart = -1
local viewBase, viewBorn = "", 0 -- nová věc v ruce vyjede zdola
local heldView: Model? = nil -- materiál v levé ruce, když je v pravé nástroj
local workAt, workKind, workBlend = -1, "", 0 -- co se právě pokládá, kvůli pohybu rukou
local HELD_REST = CFrame.new(-1.35, -1.15, -2.5) * CFrame.Angles(math.rad(10), math.rad(-14), 0)
-- Prázdné ruce: pravá je ve view, levá v heldView. Při tlačení kolečka jsou blíž u sebe.
local HAND_REST = Vector3.new(1.35, -1.5, -1.8)
local pushBlend = 0
local pushedRoot: BasePart? = nil
-- Kolečko, které tenhle hráč zrovna tlačí.
local function myCart(character: Model?): BasePart?
	if not player:GetAttribute("Pushing") or not character then
		return nil
	end
	for _, cart in site.Carts:GetChildren() do
		local root = cart:FindFirstChild("Korba")
		local hold = root and root:FindFirstChild("Drzeni")
		if hold and hold.Part0 and hold.Part0.Parent == character then
			return root
		end
	end
	return nil
end

-- Pohyb pohledu: houpání při běhu, náklon do strany, dopad ze skoku a ruce, které se za pohledem lehce opožďují.
local RUN_FOV = 7 -- o kolik se při běhu rozšíří pohled
local motion = { walk = 0, speed = 0, land = 0, landSpeed = 0, fall = 0, inAir = false, yaw = 0, pitch = 0, tilt = 0, fov = 0 }
local lastLook: CFrame? = nil

local stepPoint = Instance.new("Attachment")
stepPoint.Parent = workspace.Terrain
local stepDust = Instance.new("ParticleEmitter")
stepDust.Rate = 0
stepDust.Speed = NumberRange.new(1, 3)
stepDust.SpreadAngle = Vector2.new(70, 70)
stepDust.Acceleration = Vector3.new(0, -4, 0)
stepDust.Lifetime = NumberRange.new(0.35, 0.7)
stepDust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.9) })
stepDust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
stepDust.Color = ColorSequence.new(Color3.fromRGB(196, 170, 130))
stepDust.LightInfluence = 1
stepDust.Parent = stepPoint

-- V lobby je vidět celá postava (pohled zezadu), na stavbě a na základně je pohled z první osoby.
local LOBBY_X = 290 -- lobby leží na x kolem 580, staveniště kolem 0
local inLobby: boolean? = nil
local function setCamera(character: Model?)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local now = root.Position.X > LOBBY_X and not player:GetAttribute("NaZakladne")
	if now == inLobby then
		return
	end
	inLobby = now
	-- Nejmenší vzdálenost 8 kameru z první osoby hned odsune, pak si ji hráč kolečkem nastaví sám.
	player.CameraMode = if now then Enum.CameraMode.Classic else Enum.CameraMode.LockFirstPerson
	player.CameraMaxZoomDistance = if now then 24 else 128
	player.CameraMinZoomDistance = if now then 12 else 0.5
	if now then
		task.delay(0.5, function()
			if inLobby then
				player.CameraMinZoomDistance = 6
			end
		end)
	end
end

-- Vrátí, o kolik se mají pohnout ruce, a pohne i kamerou. Směr pohledu nemění, jen polohu, náklon a šířku.
local function moveView(delta: number, character: Model?, camera: Camera): CFrame
	delta = math.min(delta, 0.05)
	local calm = if GuiService.ReducedMotionEnabled then 0 else 1
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local flat = velocity * Vector3.new(1, 0, 1)
	local grounded = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	local running = math.min(flat.Magnitude / 16, 1.4)
	motion.speed += ((if grounded then running else 0) - motion.speed) * math.min(1, delta * 9)

	local before = motion.walk
	if grounded and running > 0.1 then
		motion.walk += delta * (4 + 6 * running)
		if root and humanoid and running > 0.6 and before // math.pi ~= motion.walk // math.pi then
			stepPoint.WorldPosition = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 - 0.1, 0) + flat * 0.04
			stepDust:Emit(4)
		end
	end

	if not grounded then
		motion.inAir = true
		motion.fall = math.min(motion.fall, velocity.Y)
	elseif motion.inAir then
		motion.inAir = false
		motion.landSpeed -= math.clamp(-motion.fall / 45, 0, 1.3) * 6
		motion.fall = 0
	end
	motion.landSpeed += (-motion.land * 170 - motion.landSpeed * 17) * delta
	motion.land += motion.landSpeed * delta

	local look = camera.CFrame
	if lastLook then
		local pitch, yaw = lastLook:ToObjectSpace(look):ToEulerAnglesYXZ()
		local fade = math.exp(-delta * 11)
		motion.yaw = math.clamp((motion.yaw - yaw * 0.55) * fade, -0.16, 0.16)
		motion.pitch = math.clamp((motion.pitch - pitch * 0.55) * fade, -0.12, 0.12)
	end
	lastLook = look
	local side = look.RightVector:Dot(flat) / 16
	motion.tilt += (-side * 1.3 - motion.tilt) * math.min(1, delta * 7)

	local speed = motion.speed * calm
	local swayX, swayY = math.sin(motion.walk), -math.abs(math.cos(motion.walk))
	-- Šířku pohledu z nastavení počítá MenuClient (atribut Fov), tady se k ní přidá běh. Na základně ji řídí základna.
	local fov = player:GetAttribute("Fov")
	if fov and inLobby then
		motion.fov = 0
		camera.FieldOfView = math.min(fov, 70)
	elseif fov and not player:GetAttribute("NaZakladne") then
		motion.fov += (math.clamp(motion.speed, 0, 1) * RUN_FOV * calm - motion.fov) * math.min(1, delta * 6)
		camera.FieldOfView = math.min(120, fov + motion.fov)
		camera.CFrame = look * CFrame.new(swayX * 0.05 * speed, swayY * 0.09 * speed + motion.land * 0.8 * calm, 0) * CFrame.Angles(0, 0, math.rad(motion.tilt * calm))
	end
	return CFrame.new(swayX * 0.09 * speed, swayY * 0.12 * speed + motion.land * calm + math.sin(os.clock() * 1.6) * 0.018, 0)
		* CFrame.Angles(motion.pitch * calm, motion.yaw * calm, swayX * 0.03 * speed)
end

local function viewPart(model: Model, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

-- Hranatá paže jako u postavičky z Robloxu. Střed je uprostřed předloktí, prsty míří dopředu (-Z) a končí 1,1 před středem.
local SLEEVE = Color3.fromRGB(70, 98, 148)
local function arm(model: Model, frame: CFrame, skin: Color3, thickness: number, side: number)
	local plastic = Enum.Material.SmoothPlastic
	viewPart(model, Vector3.new(thickness, thickness, 1.45), frame * CFrame.new(0, 0, -0.375), skin, plastic)
	viewPart(model, Vector3.new(thickness * 1.14, thickness * 1.14, 1.5), frame * CFrame.new(0, 0, 1.05), SLEEVE, plastic)
	viewPart(model, Vector3.new(thickness * 1.22, thickness * 1.22, 0.16), frame * CFrame.new(0, 0, 0.34), SLEEVE:Lerp(WHITE, 0.25), plastic)
	viewPart(model, Vector3.new(thickness * 0.34, thickness * 0.38, thickness * 0.75), frame * CFrame.new(-side * thickness * 0.62, thickness * 0.1, -0.68), skin, plastic)
end

-- Dlaň obejme rukojeť v bodě `at`, předloktí k ní vede od bodu `from`. Rukojeti nástrojů leží v ose Z.
local function grip(model: Model, at: Vector3, from: Vector3, skin: Color3, side: number)
	local direction = (at - from).Unit
	arm(model, CFrame.lookAt(at - direction * 0.85, at), skin, 0.55, side)
end
local TWO_HANDS = { lopata = -0.85, krumpac = -1, sekera = -0.9 } -- kde nástroj drží levá ruka

local function skinColor(): Color3
	local colors = player.Character and player.Character:FindFirstChildOfClass("BodyColors")
	return if colors then colors.RightArmColor3 else Color3.fromRGB(240, 190, 140)
end

local function emptyHand(side: number): Model
	local model = Instance.new("Model")
	model.Name = "PohledRuka"
	arm(model, CFrame.identity, skinColor(), 0.68, side)
	model.WorldPivot = CFrame.identity
	model.Parent = workspace.CurrentCamera
	return model
end

-- V rukou je vidět přesně tolik kusů, kolik jich hráč nese. Velikost kusu určí nejvyšší počet, který v ruce byl, takže se při pokládání nemění.
local roomFor: string?, roomCount = nil, 0
local VIEW_SHOWN = 36
local function addPile(model: Model, carry: string, count: number, box: Vector3, at: CFrame): Vector3
	local def = Stavby.MATERIALS[carry]
	local shown = math.min(count, VIEW_SHOWN)
	roomCount = if roomFor == carry then math.max(roomCount, shown) else shown
	roomFor = carry
	local scale, places, size = Kousky.pile(def.size, roomCount, box)
	for i = 1, shown do
		Kousky.dress(viewPart(model, def.size * scale, at * places[i], def.color, def.material), carry)
	end
	return size
end

local function buildView(shovel: Instance?, carry: string?, count: number, toolName: string?): Model
	local model = Instance.new("Model")
	model.Name = "PohledRuce"
	local skin = skinColor()
	if shovel and not toolName then
		local handle = shovel:WaitForChild("Handle")
		for _, part in shovel:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "Handle" and part.Name:sub(1, 7) ~= "Krumpac" then
				local copy = part:Clone()
				copy.Transparency = 0
				copy:ClearAllChildren()
				copy.Anchored = true
				copy.CastShadow = false
				copy.LocalTransparencyModifier = 0
				copy.CFrame = handle.CFrame:ToObjectSpace(part.CFrame)
				copy.Parent = model
			end
		end
		grip(model, Vector3.new(0, -0.1, 0.35), Vector3.new(0.7, -1.9, 1.5), skin, 1)
		grip(model, Vector3.new(0, -0.1, TWO_HANDS.lopata), Vector3.new(-0.6, -2.2, 0.9), skin, -1)
		viewRest = SHOVEL_REST
	elseif toolName then
		for _, part in toolModels:WaitForChild(toolName):GetChildren() do
			local copy = part:Clone()
			copy.CastShadow = false
			copy.Parent = model
		end
		if toolName ~= "kbelik" then
			grip(model, Vector3.new(0, -0.1, 0.05), Vector3.new(0.7, -1.9, 1.5), skin, 1)
			if TWO_HANDS[toolName] then
				grip(model, Vector3.new(0, -0.1, TWO_HANDS[toolName]), Vector3.new(-0.6, -2.2, 0.9), skin, -1)
			end
		else
			arm(model,  CFrame.lookAt(Vector3.new(0.82, -0.16, 0.36), Vector3.new(-0.1, 0.08, -0.05)), skin, 0.45, 1)
		end
		viewRest = if toolName == "kbelik" then BUCKET_REST else TOOL_REST
		if toolName == "kbelik" and player:GetAttribute("Voda") then
			viewPart(model, Vector3.new(0.08, 1.2, 1.2), CFrame.new(0, -0.62, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 170, 235), Enum.Material.SmoothPlastic).Shape = Enum.PartType.Cylinder
		end
	else
		addPile(model, carry, count, Vector3.new(2.7, 0.95, 1.5), CFrame.new(0, -0.2, 0))
		for _, side in { -1, 1 } do
			arm(model, CFrame.new(side * 1.05, -0.5, 1) * CFrame.Angles(math.rad(-8), math.rad(side * 14), 0), skin, 0.6, side)
		end
		viewRest = CARRY_REST
	end
	model.WorldPivot = CFrame.identity
	model.Parent = workspace.CurrentCamera
	return model
end

local function buildHeld(carry: string, count: number): Model
	local model = Instance.new("Model")
	model.Name = "PohledMaterial"
	local skin = skinColor()
	addPile(model, carry, count, Vector3.new(1.9, 0.7, 1.1), CFrame.Angles(0, math.pi / 2, 0))
	arm(model, CFrame.new(0, -0.32, 0.9) * CFrame.Angles(math.rad(-10), 0, 0), skin, 0.6, -1)
	model.WorldPivot = CFrame.identity
	model.Parent = workspace.CurrentCamera
	return model
end

-- Pohyb rukou při pokládání. Hlína: roztírání ze strany na stranu, kachle: ťukání, drny: uplácání oběma rukama.
local function workMotion(kind: string): CFrame
	local t = os.clock()
	if kind == "hlina" then
		local side = math.sin(t * 11)
		return CFrame.new(-0.75 + side * 0.8, 0.45 + math.cos(t * 22) * 0.1, -0.7) * CFrame.Angles(math.rad(-18), math.rad(side * 16), math.rad(side * -32))
	elseif kind == "kachle" then
		return CFrame.new(-0.5, 0.15 - math.abs(math.sin(t * 15)) * 0.35, -0.8) * CFrame.Angles(math.rad(-16), 0, 0)
	elseif kind == "drny" then
		return CFrame.new(0, 0.1 - math.abs(math.sin(t * 9)) * 0.55, -0.7) * CFrame.Angles(math.rad(-20), 0, 0)
	end
	return CFrame.identity
end

local function hideLocally(instance: Instance?)
	if instance then
		for _, part in instance:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if inLobby then 0 else 1 -- v lobby je postava vidět celá
			end
		end
	end
end

-- Nástroj do ruky. Kdo něco nese, nástroj nedrží.
local aimsAtRock = false
local function toolInHand(carry: string?): string?
	local phase = site:GetAttribute("Phase")
	if phase ~= "Build" and phase ~= "Dig" and phase ~= "Water" then
		return nil
	end
	return handTool()
end

RunService:BindToRenderStep("PohledRuce", Enum.RenderPriority.Camera.Value + 1, function(delta)
	local character = player.Character
	setCamera(character)
	local shovel = character and character:FindFirstChild("Lopata")
	local carry = player:GetAttribute("Carry")
	local count = player:GetAttribute("CarryCount") or 0
	if not carry then
		roomFor = nil
	end
	local toolName = if shovel then (if handTool() == "krumpac" then "krumpac" else nil) else toolInHand(carry)
	-- Nese materiál, ke kterému má nástroj: nástroj v pravé, materiál v levé.
	local placeTool = carry and not shovel and Stavby.MATERIALS[carry].placeTool
	local workTool = placeTool or nil
	local key = if workTool then `prace {carry} {math.min(count, VIEW_SHOWN)}` elseif shovel and not toolName then "lopata" elseif toolName then "nastroj " .. toolName .. (if player:GetAttribute("Voda") then " voda" else "") elseif carry then carry .. math.min(count, VIEW_SHOWN) else ""
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local bare = key == "" and humanoid ~= nil and humanoid.Health > 0 and not player:GetAttribute("NaZakladne") and not inLobby
	if bare then
		key = "ruce"
	end
	if key ~= viewKey then
		viewKey = key
		local base = workTool or toolName or (if shovel then "lopata" else carry) or (if bare then "ruce" else "")
		if base ~= viewBase then
			viewBase, viewBorn = base, os.clock()
			player:SetAttribute("Drzim", if base ~= "" and base ~= "ruce" and base ~= carry then base else nil) -- čte HudClient
		end
		if view then
			view:Destroy()
			view = nil
		end
		if heldView then
			heldView:Destroy()
			heldView = nil
		end
		if workTool then
			view = buildView(nil, nil, 0, workTool)
			heldView = buildHeld(carry, count)
		elseif bare then
			view, heldView = emptyHand(1), emptyHand(-1)
		elseif key ~= "" then
			view = buildView(shovel, carry, count, toolName)
		end
	end
	hideLocally(shovel)
	hideLocally(character and character:FindFirstChild("Naklad"))
	hideLocally(character and character:FindFirstChild("Batoh"))
	hideLocally(character and character:FindFirstChild("Naradi"))
	local camera = workspace.CurrentCamera
	local sway = moveView(delta, character, camera)
	if view then
		local progress = math.clamp((os.clock() - swingStart) / SWING_TIME, 0, 1)
		-- Rychlé bodnutí, nabrání nahoru a plynulý návrat. Při chůzi se věc v ruce lehce houpe.
		local push = if progress < 0.35 then math.sin(progress / 0.35 * math.pi / 2) else (math.cos((progress - 0.35) / 0.65 * math.pi) + 1) / 2
		local scoop = math.sin(math.clamp((progress - 0.25) / 0.75, 0, 1) * math.pi)
		if progress >= 1 then
			push, scoop = 0, 0
		end
		if shovel then
			camera.CFrame *= CFrame.Angles(0, 0, math.rad(0.7) * push) -- náklon nemění směr pohledu
		end
		local tilt = -26
		workBlend += ((if os.clock() - workAt < 0.35 then 1 else 0) - workBlend) * math.min(1, delta * 12)
		local work = CFrame.identity:Lerp(workMotion(workKind), workBlend)
		local hidden = (1 - math.clamp((os.clock() - viewBorn) / 0.24, 0, 1)) ^ 3
		local raise = CFrame.new(0, -1.5 * hidden, 0.3 * hidden)
		if bare and heldView then
			-- Prázdné ruce se při běhu střídají, u kolečka drží rukojeti.
			local cart = myCart(character)
			pushedRoot = cart or pushedRoot
			pushBlend += ((if cart then 1 else 0) - pushBlend) * math.min(1, delta * 12)
			local rest = HAND_REST
			local pump = math.sin(motion.walk) * math.min(motion.speed, 1.2) * (1 - pushBlend)
			for side, hand in { [1] = view, [-1] = heldView } do
				local swingBy = pump * side
				local reach = if side == 1 then push else 0
				local free = camera.CFrame * raise * sway
					* CFrame.new(rest.X * side - 0.12 * swingBy * side, rest.Y + 0.22 * swingBy + 0.25 * reach, rest.Z - 0.5 * swingBy - 0.9 * reach)
					* CFrame.Angles(math.rad(12 + 14 * swingBy), math.rad(side * 10), 0)
				-- U kolečka leží dlaně přímo na jeho rukojetích.
				local handle = pushBlend > 0.01 and pushedRoot and pushedRoot:FindFirstChild("Uchop" .. side)
				local trunk = character and character:FindFirstChild("HumanoidRootPart")
				if handle and trunk then
					local at = handle.WorldPosition
					local from = (trunk.CFrame * CFrame.new(side * 1.3, 0.7, 0.2)).Position
					free = free:Lerp(CFrame.lookAt(at - (at - from).Unit * 0.85, at), pushBlend)
				end
				hand:PivotTo(free)
			end
			return
		end
		if heldView then
			heldView:PivotTo(camera.CFrame * raise * HELD_REST * sway * CFrame.new(0, 0.12 * workBlend * math.sin(os.clock() * 7), 0))
		end
		local held = workTool or toolName or (if shovel then "lopata" else nil)
		local motionKeys = held and SWINGS[held]
		if motionKeys then
			if held ~= swingTool then
				swingTool, swingFrom = held, motionKeys.rest
				swingStart = -1
			end
			swingNow = swingPose(motionKeys, math.clamp((os.clock() - swingStart) / swingLength, 0, 1))
			view:PivotTo(camera.CFrame * raise * sway * swingNow)
			return
		end
		view:PivotTo(camera.CFrame * raise * viewRest * sway * work * CFrame.new(-0.3 * push, 0.1 * push + 0.3 * scoop, -1.2 * push) * CFrame.Angles(math.rad(tilt) * push + math.rad(16) * scoop, 0, 0))
	end
end)

local function swing(tool: Instance?)
	local since = os.clock() - swingStart
	swingLength = if since < 0.45 then math.clamp(since * 1.1, 0.16, 0.36) else 0.36
	swingFrom = swingNow
	swingStart = os.clock()
	if tool then
		-- Výchozí Roblox skript Animate na tohle přehraje máchnutí, které vidí všichni.
		local animation = Instance.new("StringValue")
		animation.Name = "toolanim"
		animation.Value = "Slash"
		animation.Parent = tool
	end
end

-- Míření a akce --------------------------------------------------------------------
local excludeSelf = RaycastParams.new()
excludeSelf.FilterType = Enum.RaycastFilterType.Exclude
local onlyGhosts = RaycastParams.new()
onlyGhosts.FilterType = Enum.RaycastFilterType.Include
onlyGhosts.FilterDescendantsInstances = { ghosts }

local function ray(length: number, params: RaycastParams): RaycastResult?
	local camera = workspace.CurrentCamera
	if inLobby and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		-- V lobby je myš volná, míří se tam, kde je kurzor. Přes tlačítka na obrazovce se nehlasuje.
		local mouse = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		for _, object in player.PlayerGui:GetGuiObjectsAtPosition(mouse.X - inset.X, mouse.Y - inset.Y) do
			if object:IsA("GuiButton") then
				return nil
			end
		end
		local through = camera:ViewportPointToRay(mouse.X, mouse.Y)
		return workspace:Raycast(through.Origin, through.Direction * (length + 24), params)
	end
	return workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * length, params)
end

-- Označení toho, na co hráč míří: jen tenký bílý obrys, nic nezakrývá (přání majitele). Kámen má studenou bílou, hlína teplou.
local BLUE, RED = Color3.fromRGB(80, 190, 255), Color3.fromRGB(235, 70, 60)
local DIRT_LINE, STONE_LINE = Color3.fromRGB(255, 244, 226), Color3.fromRGB(214, 232, 255)
local LOOK_LENGTH = 45 -- tak daleko hra pozná, na co hráč míří, a napíše mu, ať jde blíž

local markModel = Instance.new("Model")
markModel.Name = "Oznaceni"
local markOutline = Instance.new("Highlight")
markOutline.FillTransparency = 1
markOutline.OutlineColor = DIRT_LINE
markOutline.OutlineTransparency = 0.55
markOutline.DepthMode = Enum.HighlightDepthMode.Occluded
markOutline.Parent = markModel
markModel.Parent = workspace

local function markPart(name: string, size: Vector3, color: Color3, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Parent = parent
	return part
end

local noMark = markPart("Nejde", Vector3.new(0.9, 0.9, 0.04), RED, workspace)
noMark.Material = Enum.Material.SmoothPlastic


local aimFrame = Instance.new("Frame")
aimFrame.Name = "Mireni"
aimFrame.AnchorPoint = Vector2.new(0.5, 0)
aimFrame.Position = UDim2.new(0.5, 0, 0.5, 18)
aimFrame.Size = UDim2.fromOffset(360, 22)
aimFrame.BackgroundTransparency = 1
aimFrame.Parent = gui
local aimText = label(aimFrame, UDim2.new(), UDim2.fromScale(1, 1), 18, WHITE)
soft(aimText)

local cellFilter = OverlapParams.new()
cellFilter.FilterType = Enum.RaycastFilterType.Include
cellFilter.FilterDescendantsInstances = { cells }

-- Označí to, co klik vykope: jemně prosvětlená hlína a měkké světlo, které plynule klouže za pohledem.
-- Nic nezakrývá a nic neskáče (přání majitele). Kámen svítí do studena, hlína do tepla.
local MARK_CLEAR = 0.8 -- průhlednost prosvětlení
local marks: { [BasePart]: { part: BasePart, shown: number, on: boolean } } = {}
local freeMarks: { BasePart } = {}
local glowPoint = Instance.new("Attachment")
glowPoint.Parent = workspace.Terrain
local glow = Instance.new("SpotLight")
glow.Face = Enum.NormalId.Front
glow.Range, glow.Brightness, glow.Shadows = 9, 0, false
glow.Parent = glowPoint
local glowGoal: CFrame? = nil
local glowRock, markRadius = false, 2

local function markCells(center: Vector3?, isRock: boolean, normal: Vector3?)
	for _, mark in marks do
		mark.on = false
	end
	glowGoal = nil
	if not center or not normal then
		return
	end
	local radius = Vylepseni.value(player, if isRock then "skala" else "lopata")
	glowRock, markRadius = isRock, radius
	local up = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	glowGoal = CFrame.lookAlong(center + normal * 4.5, -normal, up)
	for _, cell in workspace:GetPartBoundsInRadius(center, radius, cellFilter) do
		local fits = (cell.Name == "Rock") == isRock and (cell.Name == "Stair") == (site:GetAttribute("DigStage") == "Stairs")
		if fits then
			local at = cell.CFrame:PointToObjectSpace(center)
			local half = cell.Size / 2
			local near = Vector3.new(math.clamp(at.X, -half.X, half.X), math.clamp(at.Y, -half.Y, half.Y), math.clamp(at.Z, -half.Z, half.Z))
			if (near - at).Magnitude <= radius - 0.25 then
				local mark = marks[cell]
				if not mark then
					local part = table.remove(freeMarks)
					if not part then
						part = markPart("Kostka", Vector3.one, WHITE, markModel)
						part.Material = Enum.Material.SmoothPlastic
					end
					part.Size, part.CFrame = cell.Size + Vector3.one * 0.03, cell.CFrame
					mark = { part = part, shown = 0, on = true }
					marks[cell] = mark
				end
				mark.on = true
			end
		end
	end
end

RunService.PreRender:Connect(function(delta)
	local tint = if glowRock then STONE_LINE else DIRT_LINE
	local any = false
	for cell, mark in marks do
		mark.shown = math.clamp(mark.shown + (if mark.on then delta / 0.12 else -delta / 0.18), 0, 1)
		if mark.shown <= 0 and not mark.on then
			mark.part.Transparency = 1
			table.insert(freeMarks, mark.part)
			marks[cell] = nil
		else
			any = true
			mark.part.Color = tint
			mark.part.Transparency = 1 - (1 - MARK_CLEAR) * mark.shown
		end
	end
	markOutline.Enabled = any
	markOutline.OutlineColor = tint
	glow.Brightness += ((if glowGoal then 4 else 0) - glow.Brightness) * math.min(1, delta * 12)
	glow.Enabled = glow.Brightness > 0.05
	glow.Color = glow.Color:Lerp(tint, math.min(1, delta * 10))
	glow.Angle = math.clamp(2 * math.deg(math.atan(markRadius * 1.2 / 4.5)), 20, 120)
	if glowGoal then
		local isNew = (glowPoint.WorldPosition - glowGoal.Position).Magnitude > 12
		glowPoint.WorldCFrame = if isNew then glowGoal else glowPoint.WorldCFrame:Lerp(glowGoal, math.min(1, delta * 18))
	end
end)

-- Dílky, které už jsem poslal serveru. Hned zmizí, aby pokládání běželo plynule i s odezvou.
local sent: { [BasePart]: number } = {}
-- Jeden klik = jeden dílek, a to ten, na který se hráč dívá.
local clickedAt: number? = nil
action.Pressed:Connect(function()
	clickedAt = os.clock()
end)

-- Vidět jsou jen obrysy pro materiál, který hráč drží (přání majitele). Ostatní jsou schované a nepřekáží ani v míření.
local ghostShown: string? = nil
local ghostSince = 0
local function tintGhosts(carry: string?, aimed: Instance?)
	if carry ~= ghostShown then
		ghostShown, ghostSince = carry, os.clock()
	end
	local fade = math.min(1, (os.clock() - ghostSince) / 0.25)
	for part, at in sent do
		if not part.Parent then
			sent[part] = nil
		elseif os.clock() - at > 1 then
			sent[part] = nil -- server ho nevzal, zase se ukáže
			part.CanQuery = true
		end
	end
	for _, ghost in ghosts:GetChildren() do
		local fits = carry ~= nil and ghost:GetAttribute("Material") == carry
		for _, part in ghost:GetChildren() do
			if part:IsA("BasePart") then
				local isAimed = part == aimed
				local transparency = if sent[part] or not fits then 1 else 1 - (if isAimed then 0.85 else 0.5) * fade
				local canAim = fits and not sent[part]
				if part.CanQuery ~= canAim then
					part.CanQuery = canAim
				end
				local color = if isAimed and fits then GREEN elseif isAimed and carry then RED else BLUE
				if part.Transparency ~= transparency then
					part.Transparency = transparency
				end
				if part.Color ~= color then
					part.Color = color
				end
			elseif part:IsA("Highlight") then
				if part.Enabled ~= fits then
					part.Enabled, part.OutlineColor = fits, ORANGE
				end
			end
		end
	end
end

-- Hliněná stěna roste odspodu: vrátí nejnižší volný plát sloupce, na který hráč míří.
local function lowestPart(aimed: BasePart, carry: string): BasePart
	local best = aimed
	for _, ghost in ghosts:GetChildren() do
		if ghost:GetAttribute("Material") == carry then
			for _, part in ghost:GetChildren() do
				if part:IsA("BasePart") and not sent[part] and part.Position.Y < best.Position.Y - 0.1 then
					local offset = (part.Position - aimed.Position) * Vector3.new(1, 0, 1)
					if offset.Magnitude < 0.2 then
						best = part
					end
				end
			end
		end
	end
	return best
end

-- Kam do bazénu se hráč dívá (nil = mimo bazén nebo moc daleko).
local POUR_REACH = 17
local function poolPoint(): Vector3?
	local def = Stavby.LIST[site:GetAttribute("Building") or ""]
	local pit: CFrame? = site:GetAttribute("Jama")
	if not def or not pit then
		return nil
	end
	local camera = workspace.CurrentCamera.CFrame
	local from, look = pit:PointToObjectSpace(camera.Position), pit:VectorToObjectSpace(camera.LookVector)
	local building = site:GetAttribute("Building")
	local top, bottom = Stavby.poolHeights(building)
	local surface = if from.Y > top then top else bottom + 0.2 -- kdo stojí v bazénu, lije na dno
	local distance = (surface - from.Y) / look.Y
	if distance ~= distance or distance < 0 or distance > POUR_REACH then
		return nil
	end
	local point = from + look * distance
	if not Stavby.overPool(building, point.X, point.Z) then
		return nil
	end
	return pit:PointToWorldSpace(point)
end

-- Žebřík: než ho hráč postaví, vidí ho průsvitně u stěny jámy, nejblíž tomu, kam se dívá.
local ladders = site:WaitForChild("Zebriky")
local LADDER_LOOK = 24
local ladderGhost: Model? = nil
local ladderHeight = 0
local function showLadder(spot: any, fits: boolean)
	if not spot then
		if ladderGhost then
			ladderGhost:Destroy()
			ladderGhost = nil
		end
		return
	end
	local fresh = Stavby.ladder(spot, site:GetAttribute("Jama"))
	local goal, height = fresh:GetPivot(), (fresh.PrimaryPart :: BasePart).Size.Y
	if not ladderGhost or ladderHeight ~= height then
		if ladderGhost then
			ladderGhost:Destroy()
		end
		ladderGhost, ladderHeight = fresh, height
		local truss = fresh.PrimaryPart :: BasePart
		truss.CanCollide, truss.CanQuery, truss.CanTouch = false, false, false
		for _, part in fresh:GetChildren() do
			part.CastShadow = false
			if part ~= truss then
				part.Transparency, part.Material = 0.45, Enum.Material.SmoothPlastic
			end
		end
		fresh.Name = "NahledZebriku"
		fresh.Parent = workspace
	else
		fresh:Destroy()
		local now = ladderGhost:GetPivot()
		ladderGhost:PivotTo(if (now.Position - goal.Position).Magnitude > 8 then goal else now:Lerp(goal, 0.3))
	end
	for _, part in (ladderGhost :: Model):GetChildren() do
		part.Color = if fits then GREEN else RED
	end
end

-- Je u té stěny už vykopáno a nestojí tam jiný žebřík?
local function ladderFits(spot: any): (boolean, string)
	local pit = site:GetAttribute("Jama")
	local column = Vector3.new(spot.column.X + 0.5 - Stavby.WIDTH / 2, -spot.top - 1.5, spot.column.Y + 0.5 - Stavby.LENGTH / 2)
	if #workspace:GetPartBoundsInBox(pit * CFrame.new(column), Vector3.new(0.8, 2.8, 0.8), cellFilter) > 0 then
		return false, "Dig deeper here first"
	end
	local at = pit:PointToWorldSpace(Vector3.new(spot.x, 0, spot.z))
	for _, other in ladders:GetChildren() do
		if ((other:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude < 2.5 then
			return false, "There is a ladder already"
		end
	end
	return true, "Place the ladder"
end

-- Postavený žebřík se plynule spustí do jámy.
ladders.ChildAdded:Connect(function(model)
	local started = os.clock()
	while #model:GetChildren() < (model:GetAttribute("Dilku") or math.huge) and os.clock() - started < 2 do
		task.wait()
	end
	local places = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Name == "Dil" then
			places[part] = part.CFrame
		end
	end
	local from = os.clock()
	while model.Parent do
		local t = math.min(1, (os.clock() - from) / 0.45)
		for part, place in places do
			part.CFrame = place + Vector3.new(0, 5 * (1 - t) ^ 3, 0)
		end
		if t >= 1 then
			break
		end
		RunService.PreRender:Wait()
	end
	local truss = model:FindFirstChild("Lezeni")
	if truss then
		digEffect(truss.Position - Vector3.new(0, truss.Size.Y / 2 - 0.3, 0), false, WORK_DUST.Keypoints[1].Value)
	end
end)

RunService.Heartbeat:Connect(function()
	local phase = site:GetAttribute("Phase")
	updateTool()
	local character = player.Character
	excludeSelf.FilterDescendantsInstances = { character, site:FindFirstChild("Carts"), ladders } -- přes žebřík se dá kopat
	local ready = action:GetState() and os.clock() >= nextAction and not shop.Visible
	local canAct = false
	local digCenter: Vector3? = nil
	local digNormal: Vector3? = nil
	local badSpot: RaycastResult? = nil
	local text = ""
	local wanted: string? = nil -- nástroj, který se teď hodí
	lookedAt = nil
	atBench = false

	local holdsLadder = player:GetAttribute("Carry") == "zebrik" and (phase == "Dig" or phase == "Build")
	if holdsLadder then
		local result = ray(LOOK_LENGTH, excludeSelf)
		local pit: CFrame? = site:GetAttribute("Jama")
		local at = if result and pit and result.Distance <= LADDER_LOOK then pit:PointToObjectSpace(result.Position) else nil
		local spot = at and Stavby.ladderSpot(site:GetAttribute("Building") or "", at.X, at.Z)
		local fits = false
		text = "Look at the edge of the pit"
		if spot then
			fits, text = ladderFits(spot)
		end
		canAct = fits
		showLadder(spot, fits)
		if phase == "Build" then
			tintGhosts("zebrik", nil)
		end
		if clickedAt and os.clock() - clickedAt < CLICK_MEMORY and fits and result and not shop.Visible and os.clock() >= nextAction then
			nextAction = os.clock() + 0.4
			swing(nil)
			placeEvent:FireServer(result.Position)
		end
		clickedAt = nil
	elseif ladderGhost then
		showLadder(nil, false)
	end

	if holdsLadder then
		aimsAtRock = false
	elseif phase == "Dig" then
		local result = ray(LOOK_LENGTH, excludeSelf)
		local isCell = result ~= nil and result.Instance.Parent == cells
		local isNear = result ~= nil and result.Distance <= DIG_REACH
		local wrongPart = isCell and site:GetAttribute("DigStage") == "Stairs" and result.Instance.Name ~= "Stair"
		local bagFull = (player:GetAttribute("Dirt") or 0) >= Vylepseni.value(player, "batoh")
		local isRock = isCell and isNear and result.Instance.Name == "Rock"
		wanted = if isRock and not wrongPart then "krumpac" elseif (isCell and isNear) or (chosen ~= "lopata" and chosen ~= "krumpac") then "lopata" else chosen
		local wrongTool = isCell and isNear and isRock ~= (handTool() == "krumpac") -- jen chviličku, než se nástroj vymění
		canAct = isCell and isNear and not wrongPart and not bagFull and not wrongTool
		aimsAtRock = isRock and not wrongTool
		if bagFull then
			text = "Bag full! Empty it at the machine"
		elseif wrongPart and isNear then
			badSpot = result
			text = "Carve the blue stairs first"
		elseif result and canAct then
			digCenter, digNormal = result.Position - result.Normal * 0.6, result.Normal
		elseif isCell and not isNear then
			text = "Get closer"
		elseif result and isNear and not isCell and result.Instance:IsDescendantOf(site) then
			badSpot = result
			text = "Can't dig here"
		end
		local shovel = character and character:FindFirstChild("Lopata")
		if ready and shovel and not bagFull then
			nextAction = os.clock() + ACTION_INTERVAL / Vylepseni.workSpeed(player)
			swing(shovel)
			if result and digCenter then
				digEffect(result.Position + result.Normal * 0.2, isRock, result.Instance.Color)
				-- BatohClient podle toho pozná, že kostky letí do mého batohu.
				player:SetAttribute("DigAt", digCenter)
				player:SetAttribute("DigTime", os.clock())
				digEvent:FireServer(digCenter)
			end
		end
	elseif phase == "Water" then
		wanted = "kbelik"
		if player:GetAttribute("Voda") then
			local point = poolPoint()
			canAct = point ~= nil
			text = if point then "Pour the water" else ""
			if ready and point then
				nextAction = os.clock() + 0.5
				swing(nil)
				waterEvent:FireServer(point)
			end
		end
	elseif phase == "Build" then
		local carry = player:GetAttribute("Carry")
		local pushing = player:GetAttribute("Pushing")
		local building = Stavby.LIST[site:GetAttribute("Building") or ""]
		local tall = building ~= nil and building.plan and (site:GetAttribute("Step") or 1) > 1 -- velké stavby jdou skládat i vysoko nad hlavou
		local result = ray(if tall then 90 else LOOK_LENGTH, onlyGhosts)
		local ghost = result and result.Instance.Parent
		local front = ray(LOOK_LENGTH, excludeSelf)
		local bench = if front and front.Instance:IsDescendantOf(benchFolder) then front.Instance:FindFirstAncestorOfClass("Model") else nil
		if bench then
			result, ghost = nil, nil
			atBench = true
		end
		local isNear = result ~= nil and result.Distance <= Vylepseni.value(player, "dosah")
		if tall and result then
			local away = (result.Position - workspace.CurrentCamera.CFrame.Position) * Vector3.new(1, 0, 1)
			isNear = away.Magnitude <= Vylepseni.value(player, "dosah") + 8
		end
		lookedAt = ghost and ghost:GetAttribute("Material")
		canAct = carry ~= nil and lookedAt == carry and isNear
		local target: BasePart? = if canAct and result then result.Instance :: BasePart else nil
		local lowest = if target and carry == "hlina" then lowestPart(target, carry) else target
		local tooHigh = lowest ~= target
		-- Kdo tlačí kolečko, vidí, kam patří to, co veze.
		local cart = if pushing then myCart(character) else nil
		local cartModel = cart and cart:FindFirstAncestorOfClass("Model")
		tintGhosts(if pushing then cartModel and cartModel:GetAttribute("Veze") else carry, lowest or (result and result.Instance)) -- u hlíny se rozsvítí plát, kterým se má začít
		if tooHigh then
			target, canAct = nil, false
		end
		local clicked = clickedAt ~= nil and os.clock() - clickedAt < CLICK_MEMORY and not shop.Visible
		if not target or pushing then
			clicked, clickedAt = false, nil -- klik vedle se nepamatuje
		end
		local raw = bench and bench:GetAttribute("Material")
		if raw and Stavby.MATERIALS[raw].makes and not carry and front and front.Distance <= PLACE_REACH then
			wanted = Stavby.MATERIALS[raw].tool
		end
		if pushing then
			text = "Park wheelbarrow"
			if ready then
				nextAction = os.clock() + ACTION_INTERVAL
				cartEvent:FireServer()
			end
		elseif bench and front then
			local onBench = bench:GetAttribute("Material")
			local def = onBench and Stavby.MATERIALS[onBench]
			if not def then
				text = if carry and Stavby.MATERIALS[carry].makes then `Put the {materialName(carry)} here` else "Workbench"
			elseif not def.makes then
				text = def.name .. " are ready"
			elseif carry then
				text = "Your hands are full"
			elseif front.Distance > PLACE_REACH - 4 then
				text = "Get closer"
			elseif handTool() ~= def.tool then
				text = "" -- nástroj se právě bere do ruky
			else
				canAct = true
				text = `{bench:GetAttribute("Hits")} / {bench:GetAttribute("Need")}`
				if ready then
					nextAction = os.clock() + ACTION_INTERVAL / Vylepseni.workSpeed(player)
					swing(character and character:FindFirstChild("Naradi"))
					dustPoint.WorldPosition = front.Position
					dust.Color = WORK_DUST
					dust:Emit(12)
					workEvent:FireServer(bench:GetAttribute("Index"))
				end
			end
		elseif lookedAt and carry and Stavby.MATERIALS[carry].makes == lookedAt then
			text = `Work the {materialName(carry)} on a workbench first`
		elseif tooHigh then
			text = "Look lower, clay starts at the bottom"
		elseif canAct and target then
			text = PLACE_VERB[carry] or "Place"
		elseif lookedAt and lookedAt ~= carry then
			text = "Needs: " .. materialName(lookedAt)
		elseif lookedAt and not isNear then
			text = "Get closer"
		elseif canAct then
			text = PLACE_VERB[carry] or "Place"
		end
		if clicked and target and os.clock() >= nextAction then
			clickedAt = nil
			nextAction = os.clock() + (PLACE_SLOWER[carry] or PLACE_INTERVAL) / Vylepseni.placeSpeed(player)
			workAt, workKind = os.clock(), carry
			sent[target] = os.clock()
			target.CanQuery = false
			target.Transparency = 1
			if carry ~= "hlina" and carry ~= "kachle" and carry ~= "drny" and os.clock() - swingStart > SWING_TIME then
				swing(nil)
			end
			dustPoint.WorldPosition = target.Position
			dust.Color = WORK_DUST
			dust:Emit(5)
			placeEvent:FireServer(target:GetAttribute("Id"))
		end
	end

	markCells(digCenter, aimsAtRock, digNormal)
	noMark.Transparency = if badSpot then 0.75 else 1
	if badSpot then
		local position = badSpot.Position + badSpot.Normal * 0.05
		noMark.CFrame = CFrame.lookAlong(position, badSpot.Normal, if math.abs(badSpot.Normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
	end
	if not player:GetAttribute("NaZakladne") then
		pickTool(wanted)
	end
	local mouseFree = inLobby and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	crosshair.Visible = not inLobby
	if mouseFree then
		local mouse, inset = UserInputService:GetMouseLocation(), GuiService:GetGuiInset()
		aimFrame.Position = UDim2.fromOffset(mouse.X - inset.X, mouse.Y - inset.Y + 26)
	else
		aimFrame.Position = UDim2.new(0.5, 0, 0.5, 18)
	end
	aimText.Text = text
	aimText.TextColor3 = if string.sub(text, 1, 8) == "Bag full" then Color3.fromRGB(255, 150, 135) else WHITE
	-- Tečka uprostřed se zvětší, když klik něco udělá.
	local dot = if canAct then 8 else 5
	crosshair.Size = crosshair.Size:Lerp(UDim2.fromOffset(dot, dot), 0.3)
	crosshair.BackgroundTransparency = if canAct then 0 else 0.35
end)
