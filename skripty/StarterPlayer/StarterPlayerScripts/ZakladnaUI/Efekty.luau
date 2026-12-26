-- Efekty stavění na základně: dílky přiletí a poskočí, prach, kruhová vlna, konfety, nástroj v rukách a škubnutí kamery.
-- Když se nic nehraje, neběží žádný kráček za snímek.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)

local Efekty = {}
local make = Styl.make
local MAX_FLYING = 60
local FLY_TIME = 0.34

-- Prach a hlína ------------------------------------------------------------------------------
local function emitter(name: string, props: { [string]: any }): (Attachment, ParticleEmitter)
	local point = make("Attachment", workspace.Terrain, { Name = "Zakladna" .. name })
	props.Rate, props.LightInfluence = 0, 1
	return point, make("ParticleEmitter", point, props)
end
local dustPoint, dust, dirtPoint, dirt, sparkPoint, spark
local function prepare()
	if dust then
		return
	end
	dustPoint, dust = emitter("Prach", {
		Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -6, 0), Drag = 3,
		Lifetime = NumberRange.new(0.35, 0.8), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.35, 1), Color = ColorSequence.new(Color3.fromRGB(222, 198, 160)),
	})
	dirtPoint, dirt = emitter("Hlina", {
		Speed = NumberRange.new(9, 17), SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -50, 0),
		Lifetime = NumberRange.new(0.4, 0.8), Size = NumberSequence.new(0.55, 0.2), RotSpeed = NumberRange.new(-300, 300),
		Color = ColorSequence.new(Color3.fromRGB(176, 100, 62)),
	})
	sparkPoint, spark = emitter("Jiskry", {
		Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -34, 0),
		Lifetime = NumberRange.new(0.25, 0.45), Size = NumberSequence.new(0.22, 0), LightEmission = 0.6,
		Color = ColorSequence.new(Color3.fromRGB(255, 206, 96)),
	})
end
function Efekty.uder(position: Vector3, normal: Vector3, digging: boolean)
	prepare()
	local frame = CFrame.lookAlong(position, normal, if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(math.rad(-90), 0, 0)
	if digging then
		dirtPoint.WorldCFrame = frame
		dirt:Emit(16)
	else
		sparkPoint.WorldCFrame = frame
		spark:Emit(6)
	end
	dustPoint.WorldCFrame = frame
	dust:Emit(8)
end

-- Animace --------------------------------------------------------------------------------------
local anims: { (now: number) -> boolean } = {} -- vrátí true, když skončila
local connection: RBXScriptConnection? = nil
local function animate(step: (now: number) -> boolean)
	table.insert(anims, step)
	if connection then
		return
	end
	connection = RunService.PreRender:Connect(function()
		local now = os.clock()
		for index = #anims, 1, -1 do
			if anims[index](now) then
				table.remove(anims, index)
			end
		end
		if #anims == 0 and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
end

-- Nový dílek přiletí z místa from (ruce toho, kdo pracuje), dosedne a poskočí. Konečná poloha je přesně ta ze serveru.
local flying = 0
function Efekty.prilet(piece: Instance, from: Vector3?, wait: number)
	if flying >= MAX_FLYING then
		return
	end
	local parts = {}
	local list = if piece:IsA("BasePart") then { piece } else piece:GetDescendants()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in list do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(parts, { part = part, size = part.Size, frame = part.CFrame })
			part.LocalTransparencyModifier = 1
			low, high = low:Min(part.Position), high:Max(part.Position)
		end
	end
	if #parts == 0 then
		return
	end
	flying += 1
	local center = (low + high) / 2
	local start = from or center + Vector3.new(0, 5, 0)
	local turn = CFrame.Angles(math.random() - 0.5, (math.random() - 0.5) * 2.4, math.random() - 0.5)
	local born = os.clock() + wait
	local shown = false
	animate(function(now)
		local t = (now - born) / FLY_TIME
		if t < 0 then
			return false
		end
		if not shown then
			shown = true
			for _, item in parts do
				item.part.LocalTransparencyModifier = 0
			end
		end
		local done = t >= 1.7 or piece.Parent == nil
		local scale, offset, spin = 1, Vector3.zero, CFrame.identity
		if t < 1 then
			local e = 1 - (1 - t) ^ 2.4
			scale = 0.25 + 0.75 * e
			offset = (start - center) * (1 - e) + Vector3.new(0, math.sin(t * math.pi) * 2.2, 0)
			spin = turn:Lerp(CFrame.identity, e)
		elseif not done then
			scale = 1 + math.sin((t - 1) / 0.7 * math.pi * 2) * 0.11 * (1 - (t - 1) / 0.7)
		end
		for _, item in parts do
			if done then
				item.part.Size, item.part.CFrame = item.size, item.frame
			else
				item.part.Size = item.size * scale
				item.part.CFrame = CFrame.new(center + offset) * spin * CFrame.new((item.frame.Position - center) * scale) * item.frame.Rotation
			end
		end
		if done then
			flying -= 1
		end
		return done
	end)
end

-- Kruhová vlna po zemi.
local SEGMENTS = 28
function Efekty.vlna(center: Vector3, radius: number, color: Color3)
	local folder = make("Folder", workspace, { Name = "ZakladnaVlna" })
	local parts, frames = {}, {}
	for index = 1, SEGMENTS do
		parts[index] = make("Part", folder, {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = color, Size = Vector3.one * 0.2,
		})
		frames[index] = CFrame.new(center) * CFrame.Angles(0, index / SEGMENTS * math.pi * 2, 0)
	end
	local born = os.clock()
	animate(function(now)
		local t = math.min(1, (now - born) / 0.75)
		local reach = radius * (0.15 + 0.85 * (1 - (1 - t) ^ 3))
		local size = Vector3.new(reach * math.pi * 2 / SEGMENTS * 1.08, 0.5 * (1 - t) + 0.08, 0.7 * (1 - t) + 0.1)
		for index, part in parts do
			part.Size = size
			part.CFrame = frames[index] * CFrame.new(0, 0.3, -reach)
			part.Transparency = t * t
		end
		if t >= 1 then
			folder:Destroy()
		end
		return t >= 1
	end)
end

local CONFETTI = { Color3.fromRGB(255, 184, 64), Color3.fromRGB(104, 196, 84), Color3.fromRGB(84, 190, 235), Color3.fromRGB(232, 78, 62), Color3.fromRGB(250, 241, 220) }
function Efekty.konfety(position: Vector3)
	local point = make("Attachment", workspace.Terrain, { Name = "ZakladnaKonfety", WorldPosition = position })
	for _, color in CONFETTI do
		make("ParticleEmitter", point, {
			Rate = 0, Speed = NumberRange.new(22, 44), SpreadAngle = Vector2.new(55, 55), Acceleration = Vector3.new(0, -34, 0), Drag = 1.6,
			Lifetime = NumberRange.new(1.4, 2.6), Size = NumberSequence.new(0.42), Squash = NumberSequence.new(0.8, -0.8),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-420, 420), Color = ColorSequence.new(color),
			Texture = "rbxasset://textures/whiteCircle.png", LightInfluence = 0.6,
		}):Emit(22)
	end
	task.delay(3, point.Destroy, point)
end

-- Ruce v první osobě ---------------------------------------------------------------------------
local STEP = "ZakladnaRuce"
local SWING_TIME = 0.24
local REST = {
	kladivo = CFrame.new(1.15, -0.95, -2) * CFrame.Angles(math.rad(28), math.rad(14), 0),
	lopata = CFrame.new(1.1, -1.05, -1.7) * CFrame.Angles(math.rad(14), math.rad(14), 0),
}
local view: Model? = nil
local tool: string? = nil
local swingStart, kick, raise = -1, 0, 0

local function drawHands(delta: number)
	local camera = workspace.CurrentCamera
	raise = math.min(1, raise + delta * 7) -- nástroj se zvedne zdola
	local progress = math.clamp((os.clock() - swingStart) / SWING_TIME, 0, 1)
	local push = if progress >= 1 then 0 elseif progress < 0.4 then math.sin(progress / 0.4 * math.pi / 2) else (math.cos((progress - 0.4) / 0.6 * math.pi) + 1) / 2
	local root = Stav.player.Character and Stav.player.Character:FindFirstChild("HumanoidRootPart")
	local speed = if root then math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude / 16, 1) else 0
	local sway = CFrame.new(math.sin(os.clock() * 5) * 0.05 * speed, math.sin(os.clock() * 10) * 0.05 * speed + math.sin(os.clock() * 1.6) * 0.015, 0)
	kick *= math.exp(-14 * delta)
	camera.CFrame *= CFrame.Angles(0, 0, math.rad(0.7) * kick) -- jen náklon do strany, sklon by se sčítal a kamera by sjela k zemi
	if view and tool then
		local tilt = if tool == "lopata" then -28 else -60
		view:PivotTo(camera.CFrame * REST[tool] * sway * CFrame.new(-0.35 * push, -1.6 * (1 - raise) + 0.1 * push, -0.9 * push) * CFrame.Angles(math.rad(tilt) * push, 0, 0))
	end
end

-- Který nástroj hráč drží: "kladivo", "lopata", nil = nic.
function Efekty.ruka(id: string?)
	if id == tool then
		return
	end
	if view then
		view:Destroy()
		view = nil
	end
	if tool == nil then
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, drawHands)
	elseif id == nil then
		RunService:UnbindFromRenderStep(STEP)
	end
	tool, raise = id, 0
	local models = ReplicatedStorage:FindFirstChild("Nastroje")
	local source = id and models and models:FindFirstChild(id)
	if not source then
		return
	end
	local model = source:Clone()
	model.Name = "ZakladnaRuce"
	local colors = Stav.player.Character and Stav.player.Character:FindFirstChildOfClass("BodyColors")
	make("Part", model, {
		Size = Vector3.new(0.7, 0.7, 2.2), Color = if colors then colors.RightArmColor3 else Color3.fromRGB(240, 190, 140), Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0.15, -0.62, 0.95) * CFrame.Angles(math.rad(-24), math.rad(8), 0),
	})
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		end
	end
	model.WorldPivot = CFrame.identity
	model.Parent = workspace.CurrentCamera
	view = model
end
function Efekty.mach()
	swingStart, kick = os.clock(), 1
end

-- Nástroj ze stavby v kole kreslí KopaniClient. Na základně se schová.
local hiding = false
local function hideOne(model: Instance)
	if model.Name == "PohledRuce" or model.Name == "PohledMaterial" then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if hiding then 1 else 0
			end
		end
	end
end
function Efekty.schovejRuceKola(hide: boolean)
	hiding = hide
	for _, child in workspace.CurrentCamera:GetChildren() do
		hideOne(child)
	end
end
function Efekty.start()
	workspace.CurrentCamera.ChildAdded:Connect(function(child)
		if hiding then
			hideOne(child)
		end
	end)
end

return Efekty
