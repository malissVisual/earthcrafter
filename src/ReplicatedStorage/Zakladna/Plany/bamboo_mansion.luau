-- Bambusový palác: dvě věže se špičatými střechami, mezi nimi patrový dům s balkonem.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local G, U = 1.2, 8 -- podlaha přízemí a patra
local BACK, FRONT = 8.2, -2.6 -- zadní a přední stěna hlavního domu

return {
	id = "bamboo_mansion", name = "Bamboo Mansion", info = "Two towers, a grand balcony and rooms for all your friends.",
	tier = 3, order = 4, price = 2400, points = 85,
	size = v(28, 26, 22), place = "land",
	stages = {
		{ name = "Stone Footing", need = { stone = 24 } },
		{ name = "Ground Floor", need = { wood = 34, rope = 4 } },
		{ name = "Tower Posts", need = { bamboo = 26, rope = 6 } },
		{ name = "Ground Walls", need = { bamboo = 38, rope = 6 } },
		{ name = "Upper Floor", need = { wood = 24, bamboo = 18, rope = 4 } },
		{ name = "Upper Walls", need = { bamboo = 30, rope = 4 } },
		{ name = "Great Roof", need = { leaves = 46, rope = 10 } },
		{ name = "Tower Roofs", need = { leaves = 24, rope = 6 } },
		{ name = "Furniture and Lanterns", need = { wood = 28, iron = 10 } },
	},
	upgrades = {
		{
			name = "Royal Porch", info = "A thatched porch with carved totems", price = 700, need = { bamboo = 14, leaves = 10, wood = 10 },
			build = function(b)
				P.gable(b, -4, -11.4, 4, -7.6, 6.6, 9.2, "z", 1, { slats = 3, inset = 0.8, ends = { true, false } })
				P.poles(b, 0, 6.7, { { -3.4, -10.5 }, { 3.4, -10.5 } }, nil, 0.8)
				P.put(b, "totem", -5.6, -10, 0, 0, v(2, 6.6, 2))
				P.put(b, "totem", 5.6, -10, 0, 0, v(2, 6.6, 2))
				b:add("lantern", CFrame.new(0, 5.9, -10.5))
				P.put(b, "rug", 0, -6.2, G, 90, v(4, 0.12, 5))
				P.put(b, "bench", -3.4, -3.5, G, 0, v(3.4, 1.6, 1.1))
				P.put(b, "bench", 3.4, -3.5, G, 0, v(3.4, 1.6, 1.1))
			end,
		},
		{
			name = "Palm Garden", info = "Palms, flowers and a stone path to the door", price = 550, need = { leaves = 18, stone = 8 },
			build = function(b)
				P.put(b, "palm", -10.8, -8.6, 0, 0, v(5.8, 13, 5.8))
				P.put(b, "palm", 10.8, -8.6, 0, 0, v(5.8, 11.6, 5.8))
				P.many(b, "bush", 0, { { -13, -8.4, 0 }, { 13, -8.2, 30 }, { -8, -7.6, 60 }, { 8, -7.6, 0 } }, v(2.6, 2.6, 2.6))
				P.many(b, "flower", 0, { { -9.4, -7.2, 0 }, { 9.4, -7.2, 40 }, { -8.2, -10, 30 }, { 8.2, -10, 60 } })
				P.put(b, "boulder", -7.6, -9.4, 0, 30, v(1.8, 1.4, 1.8))
				for _, x in { -5, 5 } do
					P.put(b, "planter", x, -8.1, G, 0, v(3, 1.9, 1.2))
				end
			end,
		},
		{
			name = "Crown Pavilion", info = "A third roof crowns the mansion", price = 900, need = { bamboo = 20, leaves = 16, rope = 6 },
			build = function(b)
				P.poles(b, 17.2, 21.4, { { -2.4, -2 }, { 2.4, -2 }, { -2.4, 3.4 }, { 2.4, 3.4 } }, nil, 0.7)
				P.ring(b, "bamboo_lattice", -2.4, -2, 2.4, 3.4, 18.2, 20.4, { out = true, seg = 6 })
				P.hip(b, { -4, -3.4, 4, 4.8 }, { 0, 0.7, 0, 0.7 }, 20.8, 24.2, 1, { seg = 4 })
				b:add("lantern", CFrame.new(0, 20.6, -2.2))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.ring(b, "stone_wall", -13.2, -6.2, 13.2, 8.4, 0, G - 0.3, { out = true, seg = 7, shades = P.STONE })
		b:add("stone_stairs", P.at(0, G / 2, -10, 0), v(6, G, 1.8))
		b:stage(2)
		P.floor(b, "plank_floor", -13.5, -6.5, 13.5, 8.7, G, 5.2)
		P.floor(b, "plank_floor", -7, -9.1, 7, -6.5, G, 7)
		P.poles(b, 0, G - 0.2, { { -6.6, -8.7 }, { 6.6, -8.7 } }, nil, 0.9)
		b:stage(3)
		for _, s in { -1, 1 } do
			P.poles(b, G, 16.4, { { 7.3 * s, -6.1 }, { 13 * s, -6.1 }, { 13 * s, -0.2 }, { 7.3 * s, -0.2 } }, nil, 0.9)
			P.pole(b, 6.6 * s, -8.2, G, 14.2, nil, 0.8)
			P.pole(b, 2.2 * s, -8.2, G, U - 0.6, nil, 0.7)
			P.pole(b, 13 * s, BACK, G, 7.2, nil, 0.9)
			P.pole(b, 7 * s, BACK, G, 14.2, nil, 0.9)
		end
		P.beam(b, v(-7, U - 0.5, -8.2), v(7, U - 0.5, -8.2), nil, 0.7)
		b:stage(4)
		P.line(b, "bamboo_wall", 13, BACK, -13, BACK, G, 7.4, { seg = 4.4, alt = { [2] = "bamboo_wall_window", [5] = "bamboo_wall_window" } })
		for _, s in { -1, 1 } do
			local window = { alt = { [1] = "bamboo_wall_window", [3] = "bamboo_wall_window" }, seg = 4.7 }
			if s > 0 then
				P.line(b, "bamboo_wall", 13.1, -6, 13.1, BACK, G, 7.4, window)
				P.line(b, "bamboo_wall", 7.3, -6.1, 13, -6.1, G, 7.4, { seg = 2.9, alt = { [2] = "bamboo_wall_window" } })
				P.line(b, "bamboo_wall", 7, FRONT, 7, BACK, G, 7.6, { seg = 4 })
			else
				P.line(b, "bamboo_wall", -13.1, BACK, -13.1, -6, G, 7.4, window)
				P.line(b, "bamboo_wall", -13, -6.1, -7.3, -6.1, G, 7.4, { seg = 2.9, alt = { [1] = "bamboo_wall_window" } })
				P.line(b, "bamboo_wall", -7, BACK, -7, FRONT, G, 7.6, { seg = 4, cut = { { 1, 4.4 } } })
			end
		end
		P.line(b, "bamboo_wall", -7, FRONT, 7, FRONT, G, 7.6, { seg = 2.8, cut = { { -1.6, 1.6 } }, alt = { [2] = "bamboo_wall_window", [3] = "bamboo_wall_window" } })
		b:stage(5)
		P.deck(b, "plank_floor", { -7, -8.6, 7, BACK + 0.2 }, { 3.7, -0.8, 7, 5.6 }, U, 5)
		P.floor(b, "plank_floor", 7.1, -6.3, 13.4, 0, U, 6.4)
		P.floor(b, "plank_floor", -13.4, -6.3, -7.1, 0, U, 6.4)
		P.stairs(b, "plank_stairs", 5.3, -0.4, G, U, 0, 3, 6)
		P.rail(b, v(3.6, U, -0.8), v(3.6, U, 5.6), nil, 2.4)
		P.rail(b, v(3.6, U, -0.8), v(6.8, U, -0.8), nil, 2.4)
		P.rail(b, v(-6.8, U, -8.3), v(6.8, U, -8.3))
		P.rail(b, v(-6.8, U, -8.2), v(-6.8, U, -6.2), nil, nil, 2.4)
		P.rail(b, v(6.8, U, -8.2), v(6.8, U, -6.2), nil, nil, 2.4)
		for _, s in { -1, 1 } do
			P.rail(b, v(7.5 * s, U, -6.1), v(13 * s, U, -6.1), nil, nil, 6)
			P.rail(b, v(13.1 * s, U, -6), v(13.1 * s, U, -0.2), nil, nil, 6)
			P.rail(b, v(7.5 * s, U, -0.1), v(13 * s, U, -0.1), nil, nil, 6)
		end
		b:stage(6)
		P.line(b, "bamboo_wall", 7, BACK, -7, BACK, U, 14, { seg = 4.6, alt = { [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 7, FRONT, 7, BACK, U, 14, { seg = 3.7 })
		P.line(b, "bamboo_wall", -7, BACK, -7, FRONT, U, 14, { seg = 3.7 })
		P.line(b, "bamboo_wall", -7, FRONT, 7, FRONT, U, 14, { seg = 2.8, cut = { { -1.6, 1.6 } }, alt = { [2] = "bamboo_wall_window", [3] = "bamboo_wall_window" } })
		for _, s in { -1, 1 } do
			for _, side in { { 10.1, -6, 0, 5 }, { 13, -3.1, 90, 5 } } do
				b:add("bamboo_lattice", P.at(side[1] * s, 15.3, side[2], side[3]), v(side[4], 1.8, 0.3))
			end
		end
		b:stage(7)
		P.gable(b, -8.5, -9.4, 8.5, 9.6, 13.9, 19.6, "z", 3, { slats = 3, inset = 1.2, seg = 6.4 })
		P.slope(b, v(14, 6.6, -0.4), v(14, 6.6, 9.4), v(7.2, 9.6, -0.4), v(7.2, 9.6, 9.4), 2)
		P.slope(b, v(-14, 6.6, -0.4), v(-14, 6.6, 9.4), v(-7.2, 9.6, -0.4), v(-7.2, 9.6, 9.4), 2)
		b:stage(8)
		for _, x in { -10.15, 10.15 } do
			P.hip(b, { x - 3.9, -7.1, x + 3.9, 0.9 }, { x, -3.1, x, -3.1 }, 15.8, 21.6, 1, { seg = 4 })
			P.pole(b, x, -3.1, 20.6, 23.6, nil, 0.6)
		end
		b:stage(9)
		P.put(b, "table", -1.2, 3.8, G, 0, v(4.4, 2.6, 2.8))
		P.put(b, "chair", -1.2, 1.4, G, 180)
		P.put(b, "sofa", 0.6, 7, G, 0, v(4, 2.4, 2))
		P.put(b, "table", -10, 6.8, G, 0, v(5, 2.6, 2.2))
		P.put(b, "barrel", -12.2, 4.6, G)
		P.put(b, "shelf", -12.4, 1.6, G, -90, v(3.4, 5, 1.1))
		P.put(b, "chest", 11.6, 7, G, 0)
		P.put(b, "crate", 8.6, 7, G, 6)
		P.put(b, "crate", 12, 3.4, G, -8, v(1.8, 1.8, 1.8))
		P.put(b, "bed", -4.9, 5, U, 0, v(3.6, 2.2, 6))
		P.put(b, "bed", -0.9, 5, U, 0, v(3.2, 2.2, 6))
		P.put(b, "hammock", 10.2, -1.6, U, 0, v(5.2, 3.2, 2))
		P.put(b, "chair", -11.8, -4.8, U, 150)
		for _, l in { { -4.4, 6.9, -8.2 }, { 4.4, 6.9, -8.2 }, { 0, 6.95, -3.4 }, { -10.15, 15, -6 }, { 10.15, 15, -6 }, { 0, 13.2, -8.2 }, { -7, 6.6, 0.9 } } do
			b:add("lantern", CFrame.new(l[1], l[2], l[3]))
		end
		P.use(b, "bed", -2.4, 0.6, U, 180)
		P.use(b, "guest", 1.6, 1.4, U, 180)
		P.use(b, "kitchen", -9.8, 4.4, G, 180)
		P.use(b, "storage", 10, 4.6, G, 180)
		P.use(b, "lookout", -9.8, -4, U, 0)
	end,
}
