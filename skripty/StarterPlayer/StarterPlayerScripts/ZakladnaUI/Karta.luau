-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Karta rozestavěné stavby (fáze, postup, suroviny), malá výzva u hotové a její okno s vylepšeními, přesunem a odebráním.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)
local Obrazek = require(script.Parent.Obrazek)
local Ikony = require(script.Parent.Ikony)

local Karta = {}
Karta.priPresunu = nil :: ((model: Model) -> ())?
Karta.priZmene = nil :: ((open: boolean) -> ())?
Karta.priOtevreni = nil :: (() -> ())? -- hráč klepl na tlačítko u rozestavěné stavby

local make, box, text, holder, button = Styl.make, Styl.box, Styl.text, Styl.holder, Styl.button
local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("ZakladnaContext")
local MISSING = Color3.fromRGB(255, 196, 182)
-- Kde se co bere, když to hráči chybí.
local WHERE = {
	bamboo = "cut it in the bamboo groves", wood = "chop trees", leaves = "pick them from bushes", stone = "break rocks",
	clay = "dig it at the clay banks", rope = "weave it from 3 leaves", brick = "burn clay in a Clay Furnace", iron = "mine the rare iron rocks",
}
local SOURCE = { rope = "leaves" } -- co se vyrábí, nemá vlastní zdroj na ostrově

local gui
local card, cardScale, planText, stageText, stagePill, fill, percentText, hintText, chipRow, manage
local prompt, promptScale, promptText
local marker, markerBack, markerText, markerIcon
local shown: { model: Model?, stage: number? } = {}
local chips: { [string]: any } = {}

-- Rozestavěná stavba -------------------------------------------------------------------------
local function rebuildChips(need: { [string]: number })
	for _, chip in chips do
		chip.frame:Destroy()
	end
	table.clear(chips)
	local kinds = 0
	for _ in need do
		kinds += 1
	end
	local width = math.min(126, (480 - (kinds - 1) * 6) / kinds)
	for order, id in Stav.modul("Suroviny").ORDER do
		if need[id] then
			local def = Stav.modul("Suroviny").LIST[id]
			local frame = box(chipRow, UDim2.new(), UDim2.fromOffset(width, 46), Styl.SAND, 0, 10)
			frame.LayoutOrder = order
			Ikony.nakresli(frame, UDim2.fromOffset(7, 8), 30, id)
			local amount = text(frame, UDim2.fromOffset(46, 4), UDim2.new(1, -50, 0, 22), 20, Styl.DARK, "", "l")
			local have = text(frame, UDim2.fromOffset(46, 25), UDim2.new(1, -50, 0, 16), 14, Styl.BROWN, "", "l")
			chips[id] = { frame = frame, amount = amount, have = have, name = def.name, short = width < 112 }
		end
	end
end

-- Značka nad nejbližším zdrojem toho, co chybí. Zůstává i po odchodu od stavby, ať k ní hráč dojde.
local markId: string? = nil
local markUntil, nextSearch = 0, 0
-- Nejbližší zdroj suroviny, na kterém ještě něco je.
local function nearestSource(id: string): BasePart?
	local island = workspace:FindFirstChild("Ostrov")
	local sources = island and island:FindFirstChild("Zdroje")
	local camera = workspace.CurrentCamera.CFrame.Position
	local best, distance = nil, math.huge
	for _, node in if sources then sources:GetChildren() else {} do
		if node:GetAttribute("Surovina") == id and (node:GetAttribute("Zbyva") or 1) > 0 then
			local part = if node:IsA("BasePart") then node else node.PrimaryPart or node:FindFirstChildWhichIsA("BasePart", true)
			if part and (part.Position - camera).Magnitude < distance then
				best, distance = part, (part.Position - camera).Magnitude
			end
		end
	end
	return best
end
function Karta.znacka()
	if not markId then
		return
	elseif os.clock() > markUntil or Stav.mam(markId) > 0 then
		markId = nil
		marker.Enabled = false
		return
	elseif os.clock() > nextSearch then
		nextSearch = os.clock() + 1
		local source = SOURCE[markId] or markId
		if not markerIcon or markerIcon.Name ~= source then
			if markerIcon then
				markerIcon:Destroy()
			end
			markerIcon = Ikony.nakresli(markerBack, UDim2.fromOffset(9, 4), 26, source)
			markerIcon.Name = source
		end
		marker.Adornee = nearestSource(SOURCE[markId] or markId)
		marker.Enabled = marker.Adornee ~= nil
	end
	if marker.Adornee then
		markerText.Text = tostring(math.floor((marker.Adornee.Position - workspace.CurrentCamera.CFrame.Position).Magnitude))
	end
end
function Karta.schovejZnacku()
	markId = nil
	marker.Enabled = false
end

-- Co má karta ukázat. Vrátí true, když klik něco udělá.
function Karta.stavba(model: Model?): boolean
	local stage, def = nil, nil
	if model then
		stage, def = Stav.faze(model)
	end
	if not model or not def then
		shown = {}
		card.Visible = false
		return false
	end
	local plan = Stav.plan(model)
	local isUpgrade = stage > #plan.stages
	if shown.model ~= model or shown.stage ~= stage then
		shown = { model = model, stage = stage }
		rebuildChips(def.need)
		planText.Text = plan.name:upper()
		stageText.Text = def.name
		stagePill.Text = if isUpgrade then `UPGRADE {stage - #plan.stages} / {#plan.upgrades}` else `STAGE {stage} / {#plan.stages}`
		manage.Visible = Stav.moje(model)
		if not card.Visible then
			card.Position = UDim2.new(card.Position.X.Scale, card.Position.X.Offset, 1, 60)
		end
		card.Visible = true
		Styl.tween(card, 0.25, Enum.EasingStyle.Back, { Position = UDim2.new(card.Position.X.Scale, card.Position.X.Offset, 1, -16) })
		fill.Size = UDim2.fromScale(0, 1)
	end
	local rest, part = Stav.zbyva(model, def.need)
	Styl.tween(fill, 0.15, Enum.EasingStyle.Quad, { Size = UDim2.fromScale(part, 1) })
	fill.BackgroundTransparency = if part < 0.03 then 1 else 0
	percentText.Text = `{math.floor(part * 100)} %`
	local can, missing = false, nil
	for _, id in Stav.modul("Suroviny").ORDER do
		local chip = chips[id]
		if chip then
			local have, left = Stav.mam(id), rest[id]
			chip.amount.Text = if left == 0 then "DONE" elseif chip.short then tostring(left) else `{left} more`
			chip.have.Text = if left == 0 then chip.name elseif chip.short then `have {have}` else `you have {have}`
			chip.frame.BackgroundColor3 = if left == 0 then Styl.GREEN:Lerp(Styl.CREAM, 0.45) elseif have == 0 then MISSING else Styl.SAND
			chip.have.TextColor3 = if left > 0 and have == 0 then Styl.RED else Styl.BROWN
			can = can or (left > 0 and have > 0)
			if left > 0 and have == 0 and not missing then
				missing = id
			end
		end
	end
	if missing then
		if markId ~= missing then
			markId, nextSearch = missing, 0
		end
		markUntil = os.clock() + 90
		local name = Stav.modul("Suroviny").LIST[missing].name
		hintText.Text = `Get {name}: {WHERE[missing] or "look around the island"}`
		hintText.TextColor3 = Styl.RED
	else
		local input = Stav.vstup()
		hintText.Text = if input == "touch" then "Hold BUILD to work" elseif input == "gamepad" then "Hold R2 to work" else "Hold CLICK to work"
		hintText.TextColor3 = Styl.BROWN
	end
	return can
end
function Karta.zatres()
	card.Rotation = 1.6
	Styl.tween(card, 0.4, Enum.EasingStyle.Elastic, { Rotation = 0 })
	Styl.zvuk("tap", 0.5, 0.6)
end

-- Výzva u hotové stavby ------------------------------------------------------------------------
function Karta.vyzva(model: Model?)
	if not model then
		prompt.Visible = false
		return
	end
	local plan = Stav.plan(model)
	local more = Stav.moje(model) and (model:GetAttribute("Uroven") or 0) < #plan.upgrades
	promptText.Text = plan.name .. (if more then "  ⬆ UPGRADE" else "")
	prompt.Visible = true
end

-- Okno hotové stavby ------------------------------------------------------------------------------
local window: any = nil
local windowModel: Model? = nil
local function closeWindow()
	if window then
		window:Destroy()
		window, windowModel = nil, nil
		if Stav.vstup() == "gamepad" then
			GuiService.SelectedObject = nil
		end
		if Karta.priZmene then
			Karta.priZmene(false)
		end
	end
end
Karta.zavri = closeWindow
function Karta.otevreno(): boolean
	return window ~= nil
end

local function needRow(parent: Instance, position: UDim2, need: { [string]: number })
	local row = holder(parent, position, UDim2.new(1, 0, 0, 24))
	Styl.rada(row, 6, Enum.HorizontalAlignment.Left)
	for order, id in Stav.modul("Suroviny").ORDER do
		if need[id] then
			local enough = Stav.mam(id) >= need[id]
			local chip = box(row, UDim2.new(), UDim2.fromOffset(66, 24), if enough then Styl.GREEN:Lerp(Styl.CREAM, 0.45) else Styl.CREAM, 0, 7)
			chip.LayoutOrder = order
			Ikony.nakresli(chip, UDim2.fromOffset(5, 2), 20, id)
			text(chip, UDim2.fromOffset(30, 0), UDim2.new(1, -32, 1, 0), 16, Styl.DARK, tostring(need[id]), "l")
		end
	end
end

local function upgradeLine(parent: Instance, model: Model, plan: any, index: number)
	local upgrade, level = plan.upgrades[index], model:GetAttribute("Uroven") or 0
	local active = Stav.faze(model)
	local line = box(parent, UDim2.new(), UDim2.new(1, -10, 0, 92), if index <= level then Styl.GREEN:Lerp(Styl.CREAM, 0.55) else Styl.SAND, 0, 12)
	line.LayoutOrder = index
	text(line, UDim2.fromOffset(14, 6), UDim2.new(1, -170, 0, 26), 22, Styl.DARK, upgrade.name, "l")
	local info = text(line, UDim2.fromOffset(14, 32), UDim2.new(1, -170, 0, 22), 16, Styl.BROWN, upgrade.info or "", "l")
	info.TextTruncate = Enum.TextTruncate.AtEnd
	if index > level then
		needRow(line, UDim2.fromOffset(14, 60), upgrade.need)
	end
	local isNext = index == level + 1 and Stav.moje(model)
	local enough = Stav.penize() >= upgrade.price
	local label = if index <= level then "BUILT"
		elseif active == #plan.stages + index then "IN PROGRESS"
		elseif isNext and upgrade.price == 0 then "UPGRADE"
		elseif isNext then Styl.cislo(upgrade.price)
		else "LATER"
	local can = isNext and not active and enough
	local buy = button(line, UDim2.new(1, -146, 0, 20), UDim2.fromOffset(134, 52), if can then Styl.GREEN elseif index <= level then Styl.CREAM else Styl.GREY, if #label > 8 then 17 else 22, label, function()
		if can then
			Stav.nauc("z_vylepseni")
			Stav.posli("upgrade", model.Name)
			closeWindow()
		end
	end)
	if isNext and not active and upgrade.price > 0 then
		buy.Text = ""
		local row = holder(buy, UDim2.new(), UDim2.fromScale(1, 1))
		Styl.rada(row, 6)
		Styl.mince(row, UDim2.new(), 28)
		text(row, UDim2.new(), UDim2.new(0, 0, 1, 0), 23, Styl.DARK, label).AutomaticSize = Enum.AutomaticSize.X
	end
	return if can then buy else nil
end

function Karta.detail(model: Model)
	closeWindow()
	local plan = Stav.plan(model)
	local mine = Stav.moje(model)
	local small = gui.AbsoluteSize.Y < 500
	local height = if small then 390 else 500
	window = box(gui, UDim2.fromScale(0.5, 0.58), UDim2.fromOffset(780, height), Styl.CREAM, 4, 20)
	window.AnchorPoint, window.Active, window.ZIndex = Vector2.new(0.5, 0.5), true, 10
	windowModel = model
	make("UIScale", window, { Scale = math.min(1.25, gui.AbsoluteSize.X / 810, gui.AbsoluteSize.Y / (height + 26)) })
	Styl.tween(window, 0.3, Enum.EasingStyle.Back, { Position = UDim2.fromScale(0.5, 0.5) })

	local paper = Styl.papir(window, UDim2.fromOffset(14, 14), UDim2.new(0, 290, 1, if mine then -86 else -28), 290, height - 80, 12)
	local view = make("ViewportFrame", paper, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
	task.defer(Obrazek.kresli, view, plan, model:GetAttribute("Uroven") or 0)
	text(paper, UDim2.fromOffset(10, 6), UDim2.fromOffset(200, 24), 20, Styl.GOLD, string.format("%d × %d", plan.size.X, plan.size.Z), "l", 2).ZIndex = 4

	local title = text(window, UDim2.fromOffset(322, 14), UDim2.new(1, -392, 0, 38), 32, Styl.DARK, plan.name, "l")
	title.TextScaled = true
	make("UITextSizeConstraint", title, { MaxTextSize = 32 })
	local close = button(window, UDim2.new(1, -58, 0, 12), UDim2.fromOffset(46, 44), Styl.RED, 26, "X", closeWindow)
	close.TextColor3, close.Modal = Styl.WHITE, true -- uvolní myš
	local info = text(window, UDim2.fromOffset(322, 54), UDim2.new(1, -340, 0, 40), 17, Styl.BROWN, plan.info, "l")
	info.TextWrapped, info.TextYAlignment = true, Enum.TextYAlignment.Top

	local list = make("ScrollingFrame", window, {
		Position = UDim2.fromOffset(322, 98), Size = UDim2.new(1, -334, 1, -110), BackgroundTransparency = 1,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Styl.BROWN, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	})
	Styl.rada(list, 8, Enum.HorizontalAlignment.Left, true).VerticalAlignment = Enum.VerticalAlignment.Top
	local first: GuiObject? = close
	for index in plan.upgrades do
		first = upgradeLine(list, model, plan, index) or first
	end
	if #plan.upgrades == 0 then
		text(list, UDim2.new(), UDim2.new(1, -10, 0, 60), 20, Styl.BROWN, "No upgrades for this one.")
	end

	if mine then
		local canMove = Stav.modul("Pravidla").canMove(plan)
		button(window, UDim2.new(0, 14, 1, -62), UDim2.fromOffset(140, 48), if canMove then Styl.ORANGE else Styl.GREY, 22, if canMove then "MOVE" else "CAN'T MOVE", function()
			if canMove and Karta.priPresunu then
				closeWindow()
				Karta.priPresunu(model)
			end
		end)
		local sure = false
		local remove
		remove = button(window, UDim2.new(0, 164, 1, -62), UDim2.fromOffset(140, 48), Styl.RED, 22, "REMOVE", function()
			if sure then
				Stav.posli("remove", model.Name)
				closeWindow()
				return
			end
			sure = true
			remove.Text, remove.TextSize = "REALLY REMOVE?", 17
			info.Text, info.TextColor3 = "You get half of the used materials back.", Styl.RED
			task.delay(3, function()
				sure = false
				if remove.Parent then
					remove.Text, remove.TextSize = "REMOVE", 22
					info.Text, info.TextColor3 = plan.info, Styl.BROWN
				end
			end)
		end)
		remove.TextColor3 = Styl.WHITE
	end
	if Stav.vstup() == "gamepad" then
		GuiService.SelectedObject = first
	end
	if Karta.priZmene then
		Karta.priZmene(true)
	end
end
-- Stavba mohla mezitím zmizet.
function Karta.hlidej()
	if windowModel and not windowModel.Parent then
		closeWindow()
	end
end

local function resize()
	local scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.72, 1.1)
	cardScale.Scale, promptScale.Scale = scale, math.max(scale, 0.75)
	-- na mobilu je vpravo dole velké tlačítko, karta uhne doleva
	local x = if Stav.vstup() == "touch" then -30 else 0
	card.Position = UDim2.new(0.5, x, 1, -16)
	prompt.Position = UDim2.new(0.5, x, 1, -20)
end

function Karta.start()
	gui = Stav.vrstva("ZakladnaKartaHud", 5)
	card = box(gui, UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(500, 178), Styl.CREAM, 3, 18)
	card.Name, card.AnchorPoint, card.Visible = "Stavba", Vector2.new(0.5, 1), false
	cardScale = make("UIScale", card, {})
	planText = text(card, UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 18), 16, Color3.fromRGB(150, 98, 54), "", "l")
	stageText = text(card, UDim2.fromOffset(16, 25), UDim2.fromOffset(330, 32), 27, Styl.DARK, "", "l")
	stagePill = text(card, UDim2.new(1, -142, 0, 14), UDim2.fromOffset(128, 30), 17, Styl.WHITE, "")
	stagePill.BackgroundTransparency, stagePill.BackgroundColor3 = 0, Styl.DARK
	Styl.kulate(stagePill, 15)
	local bar = box(card, UDim2.fromOffset(14, 62), UDim2.new(1, -28, 0, 24), Styl.DARK, 0, 12)
	fill = box(bar, UDim2.new(), UDim2.fromScale(0, 1), Styl.GREEN, 0, 12)
	percentText = text(bar, UDim2.new(), UDim2.fromScale(1, 1), 16, Styl.WHITE, "", nil, 2)
	percentText.ZIndex = 2
	chipRow = holder(card, UDim2.fromOffset(10, 94), UDim2.new(1, -20, 0, 46))
	Styl.rada(chipRow, 6)
	hintText = text(card, UDim2.fromOffset(12, 146), UDim2.new(1, -154, 0, 24), 18, Styl.BROWN, "", "l")
	-- přesunout nebo zrušit špatně položený náčrt
	manage = make("TextButton", card, { Name = "Upravit", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 145), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Styl.SAND, Text = "" })
	Styl.kulate(manage, 9)
	Styl.okraj(manage, 5, 0)
	Styl.rada(manage, 5)
	Styl.klavesa(manage, UDim2.new(), context:WaitForChild("Detail")).Size = UDim2.fromOffset(22, 20)
	local manageText = text(manage, UDim2.new(), UDim2.fromOffset(0, 26), 15, Styl.DARK, "MOVE / REMOVE")
	manageText.AutomaticSize, manageText.LayoutOrder = Enum.AutomaticSize.X, 2
	manage.Activated:Connect(function()
		if Karta.priOtevreni then
			Karta.priOtevreni()
		end
	end)
	hintText.TextScaled = true
	make("UITextSizeConstraint", hintText, { MaxTextSize = 18 })

	prompt = make("TextButton", gui, { Name = "Vyzva", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(0, 52), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Styl.CREAM, Text = "", Visible = false })
	Styl.kulate(prompt, 26)
	Styl.obrys(prompt, 3)
	Styl.okraj(prompt, 16, 0)
	Styl.rada(prompt, 10)
	promptScale = make("UIScale", prompt, {})
	local detail = context:WaitForChild("Detail") :: InputAction
	Styl.klavesa(prompt, UDim2.new(), detail).BackgroundColor3 = Styl.ORANGE
	promptText = text(prompt, UDim2.new(), UDim2.new(0, 0, 1, 0), 22, Styl.DARK, "")
	promptText.AutomaticSize, promptText.LayoutOrder = Enum.AutomaticSize.X, 2
	;(detail:WaitForChild("Dotyk") :: InputBinding).UIButton = prompt

	marker = make("BillboardGui", gui, { Name = "Zdroj", Size = UDim2.fromOffset(92, 40), StudsOffset = Vector3.new(0, 4, 0), AlwaysOnTop = true, Enabled = false, ResetOnSpawn = false })
	markerBack = box(marker, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Styl.CREAM, 3, 17)
	markerText = text(markerBack, UDim2.fromOffset(38, 0), UDim2.new(1, -44, 1, 0), 20, Styl.DARK, "")

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Stav.priZmeneVstupu(resize)
	resize()
end

return Karta
