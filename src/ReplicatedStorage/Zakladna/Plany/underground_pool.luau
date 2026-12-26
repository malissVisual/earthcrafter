-- Dům s bazénem pod zemí (předloha 02/05): hliněný dvůr, vlevo schody, vzadu dvě ložnice, vpravo bazén.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local F = -5.8 -- podlaha dvora
local X1, Z1, X2, Z2 = -10, -8, 10, 8 -- vnitřní líc jámy
local POOL = { -8.8, -6.6, -0.8, 1.4 }

return {
	id = "underground_pool", name = "Underground Pool House", info = "A sunken clay courtyard with a turquoise pool. Swim and sleep below the jungle floor.",
	tier = 3, order = 1, price = 1000, points = 60,
	size = v(24, 8, 20), place = "land",
	stages = {
		{ name = "Dig the Courtyard", need = { wood = 14, rope = 6 } },
		{ name = "Dig Deeper", need = { wood = 10, clay = 14 } },
		{ name = "Clay Stairs", need = { clay = 8, stone = 8 } },
		{ name = "Pool Basin", need = { stone = 14, brick = 12 } },
		{ name = "Stone Floor", need = { stone = 20 } },
		{ name = "Sleeping Alcoves", need = { wood = 20, rope = 6, leaves = 6 } },
		{ name = "Water and Torches", need = { wood = 7, iron = 3 } },
		{ name = "Garden Rim", need = { leaves = 40, clay = 16 } },
	},
	upgrades = {
		{
			name = "Thatched Loggia", info = "A big leaf roof over the bedrooms", price = 400, need = { bamboo = 30, leaves = 26, rope = 8 },
			build = function(b)
				P.poles(b, 0, 2.2, { { -10.4, 9.4 }, { 0.4, 9.4 }, { 10.4, 9.4 } }, nil, 0.8)
				P.poles(b, 0, 2.2, { { -8.8, 4 }, { 0.3, 4 }, { 9.4, 4 } }, nil, 0.8)
				P.gable(b, -11.4, 2.4, 11.4, 9.7, 2.1, 5.8, "x", 2, { slats = 3, inset = 1.4 })
				P.beam(b, v(-10.4, 2.1, 4), v(10.4, 2.1, 4), nil, 0.7)
				b:add("lantern", CFrame.new(0.3, 1.1, 3.2))
			end,
		},
		{
			name = "Rock Waterfall", info = "Fresh water falls right into the pool", price = 500, need = { stone = 20, clay = 8, iron = 4 },
			build = function(b)
				for _, r in { { -11, 0.9, -5.4, 2.6, 2.6, 2.8 }, { -11.1, 0.9, 0.2, 2.6, 2.4, 2.8 }, { -11.2, 1.2, -2.6, 2.2, 3, 3.4 }, { -11.3, 3.4, -2.6, 2, 1.6, 4.6 }, { -11.2, 3, -4.9, 2, 2, 2 }, { -11.2, 2.8, 0, 2, 1.8, 2 } } do
					b:add("boulder", P.at(r[1], r[2], r[3], r[2] * 40 % 9 - 4), v(r[4], r[5], r[6]))
				end
				b:add("water_chute", P.at(-10.1, 2.9, -2.6, 90), v(2.6, 0.8, 1.8))
				P.fall(b, v(-10.9, 3.1, -2.6), v(-9.2, 3, -2.6), 1.9, 0.3)
				P.fall(b, v(-9.2, 3.1, -2.6), v(-8, -6.6, -2.6), 1.9, 0.4)
				P.splash(b, v(-7.9, -6.4, -2.6), 2.4)
				P.many(b, "fern", 0.2, { { -11, -7.2, 20 }, { -11, 2, 70 } }, v(2.2, 1.6, 2.2))
				P.many(b, "flower", 2.1, { { -11, -5.4, 0 }, { -11, 0.3, 50 } }, v(1.2, 1.2, 1.2))
				b:add("vine", P.at(-9.7, -2, -5.2, -90))
				b:add("vine", P.at(-9.7, -2, 0, -90))
			end,
		},
		{
			name = "Terrace Railing", info = "A railing all around and lights for the evening", price = 350, need = { bamboo = 20, rope = 10, iron = 2 },
			build = function(b)
				P.rail(b, v(-10.7, 0.3, -8.8), v(5.9, 0.3, -8.8), "rope_railing")
				P.rail(b, v(10.7, 0.3, -8.8), v(10.7, 0.3, 8.8), "rope_railing")
				P.rail(b, v(-10.7, 0.3, 2), v(-10.7, 0.3, 8.8), "rope_railing")
				P.poles(b, 0, 4.4, { { 6.3, -9.2 }, { 10.7, -9.2 } }, nil, 0.7)
				P.beam(b, v(5.7, 4.4, -9.2), v(11.3, 4.4, -9.2), nil, 0.7)
				b:add("lantern", CFrame.new(7.2, 3.4, -9.2), v(0.8, 1.4, 0.8))
				b:add("lantern", CFrame.new(9.8, 3.4, -9.2), v(0.8, 1.4, 0.8))
				P.put(b, "lounger", 2.6, -5.6, F, 90, v(2.2, 2, 5))
				P.use(b, "guest", 3.2, -3.4, F, 0)
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, X1, Z1, X2, Z2, -3, 0, 1.2)
		P.pitWall(b, X1, Z1, X2, Z2, -3, -0.2, { ext = 0.8 }) -- ext: stěny se v rozích potkají, jinak je škvírou vidět hlína
		b:stage(2)
		P.dig(b, X1, Z1, X2, Z2, -6.6, -3, 1.2)
		P.pitWall(b, X1, Z1, X2, Z2, F - 0.3, -3, { ext = 0.8 })
		b:stage(3)
		P.stairs(b, "stone_stairs", 8.3, -1.6, F, 0, 180, 3.4, 6.4)
		P.stairFill(b, 8.3, -1.6, F, 0, 180, 3.4, 6.4)
		b:add("stone_tile", CFrame.new(8.3, -0.1, -8.9), v(3.4, 0.3, 1.8))
		P.line(b, "clay_wall", 6.2, -1.6, 6.2, -4.8, F, F + 3.8, { seg = 3.2, shades = P.CLAY })
		P.line(b, "clay_wall", 6.2, -4.8, 6.2, -8, F, 0.7, { seg = 3.2, shades = P.CLAY })
		P.line(b, "clay_edge", 6.2, -1.4, 6.2, -4.8, F + 3.8, F + 4.4, { seg = 3.4, thick = 1.1 })
		P.line(b, "clay_edge", 6.2, -4.8, 6.2, -8.2, 0.7, 1.3, { seg = 3.4, thick = 1.1 })
		b:stage(4)
		P.pool(b, POOL[1], POOL[2], POOL[3], POOL[4], F, -10.6, { seg = 4 })
		b:stage(5)
		P.floor(b, "stone_tile", 0.6, Z1, X2, 2.8, F, 3.6)
		P.floor(b, "stone_tile", X1, 2.8, X2, Z2, F, 3.6)
		b:stage(6)
		P.poles(b, F, F + 5.8, { { 9.4, 4 }, { 1.2, 4 }, { -0.6, 4 }, { -8.8, 4 } }, "log_post", 1.1)
		for _, x in { 5.3, -4.7 } do
			P.beam(b, v(x - 4.9, F + 5.6, 4), v(x + 4.9, F + 5.6, 4), "log_beam", 0.9)
			P.beam(b, v(x - 4.4, F + 5.6, 7.7), v(x + 4.4, F + 5.6, 7.7), "log_beam", 0.8)
			b:add("canopy", CFrame.new(x, F + 6.3, 5.8), v(8.4, 1.1, 4.6))
			P.put(b, "bed", x, 6.1, F, 90, v(3.4, 2, 6.8))
			b:add("lantern", CFrame.new(x, F + 4.5, 4))
		end
		P.put(b, "crate", 0.3, 6.6, F, 8, v(1.8, 1.8, 1.8))
		P.put(b, "pot", 0.3, 3.2, F)
		P.use(b, "bed", 5.3, 3.2, F, 180)
		P.use(b, "bed", -4.7, 3.4, F, 180)
		b:stage(7)
		P.water(b, POOL[1], POOL[2], POOL[3], POOL[4], F - 0.8, -10.6)
		b:add("torch", CFrame.new(6.2, F + 5.9, -3.2))
		b:add("torch", CFrame.new(6.2, 2.8, -6.6))
		b:add("torch", CFrame.new(9.8, F + 3.6, 1.2))
		b:add("torch", CFrame.new(-9.8, F + 3.6, 2.2))
		b:add("torch", CFrame.new(0.2, F + 3.6, -7.8))
		P.use(b, "swim", 1.6, -2.6, F, 90)
		b:stage(8)
		P.rim(b, X1, Z1, X2, Z2, 0, { cuts = { front = { { 6.6, 10.2 } } } })
		P.put(b, "palm", -9.3, -7.2, F, 0, v(6.2, 12, 6.2))
		P.put(b, "rug", 3.2, 0.6, F, 0, v(4.8, 0.12, 3.4))
		P.put(b, "table", 3.2, -5.6, F, 0, v(4, 2.4, 2.2))
		P.put(b, "bench", 3.2, -3.6, F, 0, v(3.6, 1.5, 1.1))
		P.put(b, "bench", 3.2, -7.4, F, 0, v(3.6, 1.5, 1))
		P.many(b, "pot", F, { { 9.3, 2.9 }, { -9.3, 3.4 }, { 5.2, -0.6 } })
		P.many(b, "fern", 0.4, { { 11, 3, 10 }, { -11, 7, 40 }, { 4, 9.2, 70 }, { -6, -9.2, 0 }, { 11, -5, 30 } }, v(2.6, 1.8, 2.6))
		P.many(b, "bush", 0.3, { { 10.6, 8.6, 10 }, { -4, 8.8, 50 }, { 1.5, -9, 20 } }, v(3, 2.4, 3))
		P.many(b, "flower", 0.5, { { -8.4, 9, 0 }, { 11, 0, 40 }, { -2, -9.2, 80 } })
		for _, w in { { -1.6, 7.75, 0 }, { 9.75, 5.6, 90 }, { -9.75, 6.4, -90 }, { -6.6, -7.75, 180 } } do
			b:add("vine", P.at(w[1], -1.7, w[2], w[3]), v(1.6, 4, 0.5))
		end
		P.use(b, "bench", 3.2, -2.3, F, 0)
	end,
}
