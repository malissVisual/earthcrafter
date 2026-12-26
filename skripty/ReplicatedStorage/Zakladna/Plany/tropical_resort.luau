-- Tropický resort: laguna uprostřed, tři chatky na kůlech, vysoký tiki dům a bar pod obřím slunečníkem.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local L = { -7.6, -9, 7.6, 2 } -- laguna
local DEEP = -4
local G = 0.25 -- dlažba
local F = 2.4 -- podlaha chatek
local SAND = Color3.fromRGB(240, 216, 160)

-- chatka na kůlech, side = 1 stojí vpravo (+X), dveře vždycky k laguně
local function bungalow(b, cx, cz, side)
	local function x(value) return cx + value * side end
	local inner, outer = math.min(x(-2.2), x(4)), math.max(x(-2.2), x(4))
	local door = { [if side == 1 then "left" else "right"] = { { cz - 1.4, cz + 1.4 } } }
	P.floor(b, "plank_floor", math.min(x(-4.6), x(4.2)), cz - 3.8, math.max(x(-4.6), x(4.2)), cz + 3.8, F, 4.4)
	P.poles(b, 0, F + 6.8, { { x(-4.3), cz - 3.5 }, { x(-4.3), cz + 3.5 } }, nil, 0.8)
	P.poles(b, 0, F + 6.6, { { x(-2.2), cz - 3.6 }, { x(-2.2), cz + 3.6 }, { x(4), cz - 3.6 }, { x(4), cz + 3.6 } }, nil, 0.8)
	P.ring(b, "bamboo_wall", inner, cz - 3.6, outer, cz + 3.6, F, F + 5.8, { cuts = door, seg = 3.2, out = true, alts = { front = { [1] = "bamboo_wall_window" }, back = { [2] = "bamboo_wall_window" } } })
	P.stairs(b, "plank_stairs", x(-6.8), cz, G, F, 90 * side, 2.8, 2.4)
	P.rail(b, v(x(-4.4), F, cz - 3.6), v(x(-4.4), F, cz - 1.5), nil, 2.2)
	P.rail(b, v(x(-4.4), F, cz + 1.5), v(x(-4.4), F, cz + 3.6), nil, 2.2)
	P.gable(b, math.min(x(-5.6), x(5)), cz - 4.8, math.max(x(-5.6), x(5)), cz + 4.8, F + 5.6, F + 10.8, "x", 2, { slats = 2, inset = 1.4, seg = 5.4, ends = { true, true } })
	P.put(b, "bed", x(1.6), cz + 1.4, F, 90 * side, v(3.6, 2.8, 4.6))
	b:add("lantern", CFrame.new(x(-4.3), F + 5, cz - 2.7), v(0.9, 1.6, 0.9))
end

return {
	id = "tropical_resort", name = "Tropical Resort", info = "A lagoon, three stilt bungalows, a giant tiki hall and a beach bar. Vacation starts now!",
	tier = 4, order = 5, price = 17000, points = 240,
	size = v(44, 24, 34), place = "land",
	stages = {
		{ name = "Dig the Lagoon", need = { wood = 10, clay = 14 } },
		{ name = "Lagoon Tiles", need = { brick = 26, stone = 34 } },
		{ name = "Sandy Paths", need = { stone = 34 } },
		{ name = "Tiki Hall Frame", need = { wood = 26, bamboo = 14, rope = 4 } },
		{ name = "Giant Thatch Roof", need = { leaves = 60, bamboo = 8 } },
		{ name = "First Bungalow", need = { bamboo = 26, wood = 14, leaves = 22, rope = 4 } },
		{ name = "Second Bungalow", need = { bamboo = 26, wood = 14, leaves = 22, rope = 4 } },
		{ name = "Third Bungalow", need = { bamboo = 26, wood = 14, leaves = 22, rope = 4 } },
		{ name = "Beach Bar", need = { bamboo = 14, leaves = 10, wood = 8 } },
		{ name = "Palms and Loungers", need = { wood = 20, leaves = 30, iron = 12 } },
	},
	upgrades = {
		{
			name = "Lagoon Bridge", info = "A wooden bridge over the lagoon with lanterns", price = 4800, need = { wood = 18, rope = 10, iron = 4 },
			build = function(b)
				P.floor(b, "plank_floor", -1.6, -9.8, 1.6, 2.8, 1.5, 3.2)
				P.stairs(b, "plank_stairs", 0, -11.8, G, 1.5, 0, 3.2, 2)
				P.stairs(b, "plank_stairs", 0, 4.8, G, 1.5, 180, 3.2, 2)
				P.poles(b, DEEP, 1.3, { { -1.4, -6 }, { 1.4, -6 }, { -1.4, -1 }, { 1.4, -1 } }, "log_post", 0.7)
				for _, x in { -1.5, 1.5 } do
					P.rail(b, v(x, 1.5, -9.6), v(x, 1.5, 2.6), "rope_railing", 2.2, 4)
				end
				P.poles(b, 1, 5.4, { { -1.6, -9.7 }, { 1.6, 2.7 } }, nil, 0.6)
				b:add("lantern", CFrame.new(-1.6, 4.6, -9.1), v(0.9, 1.6, 0.9))
				b:add("lantern", CFrame.new(1.6, 4.6, 2.1), v(0.9, 1.6, 0.9))
			end,
		},
		{
			name = "Volcano Spa", info = "A little volcano that heats a bubbling bath", price = 5400, need = { stone = 26, iron = 6, leaves = 6 },
			build = function(b)
				for _, r in { { -17.4, 14, 6, 5.4, 5, 0 }, { -19.6, 12.2, 3.8, 3.6, 3.6, 60 }, { -14.2, 14.8, 4, 3.4, 3.6, 30 }, { -17, 14.4, 4, 8, 3.8, 80 }, { -20.2, 15, 3, 2.8, 3, 20 } } do
					P.put(b, "boulder", r[1], r[2], 0, r[6], v(r[3], r[4], r[5]))
				end
				P.put(b, "brazier", -17, 14.4, 7.4, 0, v(2.4, 2.4, 2.4))
				P.fall(b, v(-16.6, 5.4, 12.8), v(-15.6, 2.8, 11.7), 1.6, 0.4)
				P.fall(b, v(-15.6, 2.8, 11.7), v(-14.8, 0.9, 11.2), 1.8, 0.4)
				P.ring(b, "stone_block", -16.4, 10.8, -11.8, 13.4, 0, 1.5, { thick = 0.8, back = 0, seg = 2.6, shades = P.STONE })
				local bath = b:box(v(4.6, 1.1, 2.6), CFrame.new(-14.1, 0.6, 12.1), P.WATER, nil, false)
				bath.Name, bath.Transparency, bath.CanQuery = "Voda", 0.25, false
				P.splash(b, v(-13.8, 1.2, 12), 3, 12)
				P.many(b, "fern", 0, { { -11, 15.4, 0 }, { -20.6, 10.6, 40 } }, v(2.4, 1.8, 2.4))
				P.put(b, "flower", -10.8, 13.8, 0, 0)
			end,
		},
		{
			name = "Tiki Giants", info = "Two giant guardians and a crown on the big roof", price = 5000, need = { wood = 16, leaves = 12, iron = 6 },
			build = function(b)
				P.put(b, "totem", 6.2, 5.4, G, 0, v(2.6, 9, 2.6))
				P.put(b, "totem", -6.2, 5.4, G, 0, v(2.6, 9, 2.6))
				P.put(b, "totem", 3.8, -15.6, 0, 0, v(2, 6, 2))
				P.put(b, "totem", -3.8, -15.6, 0, 0, v(2, 6, 2))
				P.gable(b, -3.6, 6, 3.6, 15.4, 17.2, 21.6, "z", 1, { slats = 1, inset = 1.6, seg = 4.8, ends = { true, true } })
				P.many(b, "torch", G, { { 9.6, -10.6 }, { -9.6, -10.6 } }, v(0.7, 4, 0.7))
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.dig(b, L[1], L[2], 0, L[4], -6.2, 0, 1.8)
		P.dig(b, 0, L[2], L[3], L[4], -6.2, 0, 1.8)
		P.ring(b, "clay_edge", L[1], L[2], L[3], L[4], -0.4, 0.05, { back = 0.7, seg = 5 })
		b:stage(2)
		P.pool(b, L[1], L[2], L[3], L[4], 0.15, DEEP, { seg = 4, extra = 1.8 })
		b:stage(3)
		P.deck(b, "stone_tile", { -11.4, -12.8, 11.4, 6.4 }, { -9, -10.4, 9, 3.4 }, G, 4.6, SAND)
		P.floor(b, "stone_tile", -3, -16.6, 3, -12.8, G, 4)
		P.many(b, "boulder", 0, { { 11.8, -13, 0 }, { -11.8, -13, 60 } }, v(2, 1.4, 1.8))
		b:stage(4)
		-- tiki dům: podlaha, sloupy a zadní stěna
		P.floor(b, "plank_floor", -8.6, 6.2, 8.6, 16, 0.6, 5)
		P.poles(b, 0, 9, { { -8.2, 6.8 }, { 8.2, 6.8 }, { -8.2, 15.6 }, { 8.2, 15.6 } }, "log_post", 1.2)
		P.poles(b, 0, 13.4, { { -4, 6.8 }, { 4, 6.8 }, { -4, 15.6 }, { 4, 15.6 } }, "log_post", 1)
		P.line(b, "bamboo_wall", 8.2, 15.6, -8.2, 15.6, 0.6, 7.6, { seg = 4.1 })
		P.line(b, "bamboo_lattice", 8.2, 11.4, 8.2, 15.4, 0.6, 5.6, { seg = 4 })
		P.line(b, "bamboo_lattice", -8.2, 15.4, -8.2, 11.4, 0.6, 5.6, { seg = 4 })
		P.beam(b, v(-8.2, 7.8, 6.4), v(-8.2, 7.8, 16), nil, 0.8)
		P.beam(b, v(8.2, 7.8, 6.4), v(8.2, 7.8, 16), nil, 0.8)
		b:stage(5)
		P.gable(b, -9.4, 4.8, 9.4, 16.8, 7.4, 18.8, "z", 3, { slats = 4, inset = 1.8, seg = 4.4, ends = { true, true } })
		b:stage(6)
		bungalow(b, 16.6, -7.4, 1)
		b:stage(7)
		bungalow(b, 16.6, 5.6, 1)
		b:stage(8)
		bungalow(b, -16.6, 4.6, -1)
		b:stage(9)
		-- bar pod obřím slunečníkem
		local bx, bz = -15.6, -8
		P.floor(b, "plank_floor", bx - 4, bz - 4, bx + 4, bz + 4, G, 4)
		P.put(b, "parasol", bx, bz, G, 0, v(10, 9, 10))
		for _, r in { { 0, -2.4, 0 }, { 0, 2.4, 180 }, { 2.4, 0, -90 } } do
			P.put(b, "bamboo_lattice", bx + r[1], bz + r[2], G, r[3], v(4.8, 2.9, 0.5))
			P.put(b, "plank_floor", bx + r[1], bz + r[2], G + 2.8, r[3], v(5.4, 0.35, 1.5))
		end
		P.put(b, "barrel", bx - 2.6, bz + 0.8, G)
		P.put(b, "crate", bx - 2.6, bz - 1.2, G)
		P.many(b, "chair", G, { { bx + 4.2, bz - 1.2, 90 }, { bx + 4.2, bz + 1.2, 90 }, { bx, bz - 4.2, 0 } }, v(1.5, 2.6, 1.5))
		b:stage(10)
		P.water(b, L[1], L[2], L[3], L[4], -0.7, DEEP)
		P.put(b, "palm", -20, -14.6, 0, 0, v(6, 15, 6))
		P.put(b, "palm", 18.8, -14, 0, 0, v(6, 13, 6))
		P.put(b, "palm", 13.2, 13.4, 0, 80, v(6.4, 16, 6.4))
		P.put(b, "palm", -19.4, -2.4, 0, 0, v(5, 11, 5))
		P.many(b, "lounger", G, { { 7.4, -13.2, 0 }, { 10.4, -14.6, 0 }, { -7.4, -13.2, 0 } }, v(2.3, 2, 4.2))
		P.put(b, "diving_board", -7.8, -5.4, 0.3, -90)
		P.put(b, "table", 6.1, 9.6, 0.6, 0, v(4, 2.6, 2.4))
		P.put(b, "table", -4.6, 10.6, 0.6, 0)
		P.many(b, "bench", 0.6, { { 6, 7.7, 0 }, { -4.6, 8.6, 0 } }, v(2.8, 1.5, 1))
		P.put(b, "furnace", 6, 14.6, 0.6, 0, v(3, 4, 2.4))
		P.put(b, "shelf", -5.8, 14.8, 0.6, 0)
		P.put(b, "sofa", -1, 14, 0.6, 0, v(4.4, 2.4, 2.4))
		P.many(b, "bush", 0, { { 20.4, -0.6, 0 }, { 15.4, -14.6, 30 }, { -15.4, -14.8, 60 }, { 18.6, 13.6, 0 }, { -11.6, 9.4, 20 } }, v(3, 2.8, 3))
		P.many(b, "flower", 0, { { 13, -14.8, 0 }, { -13, -14.8, 40 }, { 20.6, 11.6, 80 }, { 4.2, -13.4, 0 }, { -4.2, -13.4, 50 }, { 16, 14.6, 20 } })
		P.many(b, "torch", G, { { 4, -12 }, { -4, -12 } }, v(0.7, 4, 0.7))
		b:add("lantern", CFrame.new(-4, 5.2, 6.2))
		b:add("lantern", CFrame.new(4, 5.2, 6.2))
		b:add("lantern", CFrame.new(0, 5.6, 15.2))
		P.use(b, "swim", 0, 4.6, G, 0)
		P.use(b, "kitchen", 6, 12.2, 0.6, 180)
		P.use(b, "bed", 13.6, -7.4, F, -90)
		P.use(b, "guest", 13.6, 5.6, F, -90)
		P.use(b, "guest", -13.6, 4.6, F, 90)
		P.use(b, "kitchen", -9.8, -8, G, 90)
	end,
}
