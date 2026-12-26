-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Co se stane, když hráč použije hotovou stavbu (místa „use“ z plánu). Kinds je tabulka druh -> funkce, nový druh = nová funkce.
-- Uložený stav místa: most.buildingData(stavba).funkce["druh:pořadí"]. Klient čte jen atributy na místě (Druh, Mince, Lano, Do...).
local Pouziti = {}
Pouziti.__index = Pouziti

local TOLERANCE = 4
local DAY = 24 * 60 * 60
local OWN = { mill = true, rain = true, guest = true, furnace = true, farm = true } -- pracují samy a smí je používat jen majitel

function Pouziti.new(env: any)
	local self = setmetatable({}, Pouziti)
	self.env = env
	self.rules = env.rules
	self.resources = env.resources
	self.session = {} -- [userId] = { id, shift }
	self.nextUse = {}
	self.casting = {}
	self.lookout = {}
	self.sitting = {}
	self.speed = {} -- [hráč] = { base, set, humanoid }
	return self
end

local function userId(player: any): number
	return player:GetAttribute("ZkusebniId") or player.UserId -- atribut mají jen náhradní hráči ve zkouškách
end

function Pouziti:forget(player: Instance)
	self.nextUse[player], self.casting[player], self.lookout[player] = nil, nil, nil
	self.sitting[player], self.speed[player] = nil, nil
	self.session[userId(player)] = nil
end

-- Místa a jejich stav ---------------------------------------------------------------------
function Pouziti:strength(model: Instance): number
	return self.rules.strength(self.env.tier(model), model:GetAttribute("Uroven") or 0)
end

function Pouziti:spots(model: Instance): { { spot: BasePart, kind: string, key: string } }
	local list, count = {}, {}
	local folder = model:FindFirstChild("Mista")
	for _, spot in if folder then folder:GetChildren() else {} do
		local kind = spot:GetAttribute("Druh")
		if kind == "chest" then
			kind = "storage"
		end
		if kind then
			count[kind] = (count[kind] or 0) + 1
			table.insert(list, { spot = spot, kind = kind, key = kind .. ":" .. count[kind] })
		end
	end
	return list
end

-- První setkání s majitelem: zjistí, jak dlouho byl pryč. Víc než OFFLINE se nepočítá, čas staveb se o zbytek posune.
function Pouziti:open(player: Instance): boolean
	local id = userId(player)
	if self.session[id] then
		return true
	end
	local data = self.env.most.playerData(player)
	if not data then
		return false -- ještě se načítá
	end
	data.funkce = data.funkce or {}
	local now = self.env.now()
	local seen = tonumber(data.funkce.videno) or now
	self.session[id] = { id = self.env.sessionId(), shift = math.max(0, now - seen - self.rules.OFFLINE) }
	data.funkce.videno = now
	return true
end

-- Zapíše, že je majitel právě tady. Podle toho se příště pozná, jak dlouho byl pryč.
function Pouziti:touch(player: Instance)
	local data = self:open(player) and self.env.most.playerData(player)
	if data then
		data.funkce = data.funkce or {}
		data.funkce.videno = self.env.now()
	end
end

-- Těsně před uložením. Nesmí otevřít nové sezení, hráč už možná odchází.
function Pouziti:saving(player: Instance)
	local data = self.env.most.playerData(player)
	if data and data.funkce and data.funkce.videno then
		data.funkce.videno = self.env.now()
	end
end

function Pouziti:state(model: Instance, key: string): any?
	local session = self.session[model:GetAttribute("Majitel")]
	local data = session and self.env.most.buildingData(model)
	if not data then
		return nil -- majitel se ještě načítá, stavba zatím stojí
	end
	data.funkce = data.funkce or {}
	local state = data.funkce[key]
	if not state then
		state = { cas = self.env.now(), s = session.id }
		data.funkce[key] = state
	elseif state.s ~= session.id then
		state.s = session.id
		state.cas = (state.cas or self.env.now()) + session.shift
		if state.konec then
			state.od += session.shift
			state.konec += session.shift
		end
	end
	return state
end

local function put(spot: Instance, name: string, value: any)
	if spot:GetAttribute(name) ~= value then
		spot:SetAttribute(name, value)
	end
end

-- Dopočítá, co stavba udělala od minula, a ukáže to v atributech místa.
function Pouziti:settle(spot: Instance, kind: string, state: any, strength: number)
	local now, rules = self.env.now(), self.rules
	local passed = math.max(0, now - state.cas)
	if kind == "furnace" then
		local every = rules.furnace.every / strength
		local done = math.min(state.fronta or 0, math.floor(passed / every))
		state.fronta = (state.fronta or 0) - done
		state.hotovo = (state.hotovo or 0) + done * rules.furnace.makes
		state.cas = if state.fronta > 0 then state.cas + done * every else now -- rozdělaná dávka pokračuje
		put(spot, "Hotovo", state.hotovo)
		put(spot, "Fronta", state.fronta)
		put(spot, "Do", if state.fronta > 0 then state.cas + state.fronta * every else nil)
		return
	end
	state.cas = now
	if kind == "farm" then
		put(spot, "Plodina", state.plodina)
		put(spot, "Od", state.od)
		put(spot, "Do", state.konec)
		return
	end
	local def = rules[kind]
	local function grow(name: string, every: number, limit: number)
		limit = math.floor(limit * strength)
		state[name] = math.min(limit, (state[name] or 0) + passed / every * strength)
		return state[name] >= limit
	end
	if kind == "mill" then
		local fullRope = grow("lano", def.rope, def.ropeLimit)
		local fullCoins = grow("mince", def.coin, def.coinLimit)
		put(spot, "Lano", math.floor(state.lano))
		put(spot, "Plno", fullRope and fullCoins)
	else
		put(spot, "Plno", grow("mince", def.every, def.limit))
	end
	put(spot, "Mince", math.floor(state.mince))
end

-- Pomůcky pro druhy -----------------------------------------------------------------------------
function Pouziti:needText(need: { [string]: number }): string
	local parts = {}
	for _, id in self.resources.ORDER do
		if need[id] then
			table.insert(parts, `{need[id]} {self.resources.LIST[id].name}`)
		end
	end
	return table.concat(parts, " and ")
end

function Pouziti:boost(player: Instance, id: string, seconds: number, power: number)
	local now = self.env.now()
	local ends = player:GetAttribute("Boost_" .. id) or 0
	if ends > now then
		power = math.max(power, player:GetAttribute("BoostSila_" .. id) or 0)
	end
	player:SetAttribute("BoostSila_" .. id, power)
	player:SetAttribute("Boost_" .. id, math.max(ends, now + seconds))
end

-- Posila se obnoví, až když z ní kus uběhl, nebo když je tahle lepší.
function Pouziti:worthIt(player: Instance, id: string, seconds: number, power: number): boolean
	local left = (player:GetAttribute("Boost_" .. id) or 0) - self.env.now()
	return left < seconds * 0.75 or power > (player:GetAttribute("BoostSila_" .. id) or 0) + 0.01
end

function Pouziti:pay(player: Instance, coins: number): number
	local amount = math.floor(coins * self.rules.boosts(player, self.env.now()).coins + 0.5)
	if amount > 0 then
		self.env.most.addCoins(player, amount)
	end
	return amount
end

-- Druhy: funkce vrátí (chyba pro hráče) nebo (nil, výsledek, který se pošle klientovi) ------------------
local Kinds: { [string]: (any, any) -> (string?, any) } = {}

function Kinds.bed(self, use)
	local time = self.rules.bed.time
	if not self:worthIt(use.player, "rest", time, use.strength) then
		return "You are not tired yet"
	end
	self:boost(use.player, "rest", time, use.strength)
	return nil, { time = time }
end

local function cook(self, use)
	local def = self.rules[use.kind]
	local power = def.power * use.strength
	if not self:worthIt(use.player, "meal", def.time, power) then
		return "You are full. Come back when you are hungry"
	elseif not self.env.most.take(use.player, def.need) then
		return "To cook you need " .. self:needText(def.need)
	end
	self:boost(use.player, "meal", def.time, power)
	return nil, { meal = def.meals[self.env.random(1, #def.meals)] }
end
Kinds.fire, Kinds.kitchen = cook, cook

function Kinds.storage(self, use)
	return nil, { limit = self.env.most.limit(use.player) }
end

local function collectCoins(self, use)
	local coins = math.floor(use.state.mince or 0)
	if coins < 1 then
		return "Nothing to collect yet"
	end
	use.state.mince -= coins
	return nil, { coins = self:pay(use.player, coins) }
end
Kinds.rain, Kinds.guest = collectCoins, collectCoins

function Kinds.mill(self, use)
	local state = use.state
	local rope, coins = math.floor(state.lano), math.floor(state.mince)
	if rope < 1 and coins < 1 then
		return "The mill has just started"
	end
	local added = if rope > 0 then self.env.most.add(use.player, "rope", rope) else 0 -- co se nevejde, zůstane ve mlýně
	if added < 1 and coins < 1 then
		return "Your store is full of Rope!"
	end
	state.lano -= added
	state.mince -= coins
	return nil, { rope = added, coins = self:pay(use.player, coins) }
end

-- Jedno použití: vybrat hotové cihly a hned přiložit další.
function Kinds.furnace(self, use)
	local state, def, most = use.state, self.rules.furnace, self.env.most
	local bricks = if state.hotovo > 0 then most.add(use.player, "brick", state.hotovo) else 0
	state.hotovo -= bricks
	local space = math.max(0, math.floor(def.queue * use.strength) - state.fronta)
	local loads = if state.hotovo > 0 then 0 else space -- plný sklad: nepřikládat, jen by to leželo
	local need = {}
	for id, count in def.need do
		loads = math.min(loads, math.floor(most.get(use.player, id) / count))
	end
	for id, count in def.need do
		need[id] = count * loads
	end
	if loads > 0 and most.take(use.player, need) then
		if state.fronta == 0 then
			state.cas = self.env.now()
		end
		state.fronta += loads
	elseif bricks == 0 then
		if state.hotovo > 0 then
			return "Your store is full of Bricks!"
		end
		return if state.fronta > 0 then "Bricks are baking" else "To bake bricks you need " .. self:needText(def.need)
	end
	return nil, { bricks = bricks, loads = loads * def.makes }
end

function Kinds.farm(self, use)
	local state, def, now = use.state, self.rules.farm, self.env.now()
	if state.plodina then
		if now < state.konec then
			return "Still growing"
		end
		local id = state.plodina
		local crop = def.crops[id]
		state.plodina, state.od, state.konec = nil, nil, nil
		return nil, { harvest = id, coins = self:pay(use.player, (if crop then crop.coins else 0) * use.strength) }
	end
	local crop = typeof(use.extra) == "string" and def.crops[use.extra]
	if not crop then
		return "Pick what to plant"
	elseif not self.env.most.take(use.player, def.need) then
		return "To plant you need " .. self:needText(def.need)
	end
	state.plodina, state.od = use.extra, now
	state.konec = now + crop.time / self:growth(use.model:GetAttribute("Majitel"))
	return nil, { plant = use.extra }
end

-- Sud na dešťovku zrychlí všechna pole majitele.
function Pouziti:growth(owner: number): number
	local best = 0
	for _, model in self.env.buildings() do
		if model:GetAttribute("Majitel") == owner then
			for _, entry in self:spots(model) do
				if entry.kind == "rain" then
					best = math.max(best, self.rules.rain.growth * self:strength(model))
				end
			end
		end
	end
	return 1 + best
end

-- Bez extra = nahodit, extra = čas serveru, kdy hráč zasekl.
function Kinds.fish(self, use)
	local def, now = self.rules.fish, self.env.now()
	local cast = self.casting[use.player]
	if typeof(use.extra) ~= "number" then
		if cast and now < cast.bite then
			return nil, nil -- už nahozeno má
		end
		cast = {
			bite = now + def.bite[1] + self.env.chance() * (def.bite[2] - def.bite[1]),
			zone = def.zone / 2 + 0.12 + self.env.chance() * (1 - def.zone - 0.24),
		}
		self.casting[use.player] = cast
		return nil, { bite = cast.bite, zone = cast.zone, spot = use.spot }
	end
	self.casting[use.player] = nil
	local at = use.extra
	if not cast or at ~= at or at < cast.bite or at > cast.bite + def.sweep * def.sweeps or at > now + 0.15 or now - at > def.late then
		return nil, { lost = true }
	end
	local off = math.abs(self.rules.fishMarker(at - cast.bite) - cast.zone)
	if off > def.zone / 2 + 0.02 then
		return nil, { lost = true }
	end
	local perfect = off <= def.perfect / 2 + 0.01
	local luck = (use.strength - 1) + (if perfect then 0.8 else 0)
	local total, weights = 0, {}
	for index, fish in def.list do
		weights[index] = if perfect and index == 1 then 0 else fish.chance * (1 + fish.luck * luck * 0.6) -- přesný zásah nikdy není bota
		total += weights[index]
	end
	local roll, caught = self.env.chance() * total, #def.list
	for index, weight in weights do
		roll -= weight
		if roll < 0 then
			caught = index
			break
		end
	end
	return nil, { fish = caught, perfect = perfect, coins = self:pay(use.player, def.list[caught].coins) }
end

function Kinds.lookout(self, use)
	local def, now = self.rules.lookout, self.env.now()
	if now < (self.lookout[use.player] or 0) then
		return nil, { nodes = {} } -- dívat se může pořád, hledat jen občas
	end
	self.lookout[use.player] = now + def.cooldown
	local nodes = self.env.discover(math.floor(def.rich * use.strength), def.time)
	self:boost(use.player, "view", def.time, 1)
	return nil, { nodes = nodes }
end

function Kinds.shrine(self, use)
	local data = self.env.most.playerData(use.player)
	if not data then
		return "Wait a moment"
	end
	data.funkce = data.funkce or {}
	local now, def = self.env.now(), self.rules.shrine
	local day = math.floor(now / DAY)
	if data.funkce.den == day then
		return `The temple is resting. Next blessing in {math.ceil(((day + 1) * DAY - now) / 3600)} h`
	end
	data.funkce.den = day
	self:boost(use.player, "blessing", def.time, use.strength)
	return nil, { coins = self:pay(use.player, def.coins * use.strength) }
end

function Kinds.swim()
	return nil, nil -- stačí být ve vodě, hlídá to tickPlayers
end

function Kinds.bench(self, use)
	for player, seat in self.sitting do
		if seat.spot == use.spot and player ~= use.player then
			return "Somebody is sitting here"
		end
	end
	if self.env.sit(use.player, use.spot) then
		self.sitting[use.player] = { spot = use.spot, since = self.env.now(), strength = use.strength }
		return nil, {}
	end
	return nil, nil
end

function Kinds.boat(self, use)
	if typeof(use.extra) ~= "string" or #use.extra > 60 then
		return "Pick where to go"
	elseif not self.env.travel(use.player, use.extra) then
		return "The boat can't land there"
	end
	return nil, { to = use.extra }
end

Pouziti.Kinds = Kinds

-- Vstup ze sítě --------------------------------------------------------------------------------------
function Pouziti:use(player: Instance, uid: any, kind: any, extra: any): boolean
	if (typeof(uid) ~= "string" and typeof(uid) ~= "number") or typeof(kind) ~= "string" or not player:GetAttribute("NaZakladne") then
		return false
	end
	kind = if kind == "chest" then "storage" else kind
	local now = self.env.now()
	if not Kinds[kind] or now < (self.nextUse[player] or 0) then
		return false
	end
	self.nextUse[player] = now + 0.25
	local position = self.env.position(player)
	local model = self.env.find(tostring(uid))
	if not model or not position or not model:GetAttribute("Dokonceno") then
		return false
	end
	local best, bestDistance = nil, self.rules.USE_REACH + TOLERANCE
	for _, entry in self:spots(model) do
		local distance = (entry.spot.Position - position).Magnitude
		if entry.kind == kind and distance <= bestDistance then
			best, bestDistance = entry, distance
		end
	end
	if not best then
		return false
	elseif OWN[kind] and model:GetAttribute("Majitel") ~= userId(player) then
		self.env.send(player, "error", "Only the owner can use this")
		return false
	end
	local strength = self:strength(model)
	local state = nil
	if OWN[kind] then
		self:open(player)
		state = self:state(model, best.key)
		if not state then
			self.env.send(player, "error", "Wait a moment, your base is loading")
			return false
		end
		self:settle(best.spot, kind, state, strength)
	end
	local problem, result = Kinds[kind](self, { player = player, model = model, spot = best.spot, kind = kind, state = state, strength = strength, extra = extra })
	if state then
		self:settle(best.spot, kind, state, strength)
	end
	if problem then
		self.env.send(player, "error", problem)
		return false
	elseif result then
		self.env.send(player, "use", kind, result)
	end
	return true
end

-- Limit skladu ---------------------------------------------------------------------------------------
function Pouziti:storageLimit(owner: number): number
	local def, sum = self.rules.storage, self.resources.START_LIMIT
	for _, model in self.env.buildings() do
		if model:GetAttribute("Majitel") == owner then
			local count = 0
			for _, entry in self:spots(model) do
				count += if entry.kind == "storage" then 1 else 0
			end
			sum += math.floor(math.min(count, def.spots) * def.limit * self:strength(model))
		end
	end
	return math.min(sum, def.max)
end

-- Pravidelná práce ------------------------------------------------------------------------------------
-- Rychlost chůze. Základ dává KopaniServer (boty), tady se jen přičte posila. Kdykoli ho někdo změní, vezme se nový základ.
function Pouziti:applySpeed(player: Instance)
	local humanoid = self.env.humanoid(player)
	if not humanoid then
		self.speed[player] = nil
		return
	end
	local bonus = if player:GetAttribute("NaZakladne") then self.rules.boosts(player, self.env.now()).speed else 0
	local memory = self.speed[player]
	if not memory or memory.humanoid ~= humanoid or math.abs(humanoid.WalkSpeed - memory.set) > 0.01 then
		memory = { base = humanoid.WalkSpeed, set = humanoid.WalkSpeed, humanoid = humanoid }
	end
	local want = memory.base + bonus
	if math.abs(want - memory.set) > 0.01 then
		humanoid.WalkSpeed = want
		memory.set = want
	end
	self.speed[player] = if bonus > 0 then memory else nil
end

function Pouziti:pools(): { { at: Vector3, strength: number } }
	local list = {}
	for _, model in self.env.buildings() do
		for _, entry in self:spots(model) do
			if entry.kind == "swim" then
				table.insert(list, { at = entry.spot.Position, strength = self:strength(model) })
			end
		end
	end
	return list
end

-- Každou vteřinu: rychlost, plavání a lavičky.
function Pouziti:tickPlayers(players: { Instance })
	local now, swim, bench = self.env.now(), self.rules.swim, self.rules.bench
	local pools = nil
	for _, player in players do
		if player:GetAttribute("NaZakladne") then
			local position = self.env.position(player)
			if position and self.env.inWater(player) then
				pools = pools or self:pools()
				for _, pool in pools do
					if (pool.at - position).Magnitude <= swim.reach then
						local left = math.max(0, (player:GetAttribute("Boost_happy") or 0) - now)
						self:boost(player, "happy", math.min(swim.limit * pool.strength, left + swim.perSecond + 1), pool.strength)
						break
					end
				end
			end
			local seat = self.sitting[player]
			if seat and not self.env.sits(player) then
				self.sitting[player] = nil
			elseif seat and now - seat.since >= bench.sit then
				seat.since = now
				self:boost(player, "rest", bench.time, bench.power * seat.strength)
			end
		else
			self.sitting[player], self.casting[player] = nil, nil
		end
		self:applySpeed(player)
	end
end

-- Každých pár vteřin: stavby, které pracují samy, a zapsání, že je hráč tady.
function Pouziti:tickBuildings(players: { Instance })
	for _, player in players do
		self:touch(player)
	end
	for _, model in self.env.buildings() do
		for _, entry in self:spots(model) do
			local state = OWN[entry.kind] and self:state(model, entry.key)
			if state then
				self:settle(entry.spot, entry.kind, state, self:strength(model))
			end
		end
	end
end

return Pouziti
