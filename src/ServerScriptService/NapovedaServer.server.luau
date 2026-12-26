-- Co už hráč ve hře jednou dělal (atribut Umi, id oddělená čárkou). Podle toho NapovedaClient nic neopakuje.
-- Atribut ukládá a při načtení doplňuje StromServer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local learnEvent = ReplicatedStorage:WaitForChild("LearnEvent")
local MAX_LENGTH = 400

learnEvent.OnServerEvent:Connect(function(player: Player, id: any)
	if typeof(id) ~= "string" or #id > 20 or not id:match("^[%l_]+$") then
		return
	end
	local known: string = player:GetAttribute("Umi") or ""
	if not table.find(known:split(","), id) and #known + #id < MAX_LENGTH then
		player:SetAttribute("Umi", if known == "" then id else known .. "," .. id)
	end
end)
