-- Pohyb postavičky při zapalování: nakročí k ohni, předkloní se a natáhne ruku s pochodní.
-- Každý klient si ho kreslí sám přes Transform kloubů (Motor6D i AnimationConstraint), nic se nikam neposílá.
local RunService = game:GetService("RunService")
local Postavicka = {}

local ARM_REACH = 3.9 -- kam dosáhne natažená ruka s pochodní
local MAX_STEP = 3.5 -- o kolik nejvíc se tělo posune k ohni

local function turn(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end
-- Koncová póza R15. Kladné X zvedá končetinu dopředu, u pasu a krku záporné X předklání.
local POSE = {
	Waist = turn(-24), Neck = turn(8),
	RightShoulder = turn(66, 0, -4), RightElbow = turn(10), RightWrist = turn(0),
	LeftShoulder = turn(-28, 0, -10), LeftElbow = turn(35),
	LeftHip = turn(52), LeftKnee = turn(-58), LeftAnkle = turn(8),
	RightHip = turn(-22), RightKnee = turn(-30), RightAnkle = turn(18),
}

-- weight() vrací 0..1 = jak moc je postava v póze, poke() malý pohyb rukou ve stupních.
function Postavicka.start(character: Model, foot: Vector3, weight: () -> number, poke: () -> number): () -> ()
	local joints: { [string]: any } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			joints[item.Name] = item
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local far = if root then ((root.Position - foot) * Vector3.new(1, 0, 1)).Magnitude else 0
	local step = math.clamp(far - ARM_REACH, 0, MAX_STEP)
	local link = RunService.PreSimulation:Connect(function()
		local amount = weight()
		if amount <= 0 then
			return
		end
		-- celé tělo se natočí k ohni, i když se hráč zrovna dívá jinam
		local seen = if root then root.CFrame:PointToObjectSpace(foot) else -Vector3.zAxis
		local facing = math.atan2(-seen.X, -seen.Z)
		for name, goal in POSE do
			local joint = joints[name]
			if joint then
				if name == "RightShoulder" then
					goal *= turn(poke())
				end
				joint.Transform = joint.Transform:Lerp(goal, amount)
			end
		end
		if joints.Root then
			joints.Root.Transform = joints.Root.Transform:Lerp(CFrame.Angles(0, facing, 0) * CFrame.new(0, -0.45, -step), amount)
		elseif joints["Right Shoulder"] then -- R6
			joints["Right Shoulder"].Transform = joints["Right Shoulder"].Transform:Lerp(turn(0, 0, 72 + poke()), amount)
		end
	end)
	return function()
		link:Disconnect()
	end
end

-- Kde je pochodeň v ruce postavy: way 0 = drží ji nahoru, 1 = míří na dřevo. Rukojeť je v místě grip na ose Z modelu.
function Postavicka.torch(character: Model, target: Vector3, way: number, grip: number): CFrame?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand or not root then
		return nil
	end
	local at = if hand.Name == "RightHand" then hand.Position else (hand.CFrame * CFrame.new(0, -0.9, 0)).Position
	local ahead = (target - root.Position) * Vector3.new(1, 0, 1)
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit else root.CFrame.LookVector
	local up = CFrame.lookAt(at, at + ahead * 0.55 + Vector3.yAxis, ahead)
	local down = CFrame.lookAt(at, target)
	return up:Lerp(down, way) * CFrame.new(0, 0, -grip)
end

return Postavicka
