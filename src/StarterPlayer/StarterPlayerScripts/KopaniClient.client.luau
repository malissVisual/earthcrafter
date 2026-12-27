-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Tabule v lobby, kopání, nošení materiálu, míření a nástroj, který se bere sám podle toho, co hráč dělá.
-- Texty na obrazovce (úkol, šipka, co držím) kreslí HudClient. Všechno je bílé, bez pozadí.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DIG_REACH = 12
local ACTION_INTERVAL = 0.28
local PLACE_INTERVAL = 0.09 -- nejkratší pauza mezi dvěma dílky
local CLICK_MEMORY = 0.4 -- rychlý klik během pokládání se neztratí, položí se hned potom
local PLACE_SLOWER = { hlina = 0.13, drny = 0.24, koliky = 0.42, latka = 0.25, slama = 0.16 }
local PLACE_VERB = { hlina = "Smear the clay from the bottom up", drny = "Lay the turf", koliky = "Push the stake into the ground", pochoden = "Light the fire" }
local STAKE_DIRT = Color3.fromRGB(150, 106, 70)

local player = Players.LocalPlayer
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Kousky = require(ReplicatedStorage:WaitForChild("Kousky"))
local Pokladani = require(ReplicatedStorage:WaitForChild("Pokladani")) -- předpovězené pokládání: dílek letí z rukou hned po kliku
local site = workspace:WaitForChild("Site")
local cells = site:WaitForChild("Cells")
local ghosts = site:WaitForChild("Ghosts")
local digEvent = ReplicatedStorage:WaitForChild("DigEvent")
local placeEvent = ReplicatedStorage:WaitForChild("PlaceEvent")
local useEvent = ReplicatedStorage:WaitForChild("UseEvent")
local workEvent = ReplicatedStorage:WaitForChild("WorkEvent")
local waterEvent = ReplicatedStorage:WaitForChild("WaterEvent")
local toolEvent = ReplicatedStorage:WaitForChild("ToolEvent")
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

local function materialName(id: string?): string
	local def = id and Stavby.MATERIALS[id]
	return if def then def.name else ""
end

local lookedAt: string? = nil -- materiál obrysu, na který hráč míří
local atBench = false -- hráč míří na pracovní stůl
local useKind: string? = nil -- druh věci, na kterou teď jde kliknout
local hammerAim = false -- míří na volný kolík (zatlouká se kladivem, i s kolíky v ruce)

local function refresh()
	local phase = site:GetAttribute("Phase")
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	touchButton.Visible = touch and not player:GetAttribute("VLobby") and (phase == "Dig" or phase == "Build" or phase == "Water")
	-- Na tabletu je skok od Robloxu větší, tlačítko je vedle něj.
	touchButton.Position = if math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) > 500 then UDim2.new(1, -190, 1, -90) else UDim2.new(1, -130, 1, -40)
	touchButton.Text = if useKind == "studna" then "FILL" elseif useKind and useKind ~= "stul" then "TAKE" elseif useKind then "USE" elseif phase == "Dig" then "DIG" elseif phase == "Water" then "POUR" elseif hammerAim then "HAMMER" elseif atBench then "WORK" else "PLACE"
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
	if player:GetAttribute("Carry") then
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
	if player:GetAttribute("Carry") then
		return
	end
	local missed = player:GetAttribute("Tool") ~= chosen and now - sentToolAt > 0.6
	if chosen ~= sentTool or missed then
		sentTool, sentToolAt = chosen, now
		toolEvent:FireServer(chosen or "") -- "" = jen schovat nástroj, nil by odložilo i materiál
	end
end

-- Pravý klik: položit materiál na zem (Q dělá totéž)
local dropAction = ReplicatedStorage.Inputs.PlayContext:WaitForChild("VolneRuce")
local rightClick = Instance.new("InputBinding")
rightClick.Name = "PravyKlik"
rightClick.KeyCode = Enum.KeyCode.MouseRightButton
rightClick.Parent = dropAction
dropAction.Pressed:Connect(function()
	if player:GetAttribute("Carry") then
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
	-- kosa jede nízko nad zemí zprava doleva
	kosa = { rest = pose(1.5, -1.5, -1.9, -6, -24, -4), { 0.12, pose(1.7, -1.5, -1.9, -8, -40, -8) }, { 0.55, pose(0.5, -1.55, -2.1, -10, 44, 6) }, { 1, pose(1.5, -1.5, -1.9, -6, -24, -4) } },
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
-- Prázdné ruce: pravá je ve view, levá v heldView.
local HAND_REST = Vector3.new(1.35, -1.5, -1.8)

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
local TWO_HANDS = { kosa = -0.95, lopata = -0.85, krumpac = -1, sekera = -0.9 } -- kde nástroj drží levá ruka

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
		local piece = viewPart(model, def.size * scale, at * places[i], def.color, def.material)
		Kousky.dress(piece, carry)
		Pokladani.handTop = piece -- z horního kousku vyletí další pokládaný dílek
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
	local count = Pokladani.shown(player:GetAttribute("CarryCount") or 0) -- bez dílků, které už letí na místo
	if not carry then
		roomFor = nil
	end
	local toolName = if shovel then (if handTool() == "krumpac" then "krumpac" else nil) else toolInHand(carry)
	-- Nese materiál, ke kterému má nástroj: nástroj v pravé, materiál v levé.
	local placeTool = carry and not shovel and (Stavby.MATERIALS[carry].placeTool or (carry == "koliky" and hammerAim and "kladivo"))
	local workTool = placeTool or nil -- s kolíky v ruce se na volný kolík vezme kladivo do druhé ruky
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
		if player:GetAttribute("DrziPochoden") then
			viewBorn, raise = os.clock(), CFrame.new(0, -12, 0) -- pochodeň drží ruka z OhenClient, tyhle ruce se pak vrátí zdola
		end
		if bare and heldView then
			-- Prázdné ruce se při běhu střídají.
			local rest = HAND_REST
			local pump = math.sin(motion.walk) * math.min(motion.speed, 1.2)
			for side, hand in { [1] = view, [-1] = heldView } do
				local swingBy = pump * side
				local reach = if side == 1 then push else 0
				hand:PivotTo(camera.CFrame * raise * sway
					* CFrame.new(rest.X * side - 0.12 * swingBy * side, rest.Y + 0.22 * swingBy + 0.25 * reach, rest.Z - 0.5 * swingBy - 0.9 * reach)
					* CFrame.Angles(math.rad(12 + 14 * swingBy), math.rad(side * 10), 0))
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

-- Odkud a kam hráč míří. V lobby je myš volná, míří se kurzorem (přes tlačítka na obrazovce ne).
local function aimLine(): (Vector3?, Vector3)
	local camera = workspace.CurrentCamera
	if inLobby and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		for _, object in player.PlayerGui:GetGuiObjectsAtPosition(mouse.X - inset.X, mouse.Y - inset.Y) do
			if object:IsA("GuiButton") then
				return nil, Vector3.zAxis
			end
		end
		local through = camera:ViewportPointToRay(mouse.X, mouse.Y)
		return through.Origin, through.Direction
	end
	return camera.CFrame.Position, camera.CFrame.LookVector
end
local function ray(length: number, params: RaycastParams): RaycastResult?
	local from, way = aimLine()
	return if from then workspace:Raycast(from, way * (length + (if inLobby then 24 else 0)), params) else nil
end

-- Pomoc s mířením na obrysy: tenký bambus se paprskem trefuje těžko, stačí proto mířit kousek vedle (přání majitele).
-- Přesný zásah má vždycky přednost, jinak se vezme obrys nejblíž zaměřovači. Skrz to, co už stojí, pomoc nefunguje.
local AIM_HELP = math.tan(math.rad(4.5)) -- jak daleko vedle, při držení tlačítka polovina
local function aimGhost(length: number, help: number): any
	local exact = ray(length, onlyGhosts)
	local from, way = aimLine()
	if not from then
		return nil
	end
	way = way.Unit
	if exact then
		-- Kytky a keře se překrývají. Když je za prvním obrysem hned další a míří se víc doprostřed něj, platí ten.
		local first = exact.Instance
		local ghost = first.Parent
		if ghost and ghost:GetAttribute("Material") == "rostliny" then
			local function aside(part: BasePart): number
				local to = part.Position - from
				return (to - way * to:Dot(way)).Magnitude / part.Size.Magnitude
			end
			first.CanQuery = false
			local second = ray(length, onlyGhosts)
			first.CanQuery = true
			if second and second.Distance - exact.Distance < first.Size.Magnitude and aside(second.Instance) < aside(first) then
				return second
			end
		end
		return exact
	end
	for _, radius in { 0.4, 0.9, 1.6, 2.4 } do
		local hit = workspace:Spherecast(from, radius, way * length, onlyGhosts)
		if hit then
			local to = hit.Position - from
			local along = to:Dot(way)
			if along > 0 and (to - way * along).Magnitude <= math.max(0.6, along * help) then
				local wall = workspace:Raycast(from, to, excludeSelf)
				if not wall or wall.Instance == hit.Instance or wall.Distance > to.Magnitude - 1 then
					return hit
				end
			end
		end
	end
	-- hráč stojí přímo v obrysu, paprsek ho zevnitř nevidí
	local inside = OverlapParams.new()
	inside.FilterType = Enum.RaycastFilterType.Include
	inside.FilterDescendantsInstances = { ghosts }
	local around = workspace:GetPartBoundsInRadius(from, 0.1, inside)[1]
	return if around then { Instance = around, Position = from, Distance = 0 } else nil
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
	local radius = Vylepseni.digRadius(player, isRock)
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
		elseif os.clock() - at > 4 then
			sent[part] = nil -- server ho nevzal, zase se ukáže (obvykle dřív, Pokladani onRefused)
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
				-- Dílek s modelem ukazuje jeho tvar (Pristi.shape na serveru), kvádr kolem je jen na míření a vidět není.
				local shapes = part:GetChildren()
				for _, shown in if #shapes > 0 then shapes else { part } do
					if shown.Transparency ~= transparency then
						shown.Transparency = transparency
					end
					if shown.Color ~= color then
						shown.Color = color
					end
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

-- Kdo po prvním dílku drží tlačítko dál, pokládá další obrysy, přes které přejede zaměřovačem.
-- Pokládá se jen to, na co hráč opravdu míří. Nic se nestaví samo (přání majitele).
local HOLD_INTERVAL = 0.16
local holding = false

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
	-- Stejný výpočet jako na serveru. Nový žebřík se staví, jen když se změní výška.
	local notWall: { Instance } = { ladders, site:WaitForChild("Ghosts"), ladderGhost :: any }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(notWall, other.Character)
		end
	end
	local goal, height = Stavby.ladderFrame(spot, site:GetAttribute("Jama"), notWall)
	if not ladderGhost or ladderHeight ~= height then
		if ladderGhost then
			ladderGhost:Destroy()
		end
		local fresh = Stavby.ladder(spot, site:GetAttribute("Jama"), notWall)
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

-- Všechno na klik ------------------------------------------------------------------
-- Věci se štítkem "Klik" přihlašuje server (modul Klikani). Tady se najde ta, na kterou hráč míří,
-- a řekne se, co s ní klik udělá. Míří se na krabici kolem věci, trefit se je proto snadné.
local USE_PAD = Vector3.one * 0.3
type Use = { part: BasePart, kind: string, far: number, at: Vector3 } -- at = zásah v souřadnicích věci

local function hitBox(from: Vector3, way: Vector3, half: Vector3): number?
	local near, far = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local o, d, h = (from :: any)[axis], (way :: any)[axis], (half :: any)[axis]
		if math.abs(d) < 1e-6 then
			if math.abs(o) > h then
				return nil
			end
		else
			local a, b = (-h - o) / d, (h - o) / d
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
		end
	end
	return if near > 0 and near <= far then near else nil
end

local function findUse(character: Model?): Use?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from, way = aimLine()
	if not root or not from or shop.Visible then
		return nil
	end
	local wall = workspace:Raycast(from, way * 60, excludeSelf)
	local limit = if wall then wall.Distance + 0.4 else 60
	local best: Use? = nil
	for _, part in CollectionService:GetTagged("Klik") do
		if not part:IsA("BasePart") or not part:IsDescendantOf(workspace) then
			continue
		end
		local box: CFrame = part.CFrame * part:GetAttribute("KlikStred")
		local half: Vector3 = part:GetAttribute("KlikVelikost") / 2
		local stand = box:PointToObjectSpace(root.Position)
		if (stand - stand:Max(-half):Min(half)).Magnitude > part:GetAttribute("KlikDosah") then
			continue
		end
		local far = hitBox(box:PointToObjectSpace(from), box:VectorToObjectSpace(way), half + USE_PAD)
		if far and far <= limit then
			limit = far
			best = { part = part, kind = part:GetAttribute("Klik"), far = far, at = part.CFrame:PointToObjectSpace(from + way * far) }
		end
	end
	return best
end

local FULL_HANDS = "Your hands are full"
local function handsFull(material: string): boolean
	return (player:GetAttribute("CarryCount") or 0) >= Vylepseni.value(player, "ruce") * (Stavby.MATERIALS[material].bulk or 1)
end

-- Vrátí text pod zaměřovač a co poslat serveru (nil = klik nic neudělá).
local function offer(use: Use, phase: string?): (string, string?)
	local part, kind = use.part, use.kind
	local carry: string? = player:GetAttribute("Carry")
	if kind == "studna" then
		if phase ~= "Water" or player:GetAttribute("Voda") then
			return "", nil
		end
		return "Fill the bucket", "use"
	elseif kind == "stojan" or kind == "zebrik" then
		if (phase ~= "Dig" and phase ~= "Build") or not site:GetAttribute("Zebriky") or carry then
			return "", nil
		end
		return if kind == "stojan" then "Take a ladder" else "Pick up the ladder", "use"
	elseif kind == "zeme" then
		local material: string = part:GetAttribute("Material")
		if carry == material and (material == "zebrik" or handsFull(material)) then
			return FULL_HANDS, nil
		end
		return `Pick up the {materialName(material)}`, "use"
	elseif phase ~= "Build" then
		return "", nil
	elseif kind == "hromada" then
		local pile = part.Parent :: Instance
		local raw = Stavby.rawOf(pile.Name)
		if not pile:GetAttribute("Needed") or (raw ~= pile.Name and carry == pile.Name) then
			return "", nil
		elseif carry == raw and handsFull(raw) then
			return FULL_HANDS, nil
		end
		return `Take the {materialName(raw)}`, "use"
	elseif kind == "stul" then
		local bench = part.Parent :: Instance
		local onBench: string? = bench:GetAttribute("Material")
		if carry and Stavby.MATERIALS[carry].makes and (onBench == nil or onBench == carry) then
			return `Put the {materialName(carry)} on the workbench`, "use"
		elseif onBench and not Stavby.MATERIALS[onBench].makes then
			if carry and carry ~= onBench then
				return FULL_HANDS, nil
			end
			return `Take the {materialName(onBench)}`, "use"
		end
	end
	return "", nil
end

-- Tenký bílý obrys věci, na kterou jde kliknout.
local useOutline = Instance.new("Highlight")
useOutline.Name = "NaKlik"
useOutline.FillColor, useOutline.OutlineColor = WHITE, WHITE
useOutline.FillTransparency, useOutline.OutlineTransparency = 0.92, 0.2
useOutline.DepthMode = Enum.HighlightDepthMode.Occluded
useOutline.Enabled = false
useOutline.Parent = gui

RunService.Heartbeat:Connect(function()
	local phase = site:GetAttribute("Phase")
	updateTool()
	local character = player.Character
	excludeSelf.FilterDescendantsInstances = { character, ladders } -- přes žebřík se dá kopat
	local lighting = player:GetAttribute("DrziPochoden") == true -- zapaluje oheň (OhenClient), nic jiného dělat nemůže
	if lighting then
		clickedAt, holding, nextAction = nil, false, math.max(nextAction, os.clock() + 0.15)
	end
	local ready = action:GetState() and os.clock() >= nextAction and not shop.Visible
	local canAct = false
	local digCenter: Vector3? = nil
	local digNormal: Vector3? = nil
	local badSpot: RaycastResult? = nil
	local text = ""
	local wanted: string? = nil -- nástroj, který se teď hodí
	lookedAt = nil
	atBench = false
	hammerAim = false
	local use = if inLobby then nil else findUse(character)
	local useText, useWhat = "", nil :: string?
	if use then
		useText, useWhat = offer(use, phase)
	end
	-- Klik na věc: jen nové stisknutí, držení tlačítka nic nebere pořád dokola.
	local function tryUse(): boolean
		if not use or not useWhat then
			return false
		end
		text, canAct = useText, true
		if clickedAt and os.clock() - clickedAt < CLICK_MEMORY and os.clock() >= nextAction then
			clickedAt, nextAction = nil, os.clock() + 0.3
			useEvent:FireServer(use.part, useWhat)
			swing(nil)
		end
		return true
	end
	local usable = false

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

	if inLobby then
		clickedAt = nil
	elseif holdsLadder then
		aimsAtRock = false
	elseif phase == "Dig" and site:GetAttribute("DigStage") == "Grass" then
		-- Sekání: bere se místo v půlce výšky trávy, kam hráč míří, nejdál 10 před ním.
		wanted, aimsAtRock = "kosa", false
		local grass, pit = site:FindFirstChild("Trava"), site:GetAttribute("Jama") :: CFrame?
		local from, way = aimLine()
		local point: Vector3? = nil
		if grass and pit and from and way.Y < 0.35 then
			local drop = from.Y - pit.Position.Y - 0.8
			local far = if way.Y < -0.01 and drop > 0 then math.min(drop / -way.Y, 10) else 10
			local at = from + way * far
			at = Vector3.new(at.X, pit.Position.Y + 0.8, at.Z)
			for _, patch in grass:GetChildren() do
				if (((patch :: BasePart).Position - at) * Vector3.new(1, 0, 1)).Magnitude <= (grass:GetAttribute("Dosah") or 3) then
					point = at
					break
				end
			end
		end
		canAct = point ~= nil
		if tryUse() then
			usable, canAct = true, false
			text = useText
		elseif point then
			text = "Cut the grass"
		elseif grass and #grass:GetChildren() > 0 then
			text = "Get closer to the tall grass"
		end
		if ready and not usable and handTool() == "kosa" then
			clickedAt = nil
			nextAction = os.clock() + ACTION_INTERVAL * 1.3 / Vylepseni.workSpeed(player)
			swing(character and character:FindFirstChild("Naradi"))
			if point then
				digEffect(point, false, Color3.fromRGB(112, 164, 70))
				digEvent:FireServer(point)
			end
		end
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
		-- Přes postavený žebřík se kope dál, zvedne se jen tam, kde za ním není co kopat.
		if use and useWhat and not (use.kind == "zebrik" and isCell and isNear) and tryUse() then
			usable, canAct = true, false
		end
		aimsAtRock = isRock and not wrongTool
		if usable then
			text = useText
		elseif bagFull then
			text = "Bag full! Empty it at the machine"
		elseif wrongPart and isNear then
			badSpot = result
			text = "Dig the blue ground first"
		elseif result and canAct then
			digCenter, digNormal = result.Position - result.Normal * 0.6, result.Normal
		elseif isCell and not isNear then
			text = "Get closer"
		elseif result and isNear and not isCell and result.Instance:IsDescendantOf(site) then
			badSpot = result
			text = "Can't dig here"
		end
		local shovel = character and character:FindFirstChild("Lopata")
		if ready and shovel and not bagFull and not usable then
			clickedAt = nil
			nextAction = os.clock() + ACTION_INTERVAL / Vylepseni.workSpeed(player)
			swing(shovel)
			if result and digCenter then
				digEffect(result.Position + result.Normal * 0.2, isRock, result.Instance:GetAttribute("Barva") or result.Instance.Color)
				if player:GetAttribute("BuffSilny") then
					digEffect(result.Position + result.Normal * 0.5, isRock, result.Instance:GetAttribute("Barva") or result.Instance.Color)
				end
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
		else
			usable = tryUse()
		end
	elseif phase == "Build" then
		local carry = player:GetAttribute("Carry")
		local building = Stavby.LIST[site:GetAttribute("Building") or ""]
		local tall = building ~= nil and building.plan and (site:GetAttribute("Step") or 1) > 1 -- velké stavby jdou skládat i vysoko nad hlavou
		local far = if tall then 90 else LOOK_LENGTH
		-- Kdo míří na věc, se kterou jde něco udělat (hromada, stůl), tomu pomoc nic nepodstrčí.
		local result = if use and useWhat then ray(far, onlyGhosts) else aimGhost(far, if holding then AIM_HELP / 2 else AIM_HELP)
		local ghost = result and result.Instance.Parent
		-- Obrys, který je blíž než věc na kliknutí, má přednost.
		local thing = if use and not (result and result.Distance < use.far) then use else nil
		local bench = if thing and thing.kind == "stul" then thing.part.Parent else nil
		local stake = if thing and thing.kind == "zatlouct" then thing.part else nil -- volný kolík (server, modul Koliky)
		hammerAim = stake ~= nil and (carry == nil or carry == "koliky")
		if thing and (bench or stake or useWhat) then
			result, ghost = nil, nil
			atBench = bench ~= nil
		end
		local isNear = result ~= nil and result.Distance <= Vylepseni.value(player, "dosah")
		if tall and result then
			local away = (result.Position - workspace.CurrentCamera.CFrame.Position) * Vector3.new(1, 0, 1)
			isNear = away.Magnitude <= Vylepseni.value(player, "dosah") + 8
		end
		lookedAt = ghost and ghost:GetAttribute("Material")
		canAct = carry ~= nil and lookedAt == carry and isNear
		local target: BasePart? = if canAct and result then result.Instance :: BasePart else nil
		if not carry or shop.Visible or not action:GetState() then
			holding = false
		end
		if holding and target and result then
			-- Skrz to, co už stojí, se při držení nepokládá.
			local origin = workspace.CurrentCamera.CFrame.Position
			local wall = workspace:Raycast(origin, result.Position - origin, excludeSelf)
			if wall and wall.Instance ~= target and wall.Distance < result.Distance - 0.3 then
				target, canAct = nil, false
			end
		end
		local lowest = if target and carry == "hlina" then lowestPart(target, carry) else target
		local tooHigh = lowest ~= target
		tintGhosts(carry, lowest or (result and result.Instance)) -- u hlíny se rozsvítí plát, kterým se má začít
		if tooHigh then
			target, canAct = nil, false
		end
		-- Při držení jde ven jeden dílek za druhým ve stejném rytmu. Obrys, přes který zaměřovač přejel během pauzy,
		-- se zapamatuje (nejvýš jeden) a položí se hned, jak pauza skončí. Nic se nepřeskočí a nic nejde dvakrát naraz.
		local queued = Pokladani.queued
		if not holding or (queued and (not queued.Parent or sent[queued] or queued.Parent:GetAttribute("Material") ~= carry)) then
			Pokladani.queued, queued = nil, nil
		end
		if holding and target and os.clock() < nextAction and not queued and not sent[target] then
			Pokladani.queued = target
		elseif holding and queued and os.clock() >= nextAction then
			Pokladani.queued, target, canAct = nil, queued, true
		end
		local clicked = holding or (clickedAt ~= nil and os.clock() - clickedAt < CLICK_MEMORY and not shop.Visible)
		if thing and tryUse() then
			usable, clicked, target = true, false, nil
		elseif not target then
			clicked, clickedAt = false, nil -- klik vedle se nepamatuje
		end
		local raw = bench and bench:GetAttribute("Material")
		if raw and Stavby.MATERIALS[raw].makes and not carry then
			wanted = Stavby.MATERIALS[raw].tool
		end
		if stake and not carry then
			wanted = "kladivo"
		end
		if usable then
			text = useText
		elseif stake and thing then
			if not hammerAim then
				text = FULL_HANDS
			elseif thing.far > Vylepseni.value(player, "dosah") then
				text = "Get closer"
			elseif not carry and handTool() ~= "kladivo" then
				text = "" -- kladivo se právě bere do ruky
			else
				canAct = true
				text = "Hammer in"
				if ready then
					clickedAt = nil
					nextAction = os.clock() + ACTION_INTERVAL * 1.4 / Vylepseni.workSpeed(player)
					swing(character and character:FindFirstChild("Naradi"))
					digEffect(stake.Position - Vector3.new(0, stake.Size.Y / 2 - 0.2, 0), false, STAKE_DIRT)
					useEvent:FireServer(stake, "use")
				end
			end
		elseif bench and thing then
			local onBench = bench:GetAttribute("Material")
			local def = onBench and Stavby.MATERIALS[onBench]
			if not def then
				text = "Workbench"
			elseif not def.makes or carry then
				text = FULL_HANDS
			elseif handTool() ~= def.tool then
				text = "" -- nástroj se právě bere do ruky
			else
				canAct = true
				text = `{bench:GetAttribute("Hits")} / {bench:GetAttribute("Need")}`
				if ready then
					nextAction = os.clock() + ACTION_INTERVAL / Vylepseni.workSpeed(player)
					swing(character and character:FindFirstChild("Naradi"))
					dustPoint.WorldPosition = thing.part.CFrame:PointToWorldSpace(thing.at)
					dust.Color = WORK_DUST
					dust:Emit(12)
					workEvent:FireServer(bench:GetAttribute("Index"))
				end
			end
		elseif thing and not result and useText ~= "" then
			text = useText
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
			local pause = (PLACE_SLOWER[carry] or PLACE_INTERVAL) / Vylepseni.placeSpeed(player)
			local gap = if holding then math.max(pause, HOLD_INTERVAL / (0.65 + 0.35 * Vylepseni.placeSpeed(player))) else pause
			-- Stejný rytmus při držení: další dílek přesně o pauzu po minulém, ne až o snímek později.
			nextAction = if holding and os.clock() - nextAction < gap * 0.5 then nextAction + gap else os.clock() + gap
			workAt, workKind = os.clock(), carry
			sent[target] = os.clock()
			holding = true
			target.CanQuery = false
			target.Transparency = 1
			if carry ~= "hlina" and carry ~= "kachle" and carry ~= "drny" and os.clock() - swingStart > SWING_TIME then
				swing(nil)
			end
			if Pokladani.NO_COPY[carry] then
				dustPoint.WorldPosition = target.Position
				dust.Color = WORK_DUST
				dust:Emit(5)
			end
			-- Kopie dílku hned letí z rukou na místo, server rozhodne potom (ReplicatedStorage.Pokladani).
			local placed = target
			Pokladani.predict(placed, carry, function()
				sent[placed] = nil -- server dílek nevzal, obrys se zase ukáže
			end)
			placeEvent:FireServer(target:GetAttribute("Id"))
			if carry == "pochoden" then
				holding, nextAction = false, os.clock() + 1 -- než server odpoví a OhenClient začne zapalovat
			end
		end
	end

	useKind = if usable and use then use.kind else nil
	useOutline.Adornee = if usable and use then use.part:FindFirstAncestorOfClass("Model") else nil
	useOutline.Enabled = usable
	canAct = (canAct or usable) and not lighting
	markCells(digCenter, aimsAtRock, digNormal)
	noMark.Transparency = if badSpot then 0.75 else 1
	if badSpot then
		local position = badSpot.Position + badSpot.Normal * 0.05
		noMark.CFrame = CFrame.lookAlong(position, badSpot.Normal, if math.abs(badSpot.Normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
	end
	if not player:GetAttribute("NaZakladne") and not lighting then
		pickTool(wanted)
	end
	local mouseFree = inLobby and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	crosshair.Visible = not inLobby and not lighting
	if mouseFree then
		local mouse, inset = UserInputService:GetMouseLocation(), GuiService:GetGuiInset()
		aimFrame.Position = UDim2.fromOffset(mouse.X - inset.X, mouse.Y - inset.Y + 26)
	else
		aimFrame.Position = UDim2.new(0.5, 0, 0.5, 18)
	end
	aimText.Text = if lighting then "" else text
	aimText.TextColor3 = if string.sub(text, 1, 8) == "Bag full" then Color3.fromRGB(255, 150, 135) else WHITE
	-- Tečka uprostřed se zvětší, když klik něco udělá.
	local dot = if canAct then 8 else 5
	crosshair.Size = crosshair.Size:Lerp(UDim2.fromOffset(dot, dot), 0.3)
	crosshair.BackgroundTransparency = if canAct then 0 else 0.35
end)
