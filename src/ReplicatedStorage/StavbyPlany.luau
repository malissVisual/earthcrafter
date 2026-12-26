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
		digs = { { -6, -5, 6, 5, 2 } },
		waters = {  },
	},
	rainwater_collector = {
		order = 3, stars = 1, name = "Rain Collector", info = "A giant leaf funnel over a barrel.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -4, -4, 4, 4, 2 } },
		waters = {  },
	},
	hammock_grove = {
		order = 4, stars = 1, name = "Hammock Grove", info = "Two palms and a hammock to nap in.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -8, -4, 8, 4, 2 } },
		waters = {  },
	},
	wooden_storage = {
		order = 5, stars = 1, name = "Log Storage", info = "A small log cabin full of supplies.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -6, -5, 6, 5, 2 } },
		waters = {  },
	},
	outdoor_kitchen = {
		order = 6, stars = 1, name = "Outdoor Kitchen", info = "A clay oven under a bamboo roof.",
		s = 1, x = 0, z = 0, rot = 180, slab = "drny",
		digs = { { -8, -6, 8, 6, 2 } },
		waters = {  },
	},
	fruit_stall = {
		order = 7, stars = 2, name = "Fruit Stall", info = "A market stand with fresh fruit.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -6, -4, 6, 4, 2 } },
		waters = {  },
	},
	clay_furnace = {
		order = 8, stars = 2, name = "Clay Furnace", info = "A big kiln with a brick rack.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -5, -5, 5, 5, 2 } },
		waters = {  },
	},
	bamboo_hut = {
		order = 9, stars = 2, name = "Bamboo Hut", info = "A cozy hut standing on stilts.",
		s = 1, x = 0, z = 0, rot = 180, slab = "kamen",
		digs = { { -8, -8, 8, 8, 2 } },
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
		digs = { { -10, -8, 10, 8, 2 } },
		waters = {  },
	},
	underground_house = {
		order = 12, stars = 2, name = "Hill House", info = "A little home inside a grassy hill.",
		s = 1, x = 0, z = 0, rot = 180,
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
	local builder = setmetatable({ origin = CFrame.identity, current = 1, records = {}, uses = {}, Dily = require(kit.Dily) }, Sberac)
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
					before = root
				end
			end
		end
		model:Destroy()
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
		local kitId = record.id :: string
		if kitId == "campfire" and record.instance:FindFirstChild("ohen") then
			layCampfire(name, record)
			continue
		elseif RECIPES[kitId] and record.instance:FindFirstChildOfClass("MeshPart") then
			assemble(name, record, RECIPES[kitId])
			continue
		end
		local solid = record.instance:FindFirstChild("Kolize") :: BasePart?
		if solid then
			solid.Parent = nil
		end
		local root = wrap(record.instance:GetChildren(), record.frame, record.size * (THIN[kitId] or Vector3.one), solid)
		record.instance:Destroy()
		put(name, KIT[kitId] or "vybava", root)
	end
	for _, flame in flames do
		put(if #flames == 1 then "Light the Fire" else "Light the Fires", "pochoden", flame)
	end
	return pieces, stages, extras
end

return Plany
