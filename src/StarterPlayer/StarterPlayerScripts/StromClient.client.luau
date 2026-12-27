-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Strom vylepšení na obrazovce: otevírání, posouvání, přibližování, karta uzlu a nákup. Kreslí ho modul StromVzhled.
-- Otevírá a zavírá ho MenuClient: strom je vidět právě když je v menu otevřená stránka Obchod (B, Y, peníze, ikonka UPGRADE TREE).
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local StromData = require(ReplicatedStorage:WaitForChild("StromData"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Ikony = require(ReplicatedStorage:WaitForChild("Ikony"))
local Vzhled = require(ReplicatedStorage:WaitForChild("StromVzhled"))
local buyEvent = ReplicatedStorage:WaitForChild("BuyEvent")
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent")
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local closeAction = inputs:WaitForChild("MenuContext"):WaitForChild("Zavrit")
local shopAction = inputs:WaitForChild("PlayContext"):WaitForChild("Obchod")

local ZOOM_MAX = 1.5 -- oddálit jde, dokud obraz vyplní obrazovku (minZoom)
local DRAG_START = 10 -- o kolik bodů se musí prst pohnout, aby to nebylo klepnutí

local new, round, stroke, tween = Vzhled.new, Vzhled.round, Vzhled.stroke, Vzhled.tween
local FONT, DARK, CREAM, GREEN, GRAY = Vzhled.FONT, Vzhled.DARK, Vzhled.CREAM, Vzhled.GREEN, Vzhled.GRAY
local WHITE = Color3.new(1, 1, 1)

local gui = new("ScreenGui", { Name = "StromGui", Enabled = false, ResetOnSpawn = false, DisplayOrder = 10, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
local hud = new("ScreenGui", { Name = "StromHud", Enabled = false, ResetOnSpawn = false, DisplayOrder = 11, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
for _, side in { "Up", "Down", "Left", "Right" } do
	gui["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop -- ovladač nesmí utect do menu pod stromem
end
gui.SelectionGroup = true
local view = Vzhled.create(gui)

-- Zvuky --------------------------------------------------------------------------------------
local output = new("AudioDeviceOutput", { Name = "StromZvuky" }, SoundService)
local function newSound(id: string, volume: number, speed: number): AudioPlayer
	local audio = new("AudioPlayer", { Asset = "rbxassetid://" .. id, Volume = volume, PlaybackSpeed = speed }, output)
	new("Wire", { SourceInstance = audio, TargetInstance = output }, audio)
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

-- Lišty a karta ---------------------------------------------------------------------------------
local hudScales: { UIScale } = {}
local hudParts: { GuiObject } = {} -- přes tyhle věci se strom netáhne
local Zem = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any
-- Bez barvy je deska tmavá a střídmá, ať nepřekřikuje strom (přání majitele: nic dětského).
local function plate(class: string, anchor: Vector2, position: UDim2, size: Vector2, color: Color3?, radius: number): any
	local frame = new(class, { AnchorPoint = anchor, Position = position, Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = color or WHITE, BorderSizePixel = 0 }, hud)
	round(frame, UDim.new(0, radius * 0.6))
	stroke(frame, 1.5, Color3.fromRGB(96, 84, 70))
	if color then
		Zem.slab(frame) -- barevná tlačítka jsou kamenná jako ve zbytku hry
	else
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(50, 45, 42), Color3.fromRGB(29, 27, 28)) }, frame)
	end
	table.insert(hudScales, new("UIScale", {}, frame))
	table.insert(hudParts, frame)
	if frame:IsA("TextButton") then
		frame.AutoButtonColor, frame.Selectable = true, false
		frame.FontFace, frame.TextColor3 = FONT, WHITE
	else
		frame.Active = true
	end
	return frame
end
local function label(parent: Instance, position: UDim2, size: UDim2, textSize: number, color: Color3, align: Enum.TextXAlignment?): TextLabel
	return new("TextLabel", {
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		FontFace = FONT,
		TextSize = textSize,
		TextColor3 = color,
		TextXAlignment = align or Enum.TextXAlignment.Left,
		Text = "",
	}, parent)
end

local titlePlate = plate("Frame", Vector2.zero, UDim2.fromOffset(16, 10), Vector2.new(270, 82), nil, 18)
local titleText = label(titlePlate, UDim2.fromOffset(18, 8), UDim2.new(1, -30, 0, 32), 32, WHITE)
titleText.Text = "UPGRADE TREE"
stroke(titleText, 1, DARK)
-- kolik ze stromu už hráč má
local countTrack = new("Frame", { Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 22), BackgroundColor3 = Color3.fromRGB(16, 15, 16), BorderSizePixel = 0 }, titlePlate)
round(countTrack, UDim.new(1, 0))
local countFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(214, 164, 82), BorderSizePixel = 0, Visible = false }, countTrack)
round(countFill, UDim.new(1, 0))
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(214, 176, 150)) }, countFill)
local countText = label(countTrack, UDim2.new(), UDim2.fromScale(1, 1), 16, WHITE, Enum.TextXAlignment.Center)
countText.ZIndex = 2
stroke(countText, 1, DARK)

-- body za levely (atribut Pointy)
-- vlevo pod nadpisem: zlaté kolečko s počtem, šedé, když žádný bod není. Místo podle měřítka nastavuje onFrame.
local GOLD = Color3.fromRGB(214, 164, 82)
local pointsPlate = plate("Frame", Vector2.zero, UDim2.fromOffset(16, 90), Vector2.new(270, 84), nil, 18)
local pointsDisc = new("Frame", { Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(66, 66), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, pointsPlate)
round(pointsDisc, UDim.new(1, 0))
stroke(pointsDisc, 1.5, DARK)
local pointsText = label(pointsDisc, UDim2.new(), UDim2.fromScale(1, 1), 38, WHITE, Enum.TextXAlignment.Center)
stroke(pointsText, 1.5, DARK)
local pointsPop = new("UIScale", {}, pointsText)
local pointsName = label(pointsPlate, UDim2.fromOffset(90, 15), UDim2.new(1, -106, 0, 28), 25, WHITE)
local pointsInfo = label(pointsPlate, UDim2.fromOffset(90, 43), UDim2.new(1, -106, 0, 22), 17, Color3.fromRGB(255, 220, 150))

-- nápověda nahoře uprostřed: kolik bodů hráč má a co s nimi (přání majitele: nový hráč nevěděl, jak se vylepšuje)
local hintPlate = plate("Frame", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10), Vector2.new(540, 46), nil, 16)
local hintText = label(hintPlate, UDim2.fromOffset(14, 0), UDim2.new(1, -28, 1, 0), 19, WHITE, Enum.TextXAlignment.Center)
hintText.TextScaled = true
new("UITextSizeConstraint", { MaxTextSize = 19 }, hintText)
stroke(hintText, 1, DARK)

local closeButton = plate("TextButton", Vector2.new(1, 0), UDim2.new(1, -16, 0, 10), Vector2.new(62, 62), Color3.fromRGB(134, 56, 48), 18)
closeButton.Text, closeButton.TextSize = "X", 34
stroke(closeButton, 1, DARK).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
closeButton.Modal = true -- uvolní myš zamčenou pohledem z první osoby

local jumpButton = plate("TextButton", Vector2.new(0, 1), UDim2.new(0, 16, 1, -16), Vector2.new(200, 60), GREEN, 18)
jumpButton.TextSize = 26
stroke(jumpButton, 1, DARK).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
local zoomIn = plate("TextButton", Vector2.new(1, 1), UDim2.new(1, -16, 1, -86), Vector2.new(60, 60), nil, 16)
local zoomOut = plate("TextButton", Vector2.new(1, 1), UDim2.new(1, -16, 1, -16), Vector2.new(60, 60), nil, 16)
for button, text in { [zoomIn] = "+", [zoomOut] = "–" } do
	button.Text = "" -- znak je zvlášť, přechod dřeva by ho ztmavil
	label(button, UDim2.new(), UDim2.fromScale(1, 1), 44, CREAM, Enum.TextXAlignment.Center).Text = text
end

-- karta vybraného uzlu
local cardFrame = plate("Frame", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), Vector2.new(568, 206), nil, 22)
local card = new("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(560, 198), BackgroundTransparency = 1 }, cardFrame)
local cardTag = label(card, UDim2.fromOffset(146, 10), UDim2.fromOffset(238, 16), 15, CREAM) -- z které je větve
local badge = new("Frame", { Position = UDim2.fromOffset(16, 24), Size = UDim2.fromOffset(112, 112), BackgroundTransparency = 1 }, card)
local _, badgeGlow, badgeRim = Vzhled.badge(badge, 112, false)
badgeGlow.ImageTransparency = 0.45
local cardName = label(card, UDim2.fromOffset(146, 26), UDim2.fromOffset(240, 30), 28, CREAM)
cardName.TextScaled = true
new("UITextSizeConstraint", { MaxTextSize = 28 }, cardName)
local cardText = label(card, UDim2.fromOffset(146, 57), UDim2.fromOffset(238, 40), 17, Color3.fromRGB(178, 168, 154))
cardText.TextWrapped, cardText.TextYAlignment = true, Enum.TextYAlignment.Top
local cardValue = label(card, UDim2.fromOffset(146, 102), UDim2.fromOffset(250, 54), 19, Color3.fromRGB(226, 190, 136))
cardValue.TextWrapped, cardValue.RichText, cardValue.TextYAlignment = true, true, Enum.TextYAlignment.Top
local buyButton = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0, 68), Size = UDim2.fromOffset(144, 62), BorderSizePixel = 0, FontFace = FONT, TextSize = 21, TextColor3 = WHITE, Selectable = false }, card)
round(buyButton, UDim.new(0, 10))
stroke(buyButton, 1.5, DARK)
stroke(buyButton, 1, DARK).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
Zem.slab(buyButton)
local buyHint = label(card, UDim2.new(1, -170, 0, 106), UDim2.fromOffset(164, 36), 15, Color3.fromRGB(158, 148, 136), Enum.TextXAlignment.Center)
buyHint.TextWrapped, buyHint.TextYAlignment = true, Enum.TextYAlignment.Top
-- stupeň uzlu (I, II, III): pruh se plní s každým koupeným stupněm. Dřív tu byl úkol uzlu, ten už nákup neblokuje.
local jobTrack = new("Frame", { Position = UDim2.fromOffset(16, 160), Size = UDim2.new(1, -32, 0, 24), BackgroundColor3 = Color3.fromRGB(16, 15, 16), BorderSizePixel = 0 }, card)
round(jobTrack, UDim.new(1, 0))
stroke(jobTrack, 1, DARK)
local jobFill = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, jobTrack)
round(jobFill, UDim.new(1, 0))
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(206, 190, 180)) }, jobFill)
local jobText = label(jobTrack, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), 15, CREAM, Enum.TextXAlignment.Center)
jobText.ZIndex = 2
stroke(jobText, 1, DARK)

local toast = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -226), Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = DARK, FontFace = FONT, TextSize = 24, TextColor3 = CREAM, Visible = false }, hud)
round(toast, UDim.new(1, 0))
new("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22) }, toast)
local toastCount = 0
local function say(text: string)
	toastCount += 1
	local mine = toastCount
	toast.Text, toast.Visible = text, true
	task.delay(1.8, function()
		if toastCount == mine then
			toast.Visible = false
		end
	end)
end

-- Velký záblesk přes celou obrazovku pro velké uzly
local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 9, Visible = false }, gui)
local flashIcon = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(180, 180), BackgroundTransparency = 1 }, flash)
local flashText = label(flash, UDim2.fromScale(0, 0.56), UDim2.fromScale(1, 0.14), 80, WHITE, Enum.TextXAlignment.Center)
flashText.TextScaled = true
local flashStroke = stroke(flashText, 2, DARK)
local flashCount = 0
local function bigFlash(node: StromData.Node)
	flashCount += 1
	local mine = flashCount
	flashIcon:ClearAllChildren()
	local scale = new("UIScale", { Scale = 0.2 }, flashIcon)
	Vzhled.icon(flashIcon, node.icon, node.name, 180, node.color)
	flashText.Text = node.name
	flash.BackgroundColor3, flash.BackgroundTransparency = node.color:Lerp(DARK, 0.8), 0.25
	flashText.TextTransparency, flashStroke.Transparency = 0, 0
	flash.Visible = true
	tween(flash, 0.9, { BackgroundTransparency = 0.6 })
	tween(scale, 0.6, { Scale = 1.2 }, Enum.EasingStyle.Back)
	task.wait(1.1)
	if mine ~= flashCount then
		return
	end
	tween(flash, 0.35, { BackgroundTransparency = 1 })
	tween(flashText, 0.3, { TextTransparency = 1 })
	tween(flashStroke, 0.3, { Transparency = 1 })
	tween(scale, 0.3, { Scale = 0 })
	task.wait(0.36)
	if mine == flashCount then
		flash.Visible = false
	end
end

-- Stav stromu -------------------------------------------------------------------------------------
local isOpen = false
local shownOwned: { [string]: boolean } = table.clone(Vylepseni.owned(player)) -- co už strom ukazuje jako koupené
local shownRanks: { [string]: number } = table.clone(Vylepseni.ranks(player)) -- stupně, které už strom ukazuje
local states: { [string]: string } = {} -- stav pro kreslení (StromVzhled): koupené uzly jsou vždy "owned"
local buyStates: { [string]: string } = {} -- co jde s uzlem udělat: "unlock", "buy", "coins", "poor", "level", "locked", "max" (Vylepseni.canBuy)
local rankLabels: { [string]: TextLabel } = {}
local selected: StromData.Node = StromData.BY_ID.start
local affordable: { StromData.Node } = {}

local function points(): number
	return player:GetAttribute("Pointy") or 0
end

local function level(): number
	return player:GetAttribute("Uroven") or 1
end

-- Co jde s uzlem udělat teď: "unlock" (bodem), "buy" (odemčené za mince), "coins" (odemčené, chybí mince),
-- "poor" (chybí body), "level", "locked" (nejdřív soused), "max" (má všechny stupně).
local function buyState(node: StromData.Node): string
	if node.id == "start" then
		return "max"
	end
	local _, why = Vylepseni.canBuy(player, node)
	return why
end

-- Jde hned odemknout nebo koupit (uzel svítí).
local function ready(state: string?): boolean
	return state == "unlock" or state == "buy"
end

local function money(text: number): string
	return "$" .. StromData.commas(text)
end

local function roman(rank: number): string
	return StromData.ROMAN[rank] or tostring(rank)
end

-- Vše, co zlepší další stupeň uzlu, jako „Dig size 1.30 → 1.50“. U hotového uzlu jen současné hodnoty.
local function describe(node: StromData.Node): string
	local lines = {}
	for _, change in Vylepseni.preview(player, node.id) do
		table.insert(lines, `{change.name}: {change.beforeText} → <font color="#9ed07e">{change.afterText}</font>`)
	end
	if #lines == 0 then
		for id in node.effects do
			local stat = StromData.STATS[id]
			table.insert(lines, `{stat.name}: {stat.show(Vylepseni.value(player, id))}`)
		end
	end
	return table.concat(lines, "\n")
end

local function refreshCard()
	local node = selected
	local state = buyState(node)
	local rank = Vylepseni.rank(player, node.id)
	local owned = rank > 0
	cardFrame.Visible = node.id ~= "start" -- na STARTu není co kupovat, ať je vidět celý strom
	local branch = StromData.BRANCHES[node.branch or ""]
	cardTag.Text = if branch then (if node.maxRank > 1 then `{branch.name}  ·  RANK {roman(math.max(rank, 1))} / {roman(node.maxRank)}` else `{branch.name}  ·  BIG UPGRADE`) else ""
	cardTag.TextColor3 = node.color
	cardName.Text, cardText.Text, cardValue.Text = node.name, node.text, describe(node)
	-- pruh stupňů
	local part = rank / node.maxRank
	jobFill.Visible = part > 0.005
	jobFill.Size = UDim2.fromScale(math.max(part, 0.065), 1)
	jobFill.BackgroundColor3 = if part >= 1 then GREEN else GOLD
	local coins = Vylepseni.coinPrice(player, node.id) -- odemčený stupeň čeká na mince
	jobText.Text = if part >= 1 then (if node.maxRank > 1 then `MAXED  ·  RANK {roman(rank)} / {roman(node.maxRank)}` else "OWNED")
		elseif coins and owned then `RANK {roman(rank)} / {roman(node.maxRank)}  ·  RANK {roman(rank + 1)} UNLOCKED, BUY IT WITH COINS`
		elseif coins then "UNLOCKED  ·  BUY IT WITH COINS"
		elseif owned then `RANK {roman(rank)} / {roman(node.maxRank)}`
		elseif node.maxRank > 1 then `NOT OWNED  ·  up to {node.maxRank} ranks`
		else "NOT OWNED"
	local missing = node.price - points()
	local price = `{node.price} {if node.price == 1 then "POINT" else "POINTS"}`
	local input = UserInputService.PreferredInput
	local function how(verb: string): string
		return if input == Enum.PreferredInput.Gamepad then "Press A" elseif input == Enum.PreferredInput.Touch then `Tap to {verb}` else `Click to {verb}`
	end
	if state == "max" then
		buyButton.Text, buyButton.BackgroundColor3, buyHint.Text = if node.maxRank > 1 then "MAXED" else "OWNED", node.color:Lerp(DARK, 0.45), ""
	elseif coins then
		-- krok 2: odemčeno, kupuje se za mince (zlatá = peníze)
		buyButton.Text = `BUY\n{money(coins)}`
		buyButton.BackgroundColor3 = if state == "buy" then GOLD else GRAY
		buyHint.Text = if state == "buy" then how("buy") else `Not enough coins, {money(coins - Vylepseni.money(player))} more`
	elseif state == "unlock" or state == "poor" then
		-- krok 1: odemknout bodem
		buyButton.Text = `UNLOCK\n{price}`
		buyButton.BackgroundColor3 = if missing <= 0 then GREEN else GRAY
		buyHint.Text = if missing > 0 then "Level up or finish build steps" else how("unlock")
	else
		local _, need = Vylepseni.nextRank(player, node)
		buyButton.Text, buyButton.BackgroundColor3 = `LOCKED\n{price}`, GRAY
		local what = if owned then "Rank " .. roman(rank + 1) else "Unlocks"
		buyHint.Text = if state == "level" then `{what} at level {need}` else "Buy the one next to it first"
	end
end

-- Stupeň na uzlu (štítek „II/III“ nad odznakem). Zlatý, když jde koupit další stupeň.
local function paintRanks()
	for id, item in view.nodes do
		local node = item.node
		local rank = if shownOwned[id] then math.max(shownRanks[id] or 1, 1) else 0
		local tag = rankLabels[id]
		if not tag and node.maxRank > 1 then
			tag = new("TextLabel", {
				Name = "Stupen",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, 6),
				Size = UDim2.fromOffset(0, 22),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = DARK,
				BackgroundTransparency = 0.1,
				FontFace = FONT,
				TextSize = 16,
				TextColor3 = CREAM,
				ZIndex = 7,
				Visible = false,
			}, item.button)
			new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, tag)
			round(tag, UDim.new(0, 6))
			rankLabels[id] = tag
		end
		local upgradable = rank > 0 and ready(buyStates[id])
		local coins = Vylepseni.coinPrice(player, id) -- odemčené, nekoupené: zlatá cena v mincích
		if tag then
			tag.Visible = rank > 0
			tag.Text = if coins then `{roman(rank)}/{roman(node.maxRank)}  {money(coins)}` else `{roman(rank)}/{roman(node.maxRank)}`
			tag.TextColor3 = if upgradable or coins then GOLD elseif rank >= node.maxRank then Color3.fromRGB(158, 208, 126) else CREAM
		end
		if rank == 0 and coins then
			item.price.Text, item.price.TextColor3 = money(coins), GOLD
		end
		if rank > 0 and id ~= "start" then
			item.halo.ImageColor3 = if upgradable then GOLD else node.color -- svítí jako uzel, který jde koupit
			if not upgradable then
				local size = StromData.SIZES[node.size]
				item.halo.Size, item.halo.ImageTransparency = UDim2.fromOffset(size * 2, size * 2), 0.55
			end
		end
	end
end

local function select(node: StromData.Node)
	if selected ~= node or not badge:FindFirstChild("Ikona") then
		selected = node
		local old = badge:FindFirstChild("Ikona")
		if old then
			old:Destroy()
		end
		badgeGlow.ImageColor3, badgeRim.ImageColor3 = node.color, node.color:Lerp(WHITE, 0.3)
		Vzhled.icon(badge, node.icon, node.name, 92, node.color)
		view.mark(node)
	end
	refreshCard()
end

-- Přepočítá stavy uzlů. animated = právě koupený uzel.
local TOTAL_RANKS = 0
for _, node in StromData.NODES do
	if node.id ~= "start" then
		TOTAL_RANKS += node.maxRank
	end
end

local function refresh(animated: string?)
	local bought = 0
	affordable = {}
	for _, node in StromData.NODES do
		local can = buyState(node)
		buyStates[node.id] = can
		if ready(can) then
			table.insert(affordable, node)
		end
		local state = "locked"
		if shownOwned[node.id] then
			state = "owned"
			if node.id ~= "start" then
				bought += math.max(shownRanks[node.id] or 1, 1)
			end
		elseif StromData.isOpen(shownOwned, node) then
			-- StromVzhled zná "buy" (svítí), "poor" a "level"
			state = if ready(can) then "buy" elseif can == "level" then "level" else "poor"
		end
		states[node.id] = state
	end
	table.sort(affordable, function(a, b)
		return a.price < b.price
	end)
	countText.Text = `{bought} / {TOTAL_RANKS} upgrades`
	local part = bought / TOTAL_RANKS
	countFill.Visible = part > 0
	countFill.Size = UDim2.fromScale(math.max(part, 0.09), 1)
	local buyable = 0
	for _, node in affordable do
		if buyStates[node.id] == "buy" then
			buyable += 1
		end
	end
	jumpButton.Text = `READY  {#affordable}`
	jumpButton.Visible = #affordable > 0
	local left = points()
	local input = UserInputService.PreferredInput
	local click = if input == Enum.PreferredInput.Touch then "tap" elseif input == Enum.PreferredInput.Gamepad then "select" else "click"
	-- přání majitele 2026-12-27: body odemykají, mince kupují
	local pointWord = if left == 1 then "point" else "points"
	hintPlate.Visible = left > 0 or bought < 5 or buyable > 0
	hintText.Text = if buyable > 0 then `Unlocked upgrades are ready: {click} a gold one to buy it with coins`
		elseif left > 0 and #affordable > 0 then `You have {left} {pointWord}: {click} a glowing node to unlock it, then buy it with coins`
		elseif left > 0 then `You have {left} {pointWord}: new upgrades open at higher levels`
		else "Points unlock upgrades, coins buy them. Finish build steps to get points"
	if bought < 5 and (buyable > 0 or left > 0) then
		hintText.Text = "Points unlock upgrades, coins buy them. " .. hintText.Text
	end
	if view.built then
		view.paint(states, animated)
		paintRanks()
	end
	refreshCard()
end

-- Kamera ---------------------------------------------------------------------------------------------
local goalPan, goalZoom = Vector2.zero, 0.9
local function screenSize(): Vector2
	local size = gui.AbsoluteSize
	return if size.X > 1 then size else Vector2.new(1280, 720)
end
-- Nejmenší zvětšení, při kterém obraz ještě vyplní celou obrazovku.
local function minZoom(): number
	local screen, world = screenSize(), Vzhled.WORLD
	return math.min(ZOOM_MAX, math.max(screen.X / (world.right - world.left), screen.Y / (world.bottom - world.top)) * 1.002)
end
-- Drží pohled uvnitř obrazu. Dole smí o kus dál, aby kořeny nezůstaly schované za kartou.
local function clampPan(pan: Vector2, zoom: number?): Vector2
	local scale = zoom or goalZoom
	local half, world = screenSize() / 2 / scale, Vzhled.WORLD
	local x, bottom = math.max(0, world.right - half.X), world.bottom - half.Y + 240 / scale
	local top = math.min(bottom, world.top + half.Y)
	return Vector2.new(math.clamp(pan.X, -x, x), math.clamp(pan.Y, top, bottom))
end
local function lookAt(node: StromData.Node, zoom: number?)
	goalZoom = math.max(zoom or goalZoom, minZoom())
	goalPan = clampPan(node.position + Vector2.new(0, 90 / goalZoom)) -- karta dole nesmí uzel zakrýt
end
local function screenCenter(): Vector2
	return view.back.AbsolutePosition + view.back.AbsoluteSize / 2
end
local function zoomAt(point: Vector2, factor: number)
	local offset = point - screenCenter()
	local place = goalPan + offset / goalZoom
	goalZoom = math.clamp(goalZoom * factor, minZoom(), ZOOM_MAX)
	goalPan = clampPan(place - offset / goalZoom)
end

-- Nákup ------------------------------------------------------------------------------------------------
local function tryBuy(node: StromData.Node)
	local state = buyState(node)
	if ready(state) then
		buyEvent:FireServer(node.id) -- server sám pozná, jestli odemyká (bod), nebo kupuje (mince)
		play("click")
	elseif state ~= "max" then
		local _, need = Vylepseni.nextRank(player, node)
		play("refuse")
		say(if state == "level" then `Unlocks at level {need}` elseif state == "poor" then "Level up or finish build steps to get points" elseif state == "coins" then "Not enough coins" else "Buy the one next to it first")
		task.spawn(view.shake, node.id)
	end
end

-- Cesta koupenými uzly od STARTu k uzlu, po ní běží jiskra.
local function pathTo(id: string): { StromData.Node }
	local from: { [string]: string } = { start = "start" }
	local queue = { "start" }
	local head = 1
	while queue[head] and not from[id] do
		local current = queue[head]
		head += 1
		for _, following in StromData.BY_ID[current].links do
			if not from[following] and (shownOwned[following] or following == id) then
				from[following] = current
				table.insert(queue, following)
			end
		end
	end
	local path = {}
	local step = if from[id] then id else "start"
	while step ~= "start" do
		table.insert(path, 1, StromData.BY_ID[step])
		step = from[step]
	end
	table.insert(path, 1, StromData.BY_ID.start)
	return path
end

local function celebrate(node: StromData.Node)
	play("coins")
	view.runSpark(pathTo(node.id), 0.5)
	shownOwned[node.id] = true
	refresh(node.id)
	view.pop(node)
	if node.size >= 3 then
		play("big")
		task.spawn(bigFlash, node)
	else
		play("tap")
	end
end

player:GetAttributeChangedSignal("Strom"):Connect(function()
	local owned = Vylepseni.owned(player)
	local fresh = {}
	for id in owned do
		if not shownOwned[id] then
			table.insert(fresh, StromData.BY_ID[id])
		end
	end
	if isOpen and view.built and #fresh >= 1 and #fresh <= 3 then
		for _, node in fresh do
			task.spawn(celebrate, node)
		end
	else
		shownOwned = table.clone(owned) -- načtení uložené hry, nebo zavřený strom
		if isOpen then
			refresh()
		end
	end
end)

-- Další stupeň koupeného uzlu (atribut StromRanky). Server ho píše dřív než Strom.
player:GetAttributeChangedSignal("StromRanky"):Connect(function()
	local ranks = Vylepseni.ranks(player)
	local fresh = {}
	for id, rank in ranks do
		if rank > (shownRanks[id] or 1) and shownOwned[id] then
			table.insert(fresh, StromData.BY_ID[id])
		end
	end
	shownRanks = table.clone(ranks)
	if isOpen and view.built and #fresh >= 1 and #fresh <= 3 then
		for _, node in fresh do
			play("coins")
			play("tap")
			view.pop(node)
		end
	end
	if isOpen then
		refresh()
	end
end)

-- Odemčení bodem (atribut StromOdemceno) a peníze: uzly i karta se překreslí.
player:GetAttributeChangedSignal("StromOdemceno"):Connect(function()
	if isOpen then
		play("tap")
		refresh()
	end
end)
task.spawn(function()
	local stats = player:WaitForChild("leaderstats", 60)
	local cash = stats and stats:WaitForChild("Money", 60)
	if cash and cash:IsA("ValueBase") then
		local lastCheck = 0
		local value: any = cash
		value.Changed:Connect(function()
			if isOpen and os.clock() - lastCheck > 0.25 then -- mince přibývají po kouscich, stačí čtyřikrát za vteřinu
				lastCheck = os.clock()
				refresh()
			end
		end)
	end
end)

powerEvent.OnClientEvent:Connect(function(kind: string, id: any, reason: any)
	if kind == "Refused" and isOpen then
		play("refuse")
		say(reason)
		task.spawn(view.shake, id)
	end
end)

-- Ovládání -----------------------------------------------------------------------------------------------
local touches: { [InputObject]: Vector2 } = {}
local dragInput: InputObject? = nil
local dragStart, dragLast = Vector2.zero, Vector2.zero
local dragged = false -- po tažení se puštění nepočítá jako klepnutí
local velocity = Vector2.zero
local stick = Vector2.zero

local function overHud(point: Vector2): boolean
	for _, part in hudParts do
		local offset = point - part.AbsolutePosition
		if part.Visible and offset.X >= 0 and offset.Y >= 0 and offset.X <= part.AbsoluteSize.X and offset.Y <= part.AbsoluteSize.Y then
			return true
		end
	end
	return false
end
local function pointOf(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end
local function otherTouch(input: InputObject): Vector2?
	for touch, point in touches do
		if touch ~= input then
			return point
		end
	end
	return nil
end

UserInputService.InputBegan:Connect(function(input)
	local isTouch = input.UserInputType == Enum.UserInputType.Touch
	if not isOpen or not (isTouch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		return
	end
	local point = pointOf(input)
	if overHud(point) then
		return
	end
	if isTouch then
		touches[input] = point
	end
	if not dragInput then
		dragInput, dragStart, dragLast = input, point, point
		dragged, velocity = false, Vector2.zero
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not isOpen then
		return
	end
	local point = pointOf(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomAt(point, 1.18 ^ math.clamp(input.Position.Z, -3, 3))
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = if point.Magnitude > 0.2 then Vector2.new(point.X, -point.Y) else Vector2.zero
	elseif touches[input] and otherTouch(input) then
		-- dva prsty: přiblížení kolem jejich středu
		local other = otherTouch(input) :: Vector2
		local before, now = (touches[input] - other).Magnitude, (point - other).Magnitude
		if before > 5 and now > 5 then
			zoomAt((point + other) / 2, now / before)
		end
		goalPan = clampPan(goalPan - (point - touches[input]) / 2 / goalZoom)
		touches[input] = point
		dragged, dragLast = true, point
	elseif dragInput and (input == dragInput or (input.UserInputType == Enum.UserInputType.MouseMovement and dragInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		if touches[input] then
			touches[input] = point
		end
		if not dragged and (point - dragStart).Magnitude > DRAG_START then
			dragged, dragLast = true, point
		end
		if dragged then
			local move = (point - dragLast) / goalZoom
			goalPan = clampPan(goalPan - move)
			view.pan = goalPan
			velocity = velocity * 0.6 + move * 0.4
			dragLast = point
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	touches[input] = nil
	if input == dragInput then
		dragInput = nil
		if dragged and isOpen then
			goalPan = clampPan(goalPan - velocity * 7) -- strom ještě chvíli dojede
		end
		-- druhý prst, který zůstal na obrazovce, táhne dál
		local other = next(touches)
		if other then
			dragInput, dragStart, dragLast = other, touches[other], touches[other]
		end
	end
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.zero
	end
end)

local function connectNodes()
	for _, item in view.nodes do
		local node = item.node
		item.button.Activated:Connect(function(input)
			if not isOpen or dragged then
				return
			end
			local pad = input.UserInputType.Name:sub(1, 7) == "Gamepad"
			-- první klepnutí uzel ukáže, druhé ho koupí
			if (selected == node or pad) and node.id ~= "start" then
				tryBuy(node)
			else
				play("tap")
				select(node)
			end
		end)
		item.button.MouseEnter:Connect(function()
			if isOpen then
				tween(item.scale, 0.15, { Scale = item.rest * 1.08 })
			end
		end)
		item.button.MouseLeave:Connect(function()
			tween(item.scale, 0.15, { Scale = item.rest })
		end)
		item.button.SelectionGained:Connect(function()
			if isOpen then
				dragged = false
				play("tap")
				select(node)
				lookAt(node)
			end
		end)
		local ring = new("Frame", { Size = UDim2.new(1, 18, 1, 18), Position = UDim2.fromOffset(-9, -9), BackgroundTransparency = 1 })
		round(ring, UDim.new(1, 0))
		stroke(ring, 4, WHITE)
		item.button.SelectionImageObject = ring
	end
end

buyButton.Activated:Connect(function()
	tryBuy(selected)
end)
zoomIn.Activated:Connect(function()
	zoomAt(screenCenter(), 1.35)
end)
zoomOut.Activated:Connect(function()
	zoomAt(screenCenter(), 1 / 1.35)
end)
local jumpIndex = 0
jumpButton.Activated:Connect(function()
	if #affordable > 0 then
		jumpIndex = jumpIndex % #affordable + 1
		local node = affordable[jumpIndex]
		play("tap")
		select(node)
		lookAt(node, math.max(goalZoom, 0.8))
	end
end)

-- Otevření a zavření ----------------------------------------------------------------------------------------
local pointsSeen = -1
local lastCamera, lastScreen = Vector3.zero, Vector2.zero
local function onFrame(step: number)
	if stick ~= Vector2.zero then
		goalPan = clampPan(goalPan + stick * step * 900 / goalZoom)
	end
	local blend = 1 - math.exp(-9 * step)
	goalZoom = math.max(goalZoom, minZoom()) -- třeba po otočení telefonu
	view.zoom += (goalZoom - view.zoom) * blend
	view.zoom = math.max(view.zoom, minZoom())
	view.pan = clampPan(view.pan:Lerp(goalPan, blend), view.zoom)
	local camera, screen = Vector3.new(view.pan.X, view.pan.Y, view.zoom * 1000), gui.AbsoluteSize
	if (camera - lastCamera).Magnitude > 0.2 or screen ~= lastScreen then
		lastCamera, lastScreen = camera, screen
		local scale = math.clamp(math.min(screen.Y / 720, (screen.X - 48) / 1070), 0.5, 1.15)
		for _, item in hudScales do
			item.Scale = scale
		end
		pointsPlate.Position = UDim2.fromOffset(16, 10 + 96 * scale)
		zoomIn.Position = UDim2.new(1, -16, 1, -16 - 70 * scale)
		toast.Position = UDim2.new(0.5, 0, 1, -34 - 206 * scale)
		view.applyCamera()
	end
	view.animate(os.clock())
	-- koupené uzly, které jdou vylepšit o stupeň, dýchají stejně jako uzly k nákupu
	local beat = 0.5 + 0.5 * math.sin(os.clock() * 2.6)
	for id, item in view.nodes do
		if item.shown and item.state == "owned" and ready(buyStates[id]) then
			local size = StromData.SIZES[item.node.size] * (1.9 + 0.35 * beat)
			item.halo.Size = UDim2.fromOffset(size, size)
			item.halo.ImageTransparency = 0.5 - 0.3 * beat
		end
	end

	local left = points()
	if left ~= pointsSeen then
		if pointsSeen >= 0 then -- změna při otevřeném stromu: číslo poskočí
			pointsPop.Scale = 1.5
			tween(pointsPop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		pointsSeen = left
		pointsText.Text = tostring(left)
		pointsName.Text = if left == 1 then "SKILL POINT" else "SKILL POINTS"
		pointsInfo.Text = if left > 0 then "Ready to spend!" else "Level up or build"
		pointsDisc.BackgroundColor3 = if left > 0 then GOLD else GRAY
		refresh()
	end
end

local frameConnection: RBXScriptConnection? = nil
local opened = false
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	gui.Enabled, hud.Enabled = open, open
	table.clear(touches)
	dragInput, dragged, stick, flash.Visible, toast.Visible = nil, false, Vector2.zero, false, false
	if not open then
		if frameConnection then
			frameConnection:Disconnect()
			frameConnection = nil
		end
		local object = GuiService.SelectedObject
		if object and object:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		return
	end
	while not view.built do
		view.build(60)
	end
	if not opened then
		opened = true
		goalZoom = math.clamp(gui.AbsoluteSize.Y / 720 * 0.78, minZoom(), 1.05)
		goalPan = clampPan(Vector2.new(0, -60))
	end
	view.pan, view.zoom = goalPan, minZoom() -- nejdřív ukáže celý strom
	pointsSeen = -1
	shownOwned = table.clone(Vylepseni.owned(player))
	shownRanks = table.clone(Vylepseni.ranks(player))
	select(selected)
	refresh()
	frameConnection = RunService.RenderStepped:Connect(onFrame)
	if player:GetAttribute("StromStav") == "offline" then
		say("Saving is off right now")
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.delay(0.06, function() -- až po MenuClient, který vybírá svou záložku
			if isOpen then
				GuiService.SelectedObject = view.nodes[selected.id].button
			end
		end)
	end
end

-- Postaví strom po kouscích na pozadí, aby se první otevření nezaseklo.
task.spawn(function()
	task.wait(4)
	while not view.built do
		view.build(4)
		task.wait()
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, Vzhled.IMAGES)
	pcall(ContentProvider.PreloadAsync, ContentProvider, Ikony.SHEETS)
end)

local menu = playerGui:WaitForChild("MenuHud", 15)
local window = menu and menu:WaitForChild("Okno", 5)
local page = window and window:WaitForChild("Obchod", 5)
if window and page then
	local function sync()
		setOpen(window.Visible and page.Visible)
	end
	window:GetPropertyChangedSignal("Visible"):Connect(sync)
	page:GetPropertyChangedSignal("Visible"):Connect(sync)
	-- Křížek drží stejnou akci jako B na ovladači, takže menu zavře MenuClient.
	new("InputBinding", { Name = "StromKrizek", UIButton = closeButton }, closeAction)
	closeButton.Activated:Connect(function()
		task.wait(0.1)
		if isOpen then
			window.Visible = false
		end
	end)
	sync()
else
	-- Bez menu si strom otevírání hlídá sám.
	shopAction.Pressed:Connect(function()
		setOpen(not isOpen)
	end)
	closeAction.Pressed:Connect(function()
		setOpen(false)
	end)
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)
end

while not view.built do
	task.wait()
end
connectNodes()
