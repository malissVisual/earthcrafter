-- Podzemní chrám: stupňovitá jáma, slavnostní schody, obří strážce vzadu a oltář na dně.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local A, B, C = -4, -8, -11.7 -- tři stupně
local GOLD = Color3.fromRGB(214, 160, 70)

return {
	id = "underground_temple", name = "Underground Temple", info = "Walk down the great steps to the altar and ask the guardian for a daily blessing.",
	tier = 4, order = 2, price = 9000, points = 200,
	size = v(32, 18, 32), place = "land",
	stages = {
		{ name = "Dig the First Step", need = { wood = 16, clay = 32 } },
		{ name = "Dig the Second Step", need = { wood = 6, stone = 26 } },
		{ name = "Dig the Holy Pit", need = { iron = 4, stone = 20 } },
		{ name = "Temple Floors", need = { stone = 78, brick = 20 } },
		{ name = "Great Staircase", need = { stone = 16 } },
		{ name = "Carved Ledges", need = { stone = 62, brick = 20 } },
		{ name = "Pillars", need = { stone = 26, iron = 6 } },
		{ name = "The Guardian", need = { stone = 8, iron = 4 } },
		{ name = "Altar and Fire", need = { brick = 14, iron = 14, wood = 6 } },
		{ name = "Jungle Takes Over", need = { leaves = 90, clay = 40 } },
	},
	upgrades = {
		{
			name = "Holy Waterfalls", info = "Water runs down both sides of the temple", price = 2600, need = { stone = 26, iron = 6 },
			build = function(b)
				for _, s in { -1, 1 } do
					P.put(b, "boulder", 14.4 * s, 5.4, -0.3, 20, v(2.8, 3, 3))
					P.put(b, "boulder", 14.4 * s, 1.4, -0.3, 70, v(2.8, 2.6, 3))
					P.fall(b, v(15 * s, 1.2, 3.4), v(13 * s, 1.1, 3.4), 2, 0.4)
					P.fall(b, v(13 * s, 1.2, 3.4), v(12.2 * s, A + 0.4, 3.4), 2, 0.4)
					P.fall(b, v(12.4 * s, A + 0.5, 3.4), v(9.8 * s, A + 0.5, 3.4), 2, 0.4)
					P.fall(b, v(9.8 * s, A + 0.6, 3.4), v(9 * s, B + 0.4, 3.4), 2, 0.4)
					P.fall(b, v(9.2 * s, B + 0.5, 3.4), v(5.8 * s, B + 0.5, 3.4), 2, 0.4)
					P.fall(b, v(5.8 * s, B + 0.6, 3.4), v(5.2 * s, C + 0.4, 3.4), 2, 0.4)
					P.splash(b, v(12 * s, A + 0.7, 3.4), 2, 6)
					P.splash(b, v(5 * s, C + 0.6, 3.4), 2, 8)
					for _, z in { 2.1, 4.7 } do
						b:add("stone_block", P.at(11.4 * s, A + 0.4, z, 0), v(3.4, 0.9, 0.6))
						b:add("stone_block", P.at(7.6 * s, B + 0.4, z, 0), v(3.4, 0.9, 0.6))
					end
				end
			end,
		},
		{
			name = "Golden Guardians", info = "Golden statues and fire bowls on every step", price = 3400, need = { iron = 24, brick = 6 },
			build = function(b)
				for _, s in { -1, 1 } do
					P.put(b, "statue", 6.4 * s, -12, A, 0, v(2.8, 6.6, 2.8), GOLD)
					P.put(b, "statue", 8 * s, 8, B, 0, v(2.8, 6.4, 2.8), GOLD)
					P.put(b, "totem", 11.8 * s, -12, A, 0, v(2.2, 7.4, 2.2))
					P.put(b, "brazier", 6.4 * s, -15, 0.1, 0, v(1.8, 2.8, 1.8))
					P.put(b, "stone_block", 6.4 * s, -12, A, 0, v(3.2, 0.5, 3.2))
					P.put(b, "stone_block", 8 * s, 8, B, 0, v(3.2, 0.5, 3.2))
					P.put(b, "chest", 4.6 * s, -2.2, C, 90 * s, v(2.4, 1.8, 1.6))
				end
				P.put(b, "totem", 0, -8.2 + 16, B, 0, v(2.2, 5, 2.2))
				P.use(b, "storage", -2.6, -2, C, 180)
			end,
		},
		{
			name = "Thatched Cloister", info = "A ring of leaf roof on the tall pillars", price = 3000, need = { leaves = 38, bamboo = 24, rope = 8 },
			build = function(b)
				P.hip(b, { -15.4, -13.6, 15.4, 11.6 }, { -9.6, -8, 9.6, 6 }, 6.9, 10.4, 1, { seg = 5, skip = { [3] = true } })
				P.poles(b, A, 7.4, { { -4.8, -11.4 }, { 4.8, -11.4 } }, nil, 0.9)
				P.beam(b, v(-13, 7, -11.4), v(13, 7, -11.4), nil, 0.8)
				P.ring(b, "bamboo_beam", -9.6, -8, 9.6, 6, 9.8, 10.5, { seg = 10, out = true })
				P.poles(b, 6.9, 10, { { -10.6, -8.4 }, { 10.6, -8.4 }, { -10.6, 6 }, { 10.6, 6 } }, nil, 0.7)
				b:add("lantern", CFrame.new(-4.8, 5.6, -10.8))
				b:add("lantern", CFrame.new(4.8, 5.6, -10.8))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, -14, -14, 14, 14, A - 2.2, 0, 1.9)
		P.pitWall(b, -14, -14, 14, 14, A - 0.2, -0.1, { seg = 5 })
		b:stage(2)
		P.dig(b, -10, -10, 10, 10, B - 0.4, A - 2.2, 1)
		P.ring(b, "stone_wall", -10, -10, 10, 10, B - 0.2, A - 0.2, { back = 0.5, shades = P.STONE, seg = 5 })
		b:stage(3)
		P.dig(b, -6, -6, 6, 6, -12, B - 0.4, 1)
		P.ring(b, "stone_wall", -6, -6, 6, 6, C - 0.2, B - 0.2, { back = 0.5, shades = P.STONE, seg = 4 })
		b:stage(4)
		P.deck(b, "stone_tile", { -14, -14, 14, 14 }, { -10, -10, 10, 10 }, A, 4)
		P.deck(b, "stone_tile", { -10, -10, 10, 10 }, { -6, -6, 6, 6 }, B, 4)
		P.floor(b, "stone_tile", -6, -6, 6, 6, C, 4)
		b:stage(5)
		for _, x in { -2, 2 } do
			b:add("stone_stairs", P.at(x, A / 2, -12, 180), v(4, 4, 4))
			b:add("stone_stairs", P.at(x, (A + B) / 2, -8, 180), v(4, 4, 4))
			b:add("stone_stairs", P.at(x, (B + C) / 2, -4.1, 180), v(4, B - C, 3.8))
		end
		b:add("stone_tile", CFrame.new(0, -0.1, -15), v(8, 0.3, 2))
		P.put(b, "stone_block", 0, -15.4, -1.7, 0, v(8, 1.5, 0.9), P.STONE[1]) -- schová propadlou trávu pod prahem
		b:add("stone_block", P.at(-4.6, A + 0.9, -12, 90), v(4, 1.8, 1.1))
		b:add("stone_block", P.at(4.6, A + 0.9, -12, 90), v(4, 1.8, 1.1))
		b:stage(6)
		P.ring(b, "stone_block", -10, -10, 10, 10, A - 0.1, A + 0.5, { back = 0.4, thick = 1, seg = 4, shades = P.STONE, cuts = { front = { { -4, 4 } } } })
		P.ring(b, "stone_block", -6, -6, 6, 6, B - 0.1, B + 0.5, { back = 0.4, thick = 1, seg = 4, shades = P.STONE, cuts = { front = { { -4, 4 } } } })
		-- nízké sloupky na druhém stupni
		for _, s in { -1, 1 } do
			for _, z in { -4.6, -1, 7.2 } do
				P.put(b, "stone_pillar", 9.2 * s, z, B, 0, v(1, 2.8, 1), P.STONE[2])
				P.put(b, "stone_block", 9.2 * s, z, B + 2.6, 0, v(1.6, 0.6, 1.6), P.STONE[1])
			end
		end
		b:stage(7)
		for _, s in { -1, 1 } do
			for _, z in { -8.4, -1.4, 6 } do
				P.pole(b, 12.4 * s, z, A, 5.8, "stone_pillar", 1.7)
				P.put(b, "stone_block", 12.4 * s, z, 5.6, 0, v(2.6, 0.9, 2.6))
			end
			P.beam(b, v(12.4 * s, 6.9, -10.4), v(12.4 * s, 6.9, 8), "log_beam", 1.1)
		end
		P.put(b, "stone_arch", 0, -15, 0, 0, v(10, 9, 1.8))
		b:stage(8)
		P.put(b, "stone_block", 0, 12.2, A, 0, v(10, 1.2, 3.6))
		P.put(b, "statue", 0, 12, A + 1.2, 0, v(8.4, 17.6, 5.6))
		P.put(b, "stone_pillar", -6.4, 12.4, A, 0, v(2, 11, 2))
		P.put(b, "stone_pillar", 6.4, 12.4, A, 0, v(2, 11, 2))
		P.put(b, "stone_block", -6.4, 12.4, 7, 0, v(3, 1.2, 3))
		P.put(b, "stone_block", 6.4, 12.4, 7, 0, v(3, 1.2, 3))
		b:stage(9)
		P.put(b, "stone_block", 0, 2.4, C, 0, v(5, 0.7, 3.4))
		P.put(b, "stone_block", 0, 2.6, C + 0.7, 0, v(3.4, 1.6, 1.8), P.STONE[2])
		local crystal = b:box(v(0.9, 1.8, 0.9), CFrame.new(0, C + 3.6, 2.6) * CFrame.Angles(0.5, 0.6, 0.4), Color3.fromRGB(90, 235, 220), Enum.Material.Neon, false)
		crystal.Name = "Krystal"
		b:box(v(1.2, 0.3, 1.2), CFrame.new(0, C + 2.4, 2.6), GOLD, Enum.Material.Metal, false)
		for _, s in { -1, 1 } do
			P.put(b, "brazier", 4.8 * s, -4.8, C, 0, v(2, 2.9, 2))
			P.put(b, "brazier", 4.8 * s, 12, A, 0, v(1.9, 3, 1.9))
			P.put(b, "totem", 4.6 * s, 0.6, C, 90 * s, v(1.6, 4.6, 1.6))
			P.put(b, "totem", 8 * s, -8, B, 0, v(2, 6.2, 2))
			b:add("torch", CFrame.new(5.7 * s, -1.6, -13.6))
			P.put(b, "bench", 11.2 * s, 9.6, A, 0, v(3, 1.4, 1.2))
		end
		P.put(b, "rug", 0, -0.6, C, 0, v(4, 0.12, 2.4))
		P.use(b, "shrine", 0, -0.6, C, 180)
		P.use(b, "bench", 8.8, 9.4 + 2.4, A, 0)
		b:stage(10)
		P.rim(b, -14, -14, 14, 14, 0, { seg = 5.4, cuts = { front = { { -5.4, 5.4 } } } })
		for _, w in { { -13.7, -6, -90 }, { -13.7, 2, -90 }, { 13.7, -5, 90 }, { 13.7, 2.4, 90 }, { -8.8, 13.7, 0 }, { 9.4, 13.7, 0 }, { -9, -13.7, 180 }, { 9, -13.7, 180 } } do
			b:add("vine", P.at(w[1], -1.8, w[2], w[3]), v(1.8, 4, 0.5))
		end
		b:add("vine", P.at(11.5, 3.4, -1.4, 90), v(1.6, 4.6, 0.5))
		b:add("vine", P.at(-11.7, 2.8, 2.4, -90), v(1.6, 4.6, 0.5))
		b:add("vine", P.at(-3.2, 6.4, -16, 0), v(1.6, 4, 0.5))
		P.many(b, "bush", 0.3, { { -14.8, -12, 0 }, { 14.8, -11, 40 }, { -14.8, 9.6, 80 }, { 14.8, 10, 0 }, { 8, 14.8, 30 }, { -9, 14.8, 60 } }, v(2.8, 2.6, 2.8))
		P.many(b, "fern", 0.4, { { -15, 0, 0 }, { 15, -4, 40 }, { -7.4, -15, 20 }, { 8, -15, 60 }, { 3.4, 15, 0 }, { -4, 15, 90 } }, v(2.4, 1.8, 2.4))
		P.many(b, "fern", A, { { -13, 12.8, 0 }, { 13, 12.8, 50 } }, v(2.2, 1.8, 2.2))
		P.many(b, "flower", 0.4, { { -14.9, 4, 0 }, { 14.9, 5, 40 }, { -10.6, -14.9, 80 }, { 11, -14.9, 10 } })
		P.put(b, "boulder", -13, -15, 0, 20, v(2, 1.8, 1.9))
	end,
}
