-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Menu v lobby: ikonky po stranách, peníze dole a okno se spinem, vybavením, odměnami, obchodem a nastavením.
-- Nákup vylepšení jde přes BuyEvent do KopaniServer, zbytek přes Menu.MenuAkce do MenuServer.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local icons = ReplicatedStorage:WaitForChild("Ikonky")
local SoundService = game:GetService("SoundService")
local menu = ReplicatedStorage:WaitForChild("Menu")
local MenuData = require(menu:WaitForChild("MenuData"))
local Obrazky = require(menu:WaitForChild("Obrazky")) -- 3D ikonky z Blenderu
local request = menu:WaitForChild("MenuAkce")
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Ikony = require(ReplicatedStorage:WaitForChild("Ikony"))
local StromData = require(ReplicatedStorage:WaitForChild("StromData"))
local buyEvent = ReplicatedStorage:WaitForChild("BuyEvent")
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local menuContext = inputs:WaitForChild("MenuContext")
local shopAction = inputs:WaitForChild("PlayContext"):WaitForChild("Obchod")
local site = workspace:WaitForChild("Site")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220)
local SAND, WHITE = Color3.fromRGB(232, 214, 178), Color3.new(1, 1, 1)
local BROWN, GREY = Color3.fromRGB(130, 88, 54), Color3.fromRGB(160, 148, 130)
local GREEN, ORANGE, RED = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 184, 64), Color3.fromRGB(214, 66, 58)
local MONEY_GREEN, GOLD = Color3.fromRGB(120, 230, 96), Color3.fromRGB(255, 214, 80)
local STEEL = Color3.fromRGB(176, 188, 198) -- barva lopaty v ikonce, přebarvuje se podle vybavení

local PAGES = {
	-- top a bottom = barvy dlaždice vpravo, tab = barva otevřené záložky v okně
	{ id = "Spin", title = "LUCKY SPIN", icon = "spin", key = "R", side = "right", top = Color3.fromRGB(255, 222, 92), bottom = Color3.fromRGB(255, 140, 30) },
	{ id = "Odmeny", title = "REWARDS", icon = "odmeny", key = "K", side = "right", top = Color3.fromRGB(255, 142, 158), bottom = Color3.fromRGB(222, 48, 78), tab = Color3.fromRGB(246, 98, 116) },
	{ id = "Skiny", title = "MY SKINS", icon = "lopata_diamantova", key = "J", side = "right", top = Color3.fromRGB(206, 160, 255), bottom = Color3.fromRGB(122, 66, 206), tab = Color3.fromRGB(172, 122, 240) },
	{ id = "Obchod", title = "UPGRADE TREE", icon = "obchod", key = "B", side = "right", top = Color3.fromRGB(164, 236, 104), bottom = Color3.fromRGB(56, 162, 62), tab = Color3.fromRGB(104, 196, 84) },
	{ id = "Nastaveni", title = "SETTINGS", icon = "nastaveni", key = "P", side = "right", top = Color3.fromRGB(176, 200, 226), bottom = Color3.fromRGB(84, 108, 146), tab = Color3.fromRGB(132, 160, 196) },
	{ id = "Urovne", title = "LEVELS", key = "L" }, -- bez ikonky po straně, otevírá se ukazatelem XP
	{ id = "SkinShop", title = "SKIN SHOP" }, -- bez ikonky i záložky, otevírá se jen u stánku SHOP v lobby
}

local gui = Instance.new("ScreenGui")
gui.Name = "MenuHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Zvuky ------------------------------------------------------------------------------
local dragged: { [string]: number } = {} -- posuvník, který server ještě nepotvrdil
local function setting(id: string): any
	local def = MenuData.SETTINGS[id]
	if def.min then
		return dragged[id] or player:GetAttribute("Nast_" .. id) or def.default
	end
	return def.values[player:GetAttribute("Nast_" .. id) or def.default]
end

local audioOutput = Instance.new("AudioDeviceOutput")
audioOutput.Name = "MenuZvuky"
audioOutput.Parent = SoundService
local function newSound(id: string, volume: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = "rbxassetid://" .. id
	audio.Volume = volume
	audio.Parent = audioOutput
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = audioOutput
	wire.Parent = audio
	return audio
end
local SOUNDS = {
	hover = newSound("122966251252708", 0.35), -- lehké cvaknutí při najetí na ikonku
	tap = newSound("122966251252708", 0.3), -- najetí na tlačítko v okně
	click = newSound("111764646352235", 0.55), -- kliknutí a otevření okna
	tick = newSound("138365271911299", 0.6), -- cvaknutí spinu o políčko
	win = newSound("9113849583", 0.5), -- výhra ve spinu
	level = newSound("72113358333237", 0.5), -- nový level
}
local function playSound(name: string)
	if setting("zvuky") then
		SOUNDS[name].TimePosition = 0
		SOUNDS[name]:Play()
	end
end

-- Hudba: skladby z MenuData.MUSIC jedna za druhou
local tracks: { AudioPlayer } = {}
for index, id in MenuData.MUSIC do
	tracks[index] = newSound(id, 0)
	tracks[index].Name = "Hudba" .. index
	tracks[index].Ended:Connect(function()
		local following = tracks[index % #MenuData.MUSIC + 1]
		following.TimePosition = 0
		following:Play()
	end)
end
tracks[1]:Play()

-- Stavební kousky ------------------------------------------------------------------
local function tween(instance: Instance, time: number, style: Enum.EasingStyle, goal: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(time, style, Enum.EasingDirection.Out), goal):Play()
end

local function round(instance: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = instance
end

local function outline(instance: Instance, thickness: number, text: boolean?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = DARK
	stroke.ApplyStrokeMode = if text then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
end

local function box(parent: Instance, position: UDim2, size: UDim2, color: Color3, border: number, radius: number): Frame
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	round(frame, UDim.new(0, radius))
	if border > 0 then
		outline(frame, border)
	end
	frame.Parent = parent
	return frame
end

-- Plastický vzhled: nahoře světlejší, dole tmavší hrana. Jen násobí barvu, takže se barva dá dál měnit.
local function gloss(frame: GuiObject, edge: number)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	local lip = 1 - edge / frame.Size.Y.Offset
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(lip - 0.01, Color3.fromRGB(232, 226, 220)),
		ColorSequenceKeypoint.new(lip, Color3.fromRGB(176, 160, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 160, 150)),
	})
	shade.Parent = frame
end

-- Vrstva s oříznutými rohy, do které se kreslí textura.
local function canvas(parent: Instance, position: UDim2, size: UDim2, color: Color3, radius: number): CanvasGroup
	local layer = Instance.new("CanvasGroup")
	layer.Position, layer.Size = position, size
	layer.BackgroundColor3, layer.BorderSizePixel = color, 0
	layer.ZIndex = 0
	round(layer, UDim.new(0, radius))
	layer.Parent = parent
	return layer
end

-- Dřevo: prkna s léty a suky. Paper: krémový papír s vlákny. Obojí jen z rámečků, bez obrázků.
local function wood(parent: Instance, width: number, height: number, radius: number)
	local layer = canvas(parent, UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(150, 94, 52), radius)
	local random = Random.new(11)
	local count = math.round(height / 67)
	local plank = height / count
	for row = 0, count - 1 do
		local tone = random:NextNumber(0.88, 1.08)
		local board = box(layer, UDim2.fromOffset(0, row * plank), UDim2.fromOffset(width, plank), Color3.fromRGB(math.min(255, 164 * tone), 104 * tone, 58 * tone), 0, 0)
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.85, Color3.fromRGB(222, 212, 204)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 104, 96)),
		})
		shade.Parent = board
		box(board, UDim2.new(), UDim2.new(1, 0, 0, 2), Color3.fromRGB(226, 164, 104), 0, 0).BackgroundTransparency = 0.45
		for _ = 1, 9 do
			local grain = box(board, UDim2.fromOffset(random:NextInteger(-60, width - 60), random:NextInteger(7, plank - 8)), UDim2.fromOffset(random:NextInteger(70, 260), random:NextInteger(1, 3)), Color3.fromRGB(86, 48, 24), 0, 2)
			grain.BackgroundTransparency = random:NextNumber(0.62, 0.82)
		end
		local knot = box(board, UDim2.fromOffset(random:NextInteger(20, width - 60), random:NextInteger(14, plank - 30)), UDim2.fromOffset(26, 13), Color3.fromRGB(96, 54, 28), 0, 7)
		knot.BackgroundTransparency = 0.5
		box(knot, UDim2.fromOffset(6, 3), UDim2.fromOffset(14, 7), Color3.fromRGB(66, 36, 18), 0, 4).BackgroundTransparency = 0.35
		local seam = box(board, UDim2.fromOffset(random:NextInteger(120, width - 120), 0), UDim2.new(0, 2, 1, 0), Color3.fromRGB(70, 38, 20), 0, 0)
		seam.BackgroundTransparency = 0.3
	end
end
local function paper(parent: Instance, position: UDim2, size: UDim2)
	local back = box(parent, position, size, CREAM, 3, 14)
	back.ZIndex = 0
	local layer = canvas(back, UDim2.new(), UDim2.fromScale(1, 1), WHITE, 14)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 65
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 249, 232), Color3.fromRGB(240, 220, 180))
	shade.Parent = layer
	local random = Random.new(5)
	local width, height = size.X.Offset, size.Y.Offset
	for index = 1, 110 do
		local fiber = box(layer, UDim2.fromOffset(random:NextInteger(0, width), random:NextInteger(0, height)), if index % 3 == 0 then UDim2.fromOffset(3, 3) else UDim2.fromOffset(random:NextInteger(8, 26), 1), Color3.fromRGB(150, 104, 58), 0, 2)
		fiber.Rotation = random:NextInteger(-40, 40)
		fiber.BackgroundTransparency = random:NextNumber(0.72, 0.88)
	end
	-- ztmavené okraje
	for _, side in { { 0, 0, 0 }, { 180, 1, 0 }, { 90, 0, 0 }, { 270, 0, 1 } } do
		local flat = side[1] % 180 == 0
		local edge = box(layer, UDim2.fromScale(side[2], side[3]), if flat then UDim2.new(0, 26, 1, 0) else UDim2.new(1, 0, 0, 26), Color3.fromRGB(170, 116, 62), 0, 0)
		edge.AnchorPoint = Vector2.new(side[2], side[3])
		local fade = Instance.new("UIGradient")
		fade.Rotation = side[1]
		fade.Transparency = NumberSequence.new(0.6, 1)
		fade.Parent = edge
	end
end

local function label(parent: Instance, position: UDim2, size: UDim2, textSize: number, color: Color3, text: string, border: number?): TextLabel
	local result = Instance.new("TextLabel")
	result.Position = position
	result.Size = size
	result.BackgroundTransparency = 1
	result.FontFace = FONT
	result.TextSize = textSize
	result.TextColor3 = color
	result.Text = text
	if border then
		outline(result, border, true)
	end
	result.Parent = parent
	return result
end

local function left(text: TextLabel): TextLabel
	text.TextXAlignment = Enum.TextXAlignment.Left
	return text
end

local function button(parent: Instance, position: UDim2, size: UDim2, color: Color3, textSize: number, text: string): TextButton
	local result = Instance.new("TextButton")
	result.AnchorPoint = Vector2.new(0.5, 0.5) -- ať se zvětšuje od středu
	result.Position = position + UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2)
	result.Size = size
	result.BackgroundColor3 = color
	result.FontFace = FONT
	result.TextSize = textSize
	result.TextColor3 = WHITE
	result.Text = text
	round(result, UDim.new(0, 12))
	outline(result, 2)
	outline(result, 1.5, true)
	gloss(result, 3)
	local scale = Instance.new("UIScale")
	scale.Parent = result
	result.MouseEnter:Connect(function()
		playSound("tap")
		tween(scale, 0.18, Enum.EasingStyle.Back, { Scale = 1.05 })
	end)
	result.MouseLeave:Connect(function()
		tween(scale, 0.15, Enum.EasingStyle.Quad, { Scale = 1 })
	end)
	result.Activated:Connect(function()
		playSound("click")
	end)
	result.Parent = parent
	return result
end

-- image = jméno obrázku v Menu.Obrazky, když se liší od jména ikonky.
-- Když obrázek chybí, použije se plochá ikonka z ReplicatedStorage.Ikonky.
local function addIcon(parent: Instance, name: string, scale: number, tint: Color3?, image: string?): GuiObject?
	local id = Obrazky[image or name]
	if id and id ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.Name = "Obrazek"
		picture.BackgroundTransparency = 1
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromScale(scale * 1.08, scale * 1.08)
		picture.ScaleType = Enum.ScaleType.Fit
		picture.Image = id
		picture.Parent = parent
		return picture
	end
	local source = icons:FindFirstChild(name)
	if not source then
		return nil
	end
	local icon = source:Clone()
	icon.Name = "Obrazek"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(scale, scale)
	if tint then
		for _, shape in icon:GetDescendants() do
			if shape:IsA("Frame") and shape.BackgroundColor3 == STEEL then
				shape.BackgroundColor3 = tint
			end
		end
	end
	icon.Parent = parent
	return icon
end

-- Zlaté kolečko s levelem
local function xpBadge(parent: Instance, position: UDim2, size: number, textSize: number): TextLabel
	local circle = box(parent, position, UDim2.fromOffset(size, size), WHITE, 3, size / 2)
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.ZIndex = 3
	local shade = Instance.new("UIGradient")
	shade.Rotation = 60
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 226, 110), Color3.fromRGB(236, 148, 36))
	shade.Parent = circle
	return label(circle, UDim2.new(), UDim2.fromScale(1, 1), textSize, WHITE, "", 2.5)
end

local function money(): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Money")
	return if value then value.Value else 0
end

-- Okno ---------------------------------------------------------------------------------
local window = box(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(660, 470), CREAM, 4, 20)
window.Name = "Okno"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Visible = false
window.Active = true
window.ZIndex = 10
local windowScale = Instance.new("UIScale")
windowScale.Parent = window
wood(window, 660, 470, 20)
paper(window, UDim2.fromOffset(103, 64), UDim2.fromOffset(547, 396))
for _, at in { Vector2.new(9, 9), Vector2.new(651, 9), Vector2.new(9, 461), Vector2.new(651, 461) } do -- hřebíky v rozích
	local nail = box(window, UDim2.fromOffset(at.X - 5, at.Y - 5), UDim2.fromOffset(10, 10), Color3.fromRGB(255, 206, 96), 2, 5)
	gloss(nail, 4)
end
local titleText = left(label(window, UDim2.fromOffset(112, 10), UDim2.fromOffset(300, 46), 36, WHITE, "", 3))
local moneyPill = box(window, UDim2.fromOffset(424, 15), UDim2.fromOffset(160, 38), Color3.fromRGB(44, 28, 18), 3, 19)
moneyPill.BackgroundTransparency = 0.15
local windowMoney = label(moneyPill, UDim2.fromOffset(34, 0), UDim2.new(1, -46, 1, 0), 24, GOLD, "", 2)
do
	local holder = Instance.new("Frame")
	holder.Position, holder.Size = UDim2.fromOffset(-8, -6), UDim2.fromOffset(50, 50)
	holder.BackgroundTransparency = 1
	holder.Parent = moneyPill
	addIcon(holder, "penize", 1)
end
local closeButton = button(window, UDim2.fromOffset(600, 12), UDim2.fromOffset(46, 44), RED, 26, "X")
closeButton.Modal = true -- uvolní myš zamčenou pohledem z první osoby
local message = label(window, UDim2.fromOffset(110, 430), UDim2.fromOffset(536, 28), 21, BROWN, "")

local tabs = box(window, UDim2.fromOffset(12, 12), UDim2.fromOffset(84, 446), Color3.fromRGB(44, 26, 16), 0, 14)
tabs.BackgroundTransparency = 0.45
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local openPage: string? = nil

local messageId = 0
local function say(text: string, good: boolean)
	messageId += 1
	local id = messageId
	message.Text = text
	message.TextColor3 = if good then Color3.fromRGB(52, 140, 44) else RED
	task.delay(3, function()
		if id == messageId then
			message.Text = ""
		end
	end)
end

local waiting = false
local function ask(name: string, value: any): any
	if waiting then
		return nil
	end
	waiting = true
	local ok, result = pcall(request.InvokeServer, request, name, value)
	waiting = false
	if not ok or typeof(result) ~= "table" then
		say("Something went wrong, try again", false)
		return nil
	end
	return result
end

local function askAndSay(name: string, value: any)
	local result = ask(name, value)
	if result and result.text ~= "" then
		say(result.text, result.ok)
	end
end

local cursorFree = false -- myš uvolněná, dokud se drží Ctrl, aby šlo na ikonky najet a kliknout
local function openMenu(id: string?)
	local wasOpen = window.Visible
	openPage = if openPage == id then nil else id
	window.Visible = openPage ~= nil
	cursorFree = false
	playSound("click")
	if window.Visible and not wasOpen then
		window.Position = UDim2.fromScale(0.5, 0.56)
		tween(window, 0.3, Enum.EasingStyle.Back, { Position = UDim2.fromScale(0.5, 0.5) })
	end
	message.Text = ""
	for _, page in PAGES do
		pages[page.id].Visible = page.id == openPage
		tabButtons[page.id].BackgroundColor3 = if page.id == openPage then page.tab or ORANGE else CREAM
		if page.id == openPage then
			titleText.Text = page.title
		end
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		-- Až po KopaniClient, který na stejné tlačítko nastavuje svůj výběr.
		task.defer(function()
			GuiService.SelectedObject = if openPage == "SkinShop" then closeButton elseif openPage then tabButtons[openPage] else nil
		end)
	end
end
closeButton.Activated:Connect(function()
	openMenu(nil)
end)

for index, page in PAGES do
	local content = Instance.new("Frame")
	content.Name = page.id
	content.Position = UDim2.fromOffset(110, 68)
	content.Size = UDim2.fromOffset(536, 360)
	content.BackgroundTransparency = 1
	content.Visible = false
	content.Parent = window
	pages[page.id] = content
	local tab = button(tabs, UDim2.fromOffset(8, 8 + (index - (if MenuData.SPIN_ON then 1 else 2)) * 87), UDim2.fromOffset(68, 78), CREAM, 1, "")
	tab.Visible = page.id ~= "SkinShop" and (page.id ~= "Spin" or MenuData.SPIN_ON)
	if page.icon then
		addIcon(tab, page.icon, 0.8)
	else
		xpBadge(tab, UDim2.fromScale(0.5, 0.5), 50, 22).Text = "XP"
	end
	tab.Activated:Connect(function()
		if openPage ~= page.id then
			openMenu(page.id)
		end
	end)
	tabButtons[page.id] = tab
end

-- Ikonky po stranách -----------------------------------------------------------------------
local sideScales: { UIScale } = {}
local sides = {}
for _, side in { "right" } do
	local column = Instance.new("Frame")
	column.Name = side
	column.AnchorPoint = Vector2.new(1, 0.5) -- místo a velikost dál řídí placeSides
	column.Size = UDim2.fromOffset(116, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	column.BackgroundTransparency = 1
	column.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = column
	local scale = Instance.new("UIScale")
	scale.Parent = column
	table.insert(sideScales, scale)
	sides[side] = column
end

local badges: { [string]: TextLabel } = {}
local keyChips: { TextLabel } = {}
for index, page in PAGES do
	if not page.side then
		continue
	end
	local item = Instance.new("TextButton")
	item.Name = page.id
	item.Text = ""
	item.BackgroundTransparency = 1
	item.Size = UDim2.fromOffset(116, 122)
	item.LayoutOrder = index
	item.Visible = page.id ~= "Spin" or MenuData.SPIN_ON
	item.Parent = sides[page.side]

	-- Všechno je ve vnitřním rámečku, aby se tlačítko zvětšovalo od středu a neposouvalo ostatní ve sloupci.
	local inner = Instance.new("Frame")
	inner.Name = "Obsah"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position, inner.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	inner.BackgroundTransparency = 1
	inner.Parent = item
	local press = Instance.new("UIScale")
	press.Parent = inner

	-- Dřevěný podklad jako u úkolu, původní barvy stránek při výběru.
	local back = box(inner, UDim2.fromOffset(13, 5), UDim2.fromOffset(90, 86), WHITE, 0, 19)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	local woodTone = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(155, 94, 51)),
		ColorSequenceKeypoint.new(0.9, Color3.fromRGB(91, 52, 31)),
		ColorSequenceKeypoint.new(0.91, DARK),
		ColorSequenceKeypoint.new(1, DARK),
	})
	local highlight = ColorSequence.new(page.top, page.bottom)
	shade.Color = woodTone
	shade.Parent = back
	local edge = Instance.new("UIStroke")
	edge.Thickness = 2
	edge.Color = DARK
	edge.Parent = back
	local shine = box(back, UDim2.fromOffset(7, 6), UDim2.new(1, -14, 0, 34), WHITE, 0, 17) -- lesk nahoře
	local shineFade = Instance.new("UIGradient")
	shineFade.Rotation = 90
	shineFade.Transparency = NumberSequence.new(0.76, 1)
	shineFade.Parent = shine

	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromOffset(58, 48)
	holder.Size = UDim2.fromOffset(78, 78)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 2
	holder.Parent = inner
	addIcon(holder, page.icon, 1)
	local title = label(inner, UDim2.fromOffset(-12, 92), UDim2.fromOffset(140, 26), 17, WHITE, page.title, 2)
	title.ZIndex = 3
	local chip = label(inner, UDim2.fromOffset(1, -3), UDim2.fromOffset(28, 28), 17, DARK, page.key)
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = CREAM
	chip.ZIndex = 20
	round(chip, UDim.new(0, 9))
	outline(chip, 1.5)
	table.insert(keyChips, chip)
	local badge = label(inner, UDim2.fromOffset(101, 9), UDim2.fromOffset(30, 30), 19, WHITE, "!")
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.AutomaticSize = Enum.AutomaticSize.X -- víc číslic odznak roztáhne
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = RED
	badge.Visible = false
	badge.ZIndex = 20
	round(badge, UDim.new(1, 0))
	outline(badge, 2)
	local badgeSpace = Instance.new("UIPadding")
	badgeSpace.PaddingLeft, badgeSpace.PaddingRight = UDim.new(0, 7), UDim.new(0, 7)
	badgeSpace.Parent = badge
	badges[page.id] = badge

	-- Vybrané tlačítko má světlý obrys, takže modrý rámeček Robloxu pro ovladač není potřeba.
	local noFrame = Instance.new("Frame")
	noFrame.BackgroundTransparency = 1
	item.SelectionImageObject = noFrame

	local over = false
	local function hover(on: boolean)
		over = on
		shade.Color = if on then highlight else woodTone
		if on then
			playSound("hover")
			tween(press, 0.25, Enum.EasingStyle.Back, { Scale = 1.07 })
			tween(holder, 0.32, Enum.EasingStyle.Back, { Size = UDim2.fromOffset(86, 86), Rotation = -6 })
			tween(edge, 0.15, Enum.EasingStyle.Quad, { Color = CREAM })
		else
			tween(press, 0.18, Enum.EasingStyle.Quad, { Scale = 1 })
			tween(holder, 0.2, Enum.EasingStyle.Quad, { Size = UDim2.fromOffset(78, 78), Rotation = 0 })
			tween(edge, 0.2, Enum.EasingStyle.Quad, { Color = DARK })
		end
	end
	item.MouseButton1Down:Connect(function()
		tween(press, 0.08, Enum.EasingStyle.Quad, { Scale = 0.92 })
	end)
	item.MouseButton1Up:Connect(function()
		tween(press, 0.25, Enum.EasingStyle.Back, { Scale = if over then 1.07 else 1 })
	end)
	item.MouseEnter:Connect(function()
		hover(true)
	end)
	item.MouseLeave:Connect(function()
		hover(false)
	end)
	item.SelectionGained:Connect(function()
		hover(true)
	end)
	item.SelectionLost:Connect(function()
		hover(false)
	end)
	item.Activated:Connect(function()
		hover(false)
		openMenu(page.id)
	end)
end

-- Uvolnění myši. Pohled je z první osoby, takže myš je jinak zamčená uprostřed.
local cursorButton = Instance.new("TextButton")
cursorButton.Name = "UvolnitMys"
cursorButton.Text = ""
cursorButton.BackgroundTransparency = 1
cursorButton.Size = UDim2.fromOffset(1, 1)
cursorButton.Modal = true
cursorButton.Visible = false
cursorButton.Parent = gui
local cursorHint = Instance.new("Frame")
cursorHint.Name = "NapovedaMys"
cursorHint.BackgroundTransparency = 1
cursorHint.Size = UDim2.fromOffset(116, 28)
cursorHint.LayoutOrder = 100
cursorHint.Parent = sides.right
do
	local chip = label(cursorHint, UDim2.fromOffset(8, 1), UDim2.fromOffset(25, 25), 16, DARK, "C")
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = CREAM
	round(chip, UDim.new(0, 7))
	outline(chip, 2)
	left(label(cursorHint, UDim2.fromOffset(42, 0), UDim2.fromOffset(80, 27), 17, WHITE, "CURSOR", 2.5))
end

-- Peníze --------------------------------------------------------------------------------------
local moneyButton = Instance.new("TextButton")
moneyButton.Name = "Penize"
moneyButton.Text = ""
moneyButton.BackgroundTransparency = 1
moneyButton.Size = UDim2.fromOffset(240, 70)
moneyButton.Parent = gui
local moneyScale = Instance.new("UIScale")
moneyScale.Parent = moneyButton
local moneyBack = box(moneyButton, UDim2.fromOffset(20, 9), UDim2.fromOffset(200, 52), WHITE, 0, 26)
moneyBack.BackgroundTransparency = 0.1
outline(moneyBack, 2)
do
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(146, 83, 41), Color3.fromRGB(65, 38, 24))
	shade.Parent = moneyBack
end
local moneyIcon = Instance.new("Frame")
moneyIcon.ZIndex = 2
moneyIcon.Size = UDim2.fromOffset(70, 70)
moneyIcon.BackgroundTransparency = 1
moneyIcon.Parent = moneyButton
addIcon(moneyIcon, "penize", 1)
local moneyText = left(label(moneyButton, UDim2.fromOffset(74, 14), UDim2.fromOffset(132, 42), 30, GOLD, "0", 2))
local function fitNumber(text: TextLabel)
	text.TextScaled = true
	text.TextWrapped = false
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = text.TextSize
	cap.Parent = text
end
fitNumber(moneyText)
fitNumber(windowMoney)
moneyText.ZIndex = 2
moneyButton.Activated:Connect(function()
	openMenu("Obchod")
end)

-- XP ---------------------------------------------------------------------------------------------
local BLUE = Color3.fromRGB(86, 178, 255)
local xpButton = Instance.new("TextButton")
xpButton.Name = "Zkusenosti"
xpButton.Text = ""
xpButton.BackgroundTransparency = 1
xpButton.Size = UDim2.fromOffset(240, 50)
xpButton.Parent = gui
local xpScale = Instance.new("UIScale")
xpScale.Parent = xpButton
local xpTrack = box(xpButton, UDim2.fromOffset(30, 11), UDim2.fromOffset(190, 28), Color3.fromRGB(52, 31, 21), 2, 14)
xpTrack.BackgroundTransparency = 0.15
local xpFill = box(xpTrack, UDim2.new(), UDim2.fromScale(0, 1), WHITE, 0, 14)
do
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(75, 182, 183), Color3.fromRGB(29, 122, 134))
	shade.Parent = xpFill
end
local xpText = label(xpTrack, UDim2.fromOffset(24, 0), UDim2.new(1, -40, 1, 0), 17, WHITE, "", 2)
fitNumber(xpText)
xpText.ZIndex = 2
local xpLevel = xpBadge(xpButton, UDim2.fromOffset(34, 25), 46, 24)
do
	local chip = label(xpButton, UDim2.fromOffset(208, 13), UDim2.fromOffset(25, 25), 16, DARK, "L")
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = CREAM
	chip.ZIndex = 4
	round(chip, UDim.new(0, 7))
	outline(chip, 2)
	table.insert(keyChips, chip)
end
local xpGain = left(label(xpButton, UDim2.fromOffset(240, 8), UDim2.fromOffset(140, 34), 24, BLUE:Lerp(WHITE, 0.35), "", 3))
fitNumber(xpGain)
xpButton.Activated:Connect(function()
	openMenu("Urovne")
end)

-- Stránka: levely
local levelBox = box(pages.Urovne, UDim2.fromOffset(2, 0), UDim2.fromOffset(532, 74), SAND, 2, 12)
gloss(levelBox, 4)
local levelBig = xpBadge(levelBox, UDim2.fromOffset(40, 37), 56, 28)
local levelTrack = box(levelBox, UDim2.fromOffset(80, 10), UDim2.fromOffset(438, 28), DARK, 0, 14)
local levelFill = box(levelTrack, UDim2.new(), UDim2.fromScale(0, 1), BLUE, 0, 14)
local levelText = label(levelTrack, UDim2.new(), UDim2.fromScale(1, 1), 18, WHITE, "", 2)
levelText.ZIndex = 2
label(levelBox, UDim2.fromOffset(80, 44), UDim2.fromOffset(438, 22), 16, BROWN, `Dig +{MenuData.XP.dig} XP   ·   Place {Vylepseni.PIECE_PARTS} parts +{MenuData.XP.piece} XP   ·   Finish a build +{MenuData.XP.finish[1]} to {MenuData.XP.finish[5]} XP`)
local levelList = Instance.new("ScrollingFrame")
levelList.Position = UDim2.fromOffset(0, 82)
levelList.Size = UDim2.fromOffset(536, 278)
levelList.CanvasSize = UDim2.fromOffset(0, (MenuData.LEVELS_SHOWN - 1) * 62)
levelList.ScrollBarThickness = 8
levelList.ScrollBarImageColor3 = BROWN
levelList.BackgroundTransparency = 1
levelList.BorderSizePixel = 0
levelList.Parent = pages.Urovne

local function rewardText(reward): string
	return `+${reward.money}  ·  +{StromData.POINTS_PER_LEVEL} skill point` .. (if reward.spins > 0 then `  ·  +{reward.spins} spin` else "")
end
-- Co se na levelu odemkne: lopata a nová řada ve stromu vylepšení.
local function unlockText(level: number, reward): string?
	local gear = if reward.gear then MenuData.GEAR[reward.gear].name else nil
	if StromData.unlocksAt(level) then
		return if gear then gear .. " + new upgrades" else "New upgrades"
	end
	return gear
end
local levelRows: { Frame } = {}
for level = 2, MenuData.LEVELS_SHOWN do
	local reward = MenuData.levelReward(level)
	local row = box(levelList, UDim2.fromOffset(2, (level - 2) * 62), UDim2.fromOffset(518, 56), SAND, 0, 12)
	left(label(row, UDim2.fromOffset(16, 0), UDim2.fromOffset(110, 56), 21, DARK, `LEVEL {level}`))
	local holder = box(row, UDim2.fromOffset(126, 5), UDim2.fromOffset(46, 46), CREAM, 0, 10)
	local unlocked = unlockText(level, reward)
	if unlocked then
		if reward.gear then
			addIcon(holder, "kopat", 0.9, MenuData.GEAR[reward.gear].color, "lopata_" .. reward.gear)
		else
			addIcon(holder, "obchod", 0.9)
		end
		left(label(row, UDim2.fromOffset(186, 6), UDim2.fromOffset(270, 24), 20, DARK, unlocked))
		left(label(row, UDim2.fromOffset(186, 29), UDim2.fromOffset(270, 20), 16, BROWN, rewardText(reward)))
	else
		addIcon(holder, if reward.spins > 0 then "spin" else "penize", 0.9)
		left(label(row, UDim2.fromOffset(186, 0), UDim2.fromOffset(280, 56), 18, DARK, rewardText(reward)))
	end
	gloss(row, 4)
	local done = Instance.new("Frame")
	done.Name = "Hotovo"
	done.Position = UDim2.fromOffset(470, 11)
	done.Size = UDim2.fromOffset(34, 34)
	done.BackgroundTransparency = 1
	done.Parent = row
	addIcon(done, "vybrat", 1)
	levelRows[level] = row
end
pages.Urovne:GetPropertyChangedSignal("Visible"):Connect(function()
	levelList.CanvasPosition = Vector2.new(0, math.max(0, ((player:GetAttribute("Uroven") or 1) - 2) * 62))
end)

-- Oznámení nového levelu
local banner = box(gui, UDim2.fromScale(0.5, 0.3), UDim2.fromOffset(420, 124), CREAM, 4, 22)
banner.Name = "NovyLevel"
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Visible = false
banner.ZIndex = 30
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner
local bannerLevel = xpBadge(banner, UDim2.fromOffset(66, 62), 84, 42)
left(label(banner, UDim2.fromOffset(126, 12), UDim2.fromOffset(284, 42), 38, ORANGE, "LEVEL UP!", 3))
local bannerUnlock = left(label(banner, UDim2.fromOffset(126, 54), UDim2.fromOffset(284, 28), 21, DARK, ""))
local bannerReward = left(label(banner, UDim2.fromOffset(126, 82), UDim2.fromOffset(290, 24), 17, BROWN, ""))

local bannerQueue: { number } = {}
local function showBanners()
	if banner.Visible then
		return
	end
	banner.Visible = true
	while #bannerQueue > 0 do
		while playerGui:FindFirstChild("Oblet") do -- při závěrečném letu by ho nikdo neviděl
			bannerScale.Scale = 0.01
			task.wait(0.2)
		end
		local level = table.remove(bannerQueue, 1) :: number
		local reward = MenuData.levelReward(level)
		bannerLevel.Text = tostring(level)
		bannerUnlock.Text = unlockText(level, reward) or "Spend it in the UPGRADE TREE"
		bannerReward.Text = rewardText(reward)
		playSound("level")
		bannerScale.Scale = 0.4
		tween(bannerScale, 0.4, Enum.EasingStyle.Back, { Scale = xpScale.Scale })
		task.wait(2.8)
	end
	tween(bannerScale, 0.2, Enum.EasingStyle.Quad, { Scale = 0.01 })
	task.wait(0.2)
	banner.Visible = false
end

local knownTotal: number? = nil
local knownLevel = 1
local gained, gainId = 0, 0
local function refreshXp()
	local level, xp = player:GetAttribute("Uroven"), player:GetAttribute("XP")
	if not level or not xp then
		return
	end
	local needed = MenuData.xpNeeded(level)
	local part = math.clamp(xp / needed, 0, 1)
	for _, fill in { xpFill, levelFill } do
		fill.Size = UDim2.fromScale(part, 1)
		fill.Visible = part > 0.04
	end
	xpLevel.Text, levelBig.Text = tostring(level), tostring(level)
	xpText.Text = `{xp} / {needed} XP`
	levelText.Text = `{xp} / {needed} XP to level {level + 1}`
	for index, row in levelRows do
		row.Hotovo.Visible = index <= level
		row.BackgroundColor3 = if index <= level then Color3.fromRGB(190, 226, 170) elseif index == level + 1 then ORANGE else SAND
	end

	local total = MenuData.xpTotal(level, xp)
	if knownTotal and total > knownTotal then
		-- Rychlé kopání se sečte do jednoho čísla.
		gained += total - knownTotal
		gainId += 1
		local mine = gainId
		xpGain.Text = `+{gained} XP`
		task.delay(1.2, function()
			if mine == gainId then
				gained = 0
				xpGain.Text = ""
			end
		end)
		for reached = knownLevel + 1, level do
			table.insert(bannerQueue, reached)
		end
		if #bannerQueue > 0 then
			task.spawn(showBanners)
		end
	end
	knownTotal, knownLevel = total, level
end

-- Stránka: spin -----------------------------------------------------------------------------------
local TILE = 104
-- červený rám se žárovkami jako na pouti
local marquee = box(pages.Spin, UDim2.fromOffset(-3, -3), UDim2.fromOffset(542, 142), Color3.fromRGB(196, 54, 46), 3, 18)
gloss(marquee, 5)
local BULB_ON, BULB_OFF = Color3.fromRGB(255, 240, 150), Color3.fromRGB(150, 74, 40)
local bulbs: { Frame } = {}
for _, y in { 2, 134 } do
	for index = 0, 21 do
		table.insert(bulbs, box(pages.Spin, UDim2.fromOffset(13 + index * 24, y - 2), UDim2.fromOffset(6, 6), BULB_ON, 0, 3))
	end
end
local reel = box(pages.Spin, UDim2.fromOffset(0, 6), UDim2.fromOffset(536, 124), DARK, 0, 14)
reel.ClipsDescendants = true
for _, side in { 0, 1 } do -- stín po stranách, pás vypadá zakulaceně
	local shadow = box(reel, UDim2.fromScale(side, 0), UDim2.new(0, 70, 1, 0), DARK, 0, 0)
	shadow.AnchorPoint = Vector2.new(side, 0)
	shadow.ZIndex = 4
	local fade = Instance.new("UIGradient")
	fade.Rotation = side * 180
	fade.Transparency = NumberSequence.new(0.1, 1)
	fade.Parent = shadow
end
local strip = Instance.new("Frame")
strip.BackgroundTransparency = 1
strip.Size = UDim2.fromScale(1, 1)
strip.Parent = reel
local pointer = box(pages.Spin, UDim2.fromOffset(257, -5), UDim2.fromOffset(22, 22), GOLD, 3, 4)
pointer.Rotation = 45
pointer.ZIndex = 5

local function prizeColor(prize): Color3
	return if prize.points then GOLD elseif prize.chance <= 8 then Color3.fromRGB(196, 160, 240) elseif prize.chance <= 20 then Color3.fromRGB(150, 205, 245) else Color3.fromRGB(250, 224, 170)
end
local function prizeIcon(holder: Frame, prize)
	if not Ikony.has(prize.icon) then
		addIcon(holder, prize.icon, 1)
		return
	end
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Parent = holder
	Ikony.apply(image, prize.icon)
end
-- Náhodné políčko se stejnou šancí jako výhra, ať kolo neukazuje vzácné věci častěji, než padají.
local function randomPrize(): number
	local roll = math.random() * 100
	for index, prize in MenuData.PRIZES do
		roll -= prize.chance
		if roll < 0 then
			return index
		end
	end
	return 1
end
local function fillReel(order: { number }): { Frame }
	local tiles = {}
	strip:ClearAllChildren()
	for index, prizeIndex in order do
		local prize = MenuData.PRIZES[prizeIndex]
		local tile = box(strip, UDim2.fromOffset((index - 1) * TILE + 4, 10), UDim2.fromOffset(TILE - 8, 104), prizeColor(prize), 0, 10)
		gloss(tile, 6)
		box(tile, UDim2.fromOffset(16, 5), UDim2.fromOffset(64, 64), WHITE, 0, 32).BackgroundTransparency = 0.55
		local holder = Instance.new("Frame")
		holder.Position = UDim2.fromOffset(18, 6)
		holder.Size = UDim2.fromOffset(60, 60)
		holder.BackgroundTransparency = 1
		holder.Parent = tile
		prizeIcon(holder, prize)
		label(tile, UDim2.fromOffset(2, 70), UDim2.new(1, -4, 0, 26), 15, WHITE, prize.name, 2).TextWrapped = true
		tiles[index] = tile
	end
	return tiles
end

-- Výhra: políčko lehce poskočí, rámeček zlatě blikne a vyletí pár konfet. U vzácné výhry jich je víc.
local reelGlow = Instance.new("UIStroke")
reelGlow.Color = GOLD
reelGlow.Thickness = 5
reelGlow.Transparency = 1
reelGlow.Parent = reel
local function showWin(tile: Frame, prize)
	if not (window.Visible and pages.Spin.Visible) then
		return
	end
	local rare = prize.chance <= 8
	playSound(if rare then "level" else "win")
	tile.AnchorPoint = Vector2.new(0.5, 0.5)
	tile.Position += UDim2.fromOffset(tile.Size.X.Offset / 2, tile.Size.Y.Offset / 2)
	tile.ZIndex = 3
	local scale = Instance.new("UIScale")
	scale.Scale = 0.9
	scale.Parent = tile
	tween(scale, 0.5, Enum.EasingStyle.Back, { Scale = 1.1 })
	reelGlow.Transparency = 0
	tween(reelGlow, 1.4, Enum.EasingStyle.Quad, { Transparency = 1 })
	local colors = { GOLD, GREEN, ORANGE, Color3.fromRGB(86, 178, 255) }
	for index = 1, if rare then 24 else 12 do
		local dot = box(pages.Spin, UDim2.fromOffset(268, 68), UDim2.fromOffset(math.random(7, 11), math.random(7, 11)), colors[index % #colors + 1], 0, if index % 2 == 0 then 6 else 2)
		dot.ZIndex = 6
		tween(dot, 0.8 + math.random() * 0.4, Enum.EasingStyle.Quad, {
			Position = UDim2.fromOffset(268 + math.random(-150, 150), 68 + math.random(-60, 110)),
			Rotation = math.random(-200, 200),
			BackgroundTransparency = 1,
		})
		task.delay(1.3, dot.Destroy, dot)
	end
end
fillReel({ 1, 5, 2, 6, 3, 4 })

label(pages.Spin, UDim2.fromOffset(0, 146), UDim2.fromOffset(536, 24), 18, BROWN, "WHAT YOU CAN WIN")
for index, prize in MenuData.PRIZES do
	local x, y = (index - 1) % 3, (index - 1) // 3
	local inRow = math.min(3, #MenuData.PRIZES - y * 3) -- neúplná řada je uprostřed
	local line = box(pages.Spin, UDim2.fromOffset(x * 181 + (3 - inRow) * 90, 174 + y * 52), UDim2.fromOffset(174, 46), prizeColor(prize), 2, 10)
	gloss(line, 4)
	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(6, 5)
	holder.Size = UDim2.fromOffset(36, 36)
	holder.BackgroundTransparency = 1
	holder.Parent = line
	prizeIcon(holder, prize)
	left(label(line, UDim2.fromOffset(45, 0), UDim2.fromOffset(76, 42), 15, DARK, prize.name))
	local chance = box(line, UDim2.fromOffset(122, 10), UDim2.fromOffset(47, 22), Color3.fromRGB(44, 28, 18), 0, 11)
	chance.BackgroundTransparency = 0.2
	label(chance, UDim2.new(), UDim2.fromScale(1, 1), 14, WHITE, prize.chance .. "%")
end
local spinButton = button(pages.Spin, UDim2.fromOffset(128, 290), UDim2.fromOffset(280, 62), GREEN, 28, "SPIN")
local spinning = false
task.spawn(function() -- žárovky blikají, při točení rychleji
	local step = 0
	while true do
		step += 1
		if window.Visible and pages.Spin.Visible then
			for index, bulb in bulbs do
				bulb.BackgroundColor3 = if (index + step) % 2 == 0 then BULB_ON else BULB_OFF
			end
		end
		task.wait(if spinning then 0.12 else 0.5)
	end
end)
spinButton.Activated:Connect(function()
	if spinning then
		return
	end
	spinning = true
	local result = ask("spin")
	if not result or not result.ok then
		spinning = false
		if result then
			say(result.text, false)
		end
		return
	end
	local order, stop = {}, 32
	for index = 1, stop + 4 do
		order[index] = randomPrize()
	end
	order[stop] = result.prize
	local tiles = fillReel(order)
	strip.Position = UDim2.new()
	local offset = 268 - (stop - 0.5) * TILE + math.random(-30, 30)
	local roll = TweenService:Create(strip, TweenInfo.new(MenuData.SPIN_TIME - 0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(offset, 0) })
	-- Cvakne pokaždé, když pod šipkou projede hrana políčka.
	local passed = 268 // TILE
	local ticking = strip:GetPropertyChangedSignal("Position"):Connect(function()
		local now = (268 - strip.Position.X.Offset) // TILE
		if now ~= passed then
			passed = now
			if window.Visible and pages.Spin.Visible then
				playSound("tick")
				pointer.Position = UDim2.fromOffset(257, -9)
				tween(pointer, 0.12, Enum.EasingStyle.Quad, { Position = UDim2.fromOffset(257, -5) })
			end
		end
	end)
	roll:Play()
	roll.Completed:Wait()
	ticking:Disconnect()
	showWin(tiles[stop], MenuData.PRIZES[result.prize])
	say(result.text, true)
	task.wait(0.4)
	spinning = false
end)

-- Stránka: denní odměny ------------------------------------------------------------------------------------
label(pages.Odmeny, UDim2.fromOffset(0, 0), UDim2.fromOffset(536, 26), 19, BROWN, "Come back every day. Miss one and you start over.")
local dayTiles: { Frame } = {}
for index, reward in MenuData.DAILY do
	local big = index == #MenuData.DAILY
	local x, y = (index - 1) % 4, (index - 1) // 4
	local tile = box(pages.Odmeny, UDim2.fromOffset(4 + x * 133, 34 + y * 126), UDim2.fromOffset(if big then 259 else 126, 118), SAND, 3, 12)
	gloss(tile, 5)
	local dayPill = box(tile, UDim2.new(0.5, 0, 0, 7), UDim2.fromOffset(66, 21), DARK, 0, 11)
	dayPill.Name = "Den"
	dayPill.AnchorPoint = Vector2.new(0.5, 0)
	label(dayPill, UDim2.new(), UDim2.fromScale(1, 1), 15, WHITE, `DAY {index}`)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 30)
	holder.Size = UDim2.fromOffset(if big then 66 else 58, 58)
	holder.BackgroundTransparency = 1
	holder.Parent = tile
	addIcon(holder, if reward.spins then "spin" else "penize", 1)
	label(tile, UDim2.fromOffset(0, 87), UDim2.new(1, 0, 0, 24), 22, WHITE, if reward.spins then `{reward.spins}× spin` else tostring(reward.money), 2.5)
	local done = Instance.new("Frame")
	done.Name = "Hotovo"
	done.AnchorPoint = Vector2.new(1, 0)
	done.Position = UDim2.new(1, -5, 0, 5)
	done.Size = UDim2.fromOffset(30, 30)
	done.BackgroundTransparency = 1
	done.ZIndex = 20
	done.Parent = tile
	addIcon(done, "vybrat", 1)
	dayTiles[index] = tile
end
local dailyButton = button(pages.Odmeny, UDim2.fromOffset(108, 294), UDim2.fromOffset(320, 58), GREEN, 25, "")
dailyButton.Activated:Connect(function()
	if player:GetAttribute("OdmenaReady") then
		askAndSay("daily")
	end
end)

-- Stránka: obchod ----------------------------------------------------------------------------------------------
local shopRows = {}
for index, id in Vylepseni.ORDER do
	local def = Vylepseni.LIST[id]
	local line = box(pages.Obchod, UDim2.fromOffset(2, 2 + (index - 1) * 88), UDim2.fromOffset(532, 80), SAND, 0, 12)
	local holder = box(line, UDim2.fromOffset(8, 8), UDim2.fromOffset(64, 64), CREAM, 0, 10)
	addIcon(holder, if id == "lopata" then "kopat" else id, 0.86, nil, if id == "lopata" then "lopata_obycejna" else nil)
	left(label(line, UDim2.fromOffset(84, 5), UDim2.fromOffset(280, 28), 24, DARK, def.name))
	left(label(line, UDim2.fromOffset(84, 32), UDim2.fromOffset(284, 20), 16, BROWN, def.info))
	local dots = {}
	for level = 1, #def.prices do
		dots[level] = box(line, UDim2.fromOffset(84 + (level - 1) * 42, 58), UDim2.fromOffset(36, 12), CREAM, 2, 6)
	end
	local buy = button(line, UDim2.fromOffset(378, 14), UDim2.fromOffset(144, 52), GREEN, 23, "")
	buy.Activated:Connect(function()
		local price = Vylepseni.nextPrice(player, id)
		if not price then
			return
		elseif (player:GetAttribute("Pointy") or 0) < price then
			say("Level up to get more points", false)
		else
			buyEvent:FireServer(id)
		end
	end)
	player:GetAttributeChangedSignal("Up_" .. id):Connect(function()
		if openPage == "Obchod" then
			say(def.name .. " upgraded!", true)
		end
	end)
	shopRows[id] = { buy = buy, dots = dots }
end

-- Stránka: nastavení ----------------------------------------------------------------------------------------------
local settingRows: { [string]: () -> () } = {} -- překreslí řádek
local function slider(line: Frame, id: string, def: any): () -> ()
	local track = Instance.new("TextButton")
	track.Name = "Posuvnik"
	track.Text = ""
	track.AutoButtonColor = false
	track.Selectable = false
	track.BackgroundTransparency = 1
	track.Position = UDim2.fromOffset(262, 3)
	track.Size = UDim2.fromOffset(140, 49)
	track.Parent = line
	local groove = box(track, UDim2.fromOffset(0, 17), UDim2.new(1, 0, 0, 15), CREAM, 2.5, 8)
	local fill = box(groove, UDim2.new(), UDim2.fromScale(0, 1), ORANGE, 0, 8)
	local knob = box(track, UDim2.fromScale(0, 0.5), UDim2.fromOffset(26, 26), WHITE, 3, 13)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	local text = label(line, UDim2.fromOffset(456, 0), UDim2.fromOffset(72, 54), 23, DARK, "")

	local function draw()
		local part = (setting(id) - def.min) / (def.max - def.min)
		fill.Size = UDim2.fromScale(part, 1)
		knob.Position = UDim2.fromScale(part, 0.5)
		text.Text = `{setting(id)}%`
	end
	-- Na server jde až hodnota, u které se hráč chvilku zastaví.
	local change = 0
	local function set(percent: number)
		percent = math.clamp(math.round(percent), def.min, def.max)
		if percent == setting(id) then
			return
		end
		dragged[id] = percent
		draw()
		change += 1
		local mine = change
		task.delay(0.3, function()
			for _ = 1, 5 do
				if mine ~= change then
					return
				end
				local ok, result = pcall(request.InvokeServer, request, "setting", { id, percent })
				if ok and result.ok then
					break
				end
				task.wait(0.3)
			end
			task.wait(0.2) -- než dorazí atribut
			if mine == change then
				dragged[id] = nil
			end
		end)
	end

	local holding: InputObject? = nil
	local function follow(input: InputObject)
		local part = (input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
		set(def.min + math.clamp(part, 0, 1) * (def.max - def.min))
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holding = input
			follow(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if holding and (input == holding or (holding.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			follow(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == holding then
			holding = nil
		end
	end)
	for _, side in { { x = 208, text = "-", step = -5 }, { x = 418, text = "+", step = 5 } } do
		button(line, UDim2.fromOffset(side.x, 9), UDim2.fromOffset(37, 37), ORANGE, 26, side.text).Activated:Connect(function()
			set(setting(id) + side.step)
		end)
	end
	return draw
end
for index, id in MenuData.SETTINGS_ORDER do
	local def = MenuData.SETTINGS[id]
	local line = box(pages.Nastaveni, UDim2.fromOffset(2, 2 + (index - 1) * 60), UDim2.fromOffset(532, 56), SAND, 2, 12)
	gloss(line, 4)
	line.Name = id
	local width = if def.min then 188 else 330
	left(label(line, UDim2.fromOffset(18, 4), UDim2.fromOffset(width, 26), 21, DARK, def.name))
	left(label(line, UDim2.fromOffset(18, 29), UDim2.fromOffset(width, 20), 15, BROWN, def.info))
	if def.min then
		settingRows[id] = slider(line, id, def)
	else
		local change = button(line, UDim2.fromOffset(366, 6), UDim2.fromOffset(156, 42), ORANGE, 22, "")
		change.Activated:Connect(function()
			askAndSay("setting", id)
		end)
		settingRows[id] = function()
			change.Text = def.labels[player:GetAttribute("Nast_" .. id) or def.default]
			if typeof(def.values[1]) == "boolean" then -- zapnuto zeleně, vypnuto šedě
				change.BackgroundColor3 = if setting(id) then GREEN else GREY
			end
		end
	end
end

-- Stránky: moje skiny a skin shop (celé jsou v Menu.SkinyStranka) -------------------------------------------------------------------
for id, shop in { Skiny = false, SkinShop = true } do
	require(menu:WaitForChild("SkinyStranka"))({
		shop = shop, page = pages[id], box = box, gloss = gloss, label = label, button = button, say = say,
		isOpen = function(): boolean
			return window.Visible
		end,
		open = function()
			openMenu(id)
		end,
	})
end

-- Starý obchod v KopaniClient -----------------------------------------------------------------------------------------
-- Schová se jeho tlačítko i okno. Když je okno „otevřené“, KopaniClient nekope a nehlasuje,
-- proto se mu tady nastavuje podle nového menu.
local oldShop: Frame? = nil
task.spawn(function()
	local old = playerGui:WaitForChild("KopaniHud")
	while not oldShop do
		for _, child in old:GetChildren() do
			if child:IsA("Frame") and child.Size == UDim2.fromOffset(560, 430) then
				oldShop = child
			end
		end
		task.wait()
	end
	for _, child in old:GetChildren() do
		if child == oldShop or (child:IsA("TextButton") and child.Size == UDim2.fromOffset(300, 44)) then
			child.Parent = nil
		end
	end
	local function sync()
		local busy = window.Visible or cursorFree or player:GetAttribute("Odchazi") == true
		if oldShop.Visible ~= busy then
			oldShop.Visible = busy
		end
	end
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		-- Chvilku počká, aby klik na křížek zároveň nekopnul.
		if window.Visible then
			sync()
		else
			task.delay(0.3, sync)
		end
	end)
	shopAction.Pressed:Connect(function()
		task.defer(sync)
	end)
	-- Myš je volná, jen dokud hráč drží Ctrl. V lobby je volná pořád (pohled zezadu).
	local function free(on: boolean)
		cursorFree = on
		cursorButton.Visible = on
		sync()
	end
	menuContext:WaitForChild("Kurzor").Pressed:Connect(function()
		if not player:GetAttribute("NaZakladne") and not window.Visible and player.CameraMode == Enum.CameraMode.LockFirstPerson then
			free(true)
		end
	end)
	menuContext.Kurzor.Released:Connect(function()
		if cursorFree then
			free(false)
		end
	end)
	cursorButton:GetPropertyChangedSignal("Visible"):Connect(sync)
	player:GetAttributeChangedSignal("Odchazi"):Connect(function() -- okno Leave z KonecClient
		task.delay(if player:GetAttribute("Odchazi") then 0 else 0.3, sync)
	end)
	sync()
end)

-- Klávesy ----------------------------------------------------------------------------------------------------------------
shopAction.Pressed:Connect(function()
	openMenu("Obchod")
end)
for _, page in PAGES do
	local action = menuContext:FindFirstChild(page.id)
	if action and (page.id ~= "Spin" or MenuData.SPIN_ON) then
		action.Pressed:Connect(function()
			openMenu(page.id)
		end)
	end
end
menuContext:WaitForChild("Zavrit").Pressed:Connect(function()
	if openPage then
		openMenu(nil)
	end
end)

-- Všechny ikonky jsou vpravo pod sebou, na mobilu v řadě nahoře (vpravo dole má tlačítka).
local function placeSides(touch: boolean, fit: number, wanted: number, size: Vector2, inLobby: boolean)
	local right = sides.right
	local taskScale = math.min(math.clamp(math.min(size.X / 1150, size.Y / 620), 0.6, 1.25) * wanted, math.max(0.01, (size.X - 32) / 610))
	local room = math.max(1, size.Y - 50 - 172 * fit * wanted) -- dole je batoh a nástroj v ruce
	right.UIListLayout.FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	right.AutomaticSize = if touch then Enum.AutomaticSize.XY else Enum.AutomaticSize.Y
	right.Size = UDim2.fromOffset(if touch then 0 else 116, 0)
	right.AnchorPoint = Vector2.new(1, if touch then 0 else 0.5)
	right.Position = if touch then UDim2.new(1, -8, 0, 6) else UDim2.new(1, -14, 0, 50 + room / 2)
	for _, scale in sideScales do
		scale.Scale = if touch then math.max(0.01, math.min(fit * wanted * 0.88, (size.X - 32 - (if inLobby then 0 else 284 * taskScale)) / 520))
			else math.min(fit * wanted * 0.92, room / 540) -- čtyři tlačítka po 122 a mezery mají 512 (se Spinem je jich pět: 642)
	end
end

-- Obnovování ----------------------------------------------------------------------------------------------------------------
local function clock(seconds: number): string
	return string.format("%d:%02d:%02d", seconds // 3600, seconds // 60 % 60, seconds % 60)
end

local lastPhase: string? = nil
local function refresh()
	local have = money()
	local phase = site:GetAttribute("Phase")
	local inLobby = phase == "Choose" or player:GetAttribute("VLobby") == true
	local input = UserInputService.PreferredInput
	local touch = input == Enum.PreferredInput.Touch
	local loaded = player:GetAttribute("MenuNacteno") == true

	local away = player:GetAttribute("NaZakladne") == true -- na základně sloupce odsouvá ZakladnaClient
	local picking = player:GetAttribute("VyberOtevren") == true -- okno s výběrem stavby (VyberClient)
	sides.right.Visible = not window.Visible and not picking
	if away or phase ~= lastPhase then
		cursorFree = false
	end
	lastPhase = phase
	cursorButton.Visible = cursorFree
	cursorHint.Visible = false -- majitel nápovědu ke kurzoru nechce vidět
	moneyButton.Visible = not window.Visible and not picking
	moneyText.Text = tostring(have)
	windowMoney.Text = tostring(have)
	for _, chip in keyChips do
		chip.Visible = input == Enum.PreferredInput.KeyboardAndMouse
	end

	-- Na mobilu je vlevo dole páčka na chození, peníze jdou nahoru doprostřed pravé strany.
	local size = gui.AbsoluteSize
	local wanted = setting("velikost")
	local fit = math.clamp(math.min(size.X / 1150, size.Y / 640), 0.55, 1.25)
	if not away then
		placeSides(touch, fit, wanted, size, inLobby)
	end
	moneyScale.Scale = if touch then math.max(0.01, math.min(fit * wanted, (size.X - 28) / 480)) else fit * wanted
	moneyButton.AnchorPoint = if touch then Vector2.new(0, 0) else Vector2.new(0, 1)
	moneyButton.Position = if touch then UDim2.new(0, 14, 0, if inLobby then (if size.X < 1020 * fit * wanted + 36 then 14 + 116 * fit * wanted else 4) else 18 + 86 * math.clamp(math.min(size.X / 1150, size.Y / 620), 0.6, 1.25) * wanted) else UDim2.new(0, 14, 1, -14)
	windowScale.Scale = math.min(1.6 * wanted, size.X / 690, size.Y / 500)
	-- XP je nad penězi, na mobilu vedle nich.
	local zoom = moneyScale.Scale
	xpButton.Visible = moneyButton.Visible and loaded
	gui:SetAttribute("PodPenezi", if touch then moneyButton.Position.Y.Offset + 70 * zoom else nil) -- čte KonecClient
	xpScale.Scale = zoom
	xpButton.AnchorPoint = moneyButton.AnchorPoint
	xpButton.Position = moneyButton.Position + (if touch then UDim2.fromOffset(232 * zoom, 10 * zoom) else UDim2.fromOffset(0, -66 * zoom))
	-- Přírůstek XP držíme v šířce ukazatele, mimo nápovědu a tlačítko Leave.
	xpGain.Position = UDim2.fromOffset(62, if touch then 48 else -32)
	refreshXp()

	-- spin
	local free, spins = player:GetAttribute("SpinZdarma"), player:GetAttribute("Spiny") or 0
	badges.Spin.Visible = free == true or spins > 0
	badges.Spin.Text = tostring((if free then 1 else 0) + spins)
	local canSpin = loaded and (free or spins > 0 or have >= MenuData.SPIN_PRICE)
	spinButton.BackgroundColor3 = if spinning or not canSpin then GREY else GREEN
	spinButton.Text = if spinning then "SPINNING..."
		elseif free then "FREE SPIN"
		elseif spins > 0 then `SPIN ({spins} left)`
		else `SPIN FOR {MenuData.SPIN_PRICE}`

	-- odměny
	local ready, day = player:GetAttribute("OdmenaReady"), player:GetAttribute("OdmenaDen") or 1
	badges.Odmeny.Visible = ready == true
	for index, tile in dayTiles do
		-- Po vybrání sedmého dne ukazuje celý týden hotový až do půlnoci.
		local done = index < day or (not ready and loaded and day == 1)
		tile.Hotovo.Visible = done
		tile.BackgroundColor3 = if done then Color3.fromRGB(190, 226, 170) elseif index == day and ready then ORANGE else SAND
		tile.Den.BackgroundColor3 = if done then Color3.fromRGB(62, 138, 54) elseif index == day and ready then RED else BROWN
	end
	dailyButton.BackgroundColor3 = if ready then GREEN else GREY
	dailyButton.Text = if ready then `CLAIM DAY {day}` else "Next in " .. clock(86400 - math.floor(workspace:GetServerTimeNow()) % 86400)

	-- obchod
	local canBuy = false
	local points = player:GetAttribute("Pointy") or 0
	for id, line in shopRows do
		local price, level = Vylepseni.nextPrice(player, id), Vylepseni.level(player, id)
		local enough = price ~= nil and points >= price
		line.buy.Text = if price then tostring(price) else "MAX"
		line.buy.BackgroundColor3 = if enough then GREEN elseif price then GREY else ORANGE
		for index, dot in line.dots do
			dot.BackgroundColor3 = if index <= level then GREEN else CREAM
		end
	end
	for _, node in StromData.NODES do
		canBuy = canBuy or Vylepseni.canBuy(player, node)
	end
	badges.Obchod.Visible = canBuy
	gui:SetAttribute("JdeKoupit", canBuy) -- HudClient podle toho v lobby připomene body

	-- nastavení
	for _, draw in settingRows do
		draw()
	end
	for _, audio in tracks do
		audio.Volume = setting("hudba") / 100 * MenuData.MUSIC_VOLUME
	end
	local fov = MenuData.FOV
	-- Během stavby šířku pohledu nastavuje KopaniClient (přidává k ní běh), na základně BehClient.
	player:SetAttribute("Fov", fov)
	if Lighting.GlobalShadows ~= setting("stiny") then
		Lighting.GlobalShadows = setting("stiny")
	end
end

while true do
	refresh()
	task.wait(0.1)
end
