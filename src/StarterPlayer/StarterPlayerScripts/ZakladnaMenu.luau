-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Stavební menu základny: záložky podle úrovně a karty staveb jako výkresy. Otevírá ho ZakladnaClient.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UI = script.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Obrazek = require(UI:WaitForChild("Obrazek"))
local Ikony = require(UI:WaitForChild("Ikony"))

local Menu = {}
Menu.priVyberu = nil :: ((plan: any) -> ())? -- hráč klikl na BUILD
Menu.priZmene = nil :: ((open: boolean) -> ())?

local make, box, text, holder = Styl.make, Styl.box, Styl.text, Styl.holder
local CARD, GAP = 290, 14
local MAX_PICTURES = { touch = 6, keys = 14, gamepad = 14 }

local gui, window, scale, closeButton, list, pointsFill, pointsText, coinsText, leftArrow, rightArrow
local tabs: { any } = {}
local cards: { any } = {}
local drawn: { any } = {} -- karty s hotovým obrázkem, nejstarší první
local tierCards: { [number]: number } = {} -- kolik karet má úroveň, která už je vyrobená
local openTier, isOpen = 1, false
local designSize = Vector2.zero

local function total(plan: any): { [string]: number }
	local sum = {}
	for _, stage in plan.stages do
		for id, count in stage.need do
			sum[id] = (sum[id] or 0) + count
		end
	end
	return sum
end

local function builtCount(id: string): number
	local count = 0
	for _, model in Stav.vsechnyStavby() do
		if model:GetAttribute("Plan") == id and Stav.moje(model) then
			count += 1
		end
	end
	return count
end

-- Karty ------------------------------------------------------------------------------------
-- Obrázky vznikají jen pro karty, které jsou na obrazovce. Nejstarší neviditelné se zahazují.
local function drawVisible()
	if not isOpen then
		return
	end
	local left, right = list.AbsolutePosition.X, list.AbsolutePosition.X + list.AbsoluteSize.X
	for _, card in cards do
		local x = card.frame.AbsolutePosition.X
		local visible = card.plan.tier == openTier and x + card.frame.AbsoluteSize.X > left - 40 and x < right + 40
		if visible and not card.job then
			card.job = Obrazek.kresli(card.view, card.plan)
			table.insert(drawn, card)
		elseif visible then
			table.remove(drawn, table.find(drawn, card))
			table.insert(drawn, card)
		end
	end
	while #drawn > MAX_PICTURES[Stav.vstup()] do
		local old = table.remove(drawn, 1)
		old.job.stop = true
		old.job = nil
		Obrazek.smaz(old.view)
	end
end

local function addCard(plan: any, index: number, height: number)
	local tier = Stav.modul("Katalog").TIERS[plan.tier]
	local small = height < 330 -- nízká obrazovka telefonu
	local pictureHeight = height - (if small then 188 else 236)
	local frame = box(list, UDim2.fromOffset(4 + (index - 1) * (CARD + GAP), 4), UDim2.fromOffset(CARD, height - 18), Styl.CREAM, 3, 14)
	frame.Name = plan.id
	local paper = Styl.papir(frame, UDim2.fromOffset(7, 7), UDim2.new(1, -14, 0, pictureHeight), CARD - 14, pictureHeight, 12)
	local view = make("ViewportFrame", paper, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
	local number = text(paper, UDim2.fromOffset(9, 5), UDim2.fromOffset(130, 22), 19, Styl.GOLD, string.format("%d × %d", plan.size.X, plan.size.Z), "l", 2)
	number.ZIndex = 4
	local built = text(paper, UDim2.new(1, -139, 0, 5), UDim2.fromOffset(130, 22), 16, Styl.WHITE, "", "r", 2)
	built.ZIndex = 4
	local y = pictureHeight + 11
	local name = text(frame, UDim2.fromOffset(12, y), UDim2.new(1, -86, 0, 26), 23, Styl.DARK, plan.name, "l")
	name.TextScaled = true
	make("UITextSizeConstraint", name, { MaxTextSize = 23, MinTextSize = 13 })
	local points = text(frame, UDim2.new(1, -72, 0, y + 1), UDim2.fromOffset(62, 24), 17, Styl.DARK, `★ {plan.points}`)
	points.BackgroundTransparency, points.BackgroundColor3 = 0, tier.color
	Styl.kulate(points, 12)
	local info = text(frame, UDim2.fromOffset(12, y + 27), UDim2.new(1, -24, 0, if small then 32 else 38), if small then 15 else 17, Styl.BROWN, plan.info, "l")
	info.TextWrapped, info.TextYAlignment, info.LineHeight, info.TextScaled = true, Enum.TextYAlignment.Top, 0.95, true
	make("UITextSizeConstraint", info, { MaxTextSize = if small then 15 else 17 })
	y += if small then 57 else 68

	-- suroviny na celou stavbu: kolik mám / kolik je potřeba
	local need, chips = total(plan), {}
	local ids = {}
	for _, id in Stav.modul("Suroviny").ORDER do
		if need[id] then
			table.insert(ids, id)
		end
	end
	local perRow = if #ids <= 6 then 3 else 4
	local wide, tall = (CARD - 20 - (perRow - 1) * 5) / perRow, if small then 21 else 26
	for place, id in ids do
		local chip = box(frame, UDim2.fromOffset(10 + (place - 1) % perRow * (wide + 5), y + (place - 1) // perRow * (tall + 4)), UDim2.fromOffset(wide, tall), Styl.SAND, 0, 8)
		Ikony.nakresli(chip, UDim2.fromOffset(5, 2), tall - 4, id)
		local amount = text(chip, UDim2.fromOffset(tall + 7, 0), UDim2.new(1, -tall - 9, 1, 0), if small then 14 else 16, Styl.DARK, "", "l")
		amount.TextScaled = true
		make("UITextSizeConstraint", amount, { MaxTextSize = if small then 14 else 16 })
		chips[id] = { frame = chip, amount = amount, need = need[id] }
	end

	local build = Styl.button(frame, UDim2.new(0, 10, 1, if small then -50 else -62), UDim2.new(1, -20, 0, if small then 42 else 52), Styl.GREEN, 24, "", nil)
	local row = holder(build, UDim2.new(), UDim2.fromScale(1, 1))
	Styl.rada(row, 8)
	local label = text(row, UDim2.new(), UDim2.new(0, 0, 1, 0), if small then 22 else 26, Styl.DARK, "BUILD")
	label.AutomaticSize, label.LayoutOrder = Enum.AutomaticSize.X, 1
	local coin = Styl.mince(row, UDim2.new(), if small then 24 else 30)
	coin.LayoutOrder = 2
	local price = text(row, UDim2.new(), UDim2.new(0, 0, 1, 0), if small then 20 else 24, Styl.DARK, Styl.cislo(plan.price))
	price.AutomaticSize, price.LayoutOrder = Enum.AutomaticSize.X, 3

	local lock = holder(paper, UDim2.new(), UDim2.fromScale(1, 1))
	lock.BackgroundTransparency, lock.BackgroundColor3, lock.ZIndex = 0.58, Styl.PAPER, 3
	text(lock, UDim2.new(), UDim2.fromScale(1, 1), math.min(56, pictureHeight * 0.4), Styl.WHITE, "🔒")

	local card = { plan = plan, frame = frame, view = view, chips = chips, build = build, label = label, coin = coin, price = price, lock = lock, built = built, job = nil }
	build.Activated:Connect(function()
		if card.can and Menu.priVyberu then
			Styl.zvukMenu("click", 0.5)
			Menu.priVyberu(plan)
		else
			-- nejde to: karta zavrtí hlavou
			Styl.zvukMenu("tap", 0.5)
			frame.Rotation = 2.5
			Styl.tween(frame, 0.45, Enum.EasingStyle.Elastic, { Rotation = 0 })
		end
	end)
	table.insert(cards, card)
end

-- Obnovování -------------------------------------------------------------------------------
function Menu.obnov()
	if not isOpen then
		return
	end
	local Katalog = Stav.modul("Katalog")
	local points, tierNow, coins = Stav.body(), Stav.uroven(), Stav.penize()
	coinsText.Text = Styl.cislo(coins)
	local nextTier = Katalog.TIERS[tierNow + 1]
	if nextTier then
		local from = Katalog.TIERS[tierNow].points
		pointsFill.Size = UDim2.fromScale(math.clamp((points - from) / (nextTier.points - from), 0.03, 1), 1)
		pointsText.Text = `★ {points} / {nextTier.points}   {nextTier.points - points} MORE TO UNLOCK {nextTier.name}`
	else
		pointsFill.Size = UDim2.fromScale(1, 1)
		pointsText.Text = `★ {points}   EVERYTHING UNLOCKED`
	end
	pointsFill.BackgroundColor3 = (nextTier or Katalog.TIERS[tierNow]).color
	for tier, tab in tabs do
		local def, active = Katalog.TIERS[tier], tier == openTier
		tab.button.BackgroundColor3 = if active then def.color else def.color:Lerp(Styl.SAND, 0.72)
		tab.title.Text = if tier > tierNow then "🔒\u{00A0}" .. def.name else def.name
	end
	for _, card in cards do
		local plan = card.plan
		local missing = Katalog.TIERS[plan.tier].points - points
		local locked = plan.tier > tierNow
		local enough = coins >= plan.price
		card.can = not locked and enough
		card.lock.Visible = locked
		card.coin.Visible = not locked
		card.price.Visible = not locked and plan.price > 0 or false
		card.coin.Visible = card.price.Visible
		card.label.Text = if locked then `{math.max(0, missing)} MORE POINTS` elseif not enough then "NEED" elseif plan.price == 0 then "BUILD  FREE" else "BUILD"
		card.build.BackgroundColor3 = if card.can then Styl.GREEN else Styl.SAND:Lerp(Styl.GREY, 0.45)
		local count = builtCount(plan.id)
		card.built.Text = if count > 0 then `BUILT {count}×` else ""
		for id, chip in card.chips do
			local have = Stav.mam(id)
			chip.amount.Text = `{Styl.cislo(have)}/{chip.need}`
			chip.frame.BackgroundColor3 = if have >= chip.need then Styl.GREEN:Lerp(Styl.CREAM, 0.45) else Styl.SAND
		end
	end
end

local function clearCards()
	for _, card in cards do
		if card.job then
			card.job.stop = true
		end
		card.frame:Destroy()
	end
	table.clear(cards)
	table.clear(drawn)
	table.clear(tierCards)
end

local function showTier(tier: number)
	openTier = tier
	local Katalog = Stav.modul("Katalog")
	if not tierCards[tier] then
		tierCards[tier] = 0
		for _, id in Katalog.ORDER do
			if Katalog.LIST[id].tier == tier then
				tierCards[tier] += 1
				addCard(Katalog.LIST[id], tierCards[tier], list.Size.Y.Offset)
			end
		end
	end
	for _, card in cards do
		card.frame.Visible = card.plan.tier == tier
	end
	local index = tierCards[tier]
	list.CanvasSize = UDim2.fromOffset(index * (CARD + GAP) - GAP + 8, 0)
	list.CanvasPosition = Vector2.zero
	Menu.obnov()
	drawVisible()
	if Stav.vstup() == "gamepad" then
		for _, card in cards do
			if card.plan.tier == tier then
				GuiService.SelectedObject = card.build
				break
			end
		end
	end
end

local function scrollBy(direction: number)
	Styl.tween(list, 0.3, Enum.EasingStyle.Quad, { CanvasPosition = Vector2.new(math.clamp(list.CanvasPosition.X + direction * (CARD + GAP) * 2 * scale.Scale, 0, math.max(0, list.AbsoluteCanvasSize.X - list.AbsoluteWindowSize.X)), 0) })
end

-- Okno se skládá podle obrazovky: na telefonu je nižší, zato písmo zůstane velké.
local function buildWindow()
	local screen = gui.AbsoluteSize
	local height = if screen.Y < 500 then 390 else 590
	local fit = math.min(screen.Y / (height + 26), 1.35)
	local width = math.floor(math.clamp(screen.X / fit - 30, 560, if height == 390 then 960 else 1000))
	fit = math.min(fit, screen.X / (width + 24))
	if window then
		clearCards()
		window:Destroy()
	end
	designSize = screen
	window = box(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(width, height), Styl.CREAM, 4, 20)
	window.Name, window.AnchorPoint, window.Active, window.Visible = "Okno", Vector2.new(0.5, 0.5), true, isOpen
	scale = make("UIScale", window, { Scale = fit })
	local small = height == 390
	local head = if small then 50 else 62

	closeButton = Styl.button(window, UDim2.new(1, -56, 0, if small then 6 else 10), UDim2.fromOffset(46, if small then 38 else 44), Styl.RED, 26, "X", function()
		Menu.otevri(false)
	end)
	closeButton.TextColor3 = Styl.WHITE
	closeButton.Modal = isOpen -- uvolní myš zamčenou pohledem z první osoby
	text(window, UDim2.fromOffset(18, 0), UDim2.fromOffset(100, head + 2), if small then 30 else 36, Styl.DARK, "BUILD", "l")
	local purse = holder(window, UDim2.new(1, -190, 0, 0), UDim2.fromOffset(126, head + 2))
	Styl.mince(purse, UDim2.new(0, 0, 0.5, -15), 30)
	coinsText = text(purse, UDim2.fromOffset(36, 0), UDim2.new(1, -36, 1, 0), 24, Styl.DARK, "0", "l")

	local TIERS = Stav.modul("Katalog").TIERS
	local space = width - 128 - 200
	local tabWidth = (space - (#TIERS - 1) * 8) / #TIERS
	table.clear(tabs)
	for tier, def in TIERS do
		local button = Styl.button(window, UDim2.fromOffset(124 + (tier - 1) * (tabWidth + 8), if small then 7 else 11), UDim2.fromOffset(tabWidth, if small then 36 else 42), def.color, 18, "", function()
			if openTier ~= tier then
				showTier(tier)
			end
		end)
		local title = text(button, UDim2.new(0, 5, 0, 0), UDim2.new(1, -10, 1, 0), 19, Styl.DARK, def.name)
		title.TextScaled = true
		make("UITextSizeConstraint", title, { MaxTextSize = 19 })
		tabs[tier] = { button = button, title = title }
	end

	local bar = box(window, UDim2.fromOffset(16, head + 4), UDim2.new(1, -32, 0, if small then 20 else 24), Styl.DARK, 0, 12)
	pointsFill = box(bar, UDim2.new(), UDim2.fromScale(0, 1), Styl.GREEN, 0, 12)
	pointsText = text(bar, UDim2.new(), UDim2.fromScale(1, 1), if small then 15 else 17, Styl.WHITE, "", nil, 2)
	pointsText.ZIndex = 2

	local top = head + (if small then 30 else 36)
	list = make("ScrollingFrame", window, {
		Position = UDim2.fromOffset(12, top), Size = UDim2.new(1, -24, 0, height - top - 12), BackgroundTransparency = 1,
		ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 6, ScrollBarImageColor3 = Styl.BROWN,
		ElasticBehavior = Enum.ElasticBehavior.Always,
	})
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		drawVisible()
		local last = list.AbsoluteCanvasSize.X - list.AbsoluteWindowSize.X
		leftArrow.Visible, rightArrow.Visible = list.CanvasPosition.X > 10, list.CanvasPosition.X < last - 10
	end)
	leftArrow = Styl.button(window, UDim2.new(0, -14, 0.5, 0), UDim2.fromOffset(44, 60), Styl.ORANGE, 30, "<", function()
		scrollBy(-1)
	end)
	rightArrow = Styl.button(window, UDim2.new(1, -30, 0.5, 0), UDim2.fromOffset(44, 60), Styl.ORANGE, 30, ">", function()
		scrollBy(1)
	end)
	leftArrow.ZIndex, rightArrow.ZIndex, leftArrow.Visible = 20, 20, false
end

function Menu.otevri(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	if open then
		if not window or designSize ~= gui.AbsoluteSize then
			buildWindow()
		end
		window.Visible = true
		closeButton.Modal = true
		window.Position = UDim2.fromScale(0.5, 0.58)
		Styl.tween(window, 0.3, Enum.EasingStyle.Back, { Position = UDim2.fromScale(0.5, 0.5) })
		if not Stav.guiParent then
			RunService.Heartbeat:Wait() -- až bude známá velikost seznamu
		end
		showTier(openTier)
		rightArrow.Visible = list.AbsoluteCanvasSize.X > list.AbsoluteWindowSize.X + 10
	else
		closeButton.Modal = false
		window.Visible = false
		if Stav.vstup() == "gamepad" then
			GuiService.SelectedObject = nil
		end
	end
	if Menu.priZmene then
		Menu.priZmene(open)
	end
end
function Menu.otevreno(): boolean
	return isOpen
end
function Menu.zalozka(tier: number)
	openTier = tier
	if isOpen then
		showTier(tier)
	end
end

function Menu.start()
	gui = Stav.vrstva("ZakladnaMenuHud", 6)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if isOpen then
			buildWindow()
			showTier(openTier)
		end
	end)
end

return Menu
