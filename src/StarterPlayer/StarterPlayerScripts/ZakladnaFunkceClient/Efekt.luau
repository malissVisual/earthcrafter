-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Efekty sbírání a používání staveb: třísky, létající suroviny, částice, zvuky a nápisy.
-- Když se nic nehraje, neběží žádný krok za snímek.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Suroviny = require(ReplicatedStorage:WaitForChild("Zakladna"):WaitForChild("Suroviny"))

local Efekt = {}
local make = Styl.make

-- Animace ------------------------------------------------------------------------------------
local anims: { (now: number, delta: number) -> boolean } = {} -- vrátí true, když skončila
local connection: RBXScriptConnection? = nil
function Efekt.animuj(step: (now: number, delta: number) -> boolean)
	table.insert(anims, step)
	if connection then
		return
	end
	connection = RunService.PreRender:Connect(function(delta)
		local now = os.clock()
		for index = #anims, 1, -1 do
			local ok, done = pcall(anims[index], now, delta)
			if not ok then
				warn("[ZakladnaFunkce] " .. tostring(done)) -- jedna rozbitá animace nesmí zastavit ostatní
			end
			if done or not ok then
				table.remove(anims, index)
			end
		end
		if #anims == 0 and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
end

-- Zvuky (Pro Sound Effects z Creator Store a soubory, které už hra používá) ------------------------
local SOUNDS = {
	sekera = "9120950231", sekera2 = "9120946512", kamen = "9116651251", hlina = "9114083260", listi = "9117414729",
	pad = "9120796401", cvak = "122966251252708", mince = "9113849583", voda = "9117946641", sploucha = "9119293555",
	postel = "9113384350", vrzani = "9120829478", sycet = "9120650311",
}
local output: AudioDeviceOutput? = nil
local voices: { [string]: { AudioPlayer } } = {}
local HEAR = 90
function Efekt.zvuk(name: string, volume: number, speed: number, position: Vector3?)
	if Stav.guiParent then
		return -- zkouška v editoru je tichá
	end
	if position then
		volume *= math.clamp(1 - (position - workspace.CurrentCamera.CFrame.Position).Magnitude / HEAR, 0, 1)
	end
	if volume < 0.02 then
		return
	end
	if not output then
		output = make("AudioDeviceOutput", SoundService, { Name = "ZakladnaFunkceZvuk" })
	end
	local list = voices[name]
	if not list then
		list = {}
		voices[name] = list
		for _ = 1, 3 do -- tři hlasy, ať se rychlé údery nepřerušují
			local audio = make("AudioPlayer", output, { Asset = "rbxassetid://" .. SOUNDS[name] })
			make("Wire", audio, { SourceInstance = audio, TargetInstance = output })
			table.insert(list, audio)
		end
	end
	local audio = table.remove(list, 1) :: AudioPlayer
	table.insert(list, audio)
	audio.Volume, audio.PlaybackSpeed, audio.TimePosition = volume, speed, 0
	audio:Play()
end
-- Tři rychlé tóny nahoru: něco se povedlo.
function Efekt.fanfara()
	for index, speed in { 1, 1.25, 1.6 } do
		task.delay((index - 1) * 0.12, Efekt.zvuk, "mince", 0.45, speed)
	end
end

-- Dílky ve vzduchu ------------------------------------------------------------------------------------
local MAX_PARTS = 70
local pool: { BasePart } = {}
local used = 0
local folder: Folder? = nil
-- Složka na věci, které má jen tenhle klient.
function Efekt.svet(): Folder
	if not folder then
		folder = make("Folder", workspace, { Name = "ZakladnaLetajici" })
	end
	return folder :: Folder
end
local function take(shape: Enum.PartType): Part?
	if used >= MAX_PARTS then
		return nil
	end
	used += 1
	local part = table.remove(pool) :: any
	if not part then
		part = make("Part", nil, { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic })
	end
	part.Shape = shape
	part.Parent = Efekt.svet()
	return part
end
local function give(part: BasePart)
	used -= 1
	part.Parent = nil
	table.insert(pool, part)
end
local function around(amount: number): number
	return (math.random() - 0.5) * 2 * amount
end

-- Třísky odletí od úderu a spadnou.
function Efekt.trisky(position: Vector3, away: Vector3, color: Color3, count: number, size: Vector3)
	for _ = 1, count do
		local part = take(Enum.PartType.Block)
		if not part then
			return
		end
		local full = size * (0.6 + math.random() * 0.7)
		local speed = away * (4 + math.random() * 7) + Vector3.new(around(6), 6 + math.random() * 9, around(6))
		local spin = Vector3.new(around(12), around(12), around(12))
		local born, life = os.clock(), 0.45 + math.random() * 0.3
		part.Color = color:Lerp(Color3.new(1, 1, 1), math.random() * 0.25)
		Efekt.animuj(function(now)
			local t = now - born
			if t >= life then
				give(part)
				return true
			end
			part.Size = full * (1 - (t / life) ^ 3)
			part.CFrame = CFrame.new(position + speed * t + Vector3.new(0, -26 * t * t, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
			return false
		end)
	end
end

-- Jak vypadá jeden kus suroviny, když letí k hráči.
local CYLINDER, BLOCK = Enum.PartType.Cylinder, Enum.PartType.Block
local LOOK = {
	bamboo = { CYLINDER, Vector3.new(2, 0.45, 0.45) }, wood = { CYLINDER, Vector3.new(1.6, 0.85, 0.85) }, leaves = { BLOCK, Vector3.new(1.5, 0.12, 0.6) },
	stone = { BLOCK, Vector3.new(0.9, 0.75, 0.8) }, clay = { Enum.PartType.Ball, Vector3.new(0.9, 0.9, 0.9) }, rope = { CYLINDER, Vector3.new(0.3, 1, 1) },
	brick = { BLOCK, Vector3.new(1.1, 0.5, 0.6) }, iron = { BLOCK, Vector3.new(0.75, 0.7, 0.7) }, coin = { CYLINDER, Vector3.new(0.14, 0.8, 0.8) },
}
Efekt.LOOK = LOOK
function Efekt.let(id: string, from: Vector3, goal: () -> Vector3, wait: number, arrived: (() -> ())?)
	local look = LOOK[id]
	local part = look and take(look[1])
	if not part then
		if arrived then
			task.delay(wait + 0.4, arrived)
		end
		return
	end
	part.Color = if id == "coin" then Styl.GOLD else Suroviny.LIST[id].color
	part.Size = Vector3.one * 0.05
	local start = from + Vector3.new(around(0.8), around(0.5), around(0.8))
	local control = start + Vector3.new(around(3), 3.5 + math.random() * 1.5, around(3))
	local spin = Vector3.new(around(8), around(8), around(8))
	local born, life = os.clock() + wait, 0.5 + math.random() * 0.12
	Efekt.animuj(function(now)
		local t = (now - born) / life
		if t < 0 then
			return false
		elseif t >= 1 then
			give(part)
			if arrived then
				arrived()
			end
			return true
		end
		local e = t * t * (3 - 2 * t)
		local finish = goal()
		part.Size = look[2] * math.min(1, t * 5) * (1 - 0.6 * t ^ 4)
		part.CFrame = CFrame.new(start:Lerp(control, e):Lerp(control:Lerp(finish, e), e)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		return false
	end)
end
-- Kam letí věci ke mně: do dolního kraje obrazovky.
function Efekt.uMe(): Vector3
	return (workspace.CurrentCamera.CFrame * CFrame.new(0.4, -1.8, -1.6)).Position
end
function Efekt.mince(from: Vector3, coins: number)
	local count = math.clamp(math.ceil(coins / 8), 3, 12)
	for index = 1, count do
		Efekt.let("coin", from, Efekt.uMe, index * 0.04, if index % 3 == 1 then function()
			Efekt.zvuk("mince", 0.3, 1 + index * 0.05)
		end else nil)
	end
end

-- Částice ------------------------------------------------------------------------------------------------
local CIRCLE = "rbxasset://textures/whiteCircle.png"
local KINDS: { [string]: { [string]: any } } = {
	prach = { Speed = NumberRange.new(3, 8), Drag = 3, Lifetime = NumberRange.new(0.4, 0.8), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.3, 1.2), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new(0.4, 1), Color = ColorSequence.new(Color3.fromRGB(222, 198, 160)) },
	listi = { Speed = NumberRange.new(4, 10), Drag = 2, Acceleration = Vector3.new(0, -9, 0), Lifetime = NumberRange.new(0.7, 1.4), Size = NumberSequence.new(0.42, 0.2), Squash = NumberSequence.new(0.8, -0.8), RotSpeed = NumberRange.new(-300, 300), Color = ColorSequence.new(Color3.fromRGB(96, 170, 66)), Texture = CIRCLE },
	zlato = { Speed = NumberRange.new(5, 13), Drag = 2, Acceleration = Vector3.new(0, 3, 0), Lifetime = NumberRange.new(0.6, 1.3), Size = NumberSequence.new(0.4, 0), LightEmission = 0.7, Color = ColorSequence.new(Color3.fromRGB(255, 214, 90)) },
	voda = { Speed = NumberRange.new(7, 14), Acceleration = Vector3.new(0, -34, 0), Lifetime = NumberRange.new(0.4, 0.8), Size = NumberSequence.new(0.45, 0.1), Transparency = NumberSequence.new(0.2, 0.8), Color = ColorSequence.new(Color3.fromRGB(160, 235, 240)), Texture = CIRCLE },
	para = { Speed = NumberRange.new(2, 4), Drag = 1, Acceleration = Vector3.new(0, 4, 0), Lifetime = NumberRange.new(0.9, 1.8), Size = NumberSequence.new(0.6, 2), Transparency = NumberSequence.new(0.55, 1), Color = ColorSequence.new(Color3.new(1, 1, 1)), Texture = "rbxasset://textures/particles/smoke_main.dds" },
}
local emitters: { [string]: { point: Attachment, emitter: ParticleEmitter } } = {}
function Efekt.castice(kind: string, position: Vector3, count: number)
	local item = emitters[kind]
	if not item then
		local point = make("Attachment", workspace.Terrain, { Name = "ZakladnaCastice_" .. kind })
		local emitter = make("ParticleEmitter", point, KINDS[kind])
		emitter.Rate, emitter.SpreadAngle = 0, Vector2.new(70, 70)
		item = { point = point, emitter = emitter }
		emitters[kind] = item
	end
	item.point.WorldPosition = position
	item.emitter:Emit(count)
end

-- Nápisy ----------------------------------------------------------------------------------------------------
local gui: any = nil
local gains: { [string]: { label: TextLabel, amount: number, at: number } } = {}
local nextLine = 0
function Efekt.start()
	gui = Stav.vrstva("ZakladnaFunkceText", 6)
end
function Efekt.vrstva(): any
	return gui
end

-- „+3 Bamboo“ vedle zaměřovače. Stejná surovina těsně po sobě se sčítá.
function Efekt.zisk(key: string, amount: number, name: string, color: Color3)
	local old = gains[key]
	if old and os.clock() - old.at < 0.8 then
		old.amount += amount
		old.label.Text = `+{old.amount} {name}`
		return
	end
	nextLine = (nextLine + 1) % 3
	local y = -30 + nextLine * 34
	local label = Styl.text(gui, UDim2.new(0.5, 110, 0.5, y), UDim2.fromOffset(240, 32), 28, color, `+{amount} {name}`, "l", 3)
	gains[key] = { label = label, amount = amount, at = os.clock() }
	Styl.tween(label, 1.1, Enum.EasingStyle.Quad, { Position = UDim2.new(0.5, 110, 0.5, y - 60) })
	Styl.tween(label, 0.4, Enum.EasingStyle.Quad, { TextTransparency = 1 }, nil, 0.75)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		Styl.tween(stroke, 0.4, Enum.EasingStyle.Quad, { Transparency = 1 }, nil, 0.75)
	end
	task.delay(1.2, label.Destroy, label)
end

-- Velké oznámení nahoře: nadpis a jedna věta.
local notice: any = nil
function Efekt.oznam(icon: string, title: string, info: string, color: Color3)
	if notice then
		notice:Destroy()
	end
	local frame = Styl.box(gui, UDim2.new(0.5, 0, 0, -90), UDim2.fromOffset(400, 70), Styl.CREAM, 3, 18)
	notice = frame
	frame.AnchorPoint = Vector2.new(0.5, 0)
	make("UIScale", frame, { Scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.62, 1) })
	local badge = Styl.box(frame, UDim2.fromOffset(9, 9), UDim2.fromOffset(52, 52), color, 0, 14)
	Styl.text(badge, UDim2.new(), UDim2.fromScale(1, 1), 34, Styl.WHITE, icon)
	Styl.text(frame, UDim2.fromOffset(74, 8), UDim2.new(1, -86, 0, 30), 25, Styl.DARK, title, "l")
	local small = Styl.text(frame, UDim2.fromOffset(74, 37), UDim2.new(1, -86, 0, 24), 18, Styl.BROWN, info, "l")
	small.TextScaled = true
	make("UITextSizeConstraint", small, { MaxTextSize = 18 })
	Styl.tween(frame, 0.35, Enum.EasingStyle.Back, { Position = UDim2.new(0.5, 0, 0, 78) })
	task.delay(3, function()
		if notice == frame then
			notice = nil
			Styl.tween(frame, 0.25, Enum.EasingStyle.Quad, { Position = UDim2.new(0.5, 0, 0, -90) })
			task.wait(0.3)
			frame:Destroy()
		end
	end)
end

-- Ztmavení obrazovky (spánek, cesta lodí). middle se zavolá ve tmě.
function Efekt.tma(words: string, seconds: number, middle: (() -> ())?)
	local cover = make("Frame", gui, { Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.fromRGB(16, 18, 38), BackgroundTransparency = 1, ZIndex = 50 })
	local label = Styl.text(cover, UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.2), 54, Styl.CREAM, words)
	label.TextTransparency, label.ZIndex = 1, 51
	Styl.tween(cover, 0.45, Enum.EasingStyle.Quad, { BackgroundTransparency = 0 })
	Styl.tween(label, 0.45, Enum.EasingStyle.Quad, { TextTransparency = 0 })
	task.delay(0.45 + seconds, function()
		if middle then
			middle()
		end
		Styl.tween(cover, 0.6, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
		Styl.tween(label, 0.3, Enum.EasingStyle.Quad, { TextTransparency = 1 })
		task.wait(0.65)
		cover:Destroy()
	end)
end

return Efekt
