-- Dům u vodopádu: skála s vodopádem a jezírkem, vedle na kůlech a kamenech dům s výhledem na vodu.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local H = 6.4 -- podlaha domu
local POND = { -10, -8.8, -2, -0.8 }

-- kameny skály: x, y (spodek), z, šířka, výška, hloubka, otočení
local ROCKS = {
	{ { -10, -0.4, 3.4, 6.4, 6.6, 6.6, 10 }, { -4.2, -0.4, 4, 6.8, 6.2, 7, 75 }, { -9.6, -0.4, 7.6, 6, 7.4, 5, 40 }, { -3.8, -0.4, 8, 6, 6.8, 5, 5 }, { 3.4, -0.4, 5.4, 6, 6.4, 6.4, 20 }, { 9, -0.4, 5.6, 6.4, 6.4, 6, 65 } },
	{ { -9.4, 5.2, 4.8, 6, 5.4, 6.4, 65 }, { -4.6, 5, 5.6, 5.4, 5.2, 6.4, 20 }, { -8, 9.6, 6.4, 5.6, 4.6, 5.2, 0 }, { -4.2, 9.4, 7, 3.6, 3, 4.4, 50 }, { -11, -0.4, -0.4, 3.4, 3.2, 3, 30 }, { -1.4, -0.4, 0.2, 2.6, 2.4, 2.6, 10 } },
}

return {
	id = "waterfall_house", name = "Waterfall House", info = "A house on the rocks above a waterfall and a swimming pond.",
	tier = 3, order = 6, price = 3500, points = 100,
	size = v(26, 26, 22), place = "land",
	stages = {
		{ name = "Dig the Pond", need = { stone = 26, clay = 12 } },
		{ name = "Stack the Rocks", need = { stone = 20 } },
		{ name = "Platform on Posts", need = { wood = 30, bamboo = 10 } },
		{ name = "Bamboo Walls", need = { bamboo = 26, rope = 8 } },
		{ name = "Great Thatched Roof", need = { leaves = 58, rope = 12 } },
		{ name = "Waterfall", need = { iron = 4, wood = 8 } },
		{ name = "Railings and Furniture", need = { bamboo = 16, wood = 18, iron = 6 } },
		{ name = "Jungle Plants", need = { leaves = 36 } },
	},
	upgrades = {
		{
			name = "Rock Hot Tub", info = "A rope bridge leads to a hot tub by the falls", price = 900, need = { bamboo = 8, wood = 8, rope = 6, iron = 2 },
			build = function(b)
				P.floor(b, "plank_floor", -5.7, -3.8, 0, 0.6, H, 2.9)
				P.rail(b, v(-5.5, H, -3.6), v(0, H, -3.6), "rope_railing", 2.4, 2.8)
				P.rail(b, v(-5.5, H, 0.4), v(-5.5, H, -3.6), "rope_railing", 2.4)
				P.poles(b, -4.6, H + 2.6, { { -5.5, -3.6 }, { -2.7, -3.6 } }, nil, 0.7)
				P.put(b, "rain_barrel", -3.6, -1.2, H, 0, v(3.2, 2, 3.2))
				P.put(b, "leaf_funnel", -3.6, -1.2, H + 5, 0, v(5, 1.6, 5))
				P.pole(b, -3.6, 0.5, H, H + 5.6, nil, 0.6)
				P.use(b, "swim", -0.9, -1.6, H, 90)
			end,
		},
		{
			name = "Twin Falls", info = "A second waterfall with lights behind the water", price = 1000, need = { stone = 16, iron = 6 },
			build = function(b)
				P.put(b, "boulder", -9.8, 6, 12.6, 20, v(3.4, 3.6, 3.8))
				P.put(b, "boulder", -6, 7.4, 12.6, 60, v(3.4, 3, 3.4))
				P.put(b, "stone_arch", -7.9, 4.6, 12.4, 0, v(6, 5, 1.6))
				P.fall(b, v(-10.6, 10, 2.2), v(-10.7, 6, 0.4), 1.6, 0.4)
				P.fall(b, v(-10.7, 6, 0.4), v(-9.2, -0.9, -1.6), 1.6, 0.4)
				P.fall(b, v(-10.4, 13.4, 4.6), v(-10.6, 10, 2.2), 1.6, 0.4)
				P.splash(b, v(-9.2, -0.7, -1.8), 2, 8)
				b:add("lantern", CFrame.new(-9.6, 7, 0.9))
				b:add("lantern", CFrame.new(-4.4, 7.4, 1.8))
				P.put(b, "statue", -11.4, -9.4, 0, 0, v(2.6, 5.4, 2.6))
				b:add("vine", P.at(-3.4, 8.6, 2, 0), v(1.8, 5, 0.6))
			end,
		},
		{
			name = "Sky Balcony", info = "A little tower room above the treetops", price = 850, need = { bamboo = 24, leaves = 14, rope = 4 },
			build = function(b)
				P.poles(b, 14, 20.6, { { 3.8, 1.2 }, { 8.6, 1.2 }, { 3.8, 5.8 }, { 8.6, 5.8 } }, nil, 0.7)
				P.ring(b, "bamboo_lattice", 3.8, 1.2, 8.6, 5.8, 16.6, 19, { out = true, seg = 5 })
				P.hip(b, { 2.4, -0.2, 10, 7.2 }, { 6.2, 3.5, 6.2, 3.5 }, 20, 23.4, 1, { seg = 4 })
				b:add("lantern", CFrame.new(6.2, 19.8, 1.2))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.pool(b, POND[1], POND[2], POND[3], POND[4], 0, -4.6, { seg = 4, edge = "stone_block", skirt = 1.7 })
		P.put(b, "boulder", -11.2, -5.4, 0, 50, v(2, 1.8, 2.8))
		b:stage(2)
		for _, layer in ROCKS do
			for i, r in layer do
				b:add("boulder", P.at(r[1], r[2] + r[5] / 2, r[3], r[7]), v(r[4], r[5], r[6]), P.STONE[i % 3 + 1])
			end
		end
		b:stage(3)
		P.poles(b, 0, H - 0.3, { { 0.6, -5.4 }, { 6, -5.4 }, { 12, -5.4 }, { 0.6, -0.2 }, { 6, -0.2 }, { 12, -0.2 }, { 12, -9.2 }, { 7.4, -9.2 }, { 0.6, 7.6 }, { 12, 7.6 } }, "log_post", 1)
		P.beam(b, v(0, H - 0.5, -5.4), v(12.6, H - 0.5, -5.4), "log_beam", 0.7)
		P.beam(b, v(0, H - 0.5, -0.2), v(12.6, H - 0.5, -0.2), "log_beam", 0.7)
		P.floor(b, "plank_floor", 0, -5.8, 12.6, 8.2, H, 4.6)
		P.floor(b, "plank_floor", 7, -9.6, 12.6, -5.8, H, 5)
		P.stairs(b, "plank_stairs", 0.4, -7.7, 0, H, 90, 3.4, 6.6)
		b:stage(4)
		P.poles(b, H, H + 6.4, { { 1, -0.4 }, { 11.8, -0.4 }, { 1, 7.8 }, { 11.8, 7.8 }, { 1, -5.4 }, { 11.8, -5.4 } }, nil, 0.9)
		P.line(b, "bamboo_wall", 1, -0.4, 11.8, -0.4, H, H + 6.2, { seg = 3.6, cut = { { 4.8, 8 } }, alt = { [1] = "bamboo_wall_window", [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 11.8, 7.8, 1, 7.8, H, H + 6.2, { seg = 3.6, alt = { [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 1, 7.8, 1, -0.4, H, H + 6.2, { seg = 4.1, alt = { [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 11.8, -0.4, 11.8, 7.8, H, H + 6.2, { seg = 4.1, alt = { [1] = "bamboo_wall_window" } })
		P.beam(b, v(0.4, H + 6.4, -5.4), v(12.4, H + 6.4, -5.4), nil, 0.7)
		P.beam(b, v(4.6, H + 6.1, -0.4), v(8.2, H + 6.1, -0.4), nil, 0.6)
		b:stage(5)
		P.gable(b, -0.3, -7, 13.1, 9.6, H + 6, H + 12.4, "z", 3, { slats = 7, inset = 1.5, seg = 4.4 })
		b:stage(6)
		P.water(b, POND[1], POND[2], POND[3], POND[4], -0.8, -4.6)
		local path = { v(-7.6, 13, 8), v(-7.6, 13.2, 3.7), v(-7.4, 9.8, 2.2), v(-7.2, 7.2, 0.6), v(-6.8, 5.4, -0.6), v(-6.6, -0.9, -2) }
		for i = 1, #path - 1 do
			P.fall(b, path[i], path[i + 1], 2.8 - i * 0.05, 0.5)
		end
		P.splash(b, v(-6.6, -0.6, -2.4), 3.6, 14)
		b:stage(7)
		P.rail(b, v(0.3, H, -5.6), v(0.3, H, -3.6))
		P.rail(b, v(0.3, H, -5.6), v(6.8, H, -5.6))
		P.rail(b, v(7.2, H, -9.4), v(12.4, H, -9.4))
		P.rail(b, v(12.4, H, -9.4), v(12.4, H, -0.6))
		P.stairRail(b, 0.4, -7.7, 0, H, 90, 3.2, 6.6, 1)
		P.poles(b, H, H + 2.8, { { 7.2, -9.4 }, { 12.4, -9.4 } }, nil, 0.7)
		P.put(b, "bed", 9.4, 4.6, H, 0, v(4, 2.2, 6))
		P.put(b, "table", 3.1, 5, H, 0, v(3.4, 2.5, 2.2))
		P.put(b, "chair", 3.2, 3, H, 180)
		P.put(b, "shelf", 3.4, 7, H, 0, v(3.6, 5, 1.1))
		P.put(b, "lounger", 11, -3.4, H, 0, v(2.2, 2, 4.8))
		P.put(b, "rug", 6.4, 1.2, H, 0, v(3.6, 0.12, 2.6))
		for _, l in { { 3.4, H + 5.4, -5.4 }, { 9.4, H + 5.4, -5.4 }, { 6.4, H + 5.1, -0.4 } } do
			b:add("lantern", CFrame.new(l[1], l[2], l[3]))
		end
		b:add("torch", CFrame.new(0.6, 4.2, -6.1))
		b:add("torch", CFrame.new(-1.2, 1.6, -9.6))
		P.use(b, "bed", 6.6, 4.6, H, -90)
		P.use(b, "kitchen", 3.4, 1, H, 180)
		P.use(b, "lookout", 2.6, -4, H, 0)
		P.use(b, "swim", -0.6, -5, 0, 90)
		b:stage(8)
		P.many(b, "palm", 0, { { -11.2, -7.8, 0 } }, v(5, 11, 5))
		P.put(b, "palm", -11.6, 10.4, 0, 0, v(5, 15, 5))
		P.many(b, "bush", 0, { { 3.2, -4, 0 }, { 9.4, -4.4, 40 }, { -2.6, 1.6, 70 } }, v(3, 2.6, 3))
		P.many(b, "fern", 0, { { -11.8, -2, 0 }, { 10, -8, 30 }, { 4.6, -9.8, 60 }, { -4.6, -10, 0 }, { 1.4, 0.8, 20 } }, v(2.2, 1.7, 2.2))
		P.many(b, "fern", 11, { { -10.8, 4, 0 }, { -4, 5, 40 } }, v(2.4, 1.8, 2.4))
		P.many(b, "flower", 0, { { -8.6, -10, 0 }, { 0.4, -9.8, 40 }, { 12, -10, 0 } })
		P.many(b, "bush", 13.2, { { -9.2, 6.8, 0 } }, v(3, 2.4, 3))
		b:add("vine", P.at(-10.4, 6, 1.2, 0), v(1.8, 5, 0.5))
		b:add("vine", P.at(-4, 6.2, 1.6, 0), v(1.8, 5, 0.5))
	end,
}
