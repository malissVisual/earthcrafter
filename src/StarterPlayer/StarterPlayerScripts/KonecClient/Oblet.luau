-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Po dostavění: kamera vyletí od hráče, stavba se rozletí a zrychleně se znovu poskládá (kopie jen u mě), pak nápis, konfety a ohňostroj. Pak krouží pomalu dál za oknem
-- s hlasováním (KonecClient), dokud se nezavolá stop().
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Dron = require(ReplicatedFirst:WaitForChild("PrechodClient"):WaitForChild("Dron")) :: any

local Skladani = require(ReplicatedFirst.PrechodClient:WaitForChild("Skladani")) :: any

local TITLE_TIME = 5.5 -- jak dlouho po poskládání stavby zmizí nápis a ukáže se okno
local CLEAR_AT, CLEAR_TIME = 0.5, 0.9 -- kdy a jak rychle se stavba rozletí
local FLY_OUT, FLY_BACK = 1.3, 0.6
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK, GOLD = Color3.fromRGB(44, 30, 24), Color3.fromRGB(255, 208, 60)
local CONFETTI = { Color3.fromRGB(255, 200, 40), Color3.fromRGB(104, 196, 84), Color3.fromRGB(70, 170, 235), Color3.fromRGB(236, 90, 74), Color3.fromRGB(250, 241, 220) }

local player = Players.LocalPlayer
local Oblet = {}

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local item = Instance.new(class)
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	for key, value in props do
		(item :: any)[key] = value
	end
	item.Parent = parent
	return item
end

-- Střed hotové stavby, poloměr obletu a nejmenší výška kamery. Do 30 studů od středu je volno, dál rostou stromy a letí se nad nimi.
function Oblet.measure(site: Instance): (Vector3, number, number)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local building = site:FindFirstChild("Building")
	for _, part in if building then building:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local half = part.ExtentsCFrame.Rotation
			local size = part.ExtentsSize / 2
			local reach = Vector3.new(
				math.abs(half.XVector.X) * size.X + math.abs(half.YVector.X) * size.Y + math.abs(half.ZVector.X) * size.Z,
				math.abs(half.XVector.Y) * size.X + math.abs(half.YVector.Y) * size.Y + math.abs(half.ZVector.Y) * size.Z,
				math.abs(half.XVector.Z) * size.X + math.abs(half.YVector.Z) * size.Y + math.abs(half.ZVector.Z) * size.Z
			)
			low, high = low:Min(part.Position - reach), high:Max(part.Position + reach)
		end
	end
	if low.X > high.X then -- nic se nenačetlo
		local pit = site:GetAttribute("Jama")
		return if typeof(pit) == "CFrame" then pit.Position + Vector3.new(0, 3, 0) else Vector3.new(0, 3, 22), 22, 12
	end
	local center, size = (low + high) / 2, high - low
	local flat = Vector2.new(size.X, size.Z).Magnitude / 2
	local radius = math.clamp(math.max(flat, size.Y * 0.6) * 1.2 + 7, 14, 34)
	local floor = if radius * 1.12 <= 24 then 5 elseif radius * 1.12 <= 30 then 16 else 33
	if math.max(size.X, size.Z) / 2 + 4 > radius then
		floor = math.max(floor, high.Y + 6) -- stavba je širší než oblet, letí se nad ní
	end
	return Vector3.new(center.X, math.clamp(center.Y, -4, 22), center.Z), radius, floor
end

-- Přehrání celé stavby znovu. Pravá stavba se jen schová, padají její kopie, hra ani ostatní hráči nic nepoznají.
local function newReplay(site: Instance, high: number): any
	local building = site:FindFirstChild("Building")
	local world = Instance.new("Folder")
	world.Name = "ObletStavba"
	local list, low = {}, {}
	for _, item in if building then building:GetChildren() else {} do
		if not item:IsA("BasePart") then
			continue
		end
		local copy = item:Clone()
		if copy then
			for _, part in { copy, table.unpack(copy:GetDescendants()) } do
				for _, tag in CollectionService:GetTags(part) do
					CollectionService:RemoveTag(part, tag)
				end
				if part:IsA("Sound") or part:IsA("AudioPlayer") then
					part:Destroy()
				end
			end
			table.insert(list, copy)
			-- voda a plameny až nakonec
			local late = item.Name == "Voda" or item:GetAttribute("Druh") == "pochoden"
			low[copy] = item.Position.Y - item.Size.Y / 2 + (if late then 1000 else 0)
		end
	end
	if #list < 4 then
		world:Destroy()
		return nil
	end
	table.sort(list, function(a, b)
		return low[a] < low[b]
	end)
	local seconds = math.clamp(#list * 0.045, 1.6, 4)
	local hidden: { [BasePart]: number } = {}
	local off: { any } = {}
	for _, part in (building :: Instance):GetDescendants() do
		if part:IsA("BasePart") then
			hidden[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		elseif (part:IsA("ParticleEmitter") or part:IsA("Light") or part:IsA("Fire") or part:IsA("Beam")) and (part :: any).Enabled then
			(part :: any).Enabled = false
			table.insert(off, part)
		end
	end
	world.Parent = workspace
	local tower = Skladani.new(list, world, seconds, 8)
	tower.build(math.huge)
	local replay = { done = CLEAR_AT + CLEAR_TIME + 0.15 + seconds }
	local people = false -- schované postavy, ať nestojí ve vzduchu
	local function hidePeople(value: boolean)
		if people == value and not value then
			return
		end
		people = value
		for _, other in Players:GetPlayers() do
			for _, part in if other.Character then other.Character:GetDescendants() else {} do
				if part:IsA("BasePart") or part:IsA("Decal") then
					part.LocalTransparencyModifier = if value then 1 else 0
				end
			end
		end
	end
	function replay.update(t: number)
		if t < CLEAR_AT + CLEAR_TIME + 0.15 then
			tower.clear(t - CLEAR_AT, CLEAR_TIME)
		else
			tower.build(t - CLEAR_AT - CLEAR_TIME - 0.15)
		end
		hidePeople(t > CLEAR_AT and t < replay.done)
	end
	function replay.destroy()
		hidePeople(false)
		for part, value in hidden do
			part.LocalTransparencyModifier = value
		end
		for _, item in off do
			item.Enabled = true
		end
		tower.destroy()
		world:Destroy()
	end
	return replay
end

-- lines = řádky pod nápisem
function Oblet.start(site: Instance, lines: { string })
	local playerGui = player:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera
	local calm = GuiService.ReducedMotionEnabled
	local gui = make("ScreenGui", playerGui, { Name = "Oblet", DisplayOrder = 60, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None })
	local cover = make("CanvasGroup", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local top = make("Frame", cover, { Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = Color3.new(0, 0, 0) })
	local bottom = make("Frame", cover, { AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = Color3.new(0, 0, 0) })
	local function line(value: string, y: number, height: number, color: Color3, stroke: number): TextLabel
		local label = make("TextLabel", cover, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.86, height),
			BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, Text = value, ZIndex = 3,
		})
		make("UIStroke", label, { Thickness = stroke, Color = DARK })
		return label
	end
	local big = line("BUILD COMPLETE!", 0.2, 0.15, GOLD, 5)
	local bigScale = make("UIScale", big, { Scale = 0 })
	local rows = {}
	for i, value in lines do
		rows[i] = line(value, if i == 1 then 0.31 else 0.74 + i * 0.05, if i == 1 then 0.065 else 0.042, Color3.new(1, 1, 1), 3)
	end
	local input = UserInputService.PreferredInput
	local skip = line(if input == Enum.PreferredInput.Touch then "TAP TO SKIP" elseif input == Enum.PreferredInput.Gamepad then "PRESS A TO SKIP" else "CLICK TO SKIP", 0.955, 0.032, Color3.fromRGB(210, 205, 200), 0)
	local confetti = {}
	for i = 1, if calm then 0 else 46 do
		confetti[i] = {
			frame = make("Frame", cover, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.012, 0.02), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = CONFETTI[i % #CONFETTI + 1], ZIndex = 2 }),
			x = math.random(), wait = math.random() * 1.6, speed = 0.3 + math.random() * 0.3, spin = (math.random() - 0.5) * 700, sway = math.random() * 6,
		}
	end

	local self = {}
	local center, radius, floor = Oblet.measure(site)
	local replay: any = nil
	if not calm then
		local ok, made = pcall(newReplay, site, center.Y)
		if ok then
			replay = made
		else
			warn("Oblet:", made)
		end
	end
	local READY = if replay then replay.done else 0 -- odteď stavba stojí a začíná oslava
	local rockets = {}
	for index = 1, if calm then 0 else 6 do
		local turn = index * 2.4
		local spot = make("Part", workspace, { Name = "ObletRaketa", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.2,
			Position = center + Vector3.new(math.cos(turn) * radius * 0.45, radius * 0.45 + (index * 5) % 7, math.sin(turn) * radius * 0.45) })
		rockets[index] = { time = READY + 0.4 + index * 0.4, done = false, spot = spot, stars = make("ParticleEmitter", spot, {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Enabled = false, Color = ColorSequence.new(Color3.new(1, 1, 1), CONFETTI[index % 4 + 1]),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.7), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(180, 180), Drag = 2.4, Acceleration = Vector3.new(0, -8, 0),
		}) }
	end
	local from = camera.CFrame
	local side = (from.Position - center) * Vector3.new(1, 0, 1)
	local angle = math.atan2(side.Z, side.X)
	local t, titleEnd, back = 0, READY + TITLE_TIME, nil :: number?
	local last = from
	local shown: { [BasePart]: number } = {} -- moje postava, v první osobě schovaná
	local show = if calm then nil else Dron.hideOthers(playerGui, { Oblet = true, KonecHud = true, TutorialHud = true, Prechod = true })
	local alive = true
	local link: RBXScriptConnection? = nil

	local function finish()
		if not alive then
			return
		end
		alive = false
		RunService:UnbindFromRenderStep("DronOblet")
		if link then
			link:Disconnect()
		end
		if replay then
			replay.destroy()
			replay = nil
		end
		for _, rocket in rockets do
			rocket.spot:Destroy()
		end
		if not calm then
			Dron.hideHands(false)
			for part, value in shown do
				part.LocalTransparencyModifier = value
			end
			camera.FieldOfView = player:GetAttribute("Fov") or 85
			camera.CameraType = Enum.CameraType.Custom
		end
		if show then
			show()
		end
		gui:Destroy()
	end
	-- fast = hned (hráč se přesouvá), jinak kamera doletí zpátky k hráči
	function self.stop(fast: boolean)
		if fast or calm then
			finish()
		elseif not back then
			back, titleEnd = 0, math.min(titleEnd, t)
		end
	end
	function self.titleDone(): boolean
		return not alive or t >= titleEnd
	end

	link = UserInputService.InputBegan:Connect(function(pressed)
		local kind = pressed.UserInputType
		if t > 0.8 and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or pressed.KeyCode == Enum.KeyCode.ButtonA) then
			titleEnd = math.min(titleEnd, t)
		end
	end)
	RunService:BindToRenderStep("DronOblet", Enum.RenderPriority.Last.Value, function(delta)
		delta = math.min(delta, 0.05)
		t += delta
		if not calm then
			camera.CameraType = Enum.CameraType.Scriptable
			Dron.hideHands(true)
			local character = player.Character
			if character and not back then
				for _, part in character:GetDescendants() do
					if part:IsA("BasePart") then
						if shown[part] == nil then
							shown[part] = part.LocalTransparencyModifier
						end
						part.LocalTransparencyModifier = 0
					end
				end
			end
			if replay then
				replay.update(t)
				if t >= replay.done or t >= titleEnd then -- poskládáno nebo přeskočeno, ukáže se zase pravá stavba
					replay.destroy()
					replay = nil
				end
			end
			local rise = math.clamp(t / (READY + TITLE_TIME), 0, 1)
			rise = rise * rise * (3 - 2 * rise)
			angle += delta * (if t < titleEnd then 0.5 else 0.13)
			local wide = radius * (1.12 - 0.12 * rise)
			local eye = center + Vector3.new(math.cos(angle) * wide, 0, math.sin(angle) * wide)
			eye = Vector3.new(eye.X, math.max(center.Y + radius * (0.28 + 0.34 * rise), floor), eye.Z)
			local orbit = CFrame.lookAt(eye, center)
			if t >= titleEnd then -- stavba výš, ať ji okno dole nezakrývá
				orbit *= CFrame.Angles(math.rad(-9 * math.clamp((t - titleEnd) / 0.8, 0, 1)), 0, 0)
			end
			local fov = player:GetAttribute("Fov") or 85
			if back then
				back += delta
				local k = math.clamp(back / FLY_BACK, 0, 1)
				camera.CFrame = last:Lerp(from, k * k * (3 - 2 * k))
				camera.FieldOfView = 62 + (fov - 62) * k
				if k >= 1 then
					finish()
					return
				end
			else
				local k = math.clamp(t / FLY_OUT, 0, 1)
				k = k * k * (3 - 2 * k)
				last = from:Lerp(orbit, k)
				camera.CFrame = last
				camera.FieldOfView = fov + (62 - fov) * k
			end
		end
		local leave = math.clamp((t - titleEnd) / 0.4, 0, 1)
		cover.GroupTransparency = leave
		cover.Visible = leave < 1
		local bars = math.clamp(t / 0.5, 0, 1) * (1 - leave)
		top.Visible, bottom.Visible = not calm, not calm
		top.Position, bottom.Position = UDim2.fromScale(0, 0.09 * (bars - 1)), UDim2.fromScale(0, 1 + 0.09 * (1 - bars))
		for _, rocket in rockets do
			if not rocket.done and t >= rocket.time then
				rocket.done = true
				rocket.stars:Emit(50)
			end
		end
		local after = t - READY -- čas oslavy
		local pop = math.clamp((after - (if READY > 0 then 0.1 else 0.7)) / 0.45, 0, 1)
		bigScale.Scale = math.max(0.001, 1 + 2.7 * (pop - 1) ^ 3 + 1.7 * (pop - 1) ^ 2)
		big.Visible = pop > 0
		for i, row in rows do
			local seen = math.clamp((after - 0.6 - i * 0.35) / 0.35, 0, 1)
			row.TextTransparency = 1 - seen;
			(row:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - seen
		end
		skip.Visible = t > 1.2
		for _, piece in confetti do
			local age = after - 0.2 - piece.wait
			piece.frame.Visible = age > 0
			piece.frame.Position = UDim2.fromScale(piece.x + math.sin(age * 2 + piece.sway) * 0.02, -0.04 + age * piece.speed)
			piece.frame.Rotation = age * piece.spin
		end
	end)
	return self
end

return Oblet
