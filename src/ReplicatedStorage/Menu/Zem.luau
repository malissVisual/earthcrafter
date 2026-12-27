-- Společný vzhled UI: okna jsou výřez země s trávou, tlačítka a karty kamenné destičky (obrázky z blender/ui_zem.py, složka ui/).
-- Zem.earth(frame, druh)  podklad ze země. Druh vybírej podle poměru stran, obrázek se natáhne na celý rámeček.
-- Zem.slab(item)          kamenná destička. Barví se sama podle BackgroundColor3, takže barvu dál měň jen tam.
-- Zem.wood(item)          dřevěná destička z prken, pro ikonky na kraji obrazovky (přání majitele). Barva zase jen přes BackgroundColor3.
-- Všechno se volá, až když má prvek barvu a rámečky; staré přechody a obrysy vypne. ScreenGui musí mít ZIndexBehavior.Sibling.
local Zem = {}

local PAD = 6 -- průhledný okraj kolem každého obrázku
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

-- size = rozměr rámečku, pro který je obrázek vyrobený, top = o kolik tráva přečnívá nahoru
local EARTH = {
	okno = { id = 120376588195198, size = Vector2.new(920, 576), top = 34 },
	vyska = { id = 137068454415019, size = Vector2.new(476, 714), top = 34 },
	menu = { id = 132190466481547, size = Vector2.new(660, 470), top = 34 },
	stred = { id = 73769968074349, size = Vector2.new(600, 240), top = 30 },
	panel = { id = 117760461032142, size = Vector2.new(640, 136), top = 28 },
	deska = { id = 112811618314686, size = Vector2.new(274, 72), top = 0 }, -- bez trávy, pro malé lišty
}
local STONE = "rbxassetid://124238994733571"
local STONE_SCALE = 3 -- pixelů obrázku na jeden bod
local STONE_EDGE = 22 -- roh destičky, který se nenatahuje

local function clear(item: GuiObject)
	local isText = item:IsA("TextLabel") or item:IsA("TextButton")
	for _, child in item:GetChildren() do
		if child:IsA("UIGradient") then
			child:Destroy()
		elseif child:IsA("UIStroke") and not (isText and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual) then
			child.Enabled = false
		end
	end
	item.BackgroundTransparency = 1
end

local function picture(item: GuiObject, name: string): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.BackgroundTransparency = 1
	image.ZIndex = -1 -- pod ostatními věcmi v prvku
	image.Parent = item
	return image
end

function Zem.earth(frame: GuiObject, kind: string)
	local def = EARTH[kind]
	local image = frame:FindFirstChild("Zem") :: ImageLabel?
	if not image then
		clear(frame)
		image = picture(frame, "Zem")
	end
	local target = image :: ImageLabel
	target.Image = "rbxassetid://" .. def.id
	target.Position = UDim2.fromScale(-PAD / def.size.X, -(def.top + PAD) / def.size.Y)
	target.Size = UDim2.fromScale((def.size.X + 2 * PAD) / def.size.X, (def.size.Y + def.top + 2 * PAD) / def.size.Y)
end

-- Vlastní text prvku by obrázek zakryl. Kreslí ho proto kopie nad kamenem, která přebírá všechny změny.
local TEXT = { "Text", "TextColor3", "TextSize", "FontFace", "TextXAlignment", "TextYAlignment", "TextWrapped", "TextScaled", "TextTruncate", "RichText" }
local function liftText(item: any)
	local copy = Instance.new("TextLabel") :: any
	copy.Name = "Napis"
	copy.BackgroundTransparency = 1
	copy.Size = UDim2.fromScale(1, 1)
	copy.ZIndex = 0
	for _, property in TEXT do
		copy[property] = item[property]
		item:GetPropertyChangedSignal(property):Connect(function()
			copy[property] = item[property]
		end)
	end
	item.TextTransparency = 1
	copy.Parent = item
	-- obrys písma patří ke kopii, i když ho skript přidá až potom
	local function adopt(child: Instance)
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			child.Parent = copy
		end
	end
	for _, child in item:GetChildren() do
		adopt(child)
	end
	item.ChildAdded:Connect(function(child)
		task.defer(adopt, child)
	end)
end

function Zem.slab(item: GuiObject)
	clear(item)
	if item:IsA("TextLabel") or item:IsA("TextButton") then
		liftText(item)
	end
	local stone = picture(item, "Kamen")
	stone.Image = STONE
	stone.ScaleType = Enum.ScaleType.Slice
	stone.SliceCenter = Rect.new(STONE_EDGE * STONE_SCALE, STONE_EDGE * STONE_SCALE, 516 - STONE_EDGE * STONE_SCALE, 276 - STONE_EDGE * STONE_SCALE)
	stone.SliceScale = 1 / STONE_SCALE
	stone.Size = UDim2.new(1, 2 * PAD, 1, 2 * PAD)
	local function paint()
		local color, down = item.BackgroundColor3, 0
		if item:IsA("GuiButton") then
			if item.GuiState == Enum.GuiState.Hover then
				color = color:Lerp(WHITE, 0.16)
			elseif item.GuiState == Enum.GuiState.Press then
				color, down = color:Lerp(BLACK, 0.16), 2
			end
		end
		stone.ImageColor3 = color
		stone.Position = UDim2.fromOffset(-PAD, down - PAD)
	end
	item:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	if item:IsA("GuiButton") then
		item.AutoButtonColor = false
		item:GetPropertyChangedSignal("GuiState"):Connect(paint)
	end
	paint()
end

-- Prkna jsou nakreslená, žádný obrázek. Přechod jen ztmavuje spodek, odstín dává BackgroundColor3.
Zem.WOOD = Color3.fromRGB(190, 122, 66)
function Zem.wood(item: GuiObject)
	clear(item)
	item.BackgroundTransparency = 0
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(WHITE, Color3.fromRGB(176, 160, 150))
	shade.Parent = item
	local edge = Instance.new("UIStroke")
	edge.Thickness, edge.Color = 3, Color3.fromRGB(74, 41, 22)
	edge.Parent = item
	local function line(x: number, y: number, width: number, height: number, color: Color3, clear: number)
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.Position, bar.Size = UDim2.fromScale(x, y), UDim2.new(width, 0, 0, height)
		bar.BackgroundColor3, bar.BackgroundTransparency = color, clear
		bar.Parent = item
	end
	local DARK = Color3.fromRGB(74, 41, 22)
	for _, y in { 0.335, 0.665 } do -- spáry mezi třemi prkny
		line(0, y, 1, 2, DARK, 0.25)
		line(0, y + 0.03, 1, 2, WHITE, 0.78)
	end
	for _, grain in { { 0.2, 0.13, 0.42 }, { 0.5, 0.23, 0.34 }, { 0.1, 0.46, 0.3 }, { 0.48, 0.56, 0.42 }, { 0.2, 0.78, 0.36 }, { 0.44, 0.88, 0.32 } } do -- léta
		line(grain[1], grain[2], grain[3], 2, DARK, 0.74)
	end
end

return Zem
