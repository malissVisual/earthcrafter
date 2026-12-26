-- Bambusová vila (předloha 03/09): patrový dům s vrstvenými střechami, balkon, venkovní schody a bazén s prknem.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local D, G, U = 0.3, 0.6, 7.4 -- terasa, přízemí, patro
local TOP = 13.4 -- vršek stěn patra
local POOL = { -6, -10.4, 6, -2.4 }
local WIN = "bamboo_wall_window"

return {
	id = "jungle_villa", name = "Luxury Jungle Villa", info = "A two storey bamboo villa with a balcony, a big pool and a diving board.",
	tier = 4, order = 1, price = 6500, points = 180,
	size = v(32, 32, 24), place = "land",
	stages = {
		{ name = "Dig the Pool", need = { clay = 12, stone = 34, brick = 6 } },
		{ name = "Wooden Terrace", need = { wood = 46, rope = 6 } },
		{ name = "House Frame", need = { bamboo = 28, rope = 10 } },
		{ name = "Ground Floor", need = { bamboo = 36, wood = 4 } },
		{ name = "Balcony and Stairs", need = { wood = 26, bamboo = 20, rope = 6 } },
		{ name = "Upper Floor", need = { bamboo = 36, rope = 4 } },
		{ name = "Main Roof", need = { leaves = 66, bamboo = 14, rope = 8 } },
		{ name = "Side Roofs", need = { leaves = 84, rope = 14 } },
		{ name = "Fill the Pool", need = { iron = 6, wood = 4 } },
		{ name = "Luxury Furniture", need = { wood = 34, leaves = 18, iron = 12 } },
	},
	upgrades = {
		{
			name = "Sunset Lounge", info = "Parasols, more loungers and a bar by the pool", price = 1800, need = { bamboo = 12, wood = 10, leaves = 10 },
			build = function(b)
				P.put(b, "parasol", 12.6, -8.6, D, 0, v(6, 7, 6))
				P.put(b, "parasol", -9.1, -9.9, D, 0, v(5, 6.6, 5))
				P.put(b, "lounger", 14.6, -8, D, 180, v(2.2, 2.1, 5.6))
				P.put(b, "table", -9.1, -9.9, D, 0, v(2, 2.2, 2))
				P.put(b, "chair", -10.9, -9.9, D, -90)
				P.beam(b, v(10.2, 6.8, -1.6), v(16.2, 6.8, -1.6), nil, 0.6)
				P.line(b, "bamboo_lattice", 15.6, -1.4, 11, -1.4, D, D + 3, { seg = 2.3 })
				P.put(b, "shelf", 14.8, 0.8, D, -90, v(3, 5, 1))
				P.put(b, "barrel", 12, 1.6, D)
				P.gable(b, 9.8, -3, 16.6, 1.6, 6.6, 8.4, "x", 1, { slats = 0, seg = 7, ends = { false, false } })
				P.poles(b, D, 7, { { 10.6, -1.6 }, { 15.8, -1.6 } }, nil, 0.7)
				b:add("lantern", CFrame.new(13.2, 5.8, -1.6))
				P.use(b, "kitchen", 12, -3, D, 180)
			end,
		},
		{
			name = "Rock Waterfall", info = "A waterfall pours into the pool", price = 2200, need = { stone = 20, leaves = 6, iron = 4 },
			build = function(b)
				for _, r in { { 8.8, -9, 3.4, 3, 3.6, 10 }, { 8.6, -5.2, 3, 2.6, 3.2, 50 }, { 9.6, -7, 3.2, 4.4, 3.8, 80 }, { 9.4, -9.4, 2.2, 4.2, 2.2, 30 }, { 9.8, -4.6, 2.2, 3.4, 2.2, 0 } } do
					P.put(b, "boulder", r[1], r[2], D - 0.2, r[6], v(r[3], r[4], r[5]))
				end
				b:add("water_chute", P.at(7.8, 4.2, -7, 90), v(2.6, 0.9, 3.4))
				P.fall(b, v(9.4, 4.5, -7), v(6, 4.4, -7), 1.9, 0.3)
				P.fall(b, v(6, 4.5, -7), v(4.8, -0.8, -7), 1.9, 0.45)
				P.splash(b, v(4.6, -0.6, -7), 2.6, 12)
				P.many(b, "fern", 2.8, { { 8.8, -9.6, 0 }, { 8.8, -4.8, 40 } }, v(2.4, 1.7, 2.4))
				P.many(b, "flower", 3.8, { { 9.6, -8.6, 0 }, { 10, -5.6, 60 } })
				P.put(b, "bush", 10.8, -10.4, D, 0, v(2.6, 2.4, 2.6))
				b:add("lantern", CFrame.new(10, 5, -7))
			end,
		},
		{
			name = "Roof Lookout", info = "A small tower on the ridge, seen from far away", price = 2600, need = { bamboo = 26, leaves = 20, rope = 6 },
			build = function(b)
				P.poles(b, 17, 24.8, { { -2.6, 3.4 }, { 2.6, 3.4 }, { -2.6, 8.6 }, { 2.6, 8.6 } }, nil, 0.8)
				P.ring(b, "bamboo_railing", -2.6, 3.4, 2.6, 8.6, 19.6, 21.6, { out = true, seg = 5.2 })
				P.floor(b, "plank_floor", -3.2, 2.8, 3.2, 9.2, 19.7, 3.4)
				P.hip(b, { -4.6, 1.4, 4.6, 10.6 }, { 0, 6, 0, 6 }, 23, 27, 1, { seg = 4 })
				P.pole(b, 0, 6, 26.4, 29.4, nil, 0.5)
				b:add("lantern", CFrame.new(0, 22.6, 3.4))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.pool(b, POOL[1], POOL[2], POOL[3], POOL[4], 0.1, -5, { seg = 4 })
		b:stage(2)
		P.floor(b, "plank_floor", 7.4, -11.8, 15.9, 3, D, 4.4)
		P.floor(b, "plank_floor", -15.9, -11.8, -7.4, 3, D, 4.4)
		P.floor(b, "plank_floor", -7.4, -1, 7.4, 3, D, 5)
		P.floor(b, "plank_floor", -15.4, 2.4, 15.4, 11, G, 5.2)
		b:stage(3)
		P.poles(b, G - 0.3, TOP, { { -8.2, 2.4 }, { 8.2, 2.4 }, { -15, 3.6 }, { 15, 3.6 }, { -15, 10.6 }, { 15, 10.6 }, { -8.2, 10.6 }, { 8.2, 10.6 } }, nil, 1)
		P.poles(b, D, TOP, { { -8.2, -0.6 }, { 8.2, -0.6 } }, nil, 1)
		P.poles(b, D, U - 0.6, { { -2.8, -0.6 }, { 2.8, -0.6 }, { -14.4, -0.6 } }, nil, 0.9)
		P.beam(b, v(-14.8, U - 0.5, -0.6), v(8.8, U - 0.5, -0.6), nil, 0.8)
		P.beam(b, v(-8.4, U - 0.5, 2.4), v(8.4, U - 0.5, 2.4), nil, 0.8)
		P.beam(b, v(-15.4, U - 0.5, 3.6), v(-8, U - 0.5, 3.6), nil, 0.8)
		P.beam(b, v(8, U - 0.5, 3.6), v(15.4, U - 0.5, 3.6), nil, 0.8)
		b:stage(4)
		P.line(b, "bamboo_wall", 15, 10.6, -15, 10.6, G, U - 0.2, { seg = 5, alt = { [2] = WIN, [5] = WIN } })
		P.line(b, "bamboo_wall", 15, 3.6, 15, 10.6, G, U - 0.2, { seg = 3.5, alt = { [1] = WIN } })
		P.line(b, "bamboo_wall", -15, 10.6, -15, 3.6, G, U - 0.2, { seg = 3.5, alt = { [2] = WIN } })
		P.line(b, "bamboo_wall", -8.2, 2.4, 8.2, 2.4, G, U - 0.2, { seg = 2.7, cut = { { -2.8, 2.8 } }, alt = { [1] = WIN, [4] = WIN } })
		P.line(b, "bamboo_wall", -15, 3.6, -8.2, 3.6, G, U - 0.2, { seg = 3.4, alt = { [1] = WIN } })
		P.line(b, "bamboo_wall", 8.2, 3.6, 15, 3.6, G, U - 0.2, { seg = 3.4, alt = { [2] = WIN } })
		P.poles(b, G, U - 0.4, { { -2.8, 2.4 }, { 2.8, 2.4 } }, "log_post", 0.8)
		b:stage(5)
		P.floor(b, "plank_floor", -8.4, -1, 8.4, 11, U, 5)
		P.floor(b, "plank_floor", 8.4, 3.2, 15.4, 11, U, 5)
		P.floor(b, "plank_floor", -15.4, 3.2, -8.4, 11, U, 5)
		P.floor(b, "plank_floor", -15.4, -1, -8.4, 3.2, U, 5)
		P.stairs(b, "plank_stairs", -13.4, -7.6, D, U, 0, 3.4, 6.6)
		P.stairRail(b, -13.4, -7.6, D, U, 0, 3.4, 6.6, 1)
		P.stairRail(b, -13.4, -7.6, D, U, 0, 3.4, 6.6, -1)
		P.rail(b, v(-11.6, U, -0.7), v(8.2, U, -0.7))
		P.rail(b, v(8.3, U, -0.6), v(8.3, U, 2.4), nil, nil, 3)
		P.rail(b, v(-15.3, U, -0.8), v(-15.3, U, 3.4))
		P.poles(b, D, D + 3, { { -15.2, -7.6 }, { -11.6, -7.6 } }, nil, 0.8)
		P.pole(b, -11.6, -0.7, U, U + 3, nil, 0.8)
		b:stage(6)
		P.line(b, "bamboo_wall", 15, 10.6, -15, 10.6, U, TOP, { seg = 5, alt = { [1] = WIN, [3] = WIN, [6] = WIN } })
		P.line(b, "bamboo_wall", 15, 3.6, 15, 10.6, U, TOP, { seg = 3.5, alt = { [1] = WIN } })
		P.line(b, "bamboo_wall", -15, 10.6, -15, 3.6, U, TOP, { seg = 3.5, alt = { [2] = WIN } })
		P.line(b, "bamboo_wall", -8.2, 2.4, 8.2, 2.4, U, TOP, { seg = 2.7, cut = { { -2.8, 2.8 } }, alt = { [1] = WIN, [4] = WIN } })
		P.line(b, "bamboo_wall", -15, 3.6, -8.2, 3.6, U, TOP, { seg = 3.4, alt = { [1] = WIN, [2] = WIN } })
		P.line(b, "bamboo_wall", 8.2, 3.6, 15, 3.6, U, TOP, { seg = 3.4, alt = { [1] = WIN, [2] = WIN } })
		P.beam(b, v(-8.6, TOP, 2.4), v(8.6, TOP, 2.4), nil, 0.7)
		b:stage(7)
		P.gable(b, -10, -2.4, 10, 11.8, TOP - 0.4, 20.6, "z", 3, { slats = 7, inset = 1.8, seg = 4.8 })
		-- druhý, menší štít nad balkonem
		P.gable(b, -5.4, -3.2, 5.4, 1.4, TOP + 0.4, 18.2, "z", 2, { slats = 5, inset = 0.9, seg = 5, ends = { true, false } })
		b:stage(8)
		P.hip(b, { 7.6, 1.8, 16, 11.6 }, { 11.8, 6, 11.8, 7.4 }, TOP - 0.6, 18, 2, { seg = 4.6, skip = { [4] = true } })
		P.hip(b, { -16, 1.8, -7.6, 11.6 }, { -11.8, 6, -11.8, 7.4 }, TOP - 0.6, 18, 2, { seg = 4.6, skip = { [2] = true } })
		P.slope(b, v(8.6, 6.2, 0.8), v(16.6, 6.2, 0.8), v(8.6, 8.2, 3.5), v(16.6, 8.2, 3.5), 1, { seg = 4 })
		P.slope(b, v(15.9, 6.4, 2.2), v(15.9, 6.4, 11.4), v(15.1, 8, 2.2), v(15.1, 8, 11.4), 1, { seg = 4.8 })
		P.slope(b, v(-15.9, 6.4, 3.4), v(-15.9, 6.4, 11.4), v(-15.1, 8, 3.4), v(-15.1, 8, 11.4), 1, { seg = 4.2 })
		b:stage(9)
		P.water(b, POOL[1], POOL[2], POOL[3], POOL[4], -0.8, -5)
		b:add("diving_board", P.at(-6.4, D + 1.3, -6.4, -90))
		for _, x in { -8.6, 8.6 } do
			P.put(b, "stone_block", x, -11.2, D, 0, v(1.6, 1, 1.4))
			b:add("lantern", CFrame.new(x, D + 1.7, -11.2))
		end
		P.use(b, "swim", 7.6, -2, D, 90)
		b:stage(10)
		P.put(b, "lounger", 9.8, -7.4, D, 180)
		P.put(b, "lounger", 12.8, -7.6, D, 180)
		P.put(b, "table", 0, 7.2, G, 0, v(5, 2.6, 2.6))
		P.many(b, "chair", G, { { -1.4, 9.4, 0 }, { 1.4, 9.4, 0 } })
		P.put(b, "sofa", 11.6, 9.2, G, 0)
		P.put(b, "rug", 11.4, 6.4, G, 0, v(5, 0.12, 3.4))
		P.put(b, "shelf", -13.8, 7.2, G, -90, v(5, 5, 1.2))
		P.put(b, "table", -10.6, 9.4, G, 0, v(4, 2.6, 2))
		P.put(b, "chest", 13.4, 5.2, G, -90)
		P.put(b, "bed", -11.6, 7.4, U, 0, v(4, 2.2, 6))
		P.put(b, "bed", 11.6, 7.4, U, 0, v(4, 2.2, 6))
		P.put(b, "sofa", 0, 9.4, U, 0)
		P.put(b, "table", 0, 6.4, U, 0, v(3.4, 1.5, 2))
		P.many(b, "planter", D, { { -5.6, 1.2, 0 }, { 5.6, 1.2, 0 }, { 10.8, 2.6, 0 }, { -10.4, 2.6, 0 } })
		P.put(b, "planter", 7.2, 1.4, U, -90, v(3, 2.2, 1.2))
		P.put(b, "palm", -13.6, 11, 0, 0, v(6, 17, 3.6))
		for _, l in { { -5.4, 6, -0.6 }, { 5.4, 6, -0.6 }, { 0, 12.6, 2.4 }, { -5.4, 12.2, -0.6 }, { 5.4, 12.2, -0.6 }, { 0, 6.4, 6.6 } } do
			b:add("lantern", CFrame.new(l[1], l[2], l[3]))
		end
		P.many(b, "bush", 0, { { 14.8, -10.6, 0 }, { -15, -11, 40 }, { 9.6, 11.4, 20 } }, v(3, 3, 2.6))
		P.many(b, "flower", 0.2, { { 13, -11.2, 0 }, { -9.6, -11.2, 40 }, { 11, -11.2, 70 } })
		P.use(b, "guest", 0, 4.4, U, 180)
		P.use(b, "bed", -8.4, 6.4, U, 90)
		P.use(b, "bed", 8.4, 6.4, U, -90)
		P.use(b, "kitchen", -10.4, 6.8, G, 180)
		P.use(b, "storage", 10.6, 5.2, G, -90)
		P.use(b, "lookout", 3.4, 0.8, U, 0)
	end,
}
