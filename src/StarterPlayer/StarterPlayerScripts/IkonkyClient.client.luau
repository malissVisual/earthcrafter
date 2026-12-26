-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- UI hry: karta úkolu, postup stavby, spodní panel, odpočet a závěrečná obrazovka.
-- Jen čte stav z workspace.Site. Obrázky jsou v ReplicatedStorage.Ikonky.
-- Starou kartu, nápovědu a nápis z KopaniClient za běhu schová (viz takeOldHud).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FINAL_TIME = 3.5 -- jak dlouho svítí velká závěrečná karta

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local icons = ReplicatedStorage:WaitForChild("Ikonky")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local MenuData = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("MenuData"))
local Obrazky = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Obrazky")) -- 3D ikonky z Blenderu
local site = workspace:WaitForChild("Site")
local ghosts = site:WaitForChild("Ghosts")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220)
local SAND, WHITE = Color3.fromRGB(232, 214, 178), Color3.new(1, 1, 1)
local GREEN, ORANGE, RED = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 184, 64), Color3.fromRGB(205, 70, 62)
local TOUCH_ICON = { Choose = "vybrat", Dig = "kopat", Build = "stavet" }

local gui = Instance.new("ScreenGui")
gui.Name = "IkonkyHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Stavební kousky ---------------------------------------------------------------
local function round(instance: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = instance
end

local function box(name: string, parent: Instance, position: UDim2, size: UDim2, color: Color3, border: number, radius: UDim?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	round(frame, radius or UDim.new(0, 14))
	if border > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = border
		stroke.Color = DARK
		stroke.Parent = frame
	end
	frame.Parent = parent
	return frame
end

local function label(name: string, parent: Instance, position: UDim2, size: UDim2, textSize: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Position = position
	text.Size = size
	text.BackgroundTransparency = 1
	text.FontFace = FONT
	text.TextColor3 = color
	text.TextSize = textSize
	text.Text = ""
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Parent = parent
	return text
end

local function list(parent: Instance, padding: number)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
end

local function pad(parent: Instance, x: number, y: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, x), UDim.new(0, x)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, y), UDim.new(0, y)
	padding.Parent = parent
end

local function setIcon(frame: Frame, name: string?)
	if frame:GetAttribute("Ikonka") == name then
		return
	end
	frame:SetAttribute("Ikonka", name)
	local old = frame:FindFirstChild("Obrazek")
	if old then
		old:Destroy()
	end
	local id = name and Obrazky[name]
	local source = name and icons:FindFirstChild(name)
	local icon: GuiObject? = nil
	if id and id ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.ScaleType = Enum.ScaleType.Fit
		picture.Image = id
		icon = picture
	elseif source then
		icon = source:Clone()
	end
	if icon then
		icon.Name = "Obrazek"
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		-- prkna a cihly jsou nízké a široké, proto o kousek větší
		local size = if not icon:IsA("ImageLabel") then 0.82 elseif name == "prkna" or name == "hlina" then 1 else 0.9
		icon.Size = UDim2.fromScale(size, size)
		icon.Parent = frame
	end
end

-- Na malé obrazovce se všechno zmenší.
local scales: { UIScale } = {}
local function scaled(frame: Frame): Frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	table.insert(scales, scale)
	return frame
end

-- Karta úkolu ---------------------------------------------------------------------
local card = scaled(box("Ukol", gui, UDim2.fromOffset(12, 8), UDim2.fromOffset(330, 100), CREAM, 3))
local cardIcon = box("Ikona", card, UDim2.fromOffset(10, 10), UDim2.fromOffset(80, 80), SAND, 0)
local stepText = label("Krok", card, UDim2.fromOffset(102, 9), UDim2.fromOffset(216, 18), 16, Color3.fromRGB(150, 98, 54))
stepText.TextXAlignment = Enum.TextXAlignment.Left
local taskText = label("Nazev", card, UDim2.fromOffset(102, 27), UDim2.fromOffset(216, 32), 25, DARK)
taskText.TextXAlignment = Enum.TextXAlignment.Left
local bar = box("Postup", card, UDim2.fromOffset(102, 64), UDim2.fromOffset(216, 24), DARK, 0, UDim.new(1, 0))
local fill = box("Vypln", bar, UDim2.fromOffset(3, 3), UDim2.new(0, 0, 1, -6), GREEN, 0, UDim.new(1, 0))
local percent = label("Procenta", bar, UDim2.new(), UDim2.fromScale(1, 1), 16, WHITE)
percent.ZIndex = 2

-- Postup celé stavby ----------------------------------------------------------------
local strip = scaled(box("Kroky", gui, UDim2.new(0.5, 0, 0, 8), UDim2.fromOffset(0, 60), CREAM, 3, UDim.new(1, 0)))
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.AutomaticSize = Enum.AutomaticSize.X
pad(strip, 10, 0)
list(strip, 0)
local nodes, links = {}, {}
for index, name in { "koliky", "kopat", "stavet", "voda", "hotovo" } do
	if index > 1 then
		local link = box("Spoj_" .. name, strip, UDim2.new(), UDim2.fromOffset(18, 6), SAND, 0, UDim.new())
		link.LayoutOrder = index * 2 - 1
		links[name] = link
	end
	local node = box(name, strip, UDim2.new(), UDim2.fromOffset(44, 44), SAND, 0, UDim.new(1, 0))
	node.LayoutOrder = index * 2
	setIcon(node, name)
	node.Obrazek.Size = UDim2.fromScale(0.78, 0.78)
	nodes[name] = node
end

-- Štítek nahoře: odpočet ----------------------------------------------------------------
local pill = scaled(box("Odpocet", gui, UDim2.new(0.5, 0, 0, 8), UDim2.fromOffset(0, 60), CREAM, 3, UDim.new(1, 0)))
pill.AnchorPoint = Vector2.new(0.5, 0)
pill.AutomaticSize = Enum.AutomaticSize.X
pad(pill, 14, 0)
list(pill, 8)
local pillIcon = box("Ikona", pill, UDim2.new(), UDim2.fromOffset(50, 50), CREAM, 0)
pillIcon.LayoutOrder = 1
local pillText = label("Text", pill, UDim2.new(), UDim2.fromOffset(0, 50), 28, DARK)
pillText.AutomaticSize = Enum.AutomaticSize.X
pillText.TextTruncate = Enum.TextTruncate.None
pillText.LayoutOrder = 2

-- Spodní panel -----------------------------------------------------------------------------
local panel = scaled(box("Panel", gui, UDim2.fromScale(0.5, 0.96), UDim2.fromOffset(0, 84), CREAM, 3, UDim.new(0, 18)))
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.AutomaticSize = Enum.AutomaticSize.X
pad(panel, 12, 0)
list(panel, 10)
local panelTexts = Instance.new("Frame")
panelTexts.Name = "Texty"
panelTexts.BackgroundTransparency = 1
panelTexts.AutomaticSize = Enum.AutomaticSize.X
panelTexts.Size = UDim2.fromOffset(0, 64)
panelTexts.LayoutOrder = 100
panelTexts.Parent = panel
local keyText = label("Klavesa", panelTexts, UDim2.fromOffset(0, 3), UDim2.fromOffset(0, 24), 15, WHITE)
keyText.AutomaticSize = Enum.AutomaticSize.X
keyText.TextTruncate = Enum.TextTruncate.None
keyText.BackgroundTransparency = 0
round(keyText, UDim.new(0, 8))
pad(keyText, 9, 0)
local panelText = label("Text", panelTexts, UDim2.fromOffset(0, 30), UDim2.fromOffset(0, 32), 25, DARK)
panelText.AutomaticSize = Enum.AutomaticSize.X
panelText.TextTruncate = Enum.TextTruncate.None

local slots: { Frame } = {}
local function slot(index: number): Frame
	if not slots[index] then
		local frame = box("Ikona" .. index, panel, UDim2.new(), UDim2.fromOffset(64, 64), SAND, 0)
		frame.LayoutOrder = index
		slots[index] = frame
	end
	return slots[index]
end
local countText = label("Pocet", slot(1), UDim2.new(1, -8, 0, 6), UDim2.fromOffset(38, 26), 20, DARK)
countText.AnchorPoint = Vector2.new(0.5, 0.5)
countText.BackgroundTransparency = 0
countText.BackgroundColor3 = ORANGE
countText.ZIndex = 5
round(countText, UDim.new(0, 10))

-- u tlačítka na mobilu
local touchIcon = box("Tlacitko", gui, UDim2.new(1, -212, 1, -126), UDim2.fromOffset(46, 46), CREAM, 3)
touchIcon.AnchorPoint = Vector2.new(0.5, 0.5)

-- Závěrečná karta -----------------------------------------------------------------------------
local final = scaled(box("Zaver", gui, UDim2.fromScale(0.5, 0.45), UDim2.fromOffset(430, 324), CREAM, 4, UDim.new(0, 22)))
final.AnchorPoint = Vector2.new(0.5, 0.5)
final.Visible = false
setIcon(box("Vlajka", final, UDim2.new(0.5, -48, 0, -44), UDim2.fromOffset(96, 96), ORANGE, 4, UDim.new(1, 0)), "hotovo")
label("Hotovo", final, UDim2.fromOffset(15, 58), UDim2.new(1, -30, 0, 50), 50, GREEN:Lerp(DARK, 0.25)).Text = "DONE!"
local finalName = label("Stavba", final, UDim2.fromOffset(15, 106), UDim2.new(1, -30, 0, 34), 28, DARK)
local function finalRow(y: number, icon: string, title: string): (TextLabel, TextLabel)
	local row = box("Radek_" .. icon, final, UDim2.fromOffset(20, y), UDim2.new(1, -40, 0, 70), SAND, 0)
	setIcon(box("Ikona", row, UDim2.fromOffset(8, 7), UDim2.fromOffset(56, 56), CREAM, 0), icon)
	local titleText = label("Nadpis", row, UDim2.fromOffset(76, 9), UDim2.new(1, -170, 0, 20), 16, Color3.fromRGB(150, 98, 54))
	titleText.TextXAlignment = Enum.TextXAlignment.Left
	titleText.Text = title
	local name = label("Hrac", row, UDim2.fromOffset(76, 29), UDim2.new(1, -170, 0, 30), 24, DARK)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local amount = label("Pocet", row, UDim2.new(1, -92, 0, 0), UDim2.new(0, 80, 1, 0), 30, DARK)
	amount.TextXAlignment = Enum.TextXAlignment.Right
	return name, amount
end
local digName, digCount = finalRow(154, "kopat", "BEST DIGGER")
local buildName, buildCount = finalRow(234, "stavet", "BEST BUILDER")

-- Kdo kolik udělal v tomhle kole. leaderstats počítají od připojení, proto si pamatuju začátek kola.
local startStats: { [Player]: { [string]: number } } = {}
local function stat(who: Player, name: string): number
	local stats = who:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value then value.Value else 0
end
local function startRound()
	table.clear(startStats)
	for _, who in Players:GetPlayers() do
		startStats[who] = { ["Dug"] = stat(who, "Dug"), ["Built"] = stat(who, "Built") }
	end
end
local function showBest(name: string, nameText: TextLabel, amountText: TextLabel)
	local best, amount = nil, 0
	for _, who in Players:GetPlayers() do
		local made = stat(who, name) - (if startStats[who] then startStats[who][name] else 0)
		if made > amount then
			best, amount = who, made
		end
	end
	nameText.Text = if best then best.DisplayName else "nobody"
	amountText.Text = tostring(amount)
end

-- Staré UI -----------------------------------------------------------------------------------
-- KopaniClient do něj dál píše texty, jen není vidět. Klávesu a varování si z něj čtu.
local oldKey: TextLabel? = nil
local oldText: TextLabel? = nil
local function takeOldHud()
	local old = playerGui:WaitForChild("KopaniHud")
	while not old:FindFirstChildOfClass("TextButton") do
		task.wait()
	end
	for _, child in old:GetChildren() do
		local isHint = child:FindFirstChildOfClass("UIListLayout") ~= nil
		if isHint then
			for _, text in child:GetChildren() do
				if text:IsA("TextLabel") and text.LayoutOrder == 1 then
					oldKey = text
				elseif text:IsA("TextLabel") then
					oldText = text
				end
			end
		end
		local isCard = child:IsA("Frame") and child.Size == UDim2.fromOffset(300, 122)
		if isHint or isCard or child:IsA("TextLabel") then
			child.Parent = nil
		end
	end
end

-- Obnovování ----------------------------------------------------------------------------------
local function materialName(id: string): string
	local def = Stavby.MATERIALS[id]
	return if def then def.name else id
end

local function neededMaterials(): { string }
	local found = {}
	for _, ghost in ghosts:GetChildren() do
		local id = ghost:GetAttribute("Material")
		if id and not table.find(found, id) then
			table.insert(found, id)
		end
	end
	table.sort(found)
	return found
end

local function refreshPanel(phase: string?)
	local shown, text, warning = {}, "", false
	local carry = player:GetAttribute("Carry")
	local key = if oldKey then oldKey.Text else ""
	if phase == "Choose" then
		shown, text = { "vybrat" }, "Pick a build on the board"
	elseif phase == "Dig" then
		shown, text = { "kopat" }, "Dig inside the white lines"
	elseif phase == "Build" and player:GetAttribute("Pushing") then
		shown, text = { "kolecko" }, "Park the wheelbarrow. Load it at a pile"
	elseif phase == "Build" and key == "WORKBENCH" and oldText then
		-- Surový materiál a pracovní stůl: větu skládá KopaniClient.
		shown = if carry then { Stavby.madeOf(carry) } else {}
		text = oldText.Text:sub(1, 1):upper() .. oldText.Text:sub(2)
	elseif phase == "Build" and carry then
		warning = key == "WRONG SPOT"
		shown, text = { carry }, if warning then "This needs a different material" else "Place on the blue outline"
	elseif phase == "Build" then
		-- Ikonky materiálů vedle textu jsou zatím vypnuté (vypadalo to jako inventář). Zapnout: shown = neededMaterials()
		local names = {}
		for _, id in neededMaterials() do
			table.insert(names, materialName(Stavby.rawOf(id)))
		end
		text = if #names > 0 then "Go get: " .. table.concat(names, ", ") else "Wait a moment"
	end
	local menuHud = playerGui:FindFirstChild("MenuHud")
	local menuWindow = menuHud and menuHud:FindFirstChild("Okno")
	panel.Visible = text ~= "" and not (menuWindow and menuWindow.Visible)
	panel.BackgroundColor3 = if warning then Color3.fromRGB(255, 205, 190) else CREAM
	panelText.Text = text
	keyText.Text = key
	keyText.Visible = key ~= ""
	keyText.BackgroundColor3 = if warning then RED else DARK
	for index = 1, math.max(#shown, #slots) do
		local frame = slot(index)
		frame.Visible = shown[index] ~= nil
		setIcon(frame, shown[index])
	end
	countText.Visible = phase == "Build" and carry ~= nil and not player:GetAttribute("Pushing")
	countText.Text = `{player:GetAttribute("CarryCount") or 0}×`
end

local function refreshSteps(current: string?, hasWater: boolean)
	strip.Visible = current ~= nil
	local passed = true
	for _, name in { "koliky", "kopat", "stavet", "voda", "hotovo" } do
		local node, link = nodes[name], links[name]
		local used = name ~= "voda" or hasWater
		local isCurrent = name == current
		if isCurrent then
			passed = false
		end
		node.Visible = used
		node.BackgroundColor3 = if isCurrent then ORANGE elseif passed then GREEN else SAND
		node.Size = if isCurrent then UDim2.fromOffset(52, 52) else UDim2.fromOffset(44, 44)
		if link then
			link.Visible = used
			link.BackgroundColor3 = if passed or isCurrent then GREEN else SAND
		end
	end
end

local lastPhase: string? = nil
local finalUntil = 0
local finalLeaving = false
local function refresh()
	local phase = site:GetAttribute("Phase")
	local building = Stavby.LIST[site:GetAttribute("Building") or ""]
	local endsAt = site:GetAttribute("EndsAt")
	local left = if endsAt then math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())) else nil
	local step = site:GetAttribute("Step") or 1

	if phase ~= lastPhase then
		if lastPhase == nil or lastPhase == "Choose" or lastPhase == "Show" then
			startRound()
		end
		if phase == "Show" then
			finalUntil = os.clock() + FINAL_TIME
			finalLeaving = false
			final.Position = UDim2.fromScale(0.5, -0.4)
			TweenService:Create(final, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.45) }):Play()
		end
		lastPhase = phase
	end

	local current = nil
	if phase == "Dig" then
		current = "kopat"
	elseif phase == "Water" then
		current = "voda"
	elseif phase == "Build" then
		current = if step == 1 then "koliky" else "stavet"
	end
	refreshSteps(current, building ~= nil and building.water ~= nil)

	card.Visible = current ~= nil
	if current then
		local progress = math.clamp(site:GetAttribute("Progress") or 0, 0, 1)
		setIcon(cardIcon, current)
		stepText.Text = `STEP {step} / {site:GetAttribute("Steps") or 1}`
		taskText.Text = site:GetAttribute("StepName") or ""
		fill.Size = UDim2.new(progress, -6 * progress, 1, -6)
		fill.Visible = progress > 0.08
		percent.Text = `{math.floor(progress * 100 + 0.001)} %`
	end

	final.Visible = phase == "Show" and os.clock() < finalUntil
	if final.Visible then
		if not finalLeaving and os.clock() > finalUntil - 0.35 then
			finalLeaving = true
			TweenService:Create(final, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, -0.4) }):Play()
		end
		finalName.Text = if building then building.name else ""
		showBest("Dug", digName, digCount)
		showBest("Built", buildName, buildCount)
	end

	pill.Visible = left ~= nil and (phase == "Choose" or phase == "Show")
	if pill.Visible then
		setIcon(pillIcon, "cas")
		pillText.Text = if phase == "Choose" then `Starting in {left}` else `Vote ends in {left}s`
	end

	refreshPanel(phase)

	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	touchIcon.Visible = touch and TOUCH_ICON[phase] ~= nil
	setIcon(touchIcon, TOUCH_ICON[phase])

	local size = gui.AbsoluteSize
	local sizes = MenuData.SETTINGS.velikost
	local wanted = sizes.values[player:GetAttribute("Nast_velikost") or sizes.default]
	local scale = math.clamp(math.min(size.X / 1150, size.Y / 620), 0.6, 1.25) * wanted
	for _, item in scales do
		item.Scale = scale
	end
end

task.spawn(takeOldHud)
while true do
	refresh()
	task.wait(0.1)
end
