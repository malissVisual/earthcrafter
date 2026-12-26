-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local X, F = -1.6, 1 -- osa lávky a výška prken

return {
	id = "fishing_dock", name = "Fishing Dock", info = "Catch fish at the end of the pier and sell them for coins.",
	tier = 2, order = 3, price = 250, points = 28,
	size = V(12, 11, 20), place = "shore",
	stages = {
		{ name = "Bamboo Legs", need = { bamboo = 22, stone = 4 } },
		{ name = "Plank Walk", need = { wood = 14 } },
		{ name = "Rope Railing", need = { bamboo = 6, rope = 6 } },
		{ name = "Fishing Station", need = { bamboo = 10, leaves = 14 } },
		{ name = "Fishing Gear", need = { wood = 10, rope = 4 } },
	},
	upgrades = {
		{ name = "Boat Mooring", info = "Your own boat to sail around the island", price = 400, need = { wood = 14, rope = 6 }, build = function(b)
			P.on(b, "boat", 4.5, -4.8, -5.6, 0, V(2.9, 2, 8.4))
			P.post(b, "bamboo_pole", 5.6, -0.6, -8, 0.4, 0.8)
			P.post(b, "bamboo_pole", 3.1, -0.9, -8, 0, 0.7)
			P.on(b, "bamboo_ladder", 2.75, -4, -7, 90, V(2, 5.2, 0.5))
			P.beam(b, "bamboo_beam", V(5.6, -0.4, -0.6), V(4.6, -3.2, -1.8), 0.16, P.CREAM)
			P.hang(b, "lantern", 2.1, 7.5, -5.4)
			P.on(b, "barrel", 5, 0, 1.4, 0, V(1.6, 2.2, 1.6))
			P.on(b, "crate", 5.1, 0, 3.4, 12, V(1.5, 1.5, 1.5))
			P.on(b, "crate", 5.1, 1.5, 3.4, 30, V(1.1, 1.1, 1.1))
			P.garden(b, { { "boulder", 5, -0.6, 0.6, 0, -1.4 } })
			P.use(b, "boat", 1.2, F, -7, -90)
		end },
		{ name = "Drying Rack", info = "Fish hanging in the sun", price = 300, need = { bamboo = 8, wood = 6, rope = 4 }, build = function(b)
			for _, z in { 3.4, 8 } do
				P.lean(b, "bamboo_pole", V(-5.8, 0, z), V(-4.9, 4.8, z), 0.5)
				P.lean(b, "bamboo_pole", V(-4.4, 0, z), V(-5.3, 4.8, z), 0.5)
			end
			P.beam(b, "bamboo_beam", V(-5.1, 4.4, 2.9), V(-5.1, 4.4, 8.5), 0.4)
			-- ryby na provázku
			for index = 0, 3 do
				local z = 4.2 + index * 1.05
				b:box(V(0.25, 1.4, 0.6), CFrame.new(-5.1, 3.5, z), Color3.fromRGB(140, 170, 186), nil, false)
				b:box(V(0.22, 0.4, 0.9), CFrame.new(-5.1, 2.7, z), Color3.fromRGB(112, 142, 160), nil, false)
			end
			P.on(b, "basket", -4.9, 0, 5.8)
		end },
		{ name = "Lantern Walk", info = "Lights, flowers and a crown roof", price = 450, need = { bamboo = 10, leaves = 10, rope = 4 }, build = function(b)
			for _, z in { 8, 0 } do
				P.on(b, "lantern", X - 2.3, 3.7, z)
				P.on(b, "lantern", X + 2.3, 3.7, z)
			end
			for _, x in { X - 1.6, X + 1.6 } do
				P.post(b, "bamboo_pole", x, -7, 9.4, 12.3, 0.5)
			end
			P.gable(b, { x = X, z = -7, axis = "x", len = 5, half = 2, eave = 11, ridge = 12.5, rows = 1, cols = 1, capCount = 1 })
			P.on(b, "planter", -4.3, F, -5.2, 0, V(1.8, 1.7, 1))
			P.garden(b, { { "flower", 2.2, 9 }, { "flower", -5, 9.2 }, { "flower", 3, 4.4, 0.9 } })
		end },
	},
	build = function(b)
		b:stage(1)
		for _, z in { 8, 4, 0, -4 } do
			for _, side in { -1, 1 } do
				P.post(b, "bamboo_pole", X + side * 2.3, z, if z > 0 then -1 else -8, 3.7, 0.8)
			end
			P.beam(b, "bamboo_beam", V(X - 2.6, 0.4, z), V(X + 2.6, 0.4, z), 0.5)
		end
		for _, x in { X - 3.7, X + 3.7 } do
			P.post(b, "bamboo_pole", x, -9.7, -8, F, 0.9)
			P.post(b, "bamboo_pole", x, -4.4, -8, F, 0.9)
			P.lean(b, "bamboo_pole", V(x, -3.6, -9.7), V(x, 0.5, -6.4), 0.5)
		end
		P.garden(b, { { "boulder", 3.4, 0.9, 1 }, { "boulder", -5.2, 1, 0.7 }, { "boulder", 5.2, 2.4, 0.6 } })

		b:stage(2)
		P.floor(b, "plank_floor", X - 2.1, X + 2.1, -4, 8.4, F, nil, 0.35, 3)
		P.floor(b, "plank_floor", X - 4, X + 4, -10, -4, F, nil, 0.35, 3.2)
		P.stairs(b, "plank_stairs", X, 9.1, 0, F, 180, 4, 1.5)

		b:stage(3)
		for _, z in { 8, 4, 0 } do
			P.wall(b, "rope_railing", V(X - 2.3, F, z), V(X - 2.3, F, z - 4), 2.4, nil, 1)
			P.wall(b, "rope_railing", V(X + 2.3, F, z - 4), V(X + 2.3, F, z), 2.4, nil, 1)
		end

		b:stage(4)
		for _, x in { X - 3.7, X + 3.7 } do
			for _, z in { -9.7, -4.4 } do
				P.post(b, "bamboo_pole", x, z, F, 7.8, 0.8)
			end
			P.beam(b, "bamboo_beam", V(x, 7.7, -10.3), V(x, 7.7, -3.7), 0.6)
			P.gableFill(b, "bamboo_wall", "x", x, -7, 7.9, 2.9, 2, 4)
		end
		P.beam(b, "bamboo_beam", V(X - 4.3, 7.8, -9.7), V(X + 4.3, 7.8, -9.7), 0.6)
		P.beam(b, "bamboo_beam", V(X - 4.3, 7.8, -4.4), V(X + 4.3, 7.8, -4.4), 0.6)
		P.gable(b, { x = X, z = -7, axis = "x", len = 9.6, half = 3.9, eave = 7.4, ridge = 10.3, rows = 2, cols = 2, barge = 2, bargeWide = 0.5 })
		P.wall(b, "bamboo_railing", V(X - 3.8, F, -4.7), V(X - 3.8, F, -9.4), 2.4, nil, 1)

		b:stage(5)
		P.on(b, "bench", -4.4, F, -7.1, -90, V(3.6, 1.6, 1.2))
		P.on(b, "basket", 1.5, F, -9.1)
		b:add("fishing_rod", P.at(0.3, F + 2.9, -9))
		P.hang(b, "lantern", X, 7.5, -4.4)
		P.on(b, "crate", -4.7, F, -9.2, 10, V(1.3, 1.3, 1.3))
		P.on(b, "palm", 3.7, -0.2, 6.6, 0, V(6.4, 10, 6.4))
		P.garden(b, { { "bush", -5, 7, 0.5 }, { "flower", 4.6, 4.8 }, { "fern", 2.1, 2.8, 0.7 }, { "fern", -5.2, 2.6, 0.6 }, { "bush", 4.9, 8.4, 0.6 } })
		P.use(b, "fish", -1.4, F, -8.9, 0)
	end,
}
