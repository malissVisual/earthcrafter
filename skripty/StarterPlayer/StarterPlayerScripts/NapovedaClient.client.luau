-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Nápověda pro nové věci: když hráč něco dělá poprvé, řekne mu, jaký nástroj potřebuje. Jakmile to jednou udělá, už se neukáže.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local models = ReplicatedStorage:WaitForChild("Nastroje")
local learnEvent = ReplicatedStorage:WaitForChild("LearnEvent")
local site = workspace:WaitForChild("Site")
local cells, ghosts = site:WaitForChild("Cells"), site:WaitForChild("Ghosts")

local learned: { [string]: boolean } = {}
local function learn(id: string)
	if not learned[id] then
		learned[id] = true
		learnEvent:FireServer(id)
	end
end
local function readKnown()
	for _, id in (player:GetAttribute("Umi") or ""):split(",") do
		learned[id] = true
	end
end
player:GetAttributeChangedSignal("Umi"):Connect(readKnown)
readKnown()

-- Karta ------------------------------------------------------------------------------
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM, ORANGE = Color3.fromRGB(52, 36, 26), Color3.fromRGB(250, 241, 220), Color3.fromRGB(255, 184, 64)
local HIDDEN, SHOWN = UDim2.new(0, -440, 0, 140), UDim2.new(0, 12, 0, 140)

local gui = Instance.new("ScreenGui")
gui.Name = "NapovedaHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local card = Instance.new("Frame")
card.Position, card.Size = HIDDEN, UDim2.fromOffset(380, 104)
card.BackgroundColor3 = CREAM
card.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = card
local function round(instance: Instance, radius: number, thickness: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	if thickness > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color = thickness, DARK
		stroke.Parent = instance
	end
end
round(card, 14, 3)
local picture = Instance.new("ViewportFrame")
picture.Position, picture.Size = UDim2.fromOffset(12, 12), UDim2.fromOffset(80, 80)
picture.BackgroundColor3 = ORANGE
picture.Ambient, picture.LightColor = Color3.fromRGB(190, 190, 190), Color3.new(1, 1, 1)
picture.LightDirection = Vector3.new(-1, -1, -0.5)
picture.Parent = card
round(picture, 12, 0)
local emoji = Instance.new("TextLabel")
emoji.Size, emoji.BackgroundTransparency, emoji.TextSize = UDim2.fromScale(1, 1), 1, 46
emoji.Parent = picture
local function label(y: number, height: number, size: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Position, text.Size = UDim2.fromOffset(104, y), UDim2.new(1, -116, 0, height)
	text.BackgroundTransparency = 1
	text.FontFace, text.TextSize, text.TextColor3 = FONT, size, color
	text.TextXAlignment, text.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	text.TextWrapped = true
	text.Parent = card
	return text
end
local titleText = label(12, 24, 22, Color3.fromRGB(214, 96, 34))
local bodyText = label(38, 58, 19, DARK)

local function drawTool(id: string?)
	local old = picture:FindFirstChildOfClass("Model")
	if old then
		old:Destroy()
	end
	local template = id and models:FindFirstChild(id)
	if not template then
		return
	end
	local model = template:Clone()
	model.Parent = picture
	local frame, size = model:GetBoundingBox()
	local axes = { { size.X, frame.RightVector }, { size.Y, frame.UpVector }, { size.Z, frame.LookVector } }
	table.sort(axes, function(a, b)
		return a[1] < b[1]
	end)
	local camera = picture:FindFirstChildOfClass("Camera") or Instance.new("Camera")
	camera.FieldOfView = 20
	camera.CFrame = CFrame.lookAt(frame.Position + axes[1][2] * axes[3][1] * 0.58 / math.tan(math.rad(10)), frame.Position, axes[3][2]) * CFrame.Angles(0, 0, math.rad(40))
	camera.Parent = picture
	picture.CurrentCamera = camera
end

-- Co se dá naučit ----------------------------------------------------------------------
type Tip = { id: string, title: string, text: string, tool: string?, icon: string?, seconds: number? }
local TIPS: { [string]: Tip } = {}
local function tip(id: string, title: string, text: string, tool: string?, icon: string?, seconds: number?)
	TIPS[id] = { id = id, title = title, text = text, tool = tool, icon = icon, seconds = seconds }
end
tip("kopani", "NEW: DIGGING", "You need the SHOVEL. Take it from the tool rack.", "lopata")
tip("skala", "NEW: ROCK", "Rocks and ores need the PICKAXE from the tool rack.", "krumpac")
tip("batoh", "NEW: FULL BAG", "Empty it: stand on the pad of the Dirt Machine.", nil, "💰")
tip("m_koliky", "NEW: STAKES", "Get the HAMMER from the rack, then hammer the stakes in.", "kladivo")
tip("m_kachle", "NEW: TILES", "Use the TROWEL. Look where the tile goes and click.", "zednicka_lzice")
tip("m_hlina", "NEW: CLAY WALL", "Use the TROWEL. Look at the wall and click, from the bottom up.", "zednicka_lzice")
tip("m_latka", "NEW: FABRIC", "Fabric is nailed on with the HAMMER.", "kladivo")
tip("m_slama", "NEW: STRAW", "Straw is fixed with the HAMMER.", "kladivo")
tip("m_drny", "NEW: TURF", "No tool needed. Lay the turf with your hands.", nil, "✋")
tip("m_prkna", "NEW: PLANKS", "Put logs on a workbench and cut them with the SAW.", "pila")
tip("m_drevo", "NEW: WOOD", "Put tree trunks on a workbench and chop them with the AXE.", "sekera")
tip("m_kamen", "NEW: STONE", "Put boulders on a workbench and break them with the PICKAXE.", "krumpac")
tip("m_pochoden", "NEW: LIGHT THE FIRE", "Take a torch from the pile, look at the fire spot and click.", nil, "🔥")
tip("voda", "NEW: WATER", "Take a BUCKET at the well, fill it and pour it into the pool.", "kbelik")
tip("kolecko", "NEW: WHEELBARROW", "It moves more at once. Go to it with free hands and push it.", nil, "🛒", 14)

local function needed(): { [string]: boolean }
	local set = {}
	for _, ghost in ghosts:GetChildren() do
		local id = ghost:GetAttribute("Material")
		if id then
			set[id] = true
		end
	end
	return set
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { cells }
local function looksAtRock(): boolean
	local camera = workspace.CurrentCamera
	local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 12, rayParams)
	return hit ~= nil and hit.Instance.Name == "Rock"
end

local function wanted(): Tip?
	local phase = site:GetAttribute("Phase")
	if phase == "Dig" then
		local full = (player:GetAttribute("Dirt") or 0) >= Vylepseni.value(player, "batoh")
		if not learned.batoh and full then
			return TIPS.batoh
		elseif not learned.kopani then
			return TIPS.kopani
		elseif not learned.skala and looksAtRock() then
			return TIPS.skala
		end
	elseif phase == "Water" then
		return if learned.voda then nil else TIPS.voda
	elseif phase == "Build" then
		local set = needed()
		local carry = player:GetAttribute("Carry")
		local first = carry and TIPS["m_" .. Stavby.madeOf(carry)]
		if first and not learned[first.id] then
			return first -- co zrovna nese, je nejdůležitější
		end
		for id in Stavby.MATERIALS do
			local new = TIPS["m_" .. id]
			if set[id] and new and not learned[new.id] then
				return new
			end
		end
		if not learned.kolecko and player:GetAttribute("MaKolecko") and next(set) and not set.koliky then
			return TIPS.kolecko
		end
	end
	return nil
end

-- Kdy to hráč opravdu udělal ---------------------------------------------------------------
local lastCarry, lastCount = player:GetAttribute("Carry"), player:GetAttribute("CarryCount") or 0
player:GetAttributeChangedSignal("CarryCount"):Connect(function()
	local carry, count = player:GetAttribute("Carry"), player:GetAttribute("CarryCount") or 0
	if lastCarry and not Stavby.MATERIALS[lastCarry].makes and count == lastCount - 1 and TIPS["m_" .. lastCarry] then
		learn("m_" .. lastCarry) -- položil první dílek
	end
	lastCarry, lastCount = carry, count
end)
local lastDirt = player:GetAttribute("Dirt") or 0
player:GetAttributeChangedSignal("Dirt"):Connect(function()
	local dirt = player:GetAttribute("Dirt") or 0
	if dirt > lastDirt then
		learn("kopani")
		if player:GetAttribute("Tool") == "krumpac" then
			learn("skala")
		end
	elseif dirt < lastDirt and site:GetAttribute("Phase") == "Dig" then
		learn("batoh")
	end
	lastDirt = dirt
end)
player:GetAttributeChangedSignal("Voda"):Connect(function()
	if not player:GetAttribute("Voda") and player:GetAttribute("Tool") == "kbelik" then
		learn("voda") -- vylil první kbelík
	end
end)
player:GetAttributeChangedSignal("Pushing"):Connect(function()
	if player:GetAttribute("Pushing") then
		learn("kolecko")
	end
end)

-- Ukazování ---------------------------------------------------------------------------------
local current: Tip? = nil
local shownFor = 0
local keepRock = 0
while true do
	local step = task.wait(0.2)
	local new = wanted()
	-- Tip o skále nesmí blikat, když hráč na chvilku uhne pohledem.
	if new and new.id == "skala" then
		keepRock = os.clock()
	elseif not new and current and current.id == "skala" and not learned.skala and os.clock() - keepRock < 5 then
		new = current
	end
	if new ~= current then
		current, shownFor = new, 0
		if new then
			titleText.Text, bodyText.Text = new.title, new.text
			emoji.Text = new.icon or ""
			drawTool(new.tool)
			card.Position = HIDDEN
			TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = SHOWN }):Play()
		else
			TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = HIDDEN }):Play()
		end
	elseif current then
		shownFor += step
		if current.seconds and shownFor > current.seconds then
			learn(current.id)
		end
	end
	scale.Scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.6, 1)
end
