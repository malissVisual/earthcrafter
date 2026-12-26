-- Podzemní sídlo o dvou patrech kolem světlíku: ochoz, dvě schodiště, pokoje v hlíně a travnatá střecha.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local A, B = -5.4, -11.8 -- ochoz a dno
local X, Z = 17, 13 -- vnitřní polovina jámy
local HX, HZ = 9, 5.6 -- polovina světlíku
local G = 0.3

-- krystal: tři svítící hranoly z jednoho místa
local function crystal(b, x, z, floor, height, turn)
	for i, k in { 1, 0.7, 0.55 } do
		local h = height * k
		local lean = if i == 1 then 0.08 else 0.5
		local frame = CFrame.new(x, floor - 0.2, z) * CFrame.Angles(0, turn + i * 2.3, 0) * CFrame.Angles(lean, 0, 0)
		local part = b:box(v(h * 0.26, h, h * 0.26), frame * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0.8, 0), if i == 2 then Color3.fromRGB(120, 240, 236) else Color3.fromRGB(64, 214, 224), Enum.Material.Neon, false)
		part.Name, part.Transparency = "Krystal", 0.1
	end
end

return {
	id = "underground_mansion", name = "Multi-Level Underground Mansion", info = "Two floors under the grass around a sunny courtyard. Nobody would guess what is down here.",
	tier = 4, order = 4, price = 14000, points = 230,
	size = v(40, 20, 32), place = "land",
	stages = {
		{ name = "Dig the Upper Floor", need = { wood = 22, clay = 40 } },
		{ name = "Dig the Lower Floor", need = { clay = 44, wood = 14 } },
		{ name = "Lower Halls", need = { stone = 46, brick = 8 } },
		{ name = "Gallery", need = { wood = 74, iron = 8 } },
		{ name = "Two Staircases", need = { wood = 16, bamboo = 12, iron = 4 } },
		{ name = "Grass Roof", need = { wood = 30, leaves = 66, clay = 10 } },
		{ name = "Grand Entrance", need = { bamboo = 20, leaves = 36, stone = 14 } },
		{ name = "Courtyard Garden", need = { stone = 20, leaves = 22, iron = 6 } },
		{ name = "Mansion Furniture", need = { wood = 38, leaves = 12, iron = 12 } },
	},
	upgrades = {
		{
			name = "Crystal Spa", info = "Glowing crystals and a warm underground bath", price = 4600, need = { stone = 26, brick = 6, iron = 8 },
			build = function(b)
				P.ring(b, "stone_block", 9.6, 7.4, 16.4, 12.6, B, B + 1.5, { thick = 0.9, back = 0, seg = 3.4, skip = { back = true }, shades = P.STONE })
				local bath = b:box(v(6.8, 1.1, 5.2), CFrame.new(13, B + 0.55, 10), P.WATER, nil, false)
				bath.Name, bath.Transparency, bath.CanQuery = "Voda", 0.25, false
				P.splash(b, v(13, B + 1.2, 10), 4, 10)
				for i, c in { { 16.2, 6, 3 }, { 8.6, 12.2, 3.4 }, { 16.2, 3.6, 2 }, { 16.2, -7.4, 2.6 }, { -16.2, 12.2, 2.4 } } do
					crystal(b, c[1], c[2], B, c[3], i)
				end
				b:add("vine", P.at(16.6, B + 3.6, 8.6, 90), v(1.8, 4, 0.5))
				b:add("vine", P.at(16.6, B + 3.6, 11.6, 90), v(1.8, 4, 0.5))
				P.put(b, "lounger", 7.2, 9.6, B, 0, v(2.2, 2, 4))
				P.many(b, "planter", B, { { 6.8, 12.4, 0 } }, v(2.4, 1.8, 1))
				b:add("lantern", CFrame.new(13, A - 2, HZ))
			end,
		},
		{
			name = "Sky Dome", info = "A tall glass greenhouse roof over the courtyard", price = 5200, need = { iron = 26, brick = 10, bamboo = 12 },
			build = function(b)
				local e, top = 5, 10.6
				P.poles(b, 1, e + 0.3, { { -HX, -HZ }, { 0, -HZ }, { HX, -HZ }, { -HX, HZ }, { 0, HZ }, { HX, HZ } }, "log_post", 0.9)
				for _, z in { -HZ, HZ } do
					P.beam(b, v(-HX - 0.6, e, z), v(HX + 0.6, e, z), nil, 0.8)
				end
				-- skleněné tabule mezi trámy
				local long = math.sqrt(HZ * HZ + (top - e) ^ 2)
				for _, side in { -1, 1 } do
					for i = -1, 1 do
						local from, to = v(i * 5, e + 0.4, HZ * side), v(i * 5, top + 0.2, 0)
						local pane = b:box(v(4.7, 0.2, long), CFrame.lookAt((from + to) / 2, to), Color3.fromRGB(170, 230, 240), Enum.Material.Glass, false)
						pane.Name, pane.Transparency = "Sklo", 0.55
					end
					for _, x in { -2.5, 2.5 } do
						P.beam(b, v(x, e + 0.2, HZ * side), v(x, top, 0), nil, 0.5)
					end
				end
				P.beam(b, v(-HX - 0.8, top + 0.1, 0), v(HX + 0.8, top + 0.1, 0), nil, 0.8)
				for _, x in { -HX - 0.3, HX + 0.3 } do
					P.beam(b, v(x, e, -HZ), v(x, top, 0), nil, 0.6)
					P.beam(b, v(x, e, HZ), v(x, top, 0), nil, 0.6)
				end
			end,
		},
		{
			name = "Hill Garden", info = "A blooming garden with palms on top of your home", price = 3400, need = { leaves = 24, stone = 8, wood = 2 },
			build = function(b)
				P.put(b, "palm", 13.6, 8.6, G + 2.4, 0, v(9, 13, 9))
				P.put(b, "palm", -14.2, 8, G + 2.4, 60, v(8, 11, 8))
				P.many(b, "bush", G + 2.4, { { 11.4, 11, 0 }, { -11.6, 10.4, 50 }, { 13, -6.6, 20 }, { -13, -6.6, 80 } }, v(3, 2.8, 3))
				P.many(b, "flower", G + 2.4, { { 9.6, 8.6, 0 }, { -10, 8, 30 }, { 11.6, -4, 60 }, { -11.4, -3.6, 0 }, { 15, 1, 20 }, { -15, 1.4, 70 }, { 12, 6.6, 0 }, { -12, 6, 40 } })
				P.many(b, "boulder", G + 2, { { 15.4, 5, 0 }, { -15.6, 4.4, 60 } }, v(2.2, 1.8, 2))
				P.many(b, "planter", 1.9, { { 6.4, 7, 0 }, { -6.4, 7, 0 } }, v(2.6, 1.8, 1))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, -X, -Z, 0, Z, A - 0.6, 0, 1.2)
		P.dig(b, 0, -Z, X, Z, A - 0.6, 0, 1.2)
		P.pitWall(b, -X, -Z, X, Z, A, 0.95, { seg = 5.6, ext = 0.8, cuts = { front = { { -3.4, 3.4 } } } })
		b:stage(2)
		P.dig(b, -X, -Z, 0, Z, B - 0.2, A - 0.6, 1.2)
		P.dig(b, 0, -Z, X, Z, B - 0.2, A - 0.6, 1.2)
		P.pitWall(b, -X, -Z, X, Z, B, A, { seg = 5.6, ext = 0.8 }) -- ext: stěny se v rozích potkají, jinak je škvírou vidět hlína
		b:stage(3)
		P.floor(b, "stone_tile", -X, -Z, X, Z, B, 6.2)
		-- příčky dole
		P.poles(b, B, 1, { { -HX, -HZ }, { 0, HZ }, { HX, -HZ }, { -HX, HZ }, { HX, HZ } }, "log_post", 1.1)
		P.poles(b, B, A - 0.4, { { -HX, 0 }, { HX, 0 } }, "log_post", 1)
		b:stage(4)
		P.deck(b, "plank_floor", { -X, -Z, X, Z }, { -HX, -HZ, HX, HZ }, A, 5)
		for _, z in { -HZ, HZ } do
			P.beam(b, v(-X, A - 0.9, z), v(X, A - 0.9, z), nil, 0.9)
		end
		for _, x in { -HX, HX } do
			P.beam(b, v(x, A - 0.9, -Z), v(x, A - 0.9, Z), nil, 0.9)
		end
		P.rail(b, v(HX, A, HZ), v(-HX, A, HZ), nil, nil, 3.8)
		P.rail(b, v(-HX, A, -1.6), v(-HX, A, HZ), nil, nil, 3.6)
		P.rail(b, v(HX, A, -1.6), v(HX, A, HZ), nil, nil, 3.6)
		P.rail(b, v(5.4, A, -HZ), v(-5.4, A, -HZ), nil, nil, 3.6)
		b:stage(5)
		-- z trávníku na ochoz
		P.floor(b, "stone_tile", -3.4, -15.4, 3.4, -12.8, G, 3.4)
		P.put(b, "stone_block", 0, -15, -1.6, 0, v(7, 1.7, 1), P.STONE[1]) -- schová propadlou trávu pod prahem
		P.line(b, "clay_wall", 3.4, -Z, -3.4, -Z, A, -0.35, { shades = P.CLAY, back = 0.4, seg = 3.4 }) -- pod schody, jinak je tam vidět hlína
		P.stairs(b, "stone_stairs", 0, -6.9, A, G, 180, 5.6, 6)
		P.stairRail(b, 0, -6.9, A, G, 180, 5.6, 6, 1)
		P.stairRail(b, 0, -6.9, A, G, 180, 5.6, 6, -1)
		-- z ochozu na dno, dvě ramena
		for _, x in { -7.2, 7.2 } do
			P.stairs(b, "plank_stairs", x, 1.4, B, A, 180, 3, 7)
			P.stairRail(b, x, 1.4, B, A, 180, 3, 7, if x < 0 then 1 else -1)
		end
		b:stage(6)
		-- stropní trámy a travnatý kopec se světlíkem
		for _, x in { -13, -HX, HX, 13 } do
			P.beam(b, v(x, 0.4, -Z - 0.6), v(x, 0.4, Z + 0.6), nil, 0.9)
		end
		for _, z in { -HZ, HZ } do
			P.beam(b, v(-X - 0.6, 0.9, z), v(X + 0.6, 0.9, z), nil, 0.9)
		end
		local T1, T2 = 1.9, 2.9
		P.floor(b, "turf_roof", HX, -Z - 0.8, X + 0.8, Z + 0.8, T1, 6)
		P.floor(b, "turf_roof", -X - 0.8, -Z - 0.8, -HX, Z + 0.8, T1, 6)
		P.floor(b, "turf_roof", -HX, HZ, HX, Z + 0.8, T1, 6)
		P.floor(b, "turf_roof", 10.6, -10.8, 16.2, 11.4, T2, 5.6)
		P.floor(b, "turf_roof", -16.2, -10.8, -10.6, 11.4, T2, 5.6)
		P.rim(b, -X, -Z, X, Z, 0, { cuts = { front = { { -3.6, 3.6 } } }, seg = 6 })
		b:stage(7)
		P.poles(b, G, 8.4, { { -3.8, -14.4 }, { 3.8, -14.4 } }, nil, 1)
		P.beam(b, v(-5.2, 7, -14.4), v(5.2, 7, -14.4), nil, 0.9)
		P.beam(b, v(-4.4, 5.9, -14.4), v(4.4, 5.9, -14.4), nil, 0.6)
		P.gable(b, -5.4, -15.7, 5.4, -13.1, 7.4, 9.4, "x", 1, { seg = 4 })
		-- čajový altán na kopci za dvorkem
		P.floor(b, "plank_floor", -4.6, 7.4, 4.6, 13, 2.3, 4.6)
		P.poles(b, 1.4, 10.2, { { -4, 7.9 }, { 4, 7.9 }, { -4, 12.5 }, { 4, 12.5 } }, nil, 0.9)
		P.rail(b, v(4, 2.3, 7.9), v(-4, 2.3, 7.9), nil, nil, 4)
		P.hip(b, { -5.8, 6.2, 5.8, 14.2 }, { -2, 10.2, 2, 10.2 }, 7.4, 12.6, 2, { seg = 4.4 })
		P.put(b, "bench", 0, 11.8, 2.3, 0)
		P.many(b, "stone_block", G - 0.2, { { -4.8, -15, 0 }, { 4.8, -15, 0 } }, v(1.6, 1.6, 1.6))
		b:stage(8)
		-- dvorek
		P.ring(b, "stone_block", -2.4, 0.4, 2.4, 4.4, B, B + 1, { thick = 0.8, back = 0.1, seg = 2.4, ext = 0.8, shades = P.STONE })
		P.put(b, "palm", 0, 2.4, B + 0.2, 20, v(8.4, 13, 8.4))
		P.many(b, "fern", B + 0.3, { { 1.4, 1.4, 0 }, { -1.4, 3.4, 40 } }, v(2, 1.6, 2))
		P.many(b, "flower", B + 0.3, { { -1.4, 1.4, 0 }, { 1.4, 3.4, 40 } }, v(1.3, 1.3, 1.3))
		b:add("vine", P.at(4.6, A - 2.2, HZ + 0.1, 0), v(2, 3.6, 0.5))
		b:add("vine", P.at(-4.6, A - 2.2, HZ + 0.1, 0), v(2, 3.6, 0.5))
		P.many(b, "planter", A, { { 2.6, HZ + 1, 0 }, { -2.6, HZ + 1, 0 } }, v(2.6, 1.8, 1))
		P.many(b, "bush", 0, { { 18.6, -14.8, 0 }, { -18.6, -14.8, 40 }, { 8.6, -15.2, 0 }, { -8.6, -15.2, 40 } }, v(2.6, 2.4, 2.6))
		P.many(b, "flower", 0, { { 6.6, -15.2, 0 }, { -6.6, -15.2, 40 }, { 12.8, -15.2, 0 }, { -12.8, -15.2, 80 } })
		b:stage(9)
		-- ochoz: ložnice vlevo, pokoj hosta vpravo, salonek vzadu
		P.put(b, "bed", 14.4, 9.6, A, 0, v(4.4, 3, 6))
		P.put(b, "shelf", 16.4, 4, A, 90)
		P.put(b, "bed", -14.4, 9.6, A, 0, v(4.4, 3, 6))
		P.put(b, "shelf", -16.4, 4, A, -90)
		P.put(b, "sofa", 0, 11.8, A, 0)
		P.put(b, "rug", 0, 9, A, 0, v(6, 0.15, 3))
		P.put(b, "table", 14.6, -9, A, 90)
		P.many(b, "chair", A, { { 12.4, -9, 90 }, { 14.6, -11.8, 180 } })
		P.put(b, "hammock", -13.6, -8.6, A, 30, v(6, 3, 2))
		-- dole: kuchyň, sklad a svatyně
		P.put(b, "furnace", -14.6, 11, B, 0, v(4, 5, 3.4))
		P.put(b, "table", -12.4, 5.4, B, 0)
		P.many(b, "bench", B, { { -12.4, 3.2, 0 } })
		P.put(b, "shelf", -10.4, 12.2, B, 0)
		P.many(b, "barrel", B, { { -16, -11.6, 0 }, { -13.8, -11.8, 30 } })
		P.many(b, "chest", B, { { -11, -11.8, 0 }, { -16, -8.4, -90 } })
		P.put(b, "shelf", -16.4, -4.6, B, -90)
		P.put(b, "stone_block", 0, 11.4, B, 0, v(4.4, 1.2, 2.4), P.STONE[1])
		P.put(b, "statue", 0, 11.6, B + 1.1, 0, v(2.4, 3.8, 1.8))
		P.put(b, "totem", 13.6, -11.4, B, 0, v(2, 5, 2))
		P.put(b, "sofa", 13.6, -5.6, B, 0)
		b:add("torch", CFrame.new(-3, B + 3.6, 12.6), v(0.7, 3, 0.7))
		b:add("torch", CFrame.new(3, B + 3.6, 12.6), v(0.7, 3, 0.7))
		for _, p in { { HX, A - 1.9, -HZ - 0.4 }, { -HX, A - 1.9, -HZ - 0.4 }, { 13, -0.8, 5.6 }, { -13, -0.8, 5.6 }, { 13, -0.8, -5.6 }, { -13, -0.8, -5.6 }, { 0, 5, -14.4 } } do
			b:add("lantern", CFrame.new(p[1], p[2], p[3]))
		end
		P.use(b, "bed", 11, 8.6, A, -90)
		P.use(b, "guest", -11, 8.6, A, 90)
		P.use(b, "kitchen", -14.6, 7.8, B, 180)
		P.use(b, "storage", -12.4, -8.4, B, 0)
		P.use(b, "shrine", 0, 8, B, 180)
		P.use(b, "lookout", 0, 9.6, 2.3, 0)
	end,
}
