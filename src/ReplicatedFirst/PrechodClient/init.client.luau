-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Přechody místo střihu: připojení = načítání a let dronem (modul Dron), začátek kola sám = plechová vrata (Vrata),
-- začátek kola ve dvou a víc = stavaři si plácnou (Placnuti), ostatní přesuny = vrata.
-- Nic nerozhoduje a nikdo ho nevolá. Začátek kola pozná z workspace.Site (Phase, EndsAt), přesun podle skoku postavy.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LEAD = 0.55 -- kolik vteřin před začátkem kola se začnou zavírat vrata
local PREPARE = 2.5 -- o tolik dřív se připraví scéna s plácnutím, ať to při ní neškubne
local WAIT_FOR_MOVE = 6 -- nejdéle takhle dlouho se čeká na přesun, pak přechod zmizí
local AFTER_MOVE = 0.8 -- po přesunu ještě chvilku zakryto, ať se stihne načíst okolí
local JUMP = 150 -- posun o tolik studů za snímek je přesun
local JOIN_MIN, JOIN_MAX = 1.8, 15
local LOBBY_X = 290 -- stejná hranice jako v KopaniClient
local SLAM, CLAP = "rbxassetid://9116632786", "rbxassetid://9114763105"

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local TIPS = {
	"TIP: Hold SHIFT to sprint. Heavy loads slow you down.",
	"TIP: Every level gives you a skill point for the Upgrade Tree.",
	"TIP: Build together, it goes much faster!",
}

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local item = Instance.new(class)
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	for key, value in props do
		(item :: any)[key] = value
	end
	item.Parent = parent
	return item
end

local gui = Instance.new("ScreenGui")
gui.Name = "Prechod"
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Načítání při připojení
local loading = make("CanvasGroup", gui, { Name = "Nacitani", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10 })
make("UIGradient", loading, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(58, 44, 38), Color3.fromRGB(26, 20, 18)) })
local function line(value: string, y: number, height: number, color: Color3)
	make("TextLabel", loading, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.86, height),
		BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, Text = value,
	})
end
line("GETTING THE SITE READY...", 0.44, 0.08, Color3.fromRGB(255, 208, 60))
line(TIPS[math.random(if UserInputService.KeyboardEnabled then 1 else 2, #TIPS)], 0.61, 0.036, Color3.fromRGB(235, 222, 204))
local bar = make("Frame", loading, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.34, 0.022), BackgroundColor3 = Color3.fromRGB(16, 12, 11) })
make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
local fill = make("Frame", bar, { Size = UDim2.fromScale(0.05, 1), BackgroundColor3 = Color3.fromRGB(255, 196, 40) })
make("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local Vrata = require(script:WaitForChild("Vrata")) :: any
local Placnuti = require(script:WaitForChild("Placnuti")) :: any
local Dron = require(script:WaitForChild("Dron")) :: any

local loud = Dron.quiet() -- při načítání a letu dronem hraje jen hudba (přání majitele)

local output = make("AudioDeviceOutput", gui, {})
local function newSound(id: string, volume: number): () -> ()
	local audio = make("AudioPlayer", gui, { Asset = id, Volume = volume })
	make("Wire", gui, { SourceInstance = audio, TargetInstance = output })
	return function()
		if player:GetAttribute("Nast_zvuky") ~= 2 then -- vypnuté zvuky menu
			audio.TimePosition = 0
			audio:Play()
		end
	end
end
local slam, clap = newSound(SLAM, 0.5), newSound(CLAP, 0.9)
local gate = Vrata.new(make, gui, slam)

local joining = true
local joinStart, loaded, ready = os.clock(), 0, false
local holdUntil = 0
local site: Instance? = nil
local startSeen: number? = nil -- EndsAt, kvůli kterému právě běží přechod
local startPhase: string? = nil
local lastRoot: BasePart?, lastAt = nil, Vector3.zero
local scene: any = nil -- připravené nebo běžící plácnutí
local sceneTime: number? = nil -- nil = scéna je jen připravená
local sceneEnd = math.huge
local clapped = false

task.spawn(function()
	local images = {}
	for _, id in Vrata.IMAGES do
		-- schované pod načítací obrazovkou: co není vidět, to Roblox nechystá a cedule by na vratech poprvé chyběla
		table.insert(images, make("ImageLabel", gui, { Image = id, Size = UDim2.fromScale(0.5, 0.9), BackgroundTransparency = 1 }))
	end
	ContentProvider:PreloadAsync(images)
	while not ready do
		task.wait()
	end
	for _, image in images do
		image:Destroy()
	end
	local clothes = ReplicatedStorage:WaitForChild("Stavar", 30)
	if clothes then
		ContentProvider:PreloadAsync(clothes:WaitForChild("Kusy"):GetChildren())
	end
end)
task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	repeat
		task.wait(0.1)
		local character = player.Character
		local spawned = character and character:FindFirstChild("HumanoidRootPart") and player:GetAttribute("MenuNacteno")
	until (spawned and os.clock() - joinStart > JOIN_MIN) or os.clock() - joinStart > JOIN_MAX
	ready = true
	task.wait(0.35)
	if not GuiService.ReducedMotionEnabled then
		task.delay(0.1, function()
			joining = false -- odteď se načítání rozplývá a pod ním už letí dron
		end)
		local ok, problem = pcall(Dron.play, make, gui)
		if not ok then
			warn("Dron:", problem)
			RunService:UnbindFromRenderStep("DronUvitani")
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		end
	end
	joining = false
	loud()
end)
task.spawn(function()
	site = workspace:WaitForChild("Site", 60)
end)

local function dropScene()
	if scene then
		scene.destroy()
	end
	scene, sceneTime, sceneEnd, clapped = nil, nil, math.huge, false
end

-- Kdo jde do kola: já první, za mnou nejbližší kamarádi.
local function team(): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("StartAt") == player:GetAttribute("StartAt") and other.Character then -- jen moje parta
			table.insert(list, other)
		end
	end
	local function distance(other: Player): number
		return if other == player then -1 else player:DistanceFromCharacter((other.Character :: Model):GetPivot().Position)
	end
	table.sort(list, function(a, b)
		return distance(a) < distance(b)
	end)
	return list
end

local prepared: number? = nil -- pro který EndsAt už se scéna připravila
local function watchStart(root: BasePart?)
	if not site or joining then
		return
	end
	-- Start z políčka v lobby má každá parta svůj (atribut hráče StartAt), Site.EndsAt platí pro konec stavby.
	local startAt = player:GetAttribute("StartAt")
	local phase = if startAt then "Choose" else site:GetAttribute("Phase")
	local endsAt = if startAt then startAt elseif phase == "Choose" then nil else site:GetAttribute("EndsAt")
	local left = if endsAt then endsAt - workspace:GetServerTimeNow() else nil
	if startSeen then
		if phase == startPhase and (not left or left > 1) then
			startSeen, holdUntil = nil, 0 -- start se odložil
			if sceneTime then
				sceneEnd = sceneTime
			end
		end
		return
	end
	if player:GetAttribute("NaZakladne") or not left or left < -1 then
		return
	end
	if phase == "Choose" and left < PREPARE and prepared ~= endsAt and not sceneTime and not GuiService.ReducedMotionEnabled then
		prepared = endsAt
		dropScene()
		local people = team()
		if #people >= 2 and people[1] == player then
			local ok, made = pcall(Placnuti.new, make, gui, people)
			if ok then
				scene = made
			else
				warn("Placnuti:", made)
			end
		end
	end
	-- Po dostavění se přesouvá jen ten, kdo ještě neodešel do lobby.
	local moves = phase == "Choose" or (phase == "Show" and root ~= nil and root.Position.X < LOBBY_X)
	if moves and left < LEAD then
		startSeen, startPhase = endsAt, phase
		holdUntil = os.clock() + WAIT_FOR_MOVE
		if phase == "Choose" and scene then
			sceneTime, sceneEnd = 0, WAIT_FOR_MOVE
		else
			gate.setText(if phase == "Choose" then "LET'S BUILD!" else "BACK TO THE LOBBY")
		end
	end
end

local function watchMove(root: BasePart?)
	if root and root == lastRoot and not joining and (root.Position - lastAt).Magnitude > JUMP then
		if sceneTime then
			sceneEnd = math.max(Placnuti.MIN, sceneTime + AFTER_MOVE)
		else
			if not startSeen and not gate.isShown() then
				gate.setText("ON THE WAY...")
			end
			gate.snap()
			holdUntil = os.clock() + AFTER_MOVE
		end
		startSeen = nil
	end
	lastRoot = root
	if root then
		lastAt = root.Position
	end
end

RunService.RenderStepped:Connect(function(delta)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	watchStart(root)
	watchMove(root)
	if startSeen and os.clock() >= holdUntil then
		startSeen = nil -- přesun nepřišel
	end
	if sceneTime then
		sceneTime += math.min(delta, 0.05)
		local now = sceneTime :: number
		if not clapped and now >= Placnuti.HIT then
			clapped = true
			clap()
		end
		local out = math.clamp((now - sceneEnd) / Placnuti.OUT, 0, 1)
		scene.update(now, out)
		if out >= 1 then
			dropScene()
		end
		gate.update(delta, false)
	else
		gate.update(delta, os.clock() < holdUntil and not joining)
	end
	if loading.Visible then
		if joining then
			local goal = if ready then 1 else 0.92 * (1 - math.exp(-(os.clock() - joinStart) / 1.4))
			loaded += (goal - loaded) * math.min(1, delta * 10)
			fill.Size = UDim2.fromScale(math.max(loaded, 0.05), 1)
		else
			loading.GroupTransparency += delta / 0.5
			loading.Visible = loading.GroupTransparency < 1
		end
	end
end)
