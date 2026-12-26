-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Když začíná kolo ve dvou a víc: hráči se v oblečení stavařů rozběhnou proti sobě a plácnou si. Pak se scéna rozplyne do hry.
-- Je to jen obrázek na mojí obrazovce (ViewportFrame s kopiemi postav), skutečných postav se nedotýká.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local HIT = 0.95 -- kdy si plácnou
local OUT = 0.4 -- jak dlouho se scéna rozplývá
local FOV = 42
local rgb = Color3.fromRGB

local Placnuti = {}
Placnuti.HIT, Placnuti.MIN, Placnuti.OUT = HIT, 2, OUT

-- { část, rodič, kloub }
local CHAIN = { { "UpperTorso", "LowerTorso", "Waist" }, { "Head", "UpperTorso", "Neck" } }
for _, side in { "Left", "Right" } do
	for _, link in {
		{ "UpperArm", "", "Shoulder" }, { "LowerArm", "UpperArm", "Elbow" }, { "Hand", "LowerArm", "Wrist" },
		{ "UpperLeg", "", "Hip" }, { "LowerLeg", "UpperLeg", "Knee" }, { "Foot", "LowerLeg", "Ankle" },
	} do
		local parent = if link[2] ~= "" then side .. link[2] elseif link[3] == "Hip" then "LowerTorso" else "UpperTorso"
		table.insert(CHAIN, { side .. link[1], parent, side .. link[3] })
	end
end

type Pose = { arm: number, elbow: number, other: number, otherElbow: number, legA: number, legB: number, bend: number, lean: number }
-- arm = ruka, kterou se plácá, other = druhá, legA/legB = nohy, bend = pokrčení, lean = předklon. Všechno ve stupních.
local POSES: { { any } } = {
	{ 0.55, { arm = -20, elbow = 70, other = 30, otherElbow = 70, legA = 25, legB = -20, bend = 15, lean = 10 } },
	{ 0.72, { arm = -55, elbow = 45, other = 35, otherElbow = 60, legA = 12, legB = -10, bend = 38, lean = 14 } },
	{ HIT, { arm = 142, elbow = 8, other = -35, otherElbow = 35, legA = 18, legB = -28, bend = 6, lean = 4 } },
	{ 1.12, { arm = 146, elbow = 12, other = -30, otherElbow = 40, legA = 14, legB = -20, bend = 12, lean = 2 } },
	{ 1.45, { arm = 150, elbow = 62, other = 20, otherElbow = 80, legA = 6, legB = -6, bend = 10, lean = -4 } },
}

local function blend(a: any, b: any, k: number): Pose
	local result = {}
	for key, value in a do
		result[key] = value + (b[key] - value) * k
	end
	return result :: any
end

local function poseAt(t: number): Pose
	if t < POSES[1][1] then
		local swing = math.sin(t * 17)
		local run = { arm = swing * 55, elbow = 75, other = -swing * 55, otherElbow = 75, legA = -swing * 48, legB = swing * 48, bend = 22, lean = 14 }
		return blend(run, POSES[1][2], math.clamp((t - 0.42) / 0.13, 0, 1))
	end
	for i = 2, #POSES do
		if t < POSES[i][1] then
			local k = (t - POSES[i - 1][1]) / (POSES[i][1] - POSES[i - 1][1])
			return blend(POSES[i - 1][2], POSES[i][2], k * k * (3 - 2 * k))
		end
	end
	return blend(POSES[#POSES][2], POSES[#POSES][2], 0)
end

-- Kopie postavy v oblečení stavaře, kterou lze celou ohýbat přes klouby.
local function newWorker(player: Player, world: Instance): any
	local character = player.Character
	if not character or not character:FindFirstChild("UpperTorso") or not character:FindFirstChild("LowerTorso") then
		return nil
	end
	local wasArchivable = character.Archivable
	character.Archivable = true
	local model = character:Clone()
	character.Archivable = wasArchivable
	if not model then
		return nil
	end
	for _, item in model:GetChildren() do
		if not item:IsA("BasePart") and not item:IsA("Accessory") and item.Name ~= "Stavar" then
			item:Destroy()
		end
	end
	if not model:FindFirstChild("Stavar") then
		local Oblek = require(ReplicatedStorage:WaitForChild("Stavar"):WaitForChild("Oblek")) :: any
		Oblek.wear(model, player:GetAttribute("StavarStyl") or 1)
		Oblek.forget(model)
	end
	local worker = { parts = {}, extras = {}, joints = {}, model = model }
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			worker.parts[part.Name] = part
		end
	end
	local clothes = model:FindFirstChild("Stavar")
	if clothes then
		for _, piece in clothes:GetChildren() do
			local weld = piece:FindFirstChildOfClass("Weld")
			if weld and weld.Part0 then
				table.insert(worker.extras, { part = piece, body = weld.Part0, offset = weld.C0 })
			end
		end
	end
	for _, item in model:GetChildren() do
		if item:IsA("Accessory") then
			local handle = item:FindFirstChild("Handle") :: BasePart?
			if handle and handle.Transparency < 1 and worker.parts.Head then
				table.insert(worker.extras, { part = handle, body = worker.parts.Head, offset = worker.parts.Head.CFrame:ToObjectSpace(handle.CFrame) })
			else
				item:Destroy()
			end
		end
	end
	for _, link in CHAIN do
		local child, parent = worker.parts[link[1]], worker.parts[link[2]]
		local a = parent and parent:FindFirstChild(link[3] .. "RigAttachment")
		local b = child and child:FindFirstChild(link[3] .. "RigAttachment")
		if not a or not b then
			model:Destroy()
			return nil
		end
		table.insert(worker.joints, { name = link[3], child = child, parent = parent, a = CFrame.new(a.Position), b = CFrame.new(-b.Position) })
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.LocalTransparencyModifier = true, 0
		elseif item:IsA("JointInstance") or item:IsA("Constraint") or item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
	model.Parent = world
	return worker
end

-- Postaví postavu: place = kde stojí (na zemi) a kam kouká, hand = kterou rukou plácá ("Left" / "Right"), lift = výška skoku.
local function setPose(worker: any, place: CFrame, pose: Pose, hand: string, lift: number, both: boolean?)
	local rad = math.rad
	local other = if hand == "Left" then "Right" else "Left"
	local turns = {
		Waist = CFrame.Angles(rad(-pose.lean), 0, 0), Neck = CFrame.Angles(rad(pose.lean * 0.7), 0, 0),
		[hand .. "Shoulder"] = CFrame.Angles(rad(pose.arm), 0, 0), [hand .. "Elbow"] = CFrame.Angles(rad(pose.elbow), 0, 0),
		[other .. "Shoulder"] = CFrame.Angles(rad(if both then pose.arm else pose.other), 0, 0),
		[other .. "Elbow"] = CFrame.Angles(rad(if both then pose.elbow else pose.otherElbow), 0, 0),
		[hand .. "Hip"] = CFrame.Angles(rad(pose.legA + pose.bend), 0, 0), [hand .. "Knee"] = CFrame.Angles(rad(-pose.bend * 2), 0, 0),
		[other .. "Hip"] = CFrame.Angles(rad(pose.legB + pose.bend), 0, 0), [other .. "Knee"] = CFrame.Angles(rad(-pose.bend * 2), 0, 0),
	}
	local frames = { [worker.parts.LowerTorso] = place }
	for _, joint in worker.joints do
		frames[joint.child] = frames[joint.parent] * joint.a * (turns[joint.name] or CFrame.identity) * joint.b
	end
	local lowest = math.huge
	for _, side in { "Left", "Right" } do
		local foot = worker.parts[side .. "Foot"]
		lowest = math.min(lowest, frames[foot].Position.Y - foot.Size.Y / 2)
	end
	local up = CFrame.new(0, place.Position.Y + lift - lowest, 0)
	for part, frame in frames do
		part.CFrame = up * frame
	end
	for _, extra in worker.extras do
		extra.part.CFrame = extra.body.CFrame * extra.offset
	end
end

local function buildStage(make: any, world: Instance)
	local function block(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		return make("Part", world, { Anchored = true, Size = size, CFrame = frame, Color = color, Material = material, Shape = shape or Enum.PartType.Block })
	end
	local wood, dirt = rgb(166, 112, 66), rgb(140, 98, 62)
	block(Vector3.new(160, 2, 90), CFrame.new(0, -1, -20), rgb(104, 150, 62), Enum.Material.Grass)
	block(Vector3.new(34, 0.2, 14), CFrame.new(0, 0, 0), dirt, Enum.Material.Ground)
	for i, heap in { { -13, -9, 9 }, { -8, -11, 6 }, { 14, -12, 8 } } do
		block(Vector3.new(heap[3], heap[3] * 0.8, heap[3]), CFrame.new(heap[1], -0.6, heap[2]) * CFrame.Angles(0, i, 0), dirt, Enum.Material.Ground, Enum.PartType.Ball)
	end
	-- lešení
	for x = 0, 2 do
		for z = 0, 1 do
			block(Vector3.new(0.3, 11, 0.3), CFrame.new(3 + x * 4.5, 5.5, -8 - z * 3), rgb(150, 154, 160), Enum.Material.Metal)
		end
	end
	for level = 1, 2 do
		block(Vector3.new(10, 0.3, 3.4), CFrame.new(7.5, level * 4.2, -9.5), wood, Enum.Material.WoodPlanks)
		block(Vector3.new(9.6, 0.25, 0.25), CFrame.new(7.5, level * 4.2 + 1.6, -7.9), rgb(255, 196, 40), Enum.Material.Metal)
	end
	-- prkna a cihly
	for i = 0, 3 do
		block(Vector3.new(6, 0.35, 1.6), CFrame.new(-7, 0.3 + i * 0.4, -5) * CFrame.Angles(0, 0.15 * (i % 2), 0), wood, Enum.Material.WoodPlanks)
	end
	for row = 0, 2 do
		for i = 0, 3 - row do
			block(Vector3.new(1, 0.55, 0.7), CFrame.new(5.2 + i * 1.08 + row * 0.5, 0.35 + row * 0.6, -4.4), rgb(186, 84, 58), Enum.Material.Brick)
		end
	end
	for i = 0, 16 do
		block(Vector3.new(0.4, 2.6, 0.4), CFrame.new(-32 + i * 4, 1.3, -15), wood, Enum.Material.Wood)
	end
	for _, y in { 1.1, 2 } do
		block(Vector3.new(66, 0.35, 0.2), CFrame.new(0, y, -14.8), wood, Enum.Material.Wood)
	end
	-- stromy od staveniště (v lobby jsou uložené po celých lesících)
	local woods = workspace:FindFirstChild("Les")
	local kinds: { [string]: number } = {}
	local trees = {}
	for _, tree in if woods then woods:GetChildren() else {} do
		local kind = tree.Name
		if (kind == "briza" or kind == "lipa" or kind == "dub" or kind == "smrk_stihly") and (kinds[kind] or 0) < 3 then
			kinds[kind] = (kinds[kind] or 0) + 1
			table.insert(trees, tree)
		end
	end
	table.sort(trees, function(a, b)
		return a:GetPivot().Position.X < b:GetPivot().Position.X
	end)
	local put = 0
	for i = 1, #trees do
		local tree = trees[i]:Clone()
		if tree and tree:IsA("Model") and put < 10 then
			local _, size = tree:GetBoundingBox()
			tree:ScaleTo(tree:GetScale() * (13 + put % 3 * 3) / math.max(size.Y, 1))
			local low = math.huge -- spodek kmene, ať stromy nevisí ve vzduchu
			for _, part in tree:GetDescendants() do
				if part:IsA("BasePart") then
					low = math.min(low, part.Position.Y - part.ExtentsSize.Y / 2)
				end
			end
			local frame = tree:GetBoundingBox()
			local move = Vector3.new(-30 + put * 7.5 - frame.Position.X, -0.3 - low, -22 - put % 2 * 5 - frame.Position.Z)
			tree:PivotTo(tree:GetPivot() + move)
			tree.Parent = world
			put += 1
		elseif tree then
			tree:Destroy()
		end
	end
end

-- people = hráči, první jsem já. Vrací nil, když aspoň dvě postavy nejdou zkopírovat.
function Placnuti.new(make: any, gui: Instance, people: { Player })
	local cover = make("CanvasGroup", gui, { Name = "Placnuti", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })
	-- přechod oblohy je na vlastní desce, na CanvasGroup by obarvil celou scénu
	local sky = make("Frame", cover, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) })
	make("UIGradient", sky, { Rotation = 90, Color = ColorSequence.new(rgb(92, 172, 240), rgb(255, 232, 190)) })
	local view = make("ViewportFrame", cover, {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = rgb(176, 170, 168), LightColor = rgb(255, 238, 208), LightDirection = Vector3.new(-0.4, -1, -0.7),
	})
	local world = make("WorldModel", view, {})
	local workers = {}
	for _, player in people do
		if #workers < 4 then
			local ok, worker = pcall(newWorker, player, world)
			if ok and worker then
				table.insert(workers, worker)
			elseif not ok then
				warn("Placnuti:", worker)
			end
		end
	end
	if #workers < 2 then
		cover:Destroy()
		return nil
	end
	buildStage(make, world)
	local camera = make("Camera", view, { FieldOfView = FOV })
	view.CurrentCamera = camera

	-- Kde musí stát, aby se dlaně potkaly: změří se v okamžiku plácnutí, takže to sedí každé postavě.
	local HANDS = { "Left", "Right" } -- ruka dál od kamery, ať jsou vidět obličeje
	local TURN = { CFrame.Angles(0, math.rad(-122), 0), CFrame.Angles(0, math.rad(122), 0) }
	local reach, tall = {}, 0
	for i = 1, 2 do
		setPose(workers[i], TURN[i], poseAt(HIT), HANDS[i], 0)
		reach[i] = workers[i].parts[HANDS[i] .. "Hand"].Position
		tall = math.max(tall, reach[i].Y)
	end
	local point = Vector3.new(0, tall + 0.7, 0.8)

	local burst = make("Frame", cover, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1 })
	local rays = {}
	for i = 1, 12 do
		rays[i] = make("Frame", burst, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = if i % 2 == 0 then rgb(255, 214, 70) else rgb(255, 250, 235), Rotation = i * 30 })
		make("UICorner", rays[i], { CornerRadius = UDim.new(1, 0) })
	end
	local text = make("TextLabel", cover, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.8, 0.15), BackgroundTransparency = 1,
		FontFace = FONT, TextScaled = true, TextColor3 = rgb(255, 210, 60), Text = "LET'S BUILD!",
	})
	make("UIStroke", text, { Thickness = 5, Color = rgb(44, 30, 24) })
	local textScale = make("UIScale", text, { Scale = 0 })

	local self = {}
	-- t = čas scény, out = 0..1 jak moc už se rozplynula
	function self.update(t: number, out: number)
		cover.Visible = true
		cover.GroupTransparency = 1 - math.clamp(t / 0.22, 0, 1) * (1 - out)
		local after = t - HIT
		for i = 1, 2 do
			local side = if i == 1 then -1 else 1
			local target = Vector3.new(side * 0.1, 0, point.Z) - Vector3.new(reach[i].X, 0, reach[i].Z)
			local far = 7.5 * (1 - math.clamp(t / 0.78, 0, 1)) ^ 1.3
			if after > 0.2 then
				far = 0.35 * math.clamp((after - 0.2) / 0.3, 0, 1)
			end
			local high = point.Y - reach[i].Y
			local lift = if t < 0.72 then 0 elseif t < HIT then high * math.sin((t - 0.72) / (HIT - 0.72) * math.pi / 2) else high * math.max(0, 1 - (math.max(0, after - 0.06) / 0.24) ^ 2)
			setPose(workers[i], CFrame.new(target + Vector3.new(side * far, 0, 0)) * TURN[i], poseAt(t), HANDS[i], lift)
		end
		for i = 3, #workers do -- ostatní vzadu jásají
			local hop = math.abs(math.sin(t * 7 + i))
			local cheer = { arm = 150 + hop * 20, elbow = 25, other = 0, otherElbow = 0, legA = 3, legB = -3, bend = 14 * (1 - hop), lean = 0 }
			setPose(workers[i], CFrame.new((if i == 3 then -4.6 else 4.6), 0, -2.4) * CFrame.Angles(0, math.pi, 0), cheer, "Right", hop * 0.8, true)
		end
		local kick = if after > 0 then math.exp(-after * 9) * math.sin(after * 55) * 0.09 else 0
		local push = 1 - math.clamp(t / HIT, 0, 1)
		local zoom = out * out
		local eye = Vector3.new(push * 1.6, 3.7 + kick, 12.2 + push * 2.5):Lerp(point + Vector3.new(0, 0, 4), zoom)
		local look = Vector3.new(0, 3.5 + kick, 0):Lerp(point, zoom)
		camera.CFrame = CFrame.lookAt(eye, look)

		local screen = cover.AbsoluteSize
		local seen = camera.CFrame:PointToObjectSpace(point)
		local size = 2 * -seen.Z * math.tan(math.rad(FOV / 2))
		burst.Position = UDim2.fromScale(0.5 + seen.X / size * screen.Y / math.max(1, screen.X), 0.5 - seen.Y / size)
		local spread = math.clamp(after / 0.32, 0, 1)
		burst.Visible = after > 0 and spread < 1
		for i, ray in rays do
			local angle = math.rad(i * 30)
			local distance = 0.12 + 0.36 * (1 - (1 - spread) ^ 2)
			ray.Position = UDim2.fromScale(0.5 + math.cos(angle) * distance, 0.5 + math.sin(angle) * distance)
			ray.Size = UDim2.fromScale(0.2 * (1 - spread), 0.035 * (1 - spread * 0.6))
		end
		local pop = math.clamp((after - 0.03) / 0.3, 0, 1)
		textScale.Scale = math.max(0.001, 1 + 2.7 * (pop - 1) ^ 3 + 1.7 * (pop - 1) ^ 2)
		text.Visible = after > 0
	end
	function self.destroy()
		cover:Destroy()
	end
	return self
end

return Placnuti
