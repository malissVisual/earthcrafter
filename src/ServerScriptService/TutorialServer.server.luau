-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Tutoriál: nový hráč postaví ohniště (Stavby.LIST.campfire.tutorial). Okno a lekce kreslí TutorialClient.
-- Tady se hráč jen přesune na volné políčko v lobby a po dostavění se mu zapíše "tutorial" do atributu Umi (ukládá StromServer).
-- Kolo samotné běží normálně přes KopaniServer, který o tutoriálu nic neví.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local site = workspace:WaitForChild("Site")
local rooms = workspace:WaitForChild("Mistnosti")

local event = Instance.new("RemoteEvent")
event.Name = "TutorialEvent"
event.Parent = ReplicatedStorage

local COOLDOWN = 1
local last: { [Player]: number } = {}

-- Volné políčko, na kterém nikdo nestojí.
local function freeRoom(): BasePart?
	for index = 5, 1, -1 do
		local model = rooms:FindFirstChild("Pole" .. index)
		local floor = model and model:FindFirstChild("Podlaha")
		if floor and floor:IsA("BasePart") and model:GetAttribute("Stav") == "Empty" then
			return floor
		end
	end
	return nil
end

event.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if now - (last[player] or 0) < COOLDOWN then
		return
	end
	last[player] = now
	if not player:GetAttribute("VLobby") or player:GetAttribute("NaZakladne") or Stavby.tutorialDone(player) then
		return
	end
	local floor, character = freeRoom(), player.Character
	if floor and character and character:FindFirstChild("HumanoidRootPart") then
		character:PivotTo(CFrame.new(floor.Position + Vector3.new(0, 4, 0)) * character:GetPivot().Rotation)
	end
end)

local function finish()
	local def = Stavby.LIST[site:GetAttribute("Building") or ""]
	if site:GetAttribute("Phase") ~= "Show" or not def or not def.tutorial then
		return
	end
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne") and not Stavby.tutorialDone(player) then
			local known = player:GetAttribute("Umi") or ""
			player:SetAttribute("Umi", if known == "" then "tutorial" else known .. ",tutorial")
		end
	end
end
site:GetAttributeChangedSignal("Phase"):Connect(finish)

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
