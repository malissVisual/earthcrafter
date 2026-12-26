-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Inventář nástrojů: sloupec vpravo. 1-6 = nástroj, Q = volné ruce, gamepad = D-pad, mobil = klepnutí.
-- Co hráč vlastní (Mam_<nástroj>) a co drží (Tool), rozhoduje KopaniServer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local models = ReplicatedStorage:WaitForChild("Nastroje")
local toolEvent = ReplicatedStorage:WaitForChild("ToolEvent")
local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayContext")
local site = workspace:WaitForChild("Site")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220)
local ORANGE, WHITE = Color3.fromRGB(255, 184, 64), Color3.new(1, 1, 1)
local SLOT, GAP = 62, 8

local gui = Instance.new("ScreenGui")
gui.Name = "InventarHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
local column = Instance.new("Frame")
column.AnchorPoint = Vector2.new(1, 0.5)
column.Position = UDim2.new(1, -16, 0.45, 0)
column.BackgroundTransparency = 1
column.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = column

local function textLabel(parent: Instance, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace, label.TextSize, label.TextColor3 = FONT, size, color
	label.Parent = parent
	return label
end

local nameText = textLabel(column, 26, WHITE)
nameText.AnchorPoint = Vector2.new(1, 0.5)
nameText.Size = UDim2.fromOffset(300, 34)
nameText.TextXAlignment = Enum.TextXAlignment.Right
nameText.TextTransparency = 1
local nameStroke = Instance.new("UIStroke")
nameStroke.Thickness, nameStroke.Color, nameStroke.Transparency = 3, DARK, 1
nameStroke.Parent = nameText

-- Obrázek nástroje je jeho 3D model z ReplicatedStorage.Nastroje.
local function picture(parent: Instance, id: string)
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.fromRGB(190, 190, 190), WHITE
	view.LightDirection = Vector3.new(-1, -1, -0.5)
	view.Parent = parent
	local model = models:WaitForChild(id):Clone()
	model.Parent = view
	local frame, size = model:GetBoundingBox()
	local axes = {
		{ size.X, frame.RightVector }, { size.Y, frame.UpVector }, { size.Z, frame.LookVector },
	}
	table.sort(axes, function(a, b)
		return a[1] < b[1]
	end)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local distance = axes[3][1] * 0.58 / math.tan(math.rad(10))
	camera.CFrame = CFrame.lookAt(frame.Position + axes[1][2] * distance, frame.Position, axes[3][2]) * CFrame.Angles(0, 0, math.rad(40))
	camera.Parent = view
	view.CurrentCamera = camera
end

type Slot = { id: string?, button: TextButton, key: TextLabel, stroke: UIStroke }
local slots: { Slot } = {}

local function select(id: string?)
	if id and player:GetAttribute("Carry") or id and player:GetAttribute("Pushing") then
		nameText.Text = "Your hands are full"
		nameText.TextTransparency, nameStroke.Transparency = 0, 0
		TweenService:Create(nameText, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 1), { TextTransparency = 1 }):Play()
		TweenService:Create(nameStroke, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 1), { Transparency = 1 }):Play()
		return
	end
	toolEvent:FireServer(id)
end

local function addSlot(id: string?)
	local button = Instance.new("TextButton")
	button.Text = if id then "" else "✋"
	button.TextSize = 32
	button.Size = UDim2.fromOffset(SLOT, SLOT)
	button.Position = UDim2.fromOffset(0, #slots * (SLOT + GAP))
	button.BackgroundColor3 = CREAM
	button.AutoButtonColor = false
	button.Parent = column
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 3, DARK
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	if id then
		picture(button, id)
	end
	local key = textLabel(button, 18, DARK)
	key.Position, key.Size = UDim2.fromOffset(6, 3), UDim2.fromOffset(16, 18)
	key.ZIndex = 3
	key.Text = if id then tostring(#slots) else "Q"
	button.Activated:Connect(function()
		select(id)
	end)
	table.insert(slots, { id = id, button = button, key = key, stroke = stroke })
end

local function owned(): number
	local count = 0
	for id in Stavby.TOOLS do
		if player:GetAttribute("Mam_" .. id) then
			count += 1
		end
	end
	return count
end

local function refresh()
	local count = owned()
	if count < #slots - 1 then -- nové kolo, nástroje jsou zpátky ve stojanu
		for _, slot in slots do
			slot.button:Destroy()
		end
		table.clear(slots)
	end
	if #slots == 0 then
		addSlot(nil)
	end
	for id in Stavby.TOOLS do
		local has = false
		for _, slot in slots do
			has = has or slot.id == id
		end
		if player:GetAttribute("Mam_" .. id) and not has then
			addSlot(id)
		end
	end
	local phase = site:GetAttribute("Phase")
	column.Visible = count > 0 and (phase == "Dig" or phase == "Build")
	local height = #slots * (SLOT + GAP) - GAP
	column.Size = UDim2.fromOffset(SLOT, height)
	scale.Scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.55, 1)
	local held = player:GetAttribute("Tool")
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local busy = player:GetAttribute("Carry") or player:GetAttribute("Pushing")
	for index, slot in slots do
		local active = slot.id == held and not busy
		slot.key.Visible = not touch
		slot.button.BackgroundColor3 = if active then ORANGE else CREAM
		slot.button.BackgroundTransparency = if active then 0 else 0.25
		TweenService:Create(slot.button, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(if active then -10 else 0, (index - 1) * (SLOT + GAP)) }):Play()
	end
end

local function showName()
	local held = player:GetAttribute("Tool")
	for index, slot in slots do
		if slot.id == held and held then
			nameText.Position = UDim2.fromOffset(-24, (index - 1) * (SLOT + GAP) + SLOT / 2)
			nameText.Text = Stavby.TOOLS[held]
			nameText.TextTransparency, nameStroke.Transparency = 0, 0
			local info = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.8)
			TweenService:Create(nameText, info, { TextTransparency = 1 }):Play()
			TweenService:Create(nameStroke, info, { Transparency = 1 }):Play()
		end
	end
end

for index = 1, 6 do
	context:WaitForChild("Nastroj" .. index).Pressed:Connect(function()
		local slot = slots[index + 1]
		if slot and column.Visible then
			select(slot.id)
		end
	end)
end
context:WaitForChild("VolneRuce").Pressed:Connect(function()
	if column.Visible or player:GetAttribute("Carry") or player:GetAttribute("Pushing") then
		select(nil)
	end
end)
local function step(by: number)
	if not column.Visible then
		return
	end
	local current = 1
	for index, slot in slots do
		if slot.id == player:GetAttribute("Tool") then
			current = index
		end
	end
	select(slots[(current - 1 + by) % #slots + 1].id)
end
context:WaitForChild("DalsiNastroj").Pressed:Connect(function()
	step(1)
end)
context:WaitForChild("PredchoziNastroj").Pressed:Connect(function()
	step(-1)
end)

player.AttributeChanged:Connect(function(name)
	if name == "Tool" or name == "Carry" or name == "Pushing" or name:sub(1, 4) == "Mam_" then
		refresh()
		if name == "Tool" then
			showName()
		end
	end
end)
site:GetAttributeChangedSignal("Phase"):Connect(refresh)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
refresh()
