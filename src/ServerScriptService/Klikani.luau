-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Všechno ve hře se dělá klikem, žádné klávesy ani ProximityPrompt (přání majitele).
-- Server tady přihlásí věc, na kterou jde kliknout. KopaniClient ji podle štítku "Klik" najde, napíše, co klik udělá,
-- a pošle UseEvent(part, co). Jestli to jde, rozhodne až funkce run na serveru.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Klikani = {}
local COOLDOWN = 0.08
local SLACK = 4 -- hráč je na serveru o kousek jinde než u sebe

type Run = (Player, string?) -> ()
local uses: { [BasePart]: { reach: number, run: Run } } = {}
local last: { [Player]: number } = {}
local event = Instance.new("RemoteEvent")
event.Name = "UseEvent"
event.Parent = ReplicatedStorage

-- kind = druh pro KopaniClient, center a size = krabice kolem věci (proti dílu part), na kterou se míří.
function Klikani.add(part: BasePart, kind: string, reach: number, run: Run, center: CFrame?, size: Vector3?)
	uses[part] = { reach = reach, run = run }
	part:SetAttribute("Klik", kind)
	part:SetAttribute("KlikDosah", reach)
	part:SetAttribute("KlikStred", center or CFrame.identity)
	part:SetAttribute("KlikVelikost", size or part.Size)
	part.Destroying:Connect(function()
		uses[part] = nil
	end)
	CollectionService:AddTag(part, "Klik")
end

-- Věc už nejde kliknout (třeba zatlučený kolík), díl ale zůstává.
function Klikani.remove(part: BasePart)
	uses[part] = nil
	CollectionService:RemoveTag(part, "Klik")
	part:SetAttribute("Klik", nil)
end

event.OnServerEvent:Connect(function(player: Player, part: any, what: any)
	local use = if typeof(part) == "Instance" then uses[part :: BasePart] else nil
	local now = os.clock()
	if not use or (what ~= nil and typeof(what) ~= "string") or now - (last[player] or 0) < COOLDOWN then
		return
	end
	last[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local at = (part.CFrame * part:GetAttribute("KlikStred")):PointToObjectSpace(root.Position)
	local half = part:GetAttribute("KlikVelikost") / 2
	local away = (at - at:Max(-half):Min(half)).Magnitude
	if away <= use.reach + SLACK then
		use.run(player, what)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)

return Klikani
