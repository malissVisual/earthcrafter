-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Vzhled a zvuky UI základny: krém, tmavě hnědý obrys, oranžová, Builder Sans ExtraBold a modrý výkresový papír.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Stav = require(script.Parent.Stav)

local Styl = {}
Styl.FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
Styl.DARK, Styl.CREAM, Styl.WHITE = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220), Color3.new(1, 1, 1)
Styl.SAND, Styl.BROWN, Styl.GREY = Color3.fromRGB(232, 214, 178), Color3.fromRGB(130, 88, 54), Color3.fromRGB(150, 138, 122)
Styl.GREEN, Styl.ORANGE, Styl.RED = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 184, 64), Color3.fromRGB(214, 66, 58)
Styl.GOLD, Styl.PAPER, Styl.CYAN = Color3.fromRGB(255, 214, 80), Color3.fromRGB(10, 34, 62), Color3.fromRGB(70, 200, 235)

function Styl.make(class: string, parent: Instance?, props: { [string]: any }): any
	local instance = Instance.new(class) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	for name, value in props do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end
local make = Styl.make

function Styl.kulate(instance: Instance, radius: number)
	make("UICorner", instance, { CornerRadius = UDim.new(0, radius) })
end
function Styl.obrys(instance: Instance, thickness: number, color: Color3?): UIStroke
	local isText = instance:IsA("TextLabel")
	return make("UIStroke", instance, {
		Thickness = thickness, Color = color or Styl.DARK,
		ApplyStrokeMode = if isText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
	})
end
function Styl.box(parent: Instance?, position: UDim2, size: UDim2, color: Color3, border: number, radius: number): Frame
	local frame = make("Frame", parent, { Position = position, Size = size, BackgroundColor3 = color })
	Styl.kulate(frame, radius)
	if border > 0 then
		Styl.obrys(frame, border)
	end
	return frame
end
function Styl.holder(parent: Instance?, position: UDim2, size: UDim2): Frame
	return make("Frame", parent, { Position = position, Size = size, BackgroundTransparency = 1 })
end
-- Text. align: "l" vlevo, "r" vpravo, nil na střed. border = obrys písmen.
function Styl.text(parent: Instance?, position: UDim2, size: UDim2, textSize: number, color: Color3, text: string, align: string?, border: number?): TextLabel
	local label = make("TextLabel", parent, {
		Position = position, Size = size, BackgroundTransparency = 1, FontFace = Styl.FONT,
		TextSize = textSize, TextColor3 = color, Text = text,
		TextXAlignment = if align == "l" then Enum.TextXAlignment.Left elseif align == "r" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center,
	})
	if border then
		Styl.obrys(label, border)
	end
	return label
end
function Styl.rada(parent: Instance, gap: number, align: Enum.HorizontalAlignment?, vertical: boolean?): UIListLayout
	return make("UIListLayout", parent, {
		FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap),
	})
end
function Styl.okraj(parent: Instance, x: number, y: number)
	make("UIPadding", parent, { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y) })
end
function Styl.tween(instance: Instance, time: number, style: Enum.EasingStyle, goal: { [string]: any }, direction: Enum.EasingDirection?, wait: number?): Tween
	local tween = TweenService:Create(instance, TweenInfo.new(time, style, direction or Enum.EasingDirection.Out, 0, false, wait or 0), goal)
	tween:Play()
	return tween
end

-- Zvuky (stejné soubory jako zbytek hry) -------------------------------------------------
local output: AudioDeviceOutput? = nil
local SOUNDS = { tap = "122966251252708", click = "111764646352235", level = "72113358333237", coin = "9113849583", dig = "9114083260", dig2 = "9114083746" }
local voices: { [string]: { AudioPlayer } } = {}
function Styl.zvuk(name: string, volume: number, speed: number)
	if Stav.guiParent then
		return -- zkouška v editoru je tichá
	end
	if not output then
		output = make("AudioDeviceOutput", SoundService, { Name = "ZakladnaZvuk" })
	end
	local list = voices[name]
	if not list then
		list = {}
		voices[name] = list
		for _ = 1, 3 do -- tři hlasy, ať se rychlé údery nepřerušují
			local audio = make("AudioPlayer", output, { Asset = "rbxassetid://" .. SOUNDS[name] })
			make("Wire", audio, { SourceInstance = audio, TargetInstance = output })
			table.insert(list, audio)
		end
	end
	local audio = table.remove(list, 1) :: AudioPlayer
	table.insert(list, audio)
	audio.Volume, audio.PlaybackSpeed, audio.TimePosition = volume, speed, 0
	audio:Play()
end
function Styl.zvukMenu(name: string, volume: number)
	if Stav.player:GetAttribute("Nast_zvuky") ~= 2 then -- vypnuté zvuky menu
		Styl.zvuk(name, volume, 1)
	end
end

-- Tlačítko ze středu poskočí, když na něj hráč najede.
function Styl.button(parent: Instance?, position: UDim2, size: UDim2, color: Color3, textSize: number, text: string, onClick: (() -> ())?): TextButton
	local button = make("TextButton", parent, {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = size, BackgroundColor3 = color, AutoButtonColor = false,
		Position = position + UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2),
		FontFace = Styl.FONT, TextSize = textSize, TextColor3 = Styl.DARK, Text = text,
	})
	Styl.kulate(button, 12)
	Styl.obrys(button, 3)
	local scale = make("UIScale", button, {})
	local function hover(on: boolean)
		Styl.tween(scale, 0.16, if on then Enum.EasingStyle.Back else Enum.EasingStyle.Quad, { Scale = if on then 1.05 else 1 })
	end
	button.MouseEnter:Connect(function()
		Styl.zvukMenu("tap", 0.25)
		hover(true)
	end)
	button.MouseLeave:Connect(function()
		hover(false)
	end)
	button.SelectionGained:Connect(function()
		hover(true)
	end)
	button.SelectionLost:Connect(function()
		hover(false)
	end)
	if onClick then
		button.Activated:Connect(function()
			Styl.zvukMenu("click", 0.5)
			onClick()
		end)
	end
	return button
end

-- Štítek s klávesou, na mobilu není vidět.
function Styl.klavesa(parent: Instance, position: UDim2, action: InputAction): TextLabel
	local chip = Styl.text(parent, position, UDim2.fromOffset(26, 26), 16, Styl.DARK, "")
	chip.BackgroundTransparency, chip.BackgroundColor3, chip.ZIndex = 0, Styl.CREAM, 5
	chip.AutomaticSize = Enum.AutomaticSize.X
	Styl.okraj(chip, 6, 0)
	Styl.kulate(chip, 7)
	Styl.obrys(chip, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local function update()
		chip.Text = Styl.jmenoKlavesy(action)
		chip.Visible = Stav.vstup() ~= "touch"
	end
	Stav.priZmeneVstupu(update)
	update()
	return chip
end
local SHORT = { MouseLeftButton = "CLICK", MouseRightButton = "RIGHT CLICK", ButtonR2 = "R2", ButtonR1 = "R1", ButtonB = "B", DPadUp = "D-PAD UP", DPadDown = "D-PAD DOWN", DPadRight = "D-PAD RIGHT", DPadLeft = "D-PAD LEFT" }
function Styl.jmenoKlavesy(action: InputAction): string
	local input = Stav.vstup()
	if input == "touch" then
		return "TAP"
	end
	local wanted = action:FindFirstChild(if input == "gamepad" then "Ovladac" else "Klavesnice") or action:FindFirstChild("Mys")
	local key = if wanted then (wanted :: InputBinding).KeyCode.Name else ""
	return SHORT[key] or key
end

-- Peníze: obrázek mince z menu, jinak žluté kolečko.
function Styl.mince(parent: Instance, position: UDim2, size: number): GuiObject
	local menu = ReplicatedStorage:FindFirstChild("Menu")
	local pictures = menu and menu:FindFirstChild("Obrazky")
	local id = pictures and require(pictures).penize
	if id then
		return make("ImageLabel", parent, { Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit })
	end
	local circle = Styl.box(parent, position, UDim2.fromOffset(size, size), Styl.GOLD, 0, size)
	Styl.obrys(circle, 2, Color3.fromRGB(190, 120, 20))
	return circle
end

-- Čárky po tisících: 12500 -> 12,500
function Styl.cislo(value: number): string
	local text = tostring(math.floor(value))
	local changed = 1
	while changed > 0 do
		text, changed = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return text
end

-- Výkresový papír: tmavě modrá a jemná azurová mřížka z tenkých čar.
function Styl.papir(parent: Instance, position: UDim2, size: UDim2, width: number, height: number, step: number): Frame
	local paper = Styl.box(parent, position, size, Styl.PAPER, 0, 10)
	paper.ClipsDescendants = true
	for axis, length in { width, height } do
		for index = 1, math.ceil(length / step) - 1 do
			local strong = index % 4 == 0
			make("Frame", paper, {
				Position = if axis == 1 then UDim2.fromOffset(index * step, 0) else UDim2.fromOffset(0, index * step),
				Size = if axis == 1 then UDim2.new(0, 1, 1, 0) else UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = Styl.CYAN, BackgroundTransparency = if strong then 0.72 else 0.87,
			})
		end
	end
	return paper
end

return Styl
