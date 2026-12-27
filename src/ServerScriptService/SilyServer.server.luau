-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Odměna za dokončenou stavbu (uzel Big Tipper ve stromu). Nápis FINISH BONUS ukáže SilyClient.
-- Dřívější schopnosti (dynamit, dron, krtek...) jsou schválně pryč, záloha je v ServerStorage.KopaniZaloha.VelkyStrom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local KopaniApi = require(ServerScriptService:WaitForChild("KopaniApi"))
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent")
local site = workspace:WaitForChild("Site")

while not KopaniApi.ready do
	task.wait(0.1)
end

-- Dostane ji každý, kdo v tomhle kole něco vykopal nebo položil.
local before: { [Player]: number } = {}
local function workOf(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	return if stats then stats.Dug.Value + stats.Built.Value else 0
end
local function onPhase()
	local phase = site:GetAttribute("Phase")
	if phase == "Choose" then
		table.clear(before)
		for _, player in Players:GetPlayers() do
			before[player] = workOf(player)
		end
	elseif phase == "Show" then
		-- Odměna za stavbu (def.reward ve Stavby) + bonus ze stromu.
		local def = Stavby.LIST[site:GetAttribute("Building") or ""]
		for _, player in Players:GetPlayers() do
			if workOf(player) <= (before[player] or 0) then
				continue
			end
			if def and KopaniApi.finished then
				KopaniApi.finished(player, site:GetAttribute("Building")) -- razítko BUILT na kartě
			end
			local bonus = (def and def.reward or 0) + Vylepseni.value(player, "hotovo")
			if bonus > 0 then
				KopaniApi.addMoney(player, bonus)
				powerEvent:FireClient(player, "Finish", bonus)
			end
		end
	end
end
site:GetAttributeChangedSignal("Phase"):Connect(onPhase)
onPhase()
Players.PlayerRemoving:Connect(function(player)
	before[player] = nil
end)
