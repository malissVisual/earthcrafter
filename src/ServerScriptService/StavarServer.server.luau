-- Na staveništi vypadá každý jako dělník (přání majitele), v lobby a na základně má hráč svůj vlastní vzhled.
-- Oblek a barvy jsou v modulu Oblek.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Oblek = require(ReplicatedStorage:WaitForChild("Stavar"):WaitForChild("Oblek"))

local LOBBY_X = 290 -- stejná hranice jako v KopaniClient: menší X je staveniště
local APPEARANCE_WAIT = 8 -- déle se na vzhled z Robloxu nečeká

local styles: { [Player]: number } = {}
local since: { [Model]: number } = {}

-- Nejmenší volné číslo, aby dva hráči neměli stejnou přilbu.
local function styleOf(player: Player): number
	if not styles[player] then
		local used = {}
		for _, number in styles do
			used[number] = true
		end
		local free = 1
		while used[free] do
			free += 1
		end
		styles[player] = free
		player:SetAttribute("StavarStyl", free) -- čte Placnuti
	end
	return styles[player]
end

local function onPlayerAdded(player: Player)
	styleOf(player)
	player.CharacterRemoving:Connect(function(character)
		since[character] = nil
		Oblek.forget(character)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	styles[player] = nil
end)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

while true do
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and character.Parent then
			since[character] = since[character] or os.clock()
			local works = root.Position.X < LOBBY_X and not player:GetAttribute("NaZakladne")
			if not works then
				Oblek.takeOff(character)
			elseif Oblek.isWorn(character) and Oblek.skinOf(character) ~= player:GetAttribute("Skin_pracovnik") then
				Oblek.takeOff(character) -- hráč si vyměnil skin, za okamžik se oblékne znovu
			elseif not Oblek.isWorn(character) and (player:HasAppearanceLoaded() or os.clock() - since[character] > APPEARANCE_WAIT) then
				Oblek.wear(character, styleOf(player), player:GetAttribute("Skin_pracovnik")) -- skin nastavuje SkinyServer
			end
		end
	end
	task.wait(0.3)
end
