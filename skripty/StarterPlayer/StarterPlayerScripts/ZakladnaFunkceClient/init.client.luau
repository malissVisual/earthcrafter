-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Sbírání surovin a používání staveb na straně hráče. Rozhoduje ServerScriptService.ZakladnaFunkce, tady je jen vzhled a ovládání.
-- Zdroje = stromy a kameny, Mista = výzvy ve stavbách, Rybar = rybaření, Posily = ikonky, Ruce = nástroj v ruce, Efekt = částice a zvuky.
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UI = script.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Karta = require(UI:WaitForChild("Karta"))
local Umisteni = require(UI:WaitForChild("Umisteni"))
local Menu = require(script.Parent:WaitForChild("ZakladnaMenu"))
local Efekt = require(script:WaitForChild("Efekt"))
local Ruce = require(script:WaitForChild("Ruce"))
local Zdroje = require(script:WaitForChild("Zdroje"))
local Rybar = require(script:WaitForChild("Rybar"))
local Mista = require(script:WaitForChild("Mista"))
local Posily = require(script:WaitForChild("Posily"))

local player = Stav.player
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local context = inputs:WaitForChild("FunkceContext") :: InputContext
local gather, craft = context:WaitForChild("Sbirat") :: InputAction, context:WaitForChild("Lano") :: InputAction
local baseFx = Stav.zakladna:WaitForChild("BaseFx")

local atBase = false
local quietUntil = 0 -- klik, který zavřel okno, nesmí hned sekat
local function busy(): boolean
	return Menu.otevreno() or Karta.otevreno() or Umisteni.aktivni() ~= nil or Mista.otevreno()
end

Efekt.start()
Posily.start(craft)
Rybar.start(gather)
Mista.start(function()
	quietUntil = os.clock() + 0.35
end)

craft.Pressed:Connect(function()
	if atBase and not busy() then
		Stav.posli("use", "", "rope")
	end
end)
inputs:WaitForChild("ZakladnaContext"):WaitForChild("Zavrit").Pressed:Connect(Mista.zavri)

-- Míření běží jen na základně.
local aiming: RBXScriptConnection? = nil
local function step()
	if busy() then
		quietUntil = math.max(quietUntil, os.clock() + 0.25)
		Zdroje.vypni()
		Rybar.konec()
	elseif Rybar.loviLi() or os.clock() < quietUntil then
		Zdroje.vypni()
	else
		Zdroje.zapni()
		Zdroje.krok()
	end
end
local function onPlace()
	local now = player:GetAttribute("NaZakladne") == true
	if now == atBase then
		return
	end
	atBase = now
	context.Enabled = now
	if now then
		aiming = RunService.Heartbeat:Connect(step)
	else
		if aiming then
			aiming:Disconnect()
			aiming = nil
		end
		Zdroje.vypni()
		Rybar.konec()
		Mista.vypni()
	end
	Posily.obnov(atBase, busy())
end
player:GetAttributeChangedSignal("NaZakladne"):Connect(onPlace)

baseFx.OnClientEvent:Connect(function(kind: string, ...)
	if not atBase then
		return
	elseif kind == "gather" then
		Zdroje.sklizeno(...)
	elseif kind == "use" then
		local what, data = ...
		if what == "hit" then
			Zdroje.uderil(data.player, data.node)
		else
			Mista.vysledek(what, data)
		end
	end
end)

-- Skok do vody cákne.
local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 20) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.StateChanged:Connect(function(_, new)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if atBase and root and new == Enum.HumanoidStateType.Swimming then
			Efekt.castice("voda", root.Position + Vector3.new(0, 1, 0), 24)
			Efekt.zvuk("sploucha", 0.4, 1.1)
		elseif atBase and new == Enum.HumanoidStateType.Dead then
			Rybar.konec()
			Ruce.drz(nil)
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

task.spawn(Zdroje.start, gather)
onPlace()
while true do
	if atBase then
		Mista.projdi()
		Posily.obnov(true, busy())
	end
	task.wait(1)
end
