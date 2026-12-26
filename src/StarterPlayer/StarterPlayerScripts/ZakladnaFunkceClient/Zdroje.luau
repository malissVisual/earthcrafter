-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Zdroje surovin na ostrově: míření, máchání, otřásání, pád a dorůstání. Stav čte z atributů zdroje
-- (Surovina, Zbyva, Bohaty), pohyb modelů je jen u klienta, server je nechává na místě.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Ikony = require(UI:WaitForChild("Ikony"))
local Efekt = require(script.Parent:WaitForChild("Efekt"))
local Ruce = require(script.Parent:WaitForChild("Ruce"))
local Zakladna = ReplicatedStorage:WaitForChild("Zakladna")
local Pravidla = require(Zakladna:WaitForChild("Hospodarstvi"))
local Suroviny = require(Zakladna:WaitForChild("Suroviny"))

local Zdroje = {}
local make = Styl.make
local FAR = 24 -- odsud už nabídne „Get closer“
local IRON_COLOR = Color3.fromRGB(150, 172, 205)
local GOLD = Color3.fromRGB(255, 214, 90)
local RUBBLE = 0.22 -- kolik zůstane z kamene, hlíny a keře

type Node = {
	model: Model, zone: BasePart, ground: Vector3, offset: Vector3, turn: CFrame, height: number,
	down: boolean, scale: number, job: number, stump: Instance?, colors: { [BasePart]: Color3 }?, glow: Instance?, hidden: { [BasePart]: boolean }?,
}
local nodes: { [Instance]: Node } = {}

-- Poloha modelu -------------------------------------------------------------------------------
local function place(node: Node, scale: number, tilt: CFrame, sink: number?)
	if math.abs(node.model:GetScale() - scale) > 0.001 then
		node.model:ScaleTo(scale)
	end
	node.model:PivotTo(CFrame.new(node.ground - Vector3.new(0, sink or 0, 0)) * tilt * CFrame.new(node.offset * scale) * node.turn)
end

-- Skrytý zdroj není vidět, neda se do něj narazit a paprsek jde skrz.
local function hide(node: Node, on: boolean)
	if on and not node.hidden then
		local solid = {}
		for _, part in node.model:GetDescendants() do
			if part:IsA("BasePart") then
				solid[part] = part.CanCollide
				part.CanCollide = false
				part.LocalTransparencyModifier = 1
			end
		end
		node.hidden = solid
		node.zone.CanQuery = false
	elseif not on and node.hidden then
		for part, collide in node.hidden do
			part.CanCollide = collide
			part.LocalTransparencyModifier = 0
		end
		node.hidden = nil
		node.zone.CanQuery = true
	end
end

-- Pařez po stromě a bambusu.
local function addStump(node: Node, id: string)
	if node.stump then
		node.stump:Destroy()
	end
	local model = make("Model", Efekt.svet(), { Name = "ZakladnaParez" })
	local color = Suroviny.LIST[id].color
	local function log(x: number, z: number, height: number, wide: number)
		local frame = CFrame.new(node.ground + Vector3.new(x, height / 2 - 0.2, z)) * CFrame.Angles(0, 0, math.rad(90))
		make("Part", model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, wide, wide), CFrame = frame, Color = color:Lerp(Color3.new(), 0.18), Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
		make("Part", model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, wide * 0.82, wide * 0.82), CFrame = frame * CFrame.new(height / 2, 0, 0), Color = color:Lerp(Color3.fromRGB(255, 232, 190), 0.6), Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	end
	if id == "wood" then
		log(0, 0, 1.3, math.clamp(node.zone.Size.X * 0.55, 1.4, 2.4))
	else
		log(0.5, 0.9, 1.1, 0.8)
		log(-0.9, -0.2, 0.8, 0.75)
		log(0.7, -0.9, 0.95, 0.8)
	end
	node.stump = model
end

-- Vzácný kámen je do modra a jiskří, bohatý zdroj jiskří zlatě.
local function dress(node: Node)
	local iron = node.model:GetAttribute("Surovina") == "iron"
	if iron and not node.colors then
		node.colors = {}
		for _, part in node.model:GetDescendants() do
			if part:IsA("BasePart") and part ~= node.zone and part.Transparency < 1 then
				node.colors[part] = part.Color
				part.Color = part.Color:Lerp(IRON_COLOR, 0.65)
			end
		end
	elseif not iron and node.colors then
		for part, color in node.colors do
			part.Color = color
		end
		node.colors = nil
	end
	local rich = (node.model:GetAttribute("Bohaty") or 0) > workspace:GetServerTimeNow()
	local wanted = if node.down then nil elseif iron then "iron" elseif rich then "rich" else nil
	if node.glow and node.glow.Name ~= wanted then
		node.glow:Destroy()
		node.glow = nil
	end
	if wanted and not node.glow then
		-- vlastní díl, aby částice neklesály a nenakláněly se s modelem
		local part = make("Part", Efekt.svet(), { Name = wanted, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = node.zone.Size, CFrame = CFrame.new(node.ground + Vector3.new(0, node.height / 2, 0)) })
		make("ParticleEmitter", part, { Rate = if wanted == "iron" then 9 else 16, Speed = NumberRange.new(0.6, 1.8), Lifetime = NumberRange.new(0.8, 1.6), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 0) }), LightEmission = 0.8, Color = ColorSequence.new(if wanted == "iron" then Color3.fromRGB(190, 225, 255) else GOLD) })
		if wanted == "iron" then -- lesklé krystaly trčí z kamene
			for index = 1, 14 do -- po dvou: delší a kratší vedle sebe
				local second = index % 2
				local turn, up = (index // 2) * 2.4 + second * 0.16, 0.2 + (index // 2 % 3) * 0.4 + second * 0.1
				local away = Vector3.new(math.cos(turn), up, math.sin(turn)).Unit
				local long = 1.5 - second * 0.5
				local at = node.ground + Vector3.new(0, node.height * 0.3, 0) + away * node.zone.Size * (0.27 - second * 0.02)
				make("Part", part, { Size = Vector3.new(0.34, 0.34, long), CFrame = CFrame.lookAt(at, at + away) * CFrame.Angles(0, 0, index), Color = Color3.fromRGB(196, 214, 238), Material = Enum.Material.Metal, Reflectance = 0.25, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
			end
		end
		node.glow = part
	end
end

-- Animace jednoho zdroje, nová zruší starou.
local function run(node: Node, seconds: number, step: (t: number) -> (), done: (() -> ())?)
	node.job += 1
	local job, born = node.job, os.clock()
	Efekt.animuj(function(now)
		if node.job ~= job or not node.model.Parent then
			return true
		end
		local t = math.min(1, (now - born) / seconds)
		step(t)
		if t >= 1 and done then
			done()
		end
		return t >= 1
	end)
end

function Zdroje.zatres(model: Instance, from: Vector3)
	local node = nodes[model]
	if not node or node.down then
		return
	end
	local away = (node.ground - from) * Vector3.new(1, 0, 1)
	local axis = if away.Magnitude > 0.1 then Vector3.yAxis:Cross(away.Unit) else Vector3.xAxis
	local tall = node.height > 8
	run(node, 0.4, function(t)
		local wave = math.sin(t * math.pi * 3) * (1 - t) ^ 1.5
		place(node, node.scale * (1 + (if tall then 0 else 0.07) * wave), CFrame.fromAxisAngle(axis, math.rad(if tall then 3.2 else 6) * wave))
	end)
end

local function fall(node: Node, animated: boolean)
	node.down = true
	local id = node.model:GetAttribute("Surovina")
	local tall = id == "wood" or id == "bamboo"
	local from = workspace.CurrentCamera.CFrame.Position
	if not animated or (from - node.ground).Magnitude > 250 then
		node.job += 1
		if tall then
			hide(node, true)
			addStump(node, id)
		else
			place(node, RUBBLE, CFrame.identity)
		end
		return
	end
	if not tall then
		local start = node.scale
		Efekt.castice("prach", node.ground + Vector3.new(0, 1.5, 0), 26)
		Efekt.zvuk(if id == "leaves" then "listi" else "pad", 0.4, if id == "leaves" then 0.8 else 1.5, node.ground)
		run(node, 0.35, function(t)
			place(node, start + (RUBBLE - start) * t * t, CFrame.identity)
		end)
		return
	end
	local away = (node.ground - from) * Vector3.new(1, 0, 1)
	local axis = if away.Magnitude > 0.1 then Vector3.yAxis:Cross(away.Unit) else Vector3.xAxis
	local landed = false
	for _, part in node.model:GetDescendants() do -- padající strom nesmí nikoho odstrčit
		if part:IsA("BasePart") and part.CanCollide then
			node.hidden = node.hidden or {}
			;(node.hidden :: any)[part] = true
			part.CanCollide = false
		end
	end
	Efekt.zvuk("vrzani", 0.5, 1.5, node.ground)
	addStump(node, id)
	run(node, 1.9, function(t)
		local s = t * 1.9
		local angle = if s < 0.95 then 86 * (s / 0.95) ^ 2.6 else 86 - math.sin(math.min(1, (s - 0.95) / 0.35) * math.pi) * 5
		if s >= 0.95 and not landed then
			landed = true
			local middle = node.ground + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * node.height * 0.5
			Efekt.zvuk("pad", 0.6, 1, middle)
			Efekt.castice("prach", middle, 34)
			Efekt.castice("listi", middle + Vector3.new(0, 1.5, 0), 26)
		end
		place(node, 1, CFrame.fromAxisAngle(axis, math.rad(angle)), math.max(0, s - 1.35) * 5)
	end, function()
		node.hidden = node.hidden or {}
		node.zone.CanQuery = false
		for _, part in node.model:GetDescendants() do
			if part:IsA("BasePart") then
				if (node.hidden :: any)[part] == nil then
					(node.hidden :: any)[part] = part.CanCollide
				end
				part.LocalTransparencyModifier = 1
			end
		end
	end)
end

local function grow(node: Node)
	node.down, node.scale = false, 1
	hide(node, false)
	if node.stump then
		node.stump:Destroy()
		node.stump = nil
	end
	if (workspace.CurrentCamera.CFrame.Position - node.ground).Magnitude > 250 then
		node.job += 1
		place(node, 1, CFrame.identity)
		return
	end
	Efekt.castice("listi", node.ground + Vector3.new(0, 1, 0), 12)
	run(node, 0.9, function(t)
		local back = 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2 -- přeleze a vrátí se
		place(node, math.max(0.08, back), CFrame.Angles(0, math.rad(50) * (1 - t), 0))
	end)
end

-- Po sklizni kámen, hlína a keř zmenší.
local function refresh(node: Node, animated: boolean)
	local left = node.model:GetAttribute("Zbyva")
	if left == nil then
		return
	end
	if left <= 0 and not node.down then
		fall(node, animated)
	elseif left > 0 and node.down then
		grow(node)
	elseif left > 0 and node.height <= 8 then
		local def = Pravidla.GATHER[node.model:GetAttribute("Surovina")]
		node.scale = if def then 1 - 0.3 * (1 - math.min(1, left / def.harvests)) else 1
		if not animated then
			place(node, node.scale, CFrame.identity)
		end
	end
	dress(node)
end

local function forget(model: Instance)
	local node = nodes[model]
	if node then
		nodes[model] = nil
		node.job += 1
		for _, extra in { node.stump, node.glow } do
			extra:Destroy()
		end
	end
end

function Zdroje.pridej(model: Instance)
	if not model:IsA("Model") or nodes[model] then
		return
	end
	local zone = model:WaitForChild("Zona", 20)
	if not zone or nodes[model] or not model.Parent then
		return
	end
	local pivot = model:GetPivot()
	local ground = zone.Position - Vector3.new(0, zone.Size.Y / 2, 0)
	local node: Node = { model = model, zone = zone, ground = ground, offset = pivot.Position - ground, turn = pivot.Rotation, height = zone.Size.Y, down = false, scale = 1, job = 0 }
	nodes[model] = node
	model.DescendantAdded:Connect(function(part) -- kus modelu, který se dostreamoval později
		if node.down and node.hidden and part:IsA("BasePart") then
			(node.hidden :: any)[part] = part.CanCollide
			part.CanCollide, part.LocalTransparencyModifier = false, 1
		end
	end)
	model.AttributeChanged:Connect(function(name)
		if nodes[model] == node and (name == "Zbyva" or name == "Surovina" or name == "Bohaty") then
			refresh(node, true)
		end
	end)
	refresh(node, false)
end

-- Míření --------------------------------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local aimed: Node? = nil
local outline: Highlight
local label: TextLabel
local dots: Frame
local touchButton: TextButton
local gatherAction: InputAction
local nextHit, lastAim = 0, 0
local progress: { node: Node?, hits: number } = { node = nil, hits = 0 }
local enabled = false

-- Rozhoduje, na co hráč kouká. Vrátí zdroj a jestli je dost blízko.
function Zdroje.mireni(from: CFrame): (Node?, boolean, RaycastResult?)
	rayParams.FilterDescendantsInstances = { Stav.player.Character }
	local hit = workspace:Raycast(from.Position, from.LookVector * FAR, rayParams)
	local model = hit and hit.Instance:FindFirstAncestorWhichIsA("Model")
	while model and not nodes[model] do
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	local node = model and nodes[model]
	if not hit or not node or (node.model:GetAttribute("Zbyva") or 0) <= 0 then
		return nil, false, nil
	end
	return node, hit.Distance <= Pravidla.REACH, hit
end

local HITS = {
	bamboo = { sound = "sekera2", speed = 1.35, size = Vector3.new(0.5, 0.12, 0.2) }, wood = { sound = "sekera", speed = 1, size = Vector3.new(0.45, 0.14, 0.3) },
	leaves = { sound = "listi", speed = 1.4, size = Vector3.new(0.4, 0.05, 0.3), leafy = true }, stone = { sound = "kamen", speed = 1.2, size = Vector3.new(0.32, 0.28, 0.3) },
	clay = { sound = "hlina", speed = 1.05, size = Vector3.new(0.4, 0.35, 0.4) }, iron = { sound = "kamen", speed = 1.6, size = Vector3.new(0.3, 0.26, 0.28) },
}
local function impact(node: Node, position: Vector3, from: Vector3, volume: number)
	local id = node.model:GetAttribute("Surovina")
	local look = HITS[id]
	if not look then
		return
	end
	local back = (from - position) * Vector3.new(1, 0, 1)
	Efekt.trisky(position, if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis, Suroviny.LIST[id].color, if look.leafy then 4 else 6, look.size)
	if look.leafy or id == "wood" then
		Efekt.castice("listi", position + Vector3.new(0, if look.leafy then 0.5 else 3, 0), if look.leafy then 10 else 5)
	else
		Efekt.castice("prach", position, 6)
	end
	Efekt.zvuk(look.sound, volume, look.speed * (0.93 + math.random() * 0.14), position)
	Zdroje.zatres(node.model, from)
end

local function tool(node: Node): string
	local def = Pravidla.GATHER[node.model:GetAttribute("Surovina")]
	return def and def.tool or "ruce"
end

local function drawDots(node: Node?)
	local def = node and Pravidla.GATHER[node.model:GetAttribute("Surovina")]
	local done = if progress.node == node then progress.hits else 0
	for index, dot in dots:GetChildren() do
		if dot:IsA("Frame") then
			local number = dot.LayoutOrder
			dot.Visible = def ~= nil and number <= def.hits
			dot.BackgroundColor3 = if number <= done then Styl.ORANGE else Styl.CREAM
		end
	end
end

local BLOCKED = Color3.fromRGB(255, 130, 110)
local function show(node: Node?, near: boolean)
	if node ~= aimed then
		aimed = node
		outline.Adornee = if node then node.model else nil
	end
	outline.Enabled = node ~= nil and near
	label.Visible, dots.Visible = node ~= nil, node ~= nil and near
	touchButton.Visible = node ~= nil and near and Stav.vstup() == "touch"
	if not node then
		return
	end
	local id = node.model:GetAttribute("Surovina")
	local def = Pravidla.GATHER[id]
	local limit = Stav.player:GetAttribute("SurLimit") or Suroviny.START_LIMIT
	local color = Styl.WHITE
	if not near then
		label.Text = "Get closer"
	elseif Stav.mam(id) >= limit then
		label.Text, color = `Your store is full of {Suroviny.LIST[id].name}`, BLOCKED
	elseif id == "iron" and Stav.uroven() < Pravidla.IRON_TIER then
		label.Text, color = "Shiny rock: opens at the EXPERT tier", BLOCKED
	else
		label.Text, color = def.verb, if (node.model:GetAttribute("Bohaty") or 0) > workspace:GetServerTimeNow() then GOLD else Color3.fromRGB(255, 220, 90)
	end
	label.TextColor3 = color
	dots.Visible = near and color ~= BLOCKED
	drawDots(node)
end

-- Volá se každý snímek, jen když je hráč na základně a nemá otevřené okno.
function Zdroje.krok()
	local camera = workspace.CurrentCamera.CFrame
	local node, near, hit = Zdroje.mireni(camera)
	local now = os.clock()
	show(node, near)
	if node and near then
		lastAim = now
		if now >= nextHit then
			Ruce.drz(tool(node)) -- uprostřed máchnutí se nástroj nevyměňuje
		end
	elseif now - lastAim > 0.6 and Ruce.co() ~= "prut" then
		Ruce.drz(nil)
	end
	if not node or not near or not hit or not gatherAction:GetState() or now < nextHit then
		return
	end
	nextHit = now + Pravidla.HIT_INTERVAL
	Ruce.mach()
	Stav.posli("gather", node.model)
	local id = node.model:GetAttribute("Surovina")
	local position = hit.Position
	if label.TextColor3 == BLOCKED then
		return -- server pošle hlášku, nic neodlétává
	end
	if progress.node ~= node then
		progress = { node = node, hits = 0 }
	end
	progress.hits = progress.hits % Pravidla.GATHER[id].hits + 1
	task.delay(Ruce.DOPAD, impact, node, position, camera.Position, 0.5)
end

function Zdroje.vypni()
	if enabled then
		show(nil, false)
		if Ruce.co() ~= "prut" then
			Ruce.drz(nil)
		end
	end
	enabled = false
end
function Zdroje.zapni()
	enabled = true
end

-- Zprávy ze serveru ---------------------------------------------------------------------------------------------
-- Někdo sklidil: kusy letí k němu.
function Zdroje.sklizeno(model: Instance?, player: Player, id: string, amount: number)
	local node = model and nodes[model]
	local mine = player == Stav.player
	if mine then
		progress = { node = nil, hits = 0 }
		if amount > 0 then
			Efekt.zisk(id, amount, Suroviny.LIST[id].name, Suroviny.LIST[id].color:Lerp(Color3.new(1, 1, 1), 0.45))
			Stav.nauc("z_sber")
		end
	end
	if not node or amount <= 0 then
		return
	end
	local from = node.ground + Vector3.new(0, math.min(3, node.height / 2), 0)
	if not mine and (from - workspace.CurrentCamera.CFrame.Position).Magnitude > 100 then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local goal = if mine then Efekt.uMe else function()
		return if root then root.Position else from
	end
	for index = 1, math.min(amount, 6) do
		Efekt.let(id, from, goal, 0.08 + index * 0.06, if mine then function()
			Efekt.zvuk("cvak", 0.35, 1.1 + index * 0.09)
		end else nil)
	end
end
-- Úder jiného hráče.
function Zdroje.uderil(player: Player, model: Instance?)
	local node = model and nodes[model]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not node or not root or (node.ground - workspace.CurrentCamera.CFrame.Position).Magnitude > 100 then
		return
	end
	local toMe = (root.Position - node.ground) * Vector3.new(1, 0, 1)
	local side = if toMe.Magnitude > 0.1 then toMe.Unit else Vector3.zAxis
	Ruce.ostatni(player, Pravidla.GATHER[node.model:GetAttribute("Surovina")].tool)
	impact(node, node.ground + side * node.zone.Size.X * 0.35 + Vector3.new(0, 2.5, 0), root.Position, 0.35)
end

-- Značky z rozhledny: ikona nad bohatým nebo vzácným zdrojem je vidět i přes kopec.
function Zdroje.oznac(list: { Instance }, seconds: number)
	for _, model in list do
		local zone = model:FindFirstChild("Zona")
		local def = Suroviny.LIST[model:GetAttribute("Surovina") or ""]
		if zone and def then
			local marker = make("BillboardGui", Efekt.vrstva(), { Adornee = zone, Size = UDim2.fromOffset(50, 50), StudsOffsetWorldSpace = Vector3.new(0, zone.Size.Y / 2 + 3, 0), AlwaysOnTop = true, ResetOnSpawn = false })
			local back = Styl.box(marker, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Styl.GOLD, 3, 22)
			Ikony.nakresli(back, UDim2.fromOffset(7, 7), 30, model:GetAttribute("Surovina"))
			local ends = os.clock() + seconds
			task.spawn(function()
				while os.clock() < ends and model.Parent and (model:GetAttribute("Zbyva") or 0) > 0 do
					task.wait(0.5)
				end
				marker:Destroy()
			end)
		end
	end
end

function Zdroje.start(action: InputAction)
	gatherAction = action
	local gui = Efekt.vrstva()
	outline = make("Highlight", gui, { Name = "Obrys", FillTransparency = 1, OutlineColor = Color3.fromRGB(255, 220, 90), DepthMode = Enum.HighlightDepthMode.Occluded, Enabled = false })
	label = Styl.text(gui, UDim2.new(0.5, -220, 0.5, -58), UDim2.fromOffset(440, 30), 23, Styl.WHITE, "", nil, 3)
	label.Visible = false
	dots = Styl.holder(gui, UDim2.new(0.5, -60, 0.5, 16), UDim2.fromOffset(120, 14))
	dots.Visible = false
	Styl.rada(dots, 6)
	for index = 1, 3 do
		Styl.box(dots, UDim2.new(), UDim2.fromOffset(12, 12), Styl.CREAM, 2, 6).LayoutOrder = index
	end
	touchButton = Styl.button(gui, UDim2.new(1, -222, 1, -132), UDim2.fromOffset(92, 92), Styl.ORANGE, 20, "GATHER", nil)
	;(touchButton:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(1, 0)
	touchButton.Visible = false
	;(action:WaitForChild("Dotyk") :: InputBinding).UIButton = touchButton

	local folder = workspace:WaitForChild("Ostrov", math.huge):WaitForChild("Zdroje", math.huge)
	for _, model in folder:GetChildren() do
		task.spawn(Zdroje.pridej, model)
	end
	folder.ChildAdded:Connect(Zdroje.pridej)
	folder.ChildRemoved:Connect(forget)
	task.spawn(function()
		while true do -- bohaté zdroje samy vyprchávají
			task.wait(5)
			for _, node in nodes do
				if node.glow then
					dress(node)
				end
			end
		end
	end)
end
Zdroje.uzly = nodes -- pro zkoušky

return Zdroje
