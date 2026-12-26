-- Co má hráč v rukou při sbírání a rybaření. V první osobě vlastní model před kamerou, ostatní vidí nástroj přivařený k ruce.
-- Nástroje na základně má hráč pořád, ze stojanu si je brát nemusí.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))

local Ruce = {}
local make = Styl.make
local STEP = "ZakladnaSberRuce"
local SWING_TIME = 0.34
Ruce.DOPAD = 0.12 -- za jak dlouho po máchnutí nástroj dopadne
local function pose(x: number, y: number, z: number, pitch: number, yaw: number, roll: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end
-- rest = klidová poloha před kamerou, hit = kam se dostane při úderu
local POSES = {
	sekera = { rest = pose(1.15, -0.95, -2, 28, 14, 0), hit = pose(-0.45, 0.05, -0.9, -58, 12, 16) },
	krumpac = { rest = pose(1.15, -0.95, -2, 30, 12, 0), hit = pose(-0.4, 0.1, -0.9, -66, 0, 0) },
	lopata = { rest = pose(1.1, -1.05, -1.7, 14, 14, 0), hit = pose(-0.3, -0.05, -1.3, -26, 0, 0) },
	ruce = { rest = pose(0, -1.15, -1.5, 8, 0, 0), hit = pose(0, 0.55, -1.2, -10, 0, 0) },
	prut = { rest = pose(0.95, -0.9, -1.5, 32, 6, 0), hit = pose(0, 0.35, 0.4, 34, 0, 0) },
}

local view: Model? = nil
local held: string? = nil
local swingStart, raise = -1, 0

local function skin(): Color3
	local character = Stav.player.Character
	local colors = character and character:FindFirstChildOfClass("BodyColors")
	return if colors then colors.RightArmColor3 else Color3.fromRGB(240, 190, 140)
end
local function arm(model: Model, size: Vector3, frame: CFrame, color: Color3): Part
	return make("Part", model, { Size = size, CFrame = frame, Color = color, Material = Enum.Material.SmoothPlastic })
end

function Ruce.model(id: string): Model
	local model = Instance.new("Model")
	model.Name = "ZakladnaSber"
	if id == "ruce" then
		for _, side in { -1, 1 } do
			arm(model, Vector3.new(0.7, 0.7, 2.2), CFrame.new(side * 0.95, 0, 0.6) * CFrame.Angles(math.rad(-8), math.rad(side * 16), 0), skin())
		end
	else
		if id == "prut" then
			arm(model, Vector3.new(0.16, 0.16, 3), CFrame.new(0, 0, -0.6), Color3.fromRGB(176, 128, 66))
			arm(model, Vector3.new(0.1, 0.1, 3), CFrame.new(0, 0, -3.5), Color3.fromRGB(222, 178, 92))
			arm(model, Vector3.new(0.24, 0.24, 0.9), CFrame.new(0, 0, 0.7), Color3.fromRGB(110, 76, 48))
		else
			for _, part in ReplicatedStorage:WaitForChild("Nastroje"):WaitForChild(id):GetChildren() do
				part:Clone().Parent = model
			end
		end
		arm(model, Vector3.new(0.7, 0.7, 2.2), CFrame.new(0.15, -0.62, 0.95) * CFrame.Angles(math.rad(-24), math.rad(8), 0), skin())
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		end
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- Kde je model vůči kamerě. progress 0..1 = máchnutí.
function Ruce.poloha(id: string, progress: number): CFrame
	local pose_ = POSES[id]
	local push = if progress >= 1 then 0 elseif progress < 0.35 then math.sin(progress / 0.35 * math.pi / 2) else (math.cos((progress - 0.35) / 0.65 * math.pi) + 1) / 2
	local lift = if progress < 0.15 then progress / 0.15 else math.max(0, 1 - (progress - 0.15) / 0.2) -- krátký nápřah
	return pose_.rest * CFrame.identity:Lerp(pose_.hit, push) * CFrame.Angles(math.rad(if id == "ruce" then 0 else 14) * lift * (1 - push), 0, 0)
end

local function draw(delta: number)
	local current = view
	if not current or not held then
		return
	end
	local camera = workspace.CurrentCamera
	raise = math.min(1, raise + delta * 7)
	local character = Stav.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local now = os.clock()
	local speed = if root then math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude / 16, 1) else 0
	local sway = CFrame.new(math.sin(now * 5) * 0.05 * speed, math.sin(now * 10) * 0.05 * speed + math.sin(now * 1.6) * 0.015 - 1.6 * (1 - raise), 0)
	current:PivotTo(camera.CFrame * sway * Ruce.poloha(held, math.clamp((now - swingStart) / SWING_TIME, 0, 1)))
end

function Ruce.drz(id: string?)
	if id == held then
		return
	end
	if view then
		view:Destroy()
		view = nil
	end
	if held == nil then
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 3, draw)
	elseif id == nil then
		RunService:UnbindFromRenderStep(STEP)
	end
	held, raise = id, 0
	if id then
		local model = Ruce.model(id)
		model.Parent = workspace.CurrentCamera
		view = model
	end
end
function Ruce.co(): string?
	return held
end

-- Máchnutí. Animaci postavy vidí i ostatní hráči (Roblox ji posílá sám).
local track: AnimationTrack? = nil
local trackOwner: Instance? = nil
function Ruce.mach()
	swingStart = os.clock()
	local character = Stav.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator then
		return
	end
	if trackOwner ~= animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = if humanoid.RigType == Enum.HumanoidRigType.R15 then "rbxassetid://522635514" else "rbxassetid://129967390"
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		track, trackOwner = if ok then loaded else nil, animator
		if track then
			track.Priority = Enum.AnimationPriority.Action
		end
	end
	if track then
		track:Play(0.05)
	end
end

-- Nástroj v ruce jiného hráče, po dvou vteřinách bez úderu zmizí.
local others: { [Player]: { id: string, model: Model, last: number } } = {}
function Ruce.ostatni(player: Player, id: string?)
	local old = others[player]
	if old and old.id == id and old.model.Parent then
		old.last = os.clock()
		return
	end
	if old then
		old.model:Destroy()
		others[player] = nil
	end
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local template = id and ReplicatedStorage.Nastroje:FindFirstChild(id)
	if not id or not hand or not template then
		return
	end
	local model = template:Clone()
	model.Name = "ZakladnaNastroj"
	local grip = hand.CFrame * CFrame.new(0, if hand.Name == "RightHand" then -0.1 else -0.9, -1) * CFrame.Angles(math.rad(10), 0, 0)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = grip * part.CFrame
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
			make("WeldConstraint", part, { Part0 = hand, Part1 = part })
		end
	end
	model.Parent = character
	local item = { id = id, model = model, last = os.clock() }
	others[player] = item
	task.spawn(function()
		while model.Parent and os.clock() - item.last < 2 do
			task.wait(0.5)
		end
		model:Destroy()
		if others[player] == item then
			others[player] = nil
		end
	end)
end

return Ruce
