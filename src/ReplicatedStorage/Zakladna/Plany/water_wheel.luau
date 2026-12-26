-- Vodní mlýn (předloha 03/08): vlevo dílna pod doškovou střechou, vpravo velké kolo v potoce a žlab nahoře.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local G = 1.6 -- podlaha dílny
local WX, WY = -5, 4.4 -- střed kola

return {
	id = "water_wheel", name = "Water Wheel", info = "A mill driven by falling water. It makes rope and planks all by itself.",
	tier = 3, order = 3, price = 1800, points = 75,
	size = v(20, 20, 16), place = "land",
	stages = {
		{ name = "Dig the Stream", need = { stone = 22, wood = 4 } },
		{ name = "Stone Base", need = { stone = 22, wood = 14 } },
		{ name = "Workshop Walls", need = { bamboo = 40, rope = 8 } },
		{ name = "Thatched Roof", need = { leaves = 34, bamboo = 24, rope = 8 } },
		{ name = "Big Wheel", need = { wood = 6, iron = 4 } },
		{ name = "Bamboo Chute", need = { bamboo = 16, rope = 6 } },
		{ name = "Let the Water In", need = { wood = 6, rope = 4 } },
		{ name = "Tools and Garden", need = { wood = 14, leaves = 18, iron = 2 } },
	},
	upgrades = {
		{
			name = "Water Tower", info = "A thatched tank on top keeps the wheel turning", price = 700, need = { bamboo = 24, leaves = 12, iron = 4 },
			build = function(b)
				P.poles(b, 11, 16.6, { { -7, 4.1 }, { -3, 4.1 }, { -7, 7.6 }, { -3, 7.6 } }, nil, 0.7)
				P.floor(b, "plank_floor", -7.5, 3.8, -2.5, 7.9, 12.5, 5)
				P.put(b, "rain_barrel", -5, 5.9, 12.5, 0, v(3.6, 3, 3.4))
				P.hip(b, { -8.2, 2.9, -1.8, 8.1 }, { -5, 5.5, -5, 5.5 }, 15.9, 18.4, 1, { seg = 5 })
				P.fall(b, v(-5, 13.6, 4.2), v(-5, 11.4, 3.2), 1.2, 0.3)
				P.splash(b, v(-5, 11.6, 3), 1.6, 6)
			end,
		},
		{
			name = "Loft and Side Shed", info = "More room for wood, rope and tools", price = 600, need = { bamboo = 14, wood = 14, leaves = 8 },
			build = function(b)
				-- vikýř ve střeše a venkovní sklad pod okapem
				P.gable(b, 2.4, -7.9, 7.2, -1.6, 9.8, 12.4, "z", 1, { slats = 3, inset = 0.7, ends = { true, false } })
				P.rail(b, v(3.2, 9.6, -7), v(6.4, 9.6, -7), "bamboo_lattice", 1.4)
				P.put(b, "crate", 9, -6.6, 0, 6, v(1.8, 1.8, 1.8))
				P.put(b, "crate", 9, -4.7, 0, -5, v(1.6, 1.6, 1.6))
				P.put(b, "barrel", 1.2, -7.1, 0, 0, v(1.6, 2.4, 1.6))
				P.put(b, "chest", 7.9, 5.6, G, -90)
				P.put(b, "shelf", 6.4, 6.8, G, 0, v(3.4, 5, 1.1))
				P.use(b, "storage", 6, 5, G, 180)
				b:add("lantern", CFrame.new(4.8, 9, -7.6))
			end,
		},
		{
			name = "Mill Garden", info = "Flowers, rope rails and lights along the stream", price = 450, need = { leaves = 16, bamboo = 10, iron = 4 },
			build = function(b)
				P.rail(b, v(-1.8, 0, -7.6), v(-1.8, 0, -1), "rope_railing", 2.4, 3.4)
				P.rail(b, v(-9.6, 0, -3), v(-9.6, 0, -7.6), "rope_railing", 2.4, 4.8)
				P.many(b, "bush", 0, { { -8.6, 6.6, 0 }, { -1.4, 6.9, 40 } }, v(2.6, 2.8, 2.6))
				P.many(b, "flower", 0, { { -8.8, -1.8, 0 }, { -8.6, -6.9, 30 }, { -1, -6.8, 60 }, { 9.3, -7.4, 20 }, { -9.2, 3.2, 80 } })
				P.many(b, "fern", 0, { { -1.2, 1.8, 0 }, { -9, 5, 50 } }, v(2.2, 1.8, 2.2))
				b:add("lantern", CFrame.new(-7, 9.2, 4.1), v(0.8, 1.4, 0.8))
				b:add("lantern", CFrame.new(-3, 9.2, 4.1), v(0.8, 1.4, 0.8))
				P.put(b, "palm", -8.2, 5.9, 0, 0, v(5, 12, 5))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, -7, -6.8, -3, 5.2, -6.2, 0, 0.5)
		P.floor(b, "stone_tile", -7, -6.8, -3, 5.2, -4.3, 4, P.STONE[2])
		P.ring(b, "stone_wall", -7, -6.8, -3, 5.2, -4.3, -2.2, { back = 0.35, thick = 0.7, seg = 4 })
		P.ring(b, "stone_block", -7, -6.8, -3, 5.2, -2.6, 0.5, { back = 0.6, thick = 1.2, seg = 3.4, ext = 1, shades = P.STONE })
		b:stage(2)
		P.ring(b, "stone_wall", 0.4, -6, 9.4, 7.3, 0, G - 0.3, { out = true, seg = 4.6, shades = P.STONE })
		P.floor(b, "plank_floor", 0, -6.4, 9.8, 7.7, G, 4.7)
		P.stairs(b, "stone_stairs", 5, -8, 0, G, 0, 3.4, 1.7)
		P.beam(b, v(-0.1, G - 0.1, -6.4), v(9.9, G - 0.1, -6.4), nil, 0.6)
		b:stage(3)
		P.poles(b, 0, 8.2, { { 0.4, -5.9 }, { 9.4, -5.9 }, { 0.4, 7.3 }, { 9.4, 7.3 }, { 0.4, -2.8 }, { 9.4, -2.8 } }, nil, 0.9)
		P.line(b, "bamboo_wall", 9.2, 7.3, 0.6, 7.3, G, 8, { seg = 4.3, alt = { [1] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 0.4, 7.2, 0.4, -2.8, G, 8, { seg = 3.3, alt = { [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_wall", 9.4, -2.8, 9.4, 7.2, G, 8, { seg = 3.3, alt = { [2] = "bamboo_wall_window" } })
		P.line(b, "bamboo_lattice", 0.6, -2.8, 3.2, -2.8, G, G + 2.6, { seg = 2.8 })
		P.line(b, "bamboo_lattice", 6.8, -2.8, 9.2, -2.8, G, G + 2.6, { seg = 2.8 })
		P.rail(b, v(0.5, G, -6), v(3.2, G, -6), nil, 2.4)
		P.rail(b, v(6.8, G, -6), v(9.3, G, -6), nil, 2.4)
		P.rail(b, v(9.4, G, -5.8), v(9.4, G, -2.8), nil, 2.4)
		P.rail(b, v(0.4, G, -5.8), v(0.4, G, -2.8), nil, 2.4)
		P.poles(b, G, G + 2.7, { { 3.2, -6 }, { 6.8, -6 } }, nil, 0.6)
		P.beam(b, v(-0.4, 8.2, -5.9), v(10.2, 8.2, -5.9), nil, 0.7)
		P.beam(b, v(-0.4, 8.2, -2.8), v(10.2, 8.2, -2.8), nil, 0.7)
		P.beam(b, v(-0.4, 8.2, 7.3), v(10.2, 8.2, 7.3), nil, 0.7)
		b:stage(4)
		P.gable(b, -0.8, -7.7, 10.7, 8, 7.9, 13.4, "x", 3, { slats = 7, inset = 1.3, seg = 4.2 })
		b:stage(5)
		b:add("water_wheel", CFrame.new(WX, WY, -0.8))
		P.pole(b, -8.5, -0.8, 0, 3.8, "stone_pillar", 2.4)
		P.beam(b, v(-9.6, WY, -0.8), v(0.6, WY, -0.8), "log_beam", 1)
		P.put(b, "stone_block", -8.5, -0.8, 3.4, 90, v(2.2, 0.8, 1.6))
		P.pole(b, -1, -0.8, 0, WY, "log_post", 1)
		b:stage(6)
		P.poles(b, 0, 10.8, { { -7.2, 7.5 }, { -2.8, 7.5 } }, nil, 0.8)
		P.poles(b, 0, 10.8, { { -7.6, 4 }, { -2.4, 4 } }, nil, 0.7)
		P.beam(b, v(-7.8, 10.7, 7.5), v(-2.2, 10.7, 7.5), nil, 0.7)
		P.beam(b, v(-8, 10.7, 4), v(-2, 10.7, 4), nil, 0.7)
		P.beam(b, v(-7.2, 4, 7.5), v(-2.8, 8.4, 7.5), nil, 0.5)
		P.beam(b, v(-2.8, 4, 7.5), v(-7.2, 8.4, 7.5), nil, 0.5)
		b:add("water_chute", CFrame.new(WX, 11.5, 4), v(2.8, 1.2, 9))
		P.beam(b, v(-6.5, 11, -0.3), v(-6.5, 11, 8.2), nil, 0.5)
		P.beam(b, v(-3.5, 11, -0.3), v(-3.5, 11, 8.2), nil, 0.5)
		b:stage(7)
		P.water(b, -7, -6.8, -3, 5.2, -0.8, -4.3)
		-- voda teče žlabem a po přední straně kola
		local path = { v(WX, 11.8, 8.2), v(WX, 11.7, -0.6), v(WX, 10.9, -2.6), v(WX, 8.9, -5.2), v(WX, 6.6, -6.4), v(WX, -0.8, -6.5) }
		for i = 1, #path - 1 do
			P.fall(b, path[i], path[i + 1], if i > 3 then 1.3 else 1.8, 0.3, if i > 3 then 0.5 else 0.3)
		end
		P.splash(b, v(WX, -0.6, -5.8), 3, 14)
		b:stage(8)
		P.put(b, "table", 2.9, 2.8, G, 0, v(3.6, 2.5, 2.4))
		P.put(b, "bench", 3.4, 0.6, G, 0, v(3.4, 1.4, 1.1))
		P.put(b, "crate", 1.7, 6.2, G, 4, v(1.8, 1.8, 1.8))
		P.put(b, "barrel", 8.3, -1.6, G)
		P.put(b, "basket", 3.6, 6.4, G)
		b:add("lantern", CFrame.new(5, 7.3, -2.8))
		b:add("lantern", CFrame.new(1.6, 7.4, -6))
		b:add("lantern", CFrame.new(8.4, 7.4, -6))
		P.put(b, "boulder", -8.7, -4, 0, 20, v(2.4, 2, 2.6))
		P.put(b, "boulder", -8.8, 1.6, 0, 70, v(2, 1.6, 2.2))
		P.put(b, "boulder", -1.4, -4.8, 0, 50, v(2, 1.6, 2))
		P.many(b, "fern", 0, { { -1.3, 5.4, 0 }, { 1.8, -7.4, 30 }, { 8.2, -7.4, 70 } }, v(2.2, 1.7, 2.2))
		P.many(b, "flower", 0, { { 3, -7.3, 0 }, { 7, -7.3, 60 }, { -1.2, 3.4, 0 } }, v(1.4, 1.4, 1.4))
		P.use(b, "mill", 5.6, -0.6, G, 180)
		P.use(b, "bench", 2.6, -1.2, G, 180)
	end,
}
