-- Skrytá základna (předloha 02/06): dvě patra ochozů kolem dvora s palmou.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local UP, LOW = -5.2, -11.7 -- podlaha horního ochozu a dvora
local X1, Z1, X2, Z2 = -14, -12, 14, 12
local STAIR = -5.6 -- kde končí horní schody

return {
	id = "hidden_base", name = "Hidden Underground Base", info = "Two levels of galleries around a secret garden. Big storage, beds and a kitchen.",
	tier = 3, order = 5, price = 3000, points = 95,
	size = v(32, 18, 28), place = "land",
	stages = {
		{ name = "Dig the First Level", need = { wood = 18, clay = 10 } },
		{ name = "Dig the Second Level", need = { wood = 20, clay = 14 } },
		{ name = "Stone Courtyard", need = { stone = 34 } },
		{ name = "Timber Galleries", need = { wood = 40, rope = 12 } },
		{ name = "Two Stairways", need = { stone = 14, wood = 8 } },
		{ name = "Hidden Rooms", need = { wood = 14, clay = 12, leaves = 14 } },
		{ name = "Secret Garden", need = { stone = 14, leaves = 24 } },
		{ name = "Furniture and Torches", need = { wood = 24, iron = 8, rope = 4 } },
		{ name = "Grass Rim", need = { leaves = 40, clay = 14 } },
	},
	upgrades = {
		{
			name = "Lookout Gate", info = "A thatched watch hut on the grass roof", price = 900, need = { bamboo = 30, leaves = 18, rope = 6 },
			build = function(b)
				P.stairs(b, "plank_stairs", -0.8, 10.6, 1.55, 7, 90, 3.4, 5.8)
				P.poles(b, 1.4, 13.7, { { 5.4, 8.4 }, { 10.8, 8.4 }, { 5.4, 12.8 }, { 10.8, 12.8 } }, nil, 0.8)
				P.floor(b, "plank_floor", 5, 8, 11.2, 13.2, 7, 3.2)
				P.rail(b, v(5.2, 7, 8.2), v(11, 7, 8.2), nil, nil, 3)
				P.rail(b, v(11, 7, 8.2), v(11, 7, 13), nil, nil, 5)
				P.rail(b, v(11, 7, 13), v(5.2, 7, 13), nil, nil, 3)
				P.stairRail(b, -0.8, 10.6, 1.55, 7, 90, 3.2, 5.8, 1)
				P.hip(b, { 3.9, 7.2, 12.3, 14 }, { 8.1, 10.6, 8.1, 10.6 }, 12.6, 15.6, 1, { seg = 5 })
				b:add("lantern", CFrame.new(8.1, 13.4, 8.4))
				P.use(b, "lookout", 8.2, 9.6, 7, 0)
			end,
		},
		{
			name = "Secret Waterfall", info = "Water drops two levels into a basin", price = 1000, need = { stone = 22, clay = 8, iron = 4 },
			build = function(b)
				for _, r in { { -7.2, 1, -13, 3.4, 2.8, 2.4 }, { -2.2, 1.1, -13, 3.6, 3, 2.4 }, { -4.8, 2.6, -13.2, 3, 1.6, 2 } } do
					b:add("boulder", P.at(r[1], r[2], r[3], 6), v(r[4], r[5], r[6]))
				end
				P.fall(b, v(-4.7, 1.6, -13), v(-4.7, 1.5, -11.2), 2.4, 0.5)
				P.fall(b, v(-4.7, 1.7, -11.2), v(-4.7, LOW + 0.8, -10.8), 2.4, 0.5)
				P.ring(b, "stone_block", -8, -11.8, -1.4, -9.2, LOW, LOW + 1.2, { seg = 3.3, back = 0, thick = 1, skip = { back = nil } })
				local basin = b:box(v(6.4, 0.9, 2.5), CFrame.new(-4.7, LOW + 0.4, -10.5), P.WATER, nil, false)
				basin.Transparency, basin.CanQuery, basin.Name = 0.25, false, "Voda"
				P.splash(b, v(-4.7, LOW + 1, -10.7), 3)
				P.many(b, "fern", LOW + 0.6, { { -7.4, -11, 0 }, { -2, -11, 60 } }, v(2.2, 1.8, 2.2))
				b:add("vine", P.at(-7.2, -2.4, -11.7, 180))
				b:add("vine", P.at(-2.2, -2.4, -11.7, 180))
			end,
		},
		{
			name = "Leaf Camouflage", info = "Palm leaf nets hide the base from above", price = 700, need = { wood = 12, leaves = 22, rope = 4 },
			build = function(b)
				for _, x in { -12.6, -7.6, 7.6 } do
					P.beam(b, v(x, 1.2, -13), v(x, 1.7, 9), "log_beam", 0.6)
				end
				for i, z in { -9.4, -6.4, -3.2, 0, 3.2, 6.2 } do
					b:add("palm_leaf", CFrame.new(-10.1, 2, z) * CFrame.Angles(0, math.rad(90 + i % 3 * 8 - 8), 0), v(3, 0.6, 7))
					b:add("palm_leaf", CFrame.new(8.8, 2, z) * CFrame.Angles(0, math.rad(-90 + i % 3 * 8 - 8), 0), v(3, 0.6, 7))
				end
				b:add("lantern", CFrame.new(-7.6, 0.4, -4))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, X1, Z1, X2, Z2, -3, 0, 1.2)
		P.dig(b, X1, Z1, X2, Z2, UP - 0.6, -3, 1.2)
		P.pitWall(b, X1, Z1, X2, Z2, UP - 0.2, -0.2, { seg = 6, ext = 0.8 }) -- ext: stěny se v rozích potkají, jinak je škvírou vidět hlína
		b:stage(2)
		-- pod horními schody zůstává hlína
		for _, y in { { -9, UP - 0.6 }, { -12, -9 } } do
			b:dig(v(-2.6, (y[1] + y[2]) / 2, 0), v(25.6, y[2] - y[1], 26.8))
			b:dig(v(12.8, (y[1] + y[2]) / 2, 3.9), v(5.2, y[2] - y[1], 19))
		end
		local wall = { shades = P.CLAY, back = 0.4, seg = 6 }
		local long = { shades = P.CLAY, back = 0.4, seg = 6, ext = 0.8 }
		P.line(b, "clay_wall", X1, Z2, X2, Z2, LOW - 0.2, UP - 0.2, long)
		P.line(b, "clay_wall", X1, Z1, X1, Z2, LOW - 0.2, UP - 0.2, wall)
		P.line(b, "clay_wall", 10.2, Z1, X1, Z1, LOW - 0.2, UP - 0.2, long)
		P.line(b, "clay_wall", 10.2, STAIR, 10.2, Z1, LOW - 0.2, UP - 0.2, wall)
		P.line(b, "clay_wall", X2, STAIR, 10.2, STAIR, LOW - 0.2, UP - 0.2, wall)
		P.line(b, "clay_wall", X2, Z2, X2, STAIR, LOW - 0.2, UP - 0.2, long)
		b:stage(3)
		P.floor(b, "stone_tile", X1, Z1, 10.2, STAIR, LOW, 6)
		P.floor(b, "stone_tile", X1, STAIR, X2, Z2, LOW, 6)
		b:stage(4)
		P.poles(b, LOW, UP - 0.9, { { 9.9, -5 }, { 9.9, 0 }, { 9.9, 4.9 }, { 3.4, 4.9 }, { -3.4, 4.9 }, { -9.9, 4.9 } }, "log_post", 1.1)
		P.beam(b, v(-13.8, UP - 0.7, 4.9), v(13.8, UP - 0.7, 4.9), "log_beam", 0.8)
		P.beam(b, v(9.9, UP - 0.7, -5.5), v(9.9, UP - 0.7, 4.6), "log_beam", 0.8)
		P.beam(b, v(-9.9, UP - 0.7, 1), v(-9.9, UP - 0.7, 4.6), "log_beam", 0.8)
		P.floor(b, "plank_floor", X1, 4.5, X2, Z2, UP, 5.6)
		P.floor(b, "plank_floor", 9.5, STAIR, X2, 4.5, UP, 5)
		P.floor(b, "plank_floor", X1, 0.8, -9.5, 4.5, UP, 5)
		P.rail(b, v(-9.8, UP, 4.7), v(9.8, UP, 4.7))
		P.rail(b, v(9.8, UP, 4.7), v(9.8, UP, STAIR))
		P.rail(b, v(-9.8, UP, 0.8), v(-9.8, UP, 4.7))
		b:stage(5)
		P.stairs(b, "stone_stairs", 12.1, STAIR, UP, 0, 180, 3.8, 6.4)
		P.stairFill(b, 12.1, STAIR, UP, 0, 180, 3.8, 6.4)
		b:add("stone_tile", CFrame.new(12.1, -0.1, -12.9), v(3.8, 0.3, 1.8))
		P.stairRail(b, 12.1, STAIR, UP, 0, 180, 3.4, 6.4, 1)
		P.stairs(b, "stone_stairs", -12, STAIR, LOW, UP, 0, 4, 6.4)
		P.stairFill(b, -12, STAIR, LOW, UP, 0, 4, 6.4)
		P.stairRail(b, -12, STAIR, LOW, UP, 0, 3.6, 6.4, 1)
		b:stage(6)
		P.poles(b, UP, 0, { { -13.4, 8 }, { -7, 8 }, { 0, 8 }, { 7, 8 }, { 13.4, 8 } }, "log_post", 1.1)
		P.beam(b, v(-14.6, 0.3, 8), v(14.6, 0.3, 8), "log_beam", 1)
		for _, x in { -7, 0, 7 } do
			b:add("clay_wall", P.at(x, (UP + 0.2) / 2, 10.3, 90), v(3.6, 0.2 - UP, 0.8), P.CLAY[2])
		end
		for _, x in { -5, 5 } do
			b:add("clay_wall", P.at(x, (LOW + UP - 0.3) / 2, 9.6, 90), v(4.8, UP - 0.3 - LOW, 0.8), P.CLAY[3])
		end
		for i = 1, 6 do
			b:add("turf_roof", CFrame.new(-15 + 5 * (i - 0.5), 1.1, 10.4), v(5, 0.9, 6.8))
		end
		for i = 1, 5 do
			b:add("turf_roof", CFrame.new(-12.2 + 4.9 * (i - 0.5), 1.8 + i % 2 * 0.3, 11.6), v(4.9, 0.9, 4))
		end
		b:stage(7)
		P.ring(b, "stone_block", -4, -7.6, 4, 0.4, LOW, LOW + 1.2, { seg = 4, back = 0, ext = 0.6 })
		P.floor(b, "turf_roof", -3.5, -7.1, 3.5, -0.1, LOW + 0.9, 3.5)
		P.put(b, "palm", 0.2, -3.4, LOW + 0.9, 15, v(11, 16, 11))
		P.put(b, "boulder", -1.9, -5.4, LOW + 0.7, 30, v(2.4, 2, 2.2))
		P.many(b, "fern", LOW + 0.8, { { 2.4, -6, 0 }, { 2.4, -1.2, 80 } })
		P.many(b, "flower", LOW + 0.8, { { -2.8, -6.6, 0 }, { 0.6, -6.6, 40 }, { 2.9, -3.6, 80 }, { -3, -3.4, 10 } })
		b:stage(8)
		for _, x in { -10.4, 3.5 } do
			P.put(b, "bed", x, 10.1, UP, 90, v(3.2, 2, 5.8))
		end
		P.put(b, "hammock", 10.4, 10, UP, 0, v(5.8, 3.2, 2.4))
		P.put(b, "shelf", -3.5, 11.3, UP, 0)
		P.put(b, "chair", -3.5, 9.4, UP, 0)
		P.put(b, "table", 9.4, 10.2, LOW, 0, v(5, 2.6, 2.4))
		P.put(b, "shelf", 12, 11.3, LOW, 0, v(3.6, 5, 1.2))
		P.put(b, "sofa", 0, 10.4, LOW, 0)
		P.put(b, "rug", 0, 7.2, LOW, 0, v(6, 0.12, 3))
		P.put(b, "chest", -8, 10.8, LOW, 0)
		P.put(b, "chest", -11.8, 10.8, LOW, 0)
		P.put(b, "barrel", -13, 8.4, LOW)
		P.put(b, "crate", 12.7, 1, LOW, 6)
		P.put(b, "crate", 12.8, -1.4, LOW, -8, v(1.8, 1.8, 1.8))
		P.put(b, "table", 1, -10.4, LOW, 0, v(4.6, 2.5, 2.2))
		for _, t in { { 9.9, UP + 2.4, 4.4 }, { -9.9, UP + 2.4, 4.4 }, { 10.4, UP + 3.4, -11.6 }, { -13.7, LOW + 4.5, -9 }, { 9.9, LOW + 3.8, -0.8 }, { 3.4, LOW + 3.8, 4.1 }, { -3.4, LOW + 3.8, 4.1 }, { 0, UP + 3.8, 7.3 }, { 7, UP + 3.8, 7.3 }, { -7, UP + 3.8, 7.3 } } do
			b:add("torch", CFrame.new(t[1], t[2], t[3]))
		end
		P.use(b, "bed", -10.4, 7, UP, 180)
		P.use(b, "guest", 10.4, 7, UP, 180)
		P.use(b, "storage", -10, 8.4, LOW, 180)
		P.use(b, "kitchen", 9.4, 7.8, LOW, 180)
		P.use(b, "bench", 0, 7.8, LOW, 180)
		b:stage(9)
		P.rim(b, X1, Z1, X2, Z2, 0, { seg = 7, cuts = { front = { { 10.3, 13.9 } } }, skip = { back = true } })
		P.many(b, "bush", 0.3, { { -14.6, -12.4, 0 }, { 7, -12.8, 40 }, { 14.8, 2, 80 } }, v(3, 2.6, 3))
		P.many(b, "fern", 0.4, { { -15, -4, 0 }, { -15, 4, 40 }, { 1.6, -13, 20 }, { 15, -4, 60 } }, v(2.6, 1.8, 2.6))
		P.many(b, "bush", 1.9, { { -9, 12, 0 }, { 12.8, 12.2, 40 } }, v(3, 2.6, 3))
		P.many(b, "flower", 1.7, { { -3, 9.4, 0 } })
		for _, w in { { -13.75, -4, -90 }, { 13.75, -1, 90 }, { 4, -11.75, 180 }, { -13.75, -7.6, -90 }, { -9.5, -11.75, 180 } } do
			b:add("vine", P.at(w[1], -2.6, w[2], w[3]), v(1.8, 5.4, 0.5))
		end
	end,
}
