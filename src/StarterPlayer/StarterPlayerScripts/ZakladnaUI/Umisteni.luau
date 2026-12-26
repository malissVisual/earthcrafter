-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Umístění stavby: průhledný výkres před hráčem jde za pohledem, zelená = tady to půjde, červená = nejde a proč.
-- Po dobu umisťování běží InputContext ZakladnaUmisteni (vyšší priorita a Sink), takže R nespustí kolo štěstí.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)
local Obrazek = require(script.Parent.Obrazek)

local Umisteni = {}
Umisteni.priKonci = nil :: ((placed: boolean) -> ())?

local GOOD, BAD = Color3.fromRGB(110, 235, 120), Color3.fromRGB(255, 80, 66)
local MAX_DISTANCE, PUSH_SPEED = 70, 24

local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("ZakladnaUmisteni")
local make, box, text, holder = Styl.make, Styl.box, Styl.text, Styl.holder
local gui, panel, panelScale, nameText, reasonText, touchButtons
local keyRow

type Aktivni = {
	plan: any, uid: string?, rot: number, x: number, z: number, push: number, ok: boolean, reason: string?,
	shown: CFrame, goal: CFrame, still: boolean, checked: number,
	folder: Instance, parts: { BasePart }, frames: { CFrame }, lines: { BasePart }, pieces: { [BasePart]: Color3 }, painted: boolean?, wire: any, job: any,
}
local now: Aktivni? = nil
local connection: RBXScriptConnection? = nil

-- Dílky se přidávají za běhu, stavba se před očima dokreslí.
local function put(state: Aktivni, part: BasePart, frame: CFrame)
	part.CFrame = state.shown * frame
	table.insert(state.parts, part)
	table.insert(state.frames, frame)
end

local function line(state: Aktivni, size: Vector3, frame: CFrame, transparency: number): BasePart
	local part = make("Part", state.folder, {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Size = size, Material = Enum.Material.Neon, Color = GOOD, Transparency = transparency,
	})
	put(state, part, frame)
	table.insert(state.lines, part)
	return part
end

local function drawFootprint(state: Aktivni)
	local x, z = state.plan.size.X, state.plan.size.Z
	line(state, Vector3.new(x, 0.1, z), CFrame.new(0, 0.12, 0), 0.8)
	for _, side in { -1, 1 } do
		line(state, Vector3.new(x + 0.4, 0.3, 0.4), CFrame.new(0, 0.2, side * z / 2), 0)
		line(state, Vector3.new(0.4, 0.3, z + 0.4), CFrame.new(side * x / 2, 0.2, 0), 0)
		-- šipka ukazuje předek stavby
		line(state, Vector3.new(0.5, 0.3, 2.6), CFrame.new(side * 0.8, 0.2, -z / 2 - 1.8) * CFrame.Angles(0, math.rad(side * 40), 0), 0)
	end
end

-- Hrany výkopu, vidět jsou i skrz zem.
local function drawDigs(state: Aktivni, record: any)
	for index = 1, #state.plan.stages do
		for _, space in record.stages[index].digs do
			local low, high = space.frame.Position - space.size / 2, space.frame.Position + space.size / 2
			if high.Y > -1 then -- na povrchu je jáma vidět jako tmavá plocha s okrajem
				local x, z, w, l = space.frame.X, space.frame.Z, space.size.X, space.size.Z
				local hole = line(state, Vector3.new(w, 0.1, l), CFrame.new(x, 0.22, z), 0.35)
				table.remove(state.lines)
				hole.Color, hole.Material = Color3.fromRGB(92, 52, 34), Enum.Material.SmoothPlastic
				for _, side in { -1, 1 } do
					line(state, Vector3.new(w, 0.2, 0.25), CFrame.new(x, 0.24, z + side * l / 2), 0)
					line(state, Vector3.new(0.25, 0.2, l), CFrame.new(x + side * w / 2, 0.24, z), 0)
				end
				state.painted = nil
			end
			local function corner(i: number): Vector3
				return Vector3.new(if i % 2 == 0 then low.X else high.X, if i // 2 % 2 == 0 then low.Y else high.Y, if i // 4 == 0 then low.Z else high.Z)
			end
			for _, edge in { { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } } do
				state.wire:AddLine(corner(edge[1]), corner(edge[2]))
			end
		end
	end
end

-- Celá stavba zezelená nebo zčervená, vlastní barvy dílků zůstanou jen znát.
local function tint(state: Aktivni, part: BasePart, color: Color3)
	part.Color = color:Lerp(if state.ok then GOOD else BAD, 0.62)
end

local function buildPieces(state: Aktivni, level: number)
	state.job = Obrazek.fronta(function(job)
		local record = Obrazek.zaznam(state.plan)
		drawDigs(state, record)
		for index = 1, #state.plan.stages + level do
			for _, piece in record.stages[index].pieces do
				if not Obrazek.dal(job) then
					return
				end
				for _, part in Obrazek.casti(piece) do
					local frame = part.CFrame
					local color = part.Color:Lerp(Color3.fromRGB(190, 235, 255), 0.35)
					state.pieces[part] = color
					tint(state, part, color)
					part.Material = Enum.Material.SmoothPlastic
					part.Transparency = 0.35
					put(state, part, frame)
					part.Parent = state.folder
				end
			end
		end
	end, true)
end

-- Kam se hráč dívá na zemi pozemku, od nejbližšího rozumného místa po MAX_DISTANCE. Dál a blíž = push.
local function wanted(state: Aktivni, plot: any, Pravidla: any): (number, number)
	local camera = workspace.CurrentCamera.CFrame
	local ground = Pravidla.ground(plot)
	local flat = camera.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.05 then
		flat = camera.UpVector * Vector3.new(1, 0, 1)
	end
	local near = math.max(state.plan.size.X, state.plan.size.Z) / 2 + 4
	local distance = MAX_DISTANCE
	if camera.LookVector.Y < -0.02 then
		distance = (ground.Y - camera.Y) / camera.LookVector.Y * (camera.LookVector * Vector3.new(1, 0, 1)).Magnitude
	end
	distance = math.clamp(math.clamp(distance, near, near + 26) + state.push, 0, MAX_DISTANCE)
	local point = ground:PointToObjectSpace(camera.Position + flat.Unit * distance)
	return point.X, point.Z
end

local function paint(state: Aktivni)
	local color = if state.ok then GOOD else BAD
	if state.painted ~= state.ok then
		state.painted = state.ok
		for _, part in state.lines do
			part.Color = color
		end
		for part, own in state.pieces do
			tint(state, part, own)
		end
		state.wire.Color3 = color
	end
	reasonText.Text = if state.ok then "LOOKS GOOD!" else (state.reason or "You can't build here")
	reasonText.TextColor3 = if state.ok then GOOD else Color3.fromRGB(255, 130, 110)
	touchButtons.place.BackgroundColor3 = if state.ok then Styl.GREEN else Styl.GREY
end

local function update(delta: number)
	local state, plot = now, Stav.pozemek()
	if not state or not plot then
		Umisteni.konec(false)
		return
	end
	local Pravidla = Stav.modul("Pravidla")
	local push = (if context.Dal:GetState() then 1 else 0) - (if context.Bliz:GetState() then 1 else 0)
	state.push = math.clamp(state.push + push * PUSH_SPEED * delta, -30, 45)
	local wx, wz = wanted(state, plot, Pravidla)
	local x, z = Pravidla.snap(plot, state.plan, wx, wz, state.rot)
	local goal = Pravidla.frameOf(plot, x, z, state.rot)
	local moved = goal ~= state.goal
	if moved or os.clock() - state.checked > 0.3 then -- mohl mezitím stavět i někdo jiný
		state.checked = os.clock()
		state.x, state.z, state.goal = x, z, goal
		state.ok, state.reason = Pravidla.canPlace(plot, state.plan, x, z, state.rot, state.uid)
		paint(state)
		if moved then
			state.still = false
			Styl.zvuk("tap", 0.12, 1.5)
		end
	end
	if not state.still then
		state.shown = state.shown:Lerp(state.goal, 1 - math.exp(-20 * delta))
		if (state.shown.Position - state.goal.Position).Magnitude < 0.02 and state.shown.LookVector:Dot(state.goal.LookVector) > 0.99999 then
			state.shown, state.still = state.goal, true
		end
		local target = table.create(#state.parts)
		for index, frame in state.frames do
			target[index] = state.shown * frame
		end
		workspace:BulkMoveTo(state.parts, target, Enum.BulkMoveMode.FireCFrameChanged)
		state.wire.CFrame = state.shown
	end
end
Umisteni.krok = update

function Umisteni.otoc(by: number)
	if now then
		now.rot = (now.rot + by) % 4
		Styl.zvuk("tap", 0.35, 0.9)
	end
end

function Umisteni.aktivni(): any
	return now
end

-- uid = přesouvá se hotová stavba.
function Umisteni.zacni(plan: any, uid: string?, level: number?)
	Umisteni.konec(false)
	local plot = Stav.pozemek()
	if not plot then
		return false
	end
	local Pravidla = Stav.modul("Pravidla")
	-- předek stavby se na začátku dívá na hráče
	local back, rot, best = -workspace.CurrentCamera.CFrame.LookVector, 0, -2
	for turn = 0, 3 do
		local fit = Pravidla.frameOf(plot, 0, 0, turn).LookVector:Dot(back)
		if fit > best then
			rot, best = turn, fit
		end
	end
	local folder = make("Model", workspace, { Name = "ZakladnaVykres" })
	local wire = make("WireframeHandleAdornment", folder, { Adornee = workspace.Terrain, AlwaysOnTop = true, ZIndex = 1, Thickness = 3, Transparency = 0.25 })
	local state: Aktivni = {
		plan = plan, uid = uid, rot = rot, x = 0, z = 0, push = 0, ok = false, reason = nil,
		shown = CFrame.new(), goal = CFrame.new(), still = false, checked = 0,
		folder = folder, parts = {}, frames = {}, lines = {}, pieces = {}, painted = nil, wire = wire, job = nil,
	}
	local wx, wz = wanted(state, plot, Pravidla)
	local x, z = Pravidla.snap(plot, plan, wx, wz, rot)
	state.shown = Pravidla.frameOf(plot, x, z, rot)
	now = state
	drawFootprint(state)
	buildPieces(state, level or 0)
	nameText.Text = (if uid then "MOVE: " else "") .. plan.name:upper()
	panel.Visible = true
	touchButtons.frame.Visible = Stav.vstup() == "touch"
	keyRow.Visible = Stav.vstup() ~= "touch"
	context.Enabled = true
	connection = RunService.PreRender:Connect(update)
	return true
end

function Umisteni.konec(placed: boolean)
	local state = now
	if not state then
		return
	end
	now = nil
	if connection then
		connection:Disconnect()
		connection = nil
	end
	context.Enabled = false
	if state.job then
		state.job.stop = true
	end
	state.folder:Destroy()
	panel.Visible = false
	touchButtons.frame.Visible = false
	if Umisteni.priKonci then
		Umisteni.priKonci(placed)
	end
end

local function confirm()
	local state = now
	if not state then
		return
	end
	if not state.ok then
		Styl.zvuk("tap", 0.5, 0.6)
		reasonText.Rotation = 3
		Styl.tween(reasonText, 0.4, Enum.EasingStyle.Elastic, { Rotation = 0 })
		return
	end
	if state.uid then
		Stav.posli("move", state.uid, state.x, state.z, state.rot)
	else
		Stav.posli("place", state.plan.id, state.x, state.z, state.rot)
	end
	Styl.zvuk("click", 0.6, 0.8)
	Umisteni.konec(true)
end

local function resize()
	panelScale.Scale = math.clamp(gui.AbsoluteSize.Y / 700, 0.7, 1.1)
	-- na dotyku jsou dole tlačítka, název a důvod jdou nahoru pod peníze
	local touch = Stav.vstup() == "touch"
	panel.AnchorPoint = Vector2.new(0.5, if touch then 0 else 1)
	panel.Position = if touch then UDim2.new(0.5, 0, 0, 54) else UDim2.new(0.5, 0, 1, -18)
end

function Umisteni.start()
	gui = Stav.vrstva("ZakladnaUmisteniHud", 4)
	panel = holder(gui, UDim2.new(0.5, 0, 1, -18), UDim2.fromOffset(760, 118))
	panel.AnchorPoint, panel.Visible = Vector2.new(0.5, 1), false
	panelScale = make("UIScale", panel, {})
	nameText = text(panel, UDim2.new(), UDim2.new(1, 0, 0, 34), 30, Styl.WHITE, "", nil, 3)
	reasonText = text(panel, UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 30), 24, GOOD, "", nil, 3)
	keyRow = holder(panel, UDim2.fromOffset(0, 72), UDim2.new(1, 0, 0, 42))
	Styl.rada(keyRow, 8)
	for order, item in { { "Polozit", "PLACE" }, { "Otocit", "ROTATE" }, { "Dal", "FARTHER" }, { "Bliz", "CLOSER" }, { "Zrusit", "CANCEL" } } do
		local pill = box(keyRow, UDim2.new(), UDim2.fromOffset(0, 40), Styl.CREAM, 3, 12)
		pill.AutomaticSize, pill.LayoutOrder = Enum.AutomaticSize.X, order
		Styl.okraj(pill, 8, 0)
		Styl.rada(pill, 6)
		Styl.klavesa(pill, UDim2.new(), context:WaitForChild(item[1])).BackgroundColor3 = Styl.ORANGE
		local label = text(pill, UDim2.new(), UDim2.fromOffset(0, 40), 17, Styl.DARK, item[2])
		label.AutomaticSize, label.LayoutOrder = Enum.AutomaticSize.X, 2
	end

	-- velká tlačítka na mobilu
	local frame = holder(gui, UDim2.fromScale(1, 1), UDim2.fromOffset(330, 230))
	frame.AnchorPoint, frame.Visible = Vector2.new(1, 1), false
	touchButtons = { frame = frame }
	local function touch(name: string, action: string, x: number, y: number, size: number, color: Color3, label: string, textSize: number)
		local button = Styl.button(frame, UDim2.fromOffset(x, y), UDim2.fromOffset(size, size), color, textSize, label, nil)
		button:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		context:WaitForChild(action):WaitForChild("Dotyk").UIButton = button
		touchButtons[name] = button
	end
	touch("place", "Polozit", 100, 98, 92, Styl.GREEN, "PLACE", 20)
	touch("rotate", "Otocit", 206, 62, 66, Styl.ORANGE, "TURN", 17)
	touch("cancel", "Zrusit", 18, 130, 62, Styl.RED, "X", 28)
	touch("far", "Dal", 60, 30, 56, Styl.CREAM, "FAR", 16)
	touch("near", "Bliz", 130, 20, 56, Styl.CREAM, "NEAR", 15)

	context.Polozit.Pressed:Connect(confirm)
	context.Otocit.Pressed:Connect(function()
		Umisteni.otoc(1)
	end)
	context.Kolecko.StateChanged:Connect(function(value)
		if value ~= 0 then
			Umisteni.otoc(if value > 0 then 1 else -1)
		end
	end)
	context.Zrusit.Pressed:Connect(function()
		Umisteni.konec(false)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Stav.priZmeneVstupu(resize)
	resize()
end

return Umisteni
