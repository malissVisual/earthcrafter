-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Posily ze stromu, které nejsou vidět, ale při práci jsou cítit (série kopnutí, velké kopnutí, rytmus stavění...).
-- O všem rozhoduje tenhle modul na serveru. Výsledek píše hráči do atributů a Vylepseni z nich počítá rychlosti
-- stejně na serveru i na klientovi, takže klient nic nehádá. Volá ho KopaniServer přes KopaniApi.Buffy.
--
-- Atributy hráče (nil = nic neběží):
--   BuffPrace, BuffKlad, BuffBeh, BuffMince = kolikrát rychlejší práce, pokládání, chůze a kolikrát větší výplata
--   BuffSilny = příští kopnutí bude velké, BuffNaplno = série je na maximu
--   BuffTym = maká vedle kamaráda, BuffPar = dělají dva na jednom stole, BuffPlny = prodává se plný batoh
--   BuffDuvod = text k rozběhu (ukazuje ho BuffyClient)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local KopaniApi = require(ServerScriptService:WaitForChild("KopaniApi"))
local site = workspace:WaitForChild("Site")

local Buffy = {}

-- steps = za kolik úkonů je série plná, pause = po jaké pauze spadne na nulu
local DIG = { steps = 10, pause = 1.6 }
local PLACE = { steps = 8, pause = 2.5 }
local COIN = { steps = 30, pause = 8 }
local REST = 3 -- po takhle dlouhé pauze je připravené velké kopnutí (uzel Fresh Start)
-- Stropy, ať je ve stromu cokoli. Do 1.4 projde i při změně rychlosti kontrola kopání v KopaniServer.
local MAX_WORK, MAX_PLACE, MAX_RUN = 1.4, 1.6, 1.3
local CREW_REACH = 14 -- jak blízko musí kamarád pracovat
local CREW_ACTIVE = 4 -- a kdy naposledy něco udělal
local BENCH_TOGETHER = 2.5
local HELPED = 30 -- kdo v posledních vteřinách pracoval, tomu patří rozběh za hotový krok
local NEARLY_FULL = 0.8
local TICK = 0.25
-- Rozběhy se nesčítají, platí vždycky jen ten nejsilnější.
local RUNS = {
	lehky = { time = 8, text = "Light feet!" },
	krok = { time = 8, text = "Step done!" },
	zpet = { time = 4, text = "Back for more!" },
}

type State = {
	digs: number, digAt: number, since: number,
	placed: number, placeAt: number,
	coins: number, workAt: number,
	bench: number, benchAt: number,
	runs: { [string]: { power: number, till: number } },
	dirt: number, peak: number, full: boolean, rest: number,
	crew: number,
}
local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local state = states[player]
	if not state then
		state = {
			digs = 0, digAt = -100, since = 0,
			placed = 0, placeAt = -100,
			coins = 0, workAt = -100,
			bench = 0, benchAt = -100,
			runs = {},
			dirt = player:GetAttribute("Dirt") or 0, peak = 0, full = false, rest = 0,
			crew = 0,
		}
		states[player] = state
	end
	return state
end

local function set(player: Player, name: string, value: any): boolean
	if player:GetAttribute(name) == value then
		return false
	end
	player:SetAttribute(name, value)
	return true
end

-- 1.2345 -> 1.23, a když posila nic nedělá, tak nil
local function times(value: number): number?
	value = math.round(value * 100) / 100
	return if value > 1 then value else nil
end

-- Spočítá všechno znovu a pošle hráči, co se změnilo.
local function publish(player: Player)
	local state, now = stateOf(player), os.clock()
	local crew = 1 + state.crew
	local streak = Vylepseni.value(player, "serie") * state.digs / DIG.steps
	local rhythm = Vylepseni.value(player, "rytmus") * state.placed / PLACE.steps
	local coins = Vylepseni.value(player, "rada") * state.coins / COIN.steps
	set(player, "BuffPrace", times(math.min((1 + streak) * crew, MAX_WORK)))
	set(player, "BuffKlad", times(math.min((1 + rhythm) * crew, MAX_PLACE)))
	set(player, "BuffMince", times(1 + coins))
	set(player, "BuffNaplno", if streak > 0 and state.digs >= DIG.steps then true else nil)
	set(player, "BuffTym", if state.crew > 0 then true else nil)

	local best, reason = 0, nil :: string?
	for name, run in state.runs do
		if run.till <= now then
			state.runs[name] = nil
		elseif run.power > best then
			best, reason = run.power, RUNS[name].text
		end
	end
	local rush = Vylepseni.value(player, "dovoz")
	if rush > best and state.dirt >= NEARLY_FULL * Vylepseni.value(player, "batoh") then
		best, reason = rush, "Rush delivery!"
	end
	set(player, "BuffDuvod", reason) -- dřív než BuffBeh, klient podle něj vybírá text
	if set(player, "BuffBeh", times(math.min(1 + best, MAX_RUN))) and KopaniApi.applySpeed then
		KopaniApi.applySpeed(player)
	end
end

local function run(player: Player, name: string)
	local power = Vylepseni.value(player, name)
	if power > 0 then
		stateOf(player).runs[name] = { power = power, till = os.clock() + RUNS[name].time }
		publish(player)
	end
end

-- Každá práce prodlužuje sérii mincí.
local function work(state: State, now: number)
	state.coins = if now - state.workAt > COIN.pause then 1 else math.min(state.coins + 1, COIN.steps)
	state.workAt = now
end

local function swing(state: State, now: number)
	state.digs = if now - state.digAt > DIG.pause then 1 else math.min(state.digs + 1, DIG.steps)
	state.digAt = now
	work(state, now)
end

-- Práce do stromu vylepšení (úkoly uzlů, viz StromData.WORK). Sčítá a ukládá ji StromServer.
local function count(player: Player, branch: string, amount: number)
	if amount > 0 and KopaniApi.work then
		KopaniApi.work(player, branch, amount)
	end
end

-- Co volá KopaniServer ------------------------------------------------------------------
-- Hráč kopnul. blocks = kolik kostek ubylo (0 = kámen jen naťuknul).
function Buffy.dug(player: Player, blocks: number)
	local state = stateOf(player)
	swing(state, os.clock())
	count(player, "dig", blocks)
	local big = player:GetAttribute("BuffSilny") == true
	if not big or blocks > 0 then -- velké kopnutí, které nic nevzalo, zůstane na příště
		state.since = if big then 0 else state.since + 1
		local every = Vylepseni.value(player, "velky")
		set(player, "BuffSilny", if every > 0 and state.since >= every - 1 then true else nil)
	end
	publish(player)
end

-- Úder na pracovním stole. Vrátí, kolikrát je silnější, když na stole dělá ještě někdo.
function Buffy.bench(player: Player, index: number): number
	local state, now = stateOf(player), os.clock()
	swing(state, now)
	state.bench, state.benchAt = index, now
	local together, power = false, Vylepseni.value(player, "dvojice")
	for other, his in states do
		if other ~= player and his.bench == index and now - his.benchAt < BENCH_TOGETHER then
			together = true
			power = math.max(power, Vylepseni.value(other, "dvojice")) -- stačí, když to umí jeden z nich
		end
	end
	set(player, "BuffPar", if together and power > 0 then true else nil)
	publish(player)
	return if together then 1 + power else 1
end

-- Hráč položil dílek (volat až po setCarry).
function Buffy.placed(player: Player)
	local state, now = stateOf(player), os.clock()
	state.placed = if now - state.placeAt > PLACE.pause then 1 else math.min(state.placed + 1, PLACE.steps)
	state.placeAt = now
	work(state, now)
	count(player, "build", 1)
	if (player:GetAttribute("CarryCount") or 0) <= 0 then
		run(player, "zpet")
	end
	publish(player)
end

-- Kolikrát větší je teď výplata.
function Buffy.coins(player: Player): number
	return player:GetAttribute("BuffMince") or 1
end

-- Přídavek z ceny hlíny, když se prodává batoh, který byl na začátku plný. dirt = kolik v něm teď je.
function Buffy.fullLoad(player: Player, dirt: number): number
	local bonus = Vylepseni.value(player, "plny")
	local state = stateOf(player)
	if bonus > 0 and not state.full and dirt >= 0.95 * Vylepseni.value(player, "batoh") then
		state.full = true
		set(player, "BuffPlny", true)
	end
	return if state.full then bonus else 0
end

-- Kolik místa v batohu zabere vykopaná hlína. Cena se nemění, zlomky se počítají příště.
function Buffy.pack(player: Player, count: number): number
	local state = stateOf(player)
	local size = if state.digs >= DIG.steps then 1 - Vylepseni.value(player, "udusat") else 1
	local exact = count * size + state.rest
	local whole = math.floor(exact + 0.0001)
	state.rest = math.max(0, exact - whole)
	return whole
end

-- Co si modul hlídá sám ---------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	stateOf(player)
	player:GetAttributeChangedSignal("Carry"):Connect(function()
		if Vylepseni.value(player, "nesu") > 0 and KopaniApi.applySpeed then
			KopaniApi.applySpeed(player) -- s materiálem se chodí jinak rychle než bez něj
		end
	end)
	player:GetAttributeChangedSignal("Dirt"):Connect(function()
		local state = stateOf(player)
		local dirt = player:GetAttribute("Dirt") or 0
		if dirt > state.dirt then
			state.peak, state.full = 0, false
		elseif dirt < state.dirt then
			state.peak = math.max(state.peak, state.dirt)
			count(player, "bag", state.dirt - dirt) -- hlína z batohu ubývá jen u stroje
		end
		state.dirt = dirt
		if dirt <= 0 then
			set(player, "BuffPlny", nil)
			-- za pár kostek rozběh není
			if state.peak >= math.min(150, 0.4 * Vylepseni.value(player, "batoh")) then
				state.peak = 0
				run(player, "lehky")
			end
		end
		publish(player)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- Hotový krok stavby: kdo pomáhal, ten se na chvilku rozběhne.
local lastStep = site:GetAttribute("Step") or 0
site:GetAttributeChangedSignal("Step"):Connect(function()
	local step = site:GetAttribute("Step") or 0
	if step > lastStep then
		for player, state in states do
			if os.clock() - state.workAt < HELPED then
				run(player, "krok")
			end
		end
	end
	lastStep = step
end)

local function placeOf(player: Player): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

-- Pracuje vedle hráče kamarád? Platí nejlepší vůdce party z těch, kdo jsou u sebe, nesčítá se.
local function crewBonus(player: Player, now: number): number
	local place = placeOf(player)
	if not place or now - stateOf(player).workAt > CREW_ACTIVE then
		return 0
	end
	local best, together = 0, false
	for other, his in states do
		local there = if other ~= player and now - his.workAt <= CREW_ACTIVE then placeOf(other) else nil
		if there and (there - place).Magnitude <= CREW_REACH then
			together = true
			best = math.max(best, Vylepseni.value(other, "aura"))
		end
	end
	return if together then math.max(best, Vylepseni.value(player, "aura")) else 0
end

-- Kolik hráč ušel s materiálem v rukou. Skok přes půl mapy (teleport) se nepočítá.
local MAX_STEP = 16
local lastPlace: { [Player]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local function countCarry(player: Player)
	local place = placeOf(player)
	local before = lastPlace[player]
	lastPlace[player] = place :: any
	if place and before and player:GetAttribute("Carry") then
		local walked = ((place - before) * Vector3.new(1, 0, 1)).Magnitude
		if walked > 0.5 and walked < MAX_STEP then
			count(player, "carry", walked)
		end
	end
end

-- Vyprší, co má vypršet.
task.spawn(function()
	while true do
		local now = os.clock()
		local digging = site:GetAttribute("Phase") == "Dig"
		for player, state in table.clone(states) do
			if player.Parent ~= Players then
				states[player] = nil
				continue
			end
			if now - state.digAt > DIG.pause then
				state.digs = 0
			end
			if now - state.placeAt > PLACE.pause then
				state.placed = 0
			end
			if now - state.workAt > COIN.pause then
				state.coins = 0
			end
			if now - state.benchAt > BENCH_TOGETHER then
				set(player, "BuffPar", nil)
			end
			if not digging then
				set(player, "BuffSilny", nil)
			elseif now - state.digAt > REST and Vylepseni.value(player, "odpocinek") > 0 then
				set(player, "BuffSilny", true)
			end
			state.crew = crewBonus(player, now)
			publish(player)
			countCarry(player)
		end
		task.wait(TICK)
	end
end)

return Buffy
