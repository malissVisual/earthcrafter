-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- HUD základny: tlačítka MY BASE, BUILD a LOBBY, lišta surovin, body, hlášky, slavnostní nápisy a rady pro první pokus.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)
local Ikony = require(script.Parent.Ikony)

local Hud = {}
local make, box, text, holder = Styl.make, Styl.box, Styl.text, Styl.holder
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local entry, base = inputs:WaitForChild("ZakladnaVstup"), inputs:WaitForChild("ZakladnaContext")

local gui, goButton, buildButton, lobbyButton, workButton, resourceBar, crosshair, toast
local scales: { [string]: UIScale } = {}
local chips: { [string]: any } = {}
local pointsChip, pointsText, pointsFill
local atBase = false

-- Tlačítko s ikonkou a klávesou
local function bigButton(name: string, icon: string, label: string, color: Color3, action: InputAction): TextButton
	local button = make("TextButton", gui, { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = color, Size = UDim2.fromOffset(0, 56), AutomaticSize = Enum.AutomaticSize.X, Visible = false })
	Styl.kulate(button, 18)
	Styl.obrys(button, 3)
	Styl.okraj(button, 14, 0)
	Styl.rada(button, 8)
	scales[name] = make("UIScale", button, {})
	text(button, UDim2.new(), UDim2.fromOffset(34, 56), 30, Styl.WHITE, icon).LayoutOrder = 1
	local title = text(button, UDim2.new(), UDim2.fromOffset(0, 56), 24, Styl.DARK, label)
	title.AutomaticSize, title.LayoutOrder = Enum.AutomaticSize.X, 2
	Styl.klavesa(button, UDim2.new(), action).LayoutOrder = 3
	;(action:WaitForChild("Dotyk") :: InputBinding).UIButton = button
	return button
end

-- Suroviny ---------------------------------------------------------------------------------------
local function addResource(order: number, id: string)
	local def = Stav.modul("Suroviny").LIST[id]
	local chip = holder(resourceBar, UDim2.new(), UDim2.fromOffset(84, 48))
	chip.LayoutOrder = order
	local icon = Ikony.nakresli(chip, UDim2.fromOffset(18, 24), 28, id)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	local amount = text(chip, UDim2.fromOffset(37, 5), UDim2.fromOffset(46, 24), 21, Styl.DARK, "0", "l")
	local track = box(chip, UDim2.fromOffset(38, 32), UDim2.fromOffset(38, 7), Styl.SAND, 0, 4)
	local level = box(track, UDim2.new(), UDim2.fromScale(0, 1), def.color, 0, 4)
	chips[id] = { frame = chip, icon = icon, amount = amount, level = level, last = Stav.mam(id), waiting = 0 }
end
-- Cihly a železo se ukáží, až když mají smysl.
local FROM_TIER = { brick = 2, iron = 3, clay = 1 }
function Hud.suroviny(changed: string?)
	local limit, tier = Stav.player:GetAttribute("SurLimit") or Stav.modul("Suroviny").START_LIMIT, Stav.uroven()
	for id, chip in chips do
		local have = Stav.mam(id)
		chip.frame.Visible = have > 0 or tier >= (FROM_TIER[id] or 1)
		chip.amount.Text = tostring(have)
		chip.amount.TextColor3 = if have >= limit then Styl.RED else Styl.DARK
		chip.level.Size = UDim2.fromScale(math.clamp(have / limit, 0, 1), 1)
		chip.level.BackgroundTransparency = if have / limit < 0.08 then 1 else 0
		local gain = have - chip.last
		chip.last = have
		if gain > 0 and changed == id and atBase then
			-- přírůstek: ikonka poskočí a vyletí +n
			chip.icon.Size = UDim2.fromOffset(42, 42)
			Styl.tween(chip.icon, 0.35, Enum.EasingStyle.Back, { Size = UDim2.fromOffset(28, 28) })
			local plus = text(chip.frame, UDim2.fromOffset(20, 44), UDim2.fromOffset(60, 26), 24, Styl.GREEN, `+{gain}`, nil, 3)
			plus.ZIndex = 5
			Styl.tween(plus, 0.8, Enum.EasingStyle.Quad, { Position = UDim2.fromOffset(20, 78), TextTransparency = 1 })
			Styl.tween(plus:FindFirstChildOfClass("UIStroke") :: UIStroke, 0.8, Enum.EasingStyle.Quad, { Transparency = 1 })
			task.delay(0.8, plus.Destroy, plus)
		end
	end
end

-- Body: číslo se dopočítá nahoru.
local shownPoints = 0
local counting = false
local function drawPoints()
	local TIERS = Stav.modul("Katalog").TIERS
	local tier = Stav.modul("Katalog").tierFor(shownPoints)
	local following = TIERS[tier + 1]
	pointsText.Text = if following then `★ {shownPoints} / {following.points}` else `★ {shownPoints}`
	pointsFill.Size = UDim2.fromScale(if following then math.clamp((shownPoints - TIERS[tier].points) / (following.points - TIERS[tier].points), 0.02, 1) else 1, 1)
	pointsFill.BackgroundColor3 = (following or TIERS[tier]).color
end
function Hud.body()
	if not atBase or Stav.body() <= shownPoints then
		shownPoints = Stav.body()
		drawPoints()
	elseif not counting then
		counting = true
		task.spawn(function()
			while shownPoints < Stav.body() do
				shownPoints += math.max(1, math.floor((Stav.body() - shownPoints) / 12))
				drawPoints()
				Styl.zvuk("tap", 0.2, 1.6)
				task.wait(0.05)
			end
			counting = false
		end)
	end
end

-- Hláška serveru (chyba) ------------------------------------------------------------------------------
local toastId = 0
function Hud.hlaska(message: string)
	toastId += 1
	local id = toastId
	toast.Text = message
	toast.Visible = true
	toast.Rotation = 2
	Styl.tween(toast, 0.4, Enum.EasingStyle.Elastic, { Rotation = 0 })
	Styl.zvuk("tap", 0.5, 0.6)
	task.delay(2.6, function()
		if id == toastId then
			toast.Visible = false
		end
	end)
end

-- Nápisy po fronte: hotová stavba a otevřená úroveň se nesmí překrýt.
local shows: { () -> () } = {}
local showing = false
local function queueShow(show: () -> ())
	table.insert(shows, show)
	if not showing then
		showing = true
		task.spawn(function()
			while #shows > 0 do
				table.remove(shows, 1)()
			end
			showing = false
		end)
	end
end
function Hud.hotovo(title: string, name: string, points: number, coins: number)
	queueShow(function()
		local ribbon = box(gui, UDim2.fromScale(0.5, 0.26), UDim2.fromOffset(0, 124), Styl.CREAM, 4, 22)
		ribbon.AnchorPoint, ribbon.AutomaticSize, ribbon.ZIndex = Vector2.new(0.5, 0.5), Enum.AutomaticSize.X, 20
		Styl.okraj(ribbon, 30, 0)
		local zoom = make("UIScale", ribbon, { Scale = 0.2 })
		local full = math.clamp(gui.AbsoluteSize.Y / 720, 0.6, 1.1)
		Styl.rada(ribbon, 2, nil, true)
		local lines = {
			text(ribbon, UDim2.new(), UDim2.fromOffset(0, 28), 22, Styl.ORANGE:Lerp(Styl.DARK, 0.15), title),
			text(ribbon, UDim2.new(), UDim2.fromOffset(0, 46), 42, Styl.DARK, name:upper()),
			text(ribbon, UDim2.new(), UDim2.fromOffset(0, 30), 25, Color3.fromRGB(62, 146, 52), ""),
		}
		for order, line in lines do
			line.AutomaticSize, line.LayoutOrder = Enum.AutomaticSize.X, order
		end
		lines[3].Visible = points > 0 or coins > 0
		Styl.tween(zoom, 0.45, Enum.EasingStyle.Back, { Scale = full })
		Styl.zvuk("level", 0.6, 1)
		for step = 0, 12 do
			lines[3].Text = `+{math.floor(points * step / 12 + 0.5)} ★ POINTS` .. (if coins > 0 then `     +{Styl.cislo(coins * step / 12 + 0.5)} COINS` else "")
			task.wait(0.06)
		end
		task.wait(1.9)
		Styl.tween(ribbon, 0.25, Enum.EasingStyle.Quad, { Position = UDim2.fromScale(0.5, -0.3) }, Enum.EasingDirection.In)
		task.wait(0.28)
		ribbon:Destroy()
	end)
end
-- Otevřená úroveň přes celou obrazovku.
function Hud.uroven(tier: number)
	local def = Stav.modul("Katalog").TIERS[tier]
	if not def then
		return
	end
	queueShow(function()
		local screen = make("Frame", gui, { Size = UDim2.fromScale(1.2, 1.4), Position = UDim2.fromScale(-0.1, -0.2), BackgroundColor3 = Styl.PAPER, BackgroundTransparency = 1, ZIndex = 30 })
		Styl.tween(screen, 0.3, Enum.EasingStyle.Quad, { BackgroundTransparency = 0.25 })
		local middle = holder(screen, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(900, 320))
		middle.AnchorPoint = Vector2.new(0.5, 0.5)
		local zoom = make("UIScale", middle, { Scale = 0.1 })
		local full = math.min(gui.AbsoluteSize.X / 940, gui.AbsoluteSize.Y / 380, 1.3)
		-- paprsky, které se pomalu otáčejí za nápisem
		local rays = holder(middle, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(10, 10))
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		for index = 1, 9 do
			make("Frame", rays, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1500, 44), Rotation = index * 20, BackgroundColor3 = def.color, BackgroundTransparency = 0.86 })
		end
		Styl.tween(rays, 4, Enum.EasingStyle.Linear, { Rotation = 40 })
		text(middle, UDim2.fromOffset(0, 20), UDim2.new(1, 0, 0, 44), 36, Styl.WHITE, "NEW BUILDINGS UNLOCKED", nil, 4)
		text(middle, UDim2.fromOffset(0, 70), UDim2.new(1, 0, 0, 130), 124, def.color, def.name, nil, 7)
		local names = {}
		for _, id in Stav.modul("Katalog").ORDER do
			local plan = Stav.modul("Katalog").LIST[id]
			if plan.tier == tier then
				table.insert(names, plan.name)
			end
		end
		local list = text(middle, UDim2.fromOffset(60, 214), UDim2.new(1, -120, 0, 80), 24, Styl.CREAM, table.concat(names, "  •  "), nil, 3)
		list.TextWrapped = true
		Styl.tween(zoom, 0.6, Enum.EasingStyle.Back, { Scale = full })
		Styl.zvuk("level", 0.8, 0.85)
		task.wait(3.4)
		Styl.tween(screen, 0.3, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
		Styl.tween(zoom, 0.3, Enum.EasingStyle.Back, { Scale = 0 }, Enum.EasingDirection.In)
		task.wait(0.32)
		screen:Destroy()
	end)
end

-- Rady -------------------------------------------------------------------------------------------------
local TIPS = {
	z_sber = { icon = "🌳", title = "NEW: GATHER MATERIALS", keys = "Walk to a tree, bamboo, bush or rock, look at it and hold {work}." },
	z_menu = { icon = "📐", title = "NEW: BUILD MENU", keys = "{menu} to see what you can build. Start with something small!" },
	z_poloz = { icon = "📍", title = "NEW: PLACE IT", keys = "Look where you want it. GREEN means OK, then {place}." },
	z_prace = { icon = "🔨", title = "NEW: BUILD IT", keys = "Look at your blueprint up close and hold {work}. Every hit uses 1 material." },
	z_vylepseni = { icon = "⬆️", title = "NEW: UPGRADES", keys = "Look at a finished building and {detail} to make it better." },
}
local tipCard, tipScale, tipIcon, tipTitle, tipText
local tipNow: string? = nil
local function fillKeys(line: string): string
	local input = Stav.vstup()
	local words = if input == "touch" then { work = "the BUILD button", menu = "Tap BUILD", place = "tap PLACE", detail = "tap its name" }
		elseif input == "gamepad" then { work = "R2", menu = "Press D-PAD UP", place = "press R2", detail = "press D-PAD RIGHT" }
		else { work = "the mouse button", menu = "Press N", place = "click", detail = "press F" }
	return (line:gsub("{(%w+)}", words))
end
function Hud.rada(id: string?)
	if id == tipNow then
		return
	end
	tipNow = id
	local tip = id and TIPS[id]
	if tip then
		tipIcon.Text, tipTitle.Text, tipText.Text = tip.icon, tip.title, fillKeys(tip.keys)
		tipCard.Position = UDim2.new(0, -480, 0, tipCard.Position.Y.Offset)
		Styl.tween(tipCard, 0.4, Enum.EasingStyle.Back, { Position = UDim2.new(0, 12, 0, tipCard.Position.Y.Offset) })
	else
		Styl.tween(tipCard, 0.25, Enum.EasingStyle.Quad, { Position = UDim2.new(0, -480, 0, tipCard.Position.Y.Offset) }, Enum.EasingDirection.In)
	end
end

-- Rozmístění -------------------------------------------------------------------------------------------------
local function resize()
	local size, touch = gui.AbsoluteSize, Stav.vstup() == "touch"
	local scale = math.clamp(math.min(size.X / 1150, size.Y / 640), 0.6, 1.15)
	for _, item in scales do
		item.Scale = scale
	end
	local function place(instance: GuiObject, x: number, y: number, dx: number, dy: number)
		instance.AnchorPoint, instance.Position = Vector2.new(x, y), UDim2.new(x, dx, y, dy)
	end
	if touch then -- vpravo dole je skok a velké tlačítko, vlevo nahoro peníze a level
		scales.MyBase.Scale, scales.Stavet.Scale, scales.Lobby.Scale = math.max(scale, 0.8), math.max(scale, 0.8), math.max(scale, 0.7)
		place(goButton, 1, 0, -10, 4)
		place(resourceBar, 1, 0, -8, 4)
		place(buildButton, 1, 0, -10, 54 * scale + 12)
		place(lobbyButton, 1, 0, -10, 54 * scale + 12 + 56 * scales.Stavet.Scale + 8)
	else
		place(goButton, 1, 1, -16, -18)
		place(resourceBar, 0.5, 0, 0, 8)
		place(buildButton, 1, 1, -16, -18)
		place(lobbyButton, 1, 1, -16, -18 - 66 * scale)
	end
	tipScale.Scale = math.clamp(size.Y / 720, 0.66, 1)
	-- na nízké obrazovce je pod zaměřovačem karta stavby, hláška jde nad něj
	local low = size.Y < 500
	toast.AnchorPoint, toast.Position = Vector2.new(0.5, if low then 1 else 0), UDim2.new(0.5, 0, 0.5, if low then -22 else 34)
	tipCard.Position = UDim2.new(0, tipCard.Position.X.Offset, 0, if touch then 112 else 90)
end

-- Co je zrovna vidět. where: "base", "lobby" (jde na základnu), nil = kolo. busy = otevřené okno nebo umisťování.
function Hud.stav(where: string?, busy: boolean, canWork: boolean, aiming: boolean)
	atBase = where == "base"
	goButton.Visible = false -- přání majitele: MY BASE schované, stavby se vybírají v kruhu (vrátit: where == "lobby" a zapnout Inputs.ZakladnaVstup.NaZakladnu)
	buildButton.Visible = atBase and not busy and Stav.pozemek() ~= nil
	lobbyButton.Visible = atBase and not busy
	resourceBar.Visible = atBase and not busy
	crosshair.Visible = atBase and not busy
	crosshair.BackgroundColor3 = if canWork then Styl.ORANGE else Styl.WHITE
	workButton.Visible = atBase and not busy and aiming and Stav.vstup() == "touch"
	workButton.BackgroundColor3 = if canWork then Styl.ORANGE else Styl.GREY
end

function Hud.start()
	gui = Stav.vrstva("ZakladnaHud", 3)
	goButton = bigButton("MyBase", "🏝️", "MY BASE", Styl.ORANGE, entry:WaitForChild("NaZakladnu"))
	buildButton = bigButton("Stavet", "🔨", "BUILD", Styl.ORANGE, base:WaitForChild("Menu"))
	lobbyButton = bigButton("Lobby", "🏠", "LOBBY", Styl.CREAM, base:WaitForChild("Lobby"))

	resourceBar = box(gui, UDim2.new(), UDim2.fromOffset(0, 54), Styl.CREAM, 3, 16)
	resourceBar.Name, resourceBar.AutomaticSize, resourceBar.Visible = "Suroviny", Enum.AutomaticSize.X, false
	scales.Suroviny = make("UIScale", resourceBar, {})
	Styl.okraj(resourceBar, 8, 0)
	Styl.rada(resourceBar, 0)
	for order, id in Stav.modul("Suroviny").ORDER do
		addResource(order, id)
	end
	pointsChip = box(resourceBar, UDim2.new(), UDim2.fromOffset(118, 34), Styl.DARK, 0, 17)
	pointsChip.LayoutOrder = 99
	pointsFill = box(pointsChip, UDim2.new(), UDim2.fromScale(0, 1), Styl.GREEN, 0, 17)
	pointsText = text(pointsChip, UDim2.new(), UDim2.fromScale(1, 1), 18, Styl.WHITE, "", nil, 2)
	pointsText.ZIndex = 2

	crosshair = box(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(9, 9), Styl.WHITE, 2, 5)
	crosshair.AnchorPoint, crosshair.Visible = Vector2.new(0.5, 0.5), false

	workButton = Styl.button(gui, UDim2.new(1, -222, 1, -132), UDim2.fromOffset(92, 92), Styl.ORANGE, 20, "BUILD", nil)
	workButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	workButton.Visible = false
	base:WaitForChild("Pracovat"):WaitForChild("Dotyk").UIButton = workButton

	toast = text(gui, UDim2.new(0.5, 0, 0.5, 34), UDim2.fromOffset(0, 38), 21, Styl.WHITE, "")
	toast.AnchorPoint, toast.AutomaticSize, toast.Visible, toast.ZIndex = Vector2.new(0.5, 0), Enum.AutomaticSize.X, false, 25
	toast.BackgroundTransparency, toast.BackgroundColor3 = 0, Styl.RED
	Styl.okraj(toast, 16, 0)
	Styl.kulate(toast, 19)
	Styl.obrys(toast, 3).ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	tipCard = box(gui, UDim2.new(0, -480, 0, 90), UDim2.fromOffset(400, 104), Styl.CREAM, 3, 14)
	tipScale = make("UIScale", tipCard, {})
	tipIcon = text(box(tipCard, UDim2.fromOffset(12, 12), UDim2.fromOffset(80, 80), Styl.ORANGE, 0, 12), UDim2.new(), UDim2.fromScale(1, 1), 46, Styl.WHITE, "")
	tipTitle = text(tipCard, UDim2.fromOffset(104, 10), UDim2.new(1, -112, 0, 24), 21, Color3.fromRGB(214, 96, 34), "", "l")
	tipText = text(tipCard, UDim2.fromOffset(104, 35), UDim2.new(1, -114, 0, 62), 18, Styl.DARK, "", "l")
	tipText.TextWrapped, tipText.TextYAlignment = true, Enum.TextYAlignment.Top

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Stav.priZmeneVstupu(resize)
	resize()
	Hud.suroviny()
	Hud.body()
end

return Hud
