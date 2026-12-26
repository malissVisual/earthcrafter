-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Základna na straně hráče: cesta tam a zpět, míření na stavby, práce, umístění, efekty a rady. Rozhoduje ZakladnaServer.
-- Vzhled a okna jsou v modulech ZakladnaUI a v ZakladnaMenu. Klávesy: ReplicatedStorage.Inputs.Zakladna*.
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = script.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Obrazek = require(UI:WaitForChild("Obrazek"))
local Efekty = require(UI:WaitForChild("Efekty"))
local Duch = require(UI:WaitForChild("Duch"))
local Umisteni = require(UI:WaitForChild("Umisteni"))
local Karta = require(UI:WaitForChild("Karta"))
local Hud = require(UI:WaitForChild("Hud"))
local Menu = require(script.Parent:WaitForChild("ZakladnaMenu"))

local WORK_REACH, LOOK_REACH = 16, 14
local WORK_INTERVAL = 0.2
-- UI kola stavby, které na základně nemá co dělat. Peníze a level jsou v MenuHud a zůstávají.
local ROUND_GUIS = { "KopaniHud", "IkonkyHud", "BatohHud", "NapovedaHud", "InventarHud", "KonecHud", "CistyHud" }

local player = Stav.player
local playerGui = player:WaitForChild("PlayerGui")
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local entry, base, playContext = inputs:WaitForChild("ZakladnaVstup"), inputs:WaitForChild("ZakladnaContext"), inputs:WaitForChild("PlayContext")
local baseFx = Stav.zakladna:WaitForChild("BaseFx")
local site = workspace:WaitForChild("Site")

for _, module in { Hud, Karta, Umisteni, Menu, Efekty } do
	module.start()
end

local atBase = false
local quietUntil = 0 -- klik, který zavřel okno nebo položil stavbu, nesmí hned pracovat
local aimed: { model: Model?, position: Vector3, normal: Vector3, canWork: boolean } = { model = nil, position = Vector3.zero, normal = Vector3.yAxis, canWork = false }
local finished: Model? = nil
local lastWork, workedOn, hits = 0, "", 0

local function busy(): boolean
	return Menu.otevreno() or Karta.otevreno() or Umisteni.aktivni() ~= nil
end

-- Tam a zpět ----------------------------------------------------------------------------------
local hiddenGuis: { ScreenGui } = {}
local stoppedActions: { InputAction } = {}
local movedColumns: { [GuiObject]: UDim2 } = {}

-- Na mobilu MenuClient během kola posouvá peníze a level dolů (nahoře jsou věci ze stavby). Na základně je tam rada, takže jdou zpátky nahoru.
local lifted: { by: number, at: UDim2? } = { by = 0, at = nil }
local function liftMoney(up: boolean)
	local menuHud = playerGui:FindFirstChild("MenuHud")
	local money, xp = menuHud and menuHud:FindFirstChild("Penize"), menuHud and menuHud:FindFirstChild("Zkusenosti")
	if not money or not xp then
		return
	end
	if up and money.Position.Y.Scale == 0 and money.Position.Y.Offset > 20 then
		lifted.by = money.Position.Y.Offset - 4
		lifted.at = money.Position - UDim2.fromOffset(0, lifted.by)
		money.Position, xp.Position = lifted.at, xp.Position - UDim2.fromOffset(0, lifted.by)
	elseif not up and lifted.at then
		if money.Position == lifted.at then -- jinak už je MenuClient mezitím přerovnal sám
			money.Position += UDim2.fromOffset(0, lifted.by)
			xp.Position += UDim2.fromOffset(0, lifted.by)
		end
		lifted.at = nil
	end
end
task.spawn(function()
	local money = playerGui:WaitForChild("MenuHud"):WaitForChild("Penize")
	money:GetPropertyChangedSignal("Position"):Connect(function()
		task.defer(function()
			if player:GetAttribute("NaZakladne") then
				liftMoney(true)
			end
		end)
	end)
end)
local function hideRound(hide: boolean)
	if hide then
		for _, name in ROUND_GUIS do
			local gui = playerGui:FindFirstChild(name)
			if gui and gui.Enabled then
				gui.Enabled = false
				table.insert(hiddenGuis, gui)
			end
		end
		-- ikonky lobby po stranách odjedou z obrazovky (viditelnost jim řídí MenuClient)
		local menuHud = playerGui:FindFirstChild("MenuHud")
		for name, side in { left = -1, right = 1 } do
			local column = menuHud and menuHud:FindFirstChild(name)
			if column and not movedColumns[column] then
				movedColumns[column] = column.Position
				column.Position += UDim2.fromScale(side, 0)
			end
		end
		-- kopání, nástroje a hlasování kola na kliknutí nereagují, obchod (B) funguje dál
		for _, action in playContext:GetChildren() do
			if action:IsA("InputAction") and action.Name ~= "Obchod" and action.Enabled then
				action.Enabled = false
				table.insert(stoppedActions, action)
			end
		end
	else
		for _, gui in hiddenGuis do
			gui.Enabled = true
		end
		for column, position in movedColumns do
			column.Position = position
		end
		for _, action in stoppedActions do
			action.Enabled = true
		end
		table.clear(hiddenGuis)
		table.clear(movedColumns)
		table.clear(stoppedActions)
	end
	liftMoney(hide)
	Efekty.schovejRuceKola(hide)
end

local function inLobby(): boolean
	if not workspace:FindFirstChild("Ostrov") then
		return false
	elseif site:GetAttribute("Phase") == "Choose" then
		return true
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root.Position.X > 300 -- lobby je kolem x 580, staveniště kolem nuly
end

local function refreshHud()
	local where = if atBase then "base" elseif inLobby() then "lobby" else nil
	entry.Enabled = where == "lobby"
	Hud.stav(where, busy(), aimed.canWork, aimed.model ~= nil)
	-- jen na tomhle klientovi: ostatní skripty základny podle toho poznají, že klik patrí oknu nebo stavbě
	local taken = atBase and (busy() or aimed.model ~= nil) or nil
	if player:GetAttribute("ZakladnaZabrano") ~= taken then
		player:SetAttribute("ZakladnaZabrano", taken)
	end
end

local function onPlace()
	local now = player:GetAttribute("NaZakladne") == true
	if now ~= atBase then
		atBase = now
		if not now then
			Umisteni.konec(false)
			Menu.otevri(false)
			Karta.zavri()
			Karta.stavba(nil)
			Karta.vyzva(nil)
			Karta.schovejZnacku()
			Duch.ukaz(nil)
			Efekty.ruka(nil)
			Hud.rada(nil)
			aimed.model, aimed.canWork, finished = nil, false, nil
		elseif player:GetAttribute("Tool") or player:GetAttribute("Carry") or player:GetAttribute("Pushing") then
			local toolEvent = ReplicatedStorage:FindFirstChild("ToolEvent")
			if toolEvent then
				toolEvent:FireServer(nil) -- odložit, co drží z kola
			end
		end
		base.Enabled = now
		hideRound(now)
		Hud.suroviny()
		Hud.body()
	end
	refreshHud()
end
player:GetAttributeChangedSignal("NaZakladne"):Connect(onPlace)

local nextTravel = 0
local function travel(action: string)
	if os.clock() >= nextTravel then
		nextTravel = os.clock() + 1.5
		Styl.zvukMenu("click", 0.5)
		Stav.posli(action)
	end
end
entry.NaZakladnu.Pressed:Connect(function()
	travel("go")
end)
base.Lobby.Pressed:Connect(function()
	if not busy() then
		travel("leave")
	end
end)

-- Menu a umístění ----------------------------------------------------------------------------------
base.Menu.Pressed:Connect(function()
	if Stav.pozemek() == nil then
		Hud.hlaska("Your plot is not ready yet")
		return
	end
	Umisteni.konec(false)
	Karta.zavri()
	Styl.zvukMenu("click", 0.5)
	Menu.otevri(not Menu.otevreno())
	Stav.nauc("z_menu")
end)
base.Zavrit.Pressed:Connect(function()
	Menu.otevri(false)
	Karta.zavri()
end)
local function onWindow()
	quietUntil = os.clock() + 0.35
	Karta.vyzva(nil)
	refreshHud()
end
Menu.priZmene, Karta.priZmene = onWindow, onWindow
Menu.priVyberu = function(plan)
	Menu.otevri(false)
	if not Umisteni.zacni(plan) then
		Hud.hlaska("Your plot is not ready yet")
	end
	onWindow()
end
Karta.priPresunu = function(model)
	Umisteni.zacni(Stav.plan(model), model.Name, model:GetAttribute("Uroven") or 0)
	onWindow()
end
Umisteni.priKonci = function(placed)
	if placed then
		Stav.nauc("z_poloz")
	end
	onWindow()
end
-- Hotová stavba má v okně vylepšení, vlastní rozestavěná jde aspoň přesunout nebo zrušit.
local function openDetail()
	local model = finished or (if aimed.model and Stav.moje(aimed.model) then aimed.model else nil)
	if model and not busy() then
		Karta.detail(model)
	end
end
Karta.priOtevreni = openDetail
base.Detail.Pressed:Connect(function()
	if Karta.otevreno() then
		Karta.zavri()
	else
		openDetail()
	end
end)

-- Na co hráč kouká -----------------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Vzdálenost, ve které pohled vstoupí do krabice stavby (0 = hráč stojí uvnitř).
local function boxDistance(model: Model, plan: any, from: Vector3, look: Vector3): number?
	local frame: CFrame = model:GetAttribute("Frame")
	local o, d = frame:PointToObjectSpace(from), frame:VectorToObjectSpace(look)
	local x, z = plan.size.X / 2 + 0.5, plan.size.Z / 2 + 0.5
	local low, high = Vector3.new(-x, -13, -z), Vector3.new(x, plan.size.Y + 1, z)
	local near, far = 0, WORK_REACH
	for _, axis in { "X", "Y", "Z" } do
		local at, step, a, b = (o :: any)[axis], (d :: any)[axis], (low :: any)[axis], (high :: any)[axis]
		if math.abs(step) < 1e-5 then
			if at < a or at > b then
				return nil
			end
		else
			local t1, t2 = (a - at) / step, (b - at) / step
			near, far = math.max(near, math.min(t1, t2)), math.min(far, math.max(t1, t2))
		end
	end
	return if near <= far then near else nil
end

local function look()
	local camera = workspace.CurrentCamera.CFrame
	rayParams.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 24, rayParams)
	local island = workspace:FindFirstChild("Ostrov")
	local sources = island and island:FindFirstChild("Zdroje")
	if hit and sources and hit.Distance <= 11 and hit.Instance:IsDescendantOf(sources) then
		aimed.model, finished = nil, nil -- strom nebo kámen před nosem: klik patří sbírání (ZakladnaFunkceClient)
		return
	end
	local best, distance = nil, WORK_REACH
	local done: Model? = nil
	for _, model in Stav.vsechnyStavby() do
		if Stav.faze(model) then
			local t = boxDistance(model, Stav.plan(model), camera.Position, camera.LookVector)
			if t and t < distance and not (hit and hit.Distance + 1 < t) then
				best, distance = model, t
			end
		elseif hit and hit.Distance <= LOOK_REACH and hit.Instance:IsDescendantOf(model) then
			done = model
		end
	end
	aimed.model = best
	finished = if best then nil else done
	if best then
		aimed.position = if hit and hit.Distance <= WORK_REACH + 4 then hit.Position else camera.Position + camera.LookVector * (distance + 3)
		aimed.normal = if hit then hit.Normal else -camera.LookVector
	end
end

-- Kopací fáze se dělá lopatou, zbytek kladivem.
local function digsNow(model: Model): boolean
	local stage, def = Stav.faze(model)
	local record = stage and Obrazek.zaznam(Stav.plan(model)).stages[stage]
	if not record or #record.digs == 0 then
		return false
	end
	local _, part = Stav.zbyva(model, def.need)
	return part < 0.6 or #record.pieces == 0
end

-- Práce ---------------------------------------------------------------------------------------------------
local function work()
	local model = aimed.model
	if not model or busy() or os.clock() < quietUntil or os.clock() - lastWork < WORK_INTERVAL - 0.02 then
		return
	end
	lastWork = os.clock()
	if not aimed.canWork then
		Karta.zatres()
		return
	end
	local digging = digsNow(model)
	workedOn = model.Name
	Stav.posli("work", model.Name)
	Efekty.mach()
	task.delay(0.08, function()
		Efekty.uder(aimed.position, aimed.normal, digging)
		if digging then
			Styl.zvuk(if math.random() < 0.5 then "dig" else "dig2", 0.5, 0.9 + math.random() * 0.2)
		else
			Styl.zvuk("tap", 0.55, 0.7 + math.random() * 0.25)
		end
	end)
	hits += 1
	if hits >= 3 then
		Stav.nauc("z_prace")
	end
end
base.Pracovat.Pressed:Connect(function()
	while atBase and base.Pracovat:GetState() do
		work()
		task.wait(0.03)
	end
end)

-- Stavby na ostrově: nový dílek přiletí --------------------------------------------------------------------
local function follow(model: Instance)
	local pieces = model:WaitForChild("Dilky", 20)
	if not pieces then
		return
	end
	local since, burst, burstAt = os.clock(), 0, 0
	pieces.ChildAdded:Connect(function(piece)
		if not atBase or os.clock() - since < 1.5 then
			return -- celá stavba se teprve načítá
		end
		if os.clock() - burstAt > 0.3 then
			burst, burstAt = 0, os.clock()
		end
		burst += 1
		local order = burst
		task.defer(function()
			local camera = workspace.CurrentCamera.CFrame
			local mine = workedOn == model.Name and os.clock() - lastWork < 1
			if order <= 24 and (piece:IsA("PVInstance") and (piece:GetPivot().Position - camera.Position).Magnitude < 120) then
				Efekty.prilet(piece, if mine then (camera * CFrame.new(0.7, -1.2, -2.5)).Position else nil, (order - 1) * 0.05)
				if order <= 4 then
					task.delay(0.3 + order * 0.05, Styl.zvuk, "tap", if mine then 0.4 else 0.2, 1 + math.random() * 0.35)
				end
			end
		end)
	end)
end
task.spawn(function()
	local island = workspace:WaitForChild("Ostrov", math.huge)
	local function followPlot(plot: Instance)
		if not plot.Name:match("^Pozemek%d$") then
			return
		end
		local folder = plot:WaitForChild("Stavby", 60)
		if folder then
			folder.ChildAdded:Connect(follow)
			for _, model in folder:GetChildren() do
				task.spawn(follow, model)
			end
		end
	end
	island.ChildAdded:Connect(followPlot)
	for _, plot in island:GetChildren() do
		task.spawn(followPlot, plot)
	end
end)

-- Zprávy serveru ----------------------------------------------------------------------------------------------
local function near(model: Model, distance: number): boolean
	return (model:GetAttribute("Frame").Position - workspace.CurrentCamera.CFrame.Position).Magnitude < distance
end
local function ring(model: Model, color: Color3, bigger: number)
	local size = Stav.plan(model).size
	Efekty.vlna(model:GetAttribute("Frame").Position, math.max(size.X, size.Z) / 2 + bigger, color)
end
local FX = {}
-- Další kousek práce: kde se právě kopalo, tam odletí hlína. Práci ostatních je i slyšet.
function FX.piece(uid: string, _, _, dug: { Vector3 }?, worker: Player?)
	local model = Stav.najdi(uid)
	if not model or not near(model, 100) then
		return
	end
	for index = 1, math.min(3, if dug then #dug else 0) do
		Efekty.uder((dug :: { Vector3 })[index] + Vector3.new(0, 1.5, 0), Vector3.yAxis, true)
	end
	if worker ~= player then
		Styl.zvuk(if dug and #dug > 0 then "dig" else "tap", 0.2, 0.8 + math.random() * 0.2)
	end
end
function FX.placed(uid: string)
	local model = Stav.najdi(uid)
	if model and Stav.plan(model) and near(model, 150) then
		ring(model, Styl.CYAN, 4)
		Styl.zvuk("click", 0.6, 0.7)
	end
end
function FX.stage(uid: string)
	local model = Stav.najdi(uid)
	if model and Stav.plan(model) and near(model, 150) then
		ring(model, Styl.CYAN, 6)
		Styl.zvuk("level", 0.35, 1.5)
	end
end
function FX.done(uid: string, level: number, coins: number, points: number)
	local model = Stav.najdi(uid)
	local plan = model and Stav.plan(model)
	if not model or not plan or not near(model, 150) then
		return
	end
	ring(model, Styl.GOLD, 14)
	task.delay(0.2, ring, model, Styl.ORANGE, 9)
	Efekty.konfety(model:GetAttribute("Frame").Position + Vector3.new(0, plan.size.Y + 2, 0))
	Styl.zvuk("coin", 0.6, 1)
	local mine, helped = Stav.moje(model), workedOn == uid
	if mine or helped then
		Hud.hotovo(if not mine then "YOU HELPED BUILD" elseif level > 0 then "UPGRADE COMPLETE" else "BUILDING COMPLETE", if level > 0 then plan.upgrades[level].name else plan.name, if mine then points else 0, if mine then coins else 0)
	end
end
function FX.tier(tier: number)
	Hud.uroven(tier)
	Menu.zalozka(tier)
end
function FX.error(text: string)
	Hud.hlaska(text)
end
baseFx.OnClientEvent:Connect(function(kind: string, ...)
	if atBase and FX[kind] then
		FX[kind](...)
	elseif kind == "error" then
		Hud.hlaska((...))
	end
end)

-- Co se mění na hráči ------------------------------------------------------------------------------------------------
local menuDirty = true
player.AttributeChanged:Connect(function(name)
	if name:sub(1, 4) == "Sur_" or name == "SurLimit" then
		if atBase and name:sub(1, 4) == "Sur_" and Stav.mam(name:sub(5)) > 0 and os.clock() - lastWork > 1 then
			Stav.nauc("z_sber")
		end
		Hud.suroviny(name:sub(5))
		menuDirty = true
	elseif name == "Body" or name == "Uroven_zakladny" then
		Hud.body()
		Hud.suroviny()
		menuDirty = true
	end
end)
task.spawn(function()
	local money = player:WaitForChild("leaderstats"):WaitForChild("Money")
	money.Changed:Connect(function()
		menuDirty = true
	end)
end)

-- Která rada je teď na řadě. Každá jen jednou, dokud to hráč neudělá.
local function wantedTip(): string?
	if Umisteni.aktivni() then
		return if Stav.umi("z_poloz") then nil else "z_poloz"
	elseif busy() then
		return nil
	end
	local open, complete = false, false
	for _, model in Stav.vsechnyStavby() do
		if Stav.moje(model) then
			if Stav.faze(model) then
				open = true
			elseif (model:GetAttribute("Uroven") or 0) < #Stav.plan(model).upgrades then
				complete = true
			end
		end
	end
	if not Stav.umi("z_sber") then
		return "z_sber"
	elseif open then
		return if Stav.umi("z_prace") then nil else "z_prace"
	elseif not Stav.umi("z_menu") then
		return "z_menu"
	elseif complete and not Stav.umi("z_vylepseni") then
		return "z_vylepseni"
	end
	return nil
end

-- Hlavní smyčka: mimo základnu skoro nic nedělá ------------------------------------------------------------------------
onPlace()
local round = 0
while true do
	if atBase then
		round += 1
		if busy() then
			aimed.model, finished = nil, nil
		else
			look()
		end
		aimed.canWork = Karta.stavba(aimed.model)
		Karta.vyzva(finished)
		Karta.hlidej()
		Karta.znacka()
		Duch.ukaz(aimed.model)
		Efekty.ruka(if aimed.model then (if digsNow(aimed.model) then "lopata" else "kladivo") else nil)
		if menuDirty and Menu.otevreno() then
			menuDirty = false
			Menu.obnov()
		end
		if round % 5 == 0 then
			Hud.rada(wantedTip())
		end
		refreshHud()
		task.wait(0.1)
	else
		refreshHud()
		task.wait(0.25)
	end
end
