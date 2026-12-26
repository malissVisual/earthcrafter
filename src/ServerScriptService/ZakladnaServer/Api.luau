-- Rozhraní serveru základny pro ostatní serverové skripty (hlavně ZakladnaFunkce). Stav drží Jadro, tady je jen přístup k němu.
--[[
	POUŽITÍ
	local Api = require(game.ServerScriptService:WaitForChild("ZakladnaServer"):WaitForChild("Api"))

	SUROVINY A PENÍZE (hodnota je v atributu Sur_<id>, měň ji jen přes Api)
	Api.getResource(player, "wood") -> number
	Api.addResource(player, "wood", 5) -> kolik se opravdu vešlo (hlídá SurLimit, co je navíc, propadne)
	Api.addResource(player, "wood", -3) -> -3, nebo 0, když jich tolik nemá
	Api.takeResources(player, { wood = 2, leaves = 3 }) -> true = všechno odečteno, false = něco chybí a nic se nevzalo
	Api.addCoins(player, 50) -> true.   Api.addCoins(player, -50) -> false, když na to nemá
	Api.setLimit(player, 250) -- nastaví SurLimit. Volá ho ZakladnaFunkce (sklady), Jadro dá na začátku Suroviny.START_LIMIT

	UKLÁDANÉ TABULKY (piš do nich přímo, samy se uloží)
	Api.getData(player) -> tabulka hráče, nil = ještě se načítá. Pro každou věc si udělej vlastní klíč: data.farm = {...}
	Api.buildingData(uid) -> tabulka jedné stavby, nil = taková stavba není. Přežije přesun i vylepšení, zmizí s odebráním.
	Smí v nich být jen čísla, texty, true/false a tabulky. Klíče buď 1..n bez děr, nebo texty. Čas ukládej jako os.time().

	STAVBY
	Api.building(uid) -> { uid, model, plan, owner, level, done } nebo nil. uid je pořád stejné, i po novém připojení.
	Api.buildingsOf(player) -> seznam uid
	Místa na používání jsou ve stavbě: model.Mista, každý Part má atribut Druh. Vznikají, až je stavba hotová.

	SIGNÁLY (:Connect(fn) vrací spojení s :Disconnect())
	Api.onPlayerReady  (player)                    data jsou načtená. Kdo se připojí později, dostane i hráče, co už hotoví jsou.
	Api.onDone         (uid, model, owner, level)  stavba dokončená (level 0) nebo hotové vylepšení (level 1, 2...)
	Api.onLoaded       (uid, model, owner, level)  hotová stavba postavená z uložených dat. Taky se přehraje opožděně.
	Api.onRemoved      (uid, owner, reason)        reason: "removed" = odebral ji majitel, "unloaded" = majitel odešel ze hry
	Api.onMoved        (uid, model, owner)         přesunutá stavba (Mista jsou nová!)
	Api.onSaving       (player)                    těsně před zabalením dat. Tady můžeš dopsat, co ještě v getData není. NESMÍ čekat.

	DROBNOSTI
	Api.allow(player, "fish", 2) -> false, když to hráč dělá víc než 2x za sekundu
	Api.isNear(player, position, 12) -> boolean
	Api.error(player, "text") -- hláška hráči (BaseFx "error"), anglicky
	Api.send(player nebo nil, kind, ...) -- BaseFx jednomu hráči, nil = všem na základně
]]
local Api = {}

local core: any = nil

local function signal()
	local list: { any } = {}
	local self = { replay = nil :: any }
	function self:Connect(callback)
		local connection = { callback = callback }
		function connection:Disconnect()
			local index = table.find(list, connection)
			if index then
				table.remove(list, index)
			end
		end
		table.insert(list, connection)
		if self.replay then
			for _, args in self.replay() do
				task.spawn(callback, table.unpack(args))
			end
		end
		return connection
	end
	function self:Fire(...)
		for _, connection in table.clone(list) do
			task.spawn(connection.callback, ...)
		end
	end
	return self
end

Api.onPlayerReady = signal()
Api.onDone = signal()
Api.onLoaded = signal()
Api.onRemoved = signal()
Api.onMoved = signal()
Api.onSaving = signal()

-- Volá jen ZakladnaServer (a zkoušky).
function Api.bind(newCore: any)
	core = newCore
	Api.onPlayerReady.replay = function()
		return core:readyPlayers()
	end
	Api.onLoaded.replay = function()
		return core:finishedBuildings()
	end
end

function Api.getResource(player: Player, id: string): number
	return player:GetAttribute("Sur_" .. id) or 0
end

function Api.addResource(player: Player, id: string, amount: number): number
	return if core then core:addResource(player, id, amount) else 0
end

function Api.takeResources(player: Player, need: { [string]: number }): boolean
	return core ~= nil and core:takeResources(player, need)
end

function Api.addCoins(player: Player, amount: number): boolean
	return core ~= nil and core:addCoins(player, amount)
end

function Api.setLimit(player: Player, limit: number)
	player:SetAttribute("SurLimit", math.max(1, math.floor(limit)))
end

function Api.getData(player: Player): { [string]: any }?
	local session = core and core.sessions[player]
	return session and session.ready and session.data or nil
end

function Api.buildingData(uid: string): { [string]: any }?
	local building = core and core.buildings[uid]
	return building and building.data
end

function Api.building(uid: string): any
	local building = core and core.buildings[uid]
	if not building then
		return nil
	end
	return { uid = uid, model = building.model, plan = building.plan, owner = building.owner, level = building.level, done = building.done }
end

function Api.buildingsOf(player: Player): { string }
	local list = {}
	if core then
		for uid, building in core.buildings do
			if building.owner == player then
				table.insert(list, uid)
			end
		end
	end
	return list
end

function Api.allow(player: Player, key: string, perSecond: number): boolean
	return core ~= nil and core:allow(player, "api_" .. key, perSecond, math.max(1, perSecond))
end

function Api.isNear(player: Player, position: Vector3, distance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

function Api.error(player: Player, text: string)
	Api.send(player, "error", text)
end

function Api.send(player: Player?, kind: string, ...: any)
	if core then
		core:send(player, kind, ...)
	end
end

return Api
