-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Políčka v lobby (Workspace.Mistnosti). Hostitel (první na políčku) tu vybere stavbu a počet lidí, dole je panel jeho party:
-- START hned, nebo počkat na další. Kdo stoupne na políčko party, která už staví, může se přidat.
-- Zamčené stavby se tu kupují za peníze (cena je v Stavby, odečítá StromServer). Partě stačí, když ji má hostitel.
-- Karty se berou ze Stavby.ORDER, nová stavba se tu ukáže sama. Fotku přidej do PHOTOS. O startu rozhoduje KopaniServer.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local roomEvent = ReplicatedStorage:WaitForChild("RoomEvent")
local rooms = workspace:WaitForChild("Mistnosti")

local MAX_PLAYERS = 8 -- stejně jako ROOM_MAX v KopaniServer
local picked: string? = nil -- vybraná karta
local amount = 4 -- kolik lidí se vejde do party

-- Peníze hráče a jejich zápis, třeba $25,000.
local function money(): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Money")
	return if value then (value :: IntValue).Value else 0
end
local function dollars(value: number): string
	local text = tostring(value):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (text:gsub("^,", ""))
end

local PHOTOS = { bazen = "rbxassetid://137152408981308", podzemni = "rbxassetid://132300697307983", tajny = "rbxassetid://138843307442963" }
-- Fotky velkých staveb jsou po čtyřech na jednom obrázku (1024 x 648): vlevo nahoře, vpravo nahoře, vlevo dole, vpravo dole.
local SHEETS = {
	{ 112514672790341, "campfire", "primitive_shelter", "rainwater_collector", "hammock_grove" },
	{ 94807353260842, "wooden_storage", "outdoor_kitchen", "fruit_stall", "clay_furnace" },
	{ 118128152106820, "bamboo_hut", "bamboo_bridge", "small_farm", "underground_house" },
	{ 89713463976518, "fishing_dock", "watchtower", "tree_house", "water_wheel" },
	{ 125478785016110, "underground_pool", "waterfall_house", "underground_villa", "bamboo_mansion" },
	{ 74525824431580, "hidden_base", "jungle_villa", "sky_pagoda", "tropical_resort" },
	{ 129548418795683, "massive_pool", "underground_temple", "underground_mansion" },
}
local SHEET_PHOTO = Vector2.new(512, 324)
local function showPhoto(photo: ImageLabel, id: string)
	for _, sheet in SHEETS do
		local place = table.find(sheet, id)
		if place then
			local corner = Vector2.new((place - 2) % 2, (place - 2) // 2) * SHEET_PHOTO
			photo.Image = "rbxassetid://" .. sheet[1]
			photo.ScaleType = Enum.ScaleType.Stretch
			-- Výřez má stejný poměr stran jako karta, takže se fotka nenatáhne.
			local function crop()
				local size = photo.AbsoluteSize
				if size.X > 1 and size.Y > 1 then
					local cut = (SHEET_PHOTO - Vector2.new(4, 4)) / size
					local rect = size * math.min(cut.X, cut.Y)
					photo.ImageRectSize = rect
					photo.ImageRectOffset = corner + (SHEET_PHOTO - rect) / 2
				end
			end
			photo:GetPropertyChangedSignal("AbsoluteSize"):Connect(crop)
			crop()
			return
		end
	end
	photo.Image = PHOTOS[id] or ""
end

local WHITE, GOLD = Color3.new(1, 1, 1), Color3.fromRGB(255, 211, 62)
local OUTLINE, PLATE, CARD = Color3.fromRGB(52, 29, 17), Color3.fromRGB(65, 38, 24), Color3.fromRGB(255, 239, 205)
local GREEN, TEAL = Color3.fromRGB(91, 190, 48), Color3.fromRGB(28, 119, 112)
local INK, CREAM = Color3.fromRGB(96, 59, 35), Color3.fromRGB(255, 246, 224)
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local HEAVY, MEDIUM = Font.new(FAMILY, Enum.FontWeight.ExtraBold), Font.new(FAMILY, Enum.FontWeight.Medium)
local WIDTH, HEIGHT = 920, 576
local CARD_WIDTH, CARD_GAP = 420, 20

local gui = Instance.new("ScreenGui")
gui.Name = "VyberHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function round(instance: GuiObject, radius: number, border: number, color: Color3?): UIStroke
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = border, color or OUTLINE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = border > 0
	stroke.Parent = instance
	return stroke
end

-- Prkna jsou v relativních souřadnicích, při otočení telefonu se nic nevytváří znovu.
local function bevel(object: GuiObject)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.89, Color3.fromRGB(237, 228, 213)),
		ColorSequenceKeypoint.new(0.90, Color3.fromRGB(167, 146, 127)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(139, 120, 104)),
	})
	shade.Parent = object
end

local function detail(parent: GuiObject, position: UDim2, size: UDim2, color: Color3): Frame
	local part = Instance.new("Frame")
	part.Position, part.Size = position, size
	part.BackgroundColor3, part.BorderSizePixel = color, 0
	part.Parent = parent
	return part
end

local function timber(parent: Frame, rows: number)
	parent.BackgroundColor3 = OUTLINE
	local random = Random.new(31)
	for row = 0, rows - 1 do
		local tone = random:NextNumber(0.88, 1)
		local board = detail(parent, UDim2.new(0, 1, row / rows, 1), UDim2.new(1, -2, 1 / rows, -2),
			Color3.fromRGB(183 * tone, 103 * tone, 49 * tone))
		board.ZIndex = 0
		round(board, 10, 0)
		bevel(board)
		detail(board, UDim2.fromOffset(10, 1), UDim2.new(1, -20, 0, 2), CREAM).BackgroundTransparency = 0.65
		for _ = 1, 7 do
			local grain = detail(board, UDim2.fromScale(random:NextNumber(0.03, 0.7), random:NextNumber(0.1, 0.84)),
				UDim2.new(random:NextNumber(0.07, 0.26), 0, 0, random:NextInteger(1, 3)), OUTLINE)
			grain.BackgroundTransparency = 0.83
		end
	end
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			local pin = detail(parent, UDim2.new(x, if x == 0 then 12 else -12, y, if y == 0 then 12 else -12),
				UDim2.fromOffset(11, 11), GOLD)
			pin.AnchorPoint = Vector2.new(0.5, 0.5)
			round(pin, 6, 1)
			bevel(pin)
		end
	end
end

local function shadow(text: TextLabel | TextButton, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = OUTLINE, thickness
	stroke.Parent = text
end

local function write(parent: Instance, position: UDim2, size: UDim2, textSize: number, font: Font, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3 = font, textSize, color
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

local function button(parent: Instance, position: UDim2, size: UDim2, color: Color3, text: string, textSize: number): TextButton
	local new = Instance.new("TextButton")
	new.Position, new.Size = position, size
	new.BackgroundColor3 = color
	new.FontFace, new.TextSize, new.TextColor3, new.Text = HEAVY, textSize, WHITE, text
	new.Parent = parent
	round(new, 12, 2)
	bevel(new)
	if color == GOLD then
		new.TextColor3 = OUTLINE
	else
		shadow(new, 1.5)
	end
	return new
end

-- Okno ---------------------------------------------------------------------------------------
local window = Instance.new("Frame")
window.Name = "Okno"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
timber(window, 8)
window.Active = true
window.Visible = false
window.Parent = gui
round(window, 12, 2)
local scale = Instance.new("UIScale")
scale.Parent = window

local heading = write(window, UDim2.fromOffset(28, 14), UDim2.fromOffset(350, 40), 32, HEAVY, WHITE)
heading.Text = "Choose a build"
shadow(heading, 2.5)
local statusText = write(window, UDim2.fromOffset(28, 52), UDim2.fromOffset(500, 24), 19, MEDIUM, GOLD)
shadow(statusText, 1.5)
statusText.TextTruncate = Enum.TextTruncate.AtEnd
local closeButton = button(window, UDim2.new(1, -66, 0, 18), UDim2.fromOffset(46, 46), Color3.fromRGB(214, 74, 60), "X", 24)

local list = Instance.new("ScrollingFrame")
list.Name = "Stavby"
list.Position, list.Size = UDim2.fromOffset(16, 88), UDim2.new(1, -32, 0, 392)
list.BackgroundTransparency, list.BorderSizePixel = 1, 0
list.ScrollingDirection = Enum.ScrollingDirection.X
list.ScrollBarThickness = 5
list.ScrollBarImageColor3 = GOLD
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.X
list.Parent = window
local padding = Instance.new("UIPadding")
padding.PaddingLeft, padding.PaddingRight, padding.PaddingTop = UDim.new(0, 12), UDim.new(0, 12), UDim.new(0, 6)
padding.Parent = list
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, CARD_GAP)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local compact = false
local function scrollTo(index: number)
	local limit = math.max(0, list.AbsoluteCanvasSize.X - list.AbsoluteWindowSize.X)
	local x = math.min((index - 1) * (CARD_WIDTH + CARD_GAP) * scale.Scale, limit)
	TweenService:Create(list, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = Vector2.new(x, 0) }):Play()
end
local function firstVisible(): number
	return math.clamp(math.round(list.CanvasPosition.X / ((CARD_WIDTH + CARD_GAP) * scale.Scale)) + 1, 1, #Stavby.ORDER)
end
local arrows = {}
for index, way in { -1, 1 } do
	local arrow = button(window, UDim2.new(if way < 0 then 0 else 1, 0, 0, 250), UDim2.fromOffset(52, 64), GOLD, if way < 0 then "<" else ">", 34)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.TextColor3 = OUTLINE
	arrow.ZIndex = 5
	arrow.Selectable = false
	arrow.Activated:Connect(function()
		scrollTo(math.max(1, firstVisible() + way * (if compact then 1 else 2)))
	end)
	arrows[index] = arrow
end

-- Karty -------------------------------------------------------------------------------------------
type Card = { button: TextButton, stroke: UIStroke, choose: TextLabel, photo: ImageLabel, lock: Frame, stamp: TextLabel }
local cards: { [string]: Card } = {}
local images = {}
for index, id in Stavby.ORDER do
	local def = Stavby.LIST[id]
	-- Klikací je celá karta, aby se dalo trefit i na mobilu.
	local card = Instance.new("TextButton")
	card.Name = id
	card.LayoutOrder = index
	card.Size = UDim2.fromOffset(CARD_WIDTH, 366)
	card.BackgroundColor3 = CARD
	card.AutoButtonColor = false
	card.Text = ""
	card.Parent = list
	local stroke = round(card, 16, 2)

	local frame = Instance.new("CanvasGroup") -- ořízne přiblíženou fotku do kulatých rohů
	frame.Position, frame.Size = UDim2.fromOffset(10, 10), UDim2.fromOffset(CARD_WIDTH - 20, 228)
	frame.BackgroundColor3 = def.color
	frame.Parent = card
	round(frame, 14, 0)
	local photo = Instance.new("ImageLabel")
	photo.AnchorPoint, photo.Position, photo.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	photo.BackgroundTransparency = 1
	photo.ScaleType = Enum.ScaleType.Crop
	photo.Parent = frame
	showPhoto(photo, id)
	table.insert(images, photo)

	-- zámek přes fotku, dokud stavba není koupená
	local lock = Instance.new("Frame")
	lock.Name = "Zamek"
	lock.AnchorPoint, lock.Position, lock.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(CARD_WIDTH / 2, 130), UDim2.fromOffset(64, 80)
	lock.BackgroundTransparency = 1
	lock.Visible = false
	lock.Parent = card
	local shackle = detail(lock, UDim2.fromOffset(15, 6), UDim2.fromOffset(34, 50), OUTLINE)
	shackle.BackgroundTransparency = 1
	round(shackle, 17, 9, CREAM)
	local body = detail(lock, UDim2.fromOffset(0, 32), UDim2.fromOffset(64, 48), GOLD)
	body.ZIndex = 2
	round(body, 11, 3)
	bevel(body)
	local hole = detail(body, UDim2.fromOffset(28, 15), UDim2.fromOffset(8, 18), OUTLINE)
	round(hole, 4, 0)

	-- obtížnost: 1 až 5 hvězd
	local chip = write(card, UDim2.fromOffset(20, 20), UDim2.fromOffset(132, 32), 25, HEAVY, GOLD, Enum.TextXAlignment.Center)
	chip.RichText = true
	chip.Text = string.rep("★", def.stars) .. `<font color="#657475">{string.rep("★", 5 - def.stars)}</font>`
	chip.BackgroundTransparency, chip.BackgroundColor3 = 0, PLATE
	round(chip, 10, 1)

	-- razítko na stavbě, kterou hráč už někdy dokončil
	local stamp = write(card, UDim2.fromOffset(CARD_WIDTH - 88, 42), UDim2.fromOffset(120, 40), 25, HEAVY, WHITE, Enum.TextXAlignment.Center)
	stamp.Name = "Razitko"
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.Rotation = 7
	stamp.BackgroundTransparency, stamp.BackgroundColor3 = 0, Color3.fromRGB(46, 138, 40)
	stamp.Visible = false
	round(stamp, 8, 3, CREAM)
	shadow(stamp, 1.5)

	write(card, UDim2.fromOffset(16, 244), UDim2.new(1, -32, 0, 32), 27, HEAVY, OUTLINE).Text = def.name
	local info = write(card, UDim2.fromOffset(16, 275), UDim2.new(1, -32, 0, 24), 17, MEDIUM, INK)
	info.Text = def.info
	info.TextTruncate = Enum.TextTruncate.AtEnd
	local choose = write(card, UDim2.fromOffset(14, 308), UDim2.new(1, -28, 0, 46), 22, HEAVY, WHITE, Enum.TextXAlignment.Center)
	choose.BackgroundTransparency, choose.BackgroundColor3 = 0, TEAL
	choose.Text = "SELECT"
	round(choose, 10, 1)
	bevel(choose)

	local function zoom(on: boolean)
		TweenService:Create(photo, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(if on then 1.035 else 1, if on then 1.035 else 1) }):Play()
	end
	card.MouseEnter:Connect(function() zoom(true) end)
	card.MouseLeave:Connect(function() zoom(false) end)
	card.SelectionGained:Connect(function() zoom(true) end)
	card.SelectionLost:Connect(function() zoom(false) end)
	card.Activated:Connect(function()
		picked = id
	end)
	cards[id] = { button = card, stroke = stroke, choose = choose, photo = photo, lock = lock, stamp = stamp }
end
-- Tři průhledné mřížky stačí i při posunu mezi dvěma dvojicemi plánů.
local grids = {}
for i = 1, 3 do
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.ZIndex = 0
	grid.Position, grid.Size = UDim2.fromOffset(0, 238), UDim2.fromOffset(CARD_WIDTH, 70)
	for x = 20, CARD_WIDTH - 10, 24 do
		detail(grid, UDim2.fromOffset(x, 0), UDim2.fromOffset(1, 70), INK).BackgroundTransparency = 0.92
	end
	for y = 12, 62, 24 do
		detail(grid, UDim2.fromOffset(4, y), UDim2.fromOffset(CARD_WIDTH - 8, 1), INK).BackgroundTransparency = 0.92
	end
	grids[i] = grid
end
local function updateGrids()
	local first = math.max(1, math.floor(list.CanvasPosition.X / ((CARD_WIDTH + CARD_GAP) * scale.Scale)) + 1)
	for i, grid in grids do
		local id = Stavby.ORDER[first + i - 1]
		local target = if id then cards[id].button else nil
		if grid.Parent ~= target then
			grid.Parent = target
		end
	end
end
list:GetPropertyChangedSignal("CanvasPosition"):Connect(updateGrids)

-- Hvězdy nahoře: skok na první stavbu s takovou obtížností.
local jumps = {}
for stars = 1, 5 do
	local jump = button(window, UDim2.new(1, -388 + (stars - 1) * 62, 0, 20), UDim2.fromOffset(56, 42), GOLD, `{stars}★`, 21)
	jumps[stars] = jump
	jump.BackgroundColor3, jump.TextColor3 = PLATE, GOLD
	jump.Activated:Connect(function()
		for index, id in Stavby.ORDER do
			if Stavby.LIST[id].stars >= stars then
				scrollTo(index)
				return
			end
		end
	end)
end
task.spawn(function()
	ContentProvider:PreloadAsync(images) -- ať fotky při otevření nenaskakují
end)

-- Spodek okna: kolik lidí a potvrzení --------------------------------------------------------------
local playerLabel = write(window, UDim2.fromOffset(28, 496), UDim2.fromOffset(110, 58), 24, HEAVY, WHITE)
playerLabel.Text = "Players"
shadow(playerLabel, 2)
local minus = button(window, UDim2.fromOffset(140, 497), UDim2.fromOffset(56, 56), GOLD, "-", 34)
local amountText = write(window, UDim2.fromOffset(200, 496), UDim2.fromOffset(60, 58), 32, HEAVY, CREAM, Enum.TextXAlignment.Center)
amountText.BackgroundTransparency, amountText.BackgroundColor3 = 0, PLATE
round(amountText, 10, 0)
local plus = button(window, UDim2.fromOffset(264, 497), UDim2.fromOffset(56, 56), GOLD, "+", 34)
local amountInfo = write(window, UDim2.fromOffset(338, 496), UDim2.fromOffset(250, 58), 18, MEDIUM, CREAM)
amountInfo.TextWrapped = true
shadow(amountInfo, 1.5)
local createButton = button(window, UDim2.new(1, -308, 0, 495), UDim2.fromOffset(280, 60), GREEN, "", 26)

-- Panel party dole na obrazovce ---------------------------------------------------------------------
local GREY = Color3.fromRGB(77, 91, 93)
local panel = Instance.new("Frame")
panel.Name = "Parta"
panel.AnchorPoint, panel.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -24)
panel.Size = UDim2.fromOffset(640, 136)
timber(panel, 3)
panel.Active = true
panel.Visible = false
panel.Parent = gui
round(panel, 12, 2)
local panelScale = Instance.new("UIScale")
panelScale.Parent = panel
local photoFrame = Instance.new("CanvasGroup")
photoFrame.Position, photoFrame.Size = UDim2.fromOffset(12, 12), UDim2.fromOffset(168, 112)
photoFrame.BackgroundColor3 = PLATE
photoFrame.Parent = panel
round(photoFrame, 14, 2, GOLD)
local noPhoto = write(photoFrame, UDim2.new(), UDim2.fromScale(1, 1), 60, HEAVY, GOLD, Enum.TextXAlignment.Center)
noPhoto.Text = "?"
local titleText = write(panel, UDim2.fromOffset(196, 14), UDim2.fromOffset(244, 32), 26, HEAVY, WHITE)
titleText.TextTruncate = Enum.TextTruncate.AtEnd
local peopleText = write(panel, UDim2.fromOffset(196, 47), UDim2.fromOffset(244, 42), 18, HEAVY, GOLD)
peopleText.TextWrapped = true
peopleText.TextScaled = true
local peopleLimit = Instance.new("UITextSizeConstraint")
peopleLimit.MaxTextSize = 18
peopleLimit.Parent = peopleText
local namesText = write(panel, UDim2.fromOffset(196, 92), UDim2.fromOffset(244, 28), 17, MEDIUM, CREAM)
namesText.TextTruncate = Enum.TextTruncate.AtEnd
local mainButton = button(panel, UDim2.new(1, -192, 0, 14), UDim2.fromOffset(176, 60), GREEN, "START", 28)
local sideButton = button(panel, UDim2.new(1, -192, 0, 84), UDim2.fromOffset(176, 38), TEAL, "CHANGE", 19)

shadow(titleText, 2)
shadow(peopleText, 1.5)
shadow(namesText, 1.5)

-- Na telefonu dáme akce pod název a nad páčku a skok.
local narrow = false
local function layoutPanel()
	local size = gui.AbsoluteSize
	narrow = size.X < 640 and size.Y > size.X
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local bottom = 24
	if touch then
		local controls = if math.min(size.X, size.Y) > 500 then 225 else 134
		if size.X < 640 * 1.2 + controls * 2 then
			bottom = math.min(controls, math.max(24, size.Y - 148 - 136 * math.min(1.2, size.Y / 480)))
		end
	end
	panel.Position = UDim2.new(0.5, 0, 1, -bottom)
	panel.Size = if narrow then UDim2.fromOffset(400, 208) else UDim2.fromOffset(640, 136)
	panelScale.Scale = math.max(0.01, math.min(1.2, (size.X - 32) / panel.Size.X.Offset, size.Y / 480))
	photoFrame.Position = UDim2.fromOffset(18, 12)
	photoFrame.Size = UDim2.fromOffset(if narrow then 106 else 168, 112)
	local x = if narrow then 136 else 196
	titleText.Position = UDim2.fromOffset(x, 14)
	peopleText.Position = UDim2.fromOffset(x, 47)
	namesText.Position = UDim2.fromOffset(x, 92)
	mainButton.Position = UDim2.new(1, -194, 0, if narrow then 134 else 14)
	mainButton.Size = UDim2.fromOffset(176, 60)
	sideButton.Position = if narrow then UDim2.fromOffset(18, 134) else UDim2.new(1, -194, 0, 84)
	sideButton.Size = UDim2.fromOffset(176, if narrow then 60 else 38)
	sideButton.TextSize = if narrow then 24 else 19
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPanel)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layoutPanel)
layoutPanel()

local shownPhoto: string? = nil
local function setPhoto(id: string?)
	if id == shownPhoto then
		return
	end
	shownPhoto = id
	local old = photoFrame:FindFirstChild("Fotka")
	if old then
		old:Destroy()
	end
	noPhoto.Visible = id == nil
	if id then
		local photo = Instance.new("ImageLabel")
		photo.Name = "Fotka"
		photo.Size = UDim2.fromScale(1, 1)
		photo.BackgroundTransparency = 1
		photo.ScaleType = Enum.ScaleType.Crop
		photo.Parent = photoFrame
		showPhoto(photo, id)
	end
end

-- Otevírání -----------------------------------------------------------------------------------------
local isOpen = false
local slide: Tween? = nil
local PLACE = UDim2.fromScale(0.5, 0.5)
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	player:SetAttribute("VyberOtevren", if open then true else nil) -- MenuClient zatím schová ikonky a peníze
	if slide then
		slide:Cancel()
	end
	local below = UDim2.new(0.5, 0, 1.6, 0)
	if open then
		local focus = cards[picked or Stavby.ORDER[1]].button
		list.CanvasPosition = Vector2.new((focus.LayoutOrder - 1) * (CARD_WIDTH + CARD_GAP) * scale.Scale, 0)
		window.Position = below
		window.Visible = true
	end
	local info = if open then TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out) else TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tween = TweenService:Create(window, info, { Position = if open then PLACE else below })
	slide = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and not isOpen then
			window.Visible = false
		end
	end)
	tween:Play()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if open then cards[picked or Stavby.ORDER[1]].button else nil
	end
end

type State = { room: Instance?, state: string, host: boolean, member: boolean, count: number }
local function read(): State
	local index = player:GetAttribute("Pole")
	local room = if index then rooms:FindFirstChild("Pole" .. index) else nil
	-- TutorialStart = políčko právě obsluhuje TutorialClient, okno ani panel se neukážou
	if not room or player:GetAttribute("NaZakladne") or not player:GetAttribute("VLobby") or player:GetAttribute("TutorialStart") then
		return { state = "", host = false, member = false, count = 0 }
	end
	local member = player:GetAttribute("VPoli") == true
	return {
		room = room,
		state = room:GetAttribute("Stav") or "",
		host = member and room:GetAttribute("Host") == player.UserId,
		member = member,
		count = room:GetAttribute("Count") or 0,
	}
end

-- One complete build on portrait screens, two in landscape.
local function layoutPicker()
	local size = gui.AbsoluteSize
	compact = size.X < size.Y * 1.08
	local first = firstVisible()
	local w, h = if compact then 476 else WIDTH, if compact then 714 else HEIGHT
	scale.Scale = math.max(0.01, math.min(1.25, size.X / (w + 64), (size.Y - 24) / h))
	window.Size = UDim2.fromOffset(w, h)
	statusText.Size = UDim2.fromOffset(if compact then 372 else 490, 24)
	for i, jump in jumps do
		jump.Position = if compact then UDim2.fromOffset(28 + (i - 1) * 86, 88)
			else UDim2.new(1, -388 + (i - 1) * 62, 0, 20)
		jump.Size = UDim2.fromOffset(if compact then 76 else 56, 42)
	end
	list.Position = UDim2.fromOffset(16, if compact then 136 else 88)
	for _, arrow in arrows do
		arrow.Position = UDim2.new(arrow.Position.X.Scale, 0, 0, if compact then 318 else 270)
	end
	local y = if compact then 538 else 496
	local x = if compact then 92 else 28
	playerLabel.Position = UDim2.fromOffset(x, y)
	minus.Position = UDim2.fromOffset(x + 112, y)
	amountText.Position = UDim2.fromOffset(x + 172, y)
	plus.Position = UDim2.fromOffset(x + 236, y)
	amountInfo.Position = if compact then UDim2.fromOffset(20, 597) else UDim2.fromOffset(338, 496)
	amountInfo.Size = if compact then UDim2.fromOffset(436, 32) else UDim2.fromOffset(250, 58)
	amountInfo.TextXAlignment = if compact then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	createButton.Position = if compact then UDim2.fromOffset(28, 636) else UDim2.new(1, -308, 0, 495)
	createButton.Size = UDim2.fromOffset(if compact then 420 else 280, 60)
	task.defer(function()
		list.CanvasPosition = Vector2.new((first - 1) * (CARD_WIDTH + CARD_GAP) * scale.Scale, 0)
		updateGrids()
	end)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPicker)
layoutPicker()

local dismissed = false -- hostitel si okno zavřel křížkem
closeButton.Activated:Connect(function()
	dismissed = true
end)
minus.Activated:Connect(function()
	amount = math.max(1, read().count, amount - 1)
end)
plus.Activated:Connect(function()
	amount = math.min(MAX_PLAYERS, amount + 1)
end)
createButton.Activated:Connect(function()
	if picked and not Stavby.isUnlocked(player, picked) then
		if money() >= Stavby.LIST[picked].price and (player:GetAttribute("Uroven") or 1) >= Stavby.LIST[picked].level then
			roomEvent:FireServer("buy", picked)
		end
	elseif picked then
		roomEvent:FireServer("create", picked, math.max(amount, read().count))
	end
end)
mainButton.Activated:Connect(function()
	local now = read()
	if now.state == "Setup" then
		dismissed = false
	elseif now.state == "Open" then
		roomEvent:FireServer("start")
	elseif now.state == "Playing" then
		roomEvent:FireServer("join")
	end
end)
sideButton.Activated:Connect(function()
	roomEvent:FireServer("edit")
end)

-- Panel podle stavu políčka. Tlačítka vidí jen ten, kdo je smí použít.
local function refreshPanel(now: State)
	local room = now.room :: Instance
	local id = room:GetAttribute("Build")
	local host = room:GetAttribute("HostName") or "Host"
	local max = room:GetAttribute("Max") or 1
	local players = `Players {now.count}/{max}`
	setPhoto(if now.state == "Setup" then nil else id)
	titleText.Text = if id and now.state ~= "Setup" then Stavby.LIST[id].name elseif now.host then "Your room" else `{host}'s room`
	namesText.Text = room:GetAttribute("Names") or ""
	local main: string?, side = nil, false
	if now.state == "Playing" then
		local open = player:GetAttribute("Parta") or now.count < max
		peopleText.Text = if open then `Building now\n{players}` else `Building now\nThis crew is full`
		main = if open then "JOIN" else nil
	elseif not now.member then
		peopleText.Text = if now.state == "Setup" or now.state == "Empty" then "" else "This room is full.\nTry another circle"
	elseif now.state == "Setup" then
		peopleText.Text = if now.host then "Pick a build to open it" else "Picking a build..."
		main = if now.host then "PICK A BUILD" else nil
	elseif now.state == "Open" then
		peopleText.Text = if now.host then `{players}\nStart now or wait for friends` else `{players}\nWaiting for {host}`
		main, side = if now.host then "START" else nil, now.host
	elseif now.state == "Queued" then
		peopleText.Text = "Another crew is building.\nYou start next"
		side = now.host
	else
		local startAt = player:GetAttribute("StartAt")
		local left = if startAt then math.max(0, math.ceil(startAt - workspace:GetServerTimeNow())) else 0
		peopleText.Text = if left > 0 then `{players}\nStarting in {left}` else `{players}\nLet's go!`
	end
	if main and not mainButton.Visible and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = mainButton
	end
	if narrow then
		-- Bez druhé akce může jedno tlačítko využít celou šířku.
		local both = main ~= nil and side
		mainButton.Position = UDim2.fromOffset(if both then 206 else 18, 134)
		mainButton.Size = UDim2.fromOffset(if both then 176 else 364, 60)
		sideButton.Size = mainButton.Size
	end
	mainButton.Visible = main ~= nil
	mainButton.Text = main or ""
	mainButton.TextSize = if main == "PICK A BUILD" then 21 else 28
	sideButton.Visible = side
end

-- Kolikrát hráč stavbu dokončil (atribut Hotovo, počítá a ukládá StromServer).
local function timesBuilt(id: string): number
	for _, entry in string.split(player:GetAttribute("Hotovo") or "", ",") do
		local name, count = entry:match("^(.+):(%d+)$")
		if name == id then
			return tonumber(count) or 0
		end
	end
	return 0
end

local lastStars: number? = nil
local lastCards = "" -- podle čeho se karty naposledy vybarvily
local lastRoom: Instance?, lastState = nil, ""
while true do
	local now = read()
	if now.room ~= lastRoom or now.state ~= lastState then
		if now.room ~= lastRoom then
			-- Rovnou je vybraná poslední koupená stavba a sólo hra, když tu nikdo jiný není. Pak stačí jeden klik.
			local bought = string.split(player:GetAttribute("Stavby") or "", ",")
			local last = bought[#bought]
			picked = if Stavby.LIST[last] and not Stavby.LIST[last].tutorial then last else Stavby.ORDER[1]
			amount = if #Players:GetPlayers() == 1 then 1 else 4
		end
		lastRoom, lastState, dismissed = now.room, now.state, false
	end
	local menu = playerGui:FindFirstChild("MenuHud")
	local menuWindow = menu and menu:FindFirstChild("Okno")
	local covered = menuWindow ~= nil and (menuWindow :: GuiObject).Visible
	gui.Enabled = not covered
	setOpen(now.host and now.state == "Setup" and not dismissed)
	panel.Visible = now.room ~= nil and now.state ~= "Empty" and not isOpen
	if panel.Visible then
		refreshPanel(now)
	end
	if isOpen then
		amount = math.max(amount, now.count)
		local crew = if now.count > 1 then `In your room: {(now.room :: Instance):GetAttribute("Names") or ""}` else ""
		local coins = money()
		local locked = picked ~= nil and not Stavby.isUnlocked(player, picked)
		local missing = if locked then Stavby.LIST[picked :: string].price - coins else 0
		local level = player:GetAttribute("Uroven") or 1
		local low = locked and level < Stavby.LIST[picked :: string].level -- na tuhle stavbu ještě nemá level
		statusText.Text = `Level {level}   •   Your money: ` .. dollars(coins) .. (if crew ~= "" then "   •   " .. crew else "")
		amountText.Text = tostring(amount)
		minus.BackgroundColor3 = if amount > math.max(1, now.count) then GOLD else CARD
		plus.BackgroundColor3 = if amount < MAX_PLAYERS then GOLD else CARD
		amountInfo.Text = if amount == 1 then "Solo game" else "Friends can join your circle."
		createButton.Text = if not picked then "PICK A BUILD"
			elseif low then `REACH LEVEL {Stavby.LIST[picked :: string].level}`
			elseif missing > 0 then `NEED {dollars(missing)} MORE`
			elseif locked then `BUY FOR {dollars(Stavby.LIST[picked :: string].price)}`
			elseif amount == 1 then "START" else "CREATE ROOM"
		createButton.TextSize = if low or missing > 0 then 22 else 26
		createButton.BackgroundColor3 = if picked and missing <= 0 and not low then GREEN else GREY
		local stars = Stavby.LIST[Stavby.ORDER[firstVisible()]].stars
		if stars ~= lastStars then
			for i, jump in jumps do
				jump.BackgroundColor3 = if i == stars then GOLD else PLATE
				jump.TextColor3 = if i == stars then OUTLINE else GOLD
			end
			lastStars = stars
		end
		local look = `{picked}|{coins}|{level}|{player:GetAttribute("Stavby")}|{player:GetAttribute("Hotovo")}`
		if lastCards ~= look then
			for id, card in cards do
				local mine, open, price = picked == id, Stavby.isUnlocked(player, id), Stavby.LIST[id].price
				local enough = level >= Stavby.LIST[id].level
				card.lock.Visible = not open
				local built = timesBuilt(id)
				card.stamp.Visible = built > 0
				card.stamp.Text = if built > 1 then `BUILT x{built}` else "BUILT"
				card.photo.ImageColor3 = if open then WHITE else Color3.fromRGB(110, 104, 98)
				card.choose.Text = if not open then (if enough then dollars(price) else `LEVEL {Stavby.LIST[id].level}   •   {dollars(price)}`) elseif mine then "SELECTED" else "SELECT"
				card.choose.BackgroundColor3 = if mine then GOLD elseif open then TEAL elseif enough and coins >= price then GREEN else GREY
				card.choose.TextColor3 = if mine then OUTLINE else WHITE
				card.stroke.Color = if mine then GOLD else OUTLINE
				card.stroke.Thickness = if mine then 5 else 2
			end
			lastCards = look
		end
		local limit = list.AbsoluteCanvasSize.X - list.AbsoluteWindowSize.X
		arrows[1].Visible = list.CanvasPosition.X > 4
		arrows[2].Visible = list.CanvasPosition.X < limit - 4
	end
	task.wait(0.1)
end
