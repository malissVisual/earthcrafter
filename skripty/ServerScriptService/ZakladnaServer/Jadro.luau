-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Jádro serveru základny: hráči, pozemky, suroviny, akce z BaseEvent. Všechno, co přijde od klienta, se tu kontroluje.
-- Okolí (hráči, posílání zpráv, ukládání, čas) dostává v env, takže jde celé vyzkoušet i bez Play.
local Stavby = require(script.Parent.Stavby)
local Teren = require(script.Parent.Teren)

local Jadro = {}
Jadro.__index = Jadro

local ERROR_GAP = 0.8 -- stejná hláška nejvýš jednou za tuhle dobu

-- Čí je pozemek: atributy pro klienta a cedule u vchodu. owner = nil je volný.
local function setOwner(plot: any, owner: any)
	plot.owner = owner
	plot.model:SetAttribute("Majitel", owner and owner.UserId)
	plot.model:SetAttribute("Jmeno", owner and owner.DisplayName)
	local sign = plot.model:FindFirstChild("Cedule")
	local label = sign and sign:FindFirstChild("Jmeno", true)
	if label then
		label.Text = if owner then owner.DisplayName .. "'s Base" else "FREE PLOT"
	end
end

-- env = { zakladna, ostrov, api, saver, players() -> {Player}, send(player, kind, ...), lobby() -> CFrame, pause(), clock() }
function Jadro.new(env: any): any
	local self = setmetatable({}, Jadro)
	self.env = env
	self.Katalog = require(env.zakladna.Katalog)
	self.Pravidla = require(env.zakladna.Pravidla)
	self.Stavitel = require(env.zakladna.Stavitel)
	self.Suroviny = require(env.zakladna.Suroviny)
	self.sessions = {} :: { [any]: any }
	self.buildings = {} :: { [string]: any }
	self.plots = {} :: { any }
	self.budgets = {} :: { [any]: any }
	self.leaving = 0 -- kolik odchozích se ještě ukládá
	for index = 1, 4 do
		local model = env.ostrov:FindFirstChild("Pozemek" .. index)
		if model and (model.PrimaryPart or model:FindFirstChild("Zem")) then
			local built = model:FindFirstChild("Stavby")
			if not built then
				built = Instance.new("Folder")
				built.Name = "Stavby"
				built.Parent = model
			end
			local zem = model.PrimaryPart or model:FindFirstChild("Zem")
			local teren = Teren.new(workspace.Terrain, self.Pravidla.ground(model), zem.Size)
			local plot = { index = index, model = model, folder = built, teren = teren, owner = nil }
			setOwner(plot, nil)
			table.insert(self.plots, plot)
		end
	end
	return self
end

-- Pomůcky ------------------------------------------------------------------------------
-- player = nil pošle všem, kdo jsou na základně.
function Jadro:send(player: any, kind: string, ...: any)
	if player then
		self.env.send(player, kind, ...)
		return
	end
	for _, other in self.env.players() do
		if other:GetAttribute("NaZakladne") then
			self.env.send(other, kind, ...)
		end
	end
end

function Jadro:fail(player: any, text: string)
	if self:allow(player, "error_" .. text, 1 / ERROR_GAP, 1) then
		self:send(player, "error", text)
	end
end

-- Kolikrát za sekundu smí hráč něco dělat (burst = kolik najednou).
function Jadro:allow(player: any, key: string, perSecond: number, burst: number): boolean
	local budgets = self.budgets[player]
	if not budgets then
		budgets = {}
		self.budgets[player] = budgets
	end
	local now = self.env.clock()
	local budget = budgets[key]
	if not budget then
		budget = { left = burst, at = now }
		budgets[key] = budget
	end
	budget.left = math.min(burst, budget.left + (now - budget.at) * perSecond)
	budget.at = now
	if budget.left < 1 then
		return false
	end
	budget.left -= 1
	return true
end

local function rootOf(player: any): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

function Jadro:moveTo(player: any, target: CFrame, atBase: boolean)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)
	local character = player.Character
	if character and character.Parent and (player:GetAttribute("NaZakladne") == true) == atBase then
		character:PivotTo(target)
	end
end

function Jadro:arrival(): CFrame
	local spot = self.env.ostrov:FindFirstChild("Prichod")
	local random = CFrame.new(math.random(-3, 3), 4, math.random(-3, 3))
	return if spot then spot.CFrame * random else CFrame.new(0, 20, 0)
end

-- Suroviny a peníze ------------------------------------------------------------------------
function Jadro:addResource(player: any, id: string, amount: number, overLimit: boolean?): number
	local session = self.sessions[player]
	if not session or not session.ready or not self.Suroviny.LIST[id] or typeof(amount) ~= "number" or amount ~= amount then
		return 0
	end
	amount = if amount < 0 then math.ceil(amount) else math.floor(amount)
	local has = self.Suroviny.get(player, id)
	if amount < 0 then
		if has < -amount then
			return 0
		end
	elseif not overLimit then
		amount = math.clamp((player:GetAttribute("SurLimit") or self.Suroviny.START_LIMIT) - has, 0, amount)
	end
	if amount ~= 0 then
		player:SetAttribute("Sur_" .. id, has + amount)
	end
	return amount
end

function Jadro:takeResources(player: any, need: { [string]: number }): boolean
	local session = self.sessions[player]
	if not session or not session.ready then
		return false
	end
	for id, count in need do
		if not self.Suroviny.LIST[id] or count < 0 or self.Suroviny.get(player, id) < count then
			return false
		end
	end
	for id, count in need do
		self:addResource(player, id, -count)
	end
	return true
end

function Jadro:addCoins(player: any, amount: number): boolean
	local stats = player:FindFirstChild("leaderstats")
	local money = stats and stats:FindFirstChild("Money")
	if not money or typeof(amount) ~= "number" or amount ~= amount then
		return false
	end
	amount = math.floor(amount)
	if amount < 0 and money.Value < -amount then
		return false
	end
	money.Value += amount
	return true
end

-- Body a úrovně ---------------------------------------------------------------------------
-- Body nikdy neklesnou a odebrání se stejnou stavbou znovu je nepřidá: pamatuje se nejvyšší počet kusů a vylepšení.
function Jadro:score(player: any, quiet: boolean?)
	local session = self.sessions[player]
	local copies, upgrades = {}, {}
	for _, building in self.buildings do
		if building.owner == player and building.done then
			local id = building.plan.id
			copies[id] = (copies[id] or 0) + 1
			upgrades[id] = (upgrades[id] or 0) + building.level
		end
	end
	local record = session.record
	for id, count in copies do
		local old = record[id] or { 0, 0 }
		record[id] = { math.max(old[1], count), math.max(old[2], upgrades[id]) }
	end
	local sum = 0
	for id, best in record do
		local plan = self.Katalog.LIST[id]
		if plan then
			sum += self.Pravidla.points(plan, best[1], best[2])
		end
	end
	session.points = math.max(session.points, sum)
	local tier = self.Katalog.tierFor(session.points)
	local before = player:GetAttribute("Uroven_zakladny") or 1
	player:SetAttribute("Body", session.points)
	player:SetAttribute("Uroven_zakladny", tier)
	if tier > before and not quiet then
		self:send(player, "tier", tier)
	end
end

-- Uložená data -----------------------------------------------------------------------------
-- Zabalí všechno, co se ukládá. Stavby, které se ještě nestihly postavit nebo jejich plán ve hře není, jdou dál tak, jak byly.
function Jadro:pack(player: any): any
	local session = self.sessions[player]
	self.env.api.onSaving:Fire(player)
	local resources = {}
	for _, id in self.Suroviny.ORDER do
		local count = self.Suroviny.get(player, id)
		if count > 0 then
			resources[id] = count
		end
	end
	local list = {}
	for _, building in self.buildings do
		if building.owner == player then
			table.insert(list, Stavby.pack(building))
		end
	end
	table.sort(list, function(a, b)
		return a.u < b.u
	end)
	table.move(session.waiting, 1, #session.waiting, #list + 1, list)
	table.move(session.unknown, 1, #session.unknown, #list + 1, list)
	return { r = resources, p = session.points, k = session.record, n = session.counter, d = session.data, b = list }
end

local function whole(value: any): number
	return if typeof(value) == "number" and value == value and value > 0 and value < 1e9 then math.floor(value) else 0
end

function Jadro:unpack(player: any, session: any, saved: any)
	local source = if typeof(saved) == "table" then saved else {}
	session.points = whole(source.p)
	session.counter = whole(source.n)
	session.data = if typeof(source.d) == "table" then source.d else {}
	for id, best in if typeof(source.k) == "table" then source.k else {} do
		if typeof(id) == "string" and typeof(best) == "table" then
			session.record[id] = { whole(best[1]), whole(best[2]) }
		end
	end
	for _, raw in if typeof(source.b) == "table" then source.b else {} do
		if typeof(raw) == "table" then
			table.insert(session.waiting, raw)
		end
	end
	local resources = if typeof(source.r) == "table" then source.r else {}
	for _, id in self.Suroviny.ORDER do
		player:SetAttribute("Sur_" .. id, whole(resources[id]))
	end
	player:SetAttribute("SurLimit", self.Suroviny.START_LIMIT)
end

local PROBLEMS = {
	off = "Saving is off right now. Your base will not be saved!",
	broken = "Your saved base could not be read. Nothing was changed, but this visit will not be saved.",
	failed = "Your base could not be loaded. You can play, but this visit will not be saved. Try to rejoin!",
}

function Jadro:join(player: any)
	if self.sessions[player] then
		return
	end
	local session = { ready = false, waiting = {}, unknown = {}, record = {}, points = 0, counter = 0, data = {}, plot = nil, save = nil, building = false }
	self.sessions[player] = session
	local record = self.env.saver:load(player.UserId, function()
		return self.sessions[player] == session
	end)
	if not record or self.sessions[player] ~= session then
		return
	end
	session.save = record
	self:unpack(player, session, record.data)
	session.ready = true
	self:score(player, true)
	player:SetAttribute("ZakladnaNactena", true)
	player:SetAttribute("ZakladnaUklada", record.canSave)
	self.env.api.onPlayerReady:Fire(player)
end

function Jadro:readyPlayers(): { { any } }
	local list = {}
	for player, session in self.sessions do
		if session.ready then
			table.insert(list, { player })
		end
	end
	return list
end

function Jadro:finishedBuildings(): { { any } }
	local list = {}
	for uid, building in self.buildings do
		if building.done and building.ready then
			table.insert(list, { uid, building.model, building.owner, building.level })
		end
	end
	return list
end

function Jadro:save(player: any)
	local session = self.sessions[player]
	if session and session.ready and session.save.canSave then
		self.env.saver:save(session.save, self:pack(player))
		if session.save.lost and self.sessions[player] == session then
			player:SetAttribute("ZakladnaUklada", false)
			self:fail(player, "Your base is open on another server. This visit will not be saved.")
		end
	end
end

-- Hráč odešel ze hry: zabalit hned, uložit, zbourat a uvolnit pozemek. Smí se zavolat i dvakrát.
function Jadro:leaveGame(player: any)
	local session = self.sessions[player]
	if not session then
		return
	end
	self.leaving += 1
	local packed = if session.ready then self:pack(player) else nil
	self.sessions[player] = nil
	self.budgets[player] = nil
	session.waiting = {}
	if session.plot then
		task.spawn(function()
			self:clearPlot(player, session.plot)
		end)
	end
	if packed then
		self.env.saver:save(session.save, packed, true)
	end
	self.leaving -= 1
end

-- Pozemky ----------------------------------------------------------------------------------
function Jadro:clearPlot(player: any, plot: any)
	local list = {}
	for _, building in self.buildings do
		if building.plot == plot then
			table.insert(list, building)
		end
	end
	for _, building in list do
		self.env.api.onRemoved:Fire(building.uid, player, "unloaded")
		Stavby.destroy(self, building)
		self.env.pause()
	end
	setOwner(plot, nil)
	-- kdo na místo čekal, dostane ho
	for _, other in self.env.players() do
		if other:GetAttribute("NaZakladne") and self:givePlot(other) then
			break
		end
	end
end

function Jadro:givePlot(player: any): boolean
	local session = self.sessions[player]
	if not session or not session.ready or session.plot then
		return false
	end
	for _, plot in self.plots do
		if not plot.owner then
			setOwner(plot, player)
			session.plot = plot
			player:SetAttribute("Pozemek", plot.index)
			task.spawn(function()
				self:restore(player, session)
			end)
			return true
		end
	end
	return false
end

function Jadro:newUid(player: any, session: any): string
	session.counter += 1
	return `{player.UserId}_{session.counter}`
end

-- Postaví uložené stavby jednu po druhé.
function Jadro:restore(player: any, session: any)
	while self.sessions[player] == session and #session.waiting > 0 do
		local raw = session.waiting[1]
		local entry = Stavby.read(self, raw)
		local zem = session.plot.model.PrimaryPart or session.plot.model.Zem
		if entry then
			local width, length = self.Pravidla.footprint(entry.plan.size, entry.rot)
			if math.abs(entry.x) + width / 2 > zem.Size.X / 2 + 1 or math.abs(entry.z) + length / 2 > zem.Size.Z / 2 + 1 then
				entry = nil
			end
		end
		if entry then
			local uid = entry.uid
			if not uid or self.buildings[uid] then
				uid = self:newUid(player, session)
			end
			raw.u = uid
			table.remove(session.waiting, 1)
			session.building = true
			local ok, building = pcall(Stavby.build, self, session.plot, player, uid, entry, self.env.pause)
			session.building = false
			if not ok then
				warn("[Zakladna] stavbu", raw.p, "nejde postavit:", building)
				local half = self.buildings[uid]
				if half then
					Stavby.destroy(self, half)
				end
				if self.sessions[player] == session then
					table.insert(session.unknown, raw)
				end
			elseif building.ready and building.done then
				self.env.api.onLoaded:Fire(uid, building.model, player, building.level)
			end
		else
			-- neznámý plán nebo místo mimo pozemek: nestaví se, ale neztratí se
			table.remove(session.waiting, 1)
			table.insert(session.unknown, raw)
		end
		self.env.pause()
	end
	if self.sessions[player] == session then
		self:score(player, true)
	end
end

-- Akce hráče --------------------------------------------------------------------------------
local actions: { [string]: (any, any, any, ...any) -> () } = {}

-- Cesta na základnu. Kdo už tam je, vrátí se na začátek ostrova (třeba když někde uvázne).
function actions.go(self, player, session)
	if not session.ready then
		self:fail(player, "Your base is still loading, try again in a moment")
		return
	end
	if #self.plots == 0 or not rootOf(player) then
		return
	end
	if player:GetAttribute("Pushing") then
		self:fail(player, "Put the wheelbarrow down first")
		return
	end
	local first = not player:GetAttribute("NaZakladne")
	player:SetAttribute("NaZakladne", true)
	if not session.plot and not self:givePlot(player) then
		self:send(player, "error", "All plots are taken. You can still help your friends!")
	end
	if first and session.save.problem and not session.warned then
		session.warned = true
		self:send(player, "error", PROBLEMS[session.save.problem] or PROBLEMS.failed)
	end
	self:moveTo(player, self:arrival(), true)
end

function actions.leave(self, player)
	if player:GetAttribute("NaZakladne") then
		player:SetAttribute("NaZakladne", nil)
		self:moveTo(player, self.env.lobby(), false)
	end
end

function actions.place(self, player, session, id, x, z, rot)
	local plan = typeof(id) == "string" and self.Katalog.LIST[id]
	local plot, root = session.plot, rootOf(player)
	if not plan or not plot or not root then
		return
	end
	if #session.waiting > 0 or session.building then
		self:fail(player, "Your base is still loading, try again in a moment")
		return
	end
	if plan.tier > self.Katalog.tierFor(session.points) then
		self:fail(player, `Reach {self.Katalog.TIERS[plan.tier].name} to unlock this`)
		return
	end
	local ok, reason = self.Pravidla.canPlace(plot.model, plan, x, z, rot)
	if not ok then
		self:fail(player, reason)
		return
	end
	if self.Pravidla.distance(self.Pravidla.frameOf(plot.model, x, z, rot), plan.size, root.Position) > self.Pravidla.PLACE_REACH then
		self:fail(player, "Come closer")
		return
	end
	if not self:addCoins(player, -plan.price) then
		self:fail(player, "Not enough coins")
		return
	end
	local uid = self:newUid(player, session)
	local entry = { plan = plan, x = x, z = z, rot = rot, level = 0, done = false, active = 1, have = {}, data = {} }
	local built, problem = pcall(Stavby.build, self, plot, player, uid, entry)
	if not built then
		warn("[Zakladna] stavbu", id, "nejde založit:", problem)
		if self.buildings[uid] then
			Stavby.destroy(self, self.buildings[uid])
		end
		self:addCoins(player, plan.price)
		self:fail(player, "This building is not ready yet")
		return
	end
	self:send(nil, "placed", uid)
	if self.buildings[uid].done then
		self:finished(self.buildings[uid])
	end
end

-- Stavba, kterou smí hráč měnit (jen majitel).
function Jadro:own(player: any, uid: any): any
	local building = typeof(uid) == "string" and self.buildings[uid]
	if not building or not building.ready then
		return nil
	end
	if building.owner ~= player then
		self:fail(player, "Only the owner can do that")
		return nil
	end
	return building
end

function Jadro:finished(building: any)
	local owner = building.owner
	local coins = 0
	if building.level == 0 then
		coins = self.Pravidla.reward(building.plan)
		self:addCoins(owner, coins)
	end
	local before = self.sessions[owner].points
	self:score(owner)
	self:send(nil, "done", building.uid, building.level, coins, self.sessions[owner].points - before)
	self.env.api.onDone:Fire(building.uid, building.model, owner, building.level)
end

function actions.work(self, player, _, uid)
	local building = typeof(uid) == "string" and self.buildings[uid]
	local root = rootOf(player)
	if not building or not building.ready or not building.active or not root then
		return
	end
	if self.Pravidla.distance(building.frame, building.plan.size, root.Position) > self.Pravidla.WORK_REACH then
		self:fail(player, "Come closer")
		return
	end
	local left = self.Pravidla.missing(building.model, building.plan)
	local id = self.Pravidla.pick(left, function(name)
		return self.Suroviny.get(player, name)
	end)
	if not id then
		local wanted
		for _, name in self.Suroviny.ORDER do
			if left[name] and (not wanted or left[name] > left[wanted]) then
				wanted = name
			end
		end
		self:fail(player, if wanted then `You need {self.Suroviny.LIST[wanted].name}` else "Nothing to do here")
		return
	end
	if self:addResource(player, id, -1) ~= -1 then
		return
	end
	local stage, pieces, points, result = Stavby.work(self, building, id)
	self:send(nil, "piece", uid, stage, pieces, points, player, id)
	if result == "stage" then
		self:send(nil, "stage", uid, building.active)
	elseif result == "done" then
		self:finished(building)
	end
end

function actions.upgrade(self, player, _, uid)
	local building = self:own(player, uid)
	local upgrade = building and building.plan.upgrades[building.level + 1]
	if not building then
		return
	end
	if not building.done or building.active then
		self:fail(player, "Finish the building first")
	elseif not upgrade then
		self:fail(player, "Already at the top level")
	elseif not self:addCoins(player, -upgrade.price) then
		self:fail(player, "Not enough coins")
	else
		local ok, result = pcall(Stavby.upgrade, self, building)
		if not ok then
			warn("[Zakladna] vylepšení", building.plan.id, "nejde:", result)
			self:addCoins(player, upgrade.price)
			self:fail(player, "This upgrade is not ready yet")
		elseif result == "done" then
			self:finished(building)
		else
			self:send(nil, "stage", uid, building.active)
		end
	end
end

function actions.move(self, player, session, uid, x, z, rot)
	local building = self:own(player, uid)
	if not building then
		return
	end
	if not self.Pravidla.canMove(building.plan) then
		self:fail(player, "Buildings that are dug into the ground can't be moved")
		return
	end
	local ok, reason = self.Pravidla.canPlace(session.plot.model, building.plan, x, z, rot, uid)
	if not ok then
		self:fail(player, reason)
		return
	end
	Stavby.move(self, building, x, z, rot)
	self:send(nil, "placed", uid)
	self.env.api.onMoved:Fire(uid, building.model, player)
end

function actions.remove(self, player, _, uid)
	local building = self:own(player, uid)
	if not building then
		return
	end
	local used = Stavby.used(self, building)
	if next(used) == nil or self.Katalog.work(used) == 0 then
		self:addCoins(player, building.plan.price) -- jen položený náčrt: vrací se celá cena
	end
	for id, count in used do
		self:addResource(player, id, math.floor(count * self.Pravidla.REFUND), true)
	end
	Stavby.destroy(self, building)
	self.env.api.onRemoved:Fire(uid, player, "removed")
end

local LIMITS = { go = { 0.5, 2 }, leave = { 0.5, 2 }, work = nil, place = { 2, 3 }, move = { 2, 3 }, remove = { 2, 3 }, upgrade = { 2, 3 } }

-- Všechno z BaseEvent. Akce, které tu nejsou (gather, use), patří ZakladnaFunkce.
function Jadro:request(player: any, action: any, ...: any)
	local run = typeof(action) == "string" and actions[action]
	local session = self.sessions[player]
	if not run or not session then
		return
	end
	local limit = LIMITS[action] or { self.Pravidla.WORK_RATE, 3 }
	if not self:allow(player, action, limit[1], limit[2]) then
		return
	end
	if action ~= "go" and action ~= "leave" and (not session.ready or not player:GetAttribute("NaZakladne")) then
		return
	end
	run(self, player, session, ...)
end

-- Kdo umřel na základně, oživne na základně.
function Jadro:respawned(player: any, character: Model)
	if player:GetAttribute("NaZakladne") and character:WaitForChild("HumanoidRootPart", 10) then
		task.wait(0.15)
		if player.Character == character then
			self:moveTo(player, self:arrival(), true)
		end
	end
end

return Jadro
