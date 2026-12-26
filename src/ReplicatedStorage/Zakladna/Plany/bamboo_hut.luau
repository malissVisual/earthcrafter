-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local F = 3.2 -- výška podlahy

return {
	id = "bamboo_hut", name = "Bamboo Hut", info = "Your first real house, high above the bugs.",
	tier = 1, order = 7, price = 100, points = 15,
	size = V(16, 16, 16), place = "land",
	stages = {
		{ name = "Piles", need = { bamboo = 9 } },
		{ name = "Floor", need = { wood = 9 } },
		{ name = "Walls", need = { bamboo = 12, rope = 2 } },
		{ name = "Thatch Roof", need = { leaves = 10 } },
		{ name = "Home", need = { wood = 3 } },
	},
	upgrades = {
		{ name = "Flower Porch", info = "Planters, vines and a rope swing seat", price = 120, need = { wood = 5, leaves = 5 }, build = function(b)
			P.on(b, "planter", -4.4, F, -2.6, 0, V(3.4, 2, 1.1))
			P.on(b, "planter", 4.4, F, -2.6, 0, V(3.4, 2, 1.1))
			P.hang(b, "vine", -6.9, 9, -4.9, 0, V(1.4, 4.4, 0.5))
			P.hang(b, "vine", 6.9, 9, -4.9, 0, V(1.4, 4.4, 0.5))
			P.on(b, "torch", -2.6, 0, -7.4)
			P.on(b, "torch", 2.6, 0, -7.4)
			P.garden(b, { { "flower", -3.6, -6.4 }, { "flower", 3.7, -6.6 }, { "bush", 7, -6.6, 0.5 } })
		end },
		{ name = "Cozy Room", info = "Chairs, shelf and a warm rug", price = 160, need = { wood = 8, rope = 2 }, build = function(b)
			P.on(b, "rug", 0, F, 1.6, 90, V(5, 0.12, 3))
			P.on(b, "chair", 2.1, F, 4.2, -90)
			P.on(b, "chair", 4.2, F, 0.6, 180)
			P.on(b, "shelf", -6, F, -0.3, -90, V(2, 4.6, 1))
			P.on(b, "chest", -2.2, F, 6.4, 0, V(2, 1.8, 1.4))
			P.scaled(b, "pot", 4.2, F + 2.6, 4.2, 0.6)
		end },
		{ name = "Crown Roof", info = "A second little roof that lights up at night", price = 220, need = { bamboo = 8, leaves = 6 }, build = function(b)
			for _, x in { -2, 2 } do
				for _, z in { -0.6, 4.6 } do
					P.post(b, "bamboo_pole", x, z, 12.6, 14.9, 0.6)
				end
				P.wall(b, "bamboo_lattice", V(x, 13.4, 2 - x * 1.2), V(x, 13.4, 2 + x * 1.2), 1.4, nil, 1)
			end
			P.gable(b, { z = 2, axis = "z", len = 7.4, half = 3.2, eave = 14.1, ridge = 16.4, rows = 1, cols = 1, capCount = 1 })
			P.hang(b, "lantern", 0, 16.2, -0.6)
		end },
	},
	build = function(b)
		b:stage(1)
		-- krajní sloupy jdou až pod střechu
		for _, z in { -4.6, 1.6, 7.3 } do
			for _, x in { -6.8, 6.8 } do
				P.post(b, "bamboo_pole", x, z, 0, if z == 1.6 then 2.6 else 9.4, 1.1)
			end
			P.beam(b, "bamboo_beam", V(-7.4, F - 0.6, z), V(7.4, F - 0.6, z), 0.6)
		end

		b:stage(2)
		P.floor(b, "plank_floor", -7.3, 7.3, -5, 7.7, F, nil, 0.3)
		P.stairs(b, "plank_stairs", 0, -6.4, 0, F, 0, 3.8, 3)

		b:stage(3)
		for _, x in { -6.8, 6.8 } do
			P.post(b, "bamboo_pole", x, -1.7, F, 9.4, 0.9)
			P.beam(b, "bamboo_beam", V(x, 9.4, -5.6), V(x, 9.4, 8.2), 0.7)
		end
		P.wall(b, "bamboo_wall", V(6.6, F, 7.3), V(-6.6, F, 7.3), 6.1)
		P.wall(b, "bamboo_wall_window", V(-6.8, F, 7), V(-6.8, F, -1.6), 6.1, nil, 2)
		P.wall(b, "bamboo_wall_window", V(6.8, F, -1.6), V(6.8, F, 7), 6.1, nil, 2)
		P.wall(b, "bamboo_wall_window", V(-6.6, F, -1.7), V(-1.7, F, -1.7), 6.1, nil, 1)
		P.wall(b, "bamboo_wall_window", V(1.7, F, -1.7), V(6.6, F, -1.7), 6.1, nil, 1)
		P.beam(b, "bamboo_beam", V(-7.2, 9.4, -1.7), V(7.2, 9.4, -1.7), 0.7)
		P.wall(b, "bamboo_railing", V(-6.8, F, -4.7), V(-2, F, -4.7), nil, nil, 1)
		P.wall(b, "bamboo_railing", V(2, F, -4.7), V(6.8, F, -4.7), nil, nil, 1)

		b:stage(4)
		P.gableFill(b, "bamboo_lattice", "z", -1.7, 0, 9.6, 6.9, 4.2, 4, 0.04)
		P.gableFill(b, "bamboo_wall", "z", 7.3, 0, 9.3, 6.9, 4.7, 7)
		P.gable(b, { z = 1.3, axis = "z", len = 14.6, half = 8.5, eave = 8.6, ridge = 14.2, rows = 2, cols = 3, barge = 1 })

		b:stage(5)
		P.on(b, "bed", -4.4, F, 3.4)
		P.on(b, "table", 4.6, F, 4.2, 90, V(4.4, 2.6, 2.6))
		P.hang(b, "lantern", -2.6, 9.1, -2.4)
		P.hang(b, "lantern", 2.6, 9.1, -2.4)
		P.on(b, "bamboo_door", -1.7, F, -3.1, 84, V(3, 5.9, 0.3), P.BARK)
		P.garden(b, { { "bush", -7, -6.6, 0.6 } })
		P.use(b, "bed", -1.4, F, 2.6, 90)
	end,
}
