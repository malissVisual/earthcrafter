-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- UPGRADES: přehledné menu vylepšení (přání majitele 2026-12-27, nahrazuje strom StromClient + StromVzhled).
-- Okno ze země (Zem.earth), 5 záložek podle větví, v každé mřížka kamenných karet seřazená podle levelu.
-- Bod stupeň ODEMKNE, mince ho KOUPÍ: tlačítko na kartě pošle BuyEvent(id), server sám pozná, co udělat.
-- Otevírá ho MenuClient (klávesa B, ovladač Y, ikonka UPGRADES vpravo, peníze): menu je vidět, když je okno MenuHud.Okno
-- otevřené a MenuHud má atribut Stranka = "Obchod". Okno MenuClientu dál drží stav „menu otevřené“ (kopání stojí,
-- ikonky a peníze jsou schované), jen samo není vidět. Zavírá X, ovladač B (akce Zavrit), znovu B, nebo menu Robloxu (Esc).
-- Nic se samo neotevírá (přání majitele: během hry nic nesmí vyskakovat), jen odznak na ikonce v MenuClient.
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
local Zem = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any
local buyEvent = ReplicatedStorage:WaitForChild("BuyEvent") :: RemoteEvent
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent") :: RemoteEvent
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local closeAction = inputs:WaitForChild("MenuContext"):WaitForChild("Zavrit")

-- Barvy podle README bod 40: zelená potvrzuje/odemyká, zlatá peníze a výběr, červená zavírá, hnědá vybírá, šedá zamčeno.
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local HEAVY, MEDIUM = Font.new(FAMILY, Enum.FontWeight.ExtraBold), Font.new(FAMILY, Enum.FontWeight.Medium)
local WHITE, INK = Color3.new(1, 1, 1), Color3.fromRGB(52, 29, 17)
local DARK, CREAM, SAND = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220), Color3.fromRGB(232, 214, 178)
local BROWN, TEXT_BROWN = Color3.fromRGB(164, 106, 62), Color3.fromRGB(120, 80, 48)
local GREEN, GOLD, RED, GREY = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 214, 80), Color3.fromRGB(214, 66, 58), Color3.fromRGB(150, 146, 140)
local LIGHT_GREEN, CHANGE_GREEN = Color3.fromRGB(120, 230, 96), Color3.fromRGB(48, 118, 36)
local CARD_LOCKED, CARD_MAX = Color3.fromRGB(196, 188, 176), Color3.fromRGB(208, 228, 182)

local NEW_PLAYER_HINT = "Points unlock upgrades, coins buy them. Get points by finishing build steps."
local CARD_H = 186

-- Zvuky (Audio API stejně jako dřív StromClient) ------------------------------------------------------------
local output = Instance.new("AudioDeviceOutput")
output.Name = "UpgradeZvuky"
output.Parent = SoundService
local function newSound(id: string, volume: number, speed: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset, audio.Volume, audio.PlaybackSpeed = "rbxassetid://" .. id, volume, speed
	audio.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = audio, output
	wire.Parent = audio
	return audio
end
local SOUNDS = {
	tap = newSound("122966251252708", 0.3, 1),
	click = newSound("111764646352235", 0.5, 1),
	refuse = newSound("111764646352235", 0.5, 0.6),
	coins = newSound("9113849583", 0.6, 1),
	big = newSound("72113358333237", 0.7, 1),
}
local function play(name: string)
	if player:GetAttribute("Nast_zvuky") ~= 2 then
		SOUNDS[name].TimePosition = 0
		SOUNDS[name]:Play()
	end
end

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

-- Pomocníci ----------------------------------------------------------------------------------------------
local function points(): number
	return player:GetAttribute("Pointy") or 0
end

local function money(value: number): string
	return "$" .. StromData.commas(math.floor(value))
end

local function roman(rank: number): string
	return StromData.ROMAN[rank] or tostring(rank)
end

local function pointWord(count: number): string
	return if count == 1 then "POINT" else "POINTS"
end

local function stateOf(node: any): string
	local ok, _, why = pcall(Vylepseni.canBuy, player, node)
	return if ok and typeof(why) == "string" then why else "locked"
end

local function ready(state: string): boolean
	return state == "unlock" or state == "buy"
end

-- „Hands carry 3 → 5“. U uzlu, který ještě není na řadě, spočítá změnu stupně I sám.
local function changeText(node: any, state: string): string
	local parts = {}
	if state == "max" then
		for stat in node.effects do
			local def = StromData.STATS[stat]
			if def then
				table.insert(parts, `{def.name} {def.show(Vylepseni.value(player, stat))}`)
			end
		end
		return table.concat(parts, "  ·  ")
	end
	local ok, list = pcall(Vylepseni.preview, player, node.id)
	if ok and typeof(list) == "table" and #list > 0 then
		for _, item in list do
			table.insert(parts, `{item.name} {item.beforeText} → {item.afterText}`)
		end
	else
		local rank = math.min(Vylepseni.rank(player, node.id) + 1, node.maxRank)
		for stat, amount in node.rankEffects[rank] or node.effects do
			local def = StromData.STATS[stat]
			if def then
				local before = Vylepseni.value(player, stat)
				table.insert(parts, `{def.name} {def.show(before)} → {def.show(before + amount)}`)
			end
		end
	end
	return table.concat(parts, "  ·  ")
end

-- Soused, který musí hráč koupit dřív (nejnižší level mezi spojenými uzly).
local function neighbourName(node: any): string?
	local best: any = nil
	for _, id in node.links do
		local other = StromData.BY_ID[id]
		if other and other.id ~= "start" and other.level <= node.level and (not best or other.level < best.level) then
			best = other
		end
	end
	return best and best.name
end

-- Kreslení -------------------------------------------------------------------------------------------------
local dim = Instance.new("ScreenGui")
dim.Name = "UpgradeStin"
dim.ResetOnSpawn, dim.Enabled, dim.DisplayOrder = false, false, 10
dim.ScreenInsets = Enum.ScreenInsets.None
dim.Parent = playerGui
local shade = Instance.new("Frame")
shade.Size = UDim2.fromScale(1, 1)
shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel = Color3.fromRGB(14, 9, 6), 0.35, 0
shade.Active = true -- klik vedle okna nepropadne do hry
shade.Parent = dim

local gui = Instance.new("ScreenGui")
gui.Name = "UpgradeMenu"
gui.ResetOnSpawn, gui.Enabled, gui.DisplayOrder = false, false, 11
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function write(parent: Instance, position: UDim2, size: UDim2, textSize: number, font: Font, color: Color3, align: Enum.TextXAlignment?, stroke: number?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3 = font, textSize, color
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	if stroke then
		local line = Instance.new("UIStroke")
		line.Thickness, line.Color = stroke, INK
		line.Parent = label
	end
	return label
end

local function fit(label: TextLabel, max: number)
	label.TextScaled, label.TextWrapped = true, false
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = max
	cap.Parent = label
end

local function corner(parent: Instance, radius: number)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius)
	item.Parent = parent
end

-- zlatý obrys pro výběr ovladačem (zlatá = výběr)
local function ring(button: GuiObject)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size, frame.Position = UDim2.new(1, 10, 1, 10), UDim2.fromOffset(-5, -5)
	corner(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 4, GOLD
	stroke.Parent = frame
	button.SelectionImageObject = frame
end

-- Kamenné tlačítko. Text píšeme do vlastního Text, Zem ho kreslí v dítěti Napis. Obrys písma se přepíná podle barvy.
local function slabButton(parent: Instance, position: UDim2, size: UDim2, color: Color3, text: string, textSize: number): TextButton
	local button = Instance.new("TextButton")
	button.Position, button.Size = position, size
	button.BackgroundColor3, button.BorderSizePixel = color, 0
	button.FontFace, button.TextSize, button.TextColor3, button.Text = HEAVY, textSize, WHITE, text
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Obrys"
	stroke.Thickness, stroke.Color, stroke.ApplyStrokeMode = 1.5, INK, Enum.ApplyStrokeMode.Contextual
	stroke.Parent = button
	button.Parent = parent
	Zem.slab(button)
	ring(button)
	local pop = Instance.new("UIScale")
	pop.Parent = button
	button.MouseEnter:Connect(function()
		play("tap")
		tween(pop, 0.16, { Scale = 1.04 }, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		tween(pop, 0.14, { Scale = 1 })
	end)
	return button
end

-- Zlaté tlačítko má tmavý text bez obrysu (jako VyberClient), ostatní bílý s obrysem.
local function paintButton(button: TextButton, color: Color3, text: string)
	button.BackgroundColor3 = color
	button.Text = text
	local gold = color == GOLD
	button.TextColor3 = if gold then INK else WHITE
	local napis = button:FindFirstChild("Napis")
	local stroke = napis and napis:FindFirstChild("Obrys") or button:FindFirstChild("Obrys")
	if stroke then
		(stroke :: UIStroke).Enabled = not gold
	end
end

local function iconImage(parent: Instance, position: UDim2, size: UDim2, id: string): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Ikona"
	image.BackgroundTransparency = 1
	image.Position, image.Size = position, size
	image.ScaleType = Enum.ScaleType.Fit
	image.ZIndex = 2
	image.Parent = parent
	if not Ikony.apply(image, id) then
		image.Image = ""
	end
	return image
end

local function pill(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3, frame.BackgroundTransparency, frame.BorderSizePixel = Color3.fromRGB(30, 18, 11), 0.15, 0
	corner(frame, 12)
	frame.Parent = parent
	return frame
end

-- Okno ------------------------------------------------------------------------------------------------------
local window = Instance.new("Frame")
window.Name = "Okno"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromOffset(900, 560)
window.BackgroundColor3, window.BorderSizePixel = Color3.fromRGB(104, 60, 33), 0
window.Active = true
window.SelectionGroup = true
for _, side in { "Up", "Down", "Left", "Right" } do
	(window :: any)["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop -- ovladač zůstane v okně
end
window.Parent = gui
Zem.earth(window, "okno")
local windowScale = Instance.new("UIScale")
windowScale.Parent = window

local title = write(window, UDim2.fromOffset(24, 6), UDim2.fromOffset(260, 46), 38, HEAVY, WHITE, nil, 2.5)
title.Text = "UPGRADES"

local pointsPill = pill(window)
pointsPill.Size = UDim2.fromOffset(160, 40)
iconImage(pointsPill, UDim2.fromOffset(4, 2), UDim2.fromOffset(36, 36), "crown")
local pointsText = write(pointsPill, UDim2.fromOffset(44, 0), UDim2.new(1, -52, 1, 0), 22, HEAVY, LIGHT_GREEN, nil, 1.5)
fit(pointsText, 22)
local pointsPop = Instance.new("UIScale")
pointsPop.Parent = pointsPill

local coinsPill = pill(window)
coinsPill.Size = UDim2.fromOffset(170, 40)
iconImage(coinsPill, UDim2.fromOffset(4, 2), UDim2.fromOffset(36, 36), "coins")
local coinsText = write(coinsPill, UDim2.fromOffset(44, 0), UDim2.new(1, -52, 1, 0), 22, HEAVY, GOLD, nil, 1.5)
fit(coinsText, 22)

local closeButton = slabButton(window, UDim2.fromOffset(0, 0), UDim2.fromOffset(50, 46), RED, "X", 26)
closeButton.Name = "Zavrit"
closeButton.Modal = true -- uvolní myš zamčenou pohledem z první osoby

local hint = write(window, UDim2.fromOffset(24, 0), UDim2.new(1, -48, 0, 26), 18, MEDIUM, WHITE, nil, 1.5)
fit(hint, 18)

-- Záložky -------------------------------------------------------------------------------------------------------
type Tab = { id: string, button: TextButton, image: ImageLabel, name: TextLabel, bar: Frame, badge: TextLabel, list: ScrollingFrame, grid: UIGridLayout }
local tabs: { Tab } = {}
local tabById: { [string]: Tab } = {}
for index, branchId in StromData.BRANCH_ORDER do
	local branch = StromData.BRANCHES[branchId]
	local button = slabButton(window, UDim2.new(), UDim2.fromOffset(160, 54), BROWN, "", 1)
	button.Name = "Zalozka_" .. branchId
	button.LayoutOrder = index
	local image = iconImage(button, UDim2.new(), UDim2.fromOffset(40, 40), branch.icon or ("branch_" .. branchId))
	local name = write(button, UDim2.new(), UDim2.new(), 22, HEAVY, WHITE, Enum.TextXAlignment.Left, 1.5)
	name.Text = branch.name
	fit(name, 22)
	name.ZIndex = 2
	local bar = Instance.new("Frame") -- barva větve
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position, bar.Size = UDim2.new(0.5, 0, 1, -5), UDim2.new(1, -24, 0, 5)
	bar.BackgroundColor3, bar.BorderSizePixel = branch.color, 0
	bar.ZIndex = 2
	corner(bar, 3)
	bar.Parent = button
	local badge = write(button, UDim2.new(1, -6, 0, 4), UDim2.fromOffset(26, 26), 17, HEAVY, INK, Enum.TextXAlignment.Center)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundTransparency, badge.BackgroundColor3 = 0, GOLD
	badge.ZIndex = 5
	badge.Visible = false
	corner(badge, 13)
	do
		local edge = Instance.new("UIStroke")
		edge.Thickness, edge.Color, edge.ApplyStrokeMode = 2, INK, Enum.ApplyStrokeMode.Border
		edge.Parent = badge
		local space = Instance.new("UIPadding")
		space.PaddingLeft, space.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
		space.Parent = badge
	end

	local list = Instance.new("ScrollingFrame")
	list.Name = "Karty_" .. branchId
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = CREAM
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Selectable = false
	list.Visible = false
	list.Parent = window
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 6), UDim.new(0, 14)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 10)
	padding.Parent = list
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.CellSize = UDim2.fromOffset(410, CARD_H)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list

	local tab = { id = branchId, button = button, image = image, name = name, bar = bar, badge = badge, list = list, grid = grid }
	table.insert(tabs, tab)
	tabById[branchId] = tab
end

-- Karty ----------------------------------------------------------------------------------------------------------
type Card = { node: any, frame: Frame, pop: UIScale, flash: Frame, name: TextLabel, rank: TextLabel, pips: { Frame }, info: TextLabel, change: TextLabel, button: TextButton, check: Frame, state: string }
local cards: { [string]: Card } = {}
local cardList: { Card } = {}

local function newPip(parent: Instance, index: number): Frame
	local pip = Instance.new("Frame")
	pip.Position, pip.Size = UDim2.fromOffset((index - 1) * 30, 0), UDim2.fromOffset(24, 14)
	pip.BorderSizePixel = 0
	corner(pip, 5)
	local edge = Instance.new("UIStroke")
	edge.Thickness, edge.Color, edge.ApplyStrokeMode = 2, TEXT_BROWN, Enum.ApplyStrokeMode.Border
	edge.Parent = pip
	pip.Parent = parent
	return pip
end

local function buildCard(node: any, order: number)
	local tab = tabById[node.branch]
	local frame = Instance.new("Frame")
	frame.Name = node.id
	frame.LayoutOrder = order
	frame.BackgroundColor3, frame.BorderSizePixel = SAND, 0
	frame.Parent = tab.list
	Zem.slab(frame)
	local pop = Instance.new("UIScale")
	pop.Parent = frame

	local holder = Instance.new("Frame") -- barevný podklad pod ikonou (barva větve)
	holder.Position, holder.Size = UDim2.fromOffset(14, 14), UDim2.fromOffset(88, 88)
	holder.BackgroundColor3, holder.BackgroundTransparency, holder.BorderSizePixel = node.color, 0.55, 0
	corner(holder, 14)
	holder.Parent = frame
	iconImage(holder, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), node.icon)

	local name = write(frame, UDim2.fromOffset(114, 12), UDim2.new(1, -128, 0, 28), 24, HEAVY, DARK)
	name.Text = node.name
	fit(name, 24)
	local pipRow = Instance.new("Frame")
	pipRow.BackgroundTransparency = 1
	pipRow.Position, pipRow.Size = UDim2.fromOffset(116, 46), UDim2.fromOffset(90, 14)
	pipRow.Parent = frame
	local pips = {}
	for index = 1, node.maxRank do
		pips[index] = newPip(pipRow, index)
	end
	local rank = write(frame, UDim2.fromOffset(116 + node.maxRank * 30 + 4, 42), UDim2.new(1, -(116 + node.maxRank * 30 + 18), 0, 22), 15, HEAVY, TEXT_BROWN)
	fit(rank, 15)
	local info = write(frame, UDim2.fromOffset(114, 66), UDim2.new(1, -128, 0, 38), 16, MEDIUM, TEXT_BROWN)
	info.Text = node.text
	info.TextWrapped = true
	info.TextYAlignment = Enum.TextYAlignment.Top
	local change = write(frame, UDim2.fromOffset(14, 106), UDim2.new(1, -28, 0, 20), 17, HEAVY, CHANGE_GREEN)
	fit(change, 17)

	local button = slabButton(frame, UDim2.new(0, 12, 1, -56), UDim2.new(1, -24, 0, 46), GREEN, "", 21)
	button.Name = "Akce"
	local check = Instance.new("Frame") -- fajfka u MAXED, dvě čárky
	check.Name = "Fajfka"
	check.BackgroundTransparency = 1
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	check.Position, check.Size = UDim2.new(0.5, -66, 0.5, 0), UDim2.fromOffset(26, 22)
	check.ZIndex = 3
	check.Visible = false
	check.Parent = button
	for _, line in { { 3, 12, 11, 45 }, { 10, 9, 22, -55 } } do
		local stick = Instance.new("Frame")
		stick.AnchorPoint = Vector2.new(0.5, 0.5)
		stick.Position, stick.Size = UDim2.fromOffset(line[1] + line[3] / 2, line[2]), UDim2.fromOffset(line[3], 5)
		stick.Rotation = line[4]
		stick.BackgroundColor3, stick.BorderSizePixel = WHITE, 0
		stick.ZIndex = 3
		corner(stick, 2)
		stick.Parent = check
	end

	local flash = Instance.new("Frame") -- záblesk po nákupu
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3, flash.BackgroundTransparency, flash.BorderSizePixel = WHITE, 1, 0
	flash.ZIndex = 6
	corner(flash, 14)
	flash.Parent = frame

	local card = { node = node, frame = frame, pop = pop, flash = flash, name = name, rank = rank, pips = pips, info = info, change = change, button = button, check = check, state = "" }
	cards[node.id] = card
	table.insert(cardList, card)
end

-- seřazené podle levelu, pak podle pořadí ve StromData
local ordered = {}
for _, node in StromData.NODES do
	if node.id ~= "start" and node.branch and tabById[node.branch] then
		table.insert(ordered, node)
	end
end
table.sort(ordered, function(a, b)
	if a.level ~= b.level then
		return a.level < b.level
	end
	return a.index < b.index
end)
for order, node in ordered do
	buildCard(node, order)
end

-- Stav ------------------------------------------------------------------------------------------------------------
local isOpen = false
local currentTab = StromData.BRANCH_ORDER[1]
local note: string? = nil -- krátká zpráva v řádku nápovědy (odmítnutí)
local noteUntil = 0

local function paintCard(card: Card)
	local node = card.node
	local state = stateOf(node)
	card.state = state
	local bought = Vylepseni.rank(player, node.id)
	local open = Vylepseni.unlocked(player, node.id)
	for index, pip in card.pips do
		local edge = pip:FindFirstChildOfClass("UIStroke") :: UIStroke
		if index <= bought then
			pip.BackgroundColor3, pip.BackgroundTransparency, edge.Color = CHANGE_GREEN, 0, INK
		elseif index <= open then
			pip.BackgroundColor3, pip.BackgroundTransparency, edge.Color = GOLD, 0.55, Color3.fromRGB(196, 140, 20)
		else
			pip.BackgroundColor3, pip.BackgroundTransparency, edge.Color = CREAM, 0.2, TEXT_BROWN
		end
	end
	if node.maxRank > 1 then
		card.rank.Text = if bought > 0 then `RANK {roman(bought)} / {roman(node.maxRank)}` else `{node.maxRank} RANKS`
	else
		card.rank.Text = if node.size >= 3 then "BIG UPGRADE" else "ONE RANK"
	end
	card.change.Text = changeText(node, state)
	card.change.TextColor3 = if state == "max" then TEXT_BROWN else CHANGE_GREEN

	local nextRank, need = Vylepseni.nextRank(player, node)
	local rankWord = if nextRank and nextRank > 1 then `RANK {roman(nextRank)}  ·  ` else ""
	local coins = Vylepseni.coinPrice(player, node.id)
	card.check.Visible = state == "max"
	if state == "max" then
		paintButton(card.button, GREEN, "MAXED")
	elseif state == "buy" then
		paintButton(card.button, GOLD, `{if open > 1 then "BUY RANK " .. roman(open) .. "  ·  " else "BUY  "}{money(coins or 0)}`)
	elseif state == "coins" then
		paintButton(card.button, GREY, `NEED {money(coins or 0)}  ·  YOU HAVE {money(Vylepseni.money(player))}`)
	elseif state == "unlock" then
		paintButton(card.button, GREEN, `UNLOCK  {rankWord}{node.price} {pointWord(node.price)}`)
	elseif state == "poor" then
		paintButton(card.button, GREY, `NEED {node.price} {pointWord(node.price)} TO UNLOCK`)
	elseif state == "level" then
		paintButton(card.button, GREY, `{rankWord}LEVEL {need}`)
	else
		local first = neighbourName(node)
		paintButton(card.button, GREY, if first then `LOCKED  ·  GET {string.upper(first)} FIRST` else "LOCKED")
	end
	card.frame.BackgroundColor3 = if state == "max" then CARD_MAX elseif ready(state) then CREAM elseif state == "coins" or state == "poor" then SAND else CARD_LOCKED
end

local function totalRanks(): number
	local count = 0
	for _, card in cardList do
		count += Vylepseni.rank(player, card.node.id)
	end
	return count
end

local function paintHint()
	if note and os.clock() < noteUntil then
		hint.Text, hint.TextColor3 = note, Color3.fromRGB(255, 160, 140)
		return
	end
	note = nil
	hint.TextColor3 = WHITE
	local left, buyable, unlockable = points(), 0, 0
	for _, card in cardList do
		if card.state == "buy" then
			buyable += 1
		elseif card.state == "unlock" then
			unlockable += 1
		end
	end
	if totalRanks() < 5 then
		hint.Text = NEW_PLAYER_HINT
	elseif buyable > 0 then
		hint.Text = `{buyable} unlocked {if buyable == 1 then "upgrade is" else "upgrades are"} ready to buy with coins.`
	elseif unlockable > 0 then
		hint.Text = `You have {left} {string.lower(pointWord(left))}. Unlock an upgrade, then buy it with coins.`
	elseif left > 0 then
		hint.Text = `You have {left} {string.lower(pointWord(left))}. New upgrades open at higher levels.`
	else
		hint.Text = "Level up and finish build steps to get more points."
	end
end

local shownPoints = -1
local function refresh()
	local counts: { [string]: number } = {}
	for _, card in cardList do
		paintCard(card)
		if ready(card.state) then
			counts[card.node.branch] = (counts[card.node.branch] or 0) + 1
		end
	end
	for _, tab in tabs do
		local count = counts[tab.id] or 0
		tab.badge.Visible = count > 0
		tab.badge.Text = tostring(count)
	end
	local left = points()
	if shownPoints >= 0 and left ~= shownPoints then
		pointsPop.Scale = 1.25
		tween(pointsPop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	shownPoints = left
	pointsText.Text = `{left} {pointWord(left)}`
	pointsText.TextColor3 = if left > 0 then LIGHT_GREEN else Color3.fromRGB(200, 190, 176)
	coinsText.Text = money(Vylepseni.money(player))
	paintHint()
end

local function say(text: string)
	note, noteUntil = text, os.clock() + 2.4
	paintHint()
	task.delay(2.5, function()
		if isOpen then
			paintHint()
		end
	end)
end

local function shake(card: Card)
	local frame = card.button
	local home = UDim2.new(0, 12, 1, -56)
	for _, dx in { 8, -8, 5, -3, 0 } do
		frame.Position = home + UDim2.fromOffset(dx, 0)
		task.wait(0.04)
	end
	frame.Position = home
end

local function flashCard(card: Card, color: Color3, big: boolean)
	card.flash.BackgroundColor3, card.flash.BackgroundTransparency = color, 0.25
	tween(card.flash, 0.6, { BackgroundTransparency = 1 })
	card.pop.Scale = if big then 1.1 else 1.06
	tween(card.pop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Výběr záložky -----------------------------------------------------------------------------------------------------
local function selectTab(id: string, sound: boolean?)
	currentTab = id
	for _, tab in tabs do
		local on = tab.id == id
		paintButton(tab.button, if on then GOLD else BROWN, "")
		tab.name.TextColor3 = if on then INK else WHITE
		local stroke = tab.name:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Enabled = not on
		end
		tab.list.Visible = on
	end
	if sound then
		play("tap")
	end
end
for _, tab in tabs do
	tab.button.Activated:Connect(function()
		if currentTab ~= tab.id then
			selectTab(tab.id, true)
			tab.list.CanvasPosition = Vector2.zero
		end
	end)
	tab.button.SelectionGained:Connect(function()
		if isOpen and currentTab ~= tab.id then
			selectTab(tab.id, true) -- ovladač: najetí na záložku ji rovnou otevře
		end
	end)
end

-- Rozložení: široké okno (2 sloupce karet) nebo na výšku (1 sloupec). Výška okna se přizpůsobí obrazovce. ------------------
local portrait: boolean? = nil
local function layout()
	local screen = gui.AbsoluteSize
	if screen.X < 2 then
		return
	end
	local tall = screen.X < screen.Y * 0.95
	local W = if tall then 520 else 900
	local minH, maxH = if tall then 640 else 440, if tall then 1000 else 640
	local scale = math.min(screen.X / (W + 24), screen.Y / (minH + 34 + 24), 1.35)
	local H = math.clamp((screen.Y - 24) / scale - 34, minH, maxH)
	windowScale.Scale = scale
	window.Size = UDim2.fromOffset(W, H)
	window.Position = UDim2.new(0.5, 0, 0.5, 17 * scale) -- tráva nad oknem se musí vejít
	if tall ~= portrait then
		portrait = tall
		Zem.earth(window, if tall then "vyska" else "okno")
	end

	closeButton.Position = UDim2.new(1, -74, 0, 8)
	local tabsY, hintY
	if tall then
		title.Size = UDim2.fromOffset(300, 46)
		pointsPill.Position = UDim2.fromOffset(24, 58)
		pointsPill.Size = UDim2.fromOffset(200, 40)
		coinsPill.Position = UDim2.new(1, -224, 0, 58)
		coinsPill.Size = UDim2.fromOffset(200, 40)
		tabsY, hintY = 108, 180
	else
		title.Size = UDim2.fromOffset(260, 46)
		coinsPill.Position = UDim2.new(1, -266, 0, 11)
		coinsPill.Size = UDim2.fromOffset(180, 40)
		pointsPill.Position = UDim2.new(1, -456, 0, 11)
		pointsPill.Size = UDim2.fromOffset(180, 40)
		tabsY, hintY = 62, 124
	end
	local tabH = if tall then 64 else 54
	local tabW = (W - 48 - 4 * 8) / 5
	for index, tab in tabs do
		tab.button.Position = UDim2.fromOffset(24 + (index - 1) * (tabW + 8), tabsY)
		tab.button.Size = UDim2.fromOffset(tabW, tabH)
		if tall then
			tab.image.Position, tab.image.Size = UDim2.new(0.5, -17, 0, 3), UDim2.fromOffset(34, 34)
			tab.name.Position, tab.name.Size = UDim2.fromOffset(4, 37), UDim2.new(1, -8, 0, 17)
			tab.name.TextXAlignment = Enum.TextXAlignment.Center
		else
			tab.image.Position, tab.image.Size = UDim2.fromOffset(10, 5), UDim2.fromOffset(40, 40)
			tab.name.Position, tab.name.Size = UDim2.fromOffset(56, 9), UDim2.new(1, -66, 0, 30)
			tab.name.TextXAlignment = Enum.TextXAlignment.Left
		end
		local listY = hintY + 30
		tab.list.Position = UDim2.fromOffset(18, listY)
		tab.list.Size = UDim2.new(1, -30, 1, -(listY + 14))
		local columns = if tall then 1 else 2
		local inner = W - 30 - 20
		tab.grid.CellSize = UDim2.fromOffset(math.floor((inner - (columns - 1) * 12) / columns), CARD_H)
	end
	hint.Position = UDim2.fromOffset(24, hintY)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	if isOpen then
		layout()
	end
end)

-- Nákup ---------------------------------------------------------------------------------------------------------------
local lastFire = 0
local function press(card: Card)
	local node = card.node
	local state = stateOf(node)
	if ready(state) then
		if os.clock() - lastFire < 0.3 then
			return
		end
		lastFire = os.clock()
		buyEvent:FireServer(node.id) -- server sám pozná, jestli odemyká (bod), nebo kupuje (mince)
		play("click")
	elseif state ~= "max" then
		local _, need = Vylepseni.nextRank(player, node)
		play("refuse")
		say(if state == "level" then `This one opens at level {need}.`
			elseif state == "poor" then "You need a point first. Finish build steps or level up."
			elseif state == "coins" then `Not enough coins: {money((Vylepseni.coinPrice(player, node.id) or 0) - Vylepseni.money(player))} more.`
			else "Get the upgrade next to it first.")
		task.spawn(shake, card)
	end
end
for _, card in cardList do
	card.button.Activated:Connect(function()
		press(card)
	end)
end

-- Odpověď serveru: změní se atributy stromu. Porovná se stav každého uzlu a změněné karty zablikají.
local known: { [string]: { number } } = {}
local function snapshot()
	for _, card in cardList do
		known[card.node.id] = { Vylepseni.rank(player, card.node.id), Vylepseni.unlocked(player, card.node.id) }
	end
end
snapshot()
local function treeChanged()
	for _, card in cardList do
		local id = card.node.id
		local rank, open = Vylepseni.rank(player, id), Vylepseni.unlocked(player, id)
		local before = known[id]
		if isOpen and before and (rank > before[1] or open > before[2]) then
			local big = rank > before[1] and card.node.size >= 3
			if rank > before[1] then
				flashCard(card, GOLD, big)
				play("coins")
				play(if big then "big" else "tap")
			else
				flashCard(card, LIGHT_GREEN, false)
				play("tap")
			end
		end
		known[id] = { rank, open }
	end
	if isOpen then
		refresh()
	end
end
for _, attribute in { "Strom", "StromRanky", "StromOdemceno" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		task.defer(treeChanged) -- server píše víc atributů za sebou
	end)
end
for _, attribute in { "Pointy", "Uroven" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if isOpen then
			refresh()
		end
	end)
end
task.spawn(function()
	local stats = player:WaitForChild("leaderstats", 60)
	local cash = stats and stats:WaitForChild("Money", 60)
	if cash and cash:IsA("ValueBase") then
		local last = 0
		(cash :: any).Changed:Connect(function()
			if isOpen and os.clock() - last > 0.25 then -- mince přibývají po kouscích
				last = os.clock()
				refresh()
			end
		end)
	end
end)

powerEvent.OnClientEvent:Connect(function(kind: any, id: any, reason: any)
	if kind == "Refused" and isOpen then
		play("refuse")
		say(if typeof(reason) == "string" and reason ~= "" then reason else "Try again in a moment.")
		local card = typeof(id) == "string" and cards[id]
		if card then
			task.spawn(shake, card)
		end
	end
end)

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if isOpen then
		refresh()
	end
end)

-- Ovladač: L1 / R1 přepíná záložky (vlastní kontext, zapnutý jen při otevřeném menu) -------------------------------------
local context = Instance.new("InputContext")
context.Name = "UpgradeContext"
context.Priority = 2000
context.Sink = false
context.Enabled = false
context.Parent = script
local function action(name: string, key: Enum.KeyCode): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	new.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = new
	return new
end
local function stepTab(way: number)
	local index = table.find(StromData.BRANCH_ORDER, currentTab) or 1
	local following = StromData.BRANCH_ORDER[(index - 1 + way) % #StromData.BRANCH_ORDER + 1]
	selectTab(following, true)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = tabById[following].button
	end
end
action("ZalozkaVlevo", Enum.KeyCode.ButtonL1).Pressed:Connect(function()
	if isOpen then
		stepTab(-1)
	end
end)
action("ZalozkaVpravo", Enum.KeyCode.ButtonR1).Pressed:Connect(function()
	if isOpen then
		stepTab(1)
	end
end)

-- Otevření a zavření -------------------------------------------------------------------------------------------------
local ticker = 0
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	gui.Enabled, dim.Enabled, context.Enabled = open, open, open
	player:SetAttribute("UpgradyOtevreno", if open then true else nil)
	if not open then
		local object = GuiService.SelectedObject
		if object and object:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		return
	end
	layout()
	snapshot()
	shownPoints = -1
	refresh()
	-- záložka, kde jde něco udělat, má přednost
	if not tabById[currentTab].badge.Visible then
		for _, tab in tabs do
			if tab.badge.Visible then
				currentTab = tab.id
				break
			end
		end
	end
	selectTab(currentTab)
	local goal = windowScale.Scale
	windowScale.Scale = goal * 0.92
	tween(windowScale, 0.25, { Scale = goal }, Enum.EasingStyle.Back)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.delay(0.08, function() -- až po MenuClient, který vybírá svou záložku
			if isOpen then
				GuiService.SelectedObject = tabById[currentTab].button
			end
		end)
	end
	if player:GetAttribute("StromStav") == "offline" then
		say("Saving is off right now")
	end
	ticker += 1
	local mine = ticker
	task.spawn(function() -- pojistka: jednou za vteřinu překreslit
		while isOpen and mine == ticker do
			task.wait(1)
			if isOpen and mine == ticker then
				refresh()
			end
		end
	end)
end

-- Napojení na MenuClient: okno MenuHud.Okno + atribut Stranka = "Obchod".
local menu = playerGui:WaitForChild("MenuHud", 30)
local menuWindow = menu and menu:WaitForChild("Okno", 10)
if menu and menuWindow then
	local function sync()
		setOpen((menuWindow :: GuiObject).Visible and menu:GetAttribute("Stranka") == "Obchod")
	end
	menuWindow:GetPropertyChangedSignal("Visible"):Connect(sync)
	menu:GetAttributeChangedSignal("Stranka"):Connect(sync)
	-- Křížek drží stejnou akci jako B na ovladači, takže menu zavře MenuClient.
	local binding = Instance.new("InputBinding")
	binding.Name = "UpgradeKrizek"
	binding.UIButton = closeButton
	binding.Parent = closeAction
	local function closeMenu()
		task.wait(0.1)
		if isOpen then
			(menuWindow :: GuiObject).Visible = false -- pojistka, kdyby akce nedošla (MenuClient si to pohlídá)
		end
	end
	closeButton.Activated:Connect(function()
		play("click")
		closeMenu()
	end)
	GuiService.MenuOpened:Connect(closeMenu) -- Esc otevře menu Robloxu, naše okno se zavře
	sync()
else
	warn("UpgradeMenuClient: MenuHud.Okno not found, the upgrade menu cannot open")
end
