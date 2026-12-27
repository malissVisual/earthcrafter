-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Jak strom vylepšení vypadá: obraz lesa a hlíny, odznaky uzlů, světlo ve větvích, listí a oslavy. O nákupech a ovládání rozhoduje StromClient.
-- Obraz je vyrenderovaný v Blenderu (blender/strom.py) a větve na něm vedou přesně podle StromData.curve.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local StromData = require(ReplicatedStorage:WaitForChild("StromData"))
local Ikony = require(ReplicatedStorage:WaitForChild("Ikony"))

local Vzhled = {}

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM = Color3.fromRGB(20, 18, 18), Color3.fromRGB(238, 229, 210)
local GREEN, GRAY = Color3.fromRGB(88, 142, 70), Color3.fromRGB(88, 85, 82)
local INK, GOLD = Color3.fromRGB(16, 16, 18), Color3.fromRGB(240, 196, 104) -- podklad písma a obruč toho, co jde koupit
local WHITE = Color3.new(1, 1, 1)
Vzhled.FONT, Vzhled.DARK, Vzhled.CREAM, Vzhled.GREEN, Vzhled.GRAY = FONT, DARK, CREAM, GREEN, GRAY

local PARTICLES = 26
local FIREFLIES = 14

-- Obraz: 4 x 2 díly, dohromady 44 x 22 kroků. WORLD = kde má okraje (v bodech stromu).
local TILE = 11 * StromData.UNIT
local TILES = {
	{ "73677973103354", "110050784206142", "132021694100827", "121550998916077" },
	{ "101853821465433", "80466801496074", "86086704733255", "126245609603368" },
}
Vzhled.WORLD = { left = -2 * TILE, right = 2 * TILE, top = -12 * StromData.UNIT, bottom = 10 * StromData.UNIT }
local WORLD = Vzhled.WORLD

-- Díly z Blenderu, čtyři na obrázku. zare a obruče jsou světlé, aby je šlo obarvit.
local SHEET_1, SHEET_2 = "rbxassetid://87862326256986", "rbxassetid://93354026009516"
local PARTS = {
	listi1 = { SHEET_1, 0, 0 },
	listi2 = { SHEET_1, 512, 0 },
	houby = { SHEET_1, 0, 512 },
	zare = { SHEET_1, 512, 512 },
	deska = { SHEET_2, 0, 0 },
	obruc = { SHEET_2, 512, 0 },
	obruc_velka = { SHEET_2, 0, 512 },
}
Vzhled.IMAGES = { SHEET_1, SHEET_2 } -- ke stažení předem
for _, row in TILES do
	for _, id in row do
		table.insert(Vzhled.IMAGES, "rbxassetid://" .. id)
	end
end

local function new(class: string, properties: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class)
	for name, value in properties do
		(instance :: any)[name] = value
	end
	instance.Parent = parent
	return instance
end
Vzhled.new = new

function Vzhled.round(instance: Instance, radius: UDim)
	new("UICorner", { CornerRadius = radius }, instance)
end
local round = Vzhled.round

-- S relativeTo (velikost prvku nebo písma) se obrys zvětšuje spolu se stromem, jinak je v bodech obrazovky.
function Vzhled.stroke(instance: Instance, thickness: number, color: Color3, relativeTo: number?): UIStroke
	return new("UIStroke", {
		StrokeSizingMode = if relativeTo then Enum.StrokeSizingMode.ScaledSize else Enum.StrokeSizingMode.FixedSize,
		Thickness = if relativeTo then thickness / relativeTo else thickness,
		Color = color,
		ApplyStrokeMode = if instance:IsA("TextLabel") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
	}, instance)
end
local stroke = Vzhled.stroke

-- Díl z Blenderu vystředěný na position.
function Vzhled.part(parent: Instance, id: string, position: UDim2, size: number, layer: number, color: Color3?): ImageLabel
	local place = PARTS[id]
	return new("ImageLabel", {
		Name = id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Image = place[1],
		ImageRectOffset = Vector2.new(place[2], place[3]),
		ImageRectSize = Vector2.new(512, 512),
		ImageColor3 = color or WHITE,
		ZIndex = layer,
	}, parent)
end
local part = Vzhled.part

-- Dřevěný odznak s kovovou obručí. Vrátí desku, záři pod ikonou a obruč.
function Vzhled.badge(parent: Instance, size: number, big: boolean): (ImageLabel, ImageLabel, ImageLabel)
	local middle = UDim2.fromScale(0.5, 0.5)
	return part(parent, "deska", middle, size * 0.92, 1), part(parent, "zare", middle, size * 0.95, 2), part(parent, if big then "obruc_velka" else "obruc", middle, size * (if big then 1.34 else 1.08), 3)
end

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal):Play()
end
Vzhled.tween = tween

-- Ikona z modulu Ikony. Dokud tam obrázek není, je místo něj barevné kolečko s prvním písmenem jména.
function Vzhled.icon(parent: Instance, id: string, title: string, size: number, color: Color3): GuiObject
	local common: { [string]: any } = {
		Name = "Ikona",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 4,
	}
	if Ikony.has(id) then
		common.Size = UDim2.fromOffset(size * 0.86, size * 0.86)
		common.BackgroundTransparency = 1
		local image = new("ImageLabel", common, parent)
		Ikony.apply(image, id)
		return image
	end
	common.Size = UDim2.fromOffset(size * 0.66, size * 0.66)
	common.BackgroundColor3 = color:Lerp(DARK, 0.25)
	common.BorderSizePixel = 0
	common.FontFace = FONT
	common.Text = string.upper(string.sub(title, 1, 1))
	common.TextSize = math.min(100, size * 0.42)
	common.TextColor3 = CREAM
	local disc = new("TextLabel", common, parent)
	round(disc, UDim.new(1, 0))
	return disc
end

type NodeView = {
	node: StromData.Node,
	button: TextButton,
	scale: UIScale,
	rest: number, -- klidová velikost, zamčené uzly jsou menší
	halo: ImageLabel,
	board: ImageLabel,
	inner: ImageLabel,
	rim: ImageLabel,
	icon: GuiObject,
	price: TextLabel,
	name: TextLabel,
	growth: ImageLabel?,
	state: string,
	shown: boolean,
}
type EdgeView = {
	from: StromData.Node,
	to: StromData.Node,
	holder: Frame,
	points: { Vector2 },
	core: { Frame },
	glow: { Frame },
	growth: ImageLabel?,
	color: Color3,
	state: string,
	shown: boolean,
}

-- Postaví celý strom do gui. Uzly a větve přibývají po kouskách přes build(), aby se hra nezasekla.
function Vzhled.create(gui: ScreenGui)
	local view = {
		nodes = {} :: { [string]: NodeView },
		edges = {} :: { EdgeView },
		pan = Vector2.zero, -- který bod stromu je uprostřed obrazovky
		zoom = 0.9,
		built = false,
	}

	local back = new("Frame", { Name = "Pozadi", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(17, 15, 19), BorderSizePixel = 0, Active = true, ClipsDescendants = true }, gui)
	view.back = back

	-- Plátno se stromem. Bod 0,0 je START u paty kmene.
	local canvas = new("Frame", { Name = "Platno", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5) }, gui)
	local canvasScale = new("UIScale", { Scale = 0.9 }, canvas)
	local function layer(name: string, index: number): Frame
		return new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = index }, canvas)
	end
	local picture = layer("Obraz", 1)
	for row, ids in TILES do
		for column, id in ids do
			new("ImageLabel", {
				Position = UDim2.fromOffset(WORLD.left + (column - 1) * TILE, WORLD.top + (row - 1) * TILE),
				Size = UDim2.fromOffset(TILE + 1, TILE + 1), -- o bod víc, ať mezi díly neprosvítá čára
				BackgroundTransparency = 1,
				Image = "rbxassetid://" .. id,
			}, picture)
		end
	end
	-- dole se hlína ztratí ve tmě
	local depth = new("Frame", { Position = UDim2.fromOffset(WORLD.left, WORLD.bottom - 300), Size = UDim2.fromOffset(WORLD.right - WORLD.left, 302), BackgroundColor3 = back.BackgroundColor3, BorderSizePixel = 0, ZIndex = 2 }, picture)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }, depth)
	local growthLayer, edgeLayer, nodeLayer, effectLayer = layer("Listi", 2), layer("Vetve", 3), layer("Uzly", 4), layer("Efekty", 5)
	view.canvas, view.nodeLayer = canvas, nodeLayer

	-- ztmavené okraje obrazovky
	for _, edge in { { 0, 0, 0 }, { 180, 1, 0 }, { 90, 0, 0 }, { 270, 0, 1 } } do
		local upright = edge[1] % 180 == 0
		local shade = new("Frame", {
			AnchorPoint = Vector2.new(edge[2], edge[3]),
			Position = UDim2.fromScale(edge[2], edge[3]),
			Size = if upright then UDim2.fromScale(0.2, 1) else UDim2.fromScale(1, 0.22),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, gui)
		new("UIGradient", { Rotation = edge[1], Transparency = NumberSequence.new(0.5, 1) }, shade)
	end

	-- Jména větví, vidět jsou hlavně při oddálení.
	local titles: { { text: TextLabel, outline: UIStroke } } = {}
	for _, id in StromData.BRANCH_ORDER do
		local branch = StromData.BRANCHES[id]
		local text = new("TextLabel", {
			Name = "Jmeno_" .. id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(branch.title[1] * StromData.UNIT, branch.title[2] * StromData.UNIT),
			Size = UDim2.fromOffset(340, 100),
			BackgroundTransparency = 1,
			FontFace = FONT,
			Text = branch.name,
			TextSize = 66,
			TextColor3 = branch.color:Lerp(CREAM, 0.45),
		}, effectLayer)
		table.insert(titles, { text = text, outline = stroke(text, 3, INK, 66) })
	end

	-- světlušky nad zemí
	local flies: { { image: ImageLabel, x: number, y: number, phase: number } } = {}
	local random = Random.new(4)
	for index = 1, FIREFLIES do
		local x, y = random:NextNumber(-1500, 1500), random:NextNumber(-950, -90)
		flies[index] = { image = part(growthLayer, "zare", UDim2.fromOffset(x, y), 34, 1, Color3.fromRGB(232, 230, 140)), x = x, y = y, phase = random:NextNumber(0, 6.28) }
	end

	-- Listí na větvi nebo houby u kořene: přibudou s každým nákupem, strom se tak postupně zazelená.
	local function grow(at: Vector2, size: number, seed: number, animated: boolean): ImageLabel
		local above = at.Y < 0
		local spot = if above then UDim2.fromOffset(at.X, at.Y) else UDim2.fromOffset(at.X + (if seed % 2 == 0 then 44 else -44), at.Y - 52)
		local wanted = if above then size else 92
		local image = part(growthLayer, if not above then "houby" elseif seed % 2 == 0 then "listi1" else "listi2", spot, wanted, if above then 2 else 3)
		image.Rotation = if above then (seed * 67) % 360 else 0
		if animated then
			image.Size = UDim2.fromOffset(0, 0)
			tween(image, 0.9, { Size = UDim2.fromOffset(wanted, wanted) }, Enum.EasingStyle.Back)
		end
		return image
	end

	-- Větve --------------------------------------------------------------------------------
	-- Dřevo je na obraze, tady je jen světlo, které v něm teče.
	local function segment(parent: Instance, a: Vector2, b: Vector2, width: number, extra: number, color: Color3, transparency: number, index: number): Frame
		local delta, middle = b - a, (a + b) / 2
		local frame = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(middle.X, middle.Y),
			Size = UDim2.fromOffset(delta.Magnitude + extra, width),
			Rotation = math.deg(math.atan2(delta.Y, delta.X)),
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			ZIndex = index,
		}, parent)
		if extra > 0 then
			round(frame, UDim.new(1, 0))
		end
		return frame
	end

	local function buildEdge(index: number)
		local ids = StromData.EDGES[index]
		local from, to = StromData.BY_ID[ids[1]], StromData.BY_ID[ids[2]]
		local holder = new("Frame", { Name = "Vetev", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Visible = false }, edgeLayer)
		table.insert(view.edges, { from = from, to = to, holder = holder, points = StromData.curve(from, to), core = {}, glow = {}, growth = nil, color = to.color, state = "", shown = false })
	end

	-- "next" = slabá stopa k tomu, co je na řadě. "lit" = koupeno, větví teče světlo. S animated teče od koupeného konce k novému.
	local function paintEdge(edge: EdgeView, index: number, animated: boolean, reversed: boolean)
		if edge.state == "dark" then
			for _, frame in edge.core do
				frame.Visible = false
			end
			return
		end
		local lit = edge.state == "lit"
		local color, clear = if lit then edge.color:Lerp(WHITE, 0.4) else edge.color, if lit then 0 else 0.72
		local count = #edge.points - 1
		for step = 1, count do
			local core = edge.core[step]
			if not core then
				core = segment(edge.holder, edge.points[step], edge.points[step + 1], 6, 4, color, clear, 2)
				edge.core[step] = core
			end
			core.Visible = true
			if lit and not edge.glow[step] then
				edge.glow[step] = segment(edge.holder, edge.points[step], edge.points[step + 1], 20, 0, edge.color, 0.78, 1)
			end
			if lit and animated then
				local glow = edge.glow[step]
				glow.BackgroundTransparency = 1
				task.delay((if reversed then count - step else step - 1) * 0.045, function()
					tween(core, 0.12, { BackgroundColor3 = color, BackgroundTransparency = clear })
					tween(glow, 0.3, { BackgroundTransparency = 0.78 })
				end)
			else
				core.BackgroundColor3, core.BackgroundTransparency = color, clear
			end
		end
		if lit and not edge.growth and edge.to.position.Y < 0 and edge.from.id ~= "start" then
			edge.growth = grow(edge.points[count // 2 + 1], 215, index, animated)
		end
	end

	-- Uzly -----------------------------------------------------------------------------------
	local function buildNode(node: StromData.Node)
		local size = StromData.SIZES[node.size]
		local big = node.size >= 3 or node.size == 0
		local place = UDim2.fromOffset(node.position.X, node.position.Y)
		local button = new("TextButton", {
			Name = node.id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = place,
			Size = UDim2.fromOffset(size, size),
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Text = "",
			Visible = false,
		}, nodeLayer)
		round(button, UDim.new(1, 0))
		local scale = new("UIScale", {}, button)
		local halo = part(nodeLayer, "zare", place, size * 2, 0, node.color)
		halo.Visible = false
		local board, inner, rim = Vzhled.badge(button, size, big)
		local price = new("TextLabel", {
			Name = "Cena",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 3),
			Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = INK,
			BackgroundTransparency = 0.08,
			FontFace = FONT,
			Text = `{node.price} PT`,
			TextSize = 17,
			TextColor3 = CREAM,
			ZIndex = 6,
			Visible = false,
		}, button)
		new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, price)
		round(price, UDim.new(0, 6))
		local name = new("TextLabel", {
			Name = "Jmeno",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 16),
			Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = INK,
			BackgroundTransparency = 0.35,
			FontFace = FONT,
			Text = node.name,
			TextSize = if node.size >= 3 then 20 else 18,
			TextColor3 = CREAM,
			ZIndex = 5,
			Visible = false,
		}, button)
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, name)
		round(name, UDim.new(0, 6))
		view.nodes[node.id] = {
			node = node,
			button = button,
			scale = scale,
			rest = 1,
			halo = halo,
			board = board,
			inner = inner,
			rim = rim,
			icon = Vzhled.icon(button, node.icon, node.name, size * 0.8, node.color),
			price = price,
			name = name,
			growth = nil,
			state = "",
			shown = false,
		}
	end

	-- Postaví dalších amount kousků, vrátí true, když je hotovo.
	local nextEdge, nextNode = 1, 1
	function view.build(amount: number): boolean
		for _ = 1, amount do
			if nextNode <= #StromData.NODES then
				buildNode(StromData.NODES[nextNode])
				nextNode += 1
			elseif nextEdge <= #StromData.EDGES then
				buildEdge(nextEdge)
				nextEdge += 1
			else
				view.built = true
				return true
			end
		end
		return false
	end

	-- Stavy: "owned", "buy" (jde koupit), "poor" (chybí body), "work" (ještě není odpracovaný úkol), "level" (je na řadě, ale chybí level) a "locked"
	local RIM = { poor = Color3.fromRGB(150, 140, 126), work = Color3.fromRGB(150, 140, 126), level = Color3.fromRGB(112, 110, 108), locked = Color3.fromRGB(74, 74, 76) }
	local ICON = { owned = WHITE, buy = WHITE, poor = Color3.fromRGB(176, 172, 166), work = Color3.fromRGB(176, 172, 166), level = Color3.fromRGB(110, 110, 112), locked = Color3.fromRGB(58, 58, 62) }
	local PRICE = { buy = GOLD, work = Color3.fromRGB(226, 164, 106) }
	local function paintNode(item: NodeView, state: string, animated: boolean)
		if item.state == state then
			return
		end
		local before = item.state
		item.state = state
		local node = item.node
		local owned, buy = state == "owned", state == "buy"
		item.rest = if state == "locked" and node.size < 3 then 0.8 else 1
		if before == "locked" then
			tween(item.scale, 0.4, { Scale = item.rest }, Enum.EasingStyle.Back)
		else
			item.scale.Scale = item.rest
		end
		item.rim.ImageColor3 = if owned then node.color:Lerp(WHITE, 0.3) elseif buy then GOLD else RIM[state]
		item.board.ImageColor3 = if state == "locked" then Color3.fromRGB(150, 150, 154) else WHITE
		item.inner.ImageColor3 = if owned then node.color:Lerp(WHITE, 0.2) else GOLD
		item.inner.ImageTransparency = if owned then 0.25 elseif buy then 0.55 else 1
		if item.icon:IsA("ImageLabel") then
			item.icon.ImageColor3 = ICON[state] -- zamčená ikona je jen tmavý stín
		else
			local letter = item.icon :: TextLabel
			letter.TextTransparency = if owned or buy then 0 elseif state == "locked" then 0.6 else 0.25
			letter.BackgroundTransparency = letter.TextTransparency
		end
		item.price.TextColor3 = PRICE[state] or Color3.fromRGB(170, 164, 154)
		item.price.Text = if state == "level" or state == "locked" then `LEVEL {node.level}` else `{node.price} PT`
		local size = StromData.SIZES[node.size]
		item.halo.ImageColor3 = if buy then GOLD else node.color
		item.halo.ImageTransparency = if buy then 0.4 else 0.55
		item.halo.Size = UDim2.fromOffset(size * 2, size * 2)
		item.name.TextTransparency = if state == "locked" then 0.45 elseif state == "level" then 0.25 else 0
		item.name.Position = UDim2.new(0.5, 0, 1, if owned then 8 else 16) -- pod cenou, nebo hned pod odznakem
		if owned and node.id ~= "start" and not item.growth then
			item.growth = grow(node.position, if node.size >= 3 then 400 else 290, node.index, animated)
		end
		item.shown = false -- viditelnost se přepočítá
		item.button.Visible, item.halo.Visible = false, false
	end

	-- Přebarví strom. states: id -> stav. animated = uzel, ke kterému právě teče světlo.
	function view.paint(states: { [string]: string }, animated: string?)
		for id, item in view.nodes do
			paintNode(item, states[id], animated == id)
		end
		for index, edge in view.edges do
			local a, b = states[edge.from.id], states[edge.to.id]
			local state = if a == "owned" and b == "owned" then "lit" elseif a == "owned" or b == "owned" then "next" else "dark"
			if edge.state ~= state then
				edge.state = state
				paintEdge(edge, index, animated == edge.from.id or animated == edge.to.id, animated == edge.from.id)
			end
		end
		view.applyCamera()
	end

	-- Kamera ----------------------------------------------------------------------------------
	local detail = -1
	function view.applyCamera()
		local screen = gui.AbsoluteSize
		if screen.X < 1 then
			screen = Vector2.new(1280, 720)
		end
		local zoom, pan = view.zoom, view.pan
		canvasScale.Scale = zoom
		canvas.Position = UDim2.new(0.5, -pan.X * zoom, 0.5, -pan.Y * zoom)
		-- Místo stromu, které je vidět. Všechno ostatní je vypnuté.
		local half = screen / 2 / zoom
		local newDetail = if zoom >= 0.66 then 2 elseif zoom >= 0.52 then 1 else 0
		local changedDetail = newDetail ~= detail
		detail = newDetail
		for _, item in view.nodes do
			local offset = item.node.position - pan
			local shown = math.abs(offset.X) < half.X + 130 and math.abs(offset.Y) < half.Y + 130
			if shown ~= item.shown or (shown and changedDetail) then
				item.shown = shown
				local locked = item.state == "locked"
				item.button.Visible = shown
				item.halo.Visible = shown and (item.state == "buy" or item.state == "owned")
				item.price.Visible = shown and item.state ~= "owned" and detail >= (if locked then 2 else 1)
				item.name.Visible = shown and item.node.size > 0 and (detail == 2 or (detail == 1 and not locked))
			end
		end
		for _, edge in view.edges do
			local a, b = edge.from.position - pan, edge.to.position - pan
			local shown = edge.state ~= "dark"
				and math.min(a.X, b.X) < half.X + 80
				and math.max(a.X, b.X) > -half.X - 80
				and math.min(a.Y, b.Y) < half.Y + 80
				and math.max(a.Y, b.Y) > -half.Y - 80
			if shown ~= edge.shown then
				edge.shown = shown
				edge.holder.Visible = shown
			end
		end
		local fade = math.clamp((zoom - 0.6) / 0.25, 0, 0.7)
		for _, title in titles do
			title.text.TextTransparency, title.outline.Transparency = fade, fade
		end
	end

	-- Kolik procent úkolu je hotovo, místo ceny pod uzlem.
	function view.progress(id: string, part: number)
		local item = view.nodes[id]
		if item and item.state == "work" then
			item.price.Text = `{math.floor(part * 100)} %`
		end
	end

	-- Bílý kroužek kolem uzlu, jehož karta je dole.
	local mark = new("Frame", { Name = "Vybrany", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, nodeLayer)
	round(mark, UDim.new(1, 0))
	stroke(mark, 2.5, CREAM)
	function view.mark(node: StromData.Node)
		local size = StromData.SIZES[node.size] * (if node.size >= 3 then 1.42 else 1.2)
		mark.Visible = node.size > 0
		mark.Position = UDim2.fromOffset(node.position.X, node.position.Y)
		mark.Size = UDim2.fromOffset(size * 1.25, size * 1.25)
		tween(mark, 0.25, { Size = UDim2.fromOffset(size, size) })
	end

	-- Každý snímek: uzly, které jdou koupit, dýchají a nad zemí létají světlušky.
	function view.animate(time: number)
		local beat = 0.5 + 0.5 * math.sin(time * 2.6)
		for _, item in view.nodes do
			if item.shown and item.state == "buy" then
				local size = StromData.SIZES[item.node.size] * (1.9 + 0.35 * beat)
				item.halo.Size = UDim2.fromOffset(size, size)
				item.halo.ImageTransparency = 0.5 - 0.3 * beat
			end
		end
		for _, fly in flies do
			local t = time * 0.35 + fly.phase
			fly.image.Position = UDim2.fromOffset(fly.x + math.sin(t) * 90 + math.sin(t * 2.3) * 25, fly.y + math.cos(t * 1.4) * 45)
			fly.image.ImageTransparency = 0.45 + 0.5 * math.sin(time * 1.3 + fly.phase * 3)
		end
	end

	-- Oslavy ------------------------------------------------------------------------------------
	local particles: { Frame } = {}
	for index = 1, PARTICLES do
		particles[index] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, ZIndex = 3 }, effectLayer)
		round(particles[index], UDim.new(if index % 2 == 0 then 1 else 0.25, 0))
	end
	local burst = 0
	local spark = part(effectLayer, "zare", UDim2.new(), 120, 2, Color3.fromRGB(255, 226, 150))
	spark.Visible = false

	-- Kruh, který se od uzlu rozšíří a zmizí.
	function view.wave(position: Vector2, color: Color3, size: number)
		local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(position.X, position.Y), Size = UDim2.fromOffset(size * 0.6, size * 0.6), BackgroundTransparency = 1, ZIndex = 1 }, effectLayer)
		round(ring, UDim.new(1, 0))
		local line = stroke(ring, 6, color)
		tween(ring, 0.6, { Size = UDim2.fromOffset(size * 3, size * 3) })
		tween(line, 0.6, { Transparency = 1, Thickness = 2 })
		task.delay(0.65, ring.Destroy, ring)
	end

	-- Uzel poskočí, vylétne z něj hlína a mince.
	function view.pop(node: StromData.Node)
		local item = view.nodes[node.id]
		local size = StromData.SIZES[node.size]
		item.scale.Scale = 0.7
		tween(item.scale, 0.4, { Scale = item.rest }, Enum.EasingStyle.Back)
		view.wave(node.position, node.color, size)
		burst += 1
		local mine = burst
		local count = if node.size >= 3 then PARTICLES else 14
		for index = 1, count do
			local dot = particles[index]
			local angle = index / count * math.pi * 2 + math.random() * 0.4
			local reach = size * (0.9 + math.random() * (if node.size >= 3 then 1.7 else 0.9))
			local start = 5 + math.random() * 9
			dot.Position = UDim2.fromOffset(node.position.X, node.position.Y)
			dot.Size = UDim2.fromOffset(start, start)
			dot.Rotation = math.random(0, 90)
			dot.BackgroundTransparency = 0
			dot.BackgroundColor3 = if index % 3 == 0 then GOLD elseif index % 3 == 1 then node.color else Color3.fromRGB(110, 84, 60)
			dot.Visible = true
			tween(dot, 0.6 + math.random() * 0.3, {
				Position = UDim2.fromOffset(node.position.X + math.cos(angle) * reach, node.position.Y + math.sin(angle) * reach + 30),
				BackgroundTransparency = 1,
				Rotation = dot.Rotation + 180,
			})
		end
		task.delay(1, function()
			if burst == mine then
				for _, dot in particles do
					dot.Visible = false
				end
			end
		end)
	end

	-- Jiskra proběhne koupenou větví od STARTu až k uzlu.
	function view.runSpark(path: { StromData.Node }, time: number)
		if #path < 2 then
			return
		end
		-- body všech křivek cestou, každý druhý stačí
		local points = {}
		for index = 1, #path - 1 do
			local a, b = path[index], path[index + 1]
			local forward = true
			for _, edge in view.edges do
				if (edge.from == a and edge.to == b) or (edge.from == b and edge.to == a) then
					forward = edge.from == a
					for step = 1, #edge.points, 2 do
						table.insert(points, edge.points[if forward then step else #edge.points + 1 - step])
					end
					break
				end
			end
		end
		if #points == 0 then
			return
		end
		spark.Visible = true
		local step = time / #points
		for index, point in points do
			local position = UDim2.fromOffset(point.X, point.Y)
			if index == 1 then
				spark.Position = position
			else
				tween(spark, step, { Position = position }, Enum.EasingStyle.Linear)
				task.wait(step)
			end
		end
		spark.Visible = false
	end

	-- Krátce zatřese uzlem, který koupit nejde.
	function view.shake(id: string)
		local item = view.nodes[id]
		if not item then
			return
		end
		for index = 1, 5 do
			item.button.Rotation = if index % 2 == 0 then 5 else -5
			task.wait(0.045)
		end
		item.button.Rotation = 0
	end

	return view
end

-- 12500 -> 12.5K, aby se cena vešla do pilulky
function Vzhled.number(value: number): string
	if value >= 1000000 then
		return (string.gsub(string.format("%.1f", math.floor(value / 100000) / 10), "%.0$", "")) .. "M"
	elseif value >= 10000 then
		return (string.gsub(string.format("%.1f", math.floor(value / 100) / 10), "%.0$", "")) .. "K"
	end
	return tostring(math.floor(value))
end

return Vzhled
