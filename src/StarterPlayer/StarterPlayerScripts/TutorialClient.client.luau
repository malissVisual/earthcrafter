-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Tutoriál pro nového hráče: okno po prvním zapnutí hry a při stavbě ohniště karta s lekcí nahoře.
-- Co přesně udělat teď, říká dole HudClient. Tady je jen vysvětlení, proč a jak věci fungují.
-- Hotovo nebo přeskočeno = "tutorial" v atributu Umi (ukládá StromServer).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local roomEvent = ReplicatedStorage:WaitForChild("RoomEvent")
local learnEvent = ReplicatedStorage:WaitForChild("LearnEvent")
local tutorialEvent = ReplicatedStorage:WaitForChild("TutorialEvent")
local site = workspace:WaitForChild("Site")
local rooms = workspace:WaitForChild("Mistnosti")
local benches = workspace:WaitForChild("PracovniStoly")

local BUILD = "campfire"
local START_LIMIT = 8 -- když se do té doby stavba nespustí, okno se vrátí

-- Kreslení (stejné barvy a písmo jako HudClient a VyberClient) --------------------------------
local WHITE, GOLD = Color3.new(1, 1, 1), Color3.fromRGB(255, 220, 102)
local OUTLINE = Color3.fromRGB(52, 29, 17)
local GREEN, GREY = Color3.fromRGB(118, 184, 58), Color3.fromRGB(122, 124, 126)
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local HEAVY, MEDIUM = Font.new(FAMILY, Enum.FontWeight.ExtraBold), Font.new(FAMILY, Enum.FontWeight.Medium)

local gui = Instance.new("ScreenGui")
gui.Name = "TutorialHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local Zem = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any -- společný vzhled oken a tlačítek
local function write(parent: Instance, position: UDim2, size: UDim2, textSize: number, font: Font, color: Color3, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3, label.TextXAlignment = font, textSize, color, align
	label.TextWrapped = true
	label.Text = ""
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 1.5, OUTLINE
	stroke.Parent = label
	return label
end
local function board(parent: Instance, size: UDim2, kind: string): (Frame, UIScale)
	local frame = Instance.new("Frame")
	frame.Size, frame.BackgroundColor3, frame.BorderSizePixel = size, WHITE, 0
	Zem.earth(frame, kind)
	frame.Visible = false
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return frame, scale
end
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center

-- Okno po prvním zapnutí ------------------------------------------------------------------------
local window, windowScale = board(gui, UDim2.fromOffset(540, 262), "stred")
window.Name = "Okno"
window.AnchorPoint, window.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
window.Active = true
write(window, UDim2.fromOffset(20, 20), UDim2.new(1, -40, 0, 40), 34, HEAVY, WHITE, CENTER).Text = "Welcome to EarthCrafter!"
local about = write(window, UDim2.fromOffset(30, 70), UDim2.new(1, -60, 0, 80), 21, MEDIUM, WHITE, CENTER)
local ABOUT = "First time here? Build a small campfire and learn how to dig, use the workbench and place your pieces."
about.Text = ABOUT

local function button(x: UDim, width: number, color: Color3, text: string, size: number): TextButton
	local new = Instance.new("TextButton")
	new.Position, new.Size = UDim2.new(x.Scale, x.Offset, 0, 172), UDim2.fromOffset(width, 64)
	new.BackgroundColor3 = color
	new.FontFace, new.TextSize, new.TextColor3, new.Text = HEAVY, size, WHITE, text
	new.Parent = window
	Zem.slab(new)
	return new
end
local startButton = button(UDim.new(0, 28), 320, GREEN, "START TUTORIAL", 27)
local skipButton = button(UDim.new(1, -174), 146, GREY, "SKIP", 22)

-- Karta s lekcí --------------------------------------------------------------------------------------
local card, cardScale = board(gui, UDim2.fromOffset(500, 114), "panel")
card.Name = "Lekce"
card.AnchorPoint = Vector2.new(0.5, 0)
local cardTitle = write(card, UDim2.fromOffset(18, 8), UDim2.new(1, -36, 0, 26), 21, HEAVY, GOLD, LEFT)
local cardText = write(card, UDim2.fromOffset(18, 36), UDim2.new(1, -36, 0, 60), 18, MEDIUM, WHITE, LEFT)
cardText.TextYAlignment = Enum.TextYAlignment.Top
cardText.TextScaled = true
local limit = Instance.new("UITextSizeConstraint")
limit.MaxTextSize = 18
limit.Parent = cardText

-- Lekce podle toho, co hráč zrovna dělá -----------------------------------------------------------------
local function lesson(): (string?, string?)
	local phase, step = site:GetAttribute("Phase"), site:GetAttribute("Step") or 1
	local input = UserInputService.PreferredInput
	local touch, pad = input == Enum.PreferredInput.Touch, input == Enum.PreferredInput.Gamepad
	local press = if touch then "tap the button" elseif pad then "press R2" else "click"
	local hold = if touch then "hold the button" elseif pad then "hold R2" else "hold the mouse button"
	local carry: string? = player:GetAttribute("Carry")
	local dirt = player:GetAttribute("Dirt") or 0

	if phase == "Dig" then
		if site:GetAttribute("DigStage") == "Grass" then
			return "Tall grass", `Clear the place first. Walk to the tall grass, look at it and {hold}. The scythe comes to your hand by itself.`
		end
		if dirt >= Vylepseni.value(player, "batoh") then
			return "Your bag is full", "You can't dig with a full bag. Follow the arrow to the Dirt Machine. It empties your bag and pays you the rest."
		end
		if site:GetAttribute("DigStage") == "Stairs" then
			return "Stairs first", `The stairs go inside the blue frame. Look at the ground there and {hold}. When the stairs are done, you can dig everywhere inside the white lines.`
		end
		return "Digging", `Look at the ground inside the white lines and {hold}. The dirt goes into your bag, you can see it in the bottom right corner.`
	elseif phase == "Show" then
		return "You are ready!", "In the lobby, step into a circle and pick your own build. Bring friends, it goes much faster together!"
	elseif phase ~= "Build" then
		return nil, nil
	end

	if step == 1 then
		if site:GetAttribute("StepName") == "Marking Out the Pit" then
			return "Marking the pit", "The white lines show where you are going to dig."
		elseif carry then
			return "Stakes", `Walk to a blue outline, look at it and {press} to push a stake into the ground. Then it has to be hammered in.`
		end
		-- Volný kolík (atribut Volny, server modul Koliky) se zatluce kladivem.
		local marks = site:FindFirstChild("Marks")
		for _, stake in if marks then marks:GetChildren() else {} do
			if stake:GetAttribute("Volny") then
				return "Hammer the stakes", `Look at a loose stake and {hold}. The hammer comes to your hand by itself. With a friend, one places and the other hammers.`
			end
		end
		local walk = if touch or pad then "" else "Walk with W A S D and hold SHIFT to run. "
		return "Stakes", walk .. "Every build starts with stakes in the corners. Follow the white arrow to the pile and take them."
	end
	if dirt > 0 and not carry then
		return "Sell your dirt", "You already got money for every dig. Stand next to the Dirt Machine, it empties your bag and pays the rest. Money opens new builds."
	elseif carry then
		if carry == "pochoden" then
			return "Light the fire", `The last step! Look at the firewood and {press}.`
		elseif Stavby.MATERIALS[carry].makes then
			return "The workbench", `This material is still raw, you can't build with it yet. Put it on a workbench first.`
		end
		if carry == "drny" then
			return "Foundation", `Loose soil can't hold a building, so fill the pit with firm turf. Look at a blue outline and {press}.`
		end
		return "Placing pieces", `Blue outlines show where the {Stavby.MATERIALS[carry].name} goes. Look at one and {press}. Keep holding and look at the next outline to place more.`
	end
	for _, bench in benches:GetChildren() do
		local on = bench:GetAttribute("Material")
		if on and Stavby.MATERIALS[on].makes then
			return "The workbench", `Look at the workbench and {hold}. A few hits turn it into {Stavby.MATERIALS[Stavby.madeOf(on)].name}.`
		elseif on then
			return "The workbench", `Done! Take the {Stavby.MATERIALS[on].name} from the workbench and carry it to the build.`
		end
	end
	return "Materials", "Everything you need lies in the piles. Follow the arrow and take what is missing. You can carry several pieces at once."
end

-- Spuštění: server hráče postaví na volné políčko, pak se založí roomka s ohništěm jako každá jiná -----------
local starting = false
local closed = false -- přeskočeno, nebo už se staví

local function myRoom(): Instance?
	local index = player:GetAttribute("Pole")
	local room = if index then rooms:FindFirstChild("Pole" .. index) else nil
	return if room and player:GetAttribute("VPoli") and room:GetAttribute("Host") == player.UserId then room else nil
end

local function start()
	if starting then
		return
	end
	starting = true
	player:SetAttribute("TutorialStart", true) -- VyberClient zatím nic neukazuje
	startButton.Text, startButton.BackgroundColor3 = "GETTING READY...", GREY
	tutorialEvent:FireServer()
	local giveUp, running = os.clock() + START_LIMIT, false
	repeat
		task.wait(0.25)
		local room = myRoom()
		local state = room and room:GetAttribute("Stav")
		if state == "Setup" then
			roomEvent:FireServer("create", BUILD, 1)
		elseif state == "Open" and (room :: Instance):GetAttribute("Build") == BUILD then
			roomEvent:FireServer("start")
		elseif state == "Starting" or state == "Sending" or state == "Queued" then
			running = true
		end
		running = running or not player:GetAttribute("VLobby")
	until running or os.clock() > giveUp
	player:SetAttribute("TutorialStart", nil)
	startButton.Text, startButton.BackgroundColor3 = "START TUTORIAL", GREEN
	starting = false
	if running then
		closed = true
	else
		about.Text = "All circles are busy right now. Please try again in a moment."
	end
end
startButton.Activated:Connect(start)
skipButton.Activated:Connect(function()
	if not starting then
		closed = true
		learnEvent:FireServer("tutorial")
	end
end)

-- Hra je načtená, úvodní let dronem skončil a hráč stojí v lobby.
local function lobbyReady(): boolean
	local move = playerGui:FindFirstChild("Prechod")
	local loading = move and move:FindFirstChild("Nacitani")
	local character = player.Character
	return not (loading and (loading :: GuiObject).Visible)
		and workspace.CurrentCamera.CameraType == Enum.CameraType.Custom
		and character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
		and player:GetAttribute("VLobby") == true
		and not player:GetAttribute("NaZakladne")
		and (player:GetAttribute("StromStav") == "ok" or (game:GetService("RunService"):IsStudio() and player:GetAttribute("StromStav") == "offline")) -- bez načtených dat nevíme, jestli je hráč nový
end

local function windowOpen(name: string): boolean
	local hud = playerGui:FindFirstChild(name)
	local frame = hud and hud:FindFirstChild("Okno")
	return frame ~= nil and (frame :: GuiObject).Visible
end

local shown = ""
local readySince: number? = nil
while true do
	local size = gui.AbsoluteSize
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch

	if readySince and not starting and not player:GetAttribute("VLobby") then
		closed = true -- začal stavět sám, okno už se vracet nemá
	end
	readySince = if lobbyReady() then readySince or os.clock() else nil
	local ask = not closed and not Stavby.tutorialDone(player) and not windowOpen("MenuHud")
		and (starting or not player:GetAttribute("Pole")) -- v kruhu už vybírá stavbu
		and (starting or (readySince ~= nil and os.clock() - readySince > 1))
	if ask ~= window.Visible then
		window.Visible = ask
		if ask then
			window.Position = UDim2.fromScale(0.5, 0.56)
			TweenService:Create(window, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		end
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = if ask then startButton else nil
		end
	end
	windowScale.Scale = math.max(0.01, math.min(1.15, (size.X - 32) / 540, (size.Y - 24) / 262))

	local def = Stavby.LIST[site:GetAttribute("Building") or ""]
	local title: string?, text: string? = nil, nil
	if def and def.tutorial and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne") and not windowOpen("MenuHud") then
		title, text = lesson()
		if site:GetAttribute("Phase") == "Show" and not windowOpen("KonecHud") then
			title = nil -- nejdřív doletí dron
		end
	end
	card.Visible = title ~= nil
	if title and text then
		local hud = playerGui:FindFirstChild("CistyHud")
		local zoom = hud and hud:GetAttribute("Meritko") or 1
		cardScale.Scale = math.max(0.01, math.min(zoom, (size.X - 24) / 500))
		-- Na mobilu jsou nahoře ikonky menu a úkol, karta jde pod ně.
		local top = if not touch then 12 elseif size.Y > size.X then 190 else 96 * zoom + 8
		card.Position = UDim2.new(0.5, 0, 0, top)
		cardTitle.Text, cardText.Text = "TUTORIAL  •  " .. title, text
		if shown ~= title then
			shown = title -- nová lekce krátce blikne, ať si jí hráč všimne
			cardTitle.TextColor3 = WHITE
			TweenService:Create(cardTitle, TweenInfo.new(0.8), { TextColor3 = GOLD }):Play()
		end
	end
	task.wait(0.1)
end
