-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Seznam staveb a jejich kusů. Každý kus hráč přinese z hromady a položí na místo.
-- Novou stavbu přidáš do ORDER, LIST a BUILD.
-- Jáma má 36 x 28 kostek. V BUILD je střed jámy 0,0 a povrch y = 0.
-- Velké stavby z plánků přidává modul StavbyPlany (def.plan = true), stars = obtížnost 1 až 5 hvězd.
local Plany = require(script.Parent:WaitForChild("StavbyPlany"))
local Stavby = {}

Stavby.WIDTH, Stavby.LENGTH, Stavby.DEPTH = 36, 28, 11

local STAIRS_WIDTH, STEP_LENGTH = 5, 2
local M = Enum.Material

Stavby.MATERIALS = {
	prkna = { name = "Planks", color = Color3.fromRGB(190, 134, 80), material = M.WoodPlanks, size = Vector3.new(0.7, 0.2, 2.6) },
	drevo = { name = "Wood", color = Color3.fromRGB(132, 88, 52), material = M.Wood, size = Vector3.new(0.5, 0.5, 2.6) },
	kamen = { name = "Stone", color = Color3.fromRGB(150, 146, 140), material = M.Cobblestone, size = Vector3.new(0.9, 0.6, 0.9) },
	kachle = { name = "Tiles", color = Color3.fromRGB(120, 204, 232), material = M.CeramicTiles, size = Vector3.new(1.1, 0.2, 1.1) },
	hlina = { name = "Clay", color = Color3.fromRGB(196, 138, 92), material = M.Mud, size = Vector3.new(0.9, 0.7, 0.9) },
	drny = { name = "Turf", color = Color3.fromRGB(98, 150, 66), material = M.Grass, size = Vector3.new(1.2, 0.4, 1.2) },
	slama = { name = "Straw", color = Color3.fromRGB(220, 184, 98), material = M.Sand, size = Vector3.new(0.8, 0.6, 1.8) },
	koliky = { name = "Stakes", color = Color3.fromRGB(150, 98, 54), material = M.Wood, size = Vector3.new(0.4, 0.4, 2.6) },
	latka = { name = "Fabric", color = Color3.fromRGB(205, 70, 62), material = M.Fabric, size = Vector3.new(1.4, 0.3, 1.1) },
	bambus = { name = "Bamboo", color = Color3.fromRGB(222, 178, 92), material = M.Wood, size = Vector3.new(0.45, 0.45, 2.6) },
	rostliny = { name = "Plants", color = Color3.fromRGB(86, 158, 62), material = M.Grass, size = Vector3.new(1.1, 0.9, 1.1) },
	vybava = { name = "Supplies", color = Color3.fromRGB(150, 98, 54), material = M.WoodPlanks, size = Vector3.new(1, 1, 1) },
}

Stavby.MATERIALS.pochoden = { name = "Torch", color = Color3.fromRGB(150, 98, 54), material = M.Wood, size = Vector3.new(0.35, 0.35, 2.2) } -- zapalují se s ní ohně
-- Žebřík není na stavbu, hráči si ho nosí ze stojanu (Workspace.StojanZebriku) a staví ho ke stěně jámy.
Stavby.MATERIALS.zebrik = { name = "Ladder", color = Color3.fromRGB(196, 146, 88), material = M.Wood, size = Vector3.new(1.5, 0.3, 3.6) }

-- Nástroje, které si hráč bere ze stojanu (Workspace.StojanNaradi).
Stavby.TOOLS = { pila = "Saw", sekera = "Axe", krumpac = "Pickaxe", kladivo = "Hammer", zednicka_lzice = "Trowel", lopata = "Shovel", kosa = "Scythe" }

-- S těmihle materiály se pracuje až při pokládání, hráč k tomu potřebuje správný nástroj.
-- Kolíky tu nejsou: zapíchnou se rukou a kladivem se zatloučou až potom (ServerScriptService.Koliky).
for id, tool in { latka = "kladivo", slama = "kladivo", bambus = "kladivo", kachle = "zednicka_lzice", hlina = "zednicka_lzice" } do
	Stavby.MATERIALS[id].placeTool = tool
end
-- Staví se po malých kouscích (kámen po kameni, prkno po prkně), proto se jich unese víc.
for id, bulk in { hlina = 3, drny = 3, prkna = 2, bambus = 3, kamen = 3, slama = 3, kachle = 2, drevo = 2 } do
	Stavby.MATERIALS[id].bulk = bulk
end

-- Tyhle materiály leží na hromadě surové a musí se nejdřív opracovat na stole (Workspace.PracovniStoly).
for id, raw in {
	prkna = { name = "Logs", tool = "pila", color = Color3.fromRGB(150, 100, 60), material = M.Wood, size = Vector3.new(0.8, 0.8, 2.6) },
	drevo = { name = "Tree Trunks", tool = "sekera", color = Color3.fromRGB(96, 66, 42), material = M.Wood, size = Vector3.new(0.95, 0.95, 2.8) },
	kamen = { name = "Boulders", tool = "krumpac", color = Color3.fromRGB(118, 116, 114), material = M.Slate, size = Vector3.new(1.15, 0.95, 1.1) },
} do
	raw.makes = id
	Stavby.MATERIALS["raw_" .. id] = raw
end

-- Co leží na hromadě / co z toho na stole vznikne.
function Stavby.rawOf(id: string): string
	return if Stavby.MATERIALS["raw_" .. id] then "raw_" .. id else id
end
function Stavby.madeOf(id: string): string
	return Stavby.MATERIALS[id].makes or id
end

Stavby.ORDER = { "bazen", "podzemni", "tajny" }

Stavby.LIST = {
	bazen = {
		name = "Small Pool",
		info = "A small pit, done fast. Then go for a swim.",
		size = "QUICK",
		stars = 2,
		color = Color3.fromRGB(84, 190, 235),
		rect = { 8, 7, 28, 21 }, -- x od, z od, x do, z do
		depth = 5,
		water = -0.8,
	},
	podzemni = {
		name = "Underground House",
		info = "A furnished room hidden under the grass.",
		size = "MEDIUM",
		stars = 3,
		color = Color3.fromRGB(120, 200, 95),
		rect = { 6, 5, 30, 23 },
		depth = 8,
		previewSkip = { ["Roof"] = true, ["Grass Roof"] = true, ["Camouflage"] = true },
	},
	tajny = {
		name = "Pool House",
		info = "A big pool with a cabin on an island.",
		size = "BIG",
		stars = 4,
		color = Color3.fromRGB(255, 176, 66),
		rect = { 0, 0, 36, 28 },
		depth = 6,
		island = { 12, 9, 24, 19 },
		water = -0.8,
	},
}

for _, id in Plany.ORDER do
	Stavby.LIST[id] = Plany.LIST[id]
	table.insert(Stavby.ORDER, id)
end
-- Za kolik peněz se stavba odemkne (přání majitele). 0 = zdarma od začátku. Kupuje se v okně VyberClient, ukládá StromServer.
local PRICES = {
	campfire = 0, primitive_shelter = 0, rainwater_collector = 0, hammock_grove = 800, wooden_storage = 1200, outdoor_kitchen = 1700,
	bazen = 2300, fruit_stall = 3000, clay_furnace = 3800, bamboo_hut = 4700, bamboo_bridge = 5700, small_farm = 6800, underground_house = 8000,
	podzemni = 9500, fishing_dock = 11000, watchtower = 12500, tree_house = 14500, water_wheel = 16500, underground_pool = 19000,
	tajny = 22000, waterfall_house = 25000, underground_villa = 28000, bamboo_mansion = 32000, hidden_base = 36000,
	jungle_villa = 41000, sky_pagoda = 46000, tropical_resort = 52000, massive_pool = 58000, underground_temple = 65000, underground_mansion = 75000,
}
for id, def in Stavby.LIST do
	def.price = PRICES[id] or def.stars * 10000 -- nová stavba bez ceny
end
-- Ohniště je jen v tutoriálu (přání majitele): v okně s výběrem není a koupit nejde. Spouští ho TutorialClient.
Stavby.LIST.campfire.tutorial = true
Stavby.LIST.campfire.price = math.huge
table.remove(Stavby.ORDER, table.find(Stavby.ORDER, "campfire"))
-- Má hráč tutoriál za sebou? (atribut Umi, ukládá StromServer)
function Stavby.tutorialDone(player: Player): boolean
	return table.find(string.split(player:GetAttribute("Umi") or "", ","), "tutorial") ~= nil
end
-- Koupené stavby má hráč v atributu "Stavby" (id oddělená čárkou).
function Stavby.isUnlocked(player: Player, id: string): boolean
	if Stavby.LIST[id].tutorial then
		return not Stavby.tutorialDone(player)
	end
	return Stavby.LIST[id].price == 0 or table.find(string.split(player:GetAttribute("Stavby") or "", ","), id) ~= nil
end

-- V kruhu jsou stavby od nejlehčí, při stejných hvězdách zůstane pořadí ze seznamu.
local place = {}
for index, id in Stavby.ORDER do
	place[id] = index
end
table.sort(Stavby.ORDER, function(a, b)
	local first, second = Stavby.LIST[a].stars, Stavby.LIST[b].stars
	return if first == second then place[a] < place[b] else first < second
end)

-- Ekonomika: { level, od kterého jde stavba koupit, odměna za dokončení }. Odměnu dostane celou každý, kdo na stavbě pracoval (SilyServer).
-- Spočítané simulací: práce + odměna + peníze za levely vyjdou hráči, který staví sám, jen tak tak na další stavbu v pořadí
-- a level má přesně na ni. Nikdo tak nemusí stejnou stavbu opakovat. Kdo změní PRICES, XP nebo platy, musí to přepočítat.
-- 2026-12-27: odměny +30 % (zaokrouhleno na 50), protože mince teď platí i vylepšení stromu (StromData.coinPrice). Ceny staveb se neměnily.
-- Stavby tak přijdou o něco pomaleji, schválně. Znovu to simulované NENÍ.
local ECONOMY = {
	primitive_shelter = { 1, 150 }, rainwater_collector = { 1, 150 }, hammock_grove = { 3, 250 }, wooden_storage = { 4, 1050 }, outdoor_kitchen = { 5, 1800 },
	bazen = { 5, 350 }, fruit_stall = { 7, 3700 }, clay_furnace = { 8, 5150 }, bamboo_hut = { 8, 5400 }, bamboo_bridge = { 9, 7350 }, small_farm = { 9, 8250 }, underground_house = { 10, 10250 },
	podzemni = { 11, 5650 }, fishing_dock = { 13, 13150 }, watchtower = { 14, 17150 }, tree_house = { 14, 18800 }, water_wheel = { 15, 21650 }, underground_pool = { 15, 20200 },
	tajny = { 17, 18150 }, waterfall_house = { 19, 32750 }, underground_villa = { 19, 32950 }, bamboo_mansion = { 20, 40550 }, hidden_base = { 21, 35350 },
	jungle_villa = { 23, 54950 }, sky_pagoda = { 24, 59200 }, tropical_resort = { 25, 68300 }, massive_pool = { 26, 74700 }, underground_temple = { 27, 81050 }, underground_mansion = { 28, 92750 },
}
for id, def in Stavby.LIST do
	local row = ECONOMY[id]
	def.level = if row then row[1] elseif def.tutorial then 1 else def.stars * 5
	def.reward = if row then row[2] else 0
end

local function inside(rect, x: number, z: number): boolean
	return x >= rect[1] and x < rect[3] and z >= rect[2] and z < rect[4]
end

-- Sloupce, ze kterých si hráči nejdřív vytesají schody.
function Stavby.isStairs(id: string?, x: number, z: number): boolean
	local def = id and Stavby.LIST[id]
	return def ~= nil and not def.plan and inside(def.rect, x, z) and x < def.rect[1] + STAIRS_WIDTH and (z - def.rect[2]) // STEP_LENGTH + 1 < def.depth
end

-- Kolik kostek se dá ve sloupci vykopat. Zbytek pod tím je pevný.
function Stavby.depthAt(id: string?, x: number, z: number): number
	local def = id and Stavby.LIST[id]
	if def and def.plan then
		local depth = 0
		local cx, cz = x + 0.5 - Stavby.WIDTH / 2, z + 0.5 - Stavby.LENGTH / 2
		for _, dig in def.digs do
			if inside(dig, cx, cz) then
				depth = math.max(depth, math.ceil(dig[5] - 0.25))
			end
		end
		return math.min(depth, Stavby.DEPTH)
	end
	if not def or not inside(def.rect, x, z) or (def.island and inside(def.island, x, z)) then
		return 0
	end
	if x < def.rect[1] + STAIRS_WIDTH then
		return math.min(def.depth, (z - def.rect[2]) // STEP_LENGTH + 1)
	end
	return def.depth
end

-- Místo pro žebřík nejblíž bodu x, z (od středu jámy): u stěny vysoké aspoň 4, čelem do jámy.
Stavby.LADDER_DROP = 4
export type LadderSpot = { x: number, z: number, out: Vector3, top: number, bottom: number, column: Vector2 }
local ladderDepths: { [string]: { [number]: number } } = {}
function Stavby.ladderSpot(id: string, x: number, z: number, radius: number?): LadderSpot?
	if not Stavby.LIST[id] then
		return nil
	end
	local grid = ladderDepths[id]
	if not grid then
		grid = {}
		for i = -1, Stavby.WIDTH do
			for k = -1, Stavby.LENGTH do
				grid[i + 64 * k] = Stavby.depthAt(id, i, k)
			end
		end
		ladderDepths[id] = grid
	end
	local ax, az, reach = x + Stavby.WIDTH / 2, z + Stavby.LENGTH / 2, radius or 5
	local best: LadderSpot?, bestFar = nil, reach * reach
	for i = math.max(0, math.floor(ax - reach)), math.min(Stavby.WIDTH - 1, math.floor(ax + reach)) do
		for k = math.max(0, math.floor(az - reach)), math.min(Stavby.LENGTH - 1, math.floor(az + reach)) do
			local depth = grid[i + 64 * k]
			if depth >= Stavby.LADDER_DROP then
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local top = grid[i + d[1] + 64 * (k + d[2])]
					if depth - top >= Stavby.LADDER_DROP then
						-- podél stěny jde žebřík posouvat, do rohu se ale nezapíchne
						local sx, sz = math.abs(d[2]), math.abs(d[1])
						local low = grid[i - sx + 64 * (k - sz)] < Stavby.LADDER_DROP
						local high = grid[i + sx + 64 * (k + sz)] < Stavby.LADDER_DROP
						local base = i * sx + k * sz
						local along = math.clamp(ax * sx + az * sz, base, base + 1)
						if low then
							along = base + 1
						elseif high then
							along = base
						end
						local px = if sx == 1 then along else i + 0.5 + d[1] * 0.5 -- přímo hrana jámy
						local pz = if sz == 1 then along else k + 0.5 + d[2] * 0.5
						local far = (px - ax) ^ 2 + (pz - az) ^ 2
						if far < bestFar then
							bestFar = far
							best = { x = px - Stavby.WIDTH / 2, z = pz - Stavby.LENGTH / 2, out = Vector3.new(-d[1], 0, -d[2]), top = top, bottom = depth, column = Vector2.new(i, k) }
						end
					end
				end
			end
		end
	end
	return best
end

-- Kde přesně žebřík stojí. Stěna se během stavby posouvá (hlína, dorovnaná jáma, kamenné zdi), proto se hledá paprsky
-- a žebřík se o ni opře. ignore = co není stěna (postavy, žebříky, obrysy). Vrací střed TrussPart a výšku.
local LADDER_OUT = 0.5 -- střed TrussPart před stěnou
function Stavby.ladderFrame(spot: LadderSpot, pit: CFrame, ignore: { Instance }): (CFrame, number)
	local params = RaycastParams.new()
	params.RespectCanCollide, params.IgnoreWater = true, true
	params.FilterDescendantsInstances = ignore
	local across = Vector3.new(spot.out.Z, 0, -spot.out.X)
	local wall = Vector3.new(spot.x, 0, spot.z)
	local gap: number? = nil
	for _, down in { 0.7, 1.7, 2.7 } do
		for _, side in { -0.8, 0, 0.8 } do
			local from = wall + spot.out * 2 + across * side - Vector3.new(0, spot.top + down, 0)
			local hit = workspace:Raycast(pit:PointToWorldSpace(from), pit:VectorToWorldSpace(spot.out * -3.2), params)
			if hit then
				gap = math.max(gap or -math.huge, 2 - hit.Distance) -- co vyčnívá nejvíc
			end
		end
	end
	local height = math.ceil((spot.bottom - spot.top + 1.5) / 2) * 2
	local at = wall + spot.out * ((gap or 0) + LADDER_OUT) + Vector3.new(0, height / 2 - spot.bottom, 0)
	return pit * CFrame.lookAlong(at, spot.out), height
end

-- Přisune postavený žebřík ke stěně, když se mezitím posunula.
local ladderSpots: { [Model]: LadderSpot } = setmetatable({}, { __mode = "k" }) :: any
function Stavby.refitLadder(model: Model, pit: CFrame, ignore: { Instance })
	local spot = ladderSpots[model]
	if spot then
		local frame = Stavby.ladderFrame(spot, pit, ignore)
		if (frame.Position - model:GetPivot().Position).Magnitude > 0.03 then
			model:PivotTo(frame)
		end
	end
end

-- Vyrobí žebřík pro tohle místo. Leze se po neviditelném TrussPart, vidět jsou bočnice a příčky těsně u stěny.
function Stavby.ladder(spot: LadderSpot, pit: CFrame, ignore: { Instance }): Model
	local frame, height = Stavby.ladderFrame(spot, pit, ignore)
	local flush = LADDER_OUT - 0.19 -- bočnice se zády dotýká stěny
	local model = Instance.new("Model")
	model.Name = "Zebrik"
	local truss = Instance.new("TrussPart")
	truss.Name = "Lezeni"
	truss.Anchored, truss.Transparency, truss.CastShadow = true, 1, false
	truss.Size, truss.CFrame = Vector3.new(2, height, 2), frame
	truss.Parent = model
	model.PrimaryPart = truss
	local function bar(size: Vector3, at: CFrame, color: Color3, round: boolean)
		local part = Instance.new("Part")
		part.Name = "Dil"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Size, part.CFrame, part.Color, part.Material = size, frame * at, color, Enum.Material.Wood
		part.Shape = if round then Enum.PartType.Cylinder else Enum.PartType.Block
		part.Parent = model
	end
	for _, side in { -1, 1 } do
		bar(Vector3.new(0.28, height, 0.34), CFrame.new(side * 0.86, 0, flush), Color3.fromRGB(164, 112, 64), false)
	end
	for y = 0.7, height - 0.4, 1 do
		bar(Vector3.new(1.9, 0.22, 0.22), CFrame.new(0, y - height / 2, flush), Color3.fromRGB(206, 160, 100), true)
	end
	model:SetAttribute("Dilku", #model:GetChildren())
	ladderSpots[model] = spot
	return model
end

-- Přesný tvar jámy u staveb z plánků (kostky jsou celé, stěny staveb ne): obdélníky { x0, z0, x1, z1, hloubka }, střed jámy je 0,0.
function Stavby.groundRects(id: string): { { number } }
	local digs = Stavby.LIST[id].digs
	local xs, zs = { -Stavby.WIDTH / 2, Stavby.WIDTH / 2 }, { -Stavby.LENGTH / 2, Stavby.LENGTH / 2 }
	for _, dig in digs do
		for _, edge in { { xs, dig[1] }, { xs, dig[3] }, { zs, dig[2] }, { zs, dig[4] } } do
			if not table.find(edge[1], edge[2]) then
				table.insert(edge[1], edge[2])
			end
		end
	end
	table.sort(xs)
	table.sort(zs)
	local rects = {}
	for i = 1, #xs - 1 do
		local last = nil
		for k = 1, #zs - 1 do
			local x, z, depth = (xs[i] + xs[i + 1]) / 2, (zs[k] + zs[k + 1]) / 2, 0
			for _, dig in digs do
				if inside(dig, x, z) then
					depth = math.max(depth, dig[5])
				end
			end
			if last and last[5] == depth then
				last[4] = zs[k + 1]
			else
				last = { xs[i], zs[k], xs[i + 1], zs[k + 1], depth }
				table.insert(rects, last)
			end
		end
	end
	return rects
end

-- Je bod (od středu jámy) nad bazénem? U velkého bazénu je uprostřed ostrov, na ten se nelije.
function Stavby.overPool(id: string, x: number, z: number): boolean
	local def = Stavby.LIST[id]
	if def.plan then
		for _, water in def.waters do
			if x >= water[1] - 0.5 and x <= water[3] + 0.5 and z >= water[2] - 0.5 and z <= water[4] + 0.5 then
				return true
			end
		end
		return false
	end
	x, z = x + Stavby.WIDTH / 2, z + Stavby.LENGTH / 2
	local r, island = def.rect, def.island
	if x < r[1] or x > r[3] or z < r[2] or z > r[4] then
		return false
	end
	return not (island and x > island[1] and x < island[3] and z > island[2] and z < island[4])
end
-- Hladina a dno bazénu.
function Stavby.poolHeights(id: string): (number, number)
	local def = Stavby.LIST[id]
	local water = def.plan and def.waters[1]
	if water then
		return water[6], water[5]
	end
	return -1, -def.depth
end
-- Kam má ukázat šipka při nalévání (od středu jámy).
function Stavby.poolSpot(id: string): Vector3
	local def = Stavby.LIST[id]
	local water = def.plan and def.waters[1]
	if water then
		return Vector3.new((water[1] + water[3]) / 2, water[6] + 1.2, (water[2] + water[4]) / 2)
	end
	return Vector3.new(0, 0.5, 0)
end

-- Pomocné tvary ---------------------------------------------------------------------
local WHITE = Color3.fromRGB(240, 238, 230)
local RED = Color3.fromRGB(205, 70, 62)
local PLANK, LOG = Stavby.MATERIALS.prkna.color, Stavby.MATERIALS.drevo.color
local TILE_A, TILE_B = Color3.fromRGB(120, 204, 232), Color3.fromRGB(168, 226, 242)
local STONE, CLAY = Stavby.MATERIALS.kamen.color, Stavby.MATERIALS.hlina.color
local TURF, STRAW = Stavby.MATERIALS.drny.color, Stavby.MATERIALS.slama.color

-- Rozdělí plochu na řadu menších dílů podél osy "x", "y" nebo "z".
local function split(box, axis: string, count: number, x0, x1, y0, y1, z0, z1, colorA, colorB, material)
	for i = 0, count - 1 do
		local a, b = i / count, (i + 1) / count
		local color = if i % 2 == 0 then colorA else colorB
		if axis == "x" then
			box(x0 + (x1 - x0) * a, x0 + (x1 - x0) * b, y0, y1, z0, z1, color, material)
		elseif axis == "y" then
			box(x0, x1, y0 + (y1 - y0) * a, y0 + (y1 - y0) * b, z0, z1, color, material)
		else
			box(x0, x1, y0, y1, z0 + (z1 - z0) * a, z0 + (z1 - z0) * b, color, material)
		end
	end
end

local function tiles(box, x0, x1, y, z0, z1)
	local nx, nz = math.max(1, math.round((x1 - x0) / 2.5)), math.max(1, math.round((z1 - z0) / 2.5))
	for i = 0, nx - 1 do
		local a, b = if i % 2 == 0 then TILE_A else TILE_B, if i % 2 == 0 then TILE_B else TILE_A
		split(box, "z", nz, x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx, y, y + 0.2, z0, z1, a, b, M.CeramicTiles)
	end
end

local function stairs(box, x0, z0, count, colorA, colorB, material)
	for d = 1, count do
		box(x0, x0 + STAIRS_WIDTH, -d, -d + 0.15, z0 + (d - 1) * STEP_LENGTH, z0 + d * STEP_LENGTH, if d % 2 == 0 then colorA else colorB, material)
	end
end

local function lamp(box, x, y, z)
	local part = box(x - 0.35, x + 0.35, y - 0.35, y + 0.35, z - 0.35, z + 0.35, Color3.fromRGB(255, 214, 130), M.Neon)
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 20
	light.Brightness = 1.6
	light.Parent = part
end

local function planks(box, x0, x1, y0, y1, z0, z1, axis, count)
	split(box, axis, count, x0, x1, y0, y1, z0, z1, PLANK, PLANK:Lerp(LOG, 0.25), M.WoodPlanks)
end

local function stoneWall(box, x0, x1, y0, y1, z0, z1)
	split(box, "y", 3, x0, x1, y0, y1, z0, z1, STONE, STONE:Lerp(WHITE, 0.2), M.Cobblestone)
end

local function clayWall(box, x0, x1, y0, y1, z0, z1)
	-- Malé pláty, ze kterých hráč stěnu roztírá odspodu nahoru.
	local alongX = x1 - x0 > z1 - z0
	local columns = math.max(1, math.round(math.max(x1 - x0, z1 - z0) / 2.4))
	for row = 0, 3 do
		for i = 0, columns - 1 do
			local a, b = i / columns, (i + 1) / columns
			local low, high = y0 + (y1 - y0) * row / 4, y0 + (y1 - y0) * (row + 1) / 4
			local color = CLAY:Lerp(WHITE, ((i * 7 + row * 5) % 4) * 0.025)
			if alongX then
				box(x0 + (x1 - x0) * a, x0 + (x1 - x0) * b, low, high, z0, z1, color, M.Mud)
			else
				box(x0, x1, low, high, z0 + (z1 - z0) * a, z0 + (z1 - z0) * b, color, M.Mud)
			end
		end
	end
end

-- Stavby -----------------------------------------------------------------------------
-- piece(část stavby, materiál, funkce, která kus složí)
local BUILD = {}

function BUILD.bazen(piece)
	for _, x in { -5, 0, 5 } do
		for _, z in { -7, 0 } do
			piece("Pool Floor", "kachle", function(box)
				tiles(box, x, x + 5, -5, z, z + 7)
			end)
		end
	end
	piece("Pool Floor", "kachle", function(box)
		tiles(box, -10, -5, -5, 1, 7)
	end)
	piece("Pool Floor", "kachle", function(box)
		stairs(box, -10, -7, 4, TILE_A, TILE_B, M.CeramicTiles)
	end)

	for _, side in { -1, 1 } do
		for _, x in { -10, 0 } do
			piece("Walls", "kachle", function(box)
				local z0, z1 = if side < 0 then -7 else 6.8, if side < 0 then -6.8 else 7
				split(box, "y", 3, x, x + 10, -5, 0, z0, z1, TILE_B, TILE_A, M.CeramicTiles)
			end)
		end
		piece("Walls", "kachle", function(box)
			local x0, x1 = if side < 0 then -10 else 9.8, if side < 0 then -9.8 else 10
			split(box, "y", 3, x0, x1, -5, 0, -6.8, 6.8, TILE_B, TILE_A, M.CeramicTiles)
		end)
	end

	for _, side in { -1, 1 } do
		for _, x in { -11.4, 0 } do
			piece("Stone Edge", "kamen", function(box)
				local z0, z1 = if side < 0 then -8.4 else 7, if side < 0 then -7 else 8.4
				split(box, "x", 6, x, x + 11.4, 0, 0.35, z0, z1, STONE, STONE:Lerp(WHITE, 0.35), M.Slate)
			end)
		end
		piece("Stone Edge", "kamen", function(box)
			local x0, x1 = if side < 0 then -11.4 else 10, if side < 0 then -10 else 11.4
			split(box, "z", 7, x0, x1, 0, 0.35, -7, 7, STONE, STONE:Lerp(WHITE, 0.35), M.Slate)
		end)
	end

	for _, z in { -4.5, 2 } do
		piece("Lounge Area", "drevo", function(box)
			split(box, "x", 5, 12.5, 17.5, 0.7, 0.95, z, z + 2.4, PLANK, LOG, M.Wood)
			box(12.8, 13.2, 0, 0.7, z + 0.2, z + 2.2, LOG, M.Wood)
			box(16.8, 17.2, 0, 0.7, z + 0.2, z + 2.2, LOG, M.Wood)
		end)
		piece("Lounge Area", "latka", function(box)
			split(box, "x", 5, 12.6, 17.2, 0.95, 1.2, z + 0.1, z + 2.3, WHITE, RED, M.Fabric)
			box(17.2, 17.6, 0.95, 2.8, z + 0.1, z + 2.3, RED, M.Fabric)
		end)
	end
	piece("Lounge Area", "drevo", function(box)
		box(14.2, 15.6, 0, 0.4, -0.8, 0.6, STONE, M.Slate)
		box(14.75, 15.05, 0.4, 6.4, -0.25, 0.05, LOG, M.Wood)
	end)
	piece("Lounge Area", "latka", function(box)
		split(box, "x", 5, 11.7, 18.1, 6.2, 6.6, -3.3, 3.1, RED, WHITE, M.Fabric)
		split(box, "x", 3, 13, 16.8, 6.6, 7, -2, 1.8, RED, WHITE, M.Fabric)
		box(14.3, 15.5, 7, 7.4, -0.7, 0.5, RED, M.Fabric)
	end)
end

function BUILD.podzemni(piece)
	for i = 0, 3 do
		piece("Floor", "prkna", function(box)
			local x = -7 + i * 4.75
			planks(box, x, x + 4.75, -8, -7.8, -9, 9, "x", 4)
		end)
	end
	piece("Floor", "prkna", function(box)
		planks(box, -12, -7, -8, -7.8, 5, 9, "x", 4)
	end)
	piece("Floor", "prkna", function(box)
		stairs(box, -12, -9, 7, PLANK, PLANK:Lerp(LOG, 0.25), M.WoodPlanks)
	end)

	for _, z in { -8.6, -2, 4.3 } do
		piece("Posts and Beams", "drevo", function(box)
			box(-7, -6.3, -7.8, -2.3, z, z + 0.7, LOG, M.Wood)
			box(-7.2, -6.1, -7.8, -7.3, z - 0.15, z + 0.85, STONE, M.Slate)
		end)
		piece("Posts and Beams", "drevo", function(box)
			box(-7, 12, -2.3, -1.6, z, z + 0.7, LOG, M.Wood)
		end)
	end

	for _, x in { -7, 2.5 } do
		piece("Clay Walls", "hlina", function(box)
			clayWall(box, x, x + 9.5, -7.8, -1.6, -9, -8.65)
		end)
		piece("Clay Walls", "hlina", function(box)
			clayWall(box, x, x + 9.5, -7.8, -1.6, 8.65, 9)
		end)
	end
	piece("Clay Walls", "hlina", function(box)
		clayWall(box, -12, -7, -7.8, -1.6, 8.65, 9)
	end)
	for _, z in { -8.65, 0 } do
		piece("Clay Walls", "hlina", function(box)
			clayWall(box, 11.65, 12, -7.8, -1.6, z, z + 8.65)
		end)
	end

	piece("Furniture", "drevo", function(box)
		box(8, 11.2, -7.8, -6.9, -8, -2, LOG, M.WoodPlanks)
		box(8, 11.2, -7.8, -5.2, -8.4, -8, LOG, M.WoodPlanks)
	end)
	piece("Furniture", "latka", function(box)
		box(8.1, 11.1, -6.9, -6.4, -7.9, -2.1, WHITE, M.Fabric)
		box(8.05, 11.15, -6.5, -6.2, -5.6, -2.05, RED, M.Fabric)
		box(8.5, 10.7, -6.4, -6, -7.7, -6.4, WHITE, M.Fabric)
	end)
	piece("Furniture", "latka", function(box)
		split(box, "x", 5, -1.6, 5.6, -7.8, -7.7, -3, 3, RED, WHITE, M.Fabric)
	end)
	piece("Furniture", "prkna", function(box)
		planks(box, 0.5, 3.5, -5.6, -5.3, -1.5, 1.5, "x", 3)
		for _, x in { 0.6, 3 } do
			for _, z in { -1.4, 1 } do
				box(x, x + 0.4, -7.7, -5.6, z, z + 0.4, LOG, M.Wood)
			end
		end
	end)
	piece("Furniture", "drevo", function(box)
		for _, x in { -1.5, 4.2 } do
			box(x, x + 1.3, -6.5, -6.2, -0.6, 0.7, PLANK, M.Wood)
			box(x + 0.35, x + 0.95, -7.7, -6.5, -0.25, 0.35, LOG, M.Wood)
		end
	end)
	piece("Furniture", "prkna", function(box)
		for _, y in { -5.6, -4.1 } do
			box(10.6, 11.65, y, y + 0.25, 1, 7, PLANK, M.WoodPlanks)
		end
		box(10.8, 11.5, -5.35, -4.6, 1.6, 2.3, STONE, M.Slate)
		box(10.8, 11.5, -5.35, -4.4, 3.6, 4.3, RED, M.Slate)
		box(10.8, 11.5, -3.85, -3.1, 5, 5.7, TILE_A, M.Slate)
		box(10.8, 11.5, -3.85, -2.9, 2.6, 3.3, CLAY, M.Slate)
	end)
	piece("Furniture", "drevo", function(box)
		box(1.9, 2.1, -2.4, -1.6, -0.1, 0.1, LOG, M.Wood)
		lamp(box, 2, -2.7, 0)
		box(-9.6, -9.4, -2.4, -1.6, 6.9, 7.1, LOG, M.Wood)
		lamp(box, -9.5, -2.7, 7)
	end)

	for i = 0, 3 do
		piece("Roof", "prkna", function(box)
			local x = -7 + i * 4.75
			planks(box, x, x + 4.75, -1.6, -1, -9, 9, "x", 4)
		end)
	end
	piece("Roof", "prkna", function(box)
		planks(box, -12, -7, -1.6, -1, 5, 9, "x", 4)
	end)

	for i = 0, 3 do
		piece("Grass Roof", "drny", function(box)
			local x = -7 + i * 4.75
			split(box, "z", 8, x, x + 2.375, -1, 0, -9, 9, TURF, TURF:Lerp(WHITE, 0.05), M.Grass)
			split(box, "z", 8, x + 2.375, x + 4.75, -1, 0, -9, 9, TURF:Lerp(WHITE, 0.05), TURF, M.Grass)
		end)
	end
	piece("Grass Roof", "drny", function(box)
		split(box, "x", 2, -12, -7, -1, 0, 5, 7, TURF, TURF:Lerp(WHITE, 0.05), M.Grass)
		split(box, "x", 2, -12, -7, -1, 0, 7, 9, TURF:Lerp(WHITE, 0.05), TURF, M.Grass)
	end)

	piece("Camouflage", "drevo", function(box)
		for z = -9, 5, 3.5 do
			box(-7, -6.6, 0, 2, z, z + 0.4, LOG, M.Wood)
		end
		box(-6.95, -6.65, 1.5, 1.8, -9, 5.4, PLANK, M.Wood)
		box(-6.95, -6.65, 0.7, 1, -9, 5.4, PLANK, M.Wood)
	end)
	piece("Camouflage", "kamen", function(box)
		split(box, "y", 4, 8, 9.8, 0, 3.2, 5, 6.8, STONE, STONE:Lerp(WHITE, 0.2), M.Cobblestone)
		box(7.8, 10, 3.2, 3.6, 4.8, 7, STONE, M.Slate)
	end)
	piece("Camouflage", "drny", function(box)
		box(0, 2.8, 0, 1.5, -6, -3.4, Color3.fromRGB(70, 130, 60), M.Grass)
		box(0.4, 2.2, 1.5, 2.3, -5.5, -3.9, Color3.fromRGB(86, 146, 70), M.Grass)
		box(2.8, 4.2, 0, 1, -5.4, -4, Color3.fromRGB(86, 146, 70), M.Grass)
	end)
	piece("Camouflage", "drny", function(box)
		box(3, 5.2, 0, 1.3, 3, 5, Color3.fromRGB(86, 146, 70), M.Grass)
		box(3.4, 4.8, 1.3, 2, 3.4, 4.6, Color3.fromRGB(70, 130, 60), M.Grass)
	end)
end

function BUILD.tajny(piece)
	local floor = {
		{ -13, -3, -14, -5 }, { -3, 7, -14, -5 }, { 7, 18, -14, -5 },
		{ -18, -6, 5, 14 }, { -6, 6, 5, 14 }, { 6, 18, 5, 14 },
		{ -13, -6, -5, 5 }, { 6, 18, -5, 5 }, { -18, -13, -4, 5 },
	}
	for _, r in floor do
		piece("Pool Floor", "kachle", function(box)
			tiles(box, r[1], r[2], -6, r[3], r[4])
		end)
	end
	piece("Pool Floor", "kachle", function(box)
		stairs(box, -18, -14, 5, TILE_A, TILE_B, M.CeramicTiles)
	end)

	for _, x in { -18, -6, 6 } do
		piece("Pool Walls", "kamen", function(box)
			stoneWall(box, x, x + 12, -6, 0, -14, -13.7)
		end)
		piece("Pool Walls", "kamen", function(box)
			stoneWall(box, x, x + 12, -6, 0, 13.7, 14)
		end)
	end
	for _, z in { -13.7, 0 } do
		piece("Pool Walls", "kamen", function(box)
			stoneWall(box, -18, -17.7, -6, 0, z, z + 13.7)
		end)
		piece("Pool Walls", "kamen", function(box)
			stoneWall(box, 17.7, 18, -6, 0, z, z + 13.7)
		end)
	end
	piece("Pool Walls", "kamen", function(box)
		stoneWall(box, -6.3, 6.3, -5.8, 0.05, -5.3, -5)
	end)
	piece("Pool Walls", "kamen", function(box)
		stoneWall(box, -6.3, 6.3, -5.8, 0.05, 5, 5.3)
	end)
	piece("Pool Walls", "kamen", function(box)
		stoneWall(box, -6.3, -6, -5.8, 0.05, -5, 5)
	end)
	piece("Pool Walls", "kamen", function(box)
		stoneWall(box, 6, 6.3, -5.8, 0.05, -5, 5)
	end)

	for i = 0, 2 do
		piece("Bridge", "drevo", function(box)
			local z = 5 + i * 3.2
			box(-1.6, -1.2, 0.05, 0.3, z, z + 3.2, LOG, M.Wood)
			box(1.2, 1.6, 0.05, 0.3, z, z + 3.2, LOG, M.Wood)
			for k = 0, 3 do
				box(-1.9, 1.9, 0.3, 0.55, z + k * 0.8 + 0.05, z + k * 0.8 + 0.75, PLANK, M.Wood)
			end
		end)
	end

	piece("Log Cabin", "prkna", function(box)
		planks(box, -4.5, 4.5, 0, 0.3, -4, 3, "x", 6)
	end)
	local function logs(box, from, to, x0, x1, z0, z1)
		for y = from, to do
			box(x0, x1, 0.3 + y, 1.3 + y, z0, z1, if y % 2 == 0 then PLANK else LOG:Lerp(PLANK, 0.4), M.Wood)
		end
	end
	for _, rows in { { 0, 3 }, { 4, 6 } } do
		local from, to = rows[1], rows[2]
		piece("Log Cabin", "drevo", function(box)
			logs(box, from, to, -4.5, 4.5, -4, -3.4)
		end)
		piece("Log Cabin", "drevo", function(box)
			logs(box, from, to, -4.5, -3.9, -3.4, 3)
		end)
		piece("Log Cabin", "drevo", function(box)
			logs(box, from, to, 3.9, 4.5, -3.4, 3)
		end)
		piece("Log Cabin", "drevo", function(box)
			logs(box, from, math.min(to, 5), -3.9, -1.6, 2.4, 3)
			logs(box, from, math.min(to, 5), 1.6, 3.9, 2.4, 3)
			if to == 6 then
				logs(box, 6, 6, -3.9, 3.9, 2.4, 3)
			end
		end)
	end

	piece("Furniture", "drevo", function(box)
		box(-3.8, -0.8, 0.3, 1.1, -3.3, 1.6, LOG, M.WoodPlanks)
	end)
	piece("Furniture", "latka", function(box)
		box(-3.7, -0.9, 1.1, 1.6, -3.2, 1.5, WHITE, M.Fabric)
		box(-3.75, -0.85, 1.5, 1.8, -1.4, 1.55, RED, M.Fabric)
		box(-3.4, -1.2, 1.6, 2, -3.1, -2, WHITE, M.Fabric)
	end)
	piece("Furniture", "drevo", function(box)
		box(-0.1, 0.1, 6.6, 7.3, -0.6, -0.4, LOG, M.Wood)
		lamp(box, 0, 6.3, -0.5)
	end)

	for i = 0, 4 do
		piece("Straw Roof", "slama", function(box)
			split(box, "x", 6 - i, -5.6 + i * 1.1, 5.6 - i * 1.1, 7.3 + i * 0.9, 8.2 + i * 0.9, -5 + i * 0.95, 4 - i * 0.95, STRAW, STRAW:Lerp(LOG, 0.15), M.Sand)
		end)
	end
end

export type Piece = { stage: number, stageName: string, material: string, parts: { BasePart }, waits: { [BasePart]: BasePart }? }

-- Vrátí kusy stavby a názvy jejích částí v pořadí.
local function collect(run): ({ Piece }, { string })
	local pieces: { Piece }, stages: { string } = {}, {}
	run(function(stageName: string, material: string, assemble)
		local stage = table.find(stages, stageName)
		if not stage then
			table.insert(stages, stageName)
			stage = #stages
		end
		local parts = {}
		assemble(function(x0, x1, y0, y1, z0, z1, color, partMaterial)
			local part = Instance.new("Part")
			part.Name = "Dil"
			part.Anchored = true
			part.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
			part.CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
			part.Color = color
			part.Material = if material == "slama" then Enum.Material.Wood else partMaterial
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			table.insert(parts, part)
			return part
		end)
		table.insert(pieces, { stage = stage :: number, stageName = stageName, material = material, parts = parts })
	end)
	return pieces, stages
end

-- Dlouhé kusy starších staveb rozdělí na menší (přání majitele: z jednoho kamene nesmí být celá zeď).
-- Peníze a XP za stavbu zůstanou stejné, dělí je atribut Podil (čte KopaniServer).
local LONGEST: { [string]: number } = { kamen = 2.4, kachle = 2.6, slama = 3, prkna = 4.6 }
function Stavby.smaller(pieces: { Piece })
	local before, after = 0, 0
	for _, piece in pieces do
		local limit, list = LONGEST[piece.material], {}
		for _, part in piece.parts do
			before += 1
			local size, frame, color = part.Size, part.CFrame, part.Color
			local way = if size.X >= size.Y and size.X >= size.Z then Vector3.xAxis elseif size.Z >= size.Y then Vector3.zAxis else Vector3.yAxis
			local length = size:Dot(way)
			local count = if limit and #part:GetChildren() == 0 then math.max(1, math.round(length / limit)) else 1
			for i = 1, count do
				local item = if i == 1 then part else part:Clone()
				item.Size = size - way * (length - length / count)
				item.CFrame = frame * CFrame.new(way * ((i - 0.5) * length / count - length / 2))
				item.Color = if i % 2 == 0 then color:Lerp(Color3.new(0, 0, 0), 0.06) else color
				table.insert(list, item)
			end
		end
		piece.parts = list
		after += #list
	end
	for _, piece in pieces do
		for _, part in piece.parts do
			part:SetAttribute("Podil", before / after)
		end
	end
end

-- U staveb z plánků vrátí ještě třetí věc: díly, které se ukážou samy až s vodou.
function Stavby.build(id: string): ({ Piece }, { string }, { BasePart }?)
	if Stavby.LIST[id].plan then
		return Plany.build(id)
	end
	local pieces, stages = collect(BUILD[id])
	Stavby.smaller(pieces)
	return pieces, stages
end

-- První krok: čtyři kolíky v rozích budoucí jámy. Vypadají jako model z Blenderu (Kousky.koliky). Zapíchnou se rukou, zatloučou kladivem (ServerScriptService.Koliky).
local STAKE_SCALE, STAKE_FRAME = 1.5, CFrame.new(0, 1.05, 0) * CFrame.Angles(-math.pi / 2, 0, 0) -- špička míří do země
function Stavby.markers(id: string): ({ Piece }, { string })
	-- Rohy se berou podle toho, co se opravdu kope, ať kolíky sedí na bílé čáry.
	local r = { Stavby.WIDTH, Stavby.LENGTH, 0, 0 }
	for x = 0, Stavby.WIDTH - 1 do
		for z = 0, Stavby.LENGTH - 1 do
			if Stavby.depthAt(id, x, z) > 0 then
				r = { math.min(r[1], x), math.min(r[2], z), math.max(r[3], x + 1), math.max(r[4], z + 1) }
			end
		end
	end
	local halfW, halfL = Stavby.WIDTH / 2, Stavby.LENGTH / 2
	local model = script.Parent:WaitForChild("Kousky"):FindFirstChild("koliky")
	return collect(function(piece)
		for _, corner in { { r[1] - 0.6, r[2] - 0.6 }, { r[3] + 0.6, r[2] - 0.6 }, { r[3] + 0.6, r[4] + 0.6 }, { r[1] - 0.6, r[4] + 0.6 } } do
			piece("Place the Stakes", "koliky", function(box)
				local x, z = corner[1] - halfW, corner[2] - halfL
				local part = box(x - 0.32, x + 0.32, 0, 3, z - 0.32, z + 0.32, Color3.fromRGB(150, 98, 54), M.Wood)
				if model then
					part.Transparency, part.CastShadow = 1, false
					for _, template in model:GetChildren() do
						local mesh = template:Clone()
						mesh.Size = template.Size * STAKE_SCALE
						mesh.CFrame = CFrame.new(x, 0, z) * STAKE_FRAME * CFrame.new(template.Position * STAKE_SCALE) * template.CFrame.Rotation
						mesh.Anchored = true
						mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
						mesh.Parent = part
					end
				end
			end)
		end
	end)
end
return Stavby
