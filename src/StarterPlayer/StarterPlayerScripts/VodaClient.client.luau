-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Voda: nabídka a cedulka u studny, šplouchání a proud vody, když někdo vylije kbelík. O vodě rozhoduje KopaniServer.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local well = workspace:WaitForChild("Studna")
local base = well:WaitForChild("Kolize")
local prompt = base:WaitForChild("Nabrat")
local sign = base:WaitForChild("Cedulka")
local signText = sign:WaitForChild("Text")
local waterEvent = ReplicatedStorage:WaitForChild("WaterEvent")
local WATER = Color3.fromRGB(90, 185, 240)

local point = Instance.new("Attachment")
point.Name = "Splouchnuti"
point.Parent = workspace.Terrain
local splash = Instance.new("ParticleEmitter")
splash.Enabled = false
splash.Speed = NumberRange.new(6, 13)
splash.SpreadAngle = Vector2.new(50, 50)
splash.Acceleration = Vector3.new(0, -38, 0)
splash.Lifetime = NumberRange.new(0.35, 0.7)
splash.Size = NumberSequence.new(0.4, 0.05)
splash.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255), WATER)
splash.LightInfluence = 1
splash.Parent = point
local sound = Instance.new("Sound")
sound.SoundId = "rbxasset://sounds/impact_water.mp3"
sound.Volume = 0.5
sound.RollOffMaxDistance = 70
sound.Parent = point

local function splashAt(position: Vector3, amount: number, speed: number)
	point.WorldPosition = position
	splash:Emit(amount)
	sound.PlaybackSpeed = speed
	sound:Play()
end

-- Proud: kapky letí obloukem z kbelíku do bazénu.
local FLIGHT = 0.45
local function pour(from: Vector3, to: Vector3)
	local drops = {}
	for i = 1, 14 do
		local drop = Instance.new("Part")
		drop.Shape = Enum.PartType.Ball
		drop.Size = Vector3.one * (0.55 - i * 0.018)
		drop.Color, drop.Material, drop.Transparency = WATER, Enum.Material.SmoothPlastic, 0.2
		drop.Anchored, drop.CastShadow = true, false
		drop.CanCollide, drop.CanQuery, drop.CanTouch = false, false, false
		drop.Position = from
		drop.Parent = workspace.Terrain
		Debris:AddItem(drop, 2)
		drops[i] = { part = drop, delay = i * 0.022, drift = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.4 }
	end
	local start = os.clock()
	local connection
	connection = RunService.PreRender:Connect(function()
		local moving = false
		for _, drop in drops do
			local t = (os.clock() - start - drop.delay) / FLIGHT
			if t >= 1 then
				drop.part.Transparency = 1
			else
				moving = true
				t = math.max(t, 0)
				drop.part.Position = from:Lerp(to + drop.drift, t) + Vector3.new(0, 4 * t * (1 - t) * 1.2, 0)
			end
		end
		if not moving then
			connection:Disconnect()
			for _, drop in drops do
				drop.part:Destroy()
			end
		end
	end)
	task.delay(FLIGHT, splashAt, to, 34, 0.9)
end

waterEvent.OnClientEvent:Connect(function(who: Player, kind: string, position: Vector3)
	if kind == "fill" then
		splashAt(position + Vector3.new(0, 1.8, 0), 18, 1.25)
	elseif kind == "pour" then
		local from
		if who == player then
			from = (workspace.CurrentCamera.CFrame * CFrame.new(1, -0.9, -2.8)).Position
		else
			local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
			from = if root then (root.CFrame * CFrame.new(1, 0.3, -1.6)).Position else position + Vector3.new(0, 4, 0)
		end
		pour(from, position)
	end
end)

while true do
	local active = site:GetAttribute("Phase") == "Water"
	local hasBucket, full = player:GetAttribute("Tool") == "kbelik", player:GetAttribute("Voda") == true
	prompt.Enabled = active and not full
	prompt.ActionText = if hasBucket then "Fill" else "Take"
	prompt.ObjectText = if hasBucket then "Bucket of water" else "Bucket"
	sign.Enabled = active and not full
	signText.Text = if hasBucket then "WELL\nFill your bucket" else "WELL\nTake a bucket"
	task.wait(0.1)
end
