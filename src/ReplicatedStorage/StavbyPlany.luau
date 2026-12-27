-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Velké stavby do normálních kol: bere plánky z ReplicatedStorage.Zakladna.Plany a přidává je do Stavby (vybírají se v kruhu).
-- DATA jsou spočítaná z plánků: s = zmenšení, x z rot = posun a otočení, digs = { x0, z0, x1, z1, hloubka }, waters = { x0, z0, x1, z1, dno, hladina }.
-- Střed jámy je 0,0, povrch y = 0, stejně jako ve Stavby. slab = z čeho jsou základy u staveb, které stojí na zemi.
local Plany = {}

local DATA = {
	campfire = {
		order = 1, stars = 1, name = "Campfire", info = "A warm fire with log seats around it.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -4, -4, 4, 4, 2 } },
		waters = {  },
	},
	primitive_shelter = {
		order = 2, stars = 1, name = "Primitive Shelter", info = "Four poles and a roof of palm leaves.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -6, -5, 6, 5, 3 } },
		waters = {  },
	},
	rainwater_collector = {
		order = 3, stars = 1, name = "Rain Collector", info = "A giant leaf funnel over a barrel.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -4, -4, 4, 4, 3 } },
		waters = {  },
	},
	hammock_grove = {
		order = 4, stars = 1, name = "Hammock Grove", info = "Two palms and a hammock to nap in.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -8, -4, 8, 4, 3 } },
		waters = {  },
	},
	wooden_storage = {
		order = 5, stars = 1, name = "Log Storage", info = "A small log cabin full of supplies.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -6, -5, 6, 5, 3 } },
		waters = {  },
	},
	outdoor_kitchen = {
		order = 6, stars = 1, name = "Outdoor Kitchen", info = "A clay oven under a bamboo roof.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -8, -6, 8, 6, 3 } },
		waters = {  },
	},
	fruit_stall = {
		order = 7, stars = 2, name = "Fruit Stall", info = "A market stand with fresh fruit.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -6, -4, 6, 4, 3 } },
		waters = {  },
	},
	clay_furnace = {
		order = 8, stars = 2, name = "Clay Furnace", info = "A big kiln with a brick rack.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -5, -5, 5, 5, 3 } },
		waters = {  },
	},
	bamboo_hut = {
		order = 9, stars = 2, name = "Bamboo Hut", info = "A cozy hut standing on stilts.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -8, -8, 8, 8, 3 } },
		waters = {  },
	},
	bamboo_bridge = {
		order = 10, stars = 2, name = "Bamboo Bridge", info = "An arched bridge over a pond.",
		s = 1, x = 0, z = 0, rot = 180,
		digs = { { -2.7, -5.5, 2.7, 5.5, 1.5 }, { -2.7, -5.5, 2.7, 5.5, 3 } },
		waters = { { -2.7, -5.5, 2.7, 5.5, -3, -0.7 } },
	},
	small_farm = {
		order = 11, stars = 2, name = "Small Farm", info = "Corn, carrots, pumpkins and a scarecrow.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -10, -8, 10, 8, 3 } },
		waters = {  },
	},
	underground_house = {
		order = 12, stars = 2, name = "Hill House", info = "A little home inside a grassy hill.",
		s = 1, x = 0, z = 0, rot = 180, more = 4, -- more = kusy, které přibyly přímo v plánku
		digs = { { -2.5, 2, 2.5, 6, 2 }, { -2.5, 1.8, 2.5, 5, 5 }, { -6, -5.6, 6, 2, 2.5 }, { -6, -5.6, 6, 2, 5 } },
		waters = {  },
	},
	fishing_dock = {
		order = 13, stars = 3, name = "Fishing Dock", info = "A pond with a covered bamboo pier.",
		s = 1, x = 0, z = 0, rot = 0,
		digs = { { -9, -12, 9, 1, 5 } },
		waters = { { -9.5, -12.5, 9.5, 1.5, -5, -0.9 } },
	},
	watchtower = {
		order = 14, stars = 3, name = "Watchtower", info = "Climb the stairs and see the whole island.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -6, -6, 6, 6, 2 } },
		waters = {  },
	},
	tree_house = {
		order = 15, stars = 3, name = "Tree House", info = "A cabin up in a giant tree.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -8, -8, 8, 8, 2 } },
		waters = {  },
	},
	water_wheel = {
		order = 16, stars = 3, name = "Water Wheel", info = "A workshop powered by a stream.",
		s = 1, x = 0, z = 0, rot = 180,
		digs = { { 2.5, -5.7, 7.5, 7.3, 6.2 } },
		waters = { { 3, -5.2, 7, 6.8, -4.3, -0.8 } },
	},
	underground_pool = {
		order = 17, stars = 3, name = "Underground Pool", info = "A sunken courtyard with a secret pool.",
		s = 0.982, x = 0, z = 0, rot = 180,
		digs = { { -11, -9.03, 11, 9.03, 2.95 }, { -11, -9.03, 11, 9.03, 6.48 }, { 0.29, -1.87, 9.13, 6.97, 11 } },
		waters = { { 0.79, -1.37, 8.64, 6.48, -10.41, -6.48 } },
	},
	waterfall_house = {
		order = 18, stars = 4, name = "Waterfall House", info = "A house on posts beside a waterfall.",
		s = 1, x = 0, z = 0, rot = 180,
		digs = { { 1.5, 0.3, 10.5, 9.3, 6.2 } },
		waters = { { 2, 0.8, 10, 8.8, -4.6, -0.8 } },
	},
	underground_villa = {
		order = 19, stars = 4, name = "Underground Villa", info = "Big halls under a glass skylight.",
		s = 1, x = 0, z = 0, rot = 180,
		digs = { { -13.2, -10.2, 13.2, 4.8, 3 }, { -3, 4.8, 3, 10.6, 3 }, { -13.2, -10.2, 13.2, 4.8, 6.6 }, { -3, 4.8, 3, 10.6, 6.6 } },
		waters = {  },
	},
	bamboo_mansion = {
		order = 20, stars = 4, name = "Bamboo Mansion", info = "Two floors, two towers, one great roof.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -14, -11, 14, 11, 2 } },
		waters = {  },
	},
	hidden_base = {
		order = 21, stars = 4, name = "Hidden Base", info = "Two levels below the grass and a secret garden.",
		s = 0.916, x = 0, z = 0, rot = 180,
		digs = { { -13.92, -12.09, 13.92, 12.09, 2.75 }, { -13.92, -12.09, 13.92, 12.09, 5.31 }, { -9.34, -12.27, 14.11, 12.27, 8.24 }, { -14.11, -12.27, -9.34, 5.13, 8.24 }, { -9.34, -12.27, 14.11, 12.27, 10.99 }, { -14.11, -12.27, -9.34, 5.13, 10.99 } },
		waters = {  },
	},
	jungle_villa = {
		order = 22, stars = 5, name = "Jungle Villa", info = "A luxury villa with its own pool.",
		s = 1, x = 0, z = 0, rot = 180,
		digs = { { -6.5, 1.9, 6.5, 10.9, 6.2 } },
		waters = { { -6, 2.4, 6, 10.4, -5, -0.8 } },
	},
	sky_pagoda = {
		order = 23, stars = 5, name = "Sky Pagoda", info = "Five floors up into the sky.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -14, -14, 14, 14, 2 } },
		waters = {  },
	},
	tropical_resort = {
		order = 24, stars = 5, name = "Tropical Resort", info = "Bungalows, a beach bar and a lagoon.",
		s = 0.877, x = -1.66, z = 0, rot = 180,
		digs = { { -3.23, -3.33, 6.59, 9.47, 5.44 }, { -9.9, -3.33, -0.08, 9.47, 5.44 }, { -9.9, -3.33, 6.59, 9.47, 5.44 } },
		waters = { { -8.32, -1.75, 5.01, 7.89, -3.51, -0.61 } },
	},
	massive_pool = {
		order = 25, stars = 5, name = "Massive Pool", info = "A water slide, an island and a jungle bar.",
		s = 0.952, x = 0.66, z = 0, rot = 180,
		digs = { { 2.56, -2.86, 15.89, 12.38, 2.67 }, { -6.96, -2.86, 6.37, 12.38, 2.67 }, { 2.56, -2.86, 15.89, 12.38, 5.9 }, { -6.96, -2.86, 6.37, 12.38, 5.9 }, { -18, 0.95, -6.58, 12.38, 5.9 } },
		waters = { { 6.37, -0.95, 13.99, 10.47, -4.95, -0.67 }, { -5.05, -0.95, 2.56, 10.47, -4.95, -0.67 }, { 2.56, 6.66, 6.37, 10.47, -4.95, -0.67 }, { 2.56, -0.95, 6.37, 2.86, -4.95, -0.67 }, { -16.1, 2.86, -8.48, 10.47, -3.24, -0.67 } },
	},
	underground_temple = {
		order = 26, stars = 5, name = "Underground Temple", info = "Wake the guardian deep in the ground.",
		s = 0.88, x = 0, z = 0, rot = 180,
		digs = { { -13.99, -13.99, 13.99, 13.99, 5.46 }, { -9.68, -9.68, 9.68, 9.68, 7.39 }, { -6.16, -6.16, 6.16, 6.16, 10.56 } },
		waters = {  },
	},
	underground_mansion = {
		order = 27, stars = 5, name = "Underground Mansion", info = "Two huge floors hidden under the grass.",
		s = 0.916, x = -0.21, z = 0, rot = 180,
		digs = { { -1.3, -13.01, 16.47, 13.01, 5.5 }, { -16.88, -13.01, 0.89, 13.01, 5.5 }, { -1.3, -13.01, 16.47, 13.01, 10.99 }, { -16.88, -13.01, 0.89, 13.01, 10.99 } },
		waters = {  },
	},
}

-- Dílek stavebnice -> materiál, který hráč nosí. Co tu není, je "vybava".
local KIT = {}
for material, ids in {
	bambus = "stit sloupek bamboo_pole bamboo_beam bamboo_wall bamboo_wall_window bamboo_lattice bamboo_railing rope_railing bamboo_roof bamboo_ladder water_chute fishing_rod",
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
-- Nábytek nepřijde hotový, hráči ho skládají (přání majitele). Kroky jdou po sobě: "části modelu = materiál".
-- Materiál "pochoden" je plamen: všechny ohně se zapalují až úplně nakonec.
local RECIPES: { [string]: { { parts: { [string]: boolean }, material: string } } } = {}
for id, text in {
	bed = "ram=prkna, polstar=latka, deka=latka",
	bench = "nohy=drevo, sedak=prkna",
	chair = "kostra provaz=bambus, sedak=prkna",
	table = "nohy=drevo, deska=prkna",
	sofa = "kostra uzly=bambus, polstare=latka",
	lounger = "kostra uzly=bambus, polstar=latka",
	chest = "bedna=prkna, pasy zamek=vybava",
	crate = "ram=drevo, bedna vzpery=prkna",
	barrel = "sud=prkna, obruce viko=vybava",
	rain_barrel = "sud=prkna, obruce voda=vybava",
	shelf = "ram=drevo, police=prkna, nadoby=vybava",
	planter = "truhlik=prkna, hlina listy=rostliny",
	hammock = "stojan provaz=drevo, latka=latka",
	spit = "stojan=drevo, rozen maso=vybava",
	canopy = "tyce provaz=bambus, plachta=latka",
	parasol = "tyc uzly=bambus, strecha=slama",
	diving_board = "vzpery provaz=bambus, bambus=bambus",
	scarecrow = "kuly=bambus, slama=slama, kosile=latka",
	brazier = "podstavec=kamen, kov=vybava, ohen=pochoden",
	torch = "tyc miska=bambus, ohen=pochoden",
	furnace = "pec tma=hlina, ohen=pochoden",
	bamboo_door = "drevo=prkna, drevo_tmave kov=prkna",
	water_chute = "zlab=bambus, provazy voda=bambus",
	leaf_funnel = "kostra=bambus, listy=rostliny",
	statue = "socha tma=kamen, zdobeni=kamen",
} do
	RECIPES[id] = {}
	for names, material in text:gmatch("([%w_ ]+)=(%w+)") do
		local set = {}
		for name in names:gmatch("%S+") do
			set[name] = true
		end
		table.insert(RECIPES[id], { parts = set, material = material })
	end
end

-- Velké kusy se skládají z víc dílků, z jednoho prkna nesmí být půlka baráku (přání majitele).
-- PAID = kusy, které dřív stály jeden materiál. Výplata za celou stavbu zůstává stejná, dělí ji atribut Podil.
local PAID = { bamboo_door = true, water_chute = true, leaf_funnel = true, statue = true }
-- Mřížka stejných menších kusů: kolik jich je do šířky, výšky a hloubky. Vyšší řada čeká na tu pod sebou.
local GRID: { [string]: (Vector3) -> (number, number, number) } = {
	thatch = function(size)
		return if size.X * size.Z > 8 then math.min(3, math.round(size.X / 2.1)) else 1, 1, 1
	end,
	thatch_ridge = function(size)
		return math.round(size.X / 3), 1, 1
	end,
	turf_roof = function(size)
		return math.round(size.X / 2.4), 1, if size.Z > 6 then 2 else 1
	end,
	clay_wall = function(size)
		return math.round(size.X / 2.8), math.round(size.Y / 2.8), 1
	end,
	clay_edge = function(size)
		return math.round(size.X / 3), 1, 1
	end,
	stone_tile = function(size)
		return math.round(size.X / 3), 1, math.round(size.Z / 3)
	end,
	pool_tile = function(size)
		return math.round(size.X / 3), 1, math.round(size.Z / 3)
	end,
	stone_block = function(size)
		return math.round(size.X / 2), math.round(size.Y / 1.5), math.round(size.Z / 2.4)
	end,
	stone_pillar = function(size)
		return 1, math.round(size.Y / 3), 1
	end,
}
-- Kostra = sloupy a trámy. Když jich je v kroku víc a patří k nim zdi nebo střecha, staví se zvlášť a první.
local FRAME = { bamboo_pole = true, bamboo_beam = true, log_post = true, log_beam = true }
local COVER = {
	thatch = true, thatch_corner = true, thatch_ridge = true, turf_roof = true, bamboo_roof = true, bamboo_wall = true, bamboo_wall_window = true,
	clay_wall = true, stone_wall = true, plank_floor = true, bamboo_railing = true, rope_railing = true, bamboo_lattice = true,
}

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
type Record = { stage: number, id: string?, instance: Instance, frame: CFrame, size: Vector3, tint: Color3? }

function Sberac:stage(n: number)
	self.current = n
end
function Sberac:add(id: string, frame: CFrame, size: Vector3?, color: Color3?): Model
	local model = self.Dily.make(id, frame, size, color)
	table.insert(self.records, { stage = self.current, id = id, instance = model, frame = frame, size = size or self.Dily.LIST[id].size, tint = color })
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

-- Doladění plánku, ať stavba drží pohromadě: štíty a stěny sahají až ke střeše, sloupy neční skrz krytinu,
-- zábradlí nekončí ve vzduchu a rohy střechy mají došky po spádu. Vrací, kolik dílků přibylo.
local ROOF = { thatch = true, thatch_corner = true, bamboo_roof = true, turf_roof = true }
local WALLS = { bamboo_wall = true, bamboo_wall_window = true, bamboo_door = true }
local RAILS = { bamboo_railing = true, rope_railing = true }
local function finish(builder: any): number
	local make = builder.Dily.make
	local records: { Record } = builder.records
	local roofs, walls, rails, poles, solids, beams = {}, {}, {}, {}, {}, {}
	for _, record in records do
		local id = record.id or ""
		local up = record.frame.YVector.Y
		if ROOF[id] then
			table.insert(roofs, record)
		elseif RAILS[id] then
			table.insert(rails, record)
		elseif (id == "bamboo_pole" or id == "log_post") and up > 0.99 then
			table.insert(poles, record)
		elseif id == "bamboo_beam" and math.abs(record.frame.XVector.Y) < 0.05 then
			table.insert(beams, record)
		elseif WALLS[id] or id == "plank_floor" or id == "clay_wall" or id == "stone_wall" or id == "stone_tile" then
			table.insert(solids, record)
			if WALLS[id] and up > 0.99 and record.size.Y > 3 then
				table.insert(walls, record)
			end
		end
	end
	local function inside(record: Record, point: Vector3, more: number): boolean
		local p, half = record.frame:PointToObjectSpace(point), record.size / 2
		return math.abs(p.X) < half.X + more and math.abs(p.Y) < half.Y + more and math.abs(p.Z) < half.Z + more
	end
	-- Spodek nejbližší střechy nad bodem.
	local function roofOver(point: Vector3): (number?, Record?)
		local best, owner = nil, nil
		for _, record in roofs do
			local frame, half = record.frame, record.size / 2
			local normal = frame.YVector
			if math.abs(normal.Y) > 0.2 then
				local low = frame.Position - normal * half.Y * math.sign(normal.Y)
				local y = low.Y - ((point.X - low.X) * normal.X + (point.Z - low.Z) * normal.Z) / normal.Y
				local p = frame:PointToObjectSpace(Vector3.new(point.X, y, point.Z))
				local hit = math.abs(p.X) <= half.X + 0.05 and math.abs(p.Z) <= half.Z + (if record.id == "thatch_corner" then 0.05 else 0.35)
				if hit and record.id == "thatch_corner" then
					hit = p.X / half.X + p.Z / half.Z <= 0.05
				end
				if hit and y >= point.Y and (not best or y < best) then
					best, owner = y, record
				end
			end
		end
		return best, owner
	end
	local extra = {}
	local function insert(stage: number, id: string, instance: Instance, frame: CFrame, size: Vector3)
		table.insert(extra, { stage = stage, id = id, instance = instance, frame = frame, size = size })
	end

	-- Sloupy: co čouhá skrz střechu, se zkrátí, co k ní nedosáhne, se prodlouží.
	for _, record in poles do
		local at, size = record.frame.Position, record.size
		local top, bottom = at.Y + size.Y / 2, at.Y - size.Y / 2
		local roof = roofOver(Vector3.new(at.X, math.max(bottom + 1, top - 3), at.Z))
		if roof and size.Y > 1.5 and (top > roof + 0.4 or top < roof - 0.1 and top > roof - 1.6) then
			local free = true
			for _, other in solids do
				free = free and not (top < roof and inside(other, Vector3.new(at.X, top + 0.4, at.Z), 0))
			end
			if free then
				local high = roof + 0.05 - bottom
				record.size = Vector3.new(size.X, high, size.Z)
				record.frame = record.frame.Rotation + Vector3.new(at.X, bottom + high / 2, at.Z)
				record.instance:Destroy()
				record.instance = make(record.id :: string, record.frame, record.size, record.tint)
			end
		end
	end

	-- Kus štítu, který rohem čouhá nad střechu, se zkrátí a zbytek se doplní po sloupcích.
	for _, record in records do
		local size, frame = record.size, record.frame
		if (record.id == "bamboo_wall" or record.id == "bamboo_lattice") and frame.YVector.Y > 0.99 and size.Y < 5.5 then
			local top, low = frame.Position.Y + size.Y / 2, math.huge
			for _, side in { -1, 0, 1 } do
				low = math.min(low, roofOver((frame * CFrame.new(side * (size.X / 2 - 0.05), -1.5 - size.Y / 2, 0)).Position) or math.huge)
			end
			local lattice = record.id == "bamboo_lattice" and low < top + 1.2 and low > top - size.Y -- mříž ve štítu se vymění celá
			if (top > low + 0.6 or lattice) and top < low + 2.5 then
				local high = math.max(0.3, math.min(low, top) - (top - size.Y))
				record.id = "bamboo_wall"
				record.size = Vector3.new(size.X, high, math.max(size.Z, 0.35))
				record.frame = frame * CFrame.new(0, (high - size.Y) / 2, 0)
				record.instance:Destroy()
				record.instance = make("bamboo_wall", record.frame, record.size, record.tint)
				if not table.find(walls, record) then
					table.insert(walls, record)
				end
				if not table.find(solids, record) then
					table.insert(solids, record)
				end
			end
		end
	end

	-- Mezera mezi stěnou a střechou se zadělá bambusem, u štítu po sloupcích podle sklonu.
	local function close(record: Record, color: Color3)
		local size, frame = record.size, record.frame
		local count = math.max(1, math.round(size.X / 1.2))
		local wide = size.X / count
		local run, stage = {}, record.stage
		local function flush()
			if #run == 0 then
				return
			end
			local first, last, high = run[1], run[#run], 0
			for _, column in run do
				high = math.max(high, column.high)
			end
			local box = Vector3.new((last.x - first.x) + wide, high, 0.4)
			local at = frame * CFrame.new((first.x + last.x) / 2, size.Y / 2 + high / 2 - 0.05, 0)
			local model = Instance.new("Model")
			local solid = Instance.new("Part")
			solid.Name, solid.Transparency, solid.Anchored, solid.CanTouch, solid.CastShadow = "Kolize", 1, true, false, false
			solid.Size, solid.CFrame, solid.Color = box, at, color
			solid.Parent = model
			for _, column in run do
				for k = 1, 2 do
					local spot = frame * CFrame.new(column.x + (k - 1.5) * wide / 2, size.Y / 2 + column.high / 2 - 0.05, 0)
					local kit = make("bamboo_pole", spot, Vector3.new(wide / 2 * 1.3, column.high, 0.35))
					local pole = kit:FindFirstChild("bambus") :: BasePart?
					if pole then
						pole.Color = color
						pole.Parent = model
					end
					kit:Destroy()
				end
			end
			insert(stage, "stit", model, at, box)
			run = {}
		end
		local columns = {}
		for i = 1, count do
			local x = (i - 0.5) * wide - size.X / 2
			local top = (frame * CFrame.new(x, size.Y / 2, 0)).Position
			local roof, owner = roofOver(top)
			local high = if roof then roof - top.Y else 0
			local free = roof ~= nil and high > 0.12 and high < 12
			for y = 0.3, if free then high - 0.3 else -1, 0.8 do
				for _, other in solids do
					if other ~= record and inside(other, top + Vector3.new(0, y, 0), 0) then
						free = false
					end
				end
			end
			columns[i] = if free then { x = x, high = high, stage = (owner :: Record).stage } else false
		end
		for i, column in columns do
			-- jeden vysoký sloupec sám o sobě není štít, jen okraj cizí střechy
			local fits = column and (column.high < 3 or columns[i - 1] or columns[i + 1])
			if fits then
				stage = math.max(stage, column.stage)
				table.insert(run, column)
			end
			if not fits or #run == 3 then
				flush()
			end
		end
		flush()
	end
	for _, record in walls do
		local mesh = record.instance:FindFirstChild("bambus") :: BasePart?
		if mesh then
			close(record, mesh.Color)
		end
	end
	-- Překlad nad dveřmi: trám, který na obou koncích leží na stěně.
	for _, record in beams do
		local size, frame = record.size, record.frame
		local ends, color = 0, nil
		for _, side in { -1, 1 } do
			for _, wall in walls do
				if inside(wall, (frame * CFrame.new(side * (size.X / 2 - 0.05), -size.Y / 2, 0)).Position, 0.15) and math.abs(wall.frame.XVector:Dot(frame.XVector)) > 0.99 then
					ends += 1
					local mesh = wall.instance:FindFirstChild("bambus") :: BasePart?
					color = mesh and mesh.Color
					break
				end
			end
		end
		if ends == 2 and color and size.X < 7 then
			close(record, color)
		end
	end

	-- Otevřené dveře až pod střechu: mezi dvě stěny přijde překlad a nad něj zbytek štítu.
	for _, wall in walls do
		local size, frame = wall.size, wall.frame
		local edge = (frame * CFrame.new(size.X / 2, size.Y / 2, 0)).Position
		for _, other in walls do
			local far = (other.frame * CFrame.new(-other.size.X / 2, other.size.Y / 2, 0)).Position
			local gap = (far - edge):Dot(frame.XVector)
			local lined = other ~= wall and frame.XVector:Dot(other.frame.XVector) > 0.99 and (far - edge - frame.XVector * gap).Magnitude < 0.2
			if lined and gap > 1.8 and gap < 5 and size.Y > 5 and other.size.Y > 5 then
				local middle = (edge + far) / 2
				local roof = roofOver(middle)
				local mesh = wall.instance:FindFirstChild("bambus") :: BasePart?
				local free = roof ~= nil and roof - middle.Y > 0.8 and roof - middle.Y < 12 and mesh ~= nil
				for _, list in { solids, beams } do
					for _, item in list do
						free = free and not inside(item, middle - Vector3.new(0, 0.2, 0), 0.3) and not inside(item, middle + Vector3.new(0, 0.5, 0), 0)
					end
				end
				if free and mesh then
					local at, box = frame.Rotation + middle - Vector3.new(0, 0.25, 0), Vector3.new(gap + 0.4, 0.5, 0.5)
					local beam = { id = "bamboo_beam", stage = wall.stage, instance = make("bamboo_beam", at, box), frame = at, size = box }
					insert(wall.stage, "bamboo_beam", beam.instance, at, box)
					close(beam :: any, mesh.Color)
				end
			end
		end
	end

	-- Konce a rohy zábradlí dostanou sloupek, pokud tam už nějaký sloup nebo stěna není.
	local nodes = {}
	for _, record in rails do
		for _, side in { -1, 1 } do
			local foot = (record.frame * CFrame.new(side * record.size.X / 2, -record.size.Y / 2, 0)).Position
			local node = nil
			for _, other in nodes do
				if (other.foot - foot).Magnitude < 0.75 then
					node = other
					break
				end
			end
			if not node then
				node = { foot = foot, rails = {} }
				table.insert(nodes, node)
			end
			table.insert(node.rails, record)
		end
	end
	for _, node in nodes do
		local best = node.rails[1]
		local straight = #node.rails > 1 and best.frame.YVector.Y > 0.99
		for _, record in node.rails do
			straight = straight and math.abs(record.frame.XVector:Dot(node.rails[1].frame.XVector)) > 0.97
			if record.frame.YVector.Y > best.frame.YVector.Y then
				best = record
			end
		end
		local free = not straight
		local middle = node.foot + Vector3.new(0, best.size.Y / 2, 0)
		for _, pole in poles do
			free = free and not inside(pole, middle, 0.3)
		end
		for _, wall in walls do
			free = free and not inside(wall, middle, 0.25)
		end
		if free then
			local size = Vector3.new(0.55, best.size.Y + 0.25, 0.55)
			local frame = CFrame.new(node.foot + Vector3.new(0, size.Y / 2 - 0.05, 0))
			insert(best.stage, "sloupek", make("bamboo_pole", frame, size), frame, size)
		end
	end

	-- Zábradlí u schodů: svislý sloupek uprostřed a dvě madla podél schodů.
	for _, record in rails do
		if record.frame.YVector.Y < 0.99 then
			local frame, size = record.frame, record.size
			local foot = (frame * CFrame.new(0, -size.Y / 2, 0)).Position
			local model = Instance.new("Model")
			for _, bar in { { 0.92, 0.36 }, { 0.48, 0.24 }, { 0, 0.45 } } do
				local at, box = frame.Rotation + foot + Vector3.new(0, size.Y * bar[1], 0), Vector3.new(size.X + 0.1, bar[2], bar[2])
				if bar[1] == 0 then
					at, box = CFrame.new(foot + Vector3.new(0, size.Y / 2, 0)), Vector3.new(bar[2], size.Y, bar[2])
				end
				local kit = make(if bar[1] == 0 then "bamboo_pole" else "bamboo_beam", at, box)
				for _, child in kit:GetChildren() do
					if child.Name ~= "Kolize" then
						child.Parent = model
					end
				end
				kit:Destroy()
			end
			record.instance:Destroy()
			record.instance = model
		end
	end

	-- Trojúhelník v levém rohu střechy je ve stavebnici otočený a měl by došky svisle: skládá se z řad, které se k hřebeni zužují.
	for _, record in roofs do
		local frame, size = record.frame, record.size
		if record.id == "thatch_corner" and frame.XVector.Y > frame.ZVector.Y + 0.05 and size.Z > 0.4 then
			local count = math.max(2, math.round(size.X / 1.2))
			local long = size.X / count
			local model = Instance.new("Model")
			for k = 1, count do
				local wide = math.max(0.4, size.Z * (1 - (k - 0.7) / count))
				local at = frame * CFrame.new((k - 0.5) * long - size.X / 2, 0, (wide - size.Z) / 2) * CFrame.Angles(0, math.pi / 2, 0)
				local strip = make("thatch", at * CFrame.Angles(0.08, 0, 0), Vector3.new(wide, size.Y, long + 0.35), record.tint)
				for _, child in strip:GetChildren() do
					if child.Name ~= "Kolize" then
						child.Parent = model
					end
				end
				strip:Destroy()
			end
			record.instance:Destroy()
			record.instance = model
		end
	end

	-- nové dílky se staví v téže části jako první, ať je střecha nezakryje
	for _, record in records do
		table.insert(extra, record)
	end
	builder.records = extra
	return #extra - #records
end

-- Rostliny na zemi nesmí prorůstat sloupy, stěnami ani kameny (přání majitele). Posunou se na nejbližší volné místo vedle.
-- place = převod z plánku na staveniště (tam jsou digs), aby se rostlina neposunula nad jámu.
local GROUND_PLANTS = { bush = true, fern = true, flower = true }
local ROOM = 0.42 -- jak daleko od překážky má být střed rostliny (násobek její šířky), špičky listů se dotknout můžou
local function freePlants(builder: any, digs: { { number } }, place: (Vector3) -> Vector3)
	local plants, blocks = {}, {}
	for _, record: Record in builder.records do
		local frame, half = record.frame, record.size / 2
		local tall = math.abs(frame.XVector.Y) * half.X + math.abs(frame.YVector.Y) * half.Y + math.abs(frame.ZVector.Y) * half.Z
		if GROUND_PLANTS[record.id or ""] then
			if math.abs(frame.Y - tall) < 0.35 then
				table.insert(plants, record)
			end
		elseif frame.Y + tall > 0.15 and frame.Y - tall < 2 then
			table.insert(blocks, record)
		end
	end
	local function overPit(point: Vector3): boolean
		local at = place(point)
		for _, dig in digs do
			if at.X > dig[1] - 0.6 and at.X < dig[3] + 0.6 and at.Z > dig[2] - 0.6 and at.Z < dig[4] + 0.6 then
				return true
			end
		end
		return false
	end
	local function touches(point: Vector3, size: Vector3): boolean
		local need = math.min(size.X, size.Z) * ROOM
		for _, block in blocks do
			local half = block.size / 2
			for _, height in { 0.3, size.Y * 0.6 } do
				local at = block.frame:PointToObjectSpace(Vector3.new(point.X, height, point.Z))
				if (at - at:Max(-half):Min(half)).Magnitude < need then
					return true
				end
			end
		end
		return false
	end
	for _, plant in plants do
		local from, size = plant.frame.Position, plant.size
		if touches(from, size) then
			local best, bestFar = nil, math.huge
			local pit = overPit(from)
			for step = 1, 16 do
				local far = step * 0.25
				for turn = 0, 23 do
					local point = from + Vector3.new(math.cos(turn * math.pi / 12), 0, math.sin(turn * math.pi / 12)) * far
					local score = far - 0.02 * (Vector3.new(point.X, 0, point.Z).Magnitude - Vector3.new(from.X, 0, from.Z).Magnitude) -- radši ven od domu
					if score < bestFar and (pit or not overPit(point)) and not touches(point, size) then
						local crowded = false
						for _, other in plants do
							local gap = (other.frame.Position - point) * Vector3.new(1, 0, 1)
							crowded = crowded or (other ~= plant and gap.Magnitude < (size.X + other.size.X) * 0.3)
						end
						if not crowded then
							best, bestFar = point, score
						end
					end
				end
				if best then
					break
				end
			end
			if best then
				plant.frame += best - from
				plant.instance:Destroy()
				plant.instance = builder.Dily.make(plant.id :: string, plant.frame, plant.size, plant.tint)
			end
		end
	end
end

-- Vrátí kusy, názvy částí a díly, které se ukážou samy až s vodou (vodopády, hladiny).
function Plany.build(id: string)
	local data = DATA[id]
	local kit = script.Parent:WaitForChild("Zakladna")
	local plan = require(kit.Plany[id])
	local builder = setmetatable({ origin = CFrame.identity, current = 1, records = {}, uses = {}, Dily = require(kit.Dily) }, Sberac)
	plan.build(builder)
	local added = (data.more or 0) + finish(builder) -- o kolik dílků je víc, než kolik jich stavba měla v plánku
	-- Stěny bazénu: kámen a hlína za nimi končí přesně v líci kachliček, takže svítily skrz spáry. Kachličky jdou o kousek před ně
	-- a obruba je o kousek širší dovnitř, ať zakryje jejich horní hranu.
	for _, record: Record in builder.records do
		local frame, size = record.frame, record.size
		if record.id == "pool_tile" and math.abs(frame.YVector.Y) < 0.1 then
			record.frame = frame + frame.YVector * 0.1
		elseif record.id == "pool_edge" then
			local lower = if math.abs(frame.XVector.Z) > 0.5 then 0.012 else 0 -- v rozích se obruby kříží
			record.frame, record.size = frame - frame.ZVector * 0.075 - Vector3.new(0, lower, 0), size + Vector3.new(0, 0, 0.15)
		end
		if record.frame ~= frame then
			record.instance:Destroy()
			record.instance = builder.Dily.make(record.id :: string, record.frame, record.size, record.tint)
		end
	end

	local origin, scale = CFrame.new(data.x, 0, data.z) * CFrame.Angles(0, math.rad(data.rot), 0), data.s
	freePlants(builder, data.digs, function(point: Vector3): Vector3
		return origin * (point * scale)
	end)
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
	local function put(stageName: string, material: string, part: BasePart, after: BasePart?)
		local stage = stageOf(stageName)
		local group = open[material]
		if not group or group.stage ~= stage or #group.parts >= GROUP then
			group = { stage = stage, stageName = stageName, material = material, parts = {} }
			open[material] = group
			table.insert(pieces, group)
		end
		table.insert(group.parts, part)
		if after then
			group.waits = group.waits or {}
			group.waits[part] = after -- půjde položit, až bude stát tenhle díl
		end
	end

	if data.slab then
		local dig = data.digs[1]
		local nx, nz = math.ceil((dig[3] - dig[1]) / 3.2), math.ceil((dig[4] - dig[2]) / 3.2)
		added += nx * nz - math.ceil((dig[3] - dig[1]) / 4.2) * math.ceil((dig[4] - dig[2]) / 4.2) -- základy byly dřív z větších kusů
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
				put(if turf then "Fill the Pit with Firm Turf" else "Stone Foundation", data.slab, part)
			end
		end
	end

	-- Díly modelu visí na jednom neviditelném kvádru, ten se pokládá a jeho tvar má i obrys.
	local function wrap(children: { Instance }, frame: CFrame, size: Vector3, solid: BasePart?): BasePart
		local root = solid
		if not root then
			local new = Instance.new("Part")
			new.Anchored, new.CanCollide, new.CanTouch, new.CastShadow = true, false, false, false
			new.Transparency = 1
			new.Size, new.CFrame = size, frame
			root = new
		end
		assert(root)
		root.Parent = nil
		for _, child in children do
			child.Parent = root
			if child:IsA("BasePart") then
				move(child)
			end
		end
		move(root)
		root.Name = "Kus"
		root.CanQuery = true
		return root
	end
	local flames: { BasePart } = {}

	-- Ohniště: kameny do kruhu po jednom, polena opřená o sebe a nakonec oheň.
	local function layCampfire(name: string, record: Record)
		local size, frame = record.size, record.frame
		local make = builder.Dily.make
		local ground = -size.Y / 2
		local radius = math.min(size.X, size.Z) / 2 * 0.82
		local count = math.clamp(math.round(2 * math.pi * radius / 1.25), 6, 10)
		for i = 1, count do
			local angle = i / count * 2 * math.pi
			local big = 1 + 0.16 * math.sin(i * 2.4)
			local stone = Vector3.new(1.2, 0.85, 1.05) * big
			local at = frame * CFrame.Angles(0, angle, 0) * CFrame.new(0, ground + stone.Y / 2 - 0.08, -radius) * CFrame.Angles(0, i * 0.9 % 0.6 - 0.3, 0)
			local model = make("boulder", at, stone)
			local solid = model:FindFirstChild("Kolize") :: BasePart
			solid.Parent = nil
			put(name, "kamen", wrap(model:GetChildren(), at, stone, solid))
			model:Destroy()
		end
		for i = 1, 5 do
			local turn = frame * CFrame.Angles(0, (i + 0.3) / 5 * 2 * math.pi, 0)
			local foot = (turn * CFrame.new(0, ground + 0.15, -radius * 0.62)).Position
			local top = (turn * CFrame.new(0.12, ground + size.Y * 0.78, radius * 0.1)).Position
			local log = Vector3.new((top - foot).Magnitude, 0.36, 0.36)
			local at = CFrame.lookAt((foot + top) / 2, top) * CFrame.Angles(0, math.pi / 2, 0)
			local model = make("log_beam", at, log)
			local solid = model:FindFirstChild("Kolize")
			if solid then
				solid:Destroy()
			end
			put("Stack the Firewood", "drevo", wrap(model:GetChildren(), at, log))
			model:Destroy()
		end
		local fire = record.instance:FindFirstChild("ohen") :: BasePart
		table.insert(flames, wrap({ fire, record.instance:FindFirstChild("Svetlo") :: Instance }, fire.CFrame, fire.Size))
		record.instance:Destroy()
	end

	local function shape(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material, solid: boolean?): Part
		local part = Instance.new("Part")
		part.Anchored, part.CanTouch, part.CanCollide, part.CanQuery = true, false, solid == true, solid == true
		part.Size, part.CFrame, part.Color, part.Material = size, frame, color, material
		if solid then
			part.Name, part.Transparency, part.CastShadow = "Kolize", 1, false
		end
		return part
	end
	-- Jedna část modelu ze stavebnice bez zbytku (třeba bambus z tyče).
	local function only(id: string, child: string, frame: CFrame, size: Vector3, color: Color3): BasePart
		local model = builder.Dily.make(id, frame, size)
		local mesh = model:FindFirstChild(child) :: BasePart
		mesh.Parent = nil
		mesh.Color = color
		model:Destroy()
		return mesh
	end

	-- Podlaha po prknech, bambusová stěna a střecha po svázaných tyčích, ostatní velké kusy na díly. Vrací false = kus je malý.
	local function layParts(name: string, record: Record): boolean
		local id, size, frame, model = record.id :: string, record.size, record.frame, record.instance
		local count = 1
		if id == "plank_floor" and model:FindFirstChild("drevo_tmave") then
			count = math.max(1, math.round(size.Z / 1.6))
			local colors = { (model:FindFirstChild("drevo") :: BasePart).Color, (model:FindFirstChild("drevo_tmave") :: BasePart).Color }
			local wide = size.Z / count
			for i = 1, if count > 1 then count else 0 do
				local at = frame * CFrame.new(0, 0, (i - 0.5) * wide - size.Z / 2)
				local board = shape(Vector3.new(size.X, size.Y * 0.9, wide - 0.03), at * CFrame.new(0, size.Y * 0.05, 0), colors[i % 2 + 1], Enum.Material.Wood)
				local box = Vector3.new(size.X, size.Y, wide)
				put(name, "prkna", wrap({ board }, at, box, shape(box, at, colors[1], Enum.Material.SmoothPlastic, true)))
			end
		elseif (id == "bamboo_wall" or id == "bamboo_roof") and model:FindFirstChild("uvaz") then
			local wall = id == "bamboo_wall"
			local long = if wall then size.Y else size.Z
			count = if size.X * long < 6 then 1 else math.clamp(math.round(size.X / 1.2), 1, 6)
			local bamboo, rope = (model:FindFirstChild("bambus") :: BasePart).Color, (model:FindFirstChild("uvaz") :: BasePart).Color
			local wide, deep = size.X / count, if wall then size.Z else size.Y
			local turn = if wall then CFrame.identity else CFrame.Angles(math.pi / 2, 0, 0) -- tyče na střeše leží po spádu
			local rail = long / 6 * 0.4
			for i = 1, if count > 1 then count else 0 do
				local at = frame * CFrame.new((i - 0.5) * wide - size.X / 2, 0, 0)
				local children = {}
				local poles = 2
				for k = 1, poles do
					table.insert(children, only("bamboo_pole", "bambus", at * turn * CFrame.new((k - 0.5) * wide / poles - wide / 2, 0, 0), Vector3.new(wide / poles * 1.3, long, deep * 0.86), bamboo)) -- tyče se překrývají, ať mezi nimi není vidět
				end
				for _, side in { -1, 1 } do
					local across = at * turn * CFrame.new(0, side * (long - rail) / 2, 0)
					if wall then
						table.insert(children, shape(Vector3.new(wide, rail, deep * 0.94), across, bamboo, Enum.Material.SmoothPlastic))
					end
					table.insert(children, shape(Vector3.new(0.26, rail * 1.02, deep), across, rope, Enum.Material.Fabric))
				end
				local box = Vector3.new(wide, size.Y, size.Z)
				put(name, "bambus", wrap(children, at, box, shape(box, at, bamboo, Enum.Material.SmoothPlastic, true)))
			end
		elseif id == "bamboo_wall_window" and model:FindFirstChild("drevo") then
			-- dva sloupky, kus pod oknem, kus nad oknem a nakonec okno
			local bamboo, rope = (model:FindFirstChild("bambus") :: BasePart).Color, (model:FindFirstChild("uvaz") :: BasePart).Color
			local window = model:FindFirstChild("drevo") :: BasePart
			local side = size.X * 0.19
			local low, high = -size.Y / 6, size.Y * 0.3 -- spodní a horní hrana okna
			local below: BasePart? = nil
			for index, area in {
				{ -size.X / 2, -size.X / 2 + side, -size.Y / 2, size.Y / 2, 1 }, { size.X / 2 - side, size.X / 2, -size.Y / 2, size.Y / 2, 1 },
				{ -size.X / 2 + side, size.X / 2 - side, -size.Y / 2, low, 4 }, { -size.X / 2 + side, size.X / 2 - side, high, size.Y / 2, 0 },
			} do
				local wide, tall, poles = area[2] - area[1], area[4] - area[3], area[5]
				local at = frame * CFrame.new((area[1] + area[2]) / 2, (area[3] + area[4]) / 2, 0)
				local children = {}
				for k = 1, poles do
					table.insert(children, only("bamboo_pole", "bambus", at * CFrame.new((k - 0.5) * wide / poles - wide / 2, 0, 0), Vector3.new(wide / poles * 1.3, tall, size.Z * 0.86), bamboo))
				end
				if poles == 0 then
					table.insert(children, shape(Vector3.new(wide, tall, size.Z * 0.86), at, bamboo, Enum.Material.SmoothPlastic))
				end
				local rail = size.Y / 6 * 0.4
				for _, way in if index == 4 then {} elseif index == 3 then { -1 } else { -1, 1 } do
					local across = at * CFrame.new(0, way * (tall - rail) / 2, 0)
					table.insert(children, shape(Vector3.new(wide, rail, size.Z * 0.94), across, bamboo, Enum.Material.SmoothPlastic))
					table.insert(children, shape(Vector3.new(0.26, rail * 1.02, size.Z), across, rope, Enum.Material.Fabric))
				end
				local box = Vector3.new(wide, tall, size.Z)
				local root = wrap(children, at, box, shape(box, at, bamboo, Enum.Material.SmoothPlastic, true))
				put(name, "bambus", root)
				if index == 3 then
					below = root
				end
			end
			window.Parent = nil
			local hole = Vector3.new(size.X - 2 * side, high - low, size.Z)
			local middle = frame * CFrame.new(0, (low + high) / 2, 0)
			put(name, "prkna", wrap({ window }, middle, hole, shape(hole, middle, bamboo, Enum.Material.SmoothPlastic, true)), below)
			count = 5
		elseif id == "stone_wall" and model:FindFirstChild("kamen") then
			-- kámen po kameni, spáry se v řadách střídají
			local color = (model:FindFirstChild("kamen") :: BasePart).Color
			local rows, columns = math.max(1, math.round(size.Y / 1.5)), math.max(1, math.round(size.X / 2.3))
			count = rows * columns
			local under: { BasePart } = {}
			for row = 1, if count > 1 then rows else 0 do
				local shift = if row % 2 == 0 then 0.2 else -0.2
				local now = {}
				for i = 1, columns do
					local from = if i == 1 then 0 else (i - 1 + shift) / columns
					local to = if i == columns then 1 else (i + shift) / columns
					local box = Vector3.new((to - from) * size.X, size.Y / rows, size.Z)
					local at = frame * CFrame.new(((from + to) / 2 - 0.5) * size.X, (row - 0.5) * size.Y / rows - size.Y / 2, 0)
					local shade = color:Lerp(Color3.new(0, 0, 0), 0.05 * ((row + i * 2) % 3))
					local stone = only("stone_block", "kamen", at, Vector3.new(box.X, box.Y, box.Z * (0.94 + 0.03 * ((row * 2 + i) % 3))), shade)
					now[i] = wrap({ stone }, at, box, shape(box, at, color, Enum.Material.SmoothPlastic, true))
					put(name, "kamen", now[i], under[i])
				end
				under = now
			end
		elseif id == "boulder" and size.X * size.Y * size.Z > 14 then
			-- z jednoho kamene není celá hora: velký balvan je hromada, vrchní kámen až na spodních
			local around = if size.X * size.Z > 24 then 4 else 3
			count = around + 1
			local first: BasePart? = nil
			for i = 1, count do
				local onTop = i == count
				local angle = (i + 0.35) / around * 2 * math.pi
				local part = if onTop then size * Vector3.new(0.78, 0.62, 0.78) else size * Vector3.new(0.64, 0.68 + 0.05 * (i % 3), 0.64)
				local at = frame * (if onTop then CFrame.new(0, (size.Y - part.Y) / 2, 0) else CFrame.new(math.cos(angle) * size.X * 0.2, (part.Y - size.Y) / 2, math.sin(angle) * size.Z * 0.2)) * CFrame.Angles(0, i * 1.7, 0)
				local stone = builder.Dily.make("boulder", at, part, record.tint)
				local solid = stone:FindFirstChild("Kolize") :: BasePart
				solid.Parent = nil
				local root = wrap(stone:GetChildren(), at, part, solid)
				stone:Destroy()
				put(name, "kamen", root, if onTop then first else nil)
				first = first or root
			end
		elseif id == "stone_stairs" and model:FindFirstChild("krem_svetly") then
			-- schody po stupních odspodu, stoupají k +Z
			local steps = math.max(2, math.round(size.Y / 0.8))
			count = steps
			local color = (model:FindFirstChild("krem_svetly") :: BasePart).Color
			local under: BasePart? = nil
			for i = 1, steps do
				local deep = size.Z * (steps - i + 1) / steps
				local box = Vector3.new(size.X, size.Y / steps, deep)
				local at = frame * CFrame.new(0, (i - 0.5) * size.Y / steps - size.Y / 2, (size.Z - deep) / 2)
				local slab = shape(box, at, color:Lerp(Color3.fromRGB(184, 150, 105), 0.12 * (i % 2)), Enum.Material.Sandstone)
				local root = wrap({ slab }, at, box, shape(box, at, color, Enum.Material.SmoothPlastic, true))
				put(name, "kamen", root, under)
				under = root
			end
		elseif id == "plank_stairs" and model:FindFirstChild("drevo_tmave") then
			-- nejdřív bočnice, pak stupeň po stupni
			local color = (model:FindFirstChild("drevo") :: BasePart).Color
			local sides, solid = model:FindFirstChild("drevo_tmave") :: BasePart, model:FindFirstChild("Kolize") :: BasePart
			sides.Parent, solid.Parent = nil, nil
			local under = wrap({ sides }, frame, size, solid)
			put(name, "drevo", under)
			for i = 1, 5 do
				local box = Vector3.new(size.X * 0.915, size.Y * 0.05, size.Z * 0.22)
				local at = frame * CFrame.new(0, (i / 5 - 0.5) * size.Y - box.Y / 2, math.clamp((i - 0.5) / 5 - 0.5, -0.39, 0.39) * size.Z)
				local root = wrap({ shape(box, at, color:Lerp(Color3.new(0, 0, 0), 0.08 * (i % 2)), Enum.Material.Wood) }, at, box)
				put(name, "prkna", root, under)
				under = root
			end
			count = 6
		elseif GRID[id] then
			local nx, ny, nz = GRID[id](size)
			nx, ny, nz = math.max(1, nx), math.max(1, ny), math.max(1, nz)
			count = nx * ny * nz
			local box = size / Vector3.new(nx, ny, nz)
			-- Spára pod kachličkou přesahuje pod sousední, jinak je v rozích a u dna vidět černá škvíra.
			local function seal(tile: Model)
				local joint = tile:FindFirstChild("bazen_spara") :: BasePart?
				if joint then
					joint.Size += Vector3.new(0.18, 0, 0.18)
				end
			end
			if count == 1 then
				seal(model)
			end
			local under: { [number]: BasePart } = {}
			for i = 0, if count > 1 then count - 1 else -1 do
				local x, z, y = i % nx, i // nx % nz, i // (nx * nz)
				local at = frame * CFrame.new(box * Vector3.new(x + 0.5, y + 0.5, z + 0.5) - size / 2)
				local part = builder.Dily.make(id, at, box, record.tint)
				seal(part)
				local solid = part:FindFirstChild("Kolize") :: BasePart?
				if solid then
					solid.Parent = nil
				end
				local root = wrap(part:GetChildren(), at, box, solid)
				part:Destroy()
				put(name, KIT[id], root, under[x + nx * z])
				under[x + nx * z] = root
			end
		end
		if count <= 1 then
			return false
		end
		added += count - 1
		model:Destroy()
		return true
	end

	-- Vodní kolo: hřídel, paprsky, dva věnce z oblouků a nakonec lopatky. Osa kola je X.
	local function layWheel(name: string, record: Record)
		local model, frame = record.instance, record.frame
		local ratio = record.size / Vector3.new(3, 12, 12)
		local light, brown, dark = (model:FindFirstChild("paprsky") :: BasePart).Color, (model:FindFirstChild("vence") :: BasePart).Color, (model:FindFirstChild("lopatky") :: BasePart).Color
		local wide, big = ratio.X, math.min(ratio.Y, ratio.Z)
		local WOOD, STEP = Enum.Material.Wood, math.pi / 8 -- kolo má 16 dílů po obvodu
		local function around(angle: number, x: number, radius: number): CFrame -- Y míří od středu ven, Z po obvodu
			return frame * CFrame.Angles(angle, 0, 0) * CFrame.new(x * wide, radius * big, 0)
		end
		local function log(length: number, thick: number): Part
			local part = shape(Vector3.new(length * wide, thick * big, thick * big), frame, light, WOOD)
			part.Shape = Enum.PartType.Cylinder
			return part
		end
		local hub = wrap({ log(2.48, 1.84), log(3, 0.84) }, frame, Vector3.new(3 * wide, 1.84 * big, 1.84 * big))
		put(name, "drevo", hub)
		local spokes: { { BasePart } } = { {}, {} }
		for side = 1, 2 do
			for i = 1, 4 do
				local at = around((i - 0.5) * STEP * 2, (side * 2 - 3) * (1.04 + 0.02 * i), 0)
				local size = Vector3.new(0.15 * wide, 10.6 * big, 0.42 * big)
				spokes[side][i] = wrap({ shape(size, at, light, WOOD) }, at, size)
				put(name, "drevo", spokes[side][i], hub)
			end
		end
		local rims: { BasePart } = {}
		for side = 1, 2 do
			for i = 1, 8 do
				local middle = (i - 0.5) * STEP * 2
				local children = {}
				for k = 0, 1 do
					local size = Vector3.new((0.3 - 0.03 * k) * wide, big, 2 * 5.6 * math.tan(STEP / 2) * big)
					table.insert(children, shape(size, around(middle + (k - 0.5) * STEP, (side * 2 - 3) * 1.11, 5.49), brown, WOOD))
				end
				local rim = wrap(children, around(middle, (side * 2 - 3) * 1.11, 5.42), Vector3.new(0.3 * wide, 1.3 * big, 4.3 * big))
				put(name, "prkna", rim, spokes[side][(i - 1) % 4 + 1])
				rims[(side - 1) * 8 + i] = rim
			end
		end
		for i = 1, 16 do
			local at = around((i - 0.5) * STEP, 0, 5.22) * CFrame.Angles(math.atan2(0.38, 1.35), 0, 0)
			local size = Vector3.new(1.92 * wide, 1.4 * big, 0.16 * big)
			put(name, "prkna", wrap({ shape(size, at, dark, WOOD) }, at, size), rims[(i - 1) // 2 + 1])
		end
		added += 1 + 8 + 16 + 16 - 1
		model:Destroy()
	end

	local function assemble(name: string, record: Record, steps: any)
		local model = record.instance
		local before: BasePart? = nil
		for index, step in steps do
			local children, main = {}, nil
			for _, child in model:GetChildren() do
				local extra = index == 1 and child.Name == "Kolize" or child.Name == "Svetlo" and (step.material == "pochoden" or index == #steps)
				if step.parts[child.Name] then
					local bulk = child.Size.X * child.Size.Y * child.Size.Z
					if not main or bulk > main.Size.X * main.Size.Y * main.Size.Z then
						main = child
					end
				end
				if step.parts[child.Name] or extra then
					table.insert(children, child)
				end
			end
			if main then
				local root = wrap(children, main.CFrame, main.Size)
				if step.material == "pochoden" then
					table.insert(flames, root)
				else
					put(name, step.material, root, before)
					if before and PAID[record.id :: string] then
						added += 1
					end
					before = root
				end
			end
		end
		model:Destroy()
	end

	local frames, covers = {}, {}
	for _, record: Record in builder.records do
		local n = record.stage
		frames[n] = (frames[n] or 0) + (if FRAME[record.id or ""] then 1 else 0)
		covers[n] = (covers[n] or 0) + (if COVER[record.id or ""] then 1 else 0)
	end
	local ordered: { { record: Record, name: string } } = {}
	for n, stage in plan.stages do
		local name = RENAME[stage.name] or stage.name
		local apart = (frames[n] or 0) >= 6 and (covers[n] or 0) >= 4
		for _, wantFrame in if apart then { true, false } else { false } do
			for _, record: Record in builder.records do
				local isFrame = FRAME[record.id or ""] == true
				if record.stage == n and (not apart or isFrame == wantFrame) then
					table.insert(ordered, { record = record, name = if apart and isFrame then `{name} Frame` else name })
				end
			end
		end
	end
	for _, entry in ordered do
		local record, name = entry.record, entry.name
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
		local kitId = record.id :: string
		if kitId == "campfire" and record.instance:FindFirstChild("ohen") then
			layCampfire(name, record)
			continue
		elseif RECIPES[kitId] and record.instance:FindFirstChildOfClass("MeshPart") then
			assemble(name, record, RECIPES[kitId])
			continue
		elseif kitId == "water_wheel" and record.instance:FindFirstChild("paprsky") then
			layWheel(name, record)
			continue
		elseif layParts(name, record) then
			continue
		end
		local solid = record.instance:FindFirstChild("Kolize") :: BasePart?
		if solid then
			solid.Parent = nil
		end
		local root = wrap(record.instance:GetChildren(), record.frame, record.size * (THIN[kitId] or Vector3.one), solid)
		record.instance:Destroy()
		if THIN[kitId] then
			root:SetAttribute("Obrys", "kmen") -- z téhle části modelu je obrys (KopaniServer)
		end
		put(name, KIT[kitId] or "vybava", root)
	end
	for _, flame in flames do
		put(if #flames == 1 then "Light the Fire" else "Light the Fires", "pochoden", flame)
	end
	-- Za stavbu z víc dílků je dohromady stejně peněz a XP jako dřív (čte KopaniServer).
	local total = 0
	for _, piece in pieces do
		total += #piece.parts
	end
	for _, piece in pieces do
		for _, part in piece.parts do
			part:SetAttribute("Podil", (total - added) / total)
		end
	end
	return pieces, stages, extras
end

return Plany
