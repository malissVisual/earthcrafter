-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Voda: cedulka u studny, šplouchání a proud vody, když někdo vylije kbelík. O vodě rozhoduje KopaniServer.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local well = workspace:WaitForChild("Studna")
local base = well:WaitForChild("Kolize")
local sign = base:WaitForChild("Cedulka")
local signText = sign:WaitForChild("Text")
local waterEvent = ReplicatedStorage:WaitForChild("WaterEvent")
local WATER = Color3.fromRGB(90, 185, 240)

local point = Instance.new("Attachment")
point.Name = "Splouchnuti"
point.Parent = workspace.Terrain
local splash = Instance.new("ParticleEmitter")
splash.Enabled = false
splash.Speed = NumberRange.new(4, 10)
splash.SpreadAngle = Vector2.new(42, 42)
splash.Acceleration = Vector3.new(0, -38, 0)
splash.Lifetime = NumberRange.new(0.25, 0.55)
splash.Size = NumberSequence.new(0.2, 0.04)
splash.Transparency = NumberSequence.new(0.2, 0.8)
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

-- Proud: souvislý oblouk vody (Beam) z kbelíku na hladinu, tam šplouchá a běží od něj kruhy.
local FLIGHT, POURING, RING = 0.42, 0.55, 1.1 -- let vody, jak dlouho teče, jak dlouho se kruh rozbíhá
local GRAVITY = Vector3.new(0, -54, 0)

local function newBeam(width: number, color: Color3, transparency: number, parent: Instance, from: Attachment, to: Attachment): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Width0, beam.Width1 = width, width * 0.6
	beam.Color, beam.Transparency = ColorSequence.new(color), NumberSequence.new(transparency)
	beam.FaceCamera, beam.Segments = true, 16
	beam.LightInfluence, beam.LightEmission = 1, 0
	beam.Parent = parent
	return beam
end

-- Kde je pod bodem opravdu voda (nebo dno, když je bazén ještě prázdný). Hladina při nalévání stoupá.
local function waterBelow(position: Vector3): Vector3
	local ignored = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignored, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Exclude, ignored, false
	local hit = workspace:Raycast(position + Vector3.new(0, 0.5, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else position
end

local function pour(source: () -> Vector3, target: Vector3)
	local holder = Instance.new("Folder")
	holder.Name = "Proud"
	holder.Parent = workspace.Terrain
	Debris:AddItem(holder, 5)
	local function attach(): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Parent = workspace.Terrain
		Debris:AddItem(attachment, 5)
		return attachment
	end
	local tail, head, spray = attach(), attach(), attach()
	local stream = { newBeam(0.75, WATER, 0.25, holder, tail, head), newBeam(0.3, Color3.fromRGB(215, 242, 255), 0.35, holder, tail, head) }
	stream[2].ZOffset = 0.05
	local drops = splash:Clone()
	drops.Rate = 70
	drops.Parent = spray

	-- Kruh = dva půlkruhy z Beamu.
	local rings = {}
	for i = 1, 4 do
		local left, right = attach(), attach()
		rings[i] = { left = left, right = right, start = FLIGHT + (i - 1) * 0.2, halves = {
			newBeam(0.16, Color3.fromRGB(225, 246, 255), 1, holder, left, right), newBeam(0.16, Color3.fromRGB(225, 246, 255), 1, holder, left, right),
		} }
	end

	local start, from, landed = os.clock(), source(), false
	local connection
	connection = RunService.PreRender:Connect(function()
		local t = os.clock() - start
		if t > FLIGHT + 0.6 + RING then
			connection:Disconnect()
			holder:Destroy()
			for _, attachment in { tail, head, spray } do
				attachment:Destroy()
			end
			for _, ring in rings do
				ring.left:Destroy()
				ring.right:Destroy()
			end
			return
		end
		local to = waterBelow(target)
		if t < POURING then
			from = source() -- dokud teče, drží se proud kbelíku
		end
		-- vidět je kus dráhy mezi koncem a čelem proudu
		local speed = (to - from) / FLIGHT - GRAVITY * FLIGHT / 2
		local first, last = math.clamp(t - POURING, 0, FLIGHT), math.min(t, FLIGHT)
		local shown = last - first > 0.01
		for index, attachment in { tail, head } do
			local moment = if index == 1 then first else last
			local place, way = from + speed * moment + GRAVITY * moment * moment / 2, speed + GRAVITY * moment
			attachment.WorldCFrame = CFrame.lookAlong(place, way) * CFrame.Angles(0, math.pi / 2, 0)
			for _, beam in stream do
				beam[if index == 1 then "CurveSize0" else "CurveSize1"] = way.Magnitude * (last - first) / 3
				beam.Enabled = shown
			end
		end
		if t >= FLIGHT and not landed then
			landed = true
			splashAt(to, 14, 0.9)
		end
		spray.WorldPosition = to
		drops.Enabled = t >= FLIGHT and t < FLIGHT + POURING
		for _, ring in rings do
			local age = (t - ring.start) / RING
			local radius = 0.25 + 3 * (1 - (1 - math.clamp(age, 0, 1)) ^ 2)
			local middle = CFrame.new(to + Vector3.new(0, 0.06, 0))
			local turn = CFrame.Angles(0, -math.pi / 2, 0) -- osa X míří do +Z, na tu stranu se půlkruh prohne
			ring.left.WorldCFrame, ring.right.WorldCFrame = middle * CFrame.new(-radius, 0, 0) * turn, middle * CFrame.new(radius, 0, 0) * turn
			for side, half in ring.halves do
				local bend = (if side == 1 then 1 else -1) * radius * 4 / 3
				half.CurveSize0, half.CurveSize1 = bend, -bend
				half.Width1 = half.Width0
				half.Transparency = NumberSequence.new(if age > 0 and age < 1 then 0.35 + 0.65 * age else 1)
			end
		end
	end)
end

waterEvent.OnClientEvent:Connect(function(who: Player, kind: string, position: Vector3)
	if kind == "fill" then
		splashAt(position + Vector3.new(0, 1.8, 0), 18, 1.25)
	elseif kind == "pour" then
		pour(function(): Vector3
			if who == player then
				return (workspace.CurrentCamera.CFrame * CFrame.new(1, -0.9, -2.8)).Position
			end
			local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
			return if root then (root.CFrame * CFrame.new(1, 0.3, -1.6)).Position else position + Vector3.new(0, 4, 0)
		end, position)
	end
end)

while true do
	local active = site:GetAttribute("Phase") == "Water"
	local hasBucket, full = player:GetAttribute("Tool") == "kbelik", player:GetAttribute("Voda") == true
	sign.Enabled = active and not full
	signText.Text = if hasBucket then "WELL\nFill your bucket" else "WELL\nTake a bucket"
	task.wait(0.1)
end
