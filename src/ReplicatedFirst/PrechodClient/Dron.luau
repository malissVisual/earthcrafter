-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Uvítání po připojení: jeden plynulý let bez střihů. Kamera začne nízko u stavaře před hotovou stavbou, obletí ji a doletí za hráče.
-- Přání majitele: nic umělého. Žádné padající dílky, rozběhnuté slunce ani ohňostroj. Kliknutí let přeskočí. Stavba je jen u mě na obrazovce.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LOBBY_X = 290 -- stejná hranice jako v KopaniClient
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK = Color3.fromRGB(38, 28, 24)
local v3 = Vector3.new
local PLOT = v3(565, 0, 60) -- volná louka v lobby, průčelí stavby míří k +Z
local PICKS = { "bamboo_mansion", "tree_house" } -- jedna náhodně
local FLIGHT, SHORT = 11.5, 3.2 -- celý let, jen přílet k hráči
-- Kudy se letí (poslední bod je místo za hráčem).
local PATH = { v3(583, 7.2, 87), v3(570, 9.4, 93), v3(547, 13, 90), v3(529, 18, 72), v3(531, 22, 46), v3(551, 19, 31) }

local Dron = {}

-- Schová ostatní okna (kromě keep, podle jména). Vrací funkci, která je zase ukáže. Používá ji i KonecClient.Oblet.
function Dron.hideOthers(gui: Instance, keep: { [string]: boolean }): () -> ()
	local wanted: { [ScreenGui]: boolean } = {}
	local links = {}
	local function take(item: Instance)
		if item:IsA("ScreenGui") and not keep[item.Name] and wanted[item] == nil then
			wanted[item] = item.Enabled
			item.Enabled = false
			table.insert(links, item:GetPropertyChangedSignal("Enabled"):Connect(function()
				if item.Enabled then -- jiný skript ho mezitím chtěl ukázat
					wanted[item] = true
					item.Enabled = false
				end
			end))
		end
	end
	for _, item in gui:GetChildren() do
		take(item)
	end
	table.insert(links, gui.ChildAdded:Connect(take))
	return function()
		for _, link in links do
			link:Disconnect()
		end
		for item, enabled in wanted do
			if item.Parent then
				item.Enabled = enabled
			end
		end
	end
end

-- Ztiší všechno kromě hudby (přehrávače Hudba1, Hudba2... z MenuClient). Vrací funkci, která zvuky plynule vrátí.
function Dron.quiet(): () -> ()
	local wanted: { [any]: number } = {}
	local links = {}
	local function take(item: Instance)
		if (item:IsA("AudioPlayer") or item:IsA("Sound")) and wanted[item] == nil and not item.Name:match("^Hudba%d*$") then
			local sound = item :: any
			wanted[sound] = sound.Volume
			sound.Volume = 0
			table.insert(links, sound:GetPropertyChangedSignal("Volume"):Connect(function()
				if sound.Volume > 0 then -- jiný skript mezitím nastavil hlasitost
					wanted[sound] = sound.Volume
					sound.Volume = 0
				end
			end))
		end
	end
	for _, place in { workspace, SoundService, Players.LocalPlayer } :: { Instance } do
		-- defer: nový přehrávač dostane jméno a hlasitost až po vložení
		table.insert(links, place.DescendantAdded:Connect(function(item)
			if item:IsA("AudioPlayer") or item:IsA("Sound") then
				task.defer(take, item)
			end
		end))
		for _, item in place:GetDescendants() do
			take(item)
		end
	end
	return function()
		for _, link in links do
			link:Disconnect()
		end
		for sound, volume in wanted do
			if sound.Parent then
				TweenService:Create(sound, TweenInfo.new(0.8), { Volume = volume }):Play()
			end
		end
	end
end

-- Ruce z pohledu první osoby visí na kameře, v záběru z dronu nemají být.
function Dron.hideHands(hidden: boolean)
	for _, part in workspace.CurrentCamera:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Připraví stavbu na uvítání. Volá se už při načítání, ať se díly stihnou stáhnout. Vrací nil, když to nejde.
function Dron.prepare(): any
	local Plany = require(ReplicatedStorage:WaitForChild("StavbyPlany")) :: any
	local id = PICKS[math.random(#PICKS)]
	local groups = Plany.build(id)
	local list, high = {}, 0
	for _, group in groups do
		for _, part in group.parts do
			table.insert(list, part)
			high = math.max(high, part.Position.Y + part.Size.Y / 2)
			part.CFrame += PLOT
			for _, child in part:GetDescendants() do
				if child:IsA("BasePart") then
					child.CFrame += PLOT
				end
			end
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	return { list = list, high = high }
end

-- Hladká křivka přes body, po které jde letět stálou rychlostí. Vrací funkci: podíl dráhy 0 až 1 -> místo.
local function newPath(points: { Vector3 }): (number) -> Vector3
	local places, lengths, total = { points[1] }, { 0 }, 0
	for i = 1, #points - 1 do
		local b, c = points[i], points[i + 1]
		local a, d = points[i - 1] or b * 2 - c, points[i + 2] or c * 2 - b
		for step = 1, 24 do
			local u = step / 24
			local at = 0.5 * (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u ^ 2 + (b * 3 - a - c * 3 + d) * u ^ 3)
			total += (at - places[#places]).Magnitude
			table.insert(places, at)
			table.insert(lengths, total)
		end
	end
	return function(k: number): Vector3
		local want = math.clamp(k, 0, 1) * total
		for i = 2, #places do
			if lengths[i] >= want then
				return places[i - 1]:Lerp(places[i], (want - lengths[i - 1]) / math.max(1e-4, lengths[i] - lengths[i - 1]))
			end
		end
		return places[#places]
	end
end

-- Jak daleko je dron v čase k (0 až 1): rozjede se zvolna, letí stejně rychle a před hráčem dlouho brzdí.
local TRAVEL = { 0 }
for i = 1, 100 do
	local k = (i - 0.5) / 100
	TRAVEL[i + 1] = TRAVEL[i] + (0.35 + 0.65 * smooth(k / 0.22)) * smooth((1 - k) / 0.42)
end
local function travel(k: number): number
	local at = math.clamp(k, 0, 1) * 100
	local i = math.min(99, math.floor(at))
	return (TRAVEL[i + 1] + (TRAVEL[i + 2] - TRAVEL[i + 1]) * (at - i)) / TRAVEL[101]
end
Dron.newPath, Dron.travel, Dron.PATH = newPath, travel, PATH -- pro zkoušky

-- Louka s hotovou stavbou a stavaři, kteří na dron mávnou. update(t, eye) = čas a místo kamery.
local function newSet(make: any, film: any): any
	local Placnuti = require(script.Parent:WaitForChild("Placnuti")) :: any
	local world = make("Folder", nil, { Name = "DronStavba" })
	local hidden: { BasePart } = {}
	-- drobné kytky a kameny by trčely skrz stavbu
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(PLOT + v3(0, 5, 0)), v3(34, 12, 26)) do
		if part.Size.Magnitude < 16 and part.LocalTransparencyModifier == 0 and not (part.Parent and part.Parent:FindFirstChildOfClass("Humanoid")) then
			part.LocalTransparencyModifier = 1
			table.insert(hidden, part)
		end
	end
	-- stromy, skrz které by dron letěl nebo které by mu stály ve výhledu
	local path = newPath(PATH)
	local lobby = workspace:FindFirstChild("Lobby")
	local forest = lobby and lobby:FindFirstChild("Les")
	for _, tree in if forest then forest:GetDescendants() else {} do
		if tree:IsA("BasePart") and (tree.Position - PLOT).Magnitude < 75 then
			local half = tree.Size / 2 + v3(2, 2, 2)
			for i = 0, 119 do
				local eye = path(i // 4 / 29)
				local away = tree.CFrame:PointToObjectSpace(eye:Lerp(PLOT + v3(0, 7, 0), i % 4 * 0.2))
				if math.abs(away.X) < half.X and math.abs(away.Y) < half.Y and math.abs(away.Z) < half.Z then
					tree.LocalTransparencyModifier = 1
					table.insert(hidden, tree)
					break
				end
			end
		end
	end
	for _, root in film.list do
		for _, part in { root, unpack(root:GetDescendants()) } do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			end
		end
		root.Parent = world
	end
	world.Parent = workspace

	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.FilterDescendantsInstances = { world }
	local function floorAt(spot: Vector3): Vector3
		local hit = workspace:Raycast(spot + v3(0, 9, 0), v3(0, -18, 0), rays)
		return if hit then hit.Position else spot
	end
	-- tráva u zdí, ať stavba nestojí jako položená na stole
	local tufts = ReplicatedStorage:FindFirstChild("TravaTrsy")
	local random = Random.new(5)
	for i = 1, if tufts then 46 else 0 do
		local template = tufts:FindFirstChild(if i % 9 == 0 then "kytka" elseif i % 2 == 0 then "trs_a" else "trs_b")
		if template then
			local side = random:NextInteger(1, 4)
			local along, out = random:NextNumber(-1, 1), random:NextNumber(0.4, 3)
			local spot = if side <= 2 then v3(along * 18, 0, (12 + out) * (side * 2 - 3)) else v3((17.5 + out) * (side * 2 - 7), 0, along * 13)
			local copy = template:Clone()
			copy:ScaleTo(copy:GetScale() * random:NextNumber(0.9, 1.6))
			copy:PivotTo(CFrame.new(floorAt(PLOT + spot)) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0))
			copy.Parent = world
		end
	end

	-- stavaři: já a kamarádi, kteří už jsou ve hře
	local workers = {}
	local me = Players.LocalPlayer
	local people = { me }
	for _, other in Players:GetPlayers() do
		if other ~= me and #people < 3 then
			table.insert(people, other)
		end
	end
	for index, person in people do
		local ok, worker = pcall(Placnuti.newWorker, person, world)
		if ok and worker then
			worker.at = floorAt(PLOT + v3(({ 9.5, 5.5, 1 })[index], 0, ({ 20.5, 18.5, 19.5 })[index]))
			worker.turn = math.rad(({ 150, 200, 215 })[index]) -- na začátku si prohlíží stavbu nebo kamarády
			table.insert(workers, worker)
		end
	end

	local set = {}
	function set.update(t: number, eye: Vector3)
		for index, worker in workers do
			-- všimne si dronu, otočí se k němu, zamává a pak ho jen sleduje
			local from = 0.35 + (index - 1) * 0.45
			local seen = smooth((t - from) / 0.9)
			local wave = smooth((t - from - 0.45) / 0.45) * (1 - smooth((t - from - 3) / 0.6))
			local flat = (eye - worker.at) * v3(1, 0, 1)
			local goal = math.atan2(-flat.X, -flat.Z)
			local turn = (goal - worker.turn + math.pi) % (2 * math.pi) - math.pi
			local breath = math.sin(t * 1.9 + index * 2.1)
			local sway = math.sin(t * 0.8 + index)
			local pose = Placnuti.pose(6 + 150 * wave, 14 + (24 + 22 * math.sin(t * 7.5 + index)) * wave, 4 + breath * 2, 14 + breath * 2, 3 + sway * 1.5, -5 - sway * 2, -2 - sway * 1.5, -4 + sway * 2, breath * 1.2 - 2 * wave, sway * 3 - 5 * wave, -4 * seen)
			Placnuti.setPose(worker, CFrame.new(worker.at) * CFrame.Angles(0, worker.turn + turn * seen, 0), pose, "Right", 0)
		end
	end
	function set.destroy()
		for _, part in hidden do
			part.LocalTransparencyModifier = 0
		end
		world:Destroy()
	end
	return set
end

local cleanup: (() -> ())? = nil
-- Vrátí hru do pořádku, i když let skončil chybou.
function Dron.stop()
	RunService:UnbindFromRenderStep("DronUvitani")
	if cleanup then
		local run = cleanup
		cleanup = nil
		run()
	end
end

-- Čeká, dokud let neskončí. film = výsledek Dron.prepare, bez něj se letí jen nad lobby.
function Dron.play(make: any, gui: ScreenGui, film: any)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local cover = make("CanvasGroup", gui, { Name = "Dron", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local dip = make("Frame", cover, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(18, 14, 12), ZIndex = 0 })
	local top = make("Frame", cover, { Size = UDim2.fromScale(1, 0.07), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 })
	local bottom = make("Frame", cover, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.07), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 })
	local function line(value: string, y: number, height: number, color: Color3, stroke: number): TextLabel
		local label = make("TextLabel", cover, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.86, height),
			BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, Text = value,
		})
		make("UIStroke", label, { Thickness = stroke, Color = DARK })
		return label
	end
	local function show(label: TextLabel, amount: number)
		label.TextTransparency = 1 - math.clamp(amount, 0, 1);
		(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 0.35 + 0.65 * label.TextTransparency
	end
	local small = line(`Welcome, {player.DisplayName}`, 0.725, 0.045, Color3.fromRGB(240, 234, 222), 1.5)
	local big = line("EarthCrafter", 0.81, 0.105, Color3.new(1, 1, 1), 2)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local skip = line(if touch then "TAP TO SKIP" elseif pad then "PRESS A TO SKIP" else "CLICK TO SKIP", 0.955, 0.032, Color3.fromRGB(210, 205, 200), 0)

	local lobbyFov = camera.FieldOfView
	local showOthers = Dron.hideOthers(gui.Parent :: Instance, { [gui.Name] = true })
	local t, finished = 0, false
	local set: any = nil
	local skipLink: RBXScriptConnection? = nil
	cleanup = function()
		if skipLink then
			skipLink:Disconnect()
		end
		if set then
			set.destroy()
			set = nil
		end
		Dron.hideHands(false)
		local character = player.Character
		camera.FieldOfView = if character and character:GetPivot().Position.X > LOBBY_X then lobbyFov else player:GetAttribute("Fov") or 85
		camera.CameraType = Enum.CameraType.Custom
		showOthers()
		cover:Destroy()
	end
	if film then
		local ok, made = pcall(newSet, make, film)
		if ok then
			set = made
		else
			warn("Dron:", made)
			local rest = workspace:FindFirstChild("DronStavba")
			if rest then
				rest:Destroy()
			end
		end
	end
	local character = player.Character
	local start = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inLobby = start ~= nil and start.Position.X > LOBBY_X
	local total = if set and inLobby then FLIGHT else SHORT
	-- kam se doletí a kam se tam bude kamera dívat
	local function finish(root: BasePart): (Vector3, Vector3)
		local flat = root.CFrame.LookVector * v3(1, 0, 1)
		flat = if flat.Magnitude > 0.01 then flat.Unit else v3(0, 0, -1)
		local head = root.Position + v3(0, 1.5, 0)
		if root.Position.X > LOBBY_X then
			return head - flat * 11.5 + v3(0, 3.5, 0), head
		end
		return head, head + flat * 20
	end
	local startEnd = if start then finish(start) else v3(579, 8, 24)
	local points = if total == FLIGHT then table.clone(PATH) else { startEnd + v3(-6, 14, 20) }
	table.insert(points, startEnd)
	local path = newPath(points)
	local high = if film then film.high else 0
	local bank = 0

	skipLink = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if t > 0.4 and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA) then
			t = math.max(t, total)
		end
	end)
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("DronUvitani", Enum.RenderPriority.Last.Value, function(delta)
		t += math.min(delta, 0.05)
		camera.CameraType = Enum.CameraType.Scriptable
		Dron.hideHands(true)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local fov = if root and root.Position.X > LOBBY_X then lobbyFov else player:GetAttribute("Fov") or 85
		if t >= total then
			finished = true
			return
		end
		local gone = travel(t / total)
		local eye = path(gone)
		local final, finalLook = startEnd, startEnd + v3(0, -3.5, -11.5)
		if root then
			final, finalLook = finish(root)
		end
		local near = if total == FLIGHT then smooth((gone - 0.56) / 0.4) else 1
		eye += (final - startEnd) * smooth(gone) -- hráč se mezitím mohl pohnout
		local look = v3(PLOT.X, high * 0.36, PLOT.Z):Lerp(finalLook, near)
		if set then
			set.update(t, eye)
			-- na začátku je v záběru hlavně stavař, stavba za ním
			look = v3(571, 6, 74):Lerp(look, smooth(gone / 0.3))
		end
		-- lehký náklon do zatáčky a sotva znatelné chvění, jako opravdový dron
		local calm = 1 - smooth((t / total - 0.75) / 0.25)
		local ahead = path(math.min(1, gone + 0.04)) - eye
		local side = CFrame.lookAt(eye, look).RightVector:Dot(if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zero)
		bank += (-side * 2.6 * calm - bank) * math.min(1, delta * 1.6)
		camera.CFrame = CFrame.lookAt(eye, look) * CFrame.Angles(math.rad(math.noise(t * 0.7, 1) * 0.5 * calm), math.rad(math.noise(t * 0.6, 7) * 0.5 * calm), math.rad(bank))
		camera.FieldOfView = 58 + (fov - 58) * smooth((t / total - 0.6) / 0.4)
		dip.BackgroundTransparency = smooth(t / 0.9) -- rozednění z načítací obrazovky
		local leave = math.clamp((t - total + 0.7) / 0.6, 0, 1)
		top.Position, bottom.Position = UDim2.fromScale(0, -0.07 * leave), UDim2.fromScale(0, 1 + 0.07 * leave)
		cover.GroupTransparency = leave
		local last = if total == FLIGHT then 6 else 2.4
		show(small, math.min(smooth((t - 1.1) / 0.9), smooth((last - t) / 0.8)))
		show(big, math.min(smooth((t - 0.7) / 0.9), smooth((last - t) / 0.8)))
		skip.Visible = t > 0.8
	end)
	while not finished do
		if not cover.Parent then
			break
		end
		task.wait()
	end
	Dron.stop()
end

return Dron
