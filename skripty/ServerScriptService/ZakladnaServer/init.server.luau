-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Server základny (ostrov s pozemky). Tady se jen zapojí moduly do hry:
-- Jadro = hráči, pozemky a akce, Stavby = jedna stavba, Teren = výkopy, Ulozeni = DataStore, Api = pro ostatní skripty.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SAVE_EVERY = 90
local CLOSE_TIME = 25

local zakladna = ReplicatedStorage:WaitForChild("Zakladna")
local baseEvent = zakladna:WaitForChild("BaseEvent")
local baseFx = zakladna:WaitForChild("BaseFx")
local Api = require(script.Api)
local Jadro = require(script.Jadro)
local Ulozeni = require(script.Ulozeni)

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("Zakladna_v1")
	end)
	if ok then
		store = result
	else
		warn("[Zakladna] ukládání nejde zapnout:", result)
	end
end

local core = Jadro.new({
	zakladna = zakladna,
	ostrov = workspace:WaitForChild("Ostrov"),
	api = Api,
	saver = Ulozeni.new(store, { quick = RunService:IsStudio() }),
	players = function()
		return Players:GetPlayers()
	end,
	send = function(player, ...)
		baseFx:FireClient(player, ...)
	end,
	lobby = function()
		return workspace.Lobby.LobbySpawn.CFrame * CFrame.new(math.random(-5, 5), 4, math.random(-5, 5))
	end,
	pause = task.wait,
	clock = os.clock,
})
Api.bind(core)

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		core:respawned(player, character)
	end)
	core:join(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	core:leaveGame(player)
end)
baseEvent.OnServerEvent:Connect(function(player, ...)
	core:request(player, ...)
end)

local closing = false
game:BindToClose(function()
	closing = true
	for player in table.clone(core.sessions) do
		task.spawn(core.leaveGame, core, player)
	end
	local limit = os.clock() + CLOSE_TIME
	while core.leaving > 0 and os.clock() < limit do
		task.wait()
	end
end)

while not closing do
	task.wait(SAVE_EVERY)
	for player in table.clone(core.sessions) do
		task.spawn(core.save, core, player)
	end
end
