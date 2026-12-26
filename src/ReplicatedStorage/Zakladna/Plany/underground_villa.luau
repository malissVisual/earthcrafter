-- Podzemní vila: travnatý kopec se skleněným světlíkem, pod ním hala a dvě křídla.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local F = -5.8
local X1, Z1, X2, Z2 = -12, -3.6, 12, 9
local SKY = { -4, -0.4, 4, 7.6 } -- otvor světlíku

return {
	id = "underground_villa", name = "Underground Villa", info = "A green hill hides a bright hall, bedrooms and a kitchen. Friends can stay the night.",
	tier = 3, order = 2, price = 1400, points = 70,
	size = v(28, 14, 22), place = "land",
	stages = {
		{ name = "Dig the Hall", need = { wood = 16, rope = 8 } },
		{ name = "Dig Deeper", need = { wood = 8, clay = 20 } },
		{ name = "Entrance Stairs", need = { stone = 10, clay = 6 } },
		{ name = "Floors and Rooms", need = { wood = 12, stone = 14, clay = 10 } },
		{ name = "Roof Beams", need = { wood = 22 } },
		{ name = "Grass Hill", need = { leaves = 40, clay = 30 } },
		{ name = "Glass Skylight", need = { wood = 16, iron = 10 } },
		{ name = "Home Comforts", need = { wood = 26, leaves = 18, iron = 6 } },
	},
	upgrades = {
		{
			name = "Hilltop Terrace", info = "Sun loungers and a view on top of the hill", price = 500, need = { bamboo = 24, wood = 6, rope = 4 },
			build = function(b)
				P.floor(b, "plank_floor", 5.6, -1.6, 12.6, 8.6, 3.95, 3.6)
				P.rail(b, v(12.6, 3.9, -1.4), v(12.6, 3.9, 8.6), nil, nil, 5)
				P.rail(b, v(12.6, 3.9, 8.6), v(5.8, 3.9, 8.6), nil, nil, 3.5)
				P.rail(b, v(5.8, 3.9, 8.6), v(5.8, 3.9, 1.4), nil, nil, 3.6)
				P.put(b, "lounger", 10.8, 4.6, 3.95, 0)
				P.put(b, "lounger", 7.6, 4.6, 3.95, 0)
				P.put(b, "parasol", 9.2, 6.6, 3.95, 0, v(6, 6.6, 6))
				P.put(b, "planter", 10.8, -0.9, 3.95, 0, v(3.2, 2.2, 1.3))
				b:add("lantern", CFrame.new(12.4, 7.2, -1.4), v(0.8, 1.4, 0.8))
				P.use(b, "lookout", 8, 1.2, 3.95, 0)
			end,
		},
		{
			name = "Royal Entrance", info = "A stone arch with guardians and fire bowls", price = 600, need = { stone = 22, iron = 4 },
			build = function(b)
				P.put(b, "stone_arch", 0, -9.6, 0, 0, v(8.4, 8, 1.6))
				P.put(b, "statue", -5.8, -8.6, 0, 0, v(3, 6.6, 3))
				P.put(b, "statue", 5.8, -8.6, 0, 0, v(3, 6.6, 3))
				P.put(b, "brazier", -8.6, -8.8, 0, 0, v(2, 2.9, 2))
				P.put(b, "brazier", 8.6, -8.8, 0, 0, v(2, 2.9, 2))
				P.floor(b, "stone_tile", -10, -11, -2.4, -7, 0.12, 4)
				P.floor(b, "stone_tile", 2.4, -11, 10, -7, 0.12, 4)
				for _, x in { -3.4, 3.4 } do
					P.put(b, "stone_block", x, -7.8, 0, 90, v(2.4, 1.2, 1.2))
					b:add("vine", P.at(x, 5.6, -10.5), v(1.4, 4, 0.5))
				end
			end,
		},
		{
			name = "Palm Crown", info = "Palms grow on the hill, a hammock swings between them", price = 450, need = { leaves = 24, rope = 6, wood = 4 },
			build = function(b)
				P.put(b, "palm", -11.6, 7, 2.6, 0, v(5.8, 9.6, 5.8))
				P.put(b, "palm", -11.6, -0.6, 2.6, 0, v(5.4, 8.6, 5.4))
				b:add("hammock", P.at(-11.5, 5.2, 3.2, 90), v(7.4, 3.2, 2.2))
				P.many(b, "bush", 3.5, { { -7.4, 7.6, 0 }, { -6.6, 0.4, 50 } })
				P.many(b, "fern", 3.5, { { -8.6, 3.4, 20 }, { -7, 5.4, 70 }, { -9.6, -0.2, 0 } })
				P.many(b, "flower", 3.5, { { -6, 3, 0 }, { -9, 5.8, 30 }, { -7.8, 1.6, 60 }, { -10, 8.2, 80 } })
				P.many(b, "flower", 1.8, { { 4, -3.8, 0 }, { -4, -3.8, 40 }, { 7.6, -3.9, 20 }, { -7.6, -3.9, 70 } })
				b:add("lantern", CFrame.new(-5, 4.2, 9.2))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, X1, Z1, X2, Z2, -3, 0, 1.2)
		b:dig(v(0, -1.5, -7.8), v(6, 3, 5.6))
		P.pitWall(b, X1, Z1, X2, Z2, -3, 0.2, { ext = 0.8, cuts = { front = { { -2.2, 2.2 } } } }) -- ext: stěny se v rozích potkají, jinak je škvírou vidět hlína
		for _, side in { { -2.2, -10, -3.8 }, { 2.2, -3.8, -10 } } do
			P.line(b, "clay_wall", side[1], side[2], side[1], side[3], F, 0.2, { shades = P.CLAY, back = 0.4, seg = 3.2 })
		end
		b:stage(2)
		P.dig(b, X1, Z1, X2, Z2, -6.6, -3, 1.2)
		b:dig(v(0, -4.8, -7.8), v(6, 3.6, 5.6))
		P.pitWall(b, X1, Z1, X2, Z2, F - 0.3, -3, { ext = 0.8, cuts = { front = { { -2.2, 2.2 } } } })
		b:stage(3)
		P.stairs(b, "stone_stairs", 0, -3.6, F, 0, 180, 4.4, 6.4)
		P.stairFill(b, 0, -3.6, F, 0, 180, 4.4, 6.4)
		b:add("stone_tile", CFrame.new(0, -0.1, -10.5), v(4.4, 0.3, 1.2))
		P.put(b, "stone_block", 0, -10.55, -1.7, 0, v(4.4, 1.5, 0.8), P.STONE[1]) -- schová propadlou trávu pod prahem
		P.poles(b, 0, 4, { { -2.8, -7.4 }, { 2.8, -7.4 } }, "log_post", 0.9)
		P.put(b, "clay_edge", -2.7, -8.9, 0, 90, v(2.4, 1.2, 1.1))
		P.put(b, "clay_edge", 2.7, -8.9, 0, 90, v(2.4, 1.2, 1.1))
		b:stage(4)
		P.floor(b, "stone_tile", -5, Z1, 5, Z2, F, 5)
		P.floor(b, "plank_floor", X1, Z1, -5, Z2, F, 6)
		P.floor(b, "plank_floor", 5, Z1, X2, Z2, F, 6)
		for _, x in { -5.2, 5.2 } do
			P.line(b, "clay_wall", x, Z1, x, Z2, F, 0.2, { seg = 4.6, shades = P.CLAY, cut = { { 0.6, 4.6 } } })
			P.poles(b, F, 0.2, { { x, 0.4 }, { x, 4.8 } }, "log_post", 1.1)
		end
		b:stage(5)
		for _, z in { -3.4, SKY[2], SKY[4] + 0.2 } do
			P.beam(b, v(-12.8, 0.65, z), v(12.8, 0.65, z), "log_beam", 0.9)
		end
		for _, x in { -8.6, 8.6 } do
			P.beam(b, v(x, 0.6, -4.4), v(x, 0.6, 10), "log_beam", 0.8)
		end
		for _, x in { SKY[1], SKY[3] } do
			P.beam(b, v(x, 0.65, -0.4), v(x, 0.65, 7.8), "log_beam", 0.9)
		end
		b:stage(6)
		P.ring(b, "clay_edge", -13.2, -4.4, 13.2, 10.2, -0.1, 1.1, { out = true, back = 0, seg = 5.6, cuts = { front = { { -2.4, 2.4 } } } })
		P.deck(b, "turf_roof", { -13.7, -4.8, 13.7, 10.7 }, SKY, 1.95, 4.6)
		P.floor(b, "turf_roof", -13, -3.4, -4.8, 10, 2.8, 4.6)
		P.floor(b, "turf_roof", 4.8, -3.4, 13, 10, 2.8, 4.6)
		P.floor(b, "turf_roof", -11.8, -1.6, -5.6, 8.8, 3.6, 5.2)
		P.floor(b, "turf_roof", 5.6, -1.6, 11.8, 8.8, 3.6, 5.2)
		b:stage(7)
		P.poles(b, 1, 5, { { -4, -0.4 }, { 4, -0.4 }, { -4, 7.6 }, { 4, 7.6 } }, "log_post", 0.8)
		P.ring(b, "bamboo_beam", -4, -0.4, 4, 7.6, 4.7, 5.3, { seg = 8 })
		P.gable(b, -4.4, -1.2, 4.4, 8.4, 5, 8, "z", 1, { id = "bamboo_roof", lift = 0, slats = 3, seg = 20, inset = 0.8, ends = { false, false } })
		-- sklo ve střeše i ve stěnách světlíku
		local glass = Color3.fromRGB(190, 236, 240)
		for _, side in { { v(8, 2.6, 0.15), v(0, 3.4, -0.4) }, { v(8, 2.6, 0.15), v(0, 3.4, 7.6) }, { v(0.15, 2.6, 8), v(-4, 3.4, 3.6) }, { v(0.15, 2.6, 8), v(4, 3.4, 3.6) } } do
			local pane = b:box(side[1], CFrame.new(side[2]), glass, Enum.Material.Glass, true)
			pane.Transparency, pane.CastShadow = 0.6, false
		end
		b:stage(8)
		P.gable(b, -3.9, -8.6, 3.9, -4, 3.7, 6, "z", 1, { slats = 1, inset = 0.9, ends = { true, false } })
		P.put(b, "palm", 0, 6.9, F, 0, v(6.4, 9.6, 6.4))
		P.put(b, "planter", -3, 8, F, 0, v(3.6, 2, 1.4))
		P.put(b, "planter", 3, 8, F, 0, v(3.6, 2, 1.4))
		P.put(b, "rug", 0, 2.6, F, 90, v(6, 0.12, 5))
		P.put(b, "sofa", -3.2, -1.7, F, 90, v(3.4, 2.4, 2.2))
		P.put(b, "table", 0, 3, F, 0, v(3, 1.5, 2))
		P.put(b, "bed", 10, 6, F, 0, v(3.4, 2.1, 5.6))
		P.put(b, "bed", 6.9, 6.6, F, 0, v(2.2, 1.9, 4.4))
		P.put(b, "chest", 10.6, -2.4, F, 180)
		P.put(b, "shelf", 7.4, -2.8, F, 180, v(3.4, 4.6, 1.2))
		P.put(b, "table", -10.4, 2.6, F, 90, v(4.6, 2.6, 2.6))
		P.put(b, "bench", -8.4, 2.6, F, 90, v(3.6, 1.5, 0.9))
		P.put(b, "shelf", -9, 8.3, F, 0, v(5, 5, 1.2))
		P.put(b, "barrel", -11, -2.4, F)
		P.put(b, "crate", -8.6, -2.4, F, 10)
		P.pole(b, -10, 8.2, 2.6, 7.6, "stone_pillar", 1.6)
		for _, l in { { 0, -0.6, -0.2 }, { -8.6, -0.5, 3 }, { 8.6, -0.5, 3 }, { -2.6, 2.9, -8.1 } } do
			b:add("lantern", CFrame.new(l[1], l[2], l[3]))
		end
		b:add("torch", CFrame.new(-4.7, F + 3.8, 5.4))
		b:add("torch", CFrame.new(4.7, F + 3.8, 5.4))
		P.many(b, "bush", 1.8, { { -5.4, -3.9, 0 }, { 5.6, -3.9, 40 } }, v(3, 2.4, 2.6))
		P.many(b, "fern", 0, { { -5, -6.4, 0 }, { 5, -6.6, 60 }, { -9, -6.2, 20 }, { 9, -6.4, 0 } })
		P.use(b, "bed", 9, 1.6, F, 180)
		P.use(b, "guest", 6.9, 2.4, F, 180)
		P.use(b, "kitchen", -9.4, 6.4, F, 180)
		P.use(b, "storage", 9.6, 0.4, F, 0)
	end,
}
