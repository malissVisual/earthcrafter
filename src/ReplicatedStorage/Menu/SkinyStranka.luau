-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Dvě stránky v okně menu. kit.shop = true: SKIN SHOP, kde se kupuje, otevírá se jen u stánku SHOP v lobby (přání majitele).
-- kit.shop = false: MY SKINS, tlačítko na obrazovce, kde se koupené skiny nasazují. Volá je MenuClient a půjčuje jim stavební kousky (kit).
-- Co má hráč koupené a nasazené, řídí SkinyServer, tady se jen ukazují atributy a otevírá nákup.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local module = ReplicatedStorage:WaitForChild("Skiny")
local Skiny = require(module)
local Oblek = require(ReplicatedStorage:WaitForChild("Stavar"):WaitForChild("Oblek"))
local request = module:WaitForChild("SkinyAkce") :: RemoteFunction

local ROBUX = utf8.char(0xE002)
local GREEN, ORANGE, GREY = Color3.fromRGB(104, 196, 84), Color3.fromRGB(255, 184, 64), Color3.fromRGB(160, 148, 130)
local SAND, CREAM, DARK, BROWN = Color3.fromRGB(232, 214, 178), Color3.fromRGB(250, 241, 220), Color3.fromRGB(52, 36, 26), Color3.fromRGB(130, 88, 54)
local OWNED = Color3.fromRGB(190, 226, 170)
local WHITE = Color3.new(1, 1, 1)
local SHOP_STALL = Vector3.new(542.7, 4, -17.7) -- před stánkem SHOP v lobby
local SHOP_REACH = 14 -- z jaké dálky je vidět tlačítko OPEN SHOP

-- Modely na ukázku ---------------------------------------------------------------------
local body: Model? = nil -- postava hráče v základním postoji
-- Složí postavu podle kloubů. Nová postava mimo hru je nemá srovnané a hlava by byla zapadlá v hrudníku.
local function assemble(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local parts = {}
	for _, item in model:GetChildren() do
		local part = if item:IsA("Accessory") then item:FindFirstChild("Handle") else item
		if part and part:IsA("BasePart") and part ~= root then
			table.insert(parts, part)
		end
	end
	local placed = { root }
	local index = 1
	while placed[index] do
		local base = placed[index]
		for place = #parts, 1, -1 do
			local part = parts[place]
			for _, joint in base:GetChildren() do
				local other = if joint:IsA("Attachment") then part:FindFirstChild(joint.Name) else nil
				if other and other:IsA("Attachment") then
					part.CFrame = base.CFrame * joint.CFrame * other.CFrame:Inverse()
					table.insert(placed, part)
					table.remove(parts, place)
					break
				end
			end
		end
		index += 1
	end
end

local function playerBody(): Model?
	if body then
		return body
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return nil
	end
	local ok, made = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(humanoid:GetAppliedDescription(), Enum.HumanoidRigType.R15)
	end)
	if ok and made then
		for _, item in made:GetDescendants() do
			if item:IsA("LuaSourceContainer") then
				item:Destroy()
			end
		end
		for _, part in made:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		assemble(made)
		body = made
	else
		warn("SkinyStranka: postava na ukázku se nepovedla:", made)
	end
	return body
end

-- Model skinu natočený předkem ke kameře.
local function newModel(kind: string, style: string): Model?
	local model: Model
	local turn = CFrame.identity
	if kind == "pracovnik" then
		local source = playerBody()
		if not source then
			return nil
		end
		model = source:Clone()
		Oblek.wear(model, 1, style)
		Oblek.forget(model)
		turn = CFrame.Angles(0, math.pi, 0)
	else
		model = Instance.new("Model")
		for _, part in ReplicatedStorage:WaitForChild("Nastroje"):WaitForChild(kind):GetChildren() do
			part:Clone().Parent = model
		end
		Skiny.dress(model, kind, style, CFrame.identity)
		-- nástroj leží podél osy Z: postaví se kovem nahoru, krumpáč se ještě otočí na šířku
		turn = CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, if kind == "krumpac" then math.rad(90) else 0)
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.PrimaryPart = nil
	model.WorldPivot = CFrame.identity
	model:PivotTo(turn)
	return model
end

-- Střed a velikost modelu podél os světa (GetExtentsSize měří podle natočení modelu).
local function bounds(model: Model): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local frame, half = part.CFrame, part.Size / 2
			local x, y, z = frame.XVector * half.X, frame.YVector * half.Y, frame.ZVector * half.Z
			local reach = x:Abs() + y:Abs() + z:Abs()
			low, high = low:Min(frame.Position - reach), high:Max(frame.Position + reach)
		end
	end
	return (low + high) / 2, high - low
end

local function viewport(parent: Instance, position: UDim2, size: UDim2): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Position, frame.Size = position, size
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(170, 170, 176)
	frame.LightColor = Color3.fromRGB(255, 248, 236)
	frame.LightDirection = Vector3.new(-0.5, -0.8, -1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

-- Vloží model a odsune kameru tak, aby se vešel celý. lean = náklon nástroje do strany, closeUp = jen hlava a hrudník.
local function show(frame: ViewportFrame, model: Model, lean: number, closeUp: boolean?)
	local old = frame:FindFirstChildOfClass("Model")
	if old then
		old:Destroy()
	end
	model:PivotTo(CFrame.Angles(0, 0, lean) * model:GetPivot())
	local center, size = bounds(model)
	model.WorldPivot = CFrame.new(center)
	model:PivotTo(CFrame.identity)
	model.Parent = frame
	local aspect = frame.Size.X.Offset / frame.Size.Y.Offset
	local half = if closeUp then size.Y * 0.33 else math.max(size.Y, size.X / aspect) / 2 * 1.03
	local height = if closeUp then size.Y / 2 - half * 0.95 else 0
	frame.CurrentCamera.CFrame = CFrame.new(0, height, half / math.tan(math.rad(10)) + size.Z / 2)
end

local Zem = require(script.Parent:WaitForChild("Zem")) :: any -- společný vzhled UI

return function(kit: any)
	local page: Frame = kit.page
	local kindNow = "lopata"
	local styleNow: string? = nil -- nil = v téhle záložce hráč nic nemá
	local offered = table.clone(Skiny.ORDER)
	if kit.shop then
		table.move(Skiny.SOON, 1, #Skiny.SOON, #offered + 1, offered)
	end
	local prices: { [string]: number } = {}
	local forSale: { [string]: boolean } = {} -- propustky, které mají na webu zapnutý prodej
	local tabs, groups, cards = {}, {}, {}

	local function priceOf(kind: string, style: string): number
		return prices[`{kind}_{style}`] or Skiny.KIND[kind].price
	end
	local function owns(kind: string, style: string): boolean
		return player:GetAttribute(`SkinMa_{kind}_{style}`) == true
	end

	-- Co se ukáže po otevření záložky.
	local function firstOf(kind: string): string?
		local worn = player:GetAttribute("Skin_" .. kind)
		if worn or kit.shop then
			return worn or offered[1]
		end
		for _, style in offered do
			if owns(kind, style) then
				return style
			end
		end
		return nil
	end

	-- Vlevo velká ukázka, vpravo karty
	local panel = kit.box(page, UDim2.fromOffset(2, 46), UDim2.fromOffset(196, 312), SAND, 2, 14)
	Zem.slab(panel)
	local stage = kit.box(panel, UDim2.fromOffset(8, 8), UDim2.fromOffset(180, 200), CREAM, 0, 10)
	local big = viewport(stage, UDim2.new(), UDim2.fromOffset(180, 200))
	local title = kit.label(panel, UDim2.fromOffset(4, 211), UDim2.fromOffset(188, 32), 20, DARK, "")
	title.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 21
	cap.Parent = title
	local action = kit.button(panel, UDim2.fromOffset(12, 248), UDim2.fromOffset(172, 50), GREEN, 24, "")

	local function draw()
		for kind, tab in tabs do
			tab.BackgroundColor3 = if kind == kindNow then ORANGE else SAND
			groups[kind].Visible = kind == kindNow
			local count = 0
			for _, style in offered do
				local card = cards[`{kind}_{style}`].button
				card.Visible = kit.shop or owns(kind, style)
				if card.Visible then
					card.Position = UDim2.fromOffset(56 + count % 3 * 108, 75 + count // 3 * 147)
					count += 1
				end
			end
			groups[kind].CanvasSize = UDim2.fromOffset(0, math.ceil(count / 3) * 147 + 4)
			groups[kind].Prazdno.Visible = count == 0
		end
		for _, card in cards do
			local kind, style = card.kind, card.style
			local mine, worn = owns(kind, style), player:GetAttribute("Skin_" .. kind) == style
			local soon = table.find(Skiny.SOON, style) ~= nil
			card.button.BackgroundColor3 = if worn then GREEN elseif mine then OWNED elseif soon then GREY else SAND
			card.edge.Color = if kind == kindNow and style == styleNow then ORANGE else DARK
			card.edge.Thickness = 4
			card.edge.Enabled = kind == kindNow and style == styleNow -- obrys má jen vybraná karta
			card.tag.Text = if worn then "EQUIPPED" elseif mine then "OWNED" elseif soon then "SOON" else `{ROBUX} {priceOf(kind, style)}`
		end
		panel.Visible = styleNow ~= nil
		if not styleNow then
			return
		end
		title.Text = `{Skiny.STYLES[styleNow].name:upper()} {Skiny.KIND[kindNow].name:upper()}`
		local mine, worn = owns(kindNow, styleNow), player:GetAttribute("Skin_" .. kindNow) == styleNow
		local onSale = forSale[`{kindNow}_{styleNow}`] == true
		action.Text = if worn then "TAKE OFF" elseif mine then "EQUIP" elseif onSale then `BUY  {ROBUX} {priceOf(kindNow, styleNow)}` else "COMING SOON"
		action.BackgroundColor3 = if worn then ORANGE elseif mine or onSale then GREEN else GREY
	end

	local shown = "" -- co je na velké ukázce
	local turning: Model? = nil
	local rest = CFrame.identity
	local function showBig()
		if not styleNow then
			return
		end
		local id = `{kindNow}_{styleNow}`
		if shown == id then
			return
		end
		shown = id
		local model = newModel(kindNow, styleNow)
		if shown ~= id then -- mezitím si hráč vybral jiný
			if model then
				model:Destroy()
			end
			return
		elseif not model then
			shown = ""
			return
		end
		show(big, model, 0)
		turning, rest = model, model:GetPivot()
	end

	local built: { [string]: boolean } = {}
	local function buildCards(kind: string)
		if built[kind] then
			return
		end
		built[kind] = true
		for _, style in offered do
			if not (kit.shop or owns(kind, style)) or cards[`{kind}_{style}`].view:FindFirstChildOfClass("Model") then
				continue
			end
			local model = newModel(kind, style)
			if not model then
				built[kind] = nil
				return
			end
			show(cards[`{kind}_{style}`].view, model, if kind == "pracovnik" then 0 else math.rad(-28), kind == "pracovnik")
			task.wait() -- víc pracovníků najednou by hru seklo
		end
		if not kit.shop then
			built[kind] = nil -- časem může přibýt další
		end
	end

	local function choose(kind: string, style: string?)
		kindNow, styleNow = kind, style
		draw()
		task.spawn(showBig)
		task.spawn(buildCards, kind)
	end

	for index, kind in Skiny.KINDS do
		local tab = kit.button(page, UDim2.fromOffset(2 + (index - 1) * 180, 0), UDim2.fromOffset(172, 38), SAND, 20, Skiny.KIND[kind].tab)
		tab.Activated:Connect(function()
			if kindNow ~= kind then
				choose(kind, firstOf(kind))
			end
		end)
		tabs[kind] = tab
		local group = Instance.new("ScrollingFrame")
		group.BorderSizePixel = 0
		group.ScrollBarThickness, group.ScrollBarImageColor3 = 8, BROWN
		group.Name = kind
		group.BackgroundTransparency = 1
		group.Position, group.Size = UDim2.fromOffset(202, 44), UDim2.fromOffset(334, 316)
		local empty = kit.label(group, UDim2.fromOffset(0, 90), UDim2.fromOffset(326, 120), 22, BROWN, `No {Skiny.KIND[kind].name:lower()} skins yet.\nGet one at the SHOP in the lobby!`)
		empty.Name = "Prazdno"
		empty.TextWrapped = true
		group.Parent = page
		groups[kind] = group
		for _, style in offered do
			local card = kit.button(group, UDim2.new(), UDim2.fromOffset(104, 142), SAND, 1, "") -- na místo ji dá draw()
			card.Name = style
			local view = viewport(card, UDim2.fromOffset(2, 3), UDim2.fromOffset(100, 94))
			kit.label(card, UDim2.fromOffset(2, 96), UDim2.fromOffset(100, 18), 17, DARK, Skiny.STYLES[style].name:upper())
			local pill = kit.box(card, UDim2.fromOffset(9, 115), UDim2.fromOffset(86, 21), DARK, 0, 11)
			local tag = kit.label(pill, UDim2.new(), UDim2.fromScale(1, 1), 15, WHITE, "")
			local edge = card:FindFirstChildOfClass("UIStroke")
			card.Activated:Connect(function()
				choose(kind, style)
			end)
			cards[`{kind}_{style}`] = { kind = kind, style = style, button = card, view = view, tag = tag, edge = edge }
		end
	end

	local busy = false
	action.Activated:Connect(function()
		local kind, style = kindNow, styleNow
		if not style then
			return
		end
		if not owns(kind, style) then
			local pass = Skiny.PASSES[`{kind}_{style}`]
			if pass and forSale[`{kind}_{style}`] then
				MarketplaceService:PromptGamePassPurchase(player, pass)
			else
				kit.say("This skin will be on sale soon", false)
			end
			return
		elseif busy then
			return
		end
		busy = true
		local wanted = if player:GetAttribute("Skin_" .. kind) == style then nil else style
		local ok, result = pcall(request.InvokeServer, request, kind, wanted)
		busy = false
		if ok and typeof(result) == "table" then
			kit.say(result.text, result.ok)
		else
			kit.say("Something went wrong, try again", false)
		end
	end)

	player.AttributeChanged:Connect(function(name)
		if name:sub(1, 4) == "Skin" then
			draw()
		end
	end)
	-- Po nákupu přijde hráč o hlášku ze serveru, tak ji řekne tady.
	for _, kind in Skiny.KINDS do
		for _, style in Skiny.ORDER do
			player:GetAttributeChangedSignal(`SkinMa_{kind}_{style}`):Connect(function()
				if page.Visible and owns(kind, style) then
					kit.say(`{Skiny.STYLES[style].name} {Skiny.KIND[kind].name} is yours!`, true)
				end
			end)
		end
	end

	-- Skutečné ceny propustek, až když hráč obchod poprvé otevře.
	local asked = false
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if not page.Visible then
			return
		end
		choose(kindNow, if kit.shop then styleNow or firstOf(kindNow) else firstOf(kindNow))
		if asked or not kit.shop then
			return
		end
		asked = true
		for id, pass in Skiny.PASSES do
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, pass, Enum.InfoType.GamePass)
				if ok then
					prices[id] = info.PriceInRobux
					forSale[id] = info.IsForSale == true
					draw()
				end
			end)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if turning and turning.Parent and kit.isOpen() and page.Visible then
			local t = os.clock()
			local angle = if kindNow == "pracovnik" then t * 0.7 else math.sin(t * 1.1) * 0.75
			turning:PivotTo(CFrame.Angles(0, angle, 0) * rest)
		end
	end)
	draw()
	if not kit.shop then
		return
	end

	-- Stánek SHOP v lobby je jediné místo, kde se shop otevírá.
	local spot = Instance.new("Part")
	spot.Name = "SkinShopMisto"
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
	spot.Transparency, spot.Size, spot.Position = 1, Vector3.one, SHOP_STALL
	spot.Parent = workspace

	local sign = Instance.new("BillboardGui")
	sign.Name = "SkinShopTlacitko"
	sign.Adornee = spot
	sign.Size = UDim2.fromOffset(230, 70)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 1, 0)
	sign.AlwaysOnTop, sign.Active, sign.ResetOnSpawn = false, true, false
	sign.Enabled = false
	local press = kit.button(sign, UDim2.fromOffset(15, 8), UDim2.fromOffset(200, 54), GREEN, 25, "OPEN SHOP")
	press.Activated:Connect(function()
		if not kit.isOpen() then
			kit.open()
		end
	end)
	sign.Parent = player:WaitForChild("PlayerGui")
	-- Ve hře se všechno dělá kliknutím, žádná klávesa E ani ProximityPrompt (přání majitele).
	RunService.RenderStepped:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		sign.Enabled = root ~= nil and (root.Position - SHOP_STALL).Magnitude < SHOP_REACH and not kit.isOpen()
	end)
end
