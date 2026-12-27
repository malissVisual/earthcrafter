-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- PICK AN UPGRADE: když má hráč bod (atribut Pointy), nabídne 3 vylepšení, která jde hned koupit. Klik = nákup přes BuyEvent (StromServer).
-- Během kola malý pruh vlevo (nezakrývá výhled, nebere myš, klávesy 1/2/3, na ovladači X otevře velkou kartu),
-- v lobby a na konci stavby velká karta (na konci nad oknem WHAT'S NEXT? z KonecClient, nic v něm nemění).
-- Spoléhá na pomocníky z Vylepseni/StromData (rank, preview, canBuy, node.maxRank). Když chybí, použije náhradu.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local StromData = require(ReplicatedStorage:WaitForChild("StromData")) :: any
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni")) :: any
local Ikony = require(ReplicatedStorage:WaitForChild("Ikony")) :: any
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby")) :: any
local Zem = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any
local buyEvent = ReplicatedStorage:WaitForChild("BuyEvent") :: RemoteEvent
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent") :: RemoteEvent
local site = workspace:WaitForChild("Site")

-- Barvy podle README bod 40: zelená potvrzuje, zlatá body/výběr, červená zavírá, hnědá vybírá, šedá zamčeno.
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local HEAVY, MEDIUM = Font.new(FAMILY, Enum.FontWeight.ExtraBold), Font.new(FAMILY, Enum.FontWeight.Medium)
local WHITE, INK = Color3.new(1, 1, 1), Color3.fromRGB(52, 29, 17)
local CREAM = Color3.fromRGB(250, 241, 220)
local GREEN, GOLD, RED = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 214, 80), Color3.fromRGB(214, 66, 58)
local BROWN, GREY = Color3.fromRGB(164, 106, 62), Color3.fromRGB(122, 124, 126)
local CHANGE = Color3.fromRGB(255, 230, 150) -- řádek „před -> po“

local STRIP_TIME = 25 -- po kolika sekundách se pruh během kola sám schová
local TUTORIAL_LINE = "Upgrades make you stronger. Pick one!"
local ROMAN = { "I", "II", "III", "IV", "V" }

-- Pomocníci stromu (s náhradou, kdyby je druhý skript ještě neměl) ----------------------------------------
local function maxRank(node: any): number
	return node.maxRank or 1
end

local function rankOf(id: string): number
	if typeof(Vylepseni.rank) == "function" then
		local ok, value = pcall(Vylepseni.rank, player, id)
		if ok and typeof(value) == "number" then
			return value
		end
	end
	return if Vylepseni.owned(player)[id] then 1 else 0
end

local function canBuy(node: any): boolean
	local ok, value = pcall(Vylepseni.canBuy, player, node)
	return ok and value == true
end

local function points(): number
	return player:GetAttribute("Pointy") or 0
end

-- "Strong Arms II": římské číslo jen u uzlů, které mají víc stupňů.
local function titleOf(node: any): string
	if maxRank(node) <= 1 then
		return node.name
	end
	return `{node.name} {ROMAN[rankOf(node.id) + 1] or tostring(rankOf(node.id) + 1)}`
end

-- Co se změní: "Hands carry 3 → 5". Hodnoty z Vylepseni.preview, jinak spočítané z node.effects.
local function changeLines(node: any): { string }
	local list: any = nil
	if typeof(Vylepseni.preview) == "function" then
		local ok, value = pcall(Vylepseni.preview, player, node.id)
		if ok and typeof(value) == "table" then
			list = value
		end
	end
	if not list then
		list = {}
		for stat, amount in node.effects do
			local before = Vylepseni.value(player, stat) or 0
			table.insert(list, { stat = stat, before = before, after = before + amount })
		end
	end
	local lines = {}
	for _, item in list do
		local def = StromData.STATS[item.stat or ""]
		local function show(value: any): string
			if typeof(value) == "string" then
				return value
			elseif typeof(item.show) == "function" then
				local ok, text = pcall(item.show, value)
				if ok then
					return tostring(text)
				end
			elseif def and typeof(value) == "number" then
				return def.show(value)
			end
			return tostring(value)
		end
		local name = item.name or (def and def.name) or tostring(item.stat)
		table.insert(lines, `{name} {show(item.before)} → {show(item.after)}`)
	end
	return lines
end

-- Kolik stupňů už hráč celkem má (START se nepočítá).
local function ownedCount(): number
	local count = 0
	for _, node in StromData.NODES do
		if node.id ~= "start" then
			count += rankOf(node.id)
		end
	end
	return count
end

-- Nový hráč nebo tutoriál: dostane vysvětlující větu a hlavně levná, raná vylepšení.
local function isNewbie(): boolean
	local built = Stavby.LIST[site:GetAttribute("Building") or ""]
	local inTutorial = built ~= nil and built.tutorial == true and not player:GetAttribute("VLobby")
	return inTutorial or player:GetAttribute("TutorialStart") == true or not Stavby.tutorialDone(player) or ownedCount() < 4
end

-- Výběr tří možností: každá z jiné větve, když to jde. Levné a rané mají přednost, trocha náhody pro pestrost.
local function chooseOptions(): { any }
	local newbie = isNewbie()
	local scored = {}
	for _, node in StromData.NODES do
		if node.id ~= "start" and rankOf(node.id) < maxRank(node) and canBuy(node) then
			local score = node.price * 4 + node.level * (if newbie then 0.6 else 0.15) + rankOf(node.id) * 1.5 + math.random() * 1.2
			table.insert(scored, { node = node, score = score })
		end
	end
	table.sort(scored, function(a, b)
		return a.score < b.score
	end)
	local picked, usedBranch, usedNode = {}, {}, {}
	for _, entry in scored do
		local branch = entry.node.branch or ""
		if #picked < 3 and not usedBranch[branch] then
			usedBranch[branch] = true
			usedNode[entry.node.id] = true
			table.insert(picked, entry.node)
		end
	end
	for _, entry in scored do -- méně větví než tři: doplní další z těch samých
		if #picked < 3 and not usedNode[entry.node.id] then
			usedNode[entry.node.id] = true
			table.insert(picked, entry.node)
		end
	end
	return picked
end

-- Zvuky (Audio API jako ve StromClient) -----------------------------------------------------------------
local output = Instance.new("AudioDeviceOutput")
output.Name = "VolbaZvuky"
output.Parent = SoundService
local function newSound(id: string, volume: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset, audio.Volume = "rbxassetid://" .. id, volume
	audio.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = audio, output
	wire.Parent = audio
	return audio
end
local SOUNDS = { click = newSound("111764646352235", 0.5), coins = newSound("9113849583", 0.6), refuse = newSound("111764646352235", 0.4) }
SOUNDS.refuse.PlaybackSpeed = 0.6
local function play(name: string)
	if player:GetAttribute("Nast_zvuky") ~= 2 then
		SOUNDS[name].TimePosition = 0
		SOUNDS[name]:Play()
	end
end

-- Kreslení ------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "VolbaHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 7 -- nad KonecHud (5) a TutorialHud (6), pod stromem (10)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function write(parent: Instance, position: UDim2, size: UDim2, textSize: number, font: Font, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3 = font, textSize, color
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = ""
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 1.5, INK
	stroke.Parent = label
	return label
end

local function slabButton(parent: Instance, position: UDim2, size: UDim2, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Position, button.Size = position, size
	button.BackgroundColor3, button.BorderSizePixel = color, 0
	button.FontFace, button.TextColor3, button.TextSize, button.Text = HEAVY, WHITE, 22, ""
	button.Parent = parent
	Zem.slab(button)
	-- zlatý obrys pro výběr ovladačem (zlatá = výběr)
	local ring = Instance.new("Frame")
	ring.BackgroundTransparency = 1
	ring.Size, ring.Position = UDim2.new(1, 10, 1, 10), UDim2.fromOffset(-5, -5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 4, GOLD
	stroke.Parent = ring
	button.SelectionImageObject = ring
	return button
end

local function keyChip(parent: Instance, position: UDim2, size: number, text: string): TextLabel
	local chip = Instance.new("TextLabel")
	chip.Position, chip.Size = position, UDim2.fromOffset(size, size)
	chip.BackgroundColor3, chip.BorderSizePixel = CREAM, 0
	chip.FontFace, chip.TextSize, chip.TextColor3, chip.Text = HEAVY, math.floor(size * 0.62), INK, text
	chip.ZIndex = 3
	chip.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = chip
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.ApplyStrokeMode = 1.5, INK, Enum.ApplyStrokeMode.Border
	stroke.Parent = chip
	return chip
end

local function icon(parent: Instance, position: UDim2, size: number): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Position, image.Size = position, UDim2.fromOffset(size, size)
	image.ScaleType = Enum.ScaleType.Fit
	image.ZIndex = 2
	image.Parent = parent
	return image
end

local function setIcon(image: ImageLabel, node: any)
	if not Ikony.apply(image, node.icon) then
		image.Image = ""
	end
end

-- Velká karta (lobby, konec stavby, na ovladači i během kola) -------------------------------------------------
local FULL_SIZE = Vector2.new(780, 336)
local full = Instance.new("Frame")
full.Name = "Karta"
full.Size = UDim2.fromOffset(FULL_SIZE.X, FULL_SIZE.Y)
full.AnchorPoint, full.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
full.BackgroundColor3, full.BorderSizePixel = Color3.fromRGB(104, 60, 33), 0
full.Active = true
full.Visible = false
full.SelectionGroup = true
for _, side in { "Up", "Down", "Left", "Right" } do
	(full :: any)["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop -- ovladač zůstane v kartě
end
full.Parent = gui
Zem.earth(full, "stred")
local fullScale = Instance.new("UIScale")
fullScale.Parent = full

local fullTitle = write(full, UDim2.fromOffset(24, 8), UDim2.new(1, -230, 0, 38), 32, HEAVY, WHITE)
fullTitle.Text = "PICK AN UPGRADE"
fullTitle.TextWrapped = false
local fullPoints = write(full, UDim2.new(1, -210, 0, 12), UDim2.fromOffset(186, 32), 24, HEAVY, GOLD, Enum.TextXAlignment.Right)
local fullInfo = write(full, UDim2.fromOffset(24, 46), UDim2.new(1, -48, 0, 22), 18, MEDIUM, WHITE)

local CARD_W, CARD_H, CARD_Y = 236, 196, 76
local fullCards = {}
for index = 1, 3 do
	local x = 24 + (index - 1) * (CARD_W + 12)
	local button = slabButton(full, UDim2.fromOffset(x, CARD_Y), UDim2.fromOffset(CARD_W, CARD_H), BROWN)
	button.Name = "Volba" .. index
	local pop = Instance.new("UIScale")
	pop.Parent = button
	local chip = keyChip(button, UDim2.fromOffset(10, 10), 30, tostring(index))
	local image = icon(button, UDim2.new(0.5, -38, 0, 10), 76)
	local name = write(button, UDim2.fromOffset(10, 88), UDim2.new(1, -20, 0, 28), 24, HEAVY, WHITE, Enum.TextXAlignment.Center)
	name.TextScaled, name.TextWrapped = true, false
	local info = write(button, UDim2.fromOffset(12, 118), UDim2.new(1, -24, 0, 36), 15, MEDIUM, WHITE, Enum.TextXAlignment.Center)
	info.TextYAlignment = Enum.TextYAlignment.Top
	local change = write(button, UDim2.fromOffset(10, 156), UDim2.new(1, -20, 0, 34), 17, HEAVY, CHANGE, Enum.TextXAlignment.Center)
	change.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.Parent = change
	for _, event in { button.MouseEnter, button.SelectionGained } do
		event:Connect(function()
			TweenService:Create(pop, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1.04 }):Play()
		end)
	end
	for _, event in { button.MouseLeave, button.SelectionLost } do
		event:Connect(function()
			TweenService:Create(pop, TweenInfo.new(0.16), { Scale = 1 }):Play()
		end)
	end
	fullCards[index] = { button = button, pop = pop, chip = chip, image = image, name = name, info = info, change = change }
end

local laterButton = slabButton(full, UDim2.new(1, -184, 1, -54), UDim2.fromOffset(160, 42), RED)
laterButton.Name = "Later"
laterButton.Text = "LATER"
laterButton.Modal = false -- zapíná se při otevření, uvolní myš zamčenou pohledem z první osoby
local fullHint = write(full, UDim2.new(0, 24, 1, -50), UDim2.new(1, -230, 0, 34), 17, MEDIUM, WHITE)
fullHint.TextYAlignment = Enum.TextYAlignment.Center

-- Malý pruh během kola (vlevo uprostřed, na dotyku pod penězi) -------------------------------------------------
local STRIP_W, ROW_H = 300, 62
local strip = Instance.new("Frame")
strip.Name = "Pruh"
strip.BackgroundTransparency = 1
strip.Size = UDim2.fromOffset(STRIP_W, 58 + 3 * (ROW_H + 6))
strip.AnchorPoint, strip.Position = Vector2.new(0, 0.5), UDim2.new(0, 14, 0.48, 0)
strip.Visible = false
strip.Parent = gui
local stripScale = Instance.new("UIScale")
stripScale.Parent = strip
local stripTitle = write(strip, UDim2.fromOffset(2, 0), UDim2.new(1, -40, 0, 26), 22, HEAVY, WHITE)
stripTitle.TextWrapped = false
local stripHint = write(strip, UDim2.fromOffset(2, 26), UDim2.new(1, -4, 0, 26), 15, MEDIUM, WHITE)
stripHint.TextYAlignment = Enum.TextYAlignment.Top
local stripClose = slabButton(strip, UDim2.new(1, -32, 0, 0), UDim2.fromOffset(32, 30), RED)
stripClose.Text, stripClose.TextSize = "X", 18
local stripRows = {}
for index = 1, 3 do
	local button = slabButton(strip, UDim2.fromOffset(0, 58 + (index - 1) * (ROW_H + 6)), UDim2.fromOffset(STRIP_W, ROW_H), BROWN)
	button.Name = "Volba" .. index
	button.Selectable = false -- během kola ovladač nesmí skákat do pruhu
	local chip = keyChip(button, UDim2.fromOffset(8, 16), 30, tostring(index))
	local image = icon(button, UDim2.fromOffset(44, 7), 48)
	local name = write(button, UDim2.fromOffset(98, 6), UDim2.new(1, -106, 0, 26), 19, HEAVY, WHITE)
	name.TextScaled, name.TextWrapped = true, false
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 19
	limit.Parent = name
	local change = write(button, UDim2.fromOffset(98, 32), UDim2.new(1, -106, 0, 22), 15, HEAVY, CHANGE)
	change.TextScaled, change.TextWrapped = true, false
	local limit2 = Instance.new("UITextSizeConstraint")
	limit2.MaxTextSize = 15
	limit2.Parent = change
	stripRows[index] = { button = button, chip = chip, image = image, name = name, change = change }
end

-- Stav ------------------------------------------------------------------------------------------------
local options: { any } = {}
local mode: string? = nil -- nil = nic, "full" = velká karta, "strip" = pruh
local fullAtEnd = false -- velká karta nad oknem WHAT'S NEXT?
local busy = false -- čeká se na odpověď serveru
local pending: string? = nil
local answer: string? = nil -- "ok" / důvod odmítnutí
local stripUntil = 0
local lobbyDismissed = false -- LATER v lobby: znovu až s novým bodem nebo po návratu do lobby

local function inRound(): boolean
	local phase = site:GetAttribute("Phase")
	return (phase == "Dig" or phase == "Build" or phase == "Water") and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne")
end

local function inLobby(): boolean
	return player:GetAttribute("VLobby") == true and not player:GetAttribute("NaZakladne")
end

local function konecWindow(): GuiObject?
	local hud = playerGui:FindFirstChild("KonecHud")
	local window = hud and hud:FindFirstChild("Okno")
	return if window and window:IsA("GuiObject") and window.Visible then window else nil
end

-- Je otevřené něco jiného, přes co se karta nesmí ukázat?
local function blocked(): boolean
	if player:GetAttribute("VyberOtevren") or player:GetAttribute("TutorialStart") or player:GetAttribute("Odchazi") or player:GetAttribute("Zapaluje") then
		return true
	end
	local menu = playerGui:FindFirstChild("MenuHud")
	local window = menu and menu:FindFirstChild("Okno")
	if window and (window :: GuiObject).Visible then
		return true
	end
	local banner = menu and menu:FindFirstChild("NovyLevel")
	if banner and (banner :: GuiObject).Visible then
		return true
	end
	local tree = playerGui:FindFirstChild("StromGui")
	if tree and (tree :: ScreenGui).Enabled then
		return true
	end
	local tutorial = playerGui:FindFirstChild("TutorialHud")
	local welcome = tutorial and tutorial:FindFirstChild("Okno")
	if welcome and (welcome :: GuiObject).Visible then
		return true
	end
	return false
end

local function inputKind(): Enum.PreferredInput
	return UserInputService.PreferredInput
end

-- Vstup: 1/2/3 a X na ovladači, jen když je pruh vidět (vlastní kontext s vyšší prioritou) ----------------------------
local context = Instance.new("InputContext")
context.Name = "VolbaContext"
context.Priority = 2000
context.Sink = true
context.Enabled = false
context.Parent = script
local function action(name: string, keys: { Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	new.Parent = context
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = new
	end
	return new
end
local pickActions = {
	action("Volba1", { Enum.KeyCode.One, Enum.KeyCode.KeypadOne }),
	action("Volba2", { Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo }),
	action("Volba3", { Enum.KeyCode.Three, Enum.KeyCode.KeypadThree }),
}
local padAction = action("VolbaOvladac", { Enum.KeyCode.ButtonX })

-- Vykreslení -----------------------------------------------------------------------------------------------
local function pointsText(): string
	local left = points()
	return `{left} {if left == 1 then "POINT" else "POINTS"}`
end

local function fill()
	local newbie = isNewbie()
	local input = inputKind()
	local keys = input == Enum.PreferredInput.KeyboardAndMouse
	fullPoints.Text = pointsText()
	fullInfo.Text = if newbie then TUTORIAL_LINE else "Every point buys one upgrade. Pick what helps you most."
	fullInfo.TextColor3 = if newbie then GOLD else WHITE
	fullHint.Text = if input == Enum.PreferredInput.Gamepad then "A: take it   B: later" elseif input == Enum.PreferredInput.Touch then "Tap a card to take it" else "Click a card or press 1, 2, 3"
	stripTitle.Text = `PICK AN UPGRADE  {pointsText()}`
	stripHint.Text = if newbie then TUTORIAL_LINE elseif input == Enum.PreferredInput.Gamepad then "Press X to choose" elseif input == Enum.PreferredInput.Touch then "Tap one to take it" else "Press 1, 2 or 3"
	stripHint.TextColor3 = if newbie then GOLD else WHITE
	for index = 1, 3 do
		local node = options[index]
		local card, row = fullCards[index], stripRows[index]
		card.button.Visible, row.button.Visible = node ~= nil, node ~= nil
		card.chip.Visible, row.chip.Visible = keys, keys
		if node then
			local lines = changeLines(node)
			setIcon(card.image, node)
			setIcon(row.image, node)
			card.name.Text, row.name.Text = titleOf(node), titleOf(node)
			card.info.Text = node.text
			card.change.Text = table.concat(lines, "\n")
			row.change.Text = lines[1] or node.text
			card.button.BackgroundColor3, row.button.BackgroundColor3 = BROWN, BROWN
		end
	end
	-- s jednou nebo dvěma možnostmi jsou karty uprostřed
	local count = math.max(#options, 1)
	local start = (FULL_SIZE.X - (count * CARD_W + (count - 1) * 12)) / 2
	for index = 1, 3 do
		fullCards[index].button.Position = UDim2.fromOffset(start + (index - 1) * (CARD_W + 12), CARD_Y)
	end
	strip.Size = UDim2.fromOffset(STRIP_W, 58 + #options * (ROW_H + 6))
end

-- Rozložení podle obrazovky a okna WHAT'S NEXT? ---------------------------------------------------------------
local function layout()
	local screen = gui.AbsoluteSize
	if screen.X < 2 then
		return
	end
	local input = inputKind()
	local touch = input == Enum.PreferredInput.Touch
	if mode == "full" then
		local konec = if fullAtEnd then konecWindow() else nil
		if konec then
			-- nad oknem WHAT'S NEXT? (tráva nad kartou potřebuje asi 34 px)
			local bottom = konec.AbsolutePosition.Y - 46
			local space = math.max(bottom - 40, 120)
			fullScale.Scale = math.min(1, (screen.X - 24) / FULL_SIZE.X, space / FULL_SIZE.Y)
			full.AnchorPoint = Vector2.new(0.5, 1)
			full.Position = UDim2.new(0.5, 0, 0, bottom)
		else
			fullScale.Scale = math.min(1.15, (screen.X - 24) / FULL_SIZE.X, (screen.Y - 60) / (FULL_SIZE.Y + 40))
			full.AnchorPoint = Vector2.new(0.5, 0.5)
			full.Position = UDim2.new(0.5, 0, 0.5, 14)
		end
	elseif mode == "strip" then
		local fit = math.clamp(math.min(screen.X / 1150, screen.Y / 640), 0.6, 1.1)
		if touch then
			-- vlevo dole je páčka na chození, pruh jde nahoru pod peníze a tlačítko Leave
			local menu = playerGui:FindFirstChild("MenuHud")
			local below = (menu and menu:GetAttribute("PodPenezi")) or 90
			stripScale.Scale = fit * 1.1
			strip.AnchorPoint = Vector2.new(0, 0)
			strip.Position = UDim2.fromOffset(14, below + 52)
		else
			stripScale.Scale = fit
			strip.AnchorPoint = Vector2.new(0, 0.5)
			strip.Position = UDim2.new(0, 14, 0.48, 0)
		end
	end
end

-- Otevření a zavření ---------------------------------------------------------------------------------------
local function restoreSelection()
	local object = GuiService.SelectedObject
	if object and object:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	-- vrátí ovladač do okna WHAT'S NEXT?, pokud je otevřené
	local konec = konecWindow()
	local again = konec and konec:FindFirstChild("again", true)
	if again and inputKind() == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = again :: GuiObject
	end
end

local function close()
	if mode == "full" then
		laterButton.Modal = false -- myš se hned vrátí do hry
		full.Visible = false
		restoreSelection()
	end
	strip.Visible = false
	context.Enabled = false
	mode = nil
	fullAtEnd = false
end

local function open(kind: string, atEnd: boolean?): boolean
	if busy or points() < 1 then
		return false
	end
	options = chooseOptions()
	if #options == 0 then
		return false
	end
	if mode == "full" and kind == "strip" then
		return false -- velká karta už je otevřená
	end
	if mode and mode ~= kind then
		close()
	end
	mode = kind
	fullAtEnd = atEnd == true
	fill()
	layout()
	if kind == "full" then
		strip.Visible = false
		context.Enabled = false
		laterButton.Modal = true
		if not full.Visible then
			full.Visible = true
			local goal = fullScale.Scale
			fullScale.Scale = goal * 0.85
			TweenService:Create(fullScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = goal }):Play()
		end
		if inputKind() == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = fullCards[1].button
		end
	else
		strip.Visible = true
		context.Enabled = true
		stripUntil = os.clock() + STRIP_TIME
	end
	return true
end

-- Nákup -----------------------------------------------------------------------------------------------------
local function pick(index: number)
	local node = options[index]
	if busy or not node or not mode then
		return
	end
	local card = if mode == "full" then fullCards[index] else stripRows[index]
	busy, pending, answer = true, node.id, nil
	buyEvent:FireServer(node.id)
	play("click")
	local limit = os.clock() + 3
	repeat
		task.wait()
	until answer or os.clock() > limit
	local result = answer
	pending = nil
	if result == "ok" then
		play("coins")
		card.button.BackgroundColor3 = GREEN -- potvrzení
		card.name.Text = "GOT IT!"
		if card.pop then
			card.pop.Scale = 1.12
			TweenService:Create(card.pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		task.wait(0.7)
		busy = false
		local kind = mode
		if kind and points() >= 1 and open(kind, fullAtEnd) then
			return -- další trojice
		end
		busy = true -- až do zavření, ať hlavní smyčka kartu nezavře před zprávou
		if kind == "full" then
			fullTitle.Text = "ALL POINTS SPENT!"
			task.wait(0.9)
			fullTitle.Text = "PICK AN UPGRADE"
		end
		busy = false
		close()
	else
		play("refuse")
		busy = false
		local reason = if typeof(result) == "string" and result ~= "" then result else "Try again in a moment"
		if mode == "full" then
			fullInfo.Text, fullInfo.TextColor3 = reason, Color3.fromRGB(255, 150, 130)
		else
			stripHint.Text, stripHint.TextColor3 = reason, Color3.fromRGB(255, 150, 130)
		end
		card.button.BackgroundColor3 = GREY
		task.wait(1.2)
		if mode and not busy then
			open(mode, fullAtEnd) -- nová nabídka, odmítnutý uzel se už asi nenabídne
		end
	end
end

-- Odpověď serveru: změna stromu = koupeno, PowerEvent "Refused" = odmítnuto
local lastStrom = player:GetAttribute("Strom")
player:GetAttributeChangedSignal("Strom"):Connect(function()
	local now = player:GetAttribute("Strom")
	if pending and now ~= lastStrom then
		answer = "ok"
	end
	lastStrom = now
end)
powerEvent.OnClientEvent:Connect(function(kind: any, id: any, reason: any)
	if kind == "Refused" and pending and id == pending then
		answer = if typeof(reason) == "string" then reason else ""
	end
end)

for index = 1, 3 do
	fullCards[index].button.Activated:Connect(function()
		task.spawn(pick, index)
	end)
	stripRows[index].button.Activated:Connect(function()
		task.spawn(pick, index)
	end)
	pickActions[index].Pressed:Connect(function()
		if mode == "strip" and not UserInputService:GetFocusedTextBox() then
			task.spawn(pick, index)
		end
	end)
end
-- velká karta: klávesy 1/2/3 přes obyčejný vstup (kontext pruhu je vypnutý, myš je volná)
UserInputService.InputBegan:Connect(function(input, processed)
	if mode ~= "full" or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.ButtonB and not busy then -- B zavírá i při výběru ovladačem (processed bývá true)
		lobbyDismissed = inLobby()
		close()
		return
	elseif processed then
		return
	end
	local index = if input.KeyCode == Enum.KeyCode.One then 1 elseif input.KeyCode == Enum.KeyCode.Two then 2 elseif input.KeyCode == Enum.KeyCode.Three then 3 else nil
	if index then
		task.spawn(pick, index)
	elseif input.KeyCode == Enum.KeyCode.ButtonB and not busy then
		lobbyDismissed = inLobby()
		close()
	end
end)
padAction.Pressed:Connect(function()
	if mode == "strip" and not busy then
		open("full") -- na ovladači se vybírá ve velké kartě
	end
end)
laterButton.Activated:Connect(function()
	if not busy then
		lobbyDismissed = inLobby()
		close()
	end
end)
stripClose.Activated:Connect(function()
	if not busy then
		close()
	end
end)

-- Kdy nabídnout -------------------------------------------------------------------------------------------------
-- Během kola: po každém dokončeném kroku stavby (Site.Step) a při novém bodu. Jen malý pruh.
local stripRequest = 0
local function offerStrip(delay: number)
	stripRequest += 1
	local mine = stripRequest
	task.delay(delay, function() -- bod za krok může přijít o chvilku později
		if mine ~= stripRequest or not inRound() or mode == "full" then
			return
		end
		local limit = os.clock() + 8
		while blocked() and os.clock() < limit do
			task.wait(0.5)
		end
		if mine == stripRequest and inRound() and not blocked() then
			open("strip")
		end
	end)
end

-- V lobby: velká karta, jednou za příchod do lobby nebo po novém bodu. LATER ji odloží.
local lobbyRequest = 0
local function offerLobby(delay: number)
	lobbyRequest += 1
	local mine = lobbyRequest
	task.delay(delay, function()
		local limit = os.clock() + 60
		while mine == lobbyRequest and os.clock() < limit and (blocked() or player:GetAttribute("VPoli") == true) do
			task.wait(0.5)
		end
		if mine == lobbyRequest and inLobby() and not lobbyDismissed and not blocked() and not mode then
			open("full")
		end
	end)
end

local lastStep = site:GetAttribute("Step") or 0
site:GetAttributeChangedSignal("Step"):Connect(function()
	local step = site:GetAttribute("Step") or 0
	if step > lastStep and inRound() then
		offerStrip(1.5)
	end
	lastStep = step
end)

local lastPoints = points()
player:GetAttributeChangedSignal("Pointy"):Connect(function()
	local now = points()
	if pending and now < lastPoints then
		answer = "ok" -- bod ubyl = koupeno (stupně se možná ukládají jinam než do atributu Strom)
	end
	if now > lastPoints then
		if inRound() then
			offerStrip(0.8)
		elseif inLobby() then
			lobbyDismissed = false
			offerLobby(2)
		end
	end
	lastPoints = now
	if mode and not busy then
		fullPoints.Text = pointsText()
		stripTitle.Text = `PICK AN UPGRADE  {pointsText()}`
	end
end)

player:GetAttributeChangedSignal("VLobby"):Connect(function()
	if inLobby() then
		if mode == "strip" then
			close()
		end
		lobbyDismissed = false
		offerLobby(4) -- po přeletu do lobby
	elseif mode == "full" and not fullAtEnd then
		close() -- začíná kolo
	end
end)

site:GetAttributeChangedSignal("Phase"):Connect(function()
	if mode == "strip" and not inRound() then
		close()
	end
end)

-- Konec stavby: velká karta nad oknem WHAT'S NEXT? (KonecClient), zavře se spolu s ním.
local function watchKonec(window: GuiObject)
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then
			task.delay(0.45, function() -- až okno vyjede
				if window.Visible and not busy and not player:GetAttribute("VLobby") then
					open("full", true)
				end
			end)
		elseif mode == "full" and fullAtEnd and not busy then
			close()
		end
	end)
end
task.spawn(function()
	local hud = playerGui:WaitForChild("KonecHud", 30)
	local window = hud and hud:WaitForChild("Okno", 10)
	if window and window:IsA("GuiObject") then
		watchKonec(window)
	end
end)

-- Připomínka: odznak u ikonky UPGRADE TREE jemně pulzuje, dokud má hráč body a karta je zavřená.
local pulse: UIScale? = nil
local function findBadge(): GuiObject?
	local menu = playerGui:FindFirstChild("MenuHud")
	local tile = menu and menu:FindFirstChild("right") and menu.right:FindFirstChild("Obchod")
	local inner = tile and tile:FindFirstChild("Obsah")
	if not inner then
		return nil
	end
	for _, child in inner:GetChildren() do
		if child:IsA("TextLabel") and child.Position == UDim2.fromOffset(101, 9) then
			return child
		end
	end
	return nil
end
task.spawn(function()
	local grow = false
	while true do
		task.wait(0.6)
		if not pulse or not pulse.Parent then
			local badge = findBadge()
			if badge then
				pulse = Instance.new("UIScale")
				;(pulse :: UIScale).Name = "VolbaPuls"
				;(pulse :: UIScale).Parent = badge
			end
		end
		if pulse then
			grow = not grow and points() >= 1 and mode == nil
			TweenService:Create(pulse, TweenInfo.new(0.55, Enum.EasingStyle.Sine), { Scale = if grow then 1.3 else 1 }):Play()
		end
	end
end)

-- Hlavní smyčka: rozložení, schování pruhu, změna ovládání ----------------------------------------------------------------
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if mode and not busy then
		fill()
	end
end)

-- první nabídka po načtení uložené hry
task.spawn(function()
	local limit = os.clock() + 20
	while player:GetAttribute("StromStav") == nil and os.clock() < limit do
		task.wait(0.5)
	end
	lastPoints = points()
	if inLobby() then
		offerLobby(5)
	end
end)

while true do
	if mode then
		layout()
		if mode == "strip" and not busy and (os.clock() > stripUntil or not inRound()) then
			close()
		elseif mode == "strip" and blocked() then
			strip.Visible, context.Enabled = false, false -- menu nebo strom přes pruh, schová se
		elseif mode == "strip" then
			strip.Visible, context.Enabled = true, true
		elseif mode == "full" and not busy and points() < 1 then
			close()
		end
	end
	task.wait(0.1)
end
