-- Obří koupaliště: velký bazén s ostrovem a mostky, dětský bazén, vířivka, věž se skluzavkou a bar.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local T = 0.25 -- dlažba kolem
local M = { -14, -11, 6, 1 } -- velký bazén
local I = { -6, -7, -2, -3 } -- ostrov
local K = { 9.6, -11, 17.6, -3 } -- dětský bazén
local DEEP, SHALLOW = -5.2, -3.4
-- velký bazén bez ostrova, po částech
local PARTS = { { M[1], M[2], I[1], M[4] }, { I[3], M[2], M[3], M[4] }, { I[1], M[2], I[3], I[2] }, { I[1], I[4], I[3], M[4] } }

-- skluzavka: žlab, hladké dno a voda na něm
local function slide(b, from, to, count)
	for i = 1, count do
		local a, c = from:Lerp(to, (i - 1) / count), from:Lerp(to, i / count)
		b:add("water_chute", CFrame.lookAt((a + c) / 2, c), v(2.8, 1.3, (c - a).Magnitude + 0.3))
	end
	local bed = b:box(v(2, 0.3, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, 0.05, 0), P.WATER, Enum.Material.SmoothPlastic, true)
	bed.CustomPhysicalProperties, bed.Transparency, bed.Name = PhysicalProperties.new(0.7, 0, 0, 100, 1), 0.15, "Skluzavka"
end

return {
	id = "massive_pool", name = "Massive Swimming Pool", info = "A palm island, bridges, a tower slide, a hot tub and a bar. The biggest splash in the jungle.",
	tier = 4, order = 3, price = 11000, points = 210,
	size = v(40, 26, 30), place = "land",
	stages = {
		{ name = "Dig the Big Pool", need = { wood = 14, clay = 20 } },
		{ name = "Turquoise Tiles", need = { brick = 34, stone = 32 } },
		{ name = "Pool Edge", need = { stone = 36 } },
		{ name = "Kids Pool", need = { stone = 24, brick = 20 } },
		{ name = "Stone Terrace", need = { stone = 62 } },
		{ name = "Palm Island", need = { wood = 12, leaves = 14, rope = 6 } },
		{ name = "Slide Tower", need = { bamboo = 40, wood = 20, leaves = 18, iron = 6 } },
		{ name = "Jungle Bar", need = { bamboo = 34, leaves = 46, wood = 16, rope = 8 } },
		{ name = "Fill It Up", need = { iron = 8, stone = 12 } },
		{ name = "Loungers and Palms", need = { wood = 24, leaves = 30, iron = 6 } },
	},
	upgrades = {
		{
			name = "Rock Waterfall", info = "A rocky hill with a waterfall in the big pool", price = 3200, need = { stone = 24, leaves = 6, iron = 4 },
			build = function(b)
				for _, r in { { -17.6, 3.2, 4, 5, 3.8, 10 }, { -17.6, -2, 3.6, 4.4, 3.4, 50 }, { -17.4, 0.4, 4.4, 7.8, 4, 80 }, { -15.6, 2.4, 2.2, 2.6, 2.2, 30 }, { -15.8, -2.9, 1.8, 1.9, 1.8, 0 } } do
					P.put(b, "boulder", r[1], r[2], 0, r[6], v(r[3], r[4], r[5]))
				end
				P.fall(b, v(-17.6, 7.6, -0.2), v(-15.3, 7.4, -0.8), 2.2, 0.4)
				P.fall(b, v(-15.3, 7.4, -0.8), v(-13.8, 3.6, -1.6), 2.4, 0.4)
				P.fall(b, v(-13.8, 3.6, -1.6), v(-12.9, -0.8, -2.2), 2.5, 0.5)
				P.splash(b, v(-12.6, -0.6, -2.4), 3, 14)
				P.many(b, "fern", 4.2, { { -17.4, 3.4, 0 }, { -17.8, -2, 50 } }, v(2.2, 1.6, 2.2))
				P.many(b, "flower", 0.2, { { -16, 4.6, 0 }, { -18.8, 5.6, 40 }, { -16.4, -4, 10 } })
				P.put(b, "bush", -18, 1.6, 6.2, 0, v(2.6, 2.4, 2.6))
				b:add("vine", P.at(-15.7, 3.2, 3.4, 90), v(1.6, 3.6, 0.5))
				b:add("lantern", CFrame.new(-15.7, 3.3, 2.4))
			end,
		},
		{
			name = "Splash Castle", info = "A little castle with two slides in the kids pool", price = 3800, need = { bamboo = 24, wood = 10, leaves = 10, iron = 4 },
			build = function(b)
				P.poles(b, SHALLOW, 10.4, { { 12.2, -8.4 }, { 15, -8.4 }, { 12.2, -5.6 }, { 15, -5.6 } }, nil, 0.7)
				P.floor(b, "plank_floor", 11.8, -8.8, 15.4, -5.2, 3.4, 4)
				P.hip(b, { 10.8, -9.8, 16.4, -4.2 }, { 13.6, -7, 13.6, -7 }, 8.4, 11.6, 1, { seg = 4 })
				P.stairs(b, "plank_stairs", 13.6, -1.9, T, 3.4, 180, 2.4, 3.4)
				P.rail(b, v(12.2, 3.4, -8.6), v(15, 3.4, -8.6), nil, 2.2)
				slide(b, v(11.9, 3.7, -7), v(9.9, 0, -7) , 1)
				slide(b, v(15.3, 3.7, -7), v(17.3, 0, -7), 1)
				b:add("lantern", CFrame.new(12.7, 8, -8.4), v(0.8, 1.4, 0.8))
			end,
		},
		{
			name = "Tropical Party", info = "Torches, totems and more shade around the water", price = 2800, need = { bamboo = 10, leaves = 12, iron = 6 },
			build = function(b)
				P.put(b, "parasol", 1, 3.4, T, 0, v(5, 6.8, 5))
				P.put(b, "parasol", 17.4, 1.6, T, 0, v(4.8, 6.6, 4.8))
				P.put(b, "totem", -12.4, -14, T, 0, v(2, 7, 2))
				P.put(b, "totem", 18.8, -13.8, T, 0, v(2, 7, 2))
				P.put(b, "totem", 7.8, -13.8, T, 0, v(1.8, 5.6, 1.8))
				P.put(b, "hammock", -8.6, 5.6, T, 0, v(7, 3.2, 2.2))
				P.poles(b, 0, 4, { { -12, 5.6 }, { -5.2, 5.6 } }, nil, 0.7)
				P.many(b, "torch", T, { { -7.2, -13.8 }, { 3, -13.8 } }, v(0.7, 4, 0.7))
				P.many(b, "planter", T, { { -4.6, -14, 0 }, { 12.8, -14, 0 }, { -9.4, -14, 0 } })
				P.put(b, "sofa", -2, 3.9, T, 0, v(4, 2.4, 2.4))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		-- kope se i pod ostrovem, ten pak drží na kachlových stěnách
		for _, y in { { -2.8, 0 }, { DEEP - 1, -2.8 } } do
			P.dig(b, M[1], M[2], -4, M[4], y[1], y[2], 2)
			P.dig(b, -4, M[2], M[3], M[4], y[1], y[2], 2)
		end
		-- vyměřovací kolíky a zábradlí staveniště
		P.ring(b, "clay_edge", M[1], M[2], M[3], M[4], -0.4, 0.05, { back = 0.7, seg = 5 })
		b:stage(2)
		for _, r in PARTS do
			P.floor(b, "pool_tile", r[1], r[2], r[3], r[4], DEEP, 4)
		end
		P.ring(b, "pool_tile", M[1], M[2], M[3], M[4], DEEP, 0, { flat = true, back = 0.15, seg = 4 })
		P.ring(b, "pool_tile", I[1], I[2], I[3], I[4], DEEP, 0, { flat = true, out = true, back = 0.15, seg = 4 })
		b:stage(3)
		P.ring(b, "pool_edge", M[1], M[2], M[3], M[4], -0.15, 0.35, { back = 0.7, thick = 1.4, seg = 4, ext = 1.4 })
		b:stage(4)
		P.pool(b, K[1], K[2], K[3], K[4], 0.1, SHALLOW, { seg = 4, extra = 2 })
		b:stage(5)
		P.deck(b, "stone_tile", { -20, -15, 20, 15 }, { -15.4, -12.4, 19, 2.4 }, T, 5.2)
		P.floor(b, "stone_tile", 7.4, -1.6, 19, 2.4, T, 5)
		P.floor(b, "stone_tile", 7.4, -12.4, 8.2, -1.6, T, 5)
		b:stage(6)
		P.floor(b, "turf_roof", I[1] - 0.3, I[2] - 0.3, I[3] + 0.3, I[4] + 0.3, 0.5, 2.3)
		P.put(b, "palm", -4.4, -5.2, 0.4, 10, v(10, 17, 10))
		P.floor(b, "plank_floor", -5.2, -3.2, -2.8, 2.6, 0.7, 2.9)
		P.floor(b, "plank_floor", -5.2, -12.6, -2.8, -6.8, 0.7, 2.9)
		for _, x in { -5.1, -2.9 } do
			P.rail(b, v(x, 0.7, -3.2), v(x, 0.7, 1.6), "rope_railing", 2)
			P.rail(b, v(x, 0.7, -11.8), v(x, 0.7, -7), "rope_railing", 2)
		end
		P.many(b, "flower", 0.4, { { -2.6, -6.2, 0 }, { -5.5, -4, 40 }, { -5.4, -6.3, 80 } })
		b:stage(7)
		P.poles(b, 0, 16.2, { { -15.6, 8.4 }, { -10.4, 8.4 }, { -15.6, 13.4 }, { -10.4, 13.4 } }, nil, 0.9)
		P.floor(b, "plank_floor", -16, 8, -10, 13.8, 8.4, 3)
		P.stairs(b, "plank_stairs", -2.8, 11.4, T, 8.4, -90, 3.2, 7.2)
		P.stairRail(b, -2.8, 11.4, T, 8.4, -90, 3.2, 7.2, 1)
		P.stairRail(b, -2.8, 11.4, T, 8.4, -90, 3.2, 7.2, -1)
		P.beam(b, v(-15.8, 14.4, 8.4), v(-10.2, 14.4, 8.4), nil, 0.5)
		P.poles(b, 0, 4, { { -6, 9.5 }, { -6, 13.3 } }, nil, 0.7)
		P.rail(b, v(-15.8, 8.4, 13.6), v(-10.2, 8.4, 13.6), nil, nil, 3)
		P.rail(b, v(-15.8, 8.4, 8.2), v(-15.8, 8.4, 13.6), nil, nil, 3)
		P.beam(b, v(-15.6, 3, 8.4), v(-10.4, 7.4, 8.4), nil, 0.5)
		P.beam(b, v(-10.4, 3, 13.4), v(-15.6, 7.4, 13.4), nil, 0.5)
		P.hip(b, { -17.2, 7, -8.8, 14.6 }, { -13, 10.8, -13, 10.8 }, 14, 19.4, 2, { seg = 4.6 })
		slide(b, v(-12.8, 8.7, 8.2), v(-12.8, 0.6, -0.8), 2)
		P.poles(b, 0, 5, { { -14.4, 4.4 }, { -11.2, 4.4 } }, nil, 0.6)
		P.beam(b, v(-14.8, 4.6, 4.4), v(-10.8, 4.6, 4.4), nil, 0.6)
		b:stage(8)
		P.floor(b, "plank_floor", 1, 7.4, 13, 14.6, T + 0.2, 4)
		P.poles(b, T, 7.6, { { 1.4, 7.8 }, { 5.2, 7.8 }, { 8.8, 7.8 }, { 12.6, 7.8 }, { 1.4, 14.2 }, { 12.6, 14.2 } }, nil, 0.9)
		P.line(b, "bamboo_wall", 12.6, 14.2, 1.4, 14.2, T, 7, { seg = 3.7 })
		P.line(b, "bamboo_lattice", 1.6, 9, 8.8, 9, T + 0.2, 3.1, { seg = 3.6 })
		P.line(b, "bamboo_lattice", 8.8, 9, 8.8, 13.8, T + 0.2, 3.1, { seg = 4.8 })
		P.floor(b, "plank_floor", 1.2, 8.3, 9.2, 9.9, 3.4, 4)
		P.many(b, "shelf", T + 0.2, { { 3.4, 13.4, 0 }, { 7, 13.4, 0 } }, v(3.4, 5, 1.1))
		P.put(b, "barrel", 1.9, 11.6, T + 0.2)
		P.hip(b, { -0.6, 6.2, 14.6, 14.6 }, { 4.4, 10.4, 9.6, 10.4 }, 7.2, 13, 2, { seg = 4.6 })
		P.beam(b, v(1.2, 7.6, 7.8), v(12.8, 7.6, 7.8), nil, 0.6)
		b:add("lantern", CFrame.new(3.3, 6.6, 7.6))
		b:add("lantern", CFrame.new(10.7, 6.6, 7.6))
		b:stage(9)
		for _, r in PARTS do
			P.water(b, r[1], r[2], r[3], r[4], -0.7, DEEP)
		end
		P.water(b, K[1], K[2], K[3], K[4], -0.7, SHALLOW)
		-- vířivka
		P.ring(b, "stone_block", 10.6, -0.4, 15.6, 4.6, 0.2, 1.7, { back = 0.5, thick = 1, seg = 3, ext = 1, shades = P.STONE })
		local tub = b:box(v(5, 1.1, 5), CFrame.new(13.1, 0.75, 2.1), P.WATER, nil, false)
		tub.Name, tub.Transparency, tub.CanQuery = "Voda", 0.25, false
		P.splash(b, v(13.1, 1.4, 2.1), 3.4, 10)
		b:stage(10)
		P.many(b, "lounger", T, { { -17.9, -10.4, -90 }, { -17.9, -7.6, -90 }, { -17.9, -4.9, -90 } }, v(2.4, 2.1, 3.8))
		P.put(b, "parasol", -18, -9, T, 0, v(4.8, 6.6, 4.8))
		P.many(b, "chair", T + 0.2, { { 3.2, 7, 0 }, { 5.6, 7, 0 }, { 8, 7, 0 } })
		P.put(b, "table", 11, 11.4, T + 0.2, 90, v(3.4, 2.5, 2.2))
		P.put(b, "palm", 17.2, 9.6, 0, 0, v(7.6, 15, 7.6))
		P.put(b, "palm", -17, -13, 0, 0, v(6, 12.6, 6))
		P.put(b, "diving_board", 7, -5, 0.3, 90)
		P.many(b, "bush", 0, { { 17.8, 13, 0 }, { 16.6, 6.6, 40 }, { -18.4, 12.8, 80 }, { -18.4, 8, 0 } }, v(3, 2.8, 3))
		P.many(b, "fern", 0.2, { { 18.6, 11, 0 }, { -18.4, 10.4, 40 }, { -15.2, -13.6, 60 }, { -18.4, 5.6, 10 } }, v(2.4, 1.8, 2.4))
		P.many(b, "flower", 0.2, { { 15.4, 9.4, 0 }, { 18.8, 7.4, 40 }, { -16.8, 14.2, 80 }, { -19, -12, 10 }, { 14.6, 13.6, 30 }, { 19, 4.6, 70 }, { -18.4, 7, 0 }, { -8, 13.6, 20 } })
		b:add("torch", CFrame.new(-15.6, T + 1.8, -13.2), v(0.7, 3.8, 0.7))
		b:add("torch", CFrame.new(8, T + 1.8, 2.8), v(0.7, 3.8, 0.7))
		b:add("lantern", CFrame.new(-13, 13.4, 8.4))
		P.use(b, "swim", -7.8, 3.4, T, 0)
		P.use(b, "swim", 7.8, -1, T, 0)
		P.use(b, "kitchen", 4.4, 5.1, T, 180)
		P.use(b, "lookout", -13, 11.4, 8.4, 0)
		P.use(b, "guest", -14.9, -6.2, T, 90)
	end,
}
