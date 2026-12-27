-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Batoh na hlínu: ukazatel, létající hlína, zvuky kopání a stroj, který hlínu vykupuje. Počítá to KopaniServer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local MAX_CHUNKS = 64
local CHUNKS_PER_DIG = 13
local DIG_SOUNDS = { "9114083260", "9114083746" }
local COIN_SOUND = "9113849583"

local player = Players.LocalPlayer
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Mineraly = require(ReplicatedStorage:WaitForChild("Mineraly"))
local Pokladani = require(ReplicatedStorage:WaitForChild("Pokladani")) -- předpovězené pokládání (kopie letí z rukou)
local site = workspace:WaitForChild("Site")
local cells = site:WaitForChild("Cells")
local machine = workspace:WaitForChild("Stroj")
local pad = machine:WaitForChild("Plosina")

-- Zvuky ----------------------------------------------------------------------------
local output = Instance.new("AudioDeviceOutput")
output.Name = "KopaniZvuk"
output.Parent = SoundService
local function newSound(id: string): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = "rbxassetid://" .. id
	audio.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = audio, output
	wire.Parent = audio
	return audio
end
local digSounds = {}
for _, id in DIG_SOUNDS do
	table.insert(digSounds, newSound(id))
	table.insert(digSounds, newSound(id))
end
local coinSound = newSound(COIN_SOUND)
local stoneSound = newSound("122966251252708") -- cvaknutí krumpáče o kámen
local soundIndex = 0
local function play(audio: AudioPlayer, volume: number, speed: number)
	audio.Volume = volume
	audio.PlaybackSpeed = speed
	audio.TimePosition = 0
	audio:Play()
end

-- Létající hlína ---------------------------------------------------------------------
type Chunk = { part: BasePart, start: Vector3, control: Vector3, goal: () -> Vector3, born: number, time: number, size: number, spin: Vector3 }
local flying: { Chunk } = {}
local pool: { BasePart } = {}
local folder = Instance.new("Folder")
folder.Name = "LetajiciHlina"
folder.Parent = workspace

local function throw(from: Vector3, goal: () -> Vector3, color: Color3, material: Enum.Material, time: number, height: number)
	if #flying >= MAX_CHUNKS then
		return
	end
	local part = table.remove(pool)
	if not part then
		part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	end
	part.Color, part.Material = color, material
	part.Parent = folder
	local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2.5
	table.insert(flying, {
		part = part,
		start = from,
		control = from + side + Vector3.new(0, height, 0),
		goal = goal,
		born = os.clock(),
		time = time * (0.85 + math.random() * 0.4),
		size = 0.18 + math.random() * 0.34,
		spin = Vector3.new(math.random(), math.random(), math.random()) * 9,
	})
end

RunService.PreRender:Connect(function(delta)
	for index = #flying, 1, -1 do
		local chunk = flying[index]
		local age = os.clock() - chunk.born
		local t = age / chunk.time
		if t >= 1 then
			chunk.part.Parent = nil
			table.insert(pool, chunk.part)
			table.remove(flying, index)
		else
			local e = t * t * (3 - 2 * t)
			local position = chunk.start:Lerp(chunk.control, e):Lerp(chunk.control:Lerp(chunk.goal(), e), e)
			chunk.part.Size = Vector3.one * chunk.size * (1 - 0.75 * t * t)
			chunk.part.CFrame = CFrame.new(position) * CFrame.Angles(chunk.spin.X * age, chunk.spin.Y * age, chunk.spin.Z * age)
		end
	end
end)

local function myBag(): Vector3
	local camera = workspace.CurrentCamera
	return (camera.CFrame * CFrame.new(0.9, -1.7, -1)).Position
end

local batch: { BasePart } = {}
cells.ChildRemoved:Connect(function(cell)
	if site:GetAttribute("Phase") ~= "Dig" or not cell:IsA("BasePart") then
		return
	end
	table.insert(batch, cell)
	if #batch > 1 then
		return
	end
	task.defer(function()
		local removed = batch
		batch = {}
		local digAt, digTime = player:GetAttribute("DigAt"), player:GetAttribute("DigTime") or 0
		local mine = digAt ~= nil and os.clock() - digTime < 0.8 and (removed[1].Position - digAt).Magnitude < 5
		local hasRock = false
		-- Vykopané kousky se plynule scvrknou, aby nezmizely naráz.
		for index = 1, math.min(#removed, 24) do
			local old = removed[index]
			local ghost = Instance.new("Part")
			ghost.Anchored = true
			ghost.CanCollide, ghost.CanQuery, ghost.CanTouch, ghost.CastShadow = false, false, false, false
			ghost.Size, ghost.CFrame, ghost.Color, ghost.Material = old.Size * 0.97, old.CFrame, old:GetAttribute("Barva") or old.Color, old.Material
			ghost.Parent = folder
			local tween = TweenService:Create(ghost, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 0.05 })
			tween.Completed:Once(function()
				ghost:Destroy()
			end)
			tween:Play()
		end
		for _ = 1, math.min(#removed, CHUNKS_PER_DIG) do
			local removedCell = table.remove(removed, math.random(#removed)) :: BasePart
			local from = removedCell.Position
			hasRock = hasRock or removedCell.Name == "Rock"
			local goal = if mine then myBag else function()
				return from + Vector3.new(0, -1, 0)
			end
			local ore = removedCell:GetAttribute("Ruda")
			throw(from, goal, if ore then Mineraly.LIST[ore].color else removedCell:GetAttribute("Barva") or removedCell.Color, if ore then Enum.Material.SmoothPlastic else removedCell.Material, 0.42, 2.2)
		end
		if mine then
			soundIndex = soundIndex % #digSounds + 1
			play(digSounds[soundIndex], if hasRock then 0.4 else 0.55, (if hasRock then 1.35 else 0.92 + math.random() * 0.2) * (0.4 + 0.6 * (player:GetAttribute("BuffPrace") or 1)))
			if hasRock then
				play(stoneSound, 0.5, 1.7 + math.random() * 0.25)
			end
		end
	end)
end)

-- Položený dílek spadne na místo a cvakne ----------------------------------------------
local placeSounds = { newSound("122966251252708"), newSound("122966251252708"), newSound("122966251252708") }
local placeIndex, lastClick = 0, 0
local DROP = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local QUICK = Enum.EasingStyle.Quad
local OUT = Enum.EasingDirection.Out
-- Hlína: mokrá hrouda, která se roztáhne odspodu do plátu a pak uschne.
local function smearClay(part: BasePart)
	local size, frame, color = part.Size, part.CFrame, part.Color
	local alongX = size.X > size.Z
	part.Size = Vector3.new(size.X * (if alongX then 0.45 else 2.6), 0.5, size.Z * (if alongX then 2.6 else 0.45))
	part.CFrame = frame * CFrame.new(0, 0.25 - size.Y / 2, 0)
	part.Color = color:Lerp(Color3.fromRGB(70, 42, 26), 0.55)
	TweenService:Create(part, TweenInfo.new(0.32, QUICK, OUT), { Size = size, CFrame = frame }):Play()
	TweenService:Create(part, TweenInfo.new(3.5, QUICK, Enum.EasingDirection.In), { Color = color }):Play()
	play(digSounds[math.random(#digSounds)], 0.3, 1.5 + math.random() * 0.3)
end
-- Drn: rozbalí se od kraje a dvakrát se uplácá.
local function unrollTurf(part: BasePart)
	local size, frame = part.Size, part.CFrame
	part.Size = Vector3.new(size.X, size.Y * 1.5, size.Z * 0.15)
	part.CFrame = frame * CFrame.new(0, size.Y * 0.25 + 0.3, -size.Z * 0.42)
	TweenService:Create(part, TweenInfo.new(0.26, QUICK, OUT), { Size = size * Vector3.new(1, 1.35, 1), CFrame = frame * CFrame.new(0, size.Y * 0.175, 0) }):Play()
	play(digSounds[math.random(#digSounds)], 0.3, 1.2)
	task.delay(0.28, function()
		TweenService:Create(part, TweenInfo.new(0.14, Enum.EasingStyle.Back, OUT), { Size = size, CFrame = frame }):Play()
		play(digSounds[math.random(#digSounds)], 0.3, 0.8)
	end)
end
-- Plynulý pohyb podle času. step dostává 0 až 1.
local function animate(length: number, step: (number) -> ())
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local t = math.min(1, (os.clock() - start) / length)
		step(t)
		if t >= 1 then
			connection:Disconnect()
		end
	end)
	step(0)
end
local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- Kolík: hráč ho rukou zapíchne do země, zůstane volně trčet a nakřivo (server, modul Koliky).
-- Zatlouká se kladivem: každá rána (atribut Rany) vyhodí pár hrudek hlíny, zvuk přehraje server.
local STAKE_DROP = 0.2
local STAKE_DIRT = Color3.fromRGB(150, 106, 70)
local function stakeDirt(part: BasePart, count: number)
	local base = part.Position - Vector3.new(0, part.Size.Y / 2 - 0.2, 0)
	for _ = 1, count do
		local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2.4
		throw(base, function()
			return base + side - Vector3.new(0, 0.2, 0)
		end, STAKE_DIRT, Enum.Material.Ground, 0.35, 1)
	end
end
local function hammerStake(part: BasePart)
	task.defer(function()
		local meshes: { [BasePart]: CFrame } = {}
		for _, mesh in part:GetChildren() do
			if mesh:IsA("BasePart") then
				meshes[mesh] = mesh.CFrame
			end
		end
		animate(STAKE_DROP, function(t)
			local height = 1.2 * (1 - t * t)
			for mesh, goal in meshes do
				mesh.CFrame = goal + Vector3.new(0, height, 0)
			end
			if t >= 1 then
				play(placeSounds[1], 0.4, 1.15)
				stakeDirt(part, 2)
			end
		end)
	end)
	part:GetAttributeChangedSignal("Rany"):Connect(function()
		if (part:GetAttribute("Rany") or 0) > 0 then
			stakeDirt(part, 3)
		end
	end)
end

-- Bílá čára obrysu jámy se nakreslí od jednoho konce ke druhému.
local function drawLine(part: BasePart)
	local size, frame = part.Size, part.CFrame
	local alongX = size.X >= size.Z
	local length = if alongX then size.X else size.Z
	part.Transparency = 1
	task.delay(part:GetAttribute("Zpozdeni") or 0, function()
		part.Transparency = 0
		play(placeSounds[1], 0.12, 1.6)
		animate(0.4, function(t)
			local now = math.max(0.05, length * smooth(t))
			local shift = (now - length) / 2
			part.Size = if alongX then Vector3.new(now, size.Y, size.Z) else Vector3.new(size.X, size.Y, now)
			part.CFrame = frame * (if alongX then CFrame.new(shift, 0, 0) else CFrame.new(0, 0, shift))
		end)
	end)
end
local PLACE_ANIMATION = { hlina = smearClay, drny = unrollTurf, koliky = hammerStake }

-- Předpovězené pokládání (ReplicatedStorage.Pokladani): kopie dílku letí z rukou hned po kliku, tady jsou její zvuky a animace.
-- Ťuknutí při dosednutí podle materiálu: zvuky, hlasitost, výška od-do.
local TAPS = {
	wood = { placeSounds, 0.42, 0.78, 0.95 },
	stone = { placeSounds, 0.38, 1.25, 1.45 },
	bamboo = { placeSounds, 0.34, 1.45, 1.65 },
	tile = { placeSounds, 0.3, 1.7, 1.9 },
	soft = { digSounds, 0.26, 1.15, 1.35 },
	fabric = { digSounds, 0.16, 1.75, 1.95 },
}
local TAP_OF = { prkna = "wood", drevo = "wood", vybava = "wood", kamen = "stone", bambus = "bamboo", kachle = "tile", drny = "soft", rostliny = "soft", slama = "soft", hlina = "soft", latka = "fabric" }
local tapIndex = 0
Pokladani.tap = function(material: string)
	if os.clock() - lastClick < 0.05 then
		return
	end
	lastClick = os.clock()
	local tap = TAPS[TAP_OF[material] or "wood"]
	tapIndex += 1
	local sounds = tap[1]
	play(sounds[tapIndex % #sounds + 1], tap[2], (tap[3] + math.random() * (tap[4] - tap[3])) * (0.4 + 0.6 * (player:GetAttribute("BuffKlad") or 1)))
end
Pokladani.special.hlina = function(part: BasePart): number
	smearClay(part)
	return 3.5 -- hlína ještě schne (barva), kopie vydrží do konce
end
Pokladani.special.drny = function(part: BasePart): number
	unrollTurf(part)
	return 0.45
end
for _, name in { "Building", "Marks" } do
	site:WaitForChild(name).ChildAdded:Connect(function(part)
		if part.Name == "Cara" then
			drawLine(part)
			return
		end
		if site:GetAttribute("Phase") ~= "Build" or not part:IsA("BasePart") or (part.Name ~= "Dil" and part.Name ~= "Kus") then
			return
		end
		if Pokladani.arrived(part) then
			return -- můj dílek už přiletěl jako kopie, opravdový se s ní potichu vymění
		end
		if part.Name == "Kus" then
			-- Dílek z plánku: neviditelný kvádr a na něm model, spadnou jen části modelu.
			if part:GetAttribute("Druh") == "pochoden" then
				return -- zapálení pochodní, plamen i praskání dělá OhenClient
			end
			task.defer(function()
				for _, mesh in part:GetChildren() do
					if mesh:IsA("BasePart") and mesh.Name ~= "Kolize" then
						local goal = mesh.CFrame
						mesh.CFrame = goal + Vector3.new(0, 1.3, 0)
						TweenService:Create(mesh, DROP, { CFrame = goal }):Play()
					end
				end
			end)
			if os.clock() - lastClick > 0.05 then
				lastClick = os.clock()
				placeIndex = placeIndex % #placeSounds + 1
				play(placeSounds[placeIndex], 0.45, (0.85 + math.random() * 0.3) * (0.4 + 0.6 * (player:GetAttribute("BuffKlad") or 1)))
			end
			return
		end
		local special = PLACE_ANIMATION[part:GetAttribute("Druh")]
		if special then
			special(part)
			return
		end
		local goal = part.CFrame
		part.CFrame = goal + Vector3.new(0, 1.3, 0)
		TweenService:Create(part, DROP, { CFrame = goal }):Play()
		if os.clock() - lastClick > 0.05 then
			lastClick = os.clock()
			placeIndex = placeIndex % #placeSounds + 1
			play(placeSounds[placeIndex], 0.45, (0.85 + math.random() * 0.3) * (0.4 + 0.6 * (player:GetAttribute("BuffKlad") or 1)))
		end
	end)
end

-- Ukazatel batohu --------------------------------------------------------------------
-- Tlustý ukazatel ve stejném stylu jako XP v MenuClient (přání majitele, tenká čára nebyla vidět).
local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local gui = Instance.new("ScreenGui")
gui.Name = "BatohHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local card = Instance.new("Frame")
card.Name = "Batoh"
card.Size = UDim2.fromOffset(240, 50)
card.BackgroundTransparency = 1
card.Parent = gui
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
local function text(parent: Instance, position: UDim2, size: UDim2, textSize: number, color: Color3, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3, label.TextXAlignment = FONT, textSize, color, align
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.Transparency = 1, Color3.new(0, 0, 0), 0.65
	stroke.Parent = label
	return label
end
local OUTLINE = Color3.fromRGB(52, 36, 26)
local function pill(parent: Instance, position: UDim2, size: UDim2, color: Color3, border: number): Frame
	local frame = Instance.new("Frame")
	frame.Position, frame.Size = position, size
	frame.BackgroundColor3, frame.BorderSizePixel = color, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	if border > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color = border, OUTLINE
		stroke.Parent = frame
	end
	frame.Parent = parent
	return frame
end
;(require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any).earth(pill(card, UDim2.fromOffset(20, 3), UDim2.fromOffset(212, 44), WHITE, 0), "deska") -- společný vzhled UI
local bar = pill(card, UDim2.fromOffset(30, 11), UDim2.fromOffset(190, 28), Color3.fromRGB(30, 18, 11), 0)
local fill = pill(bar, UDim2.new(), UDim2.fromScale(0, 1), WHITE, 0)
local fillColor = Instance.new("UIGradient")
fillColor.Rotation = 90
fillColor.Parent = fill
local DIRT_COLOR = ColorSequence.new(Color3.fromRGB(244, 186, 84), Color3.fromRGB(194, 124, 46))
local FULL_COLOR = ColorSequence.new(Color3.fromRGB(255, 128, 96), Color3.fromRGB(214, 58, 46))
local amountText = text(bar, UDim2.fromOffset(24, 0), UDim2.new(1, -30, 1, 0), 17, WHITE, Enum.TextXAlignment.Center)
amountText.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
amountText.UIStroke.Thickness, amountText.UIStroke.Color, amountText.UIStroke.Transparency = 2, OUTLINE, 0
amountText.ZIndex = 2
local badge = pill(card, UDim2.fromOffset(11, 2), UDim2.fromOffset(46, 46), Color3.fromRGB(250, 241, 220), 2)
badge.ZIndex = 3
local bagIcon = Instance.new("ImageLabel")
bagIcon.AnchorPoint, bagIcon.Position, bagIcon.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86)
bagIcon.BackgroundTransparency = 1
bagIcon.ZIndex = 4
bagIcon.Parent = badge
require(ReplicatedStorage:WaitForChild("Ikony")).apply(bagIcon, "bag")

-- Plný batoh: okraje obrazovky jemně zčervenají (přání majitele). Při naplnění bliknou víc, pak jen klidně dýchají.
local edgeGui = Instance.new("ScreenGui")
edgeGui.Name = "PlnyBatoh"
edgeGui.ResetOnSpawn = false
edgeGui.IgnoreGuiInset = true
edgeGui.DisplayOrder = -5
edgeGui.Enabled = false
edgeGui.Parent = player.PlayerGui
local edges: { Frame } = {}
for _, side in { { 0, 0, 0.13, 1, 0 }, { 1, 0, 0.13, 1, 180 }, { 0, 0, 1, 0.13, 90 }, { 0, 1, 1, 0.13, 270 } } do
	local edge = Instance.new("Frame")
	edge.AnchorPoint = Vector2.new(side[1], side[2])
	edge.Position, edge.Size = UDim2.fromScale(side[1], side[2]), UDim2.fromScale(side[3], side[4])
	edge.BackgroundColor3, edge.BorderSizePixel = Color3.fromRGB(226, 44, 36), 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = side[5]
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.35, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = edge
	edge.Parent = edgeGui
	table.insert(edges, edge)
end
local edgeShown, fullSince = 0, nil :: number?
local function showEdges(full: boolean, delta: number)
	fullSince = if full then fullSince or os.clock() else nil
	local wanted = 0
	if fullSince then
		local age = os.clock() - fullSince
		wanted = 0.42 + 0.1 * math.sin(age * 3) + 0.4 * math.max(0, 1 - age / 0.7)
	end
	edgeShown += (wanted - edgeShown) * math.min(1, delta * 9)
	edgeGui.Enabled = edgeShown > 0.01
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - edgeShown
	end
end

-- Cesta ke stroji, když je batoh plný.
local from, to = Instance.new("Attachment"), Instance.new("Attachment")
from.Parent, to.Parent = workspace.Terrain, workspace.Terrain
local guide = Instance.new("Beam")
guide.Attachment0, guide.Attachment1 = from, to
guide.Width0, guide.Width1 = 0.5, 1.2
guide.FaceCamera = true
guide.LightEmission = 0.6
guide.LightInfluence = 0
guide.Color = ColorSequence.new(WHITE)
guide.Transparency = NumberSequence.new(0.7, 0.45)
guide.Enabled = false
guide.Parent = workspace.Terrain

local shown = 0
RunService.PreRender:Connect(function(delta)
	local dirt = player:GetAttribute("Dirt") or 0
	local size = Vylepseni.value(player, "batoh")
	local full = dirt >= size
	shown += (dirt / size - shown) * math.min(1, delta * 12)
	showEdges(full and site:GetAttribute("Phase") == "Dig", delta)
	card.Visible = (site:GetAttribute("Phase") == "Dig" and not player:GetAttribute("VLobby")) or (dirt > 0 and site:GetAttribute("Building") == "campfire") -- v tutoriálu se učí batoh vyprázdnit, jinde se zbytek prodá sám
	local hud = player.PlayerGui:FindFirstChild("CistyHud")
	local zoom = hud and hud:GetAttribute("Meritko") or 1
	cardScale.Scale = zoom
	-- vpravo dole, hned nad nástrojem v ruce (skupina Drzim v HudClient)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	card.AnchorPoint = Vector2.new(1, 1)
	card.Position = UDim2.new(1, -4, 1, -(hud and hud:GetAttribute("Dole") or 18) - (if touch then 78 else 90) * zoom)
	amountText.Text = if full then "BAG FULL!" else `{dirt} / {size}`
	fillColor.Color = if full then FULL_COLOR else DIRT_COLOR
	fill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)
	fill.Visible = shown > 0.04
	fill.BackgroundTransparency = if full then 0.25 + 0.25 * math.sin(os.clock() * 6) else 0

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	guide.Enabled = full and root ~= nil
	if guide.Enabled then
		from.WorldPosition = root.Position - Vector3.new(0, 1.8, 0) + workspace.CurrentCamera.CFrame.LookVector * Vector3.new(2, 0, 2)
		to.WorldPosition = pad.Position + Vector3.new(0, 1, 0)
	end
end)

-- Stroj -----------------------------------------------------------------------------
-- Kola do sebe zapadají: Kolo1 má 12 zubů, Kolo2 8, proto se točí proti sobě v poměru 2 : 3.
local wheels = {}
for name, ratio in { Kolo1 = 1, Kolo2 = -1.5 } do
	local part = machine:WaitForChild(name)
	table.insert(wheels, { part = part, frame = part.CFrame, ratio = ratio })
end
local heap = machine:WaitForChild("Hlina")
local heapFrame, heapLow = heap.CFrame, 1
local light = machine:WaitForChild("Svetlo")
local angle, speed, nextCoin, lastDirt = 0, 0, 0, 0
RunService.PreRender:Connect(function(delta)
	local selling = machine:GetAttribute("Selling") == true
	speed += ((if selling then 9 else 0.6) - speed) * math.min(1, delta * 5)
	angle += speed * delta
	for _, wheel in wheels do
		wheel.part.CFrame = wheel.frame * CFrame.Angles(0, 0, angle * wheel.ratio)
	end
	-- Hromada v násypce se při prodeji zvedne a třese, pak zase klesne.
	heapLow += ((if selling then 0 else 1) - heapLow) * math.min(1, delta * 4)
	heap.CFrame = heapFrame * CFrame.new(0, -heapLow + (1 - heapLow) * 0.08 * math.sin(os.clock() * 40), 0)
	light.Color = if selling then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(120, 220, 90)

	-- Při prodeji jen cinknou mince. Kostky hlíny do stroje schválně nelétají (přání majitele).
	local dirt = player:GetAttribute("Dirt") or 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if dirt < lastDirt and root and (root.Position - pad.Position).Magnitude < 14 and os.clock() >= nextCoin then
		nextCoin = os.clock() + 1.2
		play(coinSound, 0.6, 1.15)
	end
	lastDirt = dirt
end)

