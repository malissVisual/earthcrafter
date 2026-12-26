-- Jedna stavba na základně: vznik, práce po fázích, výkopy, dokončení, přesun, odebrání a zabalení k uložení.
-- Pravidla (kdo smí, kolik to stojí) hlídá Jadro.
local Okraje = require(script.Parent.Okraje)

local Stavby = {}

local DIG_SHARE = 0.6 -- fáze s výkopem: nejdřív se kope, dílky se odkrývají až ve zbytku práce
local BATCH = 40 -- kolik dílků najednou při načítání

local function folder(name: string, parent: Instance): Folder
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

-- Kolíky s provazem kolem rozestavěné stavby.
local function outline(building: any)
	local model = Instance.new("Model")
	model.Name = "Obrys"
	local x, z = building.plan.size.X / 2 - 0.2, building.plan.size.Z / 2 - 0.2
	local function part(size: Vector3, at: Vector3, color: Color3)
		local new = Instance.new("Part")
		new.Size, new.CFrame, new.Color = size, building.frame * CFrame.new(at), color
		new.Material = Enum.Material.SmoothPlastic
		new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = true, false, false, false, false
		new.Parent = model
	end
	local wood, rope = Color3.fromRGB(150, 98, 54), Color3.fromRGB(232, 206, 164)
	for _, side in { -1, 1 } do
		part(Vector3.new(0.4, 1.5, 0.4), Vector3.new(x * side, 0.75, -z), wood)
		part(Vector3.new(0.4, 1.5, 0.4), Vector3.new(x * side, 0.75, z), wood)
		part(Vector3.new(x * 2, 0.14, 0.14), Vector3.new(0, 1.1, z * side), rope)
		part(Vector3.new(0.14, 0.14, z * 2), Vector3.new(x * side, 1.1, 0), rope)
	end
	model.Parent = building.model
end

-- Chybějící místa na používání. Místa z dřívějška zůstávají, vylepšení jen přidá další.
local function addUses(building: any, uses: { any })
	local places = building.model.Mista
	for index = #places:GetChildren() + 1, #uses do
		local part = Instance.new("Part")
		part.Name = "Misto" .. index
		part.Size, part.CFrame, part.Transparency = Vector3.new(2, 2, 2), uses[index].frame, 1
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part:SetAttribute("Druh", uses[index].kind)
		part.Parent = places
	end
end

local function reveal(building: any, index: number, stage: any, from: number, to: number)
	for i = from, to do
		local piece = stage.pieces[i]
		piece:SetAttribute("Faze", index)
		piece:SetAttribute("Index", i)
		piece.Parent = building.model.Dilky
	end
end

-- Vyrobí dílky plánu a nechá si jen fáze od čísla from.
local function make(core: any, building: any, level: number, from: number): any
	local made = core.Stavitel.make(building.plan, building.frame, level)
	for index, stage in made.stages do
		if index < from then
			for _, piece in stage.pieces do
				piece:Destroy()
			end
			made.stages[index] = nil
		end
	end
	return made
end

local function writeWork(core: any, building: any)
	local model = building.model
	local sum = 0
	for _, id in core.Suroviny.ORDER do
		local count = building.have[id]
		sum += count or 0
		model:SetAttribute("H_" .. id, count)
	end
	building.count = sum
	model:SetAttribute("Hotovo", sum)
	model:SetAttribute("Faze", building.active or #building.plan.stages + building.level)
end

local function open(core: any, building: any, index: number, have: { [string]: number }?)
	building.active = index
	building.have = have or {}
	building.stage = building.stages[index]
	building.total = core.Katalog.work(core.Pravidla.stage(building.plan, index).need)
	building.cells = building.plot.teren:cells(building.uid, building.stage.digs, building.frame, building.ditch)
	building.dug, building.shown = 0, 0
	writeWork(core, building)
end

-- Lem jam stavby a sousedů, kteří jsou tak blízko, že by jim do něj zasahovala jáma (nebo naopak).
local function edges(core: any, building: any)
	local near = {}
	for _, other in core.buildings do
		if other.plot == building.plot and (#other.digs > 0 or other.digging) then
			local at = building.frame:PointToObjectSpace(other.frame.Position)
			local reach = (building.plan.size + other.plan.size) / 2
			if other == building or math.max(math.abs(at.X), math.abs(at.Z)) < math.max(reach.X, reach.Z, (building.plan.size.X + other.plan.size.Z) / 2, (building.plan.size.Z + other.plan.size.X) / 2) + 10 then
				table.insert(near, other)
			end
		end
	end
	local all = {}
	for _, other in near do
		table.move(other.digs, 1, #other.digs, #all + 1, all)
		if other.digging then
			table.move(other.digging, 1, #other.digging, #all + 1, all)
		end
	end
	for _, other in near do
		Okraje.update(other.model, other.frame, if other.ditch then {} else other.digs, all, function(x, z)
			return building.plot.teren:flat(x, z)
		end)
	end
end

-- Výkopy fáze: started = začíná se kopat (lem nad jámou zmizí), jinak je vykopáno (kolem jámy vznikne lem).
local function edge(core: any, building: any, digs: { any }, started: boolean)
	if #digs == 0 then
		return
	end
	if started then
		building.digging = digs
	else
		building.digging = nil
		table.move(digs, 1, #digs, #building.digs + 1, building.digs)
	end
	edges(core, building)
end

-- Ukáže z rozdělané fáze tolik, kolik odpovídá hotové práci. Vrátí čísla nových dílků a místa, kde se právě kopalo.
local function show(core: any, building: any): ({ number }, { Vector3 })
	local stage, cells = building.stage, building.cells
	local share = if building.total > 0 then math.min(1, building.count / building.total) else 1
	local digShare, pieceShare = share, share
	if #cells > 0 and #stage.pieces > 0 then
		digShare = math.min(1, share / DIG_SHARE)
		pieceShare = math.max(0, (share - DIG_SHARE) / (1 - DIG_SHARE))
	end
	local points, fresh = {}, {}
	local toDig = math.ceil(#cells * digShare - 0.001)
	if toDig > building.dug then
		if building.dug == 0 and toDig < #cells then
			edge(core, building, stage.digs, true)
		end
		for i = building.dug + 1, toDig do
			table.insert(fresh, cells[i])
			table.insert(points, building.plot.teren.center(cells[i]))
		end
		building.plot.teren:dig(building.uid, fresh, stage.digs, building.ditch)
		building.dug = toDig
		if toDig == #cells then
			edge(core, building, stage.digs, false)
		end
	end
	local indexes = {}
	local toShow = math.ceil(#stage.pieces * pieceShare - 0.001)
	for i = building.shown + 1, toShow do
		table.insert(indexes, i)
	end
	reveal(building, building.active, stage, building.shown + 1, toShow)
	building.shown = math.max(building.shown, toShow)
	return indexes, points
end

-- Hotová fáze: voda a posun dál. Vrátí "stage", nebo "done".
local function advance(core: any, building: any): string
	local index, base = building.active, #building.plan.stages
	building.plot.teren:fill(building.uid, building.stage.waters)
	building.stages[index] = nil
	if index < base then
		open(core, building, index + 1)
		if building.total == 0 then
			show(core, building)
			return advance(core, building)
		end
		return "stage"
	end
	if index > base then
		building.level += 1
	end
	building.done = true
	building.active, building.stage, building.have = nil, nil, {}
	local model = building.model
	model:SetAttribute("Uroven", building.level)
	writeWork(core, building)
	addUses(building, building.uses)
	local rope = model:FindFirstChild("Obrys")
	if rope then
		rope:Destroy()
	end
	model:SetAttribute("Dokonceno", true)
	return "done"
end

-- Uložený zápis -> tabulka, které se dá věřit. nil = nedává smysl.
function Stavby.read(core: any, raw: any): any
	local plan = typeof(raw) == "table" and core.Katalog.LIST[raw.p]
	if not plan then
		return nil
	end
	local function whole(value: any, low: number, high: number, default: number): number
		if typeof(value) ~= "number" or value ~= value then
			return default
		end
		return math.clamp(math.floor(value), low, high)
	end
	if typeof(raw.x) ~= "number" or typeof(raw.z) ~= "number" or raw.x ~= raw.x or raw.z ~= raw.z or math.abs(raw.x) > 1000 or math.abs(raw.z) > 1000 then
		return nil
	end
	local base = #plan.stages
	local entry = { plan = plan, x = raw.x, z = raw.z, rot = whole(raw.r, 0, 3, 0), level = whole(raw.l, 0, #plan.upgrades, 0), have = {}, active = nil :: number? }
	entry.done = raw.f == 1 or raw.f == true
	local stage = whole(raw.s, 0, 1000, 0)
	if not entry.done then
		entry.level = 0
		entry.active = math.clamp(stage, 1, base)
	elseif stage > 0 and entry.level < #plan.upgrades then
		entry.active = base + entry.level + 1
	end
	if entry.active and typeof(raw.h) == "table" then
		for id, need in core.Pravidla.stage(plan, entry.active).need do
			entry.have[id] = whole(raw.h[id], 0, need, 0)
		end
	end
	entry.data = if typeof(raw.d) == "table" then raw.d else {}
	entry.uid = if typeof(raw.u) == "string" and #raw.u < 40 then raw.u else nil
	return entry
end

function Stavby.pack(building: any): any
	local have = {}
	for id, count in building.have do
		if count > 0 then
			have[id] = count
		end
	end
	return {
		u = building.uid,
		p = building.plan.id,
		x = building.x,
		z = building.z,
		r = building.rot,
		s = building.active or 0,
		h = if next(have) then have else nil,
		l = building.level,
		f = if building.done then 1 else 0,
		d = if next(building.data) then building.data else nil,
	}
end

local function place(core: any, building: any)
	building.frame = core.Pravidla.frameOf(building.plot.model, building.x, building.z, building.rot)
	local model = building.model
	model.WorldPivot = building.frame
	model:SetAttribute("Frame", building.frame)
	model:SetAttribute("X", building.x)
	model:SetAttribute("Z", building.z)
	model:SetAttribute("Rot", building.rot)
end

-- Postaví stavbu podle zápisu (nová má active = 1). pause = mezi dávkami dílků se čeká, ať se hra neseká.
-- Vrací stavbu. Když je plán vadný, spadne, a volající to chytá.
function Stavby.build(core: any, plot: any, owner: any, uid: string, entry: any, pause: (() -> ())?): any
	local plan = entry.plan
	local building = {
		uid = uid,
		plot = plot,
		owner = owner,
		plan = plan,
		x = entry.x,
		z = entry.z,
		rot = entry.rot,
		level = entry.level,
		done = entry.done,
		have = {},
		data = entry.data,
		ready = false,
		stages = {},
		digs = {}, -- hotové výkopy, kvůli lemu
		ditch = core.Pravidla.isDitch(plan),
	} :: any
	local model = Instance.new("Model")
	model.Name = uid
	building.model = model
	folder("Dilky", model)
	folder("Mista", model)
	model:SetAttribute("Plan", plan.id)
	model:SetAttribute("Majitel", owner.UserId)
	model:SetAttribute("Rozmer", plan.size)
	model:SetAttribute("Vykop", #core.Pravidla.spaces(plan).digs > 0)
	model:SetAttribute("Uroven", entry.level)
	model:SetAttribute("Dokonceno", entry.done)
	place(core, building)

	local base = #plan.stages
	local finished = if entry.done then base + entry.level else entry.active - 1
	local made = make(core, building, entry.level, 1)
	building.uses = made.uses
	building.stages = made.stages
	if entry.active and entry.active > base then
		-- rozdělané vylepšení se bere z plánu o úroveň výš
		local extra = make(core, building, entry.level + 1, entry.active)
		building.stages[entry.active] = extra.stages[entry.active]
		if entry.done then
			addUses(building, made.uses)
		end
		building.uses = extra.uses
	elseif entry.done then
		addUses(building, made.uses)
	end
	building.active = entry.active -- ať to jde zabalit i uprostřed stavění
	building.have = entry.have
	core.buildings[uid] = building
	writeWork(core, building)
	if not entry.done then
		outline(building)
	end
	model.Parent = plot.folder

	local batch = 0
	for index = 1, finished do
		local stage = building.stages[index]
		plot.teren:dig(uid, plot.teren:cells(uid, stage.digs, building.frame, building.ditch), stage.digs, building.ditch)
		edge(core, building, stage.digs, false)
		for i = 1, #stage.pieces do
			reveal(building, index, stage, i, i)
			batch += 1
			if pause and batch >= BATCH then
				batch = 0
				pause()
				if building.gone then
					return building
				end
			end
		end
		plot.teren:fill(uid, stage.waters)
		building.stages[index] = nil
	end
	if entry.active then
		open(core, building, entry.active, entry.have)
		show(core, building)
		if building.count >= building.total then
			advance(core, building)
		end
	end
	building.ready = true
	return building
end

-- Jedna jednotka práce. Vrátí číslo fáze, čísla nových dílků, místa výkopu a výsledek (nil, "stage", "done").
function Stavby.work(core: any, building: any, id: string): (number, { number }, { Vector3 }, string?)
	building.have[id] = (building.have[id] or 0) + 1
	writeWork(core, building)
	local index = building.active
	local pieces, points = show(core, building)
	local result = if building.count >= building.total then advance(core, building) else nil
	return index, pieces, points, result
end

-- Další vylepšení se stane rozdělanou fází.
function Stavby.upgrade(core: any, building: any): string?
	local index = #building.plan.stages + building.level + 1
	local made = make(core, building, building.level + 1, index)
	building.stages[index] = made.stages[index]
	building.uses = made.uses
	open(core, building, index)
	if building.total == 0 then
		show(core, building)
		return advance(core, building)
	end
	return nil
end

-- Přesune hotové i zatím skryté dílky.
function Stavby.move(core: any, building: any, x: number, z: number, rot: number)
	local before = building.frame
	building.x, building.z, building.rot = x, z, rot
	place(core, building)
	local delta = building.frame * before:Inverse()
	local moved: { [Instance]: boolean } = {}
	local function shift(piece: Instance)
		if not moved[piece] then
			moved[piece] = true
			local pv = piece :: PVInstance
			pv:PivotTo(delta * pv:GetPivot())
		end
	end
	for _, name in { "Dilky", "Mista", "Obrys" } do
		local group = building.model:FindFirstChild(name)
		for _, piece in if group then group:GetChildren() else {} do
			shift(piece)
		end
	end
	for _, stage in building.stages do
		for _, piece in stage.pieces do
			shift(piece)
		end
	end
	for _, use in building.uses do
		use.frame = delta * use.frame
	end
end

-- Zmizí ze světa a terén se uzdraví. Kdo je zrovna v podzemí, dostane se nahoru.
function Stavby.destroy(core: any, building: any)
	building.gone = true
	core.buildings[building.uid] = nil
	building.plot.teren:heal(building.uid)
	if #building.digs > 0 or building.digging then
		building.digs, building.digging = {}, nil
		edges(core, building)
	end
	local size = building.plan.size
	for _, player in core.env.players() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local at = root and building.frame:PointToObjectSpace(root.Position)
		if at and at.Y < 2 and at.Y > -20 and math.abs(at.X) < size.X / 2 + 2 and math.abs(at.Z) < size.Z / 2 + 2 then
			character:PivotTo(building.frame * CFrame.new(at.X, 5, at.Z) * (building.frame.Rotation:Inverse() * root.CFrame.Rotation))
		end
	end
	for _, stage in building.stages do
		for _, piece in stage.pieces do
			piece:Destroy()
		end
	end
	building.model:Destroy()
end

-- Všechny suroviny, které ve stavbě jsou.
function Stavby.used(core: any, building: any): { [string]: number }
	local sum = {}
	local function add(need: { [string]: number })
		for id, count in need do
			sum[id] = (sum[id] or 0) + count
		end
	end
	local finished = if building.done then #building.plan.stages + building.level else building.active - 1
	for index = 1, finished do
		add(core.Pravidla.stage(building.plan, index).need)
	end
	add(building.have)
	return sum
end

return Stavby
