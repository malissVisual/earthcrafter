-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Rybaření: nahození, splávek, záběr a čára s ukazatelem. Co se chytilo, rozhodne server podle času kliknutí.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Efekt = require(script.Parent:WaitForChild("Efekt"))
local Ruce = require(script.Parent:WaitForChild("Ruce"))
local Pravidla = require(ReplicatedStorage:WaitForChild("Zakladna"):WaitForChild("Hospodarstvi"))

local Rybar = {}
local make = Styl.make
local WIDTH = 420
local LEAVE = 9 -- kdo odešel dál, ten přestal rybařit

local bar: Frame, zone: Frame, perfect: Frame, marker: Frame, title: TextLabel
local pullButton: TextButton
local current: any = nil -- { uid, bite, zone, spot, float, line, sent, dip }

local function clear()
	if current then
		current.float:Destroy()
		current.line:Destroy()
		current = nil
	end
	bar.Visible, pullButton.Visible = false, false
end
function Rybar.konec()
	if current or Ruce.co() == "prut" then
		clear()
		Ruce.drz(nil)
	end
end
function Rybar.loviLi(): boolean
	return current ~= nil
end

-- Kde je voda před molem: od místa dopředu, první vodní hladina.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
function Rybar.voda(spot: CFrame): Vector3
	local look = (spot.LookVector * Vector3.new(1, 0, 1)).Unit
	for distance = 11, 5, -2 do
		local hit = workspace:Raycast(spot.Position + look * distance, Vector3.new(0, -24, 0), rayParams)
		if hit and hit.Material == Enum.Material.Water then
			return hit.Position
		end
	end
	return spot.Position + look * 9 + Vector3.new(0, -4, 0)
end

-- Server potvrdil nahození.
function Rybar.nahozeno(uid: string, data: any)
	clear()
	if not data.spot then
		return -- molo se mezitím odstreamovalo
	end
	Ruce.drz("prut")
	Ruce.mach()
	local target = Rybar.voda(data.spot.CFrame)
	local float = make("Part", Efekt.svet(), { Name = "Splavek", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.55, Color = Color3.fromRGB(226, 70, 52), Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
	local line = make("Part", Efekt.svet(), { Name = "Vlasec", Size = Vector3.new(0.04, 0.04, 1), Color = Color3.fromRGB(240, 240, 235), Transparency = 0.35, Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local session = { uid = uid, bite = data.bite, zone = data.zone, spot = data.spot, float = float, line = line, sent = false, bitten = false, gone = false }
	current = session
	local born = os.clock()
	local splashed = false
	Efekt.zvuk("cvak", 0.4, 0.8)
	Efekt.animuj(function(now)
		if current ~= session then
			return true
		end
		local camera = workspace.CurrentCamera.CFrame
		local tip = (camera * Ruce.poloha("prut", 1) * CFrame.new(0, 0, -5)).Position
		local t = math.min(1, (now - born) / 0.7)
		local wait = workspace:GetServerTimeNow() - session.bite
		local position = tip:Lerp(target, t) + Vector3.new(0, math.sin(t * math.pi) * 5, 0)
		if t >= 1 then
			if not splashed then
				splashed = true
				Efekt.castice("voda", target, 10)
				Efekt.zvuk("voda", 0.5, 1.2, target)
			end
			position += Vector3.new(0, math.sin(now * 2.4) * 0.12, 0)
			if wait >= 0 then
				position += Vector3.new(math.sin(now * 23) * 0.15, -0.35 + math.sin(now * 17) * 0.25, 0)
			end
		end
		float.Position = position
		line.Size = Vector3.new(0.04, 0.04, (position - tip).Magnitude)
		line.CFrame = CFrame.lookAt(tip:Lerp(position, 0.5), position)
		if wait >= 0 and not session.bitten then
			session.bitten = true
			Efekt.castice("voda", target, 22)
			Efekt.zvuk("voda", 0.8, 0.9)
			zone.Position, zone.Size = UDim2.fromScale(session.zone - Pravidla.fish.zone / 2, 0), UDim2.fromScale(Pravidla.fish.zone, 1)
			perfect.Position, perfect.Size = UDim2.fromScale(session.zone - Pravidla.fish.perfect / 2, 0), UDim2.fromScale(Pravidla.fish.perfect, 1)
			bar.Visible, pullButton.Visible = true, Stav.vstup() == "touch"
			title.Text = if Stav.vstup() == "touch" then "A bite! Tap PULL in the green" elseif Stav.vstup() == "gamepad" then "A bite! Press R2 in the green" else "A bite! Click in the green"
		end
		if session.bitten and not session.sent then
			marker.Position = UDim2.fromScale(Pravidla.fishMarker(wait), 0.5)
			if wait > Pravidla.fish.sweep * Pravidla.fish.sweeps and not session.gone then
				session.gone = true
				task.defer(Rybar.vysledek, { lost = true })
			end
		end
		local root = Stav.player.Character and Stav.player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - session.spot.Position).Magnitude > LEAVE then
			task.defer(Rybar.konec)
		end
		return false
	end)
end

-- Klik během rybaření. Před záběrem se nic nestane.
function Rybar.zatahni()
	local session = current
	if not session or session.sent or not session.bitten then
		return
	end
	session.sent = true
	Ruce.mach()
	Stav.posli("use", session.uid, "fish", workspace:GetServerTimeNow())
	task.delay(1.5, function()
		if current == session then
			Rybar.konec() -- odpověď nedošla
		end
	end)
end

function Rybar.vysledek(data: any)
	local from = if current then current.float.Position else Efekt.uMe()
	clear()
	Ruce.drz(nil)
	if data.lost then
		Efekt.oznam("💨", "It got away!", "Pull when the marker is in the green", Styl.GREY)
		Efekt.zvuk("voda", 0.5, 0.7)
		return
	end
	local fish = Pravidla.fish.list[data.fish]
	if not fish then
		return
	end
	Efekt.castice("voda", from, 26)
	Efekt.zvuk("sploucha", 0.6, 1.2)
	-- ryba vyskočí z vody a doletí k hráči
	local gui = make("BillboardGui", Efekt.vrstva(), { Size = UDim2.fromScale(2.2, 2.2), AlwaysOnTop = true, ResetOnSpawn = false })
	local point = make("Attachment", workspace.Terrain, { WorldPosition = from })
	gui.Adornee = point
	local picture = make("TextLabel", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextScaled = true, Text = fish.icon })
	local born = os.clock()
	Efekt.animuj(function(now)
		local t = math.min(1, (now - born) / 0.75)
		point.WorldPosition = from:Lerp(Efekt.uMe(), t * t) + Vector3.new(0, math.sin(t * math.pi) * 5, 0)
		picture.Rotation = t * 540
		if t >= 1 then
			gui:Destroy()
			point:Destroy()
			Efekt.mince(from:Lerp(Efekt.uMe(), 0.8), data.coins)
			Efekt.oznam(fish.icon, (if data.perfect then "PERFECT! " else "") .. fish.name, `Sold for {data.coins} coins`, if fish.luck >= 3 then Styl.GOLD else Styl.CYAN)
			if fish.luck >= 3 then
				Efekt.fanfara()
			end
		end
		return t >= 1
	end)
end

function Rybar.start(action: InputAction)
	local gui = Efekt.vrstva()
	bar = Styl.box(gui, UDim2.new(0.5, 0, 0.67, 0), UDim2.fromOffset(WIDTH, 92), Styl.CREAM, 3, 18)
	bar.AnchorPoint, bar.Visible, bar.Name = Vector2.new(0.5, 0.5), false, "Ryba"
	make("UIScale", bar, { Scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.7, 1) })
	title = Styl.text(bar, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 28), 23, Styl.DARK, "")
	local track = Styl.box(bar, UDim2.fromOffset(20, 44), UDim2.new(1, -40, 0, 32), Styl.DARK, 0, 12)
	zone = Styl.box(track, UDim2.new(), UDim2.new(), Styl.GREEN, 0, 6)
	perfect = Styl.box(track, UDim2.new(), UDim2.new(), Styl.GOLD, 0, 4)
	marker = Styl.box(track, UDim2.fromScale(0, 0.5), UDim2.fromOffset(10, 46), Styl.WHITE, 3, 5)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	pullButton = Styl.button(gui, UDim2.new(1, -236, 1, -146), UDim2.fromOffset(106, 106), Styl.GREEN, 24, "PULL", nil)
	;(pullButton:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(1, 0)
	pullButton.Visible = false
	pullButton.Activated:Connect(Rybar.zatahni)
	action.Pressed:Connect(function()
		if Stav.vstup() ~= "touch" then
			Rybar.zatahni()
		end
	end)
end

return Rybar
