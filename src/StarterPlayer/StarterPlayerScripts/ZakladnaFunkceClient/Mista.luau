-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Místa v hotových stavbách: výzvy (E), cedulky, rostliny na poli, kouř z pece, mlýnské kolo a okna pro pole, loď a sklad.
-- Jednou za vteřinu projde jen blízké stavby. Stav čte z atributů, které píše server.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Ikony = require(UI:WaitForChild("Ikony"))
local Efekt = require(script.Parent:WaitForChild("Efekt"))
local Rybar = require(script.Parent:WaitForChild("Rybar"))
local Zdroje = require(script.Parent:WaitForChild("Zdroje"))
local Zakladna = ReplicatedStorage:WaitForChild("Zakladna")
local Pravidla = require(Zakladna:WaitForChild("Hospodarstvi"))
local Suroviny = require(Zakladna:WaitForChild("Suroviny"))
local Dily = require(Zakladna:WaitForChild("Dily"))

local Mista = {}
local make = Styl.make
local NEAR, WHEEL_NEAR, MAX_WHEELS = 60, 120, 3
local OWN = { mill = true, rain = true, guest = true, furnace = true, farm = true }
local BED = 4.4 -- záhon je tolik studů před místem
local PLANTS = { Vector3.new(-0.75, 0, -2.85), Vector3.new(0.75, 0, -2.85), Vector3.new(-0.75, 0, -BED), Vector3.new(0.75, 0, -BED), Vector3.new(-0.75, 0, -5.95), Vector3.new(0.75, 0, -5.95) }

type Place = { model: Model, spot: BasePart, kind: string, mine: boolean, prompt: ProximityPrompt?, sign: any, signText: TextLabel?, extras: { Instance }, crop: string?, plants: { any } }
local places: { [Instance]: Place } = {}
Mista.mista = places -- pro zkoušky

local function time(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end
Mista.cas = time
local function needText(need: { [string]: number }): string
	local parts = {}
	for _, id in Suroviny.ORDER do
		if need[id] then
			table.insert(parts, `{need[id]} {Suroviny.LIST[id].name}`)
		end
	end
	return table.concat(parts, " + ")
end

-- Co výzva nabízí: (nápis, popis, jde použít, cedulka nad místem) ----------------------------------------
local Texts: { [string]: (spot: Instance) -> (string, string, boolean, string?) } = {}
function Texts.bed()
	return "Sleep", "Rest boost", true
end
function Texts.fire(_)
	return "Cook a meal", needText(Pravidla.fire.need), true
end
function Texts.kitchen(_)
	return "Cook a big meal", needText(Pravidla.kitchen.need), true
end
function Texts.storage(_)
	return "Open", "Storage", true
end
local function coins(what: string)
	return function(spot: Instance): (string, string, boolean, string?)
		local amount = spot:GetAttribute("Mince") or 0
		return `Collect {amount} coins`, what, amount > 0, if spot:GetAttribute("Plno") then `💰 {amount} FULL` elseif amount > 0 then `💰 {amount}` else nil
	end
end
Texts.rain, Texts.guest = coins("Water barrel"), coins("From your guests")
function Texts.mill(spot)
	local rope, amount = spot:GetAttribute("Lano") or 0, spot:GetAttribute("Mince") or 0
	local sign = `{rope} Rope  💰 {amount}`
	return "Collect", `{rope} Rope + {amount} coins`, rope + amount > 0, if spot:GetAttribute("Plno") then sign .. " FULL" else sign
end
function Texts.furnace(spot)
	local ready, waiting = spot:GetAttribute("Hotovo") or 0, spot:GetAttribute("Fronta") or 0
	local left = (spot:GetAttribute("Do") or 0) - workspace:GetServerTimeNow()
	local sign = if ready > 0 then `🧱 {ready} READY` elseif waiting > 0 then `🔥 {time(left)}` else nil
	if ready > 0 then
		return `Take {ready} Bricks`, "Furnace", true, sign
	end
	return if waiting > 0 then "Add more clay" else "Bake bricks", needText(Pravidla.furnace.need) .. ` = {Pravidla.furnace.makes} Bricks`, true, sign
end
function Texts.farm(spot)
	local crop = Pravidla.farm.crops[spot:GetAttribute("Plodina") or ""]
	if not crop then
		return "Plant", needText(Pravidla.farm.need), true, nil
	end
	local left = (spot:GetAttribute("Do") or 0) - workspace:GetServerTimeNow()
	if left <= 0 then
		return "Harvest", crop.name, true, crop.icon .. " READY"
	end
	return "Growing", crop.name, false, `{crop.icon} {time(left)}`
end
function Texts.fish()
	return "Go fishing", "Fishing spot", not Rybar.loviLi()
end
function Texts.lookout()
	return "Look around", "Lookout", true
end
function Texts.shrine()
	return "Pray", "Daily blessing", true
end
function Texts.bench()
	return "Sit down", "Bench", true
end
function Texts.boat()
	return "Take the boat", "Travel around the island", true
end
Mista.Texts = Texts

-- Okno s řádky -----------------------------------------------------------------------------------------
local window: any = nil
local windowSpot: BasePart? = nil
local onWindow: ((open: boolean) -> ())? = nil
function Mista.zavri()
	if window then
		window:Destroy()
		window, windowSpot = nil, nil
		if Stav.vstup() == "gamepad" then
			GuiService.SelectedObject = nil
		end
		if onWindow then
			onWindow(false)
		end
	end
end
function Mista.otevreno(): boolean
	return window ~= nil
end
local function open(spot: BasePart, title: string, rows: number): any
	Mista.zavri()
	local gui = Efekt.vrstva()
	local height = 74 + rows * 66
	window = Styl.box(gui, UDim2.fromScale(0.5, 0.58), UDim2.fromOffset(430, height), Styl.CREAM, 4, 20)
	window.AnchorPoint, window.Active, window.ZIndex, window.Name = Vector2.new(0.5, 0.5), true, 20, "Okno"
	windowSpot = spot
	make("UIScale", window, { Scale = math.min(1.15, gui.AbsoluteSize.Y / (height + 30), gui.AbsoluteSize.X / 470) })
	Styl.tween(window, 0.25, Enum.EasingStyle.Back, { Position = UDim2.fromScale(0.5, 0.5) })
	Styl.text(window, UDim2.fromOffset(18, 12), UDim2.new(1, -90, 0, 40), 29, Styl.DARK, title, "l")
	local close = Styl.button(window, UDim2.new(1, -58, 0, 12), UDim2.fromOffset(46, 42), Styl.RED, 25, "X", Mista.zavri)
	close.TextColor3, close.Modal = Styl.WHITE, true -- uvolní myš
	if Stav.vstup() == "gamepad" then
		GuiService.SelectedObject = close
	end
	if onWindow then
		onWindow(true)
	end
	return window
end
local function row(index: number, icon: string, title: string, info: string, label: string, able: boolean, click: () -> ())
	local line = Styl.box(window, UDim2.fromOffset(14, 62 + (index - 1) * 66), UDim2.new(1, -28, 0, 58), Styl.SAND, 0, 12)
	Styl.text(line, UDim2.fromOffset(6, 0), UDim2.new(0, 48, 1, 0), 34, Styl.WHITE, icon)
	Styl.text(line, UDim2.fromOffset(60, 6), UDim2.new(1, -190, 0, 26), 22, Styl.DARK, title, "l").TextTruncate = Enum.TextTruncate.AtEnd
	Styl.text(line, UDim2.fromOffset(60, 31), UDim2.new(1, -190, 0, 20), 16, Styl.BROWN, info, "l")
	local button = Styl.button(line, UDim2.new(1, -120, 0, 8), UDim2.fromOffset(110, 42), if able then Styl.GREEN else Styl.GREY, 20, label, function()
		if able then
			Mista.zavri()
			click()
		end
	end)
	if index == 1 and Stav.vstup() == "gamepad" then
		GuiService.SelectedObject = button
	end
end

function Mista.oknoPole(place: Place)
	local order = Pravidla.farm.order
	open(place.spot, "What to plant?", #order)
	local can = true
	for id, count in Pravidla.farm.need do
		can = can and Stav.mam(id) >= count
	end
	for index, id in order do
		local crop = Pravidla.farm.crops[id]
		row(index, crop.icon, crop.name, `{time(crop.time)}  •  about {crop.coins} coins`, if can then "PLANT" else needText(Pravidla.farm.need), can, function()
			Stav.posli("use", place.model.Name, "farm", id)
		end)
	end
end

function Mista.cile(place: Place): { { icon: string, title: string, info: string, to: string } }
	local list = { { icon = "🏝️", title = "Main beach", info = "Where you arrive", to = "prichod" } }
	for _, player in Players:GetPlayers() do
		local index = player:GetAttribute("Pozemek")
		if index then
			local me = player == Stav.player
			table.insert(list, if me then 2 else #list + 1, { icon = if me then "🏠" else "🤝", title = if me then "My base" else player.DisplayName .. "'s base", info = "Plot " .. index, to = "pozemek:" .. index })
		end
	end
	for _, model in Stav.vsechnyStavby() do
		local folder = model ~= place.model and model:GetAttribute("Dokonceno") and model:FindFirstChild("Mista")
		for _, spot in if folder then folder:GetChildren() else {} do
			if spot:GetAttribute("Druh") == "boat" and #list < 6 then
				table.insert(list, { icon = "⚓", title = Stav.plan(model).name, info = if Stav.moje(model) then "Your dock" else "Friend's dock", to = "boat:" .. model.Name })
				break
			end
		end
	end
	return list
end
function Mista.oknoLod(place: Place)
	local list = Mista.cile(place)
	open(place.spot, "Where to?", #list)
	for index, item in list do
		row(index, item.icon, item.title, item.info, "GO", true, function()
			Stav.posli("use", place.model.Name, "boat", item.to)
		end)
	end
end

function Mista.oknoSklad(spot: BasePart, limit: number)
	local ids = Suroviny.ORDER
	local lines = math.ceil(#ids / 2)
	open(spot, `Your store: {limit} of each`, math.ceil((lines * 52 + 24) / 66))
	Styl.text(window, UDim2.fromOffset(14, 62 + lines * 52), UDim2.new(1, -28, 0, 30), 17, Styl.BROWN, "Build and upgrade storage to hold more")
	for index, id in ids do
		local def, have = Suroviny.LIST[id], Stav.mam(id)
		local line = Styl.box(window, UDim2.fromOffset(14 + (index - 1) % 2 * 204, 62 + (index - 1) // 2 * 52), UDim2.fromOffset(196, 46), Styl.SAND, 0, 10)
		Ikony.nakresli(line, UDim2.fromOffset(8, 8), 30, id)
		Styl.text(line, UDim2.fromOffset(46, 3), UDim2.new(1, -54, 0, 24), 17, Styl.DARK, def.name, "l")
		Styl.text(line, UDim2.fromOffset(46, 3), UDim2.new(1, -56, 0, 24), 18, if have >= limit then Styl.RED else Styl.BROWN, tostring(have), "r")
		local track = Styl.box(line, UDim2.fromOffset(46, 30), UDim2.new(1, -56, 0, 8), Styl.CREAM, 0, 4)
		if have > 0 then
			Styl.box(track, UDim2.new(), UDim2.fromScale(math.clamp(have / limit, 0.05, 1), 1), def.color, 0, 4)
		end
	end
end

-- Hráč zmáčkl výzvu ------------------------------------------------------------------------------------
local function trigger(place: Place)
	if window then
		return
	elseif place.kind == "farm" and not place.spot:GetAttribute("Plodina") then
		Mista.oknoPole(place)
	elseif place.kind == "boat" then
		Mista.oknoLod(place)
	else
		Stav.posli("use", place.model.Name, place.kind)
	end
end

-- Vzhled místa ---------------------------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local function clearPlants(place: Place)
	for _, plant in place.plants do
		plant.model:Destroy()
	end
	table.clear(place.plants)
	place.crop = nil
end
-- Rostliny z plánu jsou jen ozdoba plnou velikostí. Schovají se a na jejich místech roste to, co hráč zasadil.
local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end
local function bedOf(place: Place): { Vector3 }
	local pieces, spots = place.model:FindFirstChild("Dilky"), place.model:FindFirstChild("Mista")
	local function aim(spot: Instance): Vector3
		return ((spot :: BasePart).CFrame * CFrame.new(0, 0, -BED)).Position
	end
	local found = {}
	for _, piece in if pieces then pieces:GetChildren() else {} do
		if piece:IsA("Model") and piece.Name:sub(1, 5) == "crop_" then
			local frame, size = piece:GetBoundingBox()
			local own, mine = flatDistance(frame.Position, aim(place.spot)), true
			for _, other in if spots then spots:GetChildren() else {} do
				if other:GetAttribute("Druh") == "farm" and other ~= place.spot and flatDistance(frame.Position, aim(other)) < own then
					mine = false
				end
			end
			if mine and own < 3.6 then
				table.insert(found, frame.Position - Vector3.new(0, size.Y / 2, 0))
				for _, part in piece:GetDescendants() do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = 1
					end
				end
			end
		end
	end
	return found
end
local function drawFarm(place: Place)
	local bed = bedOf(place)
	local id = place.spot:GetAttribute("Plodina")
	local crop = Pravidla.farm.crops[id or ""]
	if not crop then
		clearPlants(place)
		return
	end
	if place.crop ~= id then
		clearPlants(place)
		place.crop = id
		rayParams.FilterDescendantsInstances = { place.model:FindFirstChild("Dilky") or place.model }
		for index = 1, math.min(Pravidla.farm.plants, #PLANTS) do
			local ground = bed[index]
			if not ground then
				local top = place.spot.CFrame * PLANTS[index]
				local hit = workspace:Raycast(top + Vector3.new(0, 1, 0), Vector3.new(0, -7, 0), rayParams)
				ground = if hit then hit.Position else top - Vector3.new(0, 2.6, 0)
			end
			local model = Dily.make(crop.piece, CFrame.new(ground) * CFrame.Angles(0, index * 1.7, 0))
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				end
			end
			model.Parent = Efekt.svet()
			local _, size = model:GetBoundingBox()
			table.insert(place.plants, { model = model, ground = ground, turn = index * 1.7, height = size.Y, stage = 0 })
		end
	end
	local from, to = place.spot:GetAttribute("Od") or 0, place.spot:GetAttribute("Do") or 1
	local grown = math.clamp((workspace:GetServerTimeNow() - from) / math.max(1, to - from), 0, 1)
	local stage = 1 + math.floor(grown * 4) -- 1..4 roste, 5 = zralé
	for index, plant in place.plants do
		if plant.stage ~= stage then
			local old = if plant.stage == 0 then 0.05 else 0.12 + plant.stage * 0.176
			local goal = 0.12 + stage * 0.176
			plant.stage = stage
			local born = os.clock() + index * 0.06
			Efekt.animuj(function(now)
				if not plant.model.Parent or plant.stage ~= stage then
					return true
				end
				local t = math.clamp((now - born) / 0.5, 0, 1)
				local back = 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2
				local scale = math.max(0.05, old + (goal - old) * back)
				plant.model:ScaleTo(scale)
				plant.model:PivotTo(CFrame.new(plant.ground + Vector3.new(0, plant.height * scale / 2, 0)) * CFrame.Angles(0, plant.turn, 0))
				return t >= 1
			end)
		end
	end
end

-- Kde je v místnosti díl daného jména nejblíž místu.
local function piece(place: Place, name: string): Instance?
	local folder = place.model:FindFirstChild("Dilky")
	local best, distance = nil, 14
	for _, child in if folder then folder:GetChildren() else {} do
		if child.Name == name and child:IsA("PVInstance") then
			local d = (child:GetPivot().Position - place.spot.Position).Magnitude
			if d < distance then
				best, distance = child, d
			end
		end
	end
	return best
end
local function drawFurnace(place: Place)
	local burning = (place.spot:GetAttribute("Fronta") or 0) > 0
	if burning and #place.extras == 0 then
		local oven: any = piece(place, "furnace")
		local at = place.spot.CFrame * CFrame.new(0, 3, -3)
		if oven then
			local frame, size = oven:GetBoundingBox()
			at = CFrame.new(frame.Position + Vector3.new(0, size.Y / 2, 0))
		end
		local part = make("Part", Efekt.svet(), { Name = "Kour", Size = Vector3.one, CFrame = CFrame.new(at.Position), Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
		make("ParticleEmitter", part, { Rate = 7, Speed = NumberRange.new(2, 4), Lifetime = NumberRange.new(1.8, 3), Acceleration = Vector3.new(0.8, 1, 0), SpreadAngle = Vector2.new(10, 10), Size = NumberSequence.new(0.8, 3), Transparency = NumberSequence.new(0.5, 1), Color = ColorSequence.new(Color3.fromRGB(120, 112, 104)), Texture = "rbxasset://textures/particles/smoke_main.dds" })
		table.insert(place.extras, part)
	elseif not burning then
		for _, extra in place.extras do
			extra:Destroy()
		end
		table.clear(place.extras)
	end
end

local function drop(spot: Instance)
	local place = places[spot]
	places[spot] = nil
	clearPlants(place)
	for _, extra in place.extras do
		extra:Destroy()
	end
	if place.prompt then
		place.prompt:Destroy()
	end
	if place.sign then
		place.sign:Destroy()
	end
end

local function refresh(place: Place)
	if place.kind == "farm" then
		drawFarm(place)
	elseif place.kind == "furnace" then
		drawFurnace(place)
	end
	if OWN[place.kind] and not place.mine then
		return -- cizí mlýn je jen na koukání
	end
	local action, object, able, sign = Texts[place.kind](place.spot)
	local prompt = place.prompt
	if not prompt then
		prompt = make("ProximityPrompt", place.spot, { Name = "Pouzit", KeyboardKeyCode = Enum.KeyCode.E, RequiresLineOfSight = false, MaxActivationDistance = 8, HoldDuration = 0, Enabled = false })
		place.prompt = prompt
		;(prompt :: ProximityPrompt).Triggered:Connect(function()
			trigger(place)
		end)
	end
	local current = prompt :: ProximityPrompt
	if current.ActionText ~= action then
		current.ActionText = action
	end
	if current.ObjectText ~= object then
		current.ObjectText = object
	end
	current.Enabled = able and window == nil
	if sign and not place.sign then
		place.sign = make("BillboardGui", Efekt.vrstva(), { Name = "Cedulka", Adornee = place.spot, Size = UDim2.fromOffset(150, 34), StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0), MaxDistance = 40, ResetOnSpawn = false })
		local back = Styl.box(place.sign, UDim2.fromScale(0.5, 0.5), UDim2.new(0, 0, 1, -6), Styl.CREAM, 3, 14)
		back.AnchorPoint, back.AutomaticSize = Vector2.new(0.5, 0.5), Enum.AutomaticSize.X
		Styl.okraj(back, 10, 0)
		local label = Styl.text(back, UDim2.new(), UDim2.fromScale(0, 1), 18, Styl.DARK, "")
		label.AutomaticSize = Enum.AutomaticSize.X
		place.signText = label
	end
	if place.sign then
		place.sign.Enabled = sign ~= nil
		if sign and place.signText then
			place.signText.Text = sign
			place.signText.TextColor3 = if sign:find("READY") or sign:find("FULL") then Color3.fromRGB(62, 146, 52) else Styl.DARK
		end
	end
end

-- Mlýnská kola se točí jen u klienta a jen blízká.
local wheels: { [Instance]: CFrame } = {}
local turning = false
local function turnWheels()
	if turning then
		return
	end
	turning = true
	Efekt.animuj(function(now)
		local any = false
		for wheel, rest in wheels do
			if wheel.Parent then
				any = true
				;(wheel :: Model):PivotTo(rest * CFrame.Angles(-now * 0.9, 0, 0))
			else
				wheels[wheel] = nil
			end
		end
		turning = any
		return not any
	end)
end
function Mista.kola(): number
	local count = 0
	for _ in wheels do
		count += 1
	end
	return count
end

-- Volá se jednou za vteřinu na základně.
function Mista.projdi()
	local camera = workspace.CurrentCamera.CFrame.Position
	local seen: { [Instance]: boolean } = {}
	local found, distances = {}, {}
	for _, model in Stav.vsechnyStavby() do
		local away = (model:GetAttribute("Frame").Position - camera).Magnitude
		if model:GetAttribute("Dokonceno") and away < WHEEL_NEAR + 20 then
			local folder = model:FindFirstChild("Mista")
			for _, spot in if folder then folder:GetChildren() else {} do
				local kind = spot:GetAttribute("Druh")
				kind = if kind == "chest" then "storage" else kind
				if Texts[kind or ""] and (spot.Position - camera).Magnitude < NEAR then
					seen[spot] = true
					if not places[spot] then
						places[spot] = { model = model, spot = spot, kind = kind, mine = Stav.moje(model), extras = {}, plants = {} } :: any
					end
				end
			end
			local pieces = model:FindFirstChild("Dilky")
			local wheel = pieces and pieces:FindFirstChild("water_wheel")
			if wheel and wheel:IsA("Model") and away < WHEEL_NEAR then
				table.insert(found, wheel)
				distances[wheel] = away
			end
		end
	end
	for spot in places do
		if not seen[spot] or not spot.Parent then
			drop(spot)
		end
	end
	for _, place in places do
		refresh(place)
	end
	table.sort(found, function(a, b)
		return distances[a] < distances[b]
	end)
	for wheel, rest in wheels do
		local index = table.find(found, wheel)
		if not index or index > MAX_WHEELS then
			wheels[wheel] = nil
			if wheel.Parent then
				(wheel :: Model):PivotTo(rest)
			end
		end
	end
	for index = 1, math.min(MAX_WHEELS, #found) do
		if not wheels[found[index]] then
			wheels[found[index]] = found[index]:GetPivot()
		end
	end
	if next(wheels) then
		turnWheels()
	end
	if windowSpot and (not windowSpot.Parent or (windowSpot.Position - camera).Magnitude > 16) then
		Mista.zavri() -- odešel
	end
end
function Mista.vypni()
	Mista.zavri()
	for spot in places do
		drop(spot)
	end
	for wheel, rest in wheels do
		if wheel.Parent then
			(wheel :: Model):PivotTo(rest)
		end
	end
	table.clear(wheels)
end

-- Odpovědi serveru ---------------------------------------------------------------------------------------------
local function nearest(kind: string): Place?
	local best, distance = nil, 30
	local camera = workspace.CurrentCamera.CFrame.Position
	for _, place in places do
		local d = (place.spot.Position - camera).Magnitude
		if place.kind == kind and d < distance then
			best, distance = place, d
		end
	end
	return best
end
local function ahead(place: Place?): Vector3
	return if place then (place.spot.CFrame * CFrame.new(0, -0.6, -2.2)).Position else (workspace.CurrentCamera.CFrame * CFrame.new(0, -0.5, -4)).Position
end

local Show: { [string]: (data: any, place: Place?) -> () } = {}
function Show.bed(data)
	Efekt.zvuk("postel", 0.6, 1)
	Efekt.tma("Zzz...", 1, function()
		Efekt.oznam("💤", "Well rested!", `Faster feet, more resources for {time(data.time)}`, Pravidla.BOOSTS.rest.color)
		Efekt.fanfara()
	end)
end
local function meal(data, place)
	Efekt.zvuk("sycet", 0.6, 1)
	Efekt.castice("para", ahead(place), 16)
	task.delay(0.7, function()
		Efekt.castice("para", ahead(place), 10)
		Efekt.oznam("🍲", data.meal, "Tasty! You gather more now", Pravidla.BOOSTS.meal.color)
		Efekt.fanfara()
	end)
end
Show.fire, Show.kitchen = meal, meal
function Show.storage(data, place)
	Efekt.zvuk("vrzani", 0.5, 1.2)
	if place then
		Mista.oknoSklad(place.spot, data.limit)
	end
end
local function money(data, place)
	Efekt.mince(ahead(place), data.coins)
	Efekt.zisk("coin", data.coins, "coins", Styl.GOLD)
end
function Show.rain(data, place)
	Efekt.castice("voda", ahead(place), 14)
	Efekt.zvuk("voda", 0.4, 1.3)
	money(data, place)
end
Show.guest = money
local function goods(id: string, amount: number, place: Place?)
	if amount > 0 then
		Efekt.zisk(id, amount, Suroviny.LIST[id].name, Suroviny.LIST[id].color:Lerp(Color3.new(1, 1, 1), 0.45))
		for index = 1, math.min(amount, 7) do
			Efekt.let(id, ahead(place), Efekt.uMe, index * 0.05, function()
				Efekt.zvuk("cvak", 0.35, 1 + index * 0.08)
			end)
		end
	end
end
function Show.mill(data, place)
	goods("rope", data.rope, place)
	if data.coins > 0 then
		money(data, place)
	end
end
function Show.furnace(data, place)
	goods("brick", data.bricks, place)
	if data.loads > 0 then
		Efekt.zvuk("sycet", 0.5, 0.7)
		Efekt.castice("zlato", ahead(place), 16)
		Efekt.oznam("🔥", `Baking {data.loads} Bricks`, "Come back in a while", Styl.ORANGE)
	end
end
function Show.farm(data, place)
	if data.plant then
		Efekt.zvuk("hlina", 0.5, 1.2)
		Efekt.castice("prach", ahead(place), 14)
		Efekt.oznam(Pravidla.farm.crops[data.plant].icon, "Planted!", "Come back when it is ripe", Styl.GREEN)
	else
		local crop = Pravidla.farm.crops[data.harvest]
		Efekt.zvuk("listi", 0.6, 1.2)
		Efekt.castice("listi", ahead(place), 26)
		Efekt.oznam(if crop then crop.icon else "🌱", "Harvest!", `Sold for {data.coins} coins`, Styl.GREEN)
		Efekt.mince(ahead(place), data.coins)
	end
end
-- Dalekohled: kamera se na chvíli přiblíží, dokud se hráč nepohne.
local looking = false
function Show.lookout(data, place)
	Efekt.zvuk("cvak", 0.4, 0.7)
	if #data.nodes > 0 then
		Zdroje.oznac(data.nodes, Pravidla.lookout.time)
		Efekt.oznam("🔭", `{#data.nodes} rich spots found!`, `They give {Pravidla.RICH_BONUS}x more for {time(Pravidla.lookout.time)}`, Pravidla.BOOSTS.view.color)
		Efekt.fanfara()
	end
	local root = Stav.player.Character and Stav.player.Character:FindFirstChild("HumanoidRootPart")
	if looking or not root then
		return
	end
	looking = true
	local camera = workspace.CurrentCamera
	local old, start, born = camera.FieldOfView, root.Position, os.clock()
	Styl.tween(camera, 0.5, Enum.EasingStyle.Quad, { FieldOfView = 32 })
	task.spawn(function()
		while root.Parent and os.clock() - born < 9 and (root.Position - start).Magnitude < 1.5 do
			task.wait(0.1)
		end
		Styl.tween(camera, 0.4, Enum.EasingStyle.Quad, { FieldOfView = old })
		looking = false
	end)
end
function Show.shrine(data, place)
	Efekt.castice("zlato", ahead(place), 46)
	Efekt.fanfara()
	Efekt.oznam("✨", "You are blessed!", `Many more resources for {time(Pravidla.shrine.time)}`, Styl.GOLD)
	Efekt.mince(ahead(place), data.coins)
end
function Show.bench()
	Efekt.oznam("🪑", "Take a break", `Sit for {Pravidla.bench.sit} seconds to feel rested`, Pravidla.BOOSTS.rest.color)
end
function Show.boat()
	Efekt.zvuk("sploucha", 0.6, 0.8)
	Efekt.tma("Sailing...", 0.8)
end
function Show.fish(data)
	if data.bite then
		if data.spot then
			Rybar.nahozeno(data.spot.Parent.Parent.Name, data)
		end
	else
		Rybar.vysledek(data)
	end
end
function Show.rope(data)
	Efekt.zvuk("listi", 0.5, 0.9)
	goods("rope", data.amount, nil)
end
Mista.Show = Show
function Mista.vysledek(kind: string, data: any)
	if Show[kind] then
		Show[kind](data, nearest(kind))
		task.delay(0.1, Mista.projdi)
	end
end

function Mista.start(onChange: (open: boolean) -> ())
	onWindow = onChange
end

return Mista
