-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Když začíná kolo ve dvou a víc: stavaři se na náměstíčku v lobby rozběhnou proti sobě, vyskočí a plácnou si.
-- Kopie postav stojí ve skutečném světě, ale jen u mě na obrazovce, a dívá se na ně vlastní kamera.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local HIT = 1.05 -- kdy si plácnou
local OUT = 0.22 -- jak dlouho se scéna na konci stmívá
local STAGE = CFrame.new(579, 0.32, 13.5) -- dřevěné pódium v lobby, kamera kouká na Shop, hospodu a horu
local LOBBY_X = 290 -- stejná hranice jako v KopaniClient
local rgb = Color3.fromRGB

local Placnuti = {}
Placnuti.HIT, Placnuti.MIN, Placnuti.OUT = HIT, 2.2, OUT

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

type Pose = { [string]: number }
-- arm = ruka, kterou se plácá, other = druhá. A = noha na straně plácající ruky, B = druhá. lean = předklon, twist = natočení trupu,
-- head = sklon hlavy. Všechno ve stupních. Číslo na konci = jak se k póze dojde (1 = plynule, víc = zrychlí do ní).
local function pose(arm: number, elbow: number, other: number, otherElbow: number, hipA: number, kneeA: number, hipB: number, kneeB: number, lean: number, twist: number, head: number): Pose
	return { arm = arm, elbow = elbow, other = other, otherElbow = otherElbow, hipA = hipA, kneeA = kneeA, hipB = hipB, kneeB = kneeB, lean = lean, twist = twist, head = head }
end
local RUN_END = 0.62
local POSES: { { any } } = {
	{ RUN_END, pose(-30, 80, 45, 80, 42, -34, -28, -44, 12, -10, 4), 1 },
	{ 0.82, pose(-72, 48, 48, 62, 56, -92, 34, -84, 22, -20, 14), 1 }, -- přikrčení před skokem
	{ HIT, pose(150, 5, -48, 28, 8, -22, -26, -54, -5, 14, -14), 2 }, -- plácnutí ve výskoku
	{ HIT + 0.09, pose(158, 8, -44, 34, 4, -26, -22, -58, -7, 17, -14), 1 }, -- na okamžik zůstanou viset
	{ HIT + 0.32, pose(96, 48, -8, 52, 42, -70, 32, -66, 15, 4, 2), 1 }, -- dopad
	{ HIT + 0.55, pose(166, 70, 28, 96, 6, -8, -8, -8, -8, 0, -10), 1 }, -- pěst nahoru
	{ HIT + 0.72, pose(118, 118, 18, 104, 16, -30, 6, -26, 5, 0, 2), 1 }, -- a trhnutí dolů
	{ HIT + 0.95, pose(150, 78, 22, 92, 6, -10, -6, -8, -4, 0, -6), 1 },
}

local function blend(a: Pose, b: Pose, k: number): Pose
	local result = {}
	for key, value in a do
		result[key] = value + (b[key] - value) * k
	end
	return result
end

local function running(t: number): Pose
	local p = t * 17
	local swing, forward = math.sin(p), math.cos(p)
	-- koleno se ohýbá jen u nohy, která jde dopředu
	return pose(-swing * 58, 84, swing * 58, 84, swing * 46 + 8, -14 - 78 * math.max(0, forward), -swing * 46 + 8, -14 - 78 * math.max(0, -forward), 15, -swing * 11, 8)
end

local function poseAt(t: number): Pose
	if t < RUN_END then
		return blend(running(t), POSES[1][2], math.clamp((t - RUN_END + 0.14) / 0.14, 0, 1))
	end
	for i = 2, #POSES do
		if t < POSES[i][1] then
			local k = (t - POSES[i - 1][1]) / (POSES[i][1] - POSES[i - 1][1])
			k = if POSES[i][3] > 1 then k ^ POSES[i][3] else k * k * (3 - 2 * k)
			return blend(POSES[i - 1][2], POSES[i][2], k)
		end
	end
	-- čekání: dýchají a pohupují se, nikdy neztuhnou
	local final = table.clone(POSES[#POSES][2])
	local breath = math.sin((t - POSES[#POSES][1]) * 5)
	final.arm += breath * 8
	final.lean += breath * 2
	final.kneeA -= 6 + breath * 6
	final.kneeB -= 6 + breath * 6
	final.hipA += 3 + breath * 3
	final.hipB += 3 + breath * 3
	return final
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
		Oblek.wear(model, player:GetAttribute("StavarStyl") or 1, player:GetAttribute("Skin_pracovnik"))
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
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		elseif item:IsA("JointInstance") or item:IsA("Constraint") or item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
	model.Parent = world
	return worker
end

-- Postaví postavu: place = kde stojí (na zemi) a kam kouká, hand = kterou rukou plácá ("Left" / "Right"), lift = výška skoku.
local function setPose(worker: any, place: CFrame, now: Pose, hand: string, lift: number, both: boolean?)
	local rad = math.rad
	local other = if hand == "Left" then "Right" else "Left"
	local side = if hand == "Left" then -1 else 1
	local turns = {
		Waist = CFrame.Angles(rad(-now.lean), rad(now.twist * side), 0), Neck = CFrame.Angles(rad(-now.head), rad(-now.twist * side * 0.8), 0),
		[hand .. "Shoulder"] = CFrame.Angles(rad(now.arm), 0, 0), [hand .. "Elbow"] = CFrame.Angles(rad(now.elbow), 0, 0),
		[other .. "Shoulder"] = CFrame.Angles(rad(if both then now.arm else now.other), 0, rad(-side * 6)),
		[other .. "Elbow"] = CFrame.Angles(rad(if both then now.elbow else now.otherElbow), 0, 0),
		[hand .. "Hip"] = CFrame.Angles(rad(now.hipA), 0, 0), [hand .. "Knee"] = CFrame.Angles(rad(now.kneeA), 0, 0),
		[other .. "Hip"] = CFrame.Angles(rad(now.hipB), 0, 0), [other .. "Knee"] = CFrame.Angles(rad(now.kneeB), 0, 0),
		[hand .. "Ankle"] = CFrame.Angles(rad(math.clamp(-(now.hipA + now.kneeA) * 0.6, -25, 30)), 0, 0),
		[other .. "Ankle"] = CFrame.Angles(rad(math.clamp(-(now.hipB + now.kneeB) * 0.6, -25, 30)), 0, 0),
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

local function emitter(make: any, parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	props.Texture = `rbxasset://textures/particles/{texture}_main.dds`
	props.Enabled = false
	return make("ParticleEmitter", parent, props)
end
local function fadeOut(size: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(0.6, size * 0.7), NumberSequenceKeypoint.new(1, 0) })
end

Placnuti.newWorker, Placnuti.setPose, Placnuti.pose = newWorker, setPose, pose -- používá i Dron

-- people = hráči, první jsem já. Vrací nil, když aspoň dvě postavy nejdou zkopírovat.
function Placnuti.new(make: any, gui: Instance, people: { Player })
	local Dron = require(script.Parent:WaitForChild("Dron")) :: any
	local world = Instance.new("Folder")
	world.Name = "Placnuti"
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
		world:Destroy()
		return nil
	end

	-- Kde musí stát, aby se dlaně potkaly: změří se v okamžiku plácnutí, takže to sedí každé postavě.
	local HANDS = { "Left", "Right" } -- ruka dál od kamery, ať jsou vidět obličeje
	local function facing(i: number, degrees: number): CFrame
		return CFrame.Angles(0, math.rad(if i == 1 then -degrees else degrees), 0)
	end
	local reach, tall = {}, 0
	for i = 1, 2 do
		setPose(workers[i], facing(i, 116), poseAt(HIT), HANDS[i], 0)
		reach[i] = workers[i].parts[HANDS[i] .. "Hand"].Position
		tall = math.max(tall, reach[i].Y)
	end
	local point = Vector3.new(0, tall + 1.15, 0.6)

	-- jiskry, konfety a záblesk v místě plácnutí, prach u nohou
	local spot = make("Part", world, { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.2, CFrame = STAGE * CFrame.new(point) })
	local stars = emitter(make, spot, "sparkles", {
		Color = ColorSequence.new(rgb(255, 244, 190), rgb(255, 170, 40)), LightEmission = 1, LightInfluence = 0, Size = fadeOut(0.55), Lifetime = NumberRange.new(0.35, 0.8),
		Speed = NumberRange.new(9, 22), SpreadAngle = Vector2.new(180, 180), Drag = 4, Acceleration = Vector3.new(0, -10, 0),
	})
	local confetti = {}
	for _, color in { rgb(255, 92, 76), rgb(255, 206, 60), rgb(96, 206, 96), rgb(84, 170, 255) } do
		table.insert(confetti, emitter(make, spot, "sparkles", {
			Color = ColorSequence.new(color), LightEmission = 0.2, LightInfluence = 0, Brightness = 2, Size = fadeOut(0.34), Lifetime = NumberRange.new(0.9, 1.7),
			Speed = NumberRange.new(8, 17), SpreadAngle = Vector2.new(70, 70), Drag = 2.2, Acceleration = Vector3.new(0, -13, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300),
		}))
	end
	local flash = make("PointLight", spot, { Color = rgb(255, 226, 150), Range = 18, Brightness = 0 })
	local dust = {}
	for i = 1, 2 do
		local ground = make("Part", world, { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.2 })
		dust[i] = { part = ground, puff = emitter(make, ground, "smoke", {
			Color = ColorSequence.new(rgb(214, 188, 150)), Size = NumberSequence.new(0.5, 1.7), Transparency = NumberSequence.new(0.55, 1), Lifetime = NumberRange.new(0.35, 0.7),
			Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(80, 80), Drag = 3, Rotation = NumberRange.new(0, 360),
		}) }
	end

	local cover = make("Frame", gui, { Name = "Placnuti", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })
	local burst = make("Frame", cover, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1 })
	local rays = {}
	for i = 1, 14 do
		rays[i] = make("Frame", burst, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = if i % 2 == 0 then rgb(255, 214, 70) else rgb(255, 250, 235), Rotation = i * 360 / 14 })
		make("UICorner", rays[i], { CornerRadius = UDim.new(1, 0) })
	end
	local text = make("TextLabel", cover, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.8, 0.15), BackgroundTransparency = 1,
		FontFace = FONT, TextScaled = true, TextColor3 = rgb(255, 210, 60), Text = "LET'S BUILD!",
	})
	make("UIStroke", text, { Thickness = 5, Color = rgb(44, 30, 24) })
	local textScale = make("UIScale", text, { Scale = 0 })
	local shade = make("Frame", cover, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(24, 18, 16), BackgroundTransparency = 1, ZIndex = 5 })

	-- kamera a schovaný zbytek hry
	local me = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local view, fov = camera.CFrame, 50
	local lobbyFov = camera.FieldOfView
	local show: (() -> ())? = nil
	local signs: { BillboardGui } = {}
	local filming = false
	local function hidePeople(hidden: boolean)
		for _, player in Players:GetPlayers() do
			for _, item in if player.Character then player.Character:GetDescendants() else {} do
				if item:IsA("BasePart") or item:IsA("Decal") then
					item.LocalTransparencyModifier = if hidden then 1 else 0
				end
			end
		end
	end
	local function film()
		filming = true
		world.Parent = workspace
		show = Dron.hideOthers(gui.Parent, { [gui.Name] = true })
		local rooms = workspace:FindFirstChild("Mistnosti")
		for _, item in if rooms then rooms:GetDescendants() else {} do
			if item:IsA("BillboardGui") and item.Enabled then
				item.Enabled = false
				table.insert(signs, item)
			end
		end
		RunService:BindToRenderStep("PlacnutiKamera", Enum.RenderPriority.Last.Value, function()
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame, camera.FieldOfView = view, fov
			Dron.hideHands(true)
			hidePeople(true)
		end)
	end
	local function stopFilm()
		if not filming then
			return
		end
		filming = false
		RunService:UnbindFromRenderStep("PlacnutiKamera")
		Dron.hideHands(false)
		hidePeople(false)
		for _, item in signs do
			item.Enabled = true
		end
		local character = me.Character
		camera.FieldOfView = if character and character:GetPivot().Position.X > LOBBY_X then lobbyFov else me:GetAttribute("Fov") or 85
		camera.CameraType = Enum.CameraType.Custom
		if show then
			show()
		end
	end

	local self = {}
	local steps, jumped, landed, hit = 0, false, false, false
	-- t = čas scény, out = 0..1 jak moc už se setměla
	function self.update(t: number, out: number)
		cover.Visible = true
		-- krátké setmění na začátku, pod ním se přepne kamera
		shade.BackgroundTransparency = 1 - math.max(out, if t < 0.12 then t / 0.12 else 1 - math.clamp((t - 0.14) / 0.2, 0, 1))
		if not filming and t >= 0.12 then
			film()
		end
		local after = t - HIT
		local high = { point.Y - reach[1].Y, point.Y - reach[2].Y }
		for i = 1, 2 do
			local side = if i == 1 then -1 else 1
			local target = Vector3.new(side * 0.08, 0, point.Z) - Vector3.new(reach[i].X, 0, reach[i].Z)
			local far = 8.5 * (1 - math.clamp((t - 0.1) / 0.78, 0, 1)) ^ 1.2
			-- při přikrčení drží odstup, ať do sebe nenarazí helmami
			local apart = math.clamp((HIT - t) / (HIT - 0.84), 0, 1)
			far = math.max(far, 1.7 * apart * apart * (3 - 2 * apart))
			local settle = math.clamp((after - 0.16) / 0.4, 0, 1)
			settle = settle * settle * (3 - 2 * settle)
			far += settle * 0.7
			local lift = 0
			if t < RUN_END then
				lift = math.abs(math.cos(t * 17)) * 0.28 * (1 - math.clamp((t - RUN_END + 0.14) / 0.14, 0, 1))
			elseif t >= 0.84 and t < HIT then
				lift = high[i] * math.sin((t - 0.84) / (HIT - 0.84) * math.pi / 2)
			elseif t >= HIT then
				lift = high[i] * math.max(0, 1 - (math.max(0, after - 0.07) / 0.21) ^ 2)
			end
			-- po plácnutí se natočí víc ke kameře
			local place = STAGE * CFrame.new(target + Vector3.new(side * far, 0, 0)) * facing(i, 116 + settle * 34)
			setPose(workers[i], place, poseAt(t + (if i == 2 and t < RUN_END then 0.02 else 0)), HANDS[i], lift)
			dust[i].part.CFrame = CFrame.new(place.Position + Vector3.new(0, 0.1, 0))
		end
		local step = math.floor(t * 17 / math.pi)
		if t < RUN_END and step ~= steps then
			steps = step
			dust[1].puff:Emit(4)
			dust[2].puff:Emit(4)
		end
		if not jumped and t >= 0.85 then
			jumped = true
			dust[1].puff:Emit(12)
			dust[2].puff:Emit(12)
		end
		if not hit and after >= 0 then
			hit = true
			stars:Emit(46)
			for _, item in confetti do
				item:Emit(16)
			end
		end
		if not landed and after >= 0.27 then
			landed = true
			dust[1].puff:Emit(14)
			dust[2].puff:Emit(14)
		end
		flash.Brightness = if after >= 0 then 1.6 * math.exp(-after * 9) else 0
		for i = 3, #workers do -- ostatní vzadu jásají
			local hop = math.abs(math.sin(t * 7 + i))
			local cheer = pose(148 + hop * 20, 24, 0, 0, 14 * (1 - hop) + 3, -28 * (1 - hop), 14 * (1 - hop) - 3, -28 * (1 - hop), 0, 0, -6)
			setPose(workers[i], STAGE * CFrame.new((if i == 3 then -4.8 else 4.8), 0, -3) * CFrame.Angles(0, math.rad(if i == 3 then 160 else -160), 0), cheer, "Right", hop * 0.9, true)
		end

		-- kamera: nízko a z boku přijíždí, při plácnutí cukne, pak pomalu obkružuje
		local near = math.clamp(t / HIT, 0, 1)
		near = 1 - (1 - near) ^ 2
		local late = math.max(0, after)
		local kick = if after > 0 then math.exp(-after * 9) * math.sin(after * 60) * 0.12 else 0
		local eye = Vector3.new(-4.5 * (1 - near) + late * 0.9, 1.9 + near * 1.7 + kick, 14.5 - near * 3.4 - late * 0.5)
		local look = Vector3.new(0, 3.1 + near * 1.1 + kick * 0.5 - math.min(late, 0.4) * 0.6, 0)
		view = STAGE * CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, math.rad(-3 * (1 - near) + kick * 8))
		fov = 50 - near * 5 - (if after > 0 then 5 * math.exp(-after * 6) else 0)

		local screen = cover.AbsoluteSize
		local seen = view:PointToObjectSpace((STAGE * CFrame.new(point)).Position)
		local size = 2 * -seen.Z * math.tan(math.rad(fov / 2))
		burst.Position = UDim2.fromScale(0.5 + seen.X / size * screen.Y / math.max(1, screen.X), 0.5 - seen.Y / size)
		local spread = math.clamp(after / 0.34, 0, 1)
		burst.Visible = after > 0 and spread < 1
		for i, ray in rays do
			local angle = math.rad(i * 360 / 14)
			local distance = 0.1 + 0.36 * (1 - (1 - spread) ^ 2)
			ray.Position = UDim2.fromScale(0.5 + math.cos(angle) * distance, 0.5 + math.sin(angle) * distance)
			ray.Size = UDim2.fromScale((if i % 2 == 0 then 0.2 else 0.13) * (1 - spread), 0.03 * (1 - spread * 0.6))
		end
		local pop = math.clamp((after - 0.03) / 0.3, 0, 1)
		textScale.Scale = math.max(0.001, 1 + 2.7 * (pop - 1) ^ 3 + 1.7 * (pop - 1) ^ 2)
		text.Visible = after > 0
	end
	function self.destroy()
		stopFilm()
		cover:Destroy()
		world:Destroy()
	end
	return self
end

return Placnuti
