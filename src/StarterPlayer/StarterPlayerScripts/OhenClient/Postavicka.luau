-- Pohyb postavičky při zapalování: zvedne pochodeň v pravé ruce, natočí se k ohni a natáhne se k němu (nízko se předkloní, vysoko zvedne ruku).
-- Každý klient si ho kreslí sám přes Transform kloubů (Motor6D i AnimationConstraint), nic se nikam neposílá.
local RunService = game:GetService("RunService")
local Postavicka = {}

local ARM_REACH = 3.6 -- kam vodorovně dosáhne natažená ruka s pochodní
local MAX_STEP = 2 -- o kolik nejvíc se tělo posune k ohni
local FLAT = Vector3.new(1, 0, 1)

local function turn(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end
-- Pochodeň drží před tělem. Kladné X zvedá končetinu dopředu, u pasu a krku záporné X předklání.
local HOLD = { RightShoulder = turn(28, 0, 6), RightElbow = turn(72), RightWrist = turn(0), Waist = turn(0) }

-- Koncová póza podle toho, jak vysoko oheň je: pitch ve stupních, záporný = pod ramenem.
local function reachPose(pitch: number, stepping: boolean): ({ [string]: CFrame }, number)
	pitch = math.clamp(pitch, -65, 75)
	local waist = math.clamp(pitch * 0.55, -26, 5)
	local lunge = math.max(math.clamp((8 - pitch) / 40, 0, 1), if stepping then 0.6 else 0)
	return {
		Waist = turn(waist), Neck = turn(math.clamp(pitch * 0.7 - waist, -30, 35)),
		RightShoulder = turn(80 + pitch - waist, 0, -4), RightElbow = turn(10), RightWrist = turn(0),
		LeftShoulder = turn(-28 * lunge, 0, -10), LeftElbow = turn(35),
		LeftHip = turn(52 * lunge), LeftKnee = turn(-58 * lunge), LeftAnkle = turn(8 * lunge),
		RightHip = turn(-22 * lunge), RightKnee = turn(-30 * lunge), RightAnkle = turn(18 * lunge),
	}, 0.45 * lunge
end

-- O kolik může tělo nakročit, aby nevlezlo do zdi a nestálo ve vzduchu nad jámou.
local function safeStep(character: Model, root: BasePart, target: Vector3): number
	local flat = (target - root.Position) * FLAT
	local step = math.clamp(flat.Magnitude - ARM_REACH, 0, MAX_STEP)
	if step < 0.1 then
		return 0
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character }
	local wall = workspace:Raycast(root.Position, flat.Unit * (step + 1), params)
	if wall then
		step = math.max(0, wall.Distance - 1)
	end
	local floor = workspace:Raycast(root.Position, Vector3.new(0, -6, 0), params)
	while floor and step > 0.1 do
		local under = workspace:Raycast(root.Position + flat.Unit * step, Vector3.new(0, -6, 0), params)
		if under and math.abs(under.Position.Y - floor.Position.Y) < 0.8 then
			return step
		end
		step -= 0.5
	end
	return 0
end

-- state() vrací: jak moc je postava v póze (0..1), jak moc je natažená k ohni (0..1) a malý pohyb rukou ve stupních.
-- Vlastní postava (mine) nenakračuje, kamera i tělo zůstanou na místě. Vrácená funkce vrátí všechno zpátky.
function Postavicka.start(character: Model, target: Vector3, mine: boolean, state: () -> (number, number, number)): () -> ()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return function() end
	end
	local joints: { [string]: any } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			joints[item.Name] = item
		end
	end
	local far = ((target - root.Position) * FLAT).Magnitude
	local step = if mine then 0 else safeStep(character, root, target)
	local pitch = math.deg(math.atan2(target.Y - (root.Position.Y + 0.4), math.max(0.6, far - step)))
	local goals, drop = reachPose(pitch, step > 0.3)

	-- Zbylé pochodně v náručí by překážely: ruce je na chvíli pustí a u ostatních hráčů se schovají.
	local hidden: { [Instance]: boolean } = {}
	local function hideLoad()
		for _, item in character:GetDescendants() do
			if item:IsA("IKControl") and item.Name == "NakladRuka" and item.Enabled then
				item.Enabled, hidden[item] = false, true
			end
		end
		local load = if mine then nil else character:FindFirstChild("Naklad")
		for _, item in if load then load:GetDescendants() else {} do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier, hidden[item] = 1, true
			elseif item:IsA("BillboardGui") and item.Enabled then
				item.Enabled, hidden[item] = false, true
			end
		end
	end
	hideLoad()

	local link = RunService.PreSimulation:Connect(function()
		local amount, reach, poke = state()
		if amount <= 0 then
			return
		end
		if joints["Right Shoulder"] then -- R6
			joints["Right Shoulder"].Transform = joints["Right Shoulder"].Transform:Lerp(turn(0, 0, 40 + (50 + pitch) * reach + poke), amount)
			return
		end
		for name, goal in goals do
			local joint = joints[name]
			if joint then
				if name == "RightShoulder" then
					goal *= turn(poke)
				end
				local from = HOLD[name] or joint.Transform
				joint.Transform = joint.Transform:Lerp(from:Lerp(goal, reach), amount)
			end
		end
		if joints.Root then
			-- celé tělo se natočí k ohni, i když se hráč zrovna dívá jinam
			local seen = root.CFrame:PointToObjectSpace(target)
			local facing = if Vector2.new(seen.X, seen.Z).Magnitude > 0.5 then math.atan2(-seen.X, -seen.Z) else 0
			joints.Root.Transform = joints.Root.Transform:Lerp(CFrame.Angles(0, facing, 0) * CFrame.new(0, -drop * reach, -step * reach), amount)
		end
	end)
	return function()
		link:Disconnect()
		for item in hidden do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier = 0
			else
				(item :: any).Enabled = true
			end
		end
	end
end

-- Kde je pochodeň v ruce postavy: way 0 = drží ji nahoru, 1 = míří na oheň. Rukojeť je v místě grip na ose Z modelu.
function Postavicka.torch(character: Model, target: Vector3, way: number, grip: number): CFrame?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand or not root then
		return nil
	end
	local at = if hand.Name == "RightHand" then hand.Position else (hand.CFrame * CFrame.new(0, -0.9, 0)).Position
	local ahead = (target - root.Position) * FLAT
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit else root.CFrame.LookVector
	local side = ahead:Cross(Vector3.yAxis)
	-- společný směr "do boku" drží obě polohy ve stejném natočení, pochodeň se při sklápění neprotočí
	local function along(way3: Vector3): CFrame
		return CFrame.lookAlong(at, way3, side:Cross(way3))
	end
	local aim = target - at
	local up, down = along(ahead * 0.55 + Vector3.yAxis), along(if aim.Magnitude > 0.1 then aim else ahead)
	return up:Lerp(down, way) * CFrame.new(0, 0, -grip)
end

return Postavicka
