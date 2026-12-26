-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local F = 12 -- podlaha v koruně
local TX, TZ = 1.6, 5.2 -- kmen

return {
	id = "tree_house", name = "Tree House", info = "A bamboo cabin high in a giant jungle tree.",
	tier = 2, order = 7, price = 550, points = 40,
	size = V(16, 30, 16), place = "land",
	stages = {
		{ name = "Giant Tree", need = { wood = 14, leaves = 14 } },
		{ name = "Stairs Up", need = { wood = 20 } },
		{ name = "Platform", need = { wood = 16, rope = 10 } },
		{ name = "Cabin", need = { bamboo = 24 } },
		{ name = "Thatch Roof", need = { leaves = 14, rope = 4 } },
		{ name = "Home", need = { wood = 8, bamboo = 4 } },
	},
	upgrades = {
		{ name = "Treetop Lookout", info = "A sun terrace with a view over the island", price = 500, need = { bamboo = 10, leaves = 4, wood = 2 }, build = function(b)
			P.on(b, "parasol", 6, F, 4.4, 0, V(5.4, 6.4, 5.4))
			P.on(b, "lounger", 5.2, F, 5.6, 180, V(1.8, 2, 3.8))
			P.on(b, "crate", 7, F, 6.8, 10, V(1.2, 1.2, 1.2))
			P.on(b, "lantern", 7.6, F + 2.8, 0.2)
			P.on(b, "lantern", 3.7, F + 2.8, -3.9)
			P.on(b, "planter", -6, F, -1.1, 0, V(2.6, 1.8, 1))
			P.on(b, "planter", 2.5, F, -1, 0, V(1.8, 1.8, 1))
			P.garden(b, { { "flower", -4, -1, 0.9, 0, F } })
			P.use(b, "lookout", 6.2, F, 1.6, -90)
		end },
		{ name = "Hammock Shade", info = "Rest between the roots", price = 350, need = { rope = 12, wood = 6, leaves = 4 }, build = function(b)
			P.on(b, "hammock", -4, 0, 6.5, 0, V(6.6, 3.2, 2.2))
			P.on(b, "rug", -3, 0.05, 2.6, 0, V(5, 0.12, 3))
			P.on(b, "table", -3, 0, 2.6, 0, V(3, 1.8, 2))
			P.on(b, "log_beam", -6, 0, 2.6, 90, V(2.6, 1.1, 1.1))
			P.on(b, "log_beam", -3, 0, 0.4, 0, V(3, 1.1, 1.1))
			P.on(b, "torch", -7.4, 0, -7)
			P.on(b, "torch", -7.4, 0, -1.6)
			P.garden(b, { { "flower", 4.8, 1.4 }, { "flower", -5.6, -1.4 }, { "bush", 6.6, 2, 0.6 }, { "fern", -7, 4.6, 0.7 } })
			P.use(b, "bench", -3, 0, -1.2, 180)
		end },
		{ name = "Blooming Crown", info = "A bigger tree full of lights and flowers", price = 650, need = { leaves = 18, rope = 4, bamboo = 4 }, build = function(b)
			P.on(b, "bush", -4.6, 25.4, 0.6, 50, V(7, 4.6, 7), P.LEAF_DARK)
			P.on(b, "bush", 4.6, 26, 0.4, 10, V(7, 4.4, 7))
			P.on(b, "bush", 0.4, 29, 2.6, 80, V(8, 4.4, 8), P.LEAF_DARK)
			for index, spot in { V(-5.4, 26, -1), V(5.8, 26.4, -1), V(0, 27, -1.6), V(-3, 29, 3) } do
				P.scaled(b, "flower", spot.X, spot.Y, spot.Z, 1.5, index * 70, if index % 2 == 0 then nil else Color3.fromRGB(250, 200, 70))
			end
			for _, spot in { V(-6.4, 25, -0.4), V(6.2, 25, 0), V(0.4, 25.6, -1.2) } do
				P.post(b, "bamboo_pole", spot.X, spot.Z, spot.Y - 3.4, spot.Y + 2, 0.14, P.DARK)
				P.hang(b, "lantern", spot.X, spot.Y - 3.3, spot.Z, 0, V(1.1, 1.8, 1.1))
			end
		end },
	},
	build = function(b)
		b:stage(1)
		P.post(b, "log_post", TX, TZ, -0.3, 9, 4.2, P.BARK)
		P.post(b, "log_post", TX, TZ, 9, 18, 3.6, P.BARK)
		P.post(b, "log_post", TX, TZ, 18, 26, 3, P.BARK)
		for _, foot in { V(-2.4, -0.2, 3.4), V(5.4, -0.2, 3), V(5.6, -0.2, 7), V(-1.6, -0.2, 7.2) } do
			P.lean(b, "log_post", foot, V(TX, 4.4, TZ), 1.5, P.BARK)
		end
		P.lean(b, "log_post", V(TX, 21, TZ), V(-4.4, 25.4, 3), 1.2, P.BARK)
		P.lean(b, "log_post", V(TX, 21.6, TZ), V(5.8, 25, 2), 1.2, P.BARK)
		P.on(b, "bush", -4.4, 23.4, 3.6, 0, V(8.4, 5, 8.6))
		P.on(b, "bush", 4.8, 23, 4.4, 60, V(7.6, 5, 7.6), P.LEAF_DARK)
		P.on(b, "bush", 0.6, 25.4, 4.4, 30, V(8.4, 5.6, 8.4))
		P.on(b, "bush", 0.4, 23.6, 0.4, 100, V(7, 4.4, 7), P.LEAF_DARK)
		P.garden(b, { { "bush", 6.6, 5, 0.6 }, { "fern", -4.4, 6.4 }, { "boulder", 6.4, -2.4, 0.7 } })

		b:stage(2)
		P.stairs(b, "plank_stairs", -2.2, -6, 0, 4, 90, 3.4, 4)
		P.stairs(b, "plank_stairs", 1.8, -6, 4, 8, 90, 3.4, 4)
		P.on(b, "plank_floor", 5.8, 7.7, -6, 0, V(4, 0.3, 3.8))
		P.stairs(b, "plank_stairs", 5.8, -2.1, 8, F, 0, 3.4, 4.2)
		for _, spot in { V(7.6, 0, -7.7), V(4, 0, -7.7), V(7.6, 0, -4.2), V(4, 0, -4.2) } do
			P.post(b, "bamboo_pole", spot.X, spot.Z, 0, if spot.X > 5 then 10.6 else 7.8, 0.6)
		end
		P.post(b, "bamboo_pole", -0.2, -7.6, 0, 6.6, 0.6)
		P.post(b, "bamboo_pole", -0.2, -4.4, 0, 4, 0.6)
		P.beam(b, "bamboo_beam", V(-4.2, 2.6, -7.7), V(4, 10.4, -7.7), 0.4)
		P.beam(b, "bamboo_beam", V(4, 10.4, -7.7), V(7.6, 10.4, -7.7), 0.4)
		P.beam(b, "bamboo_beam", V(7.6, 10.4, -7.7), V(7.6, 10.4, -4.2), 0.4)
		P.beam(b, "bamboo_beam", V(7.6, 10.4, -4.2), V(7.6, 14.4, 0), 0.4)

		b:stage(3)
		for _, spot in { V(-7.2, 0, -3.4), V(-7.2, 0, 7.2), V(7.2, 0, 7.2), V(3.2, 0, -3.4), V(7.3, 0, 0.6) } do
			P.post(b, "log_post", spot.X, spot.Z, 0, F - 0.8, 0.9)
		end
		P.beam(b, "log_beam", V(-7.8, F - 0.6, -3.2), V(3.8, F - 0.6, -3.2), 0.6)
		P.beam(b, "log_beam", V(-7.8, F - 0.6, 7), V(7.8, F - 0.6, 7), 0.6)
		P.beam(b, "log_beam", V(-7.8, F - 0.6, 1), V(7.8, F - 0.6, 1), 0.6)
		P.floor(b, "plank_floor", -7.8, 3.8, -4, 7.8, F, nil, 0.3)
		P.floor(b, "plank_floor", 3.8, 7.8, 0, 7.8, F, nil, 0.3)
		for _, spot in { V(-7.6, 0, -3.8), V(3.7, 0, -3.8), V(7.6, 0, 0.2), V(7.6, 0, 7.6) } do
			P.post(b, "bamboo_pole", spot.X, spot.Z, F, F + 2.8, 0.6)
		end
		P.wall(b, "rope_railing", V(-7.6, F, -3.8), V(3.6, F, -3.8))
		P.wall(b, "rope_railing", V(-7.6, F, -0.2), V(-7.6, F, -3.8))
		P.wall(b, "rope_railing", V(3.7, F, -3.8), V(3.7, F, -0.2))
		P.wall(b, "rope_railing", V(7.6, F, 0.2), V(7.6, F, 7.6))
		P.wall(b, "rope_railing", V(7.6, F, 7.6), V(4, F, 7.6))

		b:stage(4)
		for _, x in { -7.3, 3.6 } do
			for _, z in { 0, 7.5 } do
				P.post(b, "bamboo_pole", x, z, F, 18.8, 0.8)
			end
			P.gableFill(b, "bamboo_wall", "x", x, 3.75, 18.6, 3.8, 3.1, 6)
		end
		P.wall(b, "bamboo_wall_window", V(-7.2, F, 0), V(-2.2, F, 0), 6.7, nil, 1)
		P.wall(b, "bamboo_wall", V(1.2, F, 0), V(3.5, F, 0), 6.7, nil, 1)
		P.wall(b, "bamboo_wall_window", V(-7.3, F, 7.4), V(-7.3, F, 0.1), 6.7)
		P.wall(b, "bamboo_wall", V(3.5, F, 7.5), V(-7.2, F, 7.5), 6.7)
		-- vpravo jsou dveře ze schodů a terasy, vepředu dveře na balkon
		P.wall(b, "bamboo_wall_window", V(3.6, F, 3.7), V(3.6, F, 7.4), 6.7)
		P.post(b, "bamboo_pole", 3.6, 3.7, F, 18.8, 0.5)
		P.beam(b, "bamboo_beam", V(-7.8, 18.8, 0), V(4.2, 18.8, 0), 0.6)

		b:stage(5)
		P.gable(b, { x = -1.85, z = 3.75, axis = "x", len = 12.8, half = 4.7, eave = 18.2, ridge = 22, rows = 2, cols = 3, barge = 2, bargeWide = 0.6 })
		P.hang(b, "vine", -7.4, F - 0.2, -3.9, 0, V(1.6, 5, 0.5))
		P.hang(b, "vine", 1.6, F - 0.2, -4, 0, V(1.4, 3.6, 0.5))
		P.hang(b, "vine", 7.7, F - 0.2, 5, -90, V(1.6, 5, 0.5))

		b:stage(6)
		P.on(b, "bed", -5.1, F, 3.9, 0, V(3.6, 2.2, 6.4))
		P.on(b, "chest", -1.6, F, 6.4, 0, V(2.4, 2, 1.6))
		P.on(b, "rug", -0.8, F, 2.6, 0, V(4, 0.12, 3))
		P.on(b, "basket", 2.8, F, -3, 0, V(1.3, 1.3, 1.3))
		P.on(b, "bamboo_door", -2.1, F, -1.4, 84, V(3, 6.4, 0.3), P.BARK)
		P.hang(b, "lantern", -3, 18.6, -0.6)
		P.hang(b, "lantern", 1.8, 18.6, -0.6)
		P.garden(b, { { "bush", -6.6, -6.6, 0.6 }, { "flower", -5, -4.4 }, { "fern", 2.4, -3, 0.9 } })
		P.use(b, "bed", -2, F, 3, 90)
	end,
}
