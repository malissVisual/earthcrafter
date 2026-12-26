-- Zvuk kroků podle povrchu: tráva, kámen, písek, hlína, dřevo. Slyšet jsou i kroky ostatních hráčů poblízku.
-- Zvuky jsou krátké výřezy z nahrávek Pro Sound Effects. Vypínají se v nastavení (Nast_zvuky == 2).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local LOUD = 1 -- celková hlasitost kroků
local REACH = 55 -- dál od kamery už kroky nejsou slyšet
local player = Players.LocalPlayer
local Kameny = require(script:WaitForChild("Kameny")) :: any

-- { nahrávka, začátek výřezu, délka, hlasitost, rychlost, dolní propust v Hz }
local SAMPLES = {
	grass = {
		{ 9114518070, 0.28, 0.2, 0.2, 1.05, 5200 }, { 9114518070, 0.55, 0.2, 0.24, 0.95, 5200 },
		{ 9114518070, 0.94, 0.2, 0.22, 1.1, 5200 }, { 9114518070, 1.18, 0.2, 0.18, 1, 5200 },
	},
	stone = {
		{ 9118683165, 0, 0.16, 0.2, 1.15, 9000 }, { 9118609285, 0, 0.12, 0.14, 0.85, 6000 },
		{ 9118681251, 0, 0.16, 1.3, 1.1, 9000 }, { 9118684997, 0, 0.16, 0.45, 1.25, 9000 },
	},
	sand = {
		{ 9118771547, 0.38, 0.27, 1.1, 0.9, 3600 }, { 9118771547, 0.68, 0.27, 1, 0.95, 3600 },
		{ 9118771547, 0.92, 0.27, 1, 0.85, 3600 }, { 9118771547, 1.2, 0.27, 1.3, 0.9, 3600 },
	},
	dirt = {
		{ 9118686201, 0, 0.24, 1.2, 0.85, 2600 }, { 9118686853, 0, 0.24, 1.2, 0.8, 2600 }, { 9118687440, 0, 0.24, 1.1, 0.85, 2600 },
	},
	wood = {
		{ 9120953373, 0.07, 0.2, 0.3, 0.9, 3500 }, { 9120891869, 0, 0.16, 0.13, 0.7, 2600 }, { 9120891869, 0.88, 0.18, 0.1, 0.65, 2600 },
	},
}
local SURFACE: { [Enum.Material]: string } = {
	[Enum.Material.Grass] = "grass", [Enum.Material.LeafyGrass] = "grass",
	[Enum.Material.Sand] = "sand", [Enum.Material.Salt] = "sand", [Enum.Material.Snow] = "sand",
	[Enum.Material.Ground] = "dirt", [Enum.Material.Mud] = "dirt", [Enum.Material.Fabric] = "dirt", [Enum.Material.Carpet] = "dirt",
	[Enum.Material.Wood] = "wood", [Enum.Material.WoodPlanks] = "wood",
}

local place = Instance.new("Part")
place.Name = "ZvukyKroku"
place.Anchored, place.CanCollide, place.CanQuery, place.CanTouch = true, false, false, false
place.Transparency, place.Size = 1, Vector3.one
place.CFrame = CFrame.new()
place.Parent = workspace

type Voice = { spot: Attachment, audio: AudioPlayer, from: number, length: number, volume: number, speed: number, turn: number }
local voices: { [string]: { Voice } } = {}
for surface, list in SAMPLES do
	voices[surface] = {}
	for _, sample in list do
		local spot = Instance.new("Attachment")
		spot.Name = surface
		spot.Parent = place
		local audio = Instance.new("AudioPlayer")
		audio.Asset = `rbxassetid://{sample[1]}`
		audio.Volume = 0
		audio.Parent = spot
		local filter = Instance.new("AudioFilter")
		filter.FilterType = Enum.AudioFilterType.Lowpass12dB
		filter.Frequency = sample[6]
		filter.Parent = spot
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [7] = 1, [22] = 0.35, [REACH] = 0 })
		emitter.Parent = spot
		for _, pair in { { audio, filter }, { filter, emitter } } :: { any } do
			local wire = Instance.new("Wire")
			wire.SourceInstance, wire.TargetInstance = pair[1], pair[2]
			wire.Parent = spot
		end
		table.insert(voices[surface], { spot = spot, audio = audio, from = sample[2], length = sample[3], volume = sample[4], speed = sample[5], turn = 0 })
	end
end

local last: { [string]: number } = {}
local function step(surface: string, at: Vector3, strength: number)
	if player:GetAttribute("Nast_zvuky") == 2 then
		return
	end
	-- nikdy dvakrát za sebou stejný výřez
	local list = voices[surface]
	local index = math.random(#list)
	if index == last[surface] then
		index = index % #list + 1
	end
	last[surface] = index
	local voice = list[index]
	voice.turn += 1
	local turn = voice.turn
	local audio = voice.audio
	voice.spot.WorldPosition = at
	audio.PlaybackSpeed = voice.speed * (0.93 + math.random() * 0.14)
	audio.TimePosition = voice.from
	audio.Volume = voice.volume * strength * LOUD * (0.85 + math.random() * 0.3)
	audio:Play()
	local time = voice.length / audio.PlaybackSpeed
	task.delay(time * 0.45, function()
		if voice.turn == turn then
			TweenService:Create(audio, TweenInfo.new(time * 0.55), { Volume = 0 }):Play()
			task.wait(time * 0.6)
			if voice.turn == turn then
				audio:Stop()
			end
		end
	end)
end

local function onStones(at: Vector3): boolean
	local row = Kameny.rows[math.floor(at.Z) - Kameny.z + 1]
	local x = math.floor(at.X) - Kameny.x + 1
	return row ~= nil and x >= 1 and row:sub(x, x) == "#"
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function surfaceUnder(root: BasePart): (string?, Vector3)
	local skip: { Instance } = { place }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	for _ = 1, 4 do
		rayParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -7, 0), rayParams)
		if not hit then
			return nil, root.Position
		end
		local part = hit.Instance
		if hit.Material == Enum.Material.Water then
			return nil, hit.Position -- cákání řeší PrirodaClient
		end
		-- neviditelné kvádry jen kvůli kolizi přeskočit, u dílků stavby (Kus) ale materiál sedí
		if part:IsA("Terrain") or part.Transparency < 0.95 or part.Name == "Kus" then
			local surface = SURFACE[hit.Material] or "stone"
			if surface == "grass" and onStones(hit.Position) and part:IsDescendantOf(workspace:FindFirstChild("Lobby") or place) then
				surface = "stone"
			end
			return surface, hit.Position
		end
		table.insert(skip, part)
	end
	return nil, root.Position
end

-- Výchozí zvuk běhu Robloxu (pro všechno stejný) se ztiší.
local function quietDefault(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 20)
	local running = root and root:WaitForChild("Running", 20)
	if running and running:IsA("Sound") then
		running.Volume = 0
		running:GetPropertyChangedSignal("Volume"):Connect(function()
			if running.Volume > 0 then
				running.Volume = 0
			end
		end)
	end
end
local function watch(other: Player)
	other.CharacterAdded:Connect(quietDefault)
	if other.Character then
		task.spawn(quietDefault, other.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, other in Players:GetPlayers() do
	watch(other)
end

local walkers: { [Player]: { way: number, air: number } } = {}
Players.PlayerRemoving:Connect(function(other)
	walkers[other] = nil
end)
RunService.Heartbeat:Connect(function(delta)
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or (root.Position - eye).Magnitude > REACH then
			continue
		end
		local walker = walkers[other]
		if not walker then
			walker = { way = 0, air = 0 }
			walkers[other] = walker
		end
		if humanoid.FloorMaterial == Enum.Material.Air or humanoid.Sit then
			walker.air += delta
			continue
		end
		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local landed = walker.air > 0.25
		walker.air = 0
		if speed < 2 and not landed then
			walker.way = 0.6 -- první krok po rozejití přijde brzy
			continue
		end
		-- way = kolik z jednoho kroku už má za sebou, rychlejší běh má delší kroky
		walker.way += speed * delta / (3 + math.min(speed, 40) * 0.17)
		if walker.way >= 1 or landed then
			walker.way = 0
			local surface, at = surfaceUnder(root)
			if surface then
				step(surface, at, (if landed then 1.4 else math.clamp(0.55 + speed / 40, 0.6, 1.1)))
			end
		end
	end
end)
