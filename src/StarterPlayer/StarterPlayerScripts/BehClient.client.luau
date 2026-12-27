-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Sprint: dokud se drží Shift (na ovladači L3), hráč běží o něco rychleji a trochu se rozšíří pohled.
-- Základní rychlost dává server (boty ze stromu, posily na základně). Tady se jen násobí, takže platí i vylepšení.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SPRINT = 1.35 -- kolikrát rychlejší je sprint s prázdnýma rukama (nástroj v ruce se nepočítá)
local MAX_SPEED = 55 -- stejný strop jako ve Vylepseni, rychleji by hráč prolétával zdmi
local SPRINT_FOV = 9 -- o kolik stupňů se rozšíří pohled při plném sprintu
-- Násobek při sprintu podle toho, co hráč nese. Čím těžší, tím pomaleji.
local WEIGHT = {
	latka = 1.3, slama = 1.3, rostliny = 1.28, bambus = 1.25, koliky = 1.25,
	prkna = 1.22, drevo = 1.2, vybava = 1.18, drny = 1.18, kachle = 1.15, hlina = 1.12,
	kamen = 1.07, raw_prkna = 1.14, raw_drevo = 1.12, raw_kamen = 1.04,
}
local OTHER = 1.18 -- materiál, který v tabulce chybí

local player = Players.LocalPlayer
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local action = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("MenuContext"):WaitForChild("Beh") :: InputAction

local current: Humanoid? = nil
local base, set = 16, 16 -- rychlost od serveru a rychlost, kterou jsem nastavil já

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 20) :: Humanoid?
	if not humanoid or player.Character ~= character then
		return
	end
	current, base, set = humanoid, humanoid.WalkSpeed, humanoid.WalkSpeed
	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if current == humanoid and math.abs(humanoid.WalkSpeed - set) > 0.01 then
			base, set = humanoid.WalkSpeed, humanoid.WalkSpeed -- změnil ji server
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local function sprintFactor(): number
	local carry = player:GetAttribute("Carry")
	local top = SPRINT + Vylepseni.value(player, "sprint")
	local loaded = if carry then WEIGHT[carry] or OTHER else top
	return loaded + math.max(0, top - loaded) * Vylepseni.value(player, "lehke") -- silák náklad tolik necítí
end

local wide = 0 -- o kolik je pohled právě širší
-- Až po KopaniClient (Camera + 1), který šířku pohledu každý snímek nastavuje.
RunService:BindToRenderStep("Beh", Enum.RenderPriority.Camera.Value + 2, function(delta)
	local humanoid = current
	if not humanoid or not humanoid.Parent then
		return
	end
	local running = action:GetState() == true and humanoid.MoveDirection.Magnitude > 0.1
	local factor = if running then sprintFactor() else 1
	local want = math.max(base, math.min(base * factor, MAX_SPEED))
	if math.abs(want - set) > 0.01 then
		set = want
		humanoid.WalkSpeed = want
	end

	local goal = if running and not GuiService.ReducedMotionEnabled then SPRINT_FOV * math.min(1.25, (factor - 1) / (SPRINT - 1)) else 0
	if player:GetAttribute("BuffBeh") and humanoid.MoveDirection.Magnitude > 0.1 and not GuiService.ReducedMotionEnabled then
		goal += 4 -- rozběh ze stromu (Light Feet, Job Well Done...)
	end
	wide += (goal - wide) * math.min(1, delta * 7)
	local camera = workspace.CurrentCamera
	local fov = player:GetAttribute("Fov")
	if camera and fov and player:GetAttribute("NaZakladne") then
		if camera.CameraType == Enum.CameraType.Custom then
			camera.FieldOfView = math.min(120, fov + wide)
		end
	elseif camera and wide > 0.05 then
		camera.FieldOfView = math.min(120, camera.FieldOfView + wide)
	end
end)
