-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Přechody místo střihu: zapnutí hry = načítání a let dronem (modul Dron), začátek kola ve dvou a víc = stavaři si plácnou
-- (Placnuti), všechny ostatní přesuny = krátké ztmavení. Plechová vrata tu byla, majitel je nechtěl.
-- Nic nerozhoduje a nikdo ho nevolá. Začátek kola pozná z workspace.Site (Phase, EndsAt), přesun podle skoku postavy.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LEAD = 0.3 -- kolik vteřin před začátkem kola se obraz začne stmívat
local SCENE_LEAD = 1.3 -- o tolik dřív začne plácnutí, ať na něj po startu nikdo nečeká
local SCENE_MAX = 3.2 -- když se čeká na jiný server, scéna se dál neprotahuje
local PREPARE = 2.5 -- o tolik dřív se připraví scéna s plácnutím, ať to při ní neškubne
local WAIT_FOR_MOVE = 6 -- nejdéle takhle dlouho se čeká na přesun, pak přechod zmizí
local AFTER_MOVE = 0.8 -- po přesunu ještě chvilku zakryto, ať se stihne načíst okolí
local JUMP = 150 -- posun o tolik studů za snímek je přesun
local JOIN_MIN, JOIN_MAX = 1.8, 15
local LOBBY_X = 290 -- stejná hranice jako v KopaniClient
local CLAP = "rbxassetid://9114763105"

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
local function line(value: string, y: number, height: number, color: Color3): TextLabel
	return make("TextLabel", loading, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.86, height),
		BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, Text = value,
	})
end
local headline = line("GETTING THE SITE READY...", 0.44, 0.08, Color3.fromRGB(255, 208, 60))
line(TIPS[math.random(if UserInputService.KeyboardEnabled then 1 else 2, #TIPS)], 0.61, 0.036, Color3.fromRGB(235, 222, 204))
local bar = make("Frame", loading, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.34, 0.022), BackgroundColor3 = Color3.fromRGB(16, 12, 11) })
make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
local fill = make("Frame", bar, { Size = UDim2.fromScale(0.05, 1), BackgroundColor3 = Color3.fromRGB(255, 196, 40) })
make("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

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
local clap = newSound(CLAP, 0.9)

-- Závěs: krátké ztmavení místo střihu. Když se čeká déle (jiný server), objeví se nápis.
local zaves = { amount = 0, full = 0 }
local dark = make("Frame", gui, { Name = "Zaves", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(24, 18, 16), BackgroundTransparency = 1, Visible = false, ZIndex = 4 })
local darkText = make("TextLabel", dark, {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.08), BackgroundTransparency = 1,
	FontFace = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 208, 60), TextTransparency = 1, Text = "",
})
function zaves.setText(value: string)
	darkText.Text = value
end
function zaves.isShown(): boolean
	return zaves.amount > 0
end
function zaves.snap()
	zaves.amount = 1
end
function zaves.update(delta: number, closed: boolean)
	zaves.amount = math.clamp(zaves.amount + (if closed then delta / 0.25 else -delta / 0.4), 0, 1)
	zaves.full = if closed and zaves.amount >= 1 then zaves.full + delta else 0
	dark.Visible = zaves.amount > 0
	dark.BackgroundTransparency = 1 - zaves.amount * zaves.amount * (3 - 2 * zaves.amount)
	darkText.TextTransparency = 1 - math.clamp((zaves.full - 0.9) / 0.4, 0, 1)
end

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
	until (spawned and player:GetAttribute("Pripojeni") and os.clock() - joinStart > JOIN_MIN) or os.clock() - joinStart > JOIN_MAX
	ready = true
	task.wait(0.35)
	-- Let dronem jen po zapnutí hry (přání majitele). Přesun mezi servery (na stavbu, zpátky do lobby) má jen načítání.
	if player:GetAttribute("Pripojeni") == "nove" and not GuiService.ReducedMotionEnabled then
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
-- Atribut Pripojeni dává PripojeniServer: nove = hráč hru zapnul, stavba / lobby = přišel z jiného serveru téhle hry.
local function nameJoin()
	local kind = player:GetAttribute("Pripojeni")
	if kind == "stavba" then
		headline.Text = "LET'S BUILD!"
	elseif kind == "lobby" then
		headline.Text = "BACK TO THE LOBBY..."
	end
end
player:GetAttributeChangedSignal("Pripojeni"):Connect(nameJoin)
nameJoin()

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
local started: number? = nil -- který start už proběhl. StartAt po přesunu ještě chvíli zůstává, bez tohohle by se scéna pustila dvakrát.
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
		if phase == startPhase and endsAt ~= startSeen and (not left or left > 1) then
			startSeen, holdUntil = nil, 0 -- start se odložil
			if sceneTime then
				sceneEnd = sceneTime
			end
		end
		return
	end
	if player:GetAttribute("NaZakladne") or not left or left < -1 or endsAt == started then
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
	if moves and left < (if scene then SCENE_LEAD else LEAD) then
		startSeen, startPhase, started = endsAt, phase, endsAt
		holdUntil = os.clock() + WAIT_FOR_MOVE
		if phase == "Choose" and scene then
			sceneTime, sceneEnd = 0, SCENE_MAX
			zaves.setText("LET'S BUILD!")
		else
			zaves.setText(if phase == "Choose" then "LET'S BUILD!" else "BACK TO THE LOBBY")
		end
	end
end

local function watchMove(root: BasePart?)
	if root and root == lastRoot and not joining and (root.Position - lastAt).Magnitude > JUMP then
		if sceneTime then
			sceneEnd = math.max(Placnuti.MIN, sceneTime + 0.25)
			holdUntil = 0
		else
			if not startSeen and not zaves.isShown() then
				zaves.setText("ON THE WAY...")
			end
			zaves.snap()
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
			zaves.snap() -- obraz už je tmavý, kamera se vrátí hráči a závěs se otevře
			zaves.update(0, true)
			dropScene()
		end
	else
		zaves.update(delta, os.clock() < holdUntil and not joining)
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
