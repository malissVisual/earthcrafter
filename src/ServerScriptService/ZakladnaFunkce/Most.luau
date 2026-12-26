-- Most mezi ZakladnaFunkce a serverem základny (ServerScriptService.ZakladnaServer.Api). Kdyby se Api změnilo, stačí upravit tady.
local Players = game:GetService("Players")
local Api = require(game:GetService("ServerScriptService"):WaitForChild("ZakladnaServer"):WaitForChild("Api"))
local Suroviny = require(game:GetService("ReplicatedStorage"):WaitForChild("Zakladna"):WaitForChild("Suroviny"))

local Most = { api = Api }
local limitOf: ((Player) -> number)? = nil

function Most.get(player: Player, id: string): number
	return Api.getResource(player, id)
end
function Most.limit(player: Player): number
	return player:GetAttribute("SurLimit") or Suroviny.START_LIMIT
end
function Most.add(player: Player, id: string, amount: number): number
	return if amount > 0 then Api.addResource(player, id, amount) else 0
end
function Most.take(player: Player, need: { [string]: number }): boolean
	return Api.takeResources(player, need)
end
function Most.addCoins(player: Player, amount: number)
	Api.addCoins(player, amount)
end
function Most.playerData(player: Player): { [string]: any }?
	return Api.getData(player)
end
function Most.buildingData(model: Instance): { [string]: any }?
	return Api.buildingData(model.Name)
end

local function refresh(player: Player)
	if limitOf and Api.getData(player) then
		local limit = limitOf(player)
		if player:GetAttribute("SurLimit") ~= limit then
			Api.setLimit(player, limit)
		end
	end
end
function Most.refreshLimits(players: { Player })
	for _, player in players do
		refresh(player)
	end
end

-- compute(player) = limit skladu podle hotových staveb, saving(player) = těsně před uložením.
function Most.start(compute: (Player) -> number, saving: (Player) -> ())
	limitOf = compute
	local function later()
		task.defer(function()
			Most.refreshLimits(Players:GetPlayers())
		end)
	end
	Api.onPlayerReady:Connect(refresh)
	Api.onSaving:Connect(saving)
	for _, name in { "onDone", "onLoaded", "onRemoved", "onMoved" } do
		Api[name]:Connect(later)
	end
end

return Most
