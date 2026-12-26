-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Velké stavby do normálních kol: bere plánky z ReplicatedStorage.Zakladna.Plany a přidává je do Stavby (vybírají se v kruhu).
-- DATA jsou spočítaná z plánků: s = zmenšení, x z rot = posun a otočení, digs = { x0, z0, x1, z1, hloubka }, waters = { x0, z0, x1, z1, dno, hladina }.
-- Střed jámy je 0,0, povrch y = 0, stejně jako ve Stavby. slab = z čeho jsou základy u staveb, které stojí na zemi.
local Plany = {}

--@DATA@

-- Dílek stavebnice -> materiál, který hráč nosí. Co tu není, je "vybava".
local KIT = {}
for material, ids in {
	bambus = "bamboo_pole bamboo_beam bamboo_wall bamboo_wall_window bamboo_lattice bamboo_railing rope_railing bamboo_roof bamboo_ladder water_chute fishing_rod",
	drevo = "log_post log_beam totem",
	prkna = "plank_floor plank_stairs bamboo_door boat water_wheel",
	kamen = "stone_block stone_wall stone_tile stone_stairs stone_pillar stone_arch boulder pool_edge statue",
	kachle = "pool_tile",
	hlina = "clay_wall clay_edge furnace",
	slama = "thatch thatch_ridge thatch_corner",
	drny = "turf_roof grass_edge",
	rostliny = "palm_leaf leaf_funnel palm bush fern flower vine crop_corn crop_pumpkin crop_carrot",
} do
	for id in ids:gmatch("%S+") do
		KIT[id] = material
	end
end
-- U palmy se obrys ukazuje jen kolem kmene, koruna by zakryla půlku stavby.
local THIN = { palm = Vector3.new(0.2, 1, 0.2) }
-- Kopání je v téhle hře zvlášť, proto se některé části plánku jmenují jinak.
local RENAME = {
	["Dig the Entrance"] = "Entrance Walls", ["Dig the Room"] = "Room Walls", ["Dig the Pond"] = "Pond Walls", ["Dig the Stream"] = "Stream Walls",
	["Dig the Courtyard"] = "Courtyard Walls", ["Dig Deeper"] = "Lower Walls", ["Dig the Hall"] = "Hall Walls",
	["Dig the First Level"] = "Upper Level Walls", ["Dig the Second Level"] = "Lower Level Walls", ["Dig the Pool"] = "Pool Walls",
	["Dig the First Step"] = "Temple Walls", ["Dig the Second Step"] = "Inner Walls", ["Dig the Holy Pit"] = "Holy Pit Walls",
	["Dig the Big Pool"] = "Pool Walls", ["Dig the Upper Floor"] = "Upper Floor Walls", ["Dig the Lower Floor"] = "Lower Floor Walls",
	["Dig the Lagoon"] = "Lagoon Walls", ["Let the Water In"] = "Stream Details", ["Fill the Pool"] = "Pool Details",
	["Fill It Up"] = "Pool Details", ["Water and Torches"] = "Palms and Torches",
}
local GROUP = 8 -- tolik dílků má společný obrys

local STAR_COLORS = { Color3.fromRGB(120, 200, 95), Color3.fromRGB(84, 190, 235), Color3.fromRGB(255, 176, 66), Color3.fromRGB(240, 110, 80), Color3.fromRGB(190, 120, 240) }

Plany.LIST = {}
for id, data in DATA do
	local x0, z0, x1, z1, depth, volume = math.huge, math.huge, -math.huge, -math.huge, 0, 0
	for _, dig in data.digs do
		x0, z0 = math.min(x0, dig[1]), math.min(z0, dig[2])
		x1, z1 = math.max(x1, dig[3]), math.max(z1, dig[4])
		depth = math.max(depth, dig[5])
	end
	for _, water in data.waters do
		volume += (water[3] - water[1]) * (water[4] - water[2]) * (water[6] - water[5])
	end
	Plany.LIST[id] = {
		plan = true,
		name = data.name, info = data.info, stars = data.stars, color = STAR_COLORS[data.stars],
		rect = { math.max(0, math.floor(x0 + 18.5)), math.max(0, math.floor(z0 + 14.5)), math.min(36, math.floor(x1 + 18.5)), math.min(28, math.floor(z1 + 14.5)) },
		depth = depth,
		digs = data.digs,
		waters = data.waters,
		water = if #data.waters > 0 then 0 else nil,
		buckets = math.clamp(math.round(volume / 60), 6, 16),
	}
end
Plany.ORDER = {}
for id in DATA do
	table.insert(Plany.ORDER, id)
end
table.sort(Plany.ORDER, function(a, b)
	return DATA[a].order < DATA[b].order
end)

-- Sbírá dílky z plánku (stejné funkce jako Zakladna.Stavitel, jen se nic nekope a dílky čekají na položení).
local Sberac = {}
Sberac.__index = Sberac
type Record = { stage: number, id: string?, instance: Instance, frame: CFrame, size: Vector3 }

function Sberac:stage(n: number)
	self.current = n
end
function Sberac:add(id: string, frame: CFrame, size: Vector3?, color: Color3?): Model
	local model = self.Dily.make(id, frame, size, color)
	table.insert(self.records, { stage = self.current, id = id, instance = model, frame = frame, size = size or self.Dily.LIST[id].size })
	return model
end
function Sberac:box(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	local part = Instance.new("Part")
	part.Name = "Vypln"
	part.Anchored, part.CanTouch, part.CanCollide = true, false, solid ~= false
	part.Size, part.CFrame, part.Color = size, frame, color
	part.Material = material or Enum.Material.SmoothPlastic
	table.insert(self.records, { stage = self.current, instance = part, frame = frame, size = size })
	return part
end
function Sberac:dig() end
function Sberac:water() end
function Sberac:use() end

-- Vrátí kusy, názvy částí a díly, které se ukážou samy až s vodou (vodopády, hladiny).
function Plany.build(id: string)
	local data = DATA[id]
	local kit = script.Parent:WaitForChild("Zakladna")
	local plan = require(kit.Plany[id])
	local builder = setmetatable({ origin = CFrame.identity, current = 1, records = {}, stages = {}, uses = {}, Dily = require(kit.Dily) }, Sberac)
	plan.build(builder)

	local origin, scale = CFrame.new(data.x, 0, data.z) * CFrame.Angles(0, math.rad(data.rot), 0), data.s
	local function move(part: BasePart)
		local frame = part.CFrame
		part.Size *= scale
		part.CFrame = origin * CFrame.new(frame.Position * scale) * frame.Rotation
	end

	local pieces, stages, extras = {}, {}, {}
	local function stageOf(name: string): number
		local stage = table.find(stages, name)
		if not stage then
			table.insert(stages, name)
			stage = #stages
		end
		return stage :: number
	end
	local open: { [string]: any } = {} -- rozdělaná skupina pro každý materiál
	local function put(stageName: string, material: string, part: BasePart)
		local stage = stageOf(stageName)
		local group = open[material]
		if not group or group.stage ~= stage or #group.parts >= GROUP then
			group = { stage = stage, stageName = stageName, material = material, parts = {} }
			open[material] = group
			table.insert(pieces, group)
		end
		table.insert(group.parts, part)
	end

	if data.slab then
		local dig = data.digs[1]
		local nx, nz = math.ceil((dig[3] - dig[1]) / 4.2), math.ceil((dig[4] - dig[2]) / 4.2)
		local size = Vector3.new((dig[3] - dig[1]) / nx, dig[5], (dig[4] - dig[2]) / nz)
		local turf = data.slab == "drny"
		for i = 0, nx - 1 do
			for k = 0, nz - 1 do
				local part = Instance.new("Part")
				part.Name = "Dil"
				part.Anchored, part.CanTouch = true, false
				part.Size = size
				part.CFrame = CFrame.new(dig[1] + (i + 0.5) * size.X, 0.04 - size.Y / 2, dig[2] + (k + 0.5) * size.Z)
				part.Color = (if turf then Color3.fromRGB(98, 150, 66) else Color3.fromRGB(150, 146, 140)):Lerp(Color3.new(1, 1, 1), ((i + k) % 2) * 0.05)
				part.Material = if turf then Enum.Material.Grass else Enum.Material.Slate
				put("Foundation", data.slab, part)
			end
		end
	end

	for _, record: Record in builder.records do
		local name = plan.stages[record.stage].name
		name = RENAME[name] or name
		if record.instance:IsA("BasePart") then
			local part = record.instance
			move(part)
			if part.Name == "Voda" then
				table.insert(extras, part)
			else
				part.CanQuery = true
				part.Name = "Dil"
				put(name, if part.Material == Enum.Material.Fabric then "latka" else "vybava", part)
			end
			continue
		end
		-- Celý dílek visí na jednom neviditelném kvádru, ten se pokládá a jeho tvar má i modrý obrys.
		local kitId = record.id :: string
		local root = record.instance:FindFirstChild("Kolize") :: BasePart?
		if not root then
			local new = Instance.new("Part")
			new.Anchored, new.CanCollide, new.CanTouch, new.CastShadow = true, false, false, false
			new.Transparency = 1
			new.Size, new.CFrame = record.size * (THIN[kitId] or Vector3.one), record.frame
			root = new
		end
		assert(root)
		root.Parent = nil
		for _, child in record.instance:GetChildren() do
			child.Parent = root
			if child:IsA("BasePart") then
				move(child)
			end
		end
		move(root)
		root.Name = "Kus"
		root.CanQuery = true
		record.instance:Destroy()
		put(name, KIT[kitId] or "vybava", root)
	end
	return pieces, stages, extras
end

return Plany
