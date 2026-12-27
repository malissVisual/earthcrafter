-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Obrazovka během stavby: úkol vlevo nahoře, jedna věta dole, co držím vpravo dole a šipka k dalšímu cíli.
-- Styl: výrazný úkol, bílá rada bez rámečku, vše se plynule prolíná.
-- Nic nerozhoduje, jen čte workspace.Site a atributy hráče (Carry, Voda, Dirt, Drzim, StartAt).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DONE_TIME = 3.5 -- jak dlouho svítí DONE (pak se otevře okno z KonecClient)
local NEAR = 7 -- blíž než tohle už šipka není potřeba

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Kousky = require(ReplicatedStorage:WaitForChild("Kousky"))
local MenuData = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("MenuData"))
local Obrazky = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Obrazky")) -- 3D ikonky kroků
local toolModels = ReplicatedStorage:WaitForChild("Nastroje")
local toolEvent = ReplicatedStorage:WaitForChild("ToolEvent")
local site = workspace:WaitForChild("Site")
local cells, ghosts, depot = site:WaitForChild("Cells"), site:WaitForChild("Ghosts"), site:WaitForChild("Depot")
local benches = workspace:WaitForChild("PracovniStoly")
local marks = site:WaitForChild("Marks") -- kolíky, volné mají atribut Volny (server, modul Koliky)
local machinePad = workspace:WaitForChild("Stroj"):WaitForChild("Plosina")
local well = workspace:WaitForChild("Studna"):WaitForChild("Kolize")

-- Kreslení ----------------------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local BOLD, MEDIUM = Font.new(FAMILY, Enum.FontWeight.Bold), Font.new(FAMILY, Enum.FontWeight.Medium)

local gui = Instance.new("ScreenGui")
gui.Name = "CistyHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local scales: { UIScale } = {}
local function group(name: string, anchor: Vector2, position: UDim2, size: UDim2): CanvasGroup
	local frame = Instance.new("CanvasGroup")
	frame.Name = name
	frame.AnchorPoint, frame.Position, frame.Size = anchor, position, size
	frame.BackgroundTransparency = 1
	frame.GroupTransparency = 1
	frame.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	table.insert(scales, scale)
	return frame
end

local function write(parent: Instance, position: UDim2, size: UDim2, textSize: number, font: Font, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = position, size
	label.FontFace, label.TextSize, label.TextColor3, label.TextXAlignment = font, textSize, WHITE, align
	label.Text = ""
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.Transparency = 1, Color3.new(0, 0, 0), 0.65
	stroke.Parent = label
	return label
end

local LEFT, CENTER, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- úkol: tmavá kartička s ikonkou kroku, názvem a ukazatelem (přání majitele, má být vidět)
local OUTLINE, PLATE = Color3.fromRGB(52, 29, 17), Color3.fromRGB(65, 38, 24)
local HEAVY = Font.new(FAMILY, Enum.FontWeight.ExtraBold)
local function plate(parent: Instance, position: UDim2, size: UDim2, color: Color3, radius: UDim, border: number): Frame
	local frame = Instance.new("Frame")
	frame.Position, frame.Size = position, size
	frame.BackgroundColor3, frame.BorderSizePixel = color, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = frame
	if border > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color = border, OUTLINE
		stroke.Parent = frame
	end
	frame.Parent = parent
	return frame
end
local function shade(frame: Frame, light: Color3, dark: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(light, dark)
	gradient.Parent = frame
end
local function bold(label: TextLabel)
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Thickness, stroke.Color, stroke.Transparency = 2, OUTLINE, 0
end

local task_ = group("Ukol", Vector2.zero, UDim2.fromOffset(14, 10), UDim2.fromOffset(284, 82))
local board = plate(task_, UDim2.fromOffset(4, 4), UDim2.fromOffset(274, 72), WHITE, UDim.new(0, 14), 0)
;(require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Zem")) :: any).earth(board, "deska") -- společný vzhled UI
local taskCircle = plate(task_, UDim2.fromOffset(13, 13), UDim2.fromOffset(54, 54), WHITE, UDim.new(1, 0), 1)
shade(taskCircle, Color3.fromRGB(255, 214, 96), Color3.fromRGB(240, 150, 44))
local taskIcon = Instance.new("ImageLabel")
taskIcon.AnchorPoint, taskIcon.Position, taskIcon.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.84, 0.84)
taskIcon.BackgroundTransparency, taskIcon.ScaleType = 1, Enum.ScaleType.Fit
taskIcon.Parent = taskCircle
local stepText = write(task_, UDim2.fromOffset(79, 10), UDim2.fromOffset(124, 18), 15, HEAVY, LEFT)
stepText.TextColor3 = Color3.fromRGB(255, 220, 102)
bold(stepText)
local taskText = write(task_, UDim2.fromOffset(79, 28), UDim2.fromOffset(188, 25), 22, HEAVY, LEFT)
taskText.TextScaled = true
local taskTextLimit = Instance.new("UITextSizeConstraint")
taskTextLimit.MaxTextSize = 22
taskTextLimit.Parent = taskText
bold(taskText)
local taskBar = plate(task_, UDim2.fromOffset(79, 58), UDim2.fromOffset(186, 8), Color3.fromRGB(24, 17, 13), UDim.new(1, 0), 0)
local taskFill = plate(taskBar, UDim2.new(), UDim2.fromScale(0, 1), WHITE, UDim.new(1, 0), 0)
shade(taskFill, Color3.fromRGB(112, 225, 174), Color3.fromRGB(43, 175, 130))
local taskPercent = write(task_, UDim2.fromOffset(205, 10), UDim2.fromOffset(60, 18), 16, HEAVY, RIGHT)
bold(taskPercent)

-- velký text uprostřed nahoře (odpočet) a DONE
local top = group("Odpocet", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 16), UDim2.fromOffset(500, 44))
local topText = write(top, UDim2.new(), UDim2.fromScale(1, 1), 28, BOLD, CENTER)
local done = group("Hotovo", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.4), UDim2.fromOffset(700, 190))
write(done, UDim2.new(), UDim2.new(1, 0, 0, 84), 80, BOLD, CENTER).Text = "DONE"
local doneName = write(done, UDim2.fromOffset(0, 84), UDim2.new(1, 0, 0, 32), 26, MEDIUM, CENTER)
local doneBest = write(done, UDim2.fromOffset(0, 126), UDim2.new(1, 0, 0, 50), 18, MEDIUM, CENTER)

-- jedna věta: co mám teď udělat
local hint = group("Rada", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -24), UDim2.fromOffset(560, 60))
local hintText = write(hint, UDim2.fromOffset(4, 3), UDim2.new(1, -8, 1, -6), 21, BOLD, CENTER)
hintText.TextWrapped = true
hintText.TextScaled = true
local hintLimit = Instance.new("UITextSizeConstraint")
hintLimit.MaxTextSize = 24
hintLimit.Parent = hintText
local hintStroke = hintText:FindFirstChildOfClass("UIStroke") :: UIStroke
hintStroke.Transparency = 0.1
hintStroke.Thickness = 2

-- co držím (na mobilu se klepnutím odloží)
local held = group("Drzim", Vector2.new(1, 1), UDim2.new(1, -20, 1, -18), UDim2.fromOffset(320, 84))
local heldName = write(held, UDim2.fromOffset(0, 22), UDim2.new(1, -92, 0, 26), 22, BOLD, RIGHT)
local heldInfo = write(held, UDim2.fromOffset(0, 47), UDim2.new(1, -92, 0, 18), 14, MEDIUM, RIGHT)
heldInfo.TextTransparency = 0.25
local heldView = Instance.new("ViewportFrame")
heldView.AnchorPoint, heldView.Position, heldView.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromOffset(84, 84)
heldView.BackgroundTransparency = 1
heldView.Ambient, heldView.LightColor, heldView.LightDirection = Color3.fromRGB(190, 190, 190), WHITE, Vector3.new(-1, -1, -0.5)
heldView.Parent = held
local dropButton = Instance.new("TextButton")
dropButton.Text, dropButton.BackgroundTransparency, dropButton.Size = "", 1, UDim2.fromScale(1, 1)
dropButton.Parent = held
dropButton.Activated:Connect(function()
	if player:GetAttribute("Carry") then
		toolEvent:FireServer(nil)
	end
end)

-- šipka k cíli
-- Výrazná: tmavá cedulka se zlatým okrajem a velká zlatá šipka (přání majitele, dřív ji nebylo vidět).
local GOLD = Color3.fromRGB(255, 208, 74)
local marker = group("Sipka", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, 116))
local sign = plate(marker, UDim2.new(0.5, 0, 0, 4), UDim2.fromOffset(0, 54), PLATE, UDim.new(0, 14), 3)
sign.AnchorPoint, sign.AutomaticSize, sign.BackgroundTransparency = Vector2.new(0.5, 0), Enum.AutomaticSize.X, 0.1
;(sign:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = GOLD
do
	local space = Instance.new("UIPadding")
	space.PaddingLeft, space.PaddingRight = UDim.new(0, 18), UDim.new(0, 18)
	space.Parent = sign
	local rows = Instance.new("UIListLayout")
	rows.HorizontalAlignment, rows.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	rows.SortOrder = Enum.SortOrder.LayoutOrder
	rows.Parent = sign
end
local markerName = write(sign, UDim2.new(), UDim2.fromOffset(0, 27), 25, HEAVY, CENTER)
local markerFar = write(sign, UDim2.new(), UDim2.fromOffset(0, 18), 17, HEAVY, CENTER)
markerName.AutomaticSize, markerFar.AutomaticSize = Enum.AutomaticSize.X, Enum.AutomaticSize.X
markerFar.LayoutOrder, markerFar.TextColor3 = 1, GOLD
local arrow = Instance.new("Frame")
arrow.AnchorPoint, arrow.Position, arrow.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(160, 87), UDim2.fromOffset(44, 44)
arrow.BackgroundTransparency = 1
arrow.Parent = marker
for layer, border in { 3, 0 } do -- nejdřív tmavý okraj, na něm zlatá šipka
	for _, side in { -1, 1 } do
		local bar = plate(arrow, UDim2.fromScale(0.5, 0.5 + side * 0.16), UDim2.fromOffset(28 + 2 * border, 8 + 2 * border), if border > 0 then OUTLINE else GOLD, UDim.new(1, 0), 0)
		bar.AnchorPoint, bar.Rotation, bar.ZIndex = Vector2.new(0.5, 0.5), side * -45, layer
	end
end

-- Plynulé prolínání --------------------------------------------------------------------------
local wantShown: { [CanvasGroup]: boolean } = {}
local nextText: { [TextLabel]: string } = {}
local function say(label: TextLabel, text: string)
	nextText[label] = text
end
local function fade(delta: number)
	local speed = math.min(1, delta * 12)
	for frame, shown in wantShown do
		-- Když se mění věta, nejdřív zmizí stará a pak se objeví nová.
		local changing = false
		for label, text in nextText do
			if label.Parent == frame and label.Text ~= text then
				changing = true
				if frame.GroupTransparency > 0.9 then
					label.Text = text
				end
			end
		end
		local goal = if shown and not changing then 0 else 1
		frame.GroupTransparency += (goal - frame.GroupTransparency) * speed
		if math.abs(goal - frame.GroupTransparency) < 0.01 then
			frame.GroupTransparency = goal
		end
		frame.Visible = frame.GroupTransparency < 0.995 or shown
	end
end

-- Obrázek toho, co držím --------------------------------------------------------------------
local shownItem = ""
local function showItem(id: string, model: Instance?)
	if shownItem == id then
		return
	end
	shownItem = id
	heldView:ClearAllChildren()
	if not model then
		return
	end
	local copy = Instance.new("Model")
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			part:Clone().Parent = copy
		end
	end
	copy.Parent = heldView
	local frame, size = copy:GetBoundingBox()
	local axes = { { size.X, frame.RightVector }, { size.Y, frame.UpVector }, { size.Z, frame.LookVector } }
	table.sort(axes, function(a, b)
		return a[1] < b[1]
	end)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local distance = axes[3][1] * 0.58 / math.tan(math.rad(10))
	camera.CFrame = CFrame.lookAt(frame.Position + axes[1][2] * distance, frame.Position, axes[3][2]) * CFrame.Angles(0, 0, math.rad(40))
	camera.Parent = heldView
	heldView.CurrentCamera = camera
end

-- Kam dál --------------------------------------------------------------------------------------
-- always = šipka svítí, i když u cíle stojím. cell = kostka, která bliká, protože se jí má začít.
type Goal = { at: Vector3?, name: string, text: string, always: boolean?, cell: Instance?, walk: { Vector3 }? } -- walk = kam vedou tečky po zemi (zkouší se popořadě)

local function materialName(id: string): string
	return Stavby.MATERIALS[id].name
end

local function nearest(from: Vector3, list: { { at: Vector3, id: string } }): { at: Vector3, id: string }?
	local best, bestFar = nil, math.huge
	for _, item in list do
		local far = (item.at - from).Magnitude
		if far < bestFar then
			best, bestFar = item, far
		end
	end
	return best
end

local cellFilter = OverlapParams.new()
cellFilter.FilterType = Enum.RaycastFilterType.Include
cellFilter.FilterDescendantsInstances = { cells }
cellFilter.MaxParts = 1

local function digGoal(from: Vector3, hold: string): Goal
	if site:GetAttribute("DigStage") == "Grass" then
		local best: Vector3?, bestFar = nil, math.huge
		local grass = site:FindFirstChild("Trava")
		for _, patch in if grass then grass:GetChildren() else {} do
			local far = ((patch :: BasePart).Position - from).Magnitude
			if far < bestFar then
				best, bestFar = (patch :: BasePart).Position, far
			end
		end
		return { at = best and best + Vector3.new(0, 2.4, 0), name = "Cut here", text = `{hold} to cut the tall grass`, always = true }
	end
	if (player:GetAttribute("Dirt") or 0) >= Vylepseni.value(player, "batoh") then
		return { at = machinePad.Position + Vector3.new(0, 5, 0), name = "Dirt Machine", text = "Bag full. Stand by the Dirt Machine to sell the dirt" }
	end
	local stairs = site:GetAttribute("DigStage") == "Stairs"
	local text = if stairs then `{hold} to dig the blue ground, the stairs go there` else `{hold} to dig inside the white lines`
	-- Šipka ukazuje na začátku kroku, u schodů pořád, a když už zbývá jen pár kostek nebo žádná není poblízku.
	local all = cells:GetChildren()
	local nearby = #workspace:GetPartBoundsInRadius(from, 11, cellFilter) > 0
	local show = stairs or (site:GetAttribute("Progress") or 0) < 0.06 or #all < 120 or not nearby
	local best: BasePart?, bestScore = nil, math.huge
	if show then
		for _, cell in all do
			if cell:IsA("BasePart") and (cell.Name == "Stair") == stairs then
				-- nejdřív to, co je nahoře, kope se odshora
				local score = (cell.Position - from).Magnitude - cell.Position.Y * 2.5
				if score < bestScore then
					best, bestScore = cell, score
				end
			end
		end
	end
	return { at = best and best.Position + Vector3.new(0, 1.6, 0), name = "Dig here", text = text, always = true, cell = best }
end

-- Kam si má hráč stoupnout: před stůl nebo hromadu (z té strany, kde je jáma), u obrysu na zem pod ním.
local floorRay = RaycastParams.new()
floorRay.RespectCanCollide = true
local function inFront(at: Vector3): { Vector3 }
	local pit: CFrame? = site:GetAttribute("Jama")
	local way = if pit then (pit.Position - at) * Vector3.new(1, 0, 1) else Vector3.xAxis
	local base = Vector3.new(at.X, if pit then pit.Position.Y + 0.5 else at.Y, at.Z)
	return { base + way.Unit * 4, base + way.Unit * 6 }
end
local function below(at: Vector3, from: Vector3): { Vector3 }
	local list = {}
	local side = (from - at) * Vector3.new(1, 0, 1)
	for _, shift in { 0, 3 } do
		local point = at + (if side.Magnitude > 1 then side.Unit * shift else Vector3.zero)
		local hit = workspace:Raycast(point + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), floorRay)
		if hit then
			table.insert(list, hit.Position + Vector3.new(0, 0.5, 0))
		end
	end
	return list
end

local function buildGoal(from: Vector3, press: string, hold: string, drop: string): Goal
	local carry: string? = player:GetAttribute("Carry")
	if carry then
		local list = {}
		if Stavby.MATERIALS[carry].makes then
			for _, bench in benches:GetChildren() do
				local on = bench:GetAttribute("Material")
				if on == nil or on == carry then
					table.insert(list, { at = bench:GetPivot().Position + Vector3.new(0, 7.5, 0), id = "", what = bench })
				end
			end
			local item = nearest(from, list)
			if not item then
				return { name = "", text = `The workbenches are full. {drop} to put the {materialName(carry)} down` }
			end
			return { at = item and item.at, name = "Workbench", text = `Look at the workbench and {press} to put the {materialName(carry)} on it`, cell = item and item.what, walk = item and inFront(item.at) }
		end
		for _, ghost in ghosts:GetChildren() do
			if ghost:GetAttribute("Material") == carry then
				for _, part in ghost:GetChildren() do
					if part:IsA("BasePart") then
						table.insert(list, { at = part.Position + Vector3.new(0, 1.5, 0), id = "", what = part })
					end
				end
			end
		end
		if carry == "hlina" then
			-- hlína se klade odspodu, šipka proto vede jen na nejnižší volné pláty
			local low = math.huge
			for _, spot in list do
				low = math.min(low, spot.at.Y)
			end
			for index = #list, 1, -1 do
				if list[index].at.Y > low + 0.6 then
					table.remove(list, index)
				end
			end
		end
		local item = nearest(from, list)
		if item then
			local burns = carry == "pochoden"
			return { at = item.at, name = if burns then "Light it" else `{materialName(carry)} here`, text = if burns then `Look at the fireplace and {press} to light it` else `Place the {materialName(carry)} on the outline, hold and aim to place more`, cell = item.what, walk = below(item.at, from) }
		end
		if table.find(string.split(site:GetAttribute("Pristi") or "", ","), carry) then
			return { name = "", text = `The {materialName(carry)} is for the next step. Keep it, or {drop} to put it down` }
		end
		return { name = "", text = `No more {materialName(carry)} needed now. {drop} to put it down` }
	end

	-- Prázdné ruce a volný kolík: zatlouct ho kladivem (kladivo se vezme samo).
	local loose = {}
	for _, stake in marks:GetChildren() do
		if stake:IsA("BasePart") and stake:GetAttribute("Volny") then
			table.insert(loose, { at = stake.Position + Vector3.new(0, 2.5, 0), id = "", what = stake })
		end
	end
	local stake = nearest(from, loose)
	if stake then
		return { at = stake.at, name = "Stake", text = `Hammer the stakes in: look at a loose stake and {hold}`, cell = stake.what, walk = below(stake.at, from) }
	end

	-- Prázdné ruce: nejdřív rozdělaná práce na stole, pak hromada.
	-- Počítá se jen to, co jde teď položit. Prkno, které čeká na kládu pod sebou, by hráče jen zdrželo.
	local needed = {}
	for _, ghost in ghosts:GetChildren() do
		if ghost:FindFirstChildWhichIsA("BasePart") then
			needed[ghost:GetAttribute("Material") or ""] = true
		end
	end
	local list = {}
	for _, bench in benches:GetChildren() do
		local on = bench:GetAttribute("Material")
		if on and needed[Stavby.madeOf(on)] then
			table.insert(list, { at = bench:GetPivot().Position + Vector3.new(0, 7.5, 0), id = on, what = bench })
		end
	end
	local item = nearest(from, list)
	if item then
		local text = if Stavby.MATERIALS[item.id].makes then `Look at the workbench and {hold} to work the {materialName(item.id)}` else `Look at the workbench and {press} to take the {materialName(item.id)}`
		return { at = item.at, name = "Workbench", text = text, cell = item.what, walk = inFront(item.at) }
	end
	for _, pile in depot:GetChildren() do
		if pile:GetAttribute("Needed") and not pile:GetAttribute("Pristi") then -- hromada jen na další krok až níž
			table.insert(list, { at = pile:GetPivot().Position + Vector3.new(0, 7.5, 0), id = pile.Name, what = pile })
		end
	end
	-- Co leží na zemi a dá se teď položit na stavbu.
	local ground = site:FindFirstChild("Odlozeno")
	for _, thing in if ground then ground:GetChildren() else {} do
		if thing.Name ~= "zebrik" and needed[Stavby.madeOf(thing.Name)] then
			table.insert(list, { at = thing:GetPivot().Position + Vector3.new(0, 2.5, 0), id = thing.Name, what = thing, lies = true })
		end
	end
	item = nearest(from, list)
	if item and item.lies then
		return { at = item.at, name = materialName(item.id), text = `Look at the {materialName(item.id)} on the ground and {press} to pick it up`, cell = item.what, walk = { item.at - Vector3.new(0, 2, 0) } }
	elseif item then
		local name = materialName(Stavby.rawOf(item.id))
		return { at = item.at, name = name, text = if Stavby.rawOf(item.id) ~= item.id then `Take {name} from the pile, a workbench turns them into {materialName(item.id)}` else `Look at the pile and {press} to take {name}`, cell = item.what, walk = inFront(item.at) }
	end
	-- Na teď není co dělat: připravit na stole materiál pro další krok (atribut Site.Pristi a hromady s Pristi, nastavuje KopaniServer).
	local soon = {}
	for _, id in string.split(site:GetAttribute("Pristi") or "", ",") do
		soon[id] = id ~= ""
	end
	local early = {}
	for _, bench in benches:GetChildren() do
		local on = bench:GetAttribute("Material")
		if on and Stavby.MATERIALS[on].makes and soon[Stavby.madeOf(on)] then
			table.insert(early, { at = bench:GetPivot().Position + Vector3.new(0, 7.5, 0), id = on, what = bench })
		end
	end
	item = nearest(from, early)
	if item then
		local made = materialName(Stavby.madeOf(item.id))
		return { at = item.at, name = "Workbench", text = `Prepare {made} for the next step: look at the workbench and {hold} to work it`, cell = item.what, walk = inFront(item.at) }
	end
	for _, pile in depot:GetChildren() do
		if pile:GetAttribute("Needed") and pile:GetAttribute("Pristi") and soon[pile.Name] then
			table.insert(early, { at = pile:GetPivot().Position + Vector3.new(0, 7.5, 0), id = pile.Name, what = pile })
		end
	end
	item = nearest(from, early)
	if item then
		local name = materialName(Stavby.rawOf(item.id))
		return { at = item.at, name = name, text = `Prepare {materialName(item.id)} for the next step at the workbench: take {name} from the pile`, cell = item.what, walk = inFront(item.at) }
	end
	return { name = "", text = if #ghosts:GetChildren() > 0 then "Your friends carry the rest, give them a hand" else "" }
end

-- Žebřík: kdo ho nese, tomu šipka ukáže nejbližší stěnu. Když v hluboké jámě žádný není, pošle hráče ke stojanu.
local ladderStand = workspace:WaitForChild("StojanZebriku"):WaitForChild("Podstavec")
local function ladderGoal(phase: string?, from: Vector3, press: string): Goal?
	local building, pit = site:GetAttribute("Building") or "", site:GetAttribute("Jama")
	local def = Stavby.LIST[building]
	if not def or not pit or (phase ~= "Dig" and phase ~= "Build") then
		return nil
	end
	local at = pit:PointToObjectSpace(from)
	if player:GetAttribute("Carry") == "zebrik" then
		local spot = Stavby.ladderSpot(building, at.X, at.Z, 60)
		return { at = spot and pit:PointToWorldSpace(Vector3.new(spot.x, 1.5, spot.z)), name = "Ladder", text = `Look at the edge of the pit and {press} to place the ladder` }
	end
	local folder = site:FindFirstChild("Zebriky")
	local deep = phase == "Build" or (site:GetAttribute("Progress") or 0) > 0.2
	local free = not player:GetAttribute("Carry")
	if not def.plan or not site:GetAttribute("Zebriky") or not deep or not free or at.Y < 1 or not folder or #folder:GetChildren() > 0 then
		return nil
	end
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Carry") == "zebrik" then
			return nil -- kamarád už ho nese
		end
	end
	return { at = ladderStand.Position + Vector3.new(0, 6, 0), name = "Ladders", text = `Look at the ladders and {press} to take one` }
end

local function findGoal(phase: string?, from: Vector3): Goal
	local input = UserInputService.PreferredInput
	local press = if input == Enum.PreferredInput.Touch then "tap the button" elseif input == Enum.PreferredInput.Gamepad then "press R2" else "click"
	local hold = if input == Enum.PreferredInput.Touch then "hold the button" elseif input == Enum.PreferredInput.Gamepad then "hold R2" else "hold the left mouse button"
	if player:GetAttribute("VLobby") or phase == "Choose" then
		return { name = "", text = "" } -- v lobby žádná šipka ani věta, kruhy mají vlastní nápisy (přání majitele)
	end
	local ladder = ladderGoal(phase, from, press)
	if ladder then
		return ladder
	end
	if phase == "Dig" then
		return digGoal(from, "H" .. hold:sub(2))
	elseif phase == "Build" then
		-- V tutoriálu se hráč po kopání naučí prodat hlínu, i když batoh ještě není plný.
		local def = Stavby.LIST[site:GetAttribute("Building") or ""]
		if def and def.tutorial and (site:GetAttribute("Step") or 1) > 1 and (player:GetAttribute("Dirt") or 0) > 0 and not player:GetAttribute("Carry") then
			return { at = machinePad.Position + Vector3.new(0, 5, 0), name = "Dirt Machine", text = "Stand by the Dirt Machine to sell your dirt", walk = { machinePad.Position + Vector3.new(0, 1, 0) } }
		end
		return buildGoal(from, press, hold, if input == Enum.PreferredInput.Touch then "Tap the item" elseif input == Enum.PreferredInput.Gamepad then "D-Pad Down" else "Right-click")
	elseif phase == "Water" then
		if player:GetAttribute("Voda") then
			return { at = (site:GetAttribute("Jama") :: CFrame):PointToWorldSpace(Stavby.poolSpot(site:GetAttribute("Building"))), name = "Pool", text = `Look at the pool and {press} to pour` }
		end
		return { at = well.Position + Vector3.new(0, 5, 0), name = "Well", text = `Look at the well and {press} to fill your bucket` }
	end
	return { name = "", text = "" }
end

-- Kdo kolik udělal v tomhle kole (leaderstats počítají od připojení, proto se pamatuje začátek).
local startStats: { [Player]: { [string]: number } } = {}
local function stat(who: Player, name: string): number
	local stats = who:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value then (value :: IntValue).Value else 0
end
local function startRound()
	table.clear(startStats)
	for _, who in Players:GetPlayers() do
		startStats[who] = { Dug = stat(who, "Dug"), Built = stat(who, "Built") }
	end
end
local function best(name: string): string
	local winner, amount = nil, 0
	for _, who in Players:GetPlayers() do
		local made = stat(who, name) - (if startStats[who] then startStats[who][name] else 0)
		if made > amount then
			winner, amount = who, made
		end
	end
	return if winner then `{winner.DisplayName}  {amount}` else "nobody"
end

-- Obnovování -----------------------------------------------------------------------------------------
local goal: Goal = { name = "", text = "" }
local lastPhase: string? = nil
local doneUntil = 0

local function refresh()
	local phase = site:GetAttribute("Phase")
	local building = Stavby.LIST[site:GetAttribute("Building") or ""]
	local endsAt = site:GetAttribute("EndsAt")
	local left = if endsAt then math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())) else nil
	if phase ~= lastPhase then
		if lastPhase == nil or lastPhase == "Choose" or lastPhase == "Show" then
			startRound()
		end
		if phase == "Show" then
			doneUntil = os.clock() + DONE_TIME
		end
		lastPhase = phase
	end
	-- Když je otevřené menu nebo strom, dole a uprostřed nic nepřekáží.
	local menuHud = playerGui:FindFirstChild("MenuHud")
	local window = menuHud and menuHud:FindFirstChild("Okno")
	local busy = window ~= nil and (window :: Frame).Visible
	local away = player:GetAttribute("VLobby") == true -- odešel do lobby, kamarádi staví dál
	local working = (phase == "Dig" or phase == "Build" or phase == "Water") and not away

	wantShown[task_] = working
	if working then
		stepText.Text = `STEP {site:GetAttribute("Step") or 1} / {site:GetAttribute("Steps") or 1}`
		say(taskText, site:GetAttribute("StepName") or "")
		local icon = if phase == "Dig" then "kopat" elseif phase == "Water" then "voda" elseif site:GetAttribute("Step") == 1 then "koliky" else "stavet"
		taskIcon.Image = Obrazky[icon] or ""
	end

	local startAt = player:GetAttribute("StartAt")
	local startIn = if startAt then math.ceil(startAt - workspace:GetServerTimeNow()) else 0
	wantShown[top] = startIn > 0 and not busy
	if startIn > 0 then
		topText.Text = `Starting in {startIn}`
	end
	wantShown[done] = false -- konec stavby ukazuje KonecClient.Oblet (BUILD COMPLETE!)
	if phase == "Show" then
		doneName.Text = if building then building.name else ""
		doneBest.Text = `Best digger  {best("Dug")}\nBest builder  {best("Built")}`
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	goal = if root and not player:GetAttribute("NaZakladne") then findGoal(phase, root.Position) else { name = "", text = "" }
	wantShown[hint] = goal.text ~= "" and not busy
	if goal.text ~= "" then
		say(hintText, goal.text)
	end

	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local key = if touch then "Tap to" elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "D-Pad Down" else "Right-click"
	local carry: string? = player:GetAttribute("Carry")
	local tool: string? = player:GetAttribute("Drzim")
	local item, name, info, model = "", "", "", nil
	if carry then
		item, name, info = "m_" .. carry, `{materialName(carry)}  {player:GetAttribute("CarryCount") or 0}`, `{key}  drop`
	elseif tool and working then
		item, model = "t_" .. tool, toolModels:FindFirstChild(tool)
		name = if tool == "kbelik" then "Bucket" else Stavby.TOOLS[tool] or ""
		info = if tool == "kbelik" and player:GetAttribute("Voda") then "Full" else ""
	end
	wantShown[held] = item ~= "" and not busy
	if item ~= "" then
		say(heldName, name)
		say(heldInfo, info)
		if shownItem ~= item and held.GroupTransparency > 0.85 then
			if carry then
				local def = Stavby.MATERIALS[carry]
				model = Instance.new("Model")
				local part = Instance.new("Part")
				part.Size, part.Color, part.Material = def.size, def.color, def.material
				part.Parent = model
				Kousky.dress(part, carry)
			end
			showItem(item, model)
		elseif shownItem ~= item then
			wantShown[held] = false -- nejdřív zmizí stará věc
		end
	end

	local size = gui.AbsoluteSize
	-- Na tabletu je skok od Robloxu větší a výš (kratší strana přes 500 bodů).
	local bottom = if not touch then 18 elseif math.min(size.X, size.Y) > 500 then 225 else 134
	held.Position = UDim2.new(1, -20, 1, -bottom)
	gui:SetAttribute("Dole", bottom) -- čte BatohClient
	local sizes = MenuData.SETTINGS.velikost
	local wanted = sizes.values[player:GetAttribute("Nast_velikost") or sizes.default]
	local zoom = math.clamp(math.min(size.X / 1150, size.Y / 620), 0.6, 1.25) * wanted
	if touch then zoom = math.min(zoom, math.max(0.01, (size.X - 32) / 610)) end
	for _, scale in scales do
		scale.Scale = zoom
	end
	-- Na PC necháme místo pro peníze vlevo a předmět vpravo.
	-- Na telefonu je předmět výš, dole jsou dotykové ovladače.
	-- Na výšku je rada nad tlačítkem PLACE i nad batohem, na šířku mezi páčkou a tlačítkem.
	local portrait = touch and size.Y > size.X
	local margin = if portrait then 16 elseif touch then 230 else 32 + 320 * zoom
	local available = size.X - 2 * margin
	local stacked = not touch and available < 300 * zoom
	if stacked then
		available = size.X - 32
	end
	hint.Size = UDim2.fromOffset(math.clamp(available / zoom, 1, 620), 60)
	hint.Position = UDim2.new(0.5, 0, 1, if portrait then -150 - 150 * zoom elseif stacked then -32 - 150 * zoom else -24)
	gui:SetAttribute("Meritko", zoom) -- čte BatohClient
end

local startMark = Instance.new("Highlight")
startMark.Name = "ZacniTady"
startMark.FillColor, startMark.OutlineColor = GOLD, GOLD
startMark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
startMark.Enabled = false
startMark.Parent = gui

-- Tečky po zemi: jemně ukazují cestu k cíli a vlní se směrem k němu. Vedou skutečnou cestou, i po žebříku.
local PathfindingService = game:GetService("PathfindingService")
local DOTS, DOT_CLEAR = 12, 0.15
local dots: { { part: BasePart, shown: number, at: Vector3? } } = {}
for index = 1, DOTS do
	local part = Instance.new("Part")
	part.Name = "Tecka"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.06, 0.8, 0.8)
	part.Color, part.Material, part.Transparency = Color3.fromRGB(255, 226, 130), Enum.Material.SmoothPlastic, 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = workspace
	dots[index] = { part = part, shown = 0, at = nil }
end
local trail: { Vector3 } = {}
task.spawn(function()
	local path = PathfindingService:CreatePath({ AgentRadius = 1.5, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = true, WaypointSpacing = 2.4 })
	while true do
		task.wait(0.6)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		floorRay.FilterDescendantsInstances = { character, ghosts }
		local points = {}
		if root and goal.walk and site:GetAttribute("Phase") == "Build" then
			for _, target in goal.walk do
				local ok = pcall(function()
					path:ComputeAsync(root.Position, target)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					for _, waypoint in path:GetWaypoints() do
						local hit = workspace:Raycast(waypoint.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), floorRay)
						if hit then
							table.insert(points, hit.Position + Vector3.new(0, 0.05, 0))
						end
					end
					break
				end
			end
		end
		trail = points
	end
end)
local function moveDots(delta: number, from: Vector3?)
	local start, best = 0, math.huge
	for index, point in trail do
		local far = if from then (point - from).Magnitude else math.huge
		if far < best then
			start, best = index, far
		end
	end
	local used = {}
	for index = start + 1, math.min(#trail, start + DOTS) do
		local dot = dots[index % DOTS + 1]
		local place = trail[index]
		used[dot] = true
		if not dot.at or (dot.at - place).Magnitude > 2 then
			if dot.shown > 0.05 then
				used[dot] = nil -- nejdřív zhasne, pak se objeví jinde
			else
				dot.at = place
			end
		else
			dot.at = dot.at:Lerp(place, math.min(1, delta * 6))
		end
		if used[dot] then
			local wave = 0.65 + 0.35 * math.sin(index * 0.9 - os.clock() * 5)
			local goalShown = wave * (1 - 0.7 * (index - start) / DOTS)
			dot.shown += (goalShown - dot.shown) * math.min(1, delta * 8)
		end
	end
	for _, dot in dots do
		if not used[dot] then
			dot.shown = math.max(0, dot.shown - delta * 5)
		end
		dot.part.Transparency = 1 - (1 - DOT_CLEAR) * dot.shown
		if dot.at then
			dot.part.CFrame = CFrame.new(dot.at) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end
end

local shownProgress = 0
local markerAt: Vector3? = nil
RunService.PreRender:Connect(function(delta)
	local progress = math.clamp(site:GetAttribute("Progress") or 0, 0, 1)
	shownProgress += (progress - shownProgress) * math.min(1, delta * 8)
	taskFill.Size = UDim2.fromScale(shownProgress, 1)
	taskFill.Visible = shownProgress >= 0.005
	taskPercent.Text = `{math.floor(shownProgress * 100 + 0.5)}%`
	-- Kostka, kterou se má začít, jemně bliká.
	startMark.Adornee = goal.cell
	startMark.Enabled = goal.cell ~= nil
	startMark.FillTransparency = 0.78 + 0.1 * math.sin(os.clock() * 4)

	-- Šipka: nad cílem ukazuje dolů, mimo obrazovku jede po okraji.
	local camera = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local far = if goal.at and root then ((goal.at - root.Position) * Vector3.new(1, 0, 1)).Magnitude else 0
	moveDots(delta, root and root.Position)
	wantShown[marker] = goal.at ~= nil and goal.name ~= "" and (far > NEAR or goal.always == true) and wantShown[hint] == true
	if goal.at and wantShown[marker] then
		if not markerAt or marker.GroupTransparency > 0.95 then
			markerAt = goal.at
		end
		markerAt = (markerAt :: Vector3):Lerp(goal.at, math.min(1, delta * 10))
		markerName.Text = goal.name
		markerFar.Text = `{math.floor(far / 3.57 + 0.5)} m` -- 1 metr = 3,57 studu
		local size = camera.ViewportSize
		local offset = gui.AbsolutePosition
		local point = camera:WorldToViewportPoint(markerAt :: Vector3)
		local x, y = point.X - size.X / 2, point.Y - size.Y / 2
		if point.Z < 0 then
			x, y = -x, math.abs(y) + size.Y -- cíl je za zády
		end
		local limitX = math.max(1, size.X / 2 - math.min(210, size.X * 0.30))
		local limitY = math.max(1, size.Y / 2 - math.min(120, size.Y * 0.26))
		local over = math.max(math.abs(x) / limitX, math.abs(y) / limitY)
		local angle = 90
		if over > 1 then
			x, y = x / over, math.min(y / over, size.Y / 2 - math.min(210, size.Y * 0.43)) -- dole je místo pro radu
			angle = math.deg(math.atan2(y, x))
		end
		local bob = if over > 1 then 0 else math.sin(os.clock() * 3.5) * 4
		local target = UDim2.fromOffset(size.X / 2 + x - offset.X, math.min(size.Y / 2 + y - offset.Y - 30, size.Y - offset.Y - math.min(150, size.Y * 0.34)) + bob)
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then -- nahoře jsou ikonky menu a peníze
			local wide, high, tablet = gui.AbsoluteSize.X, gui.AbsoluteSize.Y, math.min(size.X, size.Y) > 500
			local zoom, bottom = gui:GetAttribute("Meritko") or 1, gui:GetAttribute("Dole") or 134
			local across = target.X.Offset
			if over > 1 and target.Y.Offset > high - bottom - 160 * zoom then
				across = math.min(across, wide - 60 - 250 * zoom) -- vpravo je batoh a věc v ruce
			end
			local lowest = if across > wide - (if tablet then 332 else 262) then high - (if tablet then 220 else 170) else math.huge -- vpravo dole je tlačítko PLACE
			target = UDim2.fromOffset(across, math.min(math.max(target.Y.Offset, if size.Y > size.X then 190 else 124), lowest))
		end
		marker.Position = if marker.GroupTransparency > 0.95 then target else marker.Position:Lerp(target, math.min(1, delta * 25))
		arrow.Rotation = angle
	end
	fade(delta)
end)

while true do
	refresh()
	task.wait(0.1)
end
