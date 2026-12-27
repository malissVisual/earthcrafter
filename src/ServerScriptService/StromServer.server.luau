-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Strom vylepšení na serveru: nákup uzlů a ukládání peněz, uzlů a naučených věcí (atribut Umi).
-- Uzly se platí body z levelů. Do verze 1 se kupovaly za peníze, ty jsou ve free a body nestojí.
-- Stavby odemčené za peníze jsou v atributu Stavby.
-- prace = co hráč v které větvi kdy udělal (atributy Prace_<větev>). Od 2026-12-27 už nákup neblokuje, jen se počítá.
-- Stupně uzlů (I, II, III): koupený uzel jde koupit znovu, každý stupeň stojí node.price. Stupně od 2 jsou v atributu StromRanky a v data.ranky.
-- Body navíc za každý dokončený krok stavby (Site.Step) pro každého, kdo staví: data.etapy, atribut Etapy.
-- Dva kroky (přání majitele 2026-12-27): bod stupeň ODEMKNE (data.odemceno, atribut StromOdemceno), mince (Money) ho KOUPÍ.
-- BuyEvent(id) rozhodne sám: odemčený a nekoupený stupeň = koupit za mince, jinak odemknout bodem. Co hráč měl dřív, je odemčené i koupené.
-- Uložená data: { v, prace = { [větev] = číslo }, money, nodes = { id }, free = { id }, ranky = { [id] = stupeň }, odemceno = { [id] = stupeň }, etapy, umi, stavby = { id }, hotovo = { [stavba] = kolikrát }, lock = { server, time } }. Zámek drží server, na kterém hráč hraje.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local StromData = require(ReplicatedStorage:WaitForChild("StromData"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local KopaniApi = require(ServerScriptService:WaitForChild("KopaniApi"))
local buyEvent = ReplicatedStorage:WaitForChild("BuyEvent")
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent")

local STORE = "Strom_v1"
local SAVE_EVERY = 60
local SAVE_AFTER_BUY = 15
local LOCK_TIME = 180 -- starší zámek patří serveru, který spadl
local LOCK_RETRY = 5
local LOAD_TRIES = 5
local BUY_COOLDOWN = 0.08

local SERVER = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)

-- status: "loading" = čeká se na data, "ok" = ukládá se, "offline" = data nejdou načíst, a proto se nikdy nepřepíšou
type State = { status: string, owned: { [string]: boolean }, free: { [string]: boolean }, ranks: { [string]: number }, unlocked: { [string]: number }, etapy: number, money: number, umi: string, stavby: { string }, hotovo: { [string]: number }, prace: { [string]: number }, saveAt: number, busy: boolean, left: boolean }
local states: { [Player]: State } = {}
local lastBuy: { [Player]: number } = {}
local releasing: { [number]: boolean } = {} -- hráči, kterým se po odchodu ještě ukládá

local store: any = nil
local hasStore, storeError = pcall(function()
	store = DataStoreService:GetDataStore(STORE)
end)
if not hasStore then
	warn(`[Strom] ukládání není k dispozici: {storeError}`)
end

local function keyOf(player: Player): string
	return `User_{player.UserId}`
end

local function setStatus(player: Player, state: State, status: string)
	state.status = status
	player:SetAttribute("StromStav", status)
end

local function pointsOf(player: Player, state: State): number
	return if state.status == "loading" then 0 else StromData.pointsLeft(state.owned, player:GetAttribute("Uroven") or 1, state.free, player:GetAttribute("BodyNavic") or 0, state.ranks, state.etapy, state.unlocked)
end

-- Zveřejní, co hráč vlastní a kolik má bodů (atribut Pointy). Up_<id> čte menu (ikonka obchodu).
local function publish(player: Player, state: State)
	player:SetAttribute("StromOdemceno", StromData.encodeUnlocked(state.unlocked)) -- první: klient pak vidí všechno najednou
	player:SetAttribute("StromRanky", StromData.encodeRanks(state.ranks)) -- dřív než Strom, klient při změně Strom už má i stupně
	player:SetAttribute("Strom", StromData.encode(state.owned))
	player:SetAttribute("Etapy", state.etapy)
	player:SetAttribute("Pointy", pointsOf(player, state))
	for id in Vylepseni.LIST do
		player:SetAttribute("Up_" .. id, Vylepseni.level(player, id))
	end
	if KopaniApi.applySpeed then
		KopaniApi.applySpeed(player)
	end
end

local function publishWork(player: Player, state: State)
	for branch in StromData.WORK do
		player:SetAttribute("Prace_" .. branch, math.floor(state.prace[branch] or 0))
	end
end

-- Volá Buffy za každou práci, kterou hráč udělá. Atributy se posílají jednou za vteřinu.
function KopaniApi.work(player: Player, branch: string, amount: number)
	local state = states[player]
	if state then
		state.prace[branch] = (state.prace[branch] or 0) + amount
	end
end

-- Dokončené stavby má hráč v atributu Hotovo ("bazen:2,podzemni:1"), razítko na kartě kreslí VyberClient.
local function publishDone(player: Player, state: State)
	local list = {}
	for id, count in state.hotovo do
		table.insert(list, `{id}:{count}`)
	end
	table.sort(list)
	player:SetAttribute("Hotovo", table.concat(list, ","))
end

-- Volá SilyServer po dostavění za každého, kdo na stavbě pracoval.
function KopaniApi.finished(player: Player, id: string)
	local state = states[player]
	if state then
		state.hotovo[id] = (state.hotovo[id] or 0) + 1
		state.saveAt = math.min(state.saveAt, os.clock() + SAVE_AFTER_BUY)
		publishDone(player, state)
	end
end

-- Spojí naučené věci z uložení s tím, co se hráč naučil, než se data načetla.
local function joinLearned(a: string, b: string): string
	local seen, list = {}, {}
	for _, text in { a, b } do
		for _, id in text:split(",") do
			if id ~= "" and not seen[id] then
				seen[id] = true
				table.insert(list, id)
			end
		end
	end
	return table.concat(list, ",")
end

-- Ukládání -------------------------------------------------------------------------------
local function save(player: Player, state: State, release: boolean): boolean
	if state.status ~= "ok" then
		return false
	end
	while state.busy do
		task.wait(0.1)
	end
	state.busy = true
	state.saveAt = os.clock() + SAVE_EVERY
	local lost = false
	local done = false
	for try = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(keyOf(player), function(old)
				local data = if typeof(old) == "table" then old else {}
				lost = data.lock == nil or data.lock.server ~= SERVER
				if lost then
					return nil -- hráč už hraje jinde a tam jsou novější data
				end
				data.v = 2
				data.money = state.money
				data.nodes = StromData.toList(state.owned)
				data.free = StromData.toList(state.free)
				data.ranky = table.clone(state.ranks)
				data.odemceno = table.clone(state.unlocked)
				data.etapy = state.etapy
				data.umi = state.umi
				data.prace = table.clone(state.prace)
				data.stavby = state.stavby
				data.hotovo = table.clone(state.hotovo)
				data.lock = if release then nil else { server = SERVER, time = os.time() }
				return data, { player.UserId }
			end)
		end)
		if ok then
			done = not lost
			break
		end
		warn(`[Strom] uložení {keyOf(player)} se nepovedlo ({try}): {err}`)
		task.wait(try)
	end
	state.busy = false
	if lost then
		warn(`[Strom] {keyOf(player)} má zámek jiný server, tady už se neukládá`)
		setStatus(player, state, "offline")
	end
	return done
end

-- Vrátí data a true, nebo nil a false, když se načíst nedají. Dokud drží zámek jiný server, čeká.
local function load(player: Player): ({ [string]: any }?, boolean)
	-- Zkouška ve Studiu: koho má ServerStorage v atributu NovyHrac (UserId, víc jich jde oddělit čárkou), ten hraje od nuly a nic se mu nenačte ani neuloží.
	if not hasStore or (RunService:IsStudio() and table.find(string.split(tostring(game:GetService("ServerStorage"):GetAttribute("NovyHrac") or ""):gsub("%s", ""), ","), tostring(player.UserId))) then
		return nil, false
	end
	local failed = 0
	while player.Parent == Players and failed < LOAD_TRIES do
		local locked = false
		local result: any = nil
		local ok, err = pcall(function()
			result = store:UpdateAsync(keyOf(player), function(old)
				local data = if typeof(old) == "table" then old else {}
				locked = data.lock ~= nil and data.lock.server ~= SERVER and os.time() - (data.lock.time or 0) < LOCK_TIME
				if locked then
					return nil
				end
				data.lock = { server = SERVER, time = os.time() }
				return data, { player.UserId }
			end)
		end)
		if ok and not locked then
			return result or {}, true
		elseif ok then
			task.wait(LOCK_RETRY)
		else
			failed += 1
			warn(`[Strom] načtení {keyOf(player)} se nepovedlo ({failed}): {err}`)
			if RunService:IsStudio() then
				break -- ve Studiu bez přístupu k datům nemá cenu čekat
			end
			task.wait(2 ^ failed)
		end
	end
	return nil, false
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	local state: State = { status = "loading", owned = { start = true }, free = {}, ranks = {}, unlocked = {}, etapy = 0, money = 0, umi = "", stavby = {}, hotovo = {}, prace = {}, saveAt = math.huge, busy = false, left = false }
	states[player] = state
	setStatus(player, state, "loading")
	publish(player, state)

	local stats = player:WaitForChild("leaderstats", 30)
	local money = stats and stats:WaitForChild("Money", 30) :: IntValue?
	while releasing[player.UserId] do
		task.wait(0.1) -- vrátil se dřív, než se uložila jeho minulá hra
	end
	if not money then
		setStatus(player, state, "offline")
		return
	end
	local data, ok = load(player)
	if state.left or player.Parent ~= Players then
		if ok then
			-- Odešel dřív, než se data použila: jen pustit zámek a nic neměnit.
			pcall(function()
				store:UpdateAsync(keyOf(player), function(old)
					if typeof(old) ~= "table" or not old.lock or old.lock.server ~= SERVER then
						return nil
					end
					old.lock = nil
					return old, { player.UserId }
				end)
			end)
		end
		return
	end

	if ok and data then
		state.owned = StromData.fromList(data.nodes)
		-- Staré uložení nemá stupně ani etapy: všechno je na stupni I a etapy začínají od nuly.
		for id, rank in StromData.ranksFromTable(data.ranky) do
			if state.owned[id] then
				state.ranks[id] = rank
			end
		end
		-- Odemčené a ještě nekoupené stupně. Staré uložení je nemá: co hráč vlastní, je odemčené i koupené.
		state.unlocked = StromData.unlockedFromTable(data.odemceno, state.owned, state.ranks)
		state.etapy += math.max(0, math.floor(tonumber(data.etapy) or 0)) -- k tomu, co dokončil, než se data načetla
		if data.v == 2 then
			state.free = StromData.fromList(data.free)
		else
			-- Větev BAG byla za body už ve verzi 1.
			for id in state.owned do
				state.free[id] = StromData.BY_ID[id].branch ~= "bag" or nil
			end
		end
		-- Kdo hrál, než přibyly úkoly, má za koupené uzly odpracováno.
		local worked = if typeof(data.prace) == "table" then data.prace else nil
		for branch in StromData.WORK do
			local before = if worked then math.max(0, tonumber(worked[branch]) or 0) else StromData.workSpent(state.owned, branch)
			state.prace[branch] = (state.prace[branch] or 0) + before
		end
		money.Value += math.max(0, math.floor(tonumber(data.money) or 0)) -- k tomu, co si stihl vydělat
		for _, id in if typeof(data.stavby) == "table" then data.stavby else {} do
			if typeof(id) == "string" then
				table.insert(state.stavby, id)
			end
		end
		player:SetAttribute("Stavby", table.concat(state.stavby, ","))
		for id, count in if typeof(data.hotovo) == "table" then data.hotovo else {} do
			if typeof(id) == "string" and typeof(count) == "number" then
				state.hotovo[id] = (state.hotovo[id] or 0) + count
			end
		end
		publishDone(player, state)
		player:SetAttribute("Umi", joinLearned(tostring(data.umi or ""), player:GetAttribute("Umi") or ""))
	end
	state.money, state.umi = money.Value, player:GetAttribute("Umi") or ""
	money.Changed:Connect(function(value)
		KopaniApi.work(player, "money", math.max(0, value - state.money))
		state.money = value
	end)
	player:GetAttributeChangedSignal("Umi"):Connect(function()
		state.umi = player:GetAttribute("Umi") or ""
	end)
	for _, name in { "Uroven", "BodyNavic" } do -- obojí drží MenuServer
		player:GetAttributeChangedSignal(name):Connect(function()
			player:SetAttribute("Pointy", pointsOf(player, state))
		end)
	end
	state.saveAt = os.clock() + SAVE_EVERY
	setStatus(player, state, if ok then "ok" else "offline")
	publishWork(player, state)
	publish(player, state)
end

local leaving = 0
local function onPlayerRemoving(player: Player)
	local state = states[player]
	states[player], lastBuy[player] = nil, nil
	if state then
		state.left = true
		leaving += 1
		releasing[player.UserId] = true
		save(player, state, true)
		releasing[player.UserId] = nil
		leaving -= 1
	end
end

-- Nákup --------------------------------------------------------------------------------------
buyEvent.OnServerEvent:Connect(function(player: Player, id: any)
	local state = states[player]
	local now = os.clock()
	if typeof(id) ~= "string" or not state or now - (lastBuy[player] or 0) < BUY_COOLDOWN then
		return
	end
	lastBuy[player] = now
	-- Staré menu posílá jméno vlastnosti (třeba "lopata"), to znamená nejlevnější uzel, který ji zlepší.
	local node = StromData.BY_ID[id] or (Vylepseni.LIST[id] and StromData.cheapest(state.owned, id, state.ranks))
	if not node then
		return
	elseif state.status == "loading" then
		powerEvent:FireClient(player, "Refused", node.id, "Loading your save, one moment")
		return
	end
	-- Odemčený a nekoupený stupeň: koupit za mince (stejně jako stavby v RoomEvent "buy").
	local open = StromData.unlockedRank(state.owned, state.ranks, state.unlocked, node.id)
	if open > StromData.rankOf(state.owned, state.ranks, node.id) then
		local stats = player:FindFirstChild("leaderstats")
		local money = stats and stats:FindFirstChild("Money") :: IntValue?
		local price = StromData.coinPrice(node, open)
		if not money or money.Value < price then
			powerEvent:FireClient(player, "Refused", node.id, "Not enough coins")
			return
		end
		money.Value -= price
		state.unlocked[node.id] = nil
		if open == 1 then
			state.owned[node.id] = true
		else
			state.ranks[node.id] = open
		end
		publish(player, state)
		state.saveAt = math.min(state.saveAt, now + SAVE_AFTER_BUY)
		return
	end
	-- Jinak další stupeň odemknout bodem (přání majitele: vylepšovat častěji). Práce už nic neblokuje.
	local rank = StromData.nextRank(state.owned, state.ranks, node)
	if not rank then
		if not state.owned[node.id] then
			powerEvent:FireClient(player, "Refused", node.id, "Buy the one next to it first")
		end
		return
	elseif (player:GetAttribute("Uroven") or 1) < StromData.levelFor(node, rank) then
		powerEvent:FireClient(player, "Refused", node.id, `Unlocks at level {StromData.levelFor(node, rank)}`)
		return
	elseif pointsOf(player, state) < node.price then
		powerEvent:FireClient(player, "Refused", node.id, "Level up or finish build steps to get points")
		return
	end
	state.unlocked[node.id] = rank -- účinek až po koupi za mince
	publish(player, state)
	state.saveAt = math.min(state.saveAt, now + SAVE_AFTER_BUY)
end)

-- Stavby se odemykají za peníze v okně s výběrem (VyberClient). Peníze i stavba se ukládají najednou.
ReplicatedStorage:WaitForChild("RoomEvent").OnServerEvent:Connect(function(player: Player, action: any, id: any)
	local def = if action == "buy" and typeof(id) == "string" then Stavby.LIST[id] else nil
	local state = states[player]
	local stats = player:FindFirstChild("leaderstats")
	local money = stats and stats:FindFirstChild("Money") :: IntValue?
	if not def or not state or state.status == "loading" or not money or Stavby.isUnlocked(player, id) or money.Value < def.price or (player:GetAttribute("Uroven") or 1) < def.level then
		return
	end
	money.Value -= def.price
	table.insert(state.stavby, id)
	player:SetAttribute("Stavby", table.concat(state.stavby, ","))
	state.saveAt = math.min(state.saveAt, os.clock() + SAVE_AFTER_BUY)
end)

-- Body za kroky staveb ------------------------------------------------------------------------
-- Když Site.Step během kola poroste (krok je hotový), dostane každý, kdo právě staví, bod navíc. Poslední krok končí fází Show.
-- KopaniServer se nemění, stačí hlídat jeho atributy.
local site = workspace:WaitForChild("Site")
local WORK_PHASES = { Dig = true, Build = true, Water = true }
local function stageDone()
	for player, state in states do
		if player.Parent == Players and player:GetAttribute("VLobby") ~= true and player:GetAttribute("NaZakladne") ~= true then
			state.etapy += 1
			state.saveAt = math.min(state.saveAt, os.clock() + SAVE_AFTER_BUY)
			player:SetAttribute("Etapy", state.etapy)
			player:SetAttribute("Pointy", pointsOf(player, state))
		end
	end
end
local lastStep = site:GetAttribute("Step") or 0
site:GetAttributeChangedSignal("Step"):Connect(function()
	local step = site:GetAttribute("Step") or 0
	if step > lastStep and lastStep >= 1 and WORK_PHASES[site:GetAttribute("Phase") or ""] then
		stageDone()
	end
	lastStep = step
end)
local lastPhase = site:GetAttribute("Phase")
site:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = site:GetAttribute("Phase")
	if phase == "Show" and WORK_PHASES[lastPhase or ""] then
		stageDone() -- poslední krok stavby
	end
	lastPhase = phase
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	for player in table.clone(states) do
		task.spawn(onPlayerRemoving, player)
	end
	local deadline = os.clock() + 25
	while leaving > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- Pravidelné ukládání zároveň obnovuje zámek.
while true do
	task.wait(1)
	for player, state in table.clone(states) do
		publishWork(player, state)
		if state.status == "ok" and not state.busy and os.clock() >= state.saveAt then
			task.spawn(save, player, state, false)
		end
	end
end
