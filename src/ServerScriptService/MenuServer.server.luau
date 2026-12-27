-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Spiny, vybavení, denní odměny, nastavení a XP s levely. O všem rozhoduje server, klient jen posílá, co chce.
-- Peníze jsou v leaderstats od KopaniServer. Ty a vylepšení se tady neukládají.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local menu = ReplicatedStorage:WaitForChild("Menu")
local MenuData = require(menu:WaitForChild("MenuData"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Kody = require(game:GetService("ServerScriptService"):WaitForChild("Kody"))
local request = menu:WaitForChild("MenuAkce")

local DAY = 86400
local SAVE_EVERY = 90
local random = Random.new()

type Data = {
	spins: number, freeSpinDay: number, streak: number, dailyDay: number,
	level: number, xp: number,
	points: number, -- body do stromu vyhrané ve spinu
	gear: { [string]: boolean }, equipped: string, settings: { [string]: number },
	codes: { [string]: boolean }, -- už použité kódy
}
type Session = { data: Data, canSave: boolean, dirty: boolean, busyUntil: number, bonusRest: number }
local sessions: { [Player]: Session } = {}

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("Menu_v1")
	end)
	if ok then
		store = result
	else
		warn("MenuServer: ukládání nejde zapnout:", result)
	end
end

local function today(): number
	return os.time() // DAY
end

local function newData(): Data
	local settings = {}
	for id, def in MenuData.SETTINGS do
		settings[id] = def.default
	end
	return { spins = 0, freeSpinDay = 0, streak = 0, dailyDay = 0, level = 1, xp = 0, points = 0, gear = { obycejna = true }, equipped = "obycejna", settings = settings, codes = {} }
end

-- Nasadí lopatu s největším bonusem.
local function equipBest(data: Data)
	for id in data.gear do
		if MenuData.GEAR[id].bonus > MenuData.GEAR[data.equipped].bonus then
			data.equipped = id
		end
	end
end

-- Doplní, co v uložených datech chybí, a zahodí, co už ve hře není.
local function merge(saved: any): Data
	local data = newData()
	if typeof(saved) ~= "table" then
		return data
	end
	for _, name in { "spins", "freeSpinDay", "streak", "dailyDay", "level", "xp", "points" } do
		if typeof(saved[name]) == "number" then
			data[name] = saved[name]
		end
	end
	for id, gear in MenuData.GEAR do
		if (typeof(saved.gear) == "table" and saved.gear[id]) or (gear.level and gear.level <= data.level) then
			data.gear[id] = true
		end
	end
	equipBest(data)
	for id, def in MenuData.SETTINGS do
		local value = typeof(saved.settings) == "table" and saved.settings[id]
		if typeof(value) == "number" and (if def.min then value >= def.min and value <= def.max else def.values[value] ~= nil) then
			data.settings[id] = value
		end
	end
	for id in if typeof(saved.codes) == "table" then saved.codes else {} do
		data.codes[id] = true
	end
	return data
end

-- Den odměny, který je na řadě (1 až 7). Vynechaný den vrací na začátek.
local function nextReward(data: Data): number
	local kept = today() - data.dailyDay <= 1
	return (if kept then data.streak else 0) % #MenuData.DAILY + 1
end

local function paintShovel(player: Player)
	local session = sessions[player]
	local gear = session and MenuData.GEAR[session.data.equipped]
	if not gear then
		return
	end
	for _, place in { player:FindFirstChild("Backpack"), player.Character } do
		local shovel = place and place:FindFirstChild("Lopata")
		if shovel then
			for _, name in { "Blade", "Tip", "Neck" } do
				local part = shovel:FindFirstChild(name)
				if part then
					if not part:GetAttribute("Puvodni") then
						part:SetAttribute("Puvodni", part.Color)
					end
					part.Color = gear.color or part:GetAttribute("Puvodni")
				end
			end
		end
	end
end

-- Všechno, co klient ukazuje, čte z atributů hráče.
local function publish(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	local data = session.data
	player:SetAttribute("Spiny", data.spins)
	player:SetAttribute("SpinZdarma", data.freeSpinDay < today())
	player:SetAttribute("OdmenaDen", nextReward(data))
	player:SetAttribute("OdmenaReady", data.dailyDay < today())
	player:SetAttribute("Nasazeno", data.equipped)
	player:SetAttribute("Uroven", data.level)
	player:SetAttribute("XP", data.xp)
	player:SetAttribute("BodyNavic", data.points) -- přičítá StromServer
	for id in data.gear do
		player:SetAttribute("Ma_" .. id, true)
	end
	for id, value in data.settings do
		player:SetAttribute("Nast_" .. id, value)
	end
	player:SetAttribute("MenuNacteno", true)
end

local function save(player: Player)
	local session = sessions[player]
	if not session or not session.canSave or not session.dirty or not store then
		return
	end
	session.dirty = false
	local ok, problem = pcall(function()
		store:UpdateAsync("User_" .. player.UserId, function()
			return session.data, { player.UserId }
		end)
	end)
	if not ok then
		session.dirty = true
		warn("MenuServer: nepovedlo se uložit:", problem)
	end
end
-- KopaniServer tím uloží hráče, než ho pošle na jiný server.
local saveNow = Instance.new("BindableFunction")
saveNow.Name = "UlozHned"
saveNow.OnInvoke = save
saveNow.Parent = script

local function moneyOf(player: Player): IntValue?
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild("Money") :: IntValue?
end

local function addMoney(player: Player, amount: number)
	local money = moneyOf(player)
	if money then
		money.Value += amount
	end
end

local function pay(player: Player, price: number): boolean
	local money = moneyOf(player)
	if not money or money.Value < price then
		return false
	end
	money.Value -= price
	return true
end

-- Další level i s jeho odměnou. Uložení a publish řeší ten, kdo to volá.
local function levelUp(player: Player, data: Data)
	data.level += 1
	local reward = MenuData.levelReward(data.level)
	addMoney(player, reward.money)
	data.spins += reward.spins
	if reward.gear then
		data.gear[reward.gear] = true
		equipBest(data)
		paintShovel(player)
	end
end

-- Akce ---------------------------------------------------------------------------
local actions: { [string]: (Player, Session, any) -> { [string]: any } } = {}

function actions.spin(player, session)
	if not MenuData.SPIN_ON then
		return { ok = false, text = "Lucky Spin is closed right now" }
	end
	local data = session.data
	if os.clock() < session.busyUntil then
		return { ok = false, text = "Still spinning" }
	end
	if data.freeSpinDay < today() then
		data.freeSpinDay = today()
	elseif data.spins > 0 then
		data.spins -= 1
	elseif not pay(player, MenuData.SPIN_PRICE) then
		return { ok = false, text = "Not enough coins" }
	end
	session.busyUntil = os.clock() + MenuData.SPIN_TIME

	local roll, index = random:NextNumber(0, 100), #MenuData.PRIZES
	for i, prize in MenuData.PRIZES do
		roll -= prize.chance
		if roll < 0 then
			index = i
			break
		end
	end
	local prize = MenuData.PRIZES[index]
	local money, text = prize.money or 0, "You won: " .. prize.name .. "!"
	if prize.spins then
		data.spins += prize.spins
	elseif prize.points then
		data.points += prize.points
		task.delay(1, save, player) -- vzácná výhra, ať se neztratí
	end
	-- Peníze přijdou až po dotočení, ať číslo výhru neprozradí předem.
	if money > 0 then
		task.delay(MenuData.SPIN_TIME, addMoney, player, money)
	end
	return { ok = true, prize = index, text = text }
end

function actions.daily(player, session)
	local data = session.data
	if data.dailyDay >= today() then
		return { ok = false, text = "Already claimed today" }
	end
	local index = nextReward(data)
	local reward = MenuData.DAILY[index]
	data.streak = index
	data.dailyDay = today()
	if reward.money then
		addMoney(player, reward.money)
	end
	data.spins += reward.spins or 0
	return { ok = true, text = if reward.money then `+${reward.money}!` else `+{reward.spins} spin!` }
end

-- Kód z okna CODES. Seznam a odměny jsou v ServerScriptService.Kody.
function actions.code(player, session, value)
	local id = if typeof(value) == "string" and #value <= 40 then (value:gsub("%s", "")):upper() else ""
	local code, data = Kody[id], session.data
	if id == "" then
		return { ok = false, text = "Type a code first" }
	elseif not code then
		return { ok = false, text = "This code does not work" }
	elseif data.codes[id] then
		return { ok = false, text = "You already used this code" }
	elseif not RunService:IsStudio() and player:GetAttribute("StromStav") ~= "ok" then
		-- Peníze ukládá StromServer. Dokud nemá data, odměna by se mohla ztratit a kód by byl pryč.
		return { ok = false, text = "Your save is still loading, try again soon" }
	end
	data.codes[id] = true
	local got = {}
	if code.levels then
		for _ = 1, code.levels do
			levelUp(player, data)
		end
		table.insert(got, `+{code.levels} levels`)
	end
	if code.money then
		addMoney(player, code.money)
		local coins = tostring(code.money):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") -- 8500 -> 8,500
		table.insert(got, `+{coins} coins`)
	end
	if code.points then
		data.points += code.points
		table.insert(got, `+{code.points} skill points`)
	end
	task.defer(save, player) -- hned, ať kód nejde použít znovu na jiném serveru
	return { ok = true, text = table.concat(got, ", ") .. "!" }
end

function actions.setting(_, session, value)
	-- Posuvník posílá { id, procenta }, přepínač jen id.
	local id, percent = value, nil
	if typeof(value) == "table" then
		id, percent = value[1], value[2]
	end
	local def = typeof(id) == "string" and MenuData.SETTINGS[id]
	if not def then
		return { ok = false, text = "This does not exist" }
	end
	if def.min then
		if typeof(percent) ~= "number" or percent ~= percent then
			return { ok = false, text = "" }
		end
		session.data.settings[id] = math.clamp(math.round(percent), def.min, def.max)
	else
		session.data.settings[id] = session.data.settings[id] % #def.values + 1
	end
	return { ok = true, text = "" }
end

local lastRequest: { [Player]: number } = {}
request.OnServerInvoke = function(player: Player, name: any, value: any)
	local session = sessions[player]
	local run = typeof(name) == "string" and actions[name]
	if not session or not run then
		return { ok = false, text = "Loading, wait a moment" }
	end
	if os.clock() - (lastRequest[player] or 0) < 0.15 then
		return { ok = false, text = "" }
	end
	lastRequest[player] = os.clock()
	local result = run(player, session, value)
	if result.ok then
		session.dirty = true
		publish(player)
	end
	return result
end

-- XP a levely ---------------------------------------------------------------------------
local worked: { [Player]: boolean } = {} -- kdo v tomhle kole kopal nebo stavěl

local function giveXp(player: Player, amount: number)
	local session = sessions[player]
	if not session then
		return
	end
	local data = session.data
	data.xp += amount
	while data.xp >= MenuData.xpNeeded(data.level) do
		data.xp -= MenuData.xpNeeded(data.level)
		levelUp(player, data)
	end
	session.dirty = true
	publish(player)
end

local site = workspace:WaitForChild("Site")
site:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = site:GetAttribute("Phase")
	if phase == "Show" then
		local def = Stavby.LIST[site:GetAttribute("Building") or ""]
		for player in worked do
			giveXp(player, MenuData.XP.finish[if def then def.stars else 1])
		end
	end
	if phase == "Show" or phase == "Choose" then
		table.clear(worked)
	end
end)

-- Bonus lepší lopaty -----------------------------------------------------------------
local function watchWork(player: Player, name: string, moneyEach: number, xpEach: number)
	local value = player:WaitForChild("leaderstats"):WaitForChild(name)
	local last = value.Value
	value.Changed:Connect(function(now)
		local made = now - last
		last = now
		local session = sessions[player]
		if made <= 0 or not session then
			return
		end
		worked[player] = true
		giveXp(player, made * xpEach)
		-- XP za práci jsou společné: stejně dostane každý, kdo v tomhle kole taky pracoval a je na stavbě. Peníze ne.
		for other in worked do
			if other ~= player and not other:GetAttribute("VLobby") and not other:GetAttribute("NaZakladne") then
				giveXp(other, made * xpEach)
			end
		end
		-- Zbytek po zaokrouhlení se schová na příště.
		local extra = made * moneyEach * MenuData.GEAR[session.data.equipped].bonus + session.bonusRest
		session.bonusRest = extra % 1
		if extra >= 1 then
			addMoney(player, math.floor(extra))
		end
	end)
end

-- Hráči ----------------------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local saved, loaded = nil, false
	-- Zkouška ve Studiu od nuly, stejný přepínač má StromServer.
	local fresh = RunService:IsStudio() and table.find(string.split(tostring(game:GetService("ServerStorage"):GetAttribute("NovyHrac") or ""):gsub("%s", ""), ","), tostring(player.UserId)) ~= nil
	if store and not fresh then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return store:GetAsync("User_" .. player.UserId)
			end)
			if ok then
				saved, loaded = result, true
				break
			end
			warn("MenuServer: nepovedlo se načíst:", result)
			if RunService:IsStudio() then
				break
			end
			task.wait(attempt * 2)
		end
	end
	if not player.Parent then
		return
	end
	-- Když se data nenačetla, nesmí se ani uložit, jinak by přepsala ta dobrá.
	-- Mimo Studio pak menu radši nefunguje, aby nešly odměny brát pořád dokola.
	if not loaded and not RunService:IsStudio() then
		return
	end
	sessions[player] = { data = merge(saved), canSave = loaded, dirty = false, busyUntil = 0, bonusRest = 0 }
	publish(player)

	local function onCharacter(character: Model)
		player:WaitForChild("Backpack"):WaitForChild("Lopata", 10)
		if player.Character == character then
			paintShovel(player)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	task.spawn(watchWork, player, "Dug", Vylepseni.CELL_MONEY, MenuData.XP.dig)
	task.spawn(watchWork, player, "Built", Vylepseni.PIECE_MONEY, MenuData.XP.piece)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	save(player)
	sessions[player] = nil
	lastRequest[player] = nil
	worked[player] = nil
end)

game:BindToClose(function()
	local waiting = 0
	for player in sessions do
		waiting += 1
		task.spawn(function()
			save(player)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)

local nextSave = os.clock() + SAVE_EVERY
while true do
	task.wait(5)
	for player in sessions do
		publish(player) -- o půlnoci (UTC) znovu nabídne odměnu a spin zdarma
	end
	if os.clock() >= nextSave then
		nextSave = os.clock() + SAVE_EVERY
		for player in table.clone(sessions) do
			task.spawn(save, player)
		end
	end
end
