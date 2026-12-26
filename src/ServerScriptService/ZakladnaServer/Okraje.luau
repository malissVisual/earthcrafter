-- Trávový lem kolem jam. Kostky terénu mají 4 study, takže kolem stěny vždycky zůstane prohlubeň (hlína musí ustoupit,
-- aby nelezla do místnosti). Lem ji zakryje rovnou trávou přesně ke stěně. Na kraji ho překryje opravdová tráva.
local Okraje = {}

local WIDTH = 8 -- tak daleko může být tráva propadlá (dvě kostky)
local OVER = 0.45 -- o kolik lem přesahuje nad jámu, ať mezi ním a stěnou není škvíra
local TOP, THICK = -0.04, 0.5
local GRASS = Color3.new(0.54, 0.72, 0.28) -- stejná jako tráva na pozemku (slot 30)

type Rect = { x1: number, z1: number, x2: number, z2: number }

local function rectOf(frame: CFrame, dig: any): Rect
	local a, b = frame:PointToObjectSpace(dig.frame * (dig.size / 2)), frame:PointToObjectSpace(dig.frame * (dig.size / -2))
	return { x1 = math.min(a.X, b.X), z1 = math.min(a.Z, b.Z), x2 = math.max(a.X, b.X), z2 = math.max(a.Z, b.Z) }
end

local function within(list: { Rect }, x: number, z: number, margin: number): boolean
	for _, rect in list do
		if x > rect.x1 - margin and x < rect.x2 + margin and z > rect.z1 - margin and z < rect.z2 + margin then
			return true
		end
	end
	return false
end

-- Je bod nad jámou dál než OVER od jejího kraje? Kvádry, které na sebe navazují, jsou jedna jáma.
local function open(holes: { Rect }, x: number, z: number): boolean
	for _, dx in { -OVER, 0, OVER } do
		for _, dz in { -OVER, 0, OVER } do
			if not within(holes, x + dx, z + dz, 0.001) then
				return false
			end
		end
	end
	return true
end

-- Půdorysy výkopů otevřených nahoru.
local function openings(frame: CFrame, digs: { any }): { Rect }
	local list = {}
	for _, dig in digs do
		if dig.frame.Y + dig.size.Y / 2 - frame.Y > -1 then
			table.insert(list, rectOf(frame, dig))
		end
	end
	return list
end

local function lines(rects: { Rect }, low: string, high: string): { number }
	local seen, list = {}, {}
	for _, rect in rects :: { any } do
		for _, value in { rect[low], rect[high], rect[low] - WIDTH, rect[high] + WIDTH, rect[low] + OVER, rect[high] - OVER, rect[low] - OVER, rect[high] + OVER } do
			value = math.round(value * 100) / 100
			if not seen[value] then
				seen[value] = true
				table.insert(list, value)
			end
		end
	end
	table.sort(list)
	return list
end

-- Přidá hranice kostek terénu, ať se dá lem uříznout na břehu.
local function voxelLines(list: { number }, zero: number)
	local low, high = list[1], list[#list]
	for value = math.ceil((low - zero) / 4) * 4 + zero, high, 4 do
		if not table.find(list, value) then
			table.insert(list, value)
		end
	end
	table.sort(list)
end

-- Obdélníky lemu: všechno do WIDTH od jam, co není samo jáma.
local function cover(around: { Rect }, holes: { Rect }, frame: CFrame, flat: (x: number, z: number) -> boolean): { Rect }
	local all = table.clone(around)
	table.move(holes, 1, #holes, #all + 1, all)
	local xs, zs = lines(all, "x1", "x2"), lines(all, "z1", "z2")
	local zero = frame:PointToObjectSpace(Vector3.zero)
	voxelLines(xs, zero.X)
	voxelLines(zs, zero.Z)
	local function onLand(x: number, z: number): boolean
		local at = frame * Vector3.new(x, 0, z)
		return flat(at.X, at.Z)
	end
	local result, last = {}, {} :: { [string]: Rect }
	for j = 1, #zs - 1 do
		local row, start = {} :: { [string]: Rect }, nil :: number?
		for i = 1, #xs do
			local x, z = if i < #xs then (xs[i] + xs[i + 1]) / 2 else 0, (zs[j] + zs[j + 1]) / 2
			local wanted = i < #xs and within(around, x, z, WIDTH) and not open(holes, x, z) and onLand(x, z)
			if wanted and not start then
				start = xs[i]
			elseif not wanted and start then
				-- stejný pruh jako v minulé řadě se jen prodlouží
				local key = start .. " " .. xs[i]
				local rect = last[key]
				if rect then
					rect.z2 = zs[j + 1]
				else
					rect = { x1 = start, z1 = zs[j], x2 = xs[i], z2 = zs[j + 1] }
					table.insert(result, rect)
				end
				row[key] = rect
				start = nil
			end
		end
		last = row
	end
	return result
end

-- done = výkopy stavby, které už jsou celé (kolem nich je lem), all = výkopy, nad kterými lem nesmí být: i rozdělané a sousedovy.
-- Mělký příkop lem nemá, má holý břeh: done se pro něj posílá prázdné.
-- flat(x, z) = je tam ve světě rovná zem?
function Okraje.update(model: Model, frame: CFrame, done: { any }, all: { any }, flat: (x: number, z: number) -> boolean)
	local old = model:FindFirstChild("Okraj")
	if old then
		old:Destroy()
	end
	local around = openings(frame, done)
	if #around == 0 then
		return
	end
	local holes = openings(frame, all)
	local folder = Instance.new("Folder")
	folder.Name = "Okraj"
	for _, rect in cover(around, holes, frame, flat) do
		local part = Instance.new("Part")
		part.Name = "Trava"
		part.Size = Vector3.new(rect.x2 - rect.x1, THICK, rect.z2 - rect.z1)
		part.CFrame = frame * CFrame.new((rect.x1 + rect.x2) / 2, TOP - THICK / 2, (rect.z1 + rect.z2) / 2)
		part.Color, part.Material = GRASS, Enum.Material.LeafyGrass
		part.Anchored, part.CanTouch, part.CastShadow = true, false, false
		part.Parent = folder
	end
	folder.Parent = model
end

return Okraje
