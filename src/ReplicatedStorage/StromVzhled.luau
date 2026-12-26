-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Jak strom vylepšení vypadá: pozadí, větve, uzly a oslavy. O nákupech a ovládání rozhoduje StromClient.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local StromData = require(ReplicatedStorage:WaitForChild("StromData"))
local Ikony = require(ReplicatedStorage:WaitForChild("Ikony"))

local Vzhled = {}

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, CREAM = Color3.fromRGB(38, 25, 20), Color3.fromRGB(250, 241, 220)
local GREEN, GRAY = Color3.fromRGB(104, 196, 84), Color3.fromRGB(128, 112, 104)
local NIGHT = Color3.fromRGB(58, 42, 46) -- barva zamčených věcí
local WHITE = Color3.new(1, 1, 1)
Vzhled.FONT, Vzhled.DARK, Vzhled.CREAM, Vzhled.GREEN, Vzhled.GRAY = FONT, DARK, CREAM, GREEN, GRAY

local SEGMENTS = 4 -- z kolika rovných kousků je větev
local PARTICLES = 26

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

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal):Play()
end
Vzhled.tween = tween

-- Ikona z modulu Ikony. Dokud tam obrázek není, je místo něj barevné kolečko s prvním písmenem jména.
function Vzhled.icon(parent: Instance, id: string, title: string, size: number, color: Color3): GuiObject
	local common: { [string]: any } = {
		Name = "Ikona",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		ZIndex = 3,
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
	halo: Frame,
	outline: UIStroke,
	icon: GuiObject,
	price: TextLabel,
	name: TextLabel,
	state: string,
	shown: boolean,
}
type EdgeView = {
	from: StromData.Node,
	to: StromData.Node,
	holder: Frame,
	points: { Vector2 },
	base: { Frame },
	light: { Frame },
	width: number,
	color: Color3,
	state: string,
	shown: boolean,
}

-- Postaví celý strom do gui. Uzly a větve přibývají po kúvkách přes build(), aby se hra nezasekla.
function Vzhled.create(gui: ScreenGui)
	local view = {
		nodes = {} :: { [string]: NodeView },
		edges = {} :: { EdgeView },
		pan = Vector2.zero, -- který bod stromu je uprostřed obrazovky
		zoom = 0.9,
		built = false,
	}

	-- Pozadí: noční obloha nahoře, hlína s kameny a kořínky dole. Vrstvy se při posouvání hýbou různě rychle.
	local back = new("Frame", { Name = "Pozadi", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Active = true, ClipsDescendants = true }, gui)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 20, 48)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(44, 27, 40)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(52, 33, 26)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 22, 18)),
		}),
	}, back)
	view.back = back
	local random = Random.new(7)
	local layers: { { frame: Frame, speed: number, drift: number } } = {}
	for index, layer in { { speed = 0.06, count = 46, small = 2, big = 5 }, { speed = 0.16, count = 22, small = 7, big = 26 } } do
		local frame = new("Frame", { Name = "Vrstva" .. index, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 520, 1, 520), BackgroundTransparency = 1 }, back)
		if index == 2 then
			-- Kořeny, které se plazí ze stran a zdola a ke konci se ztenčují.
			for root = 1, 9 do
				local fromLeft = root % 2 == 0
				local place = Vector2.new(if fromLeft then random:NextNumber(-60, 120) else 1900 + random:NextNumber(-120, 60), random:NextNumber(330, 1250))
				local heading = if fromLeft then random:NextNumber(-0.5, 0.35) else math.pi + random:NextNumber(-0.35, 0.5)
				local color = Color3.fromRGB(74, 49, 42):Lerp(Color3.fromRGB(56, 38, 38), random:NextNumber())
				for part = 1, 9 do
					local width, length = 32 - part * 3, random:NextNumber(48, 86)
					heading += random:NextNumber(-0.42, 0.42)
					local following = place + Vector2.new(math.cos(heading), math.sin(heading)) * length
					local middle = (place + following) / 2
					local piece = new("Frame", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(middle.X / 1900, middle.Y / 1250),
						Size = UDim2.fromOffset(length + width, width),
						Rotation = math.deg(heading),
						BackgroundColor3 = color,
						BorderSizePixel = 0,
					}, frame)
					round(piece, UDim.new(1, 0))
					place = following
				end
			end
		end
		for _ = 1, layer.count do
			local x, y = random:NextNumber(), random:NextNumber()
			local size = random:NextNumber(layer.small, layer.big)
			local star = index == 1 and y < 0.6
			local dot = new("Frame", {
				Position = UDim2.fromScale(x, y),
				Size = UDim2.fromOffset(size, if star then size else size * random:NextNumber(0.6, 1)),
				Rotation = if star then 0 else random:NextInteger(0, 90),
				BackgroundColor3 = if star then Color3.fromRGB(255, 236, 190) else Color3.fromRGB(110, 76, 56):Lerp(Color3.fromRGB(66, 46, 42), random:NextNumber()),
				BackgroundTransparency = if star then random:NextNumber(0.25, 0.75) else random:NextNumber(0.45, 0.7),
				BorderSizePixel = 0,
			}, frame)
			round(dot, UDim.new(if star then 1 else 0.35, 0))
		end
		table.insert(layers, { frame = frame, speed = layer.speed, drift = index * 9 })
	end

	-- Plátno se stromem. Bod 0,0 je START.
	local canvas = new("Frame", { Name = "Platno", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5) }, gui)
	local canvasScale = new("UIScale", { Scale = 0.9 }, canvas)
	for index = 1, 5 do
		local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(index * 300, index * 300), BackgroundColor3 = Color3.fromRGB(255, 190, 110), BackgroundTransparency = 0.955, BorderSizePixel = 0 }, canvas)
		round(glow, UDim.new(1, 0)) -- teplá záře kolem STARTu
	end
	local edgeLayer = new("Frame", { Name = "Vetve", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 2 }, canvas)
	local nodeLayer = new("Frame", { Name = "Uzly", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 3 }, canvas)
	local effectLayer = new("Frame", { Name = "Efekty", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 4 }, canvas)
	view.canvas, view.nodeLayer = canvas, nodeLayer

	-- Velká jména větví, vidět jsou hlavně při oddálení.
	local titles: { { id: string, text: TextLabel, outline: UIStroke, icon: ImageLabel? } } = {}
	for _, id in StromData.BRANCH_ORDER do
		local branch = StromData.BRANCHES[id]
		local distance = 10.8 * StromData.UNIT
		local direction = math.rad(branch.angle + 12) -- až za velkým uzlem na konci větve
		local text = new("TextLabel", {
			Name = "Jmeno_" .. id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(math.cos(direction) * distance, math.sin(direction) * distance),
			Size = UDim2.fromOffset(420, 130),
			BackgroundTransparency = 1,
			FontFace = FONT,
			Text = branch.name,
			TextSize = 100,
			TextColor3 = branch.color,
		}, effectLayer)
		local icon: ImageLabel? = nil
		if Ikony.has(branch.icon) then
			icon = Vzhled.icon(effectLayer, branch.icon, branch.name, 230, branch.color) :: ImageLabel
			(icon :: ImageLabel).Position = text.Position + UDim2.fromOffset(0, if math.sin(direction) > 0 then 130 else -130) -- vždycky směrem ven ze stromu
		end
		table.insert(titles, { id = id, text = text, outline = stroke(text, 7, DARK, 100), icon = icon })
	end

	-- Větve --------------------------------------------------------------------------------
	local function segment(parent: Instance, a: Vector2, b: Vector2, width: number, color: Color3, layer: number): Frame
		local delta, middle = b - a, (a + b) / 2
		local frame = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(middle.X, middle.Y),
			Size = UDim2.fromOffset(delta.Magnitude + width * 0.8, width),
			Rotation = math.deg(math.atan2(delta.Y, delta.X)),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = layer,
		}, parent)
		round(frame, UDim.new(1, 0))
		return frame
	end

	local function buildEdge(index: number)
		local ids = StromData.EDGES[index]
		local from, to = StromData.BY_ID[ids[1]], StromData.BY_ID[ids[2]]
		local a, b = from.position, to.position
		local delta = b - a
		-- Lehký oblouk, pořád stejný pro stejnou větev.
		local bend = ((index * 37) % 11 - 5) / 5 * 0.1
		local control = (a + b) / 2 + Vector2.new(-delta.Y, delta.X) * bend
		local width = math.clamp(30 - (to.position.Magnitude / StromData.UNIT) * 1.7, 13, 28)
		local holder = new("Frame", { Name = "Vetev", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Visible = false }, edgeLayer)
		local points = {}
		for step = 0, SEGMENTS do
			local t = step / SEGMENTS
			table.insert(points, a * (1 - t) ^ 2 + control * 2 * t * (1 - t) + b * t ^ 2)
		end
		local base = {}
		for step = 1, SEGMENTS do
			segment(holder, points[step], points[step + 1], width + 8, DARK, 1)
			table.insert(base, segment(holder, points[step], points[step + 1], width, NIGHT, 2))
		end
		table.insert(view.edges, { from = from, to = to, holder = holder, points = points, base = base, light = {}, width = width, color = to.color, state = "", shown = false })
	end

	-- Rozžehne větev. S animated teče světlo od koupeného konce k novému.
	local function lightEdge(edge: EdgeView, animated: boolean, reversed: boolean?)
		if #edge.light > 0 then
			return
		end
		for step = 1, SEGMENTS do
			local inner = segment(edge.holder, edge.points[step], edge.points[step + 1], edge.width * 0.42, edge.color:Lerp(WHITE, 0.72), 4)
			edge.light[step] = inner
			if animated then
				local order = if reversed then SEGMENTS - step else step - 1
				inner.BackgroundTransparency = 1
				local part = edge.base[step]
				task.delay(order * 0.07, function()
					tween(inner, 0.1, { BackgroundTransparency = 0 })
					tween(part, 0.12, { BackgroundColor3 = edge.color })
				end)
			else
				edge.base[step].BackgroundColor3 = edge.color
			end
		end
	end

	-- Uzly -----------------------------------------------------------------------------------
	local function buildNode(node: StromData.Node)
		local size = StromData.SIZES[node.size]
		local button = new("TextButton", {
			Name = node.id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(node.position.X, node.position.Y),
			Size = UDim2.fromOffset(size, size),
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			Visible = false,
		}, nodeLayer)
		round(button, UDim.new(1, 0))
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(176, 160, 160)) }, button)
		local outline = stroke(button, if node.size >= 3 then 8 else 6, DARK, size)
		local scale = new("UIScale", {}, button)
		local halo = new("Frame", {
			Name = "Zare",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(node.position.X, node.position.Y),
			Size = UDim2.fromOffset(size * 1.4, size * 1.4),
			BackgroundColor3 = node.color,
			BackgroundTransparency = 0.75,
			BorderSizePixel = 0,
			ZIndex = 0,
			Visible = false,
		}, nodeLayer)
		round(halo, UDim.new(1, 0))
		-- světlý kruh uvnitř, aby odznak vypadal jako z hry a ne jako puntik
		local face = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48),
			Size = UDim2.fromScale(0.8, 0.8),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.78,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, button)
		round(face, UDim.new(1, 0))
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.85) }, face) -- lesk shora, dole se ztrácí
		local price = new("TextLabel", {
			Name = "Cena",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 2),
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = GREEN,
			FontFace = FONT,
			Text = `{node.price} PT`,
			TextSize = 21,
			TextColor3 = WHITE,
			ZIndex = 5,
			Visible = false,
		}, button)
		new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, price)
		round(price, UDim.new(1, 0))
		stroke(price, 1.5, DARK, 21) -- obrys písmen, pilulku olemuje její vlastní barva
		local name = new("TextLabel", {
			Name = "Jmeno",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 17),
			Size = UDim2.fromOffset(190, 24),
			BackgroundTransparency = 1,
			FontFace = FONT,
			Text = node.name,
			TextSize = if node.size >= 3 then 23 elseif node.size == 2 then 19 else 16,
			TextColor3 = CREAM,
			ZIndex = 5,
			Visible = false,
		}, button)
		stroke(name, 3, DARK, name.TextSize)
		view.nodes[node.id] = {
			node = node,
			button = button,
			scale = scale,
			halo = halo,
			outline = outline,
			icon = Vzhled.icon(button, node.icon, node.name, size, node.color),
			price = price,
			name = name,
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

	-- Stavy: "owned", "buy" (jde koupit), "poor" (chybí body), "level" (je na řadě, ale chybí level) a "locked"
	local function paintNode(item: NodeView, state: string)
		if item.state == state then
			return
		end
		if item.state == "locked" then
			item.scale.Scale = 0.2 -- nový uzel na stromu vyroste
			tween(item.scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		item.state = state
		local color = item.node.color
		local owned, buy, poor = state == "owned", state == "buy", state == "poor"
		item.button.BackgroundColor3 = if owned then color elseif buy then color:Lerp(DARK, 0.12) elseif poor then color:Lerp(NIGHT, 0.5) else color:Lerp(NIGHT, 0.82)
		item.outline.Color = if owned then CREAM elseif buy then GREEN else DARK
		if item.icon:IsA("ImageLabel") then
			-- Zamčená ikona je tmavý stín, na kterou jen chybí peníze, je trochu ztlumená.
			item.icon.ImageColor3 = if owned or buy then WHITE elseif poor then Color3.fromRGB(190, 184, 184) else Color3.fromRGB(112, 104, 110)
		else
			local letter = item.icon :: TextLabel
			letter.TextTransparency = if owned or buy then 0 elseif poor then 0.15 else 0.5
			letter.BackgroundTransparency = letter.TextTransparency
		end
		item.price.BackgroundColor3 = if buy then GREEN else GRAY
		item.price.Text = if state == "level" then `LEVEL {item.node.level}` else `{item.node.price} PT`
		item.halo.Visible = buy or (owned and item.node.size >= 2)
		item.halo.Size = UDim2.fromOffset(StromData.SIZES[item.node.size] * 1.4, StromData.SIZES[item.node.size] * 1.4)
		item.halo.BackgroundTransparency = 0.78
		item.name.TextTransparency = if state == "locked" or state == "level" then 0.35 else 0
		item.name.Position = UDim2.new(0.5, 0, 1, if buy or poor or state == "level" then 17 else 8) -- pod cenou, nebo hned pod odznakem
		item.shown = false -- viditelnost se přepočítá
		item.button.Visible = false
	end

	-- Strom roste s hráčem: zamčené uzly a větve k nim nejsou vidět, dokud na ně nepřijde řada.
	-- Přebarví strom. states: id -> stav. animated = uzel, ke kterému právě teče světlo.
	function view.paint(states: { [string]: string }, animated: string?)
		for id, item in view.nodes do
			paintNode(item, states[id])
		end
		for _, edge in view.edges do
			local a, b = states[edge.from.id], states[edge.to.id]
			local state = if a == "owned" and b == "owned" then "lit" elseif a == "owned" or b == "owned" then "next" else "dark"
			if edge.state ~= state then
				edge.state = state
				edge.shown = false
				edge.holder.Visible = false
				if state == "lit" then
					lightEdge(edge, animated == edge.from.id or animated == edge.to.id, animated == edge.from.id)
				else
					for _, part in edge.base do
						part.BackgroundColor3 = edge.color:Lerp(NIGHT, if state == "next" then 0.5 else 0.82)
					end
				end
			end
		end
		for _, title in titles do
			local grown = states[title.id .. "_t4"] ~= "locked"
			title.text.Visible = grown
			if title.icon then
				title.icon.Visible = grown
			end
		end
		view.applyCamera()
	end

	-- Kamera ----------------------------------------------------------------------------------
	local detail = 0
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
		local newDetail = if zoom >= 0.72 then 2 elseif zoom >= 0.42 then 1 else 0
		local changedDetail = newDetail ~= detail
		detail = newDetail
		for _, item in view.nodes do
			local offset = item.node.position - pan
			local shown = item.state ~= "locked" and math.abs(offset.X) < half.X + 110 and math.abs(offset.Y) < half.Y + 110
			if shown ~= item.shown or (shown and changedDetail) then
				item.shown = shown
				item.button.Visible = shown
				item.halo.Visible = shown and (item.state == "buy" or (item.state == "owned" and item.node.size >= 2))
				item.price.Visible = shown and detail >= 1 and (item.state == "buy" or item.state == "poor" or item.state == "level")
				item.name.Visible = shown and (detail == 2 or (detail == 1 and item.node.size >= 2))
			end
		end
		for _, edge in view.edges do
			local a, b = edge.from.position - pan, edge.to.position - pan
			local shown = edge.state ~= "dark"
				and math.min(a.X, b.X) < half.X + 40
				and math.max(a.X, b.X) > -half.X - 40
				and math.min(a.Y, b.Y) < half.Y + 40
				and math.max(a.Y, b.Y) > -half.Y - 40
			if shown ~= edge.shown then
				edge.shown = shown
				edge.holder.Visible = shown
			end
		end
		local fade = math.clamp((zoom - 0.4) / 0.25, 0, 0.75)
		for _, title in titles do
			title.text.TextTransparency, title.outline.Transparency = fade, fade
			if title.icon then
				title.icon.ImageTransparency = fade
			end
		end
	end

	-- Každý snímek: pozadí pluje a uzly, které jdou koupit, dubá.
	function view.animate(time: number)
		for _, layer in layers do
			local x = math.clamp(-view.pan.X * view.zoom * layer.speed, -200, 200) + math.sin(time * 0.13) * layer.drift
			local y = math.clamp(-view.pan.Y * view.zoom * layer.speed, -200, 200) + math.cos(time * 0.1) * layer.drift
			layer.frame.Position = UDim2.new(0.5, x, 0.5, y)
		end
		local beat = 0.5 + 0.5 * math.sin(time * 4)
		for _, item in view.nodes do
			if item.shown and item.state == "buy" then
				local size = StromData.SIZES[item.node.size] * (1.28 + 0.24 * beat)
				item.halo.Size = UDim2.fromOffset(size, size)
				item.halo.BackgroundTransparency = 0.55 + 0.25 * beat
			end
		end
	end

	-- Oslavy ------------------------------------------------------------------------------------
	local particles: { Frame } = {}
	for index = 1, PARTICLES do
		particles[index] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, ZIndex = 3 }, effectLayer)
		round(particles[index], UDim.new(if index % 2 == 0 then 1 else 0.25, 0))
	end
	local burst = 0
	local spark = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 2 }, effectLayer)
	round(spark, UDim.new(1, 0))
	stroke(spark, 10, Color3.fromRGB(255, 220, 120), 34).Transparency = 0.45

	-- Kruh, který se od uzlu rozšíří a zmizí.
	function view.wave(position: Vector2, color: Color3, size: number)
		local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(position.X, position.Y), Size = UDim2.fromOffset(size * 0.6, size * 0.6), BackgroundTransparency = 1, ZIndex = 1 }, effectLayer)
		round(ring, UDim.new(1, 0))
		local line = stroke(ring, 14, color)
		tween(ring, 0.6, { Size = UDim2.fromOffset(size * 3, size * 3) })
		tween(line, 0.6, { Transparency = 1, Thickness = 2 })
		task.delay(0.65, ring.Destroy, ring)
	end

	-- Uzel poskočí, vylétne z něj hlína a mince.
	function view.pop(node: StromData.Node)
		local item = view.nodes[node.id]
		local size = StromData.SIZES[node.size]
		item.scale.Scale = 0.55
		tween(item.scale, 0.55, { Scale = 1 }, Enum.EasingStyle.Elastic)
		view.wave(node.position, node.color, size)
		burst += 1
		local mine = burst
		local count = if node.size >= 3 then PARTICLES else 14
		for index = 1, count do
			local dot = particles[index]
			local angle = index / count * math.pi * 2 + math.random() * 0.4
			local reach = size * (0.9 + math.random() * (if node.size >= 3 then 1.7 else 0.9))
			local start = 8 + math.random() * 16
			dot.Position = UDim2.fromOffset(node.position.X, node.position.Y)
			dot.Size = UDim2.fromOffset(start, start)
			dot.Rotation = math.random(0, 90)
			dot.BackgroundTransparency = 0
			dot.BackgroundColor3 = if index % 3 == 0 then Color3.fromRGB(255, 208, 60) elseif index % 3 == 1 then node.color else Color3.fromRGB(176, 116, 62)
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
		spark.Visible = true
		local step = time / (#path - 1)
		for index = 1, #path do
			local position = UDim2.fromOffset(path[index].position.X, path[index].position.Y)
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
			item.button.Rotation = if index % 2 == 0 then 9 else -9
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
