-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "rainwater_collector", name = "Rainwater Collector", info = "A giant leaf catches the rain. Water makes the farm grow for free.",
	tier = 1, order = 3, price = 30, points = 8,
	size = V(8, 10, 8), place = "land",
	stages = {
		{ name = "Stone Base", need = { stone = 6 } },
		{ name = "Bamboo Frame", need = { bamboo = 9, rope = 2 } },
		{ name = "Leaf Funnel", need = { leaves = 5, wood = 3 } },
	},
	upgrades = {
		{ name = "Second Leaf", info = "Catches twice as much rain", price = 50, need = { bamboo = 4, leaves = 4 }, build = function(b)
			P.post(b, "bamboo_pole", 0, 0, 7.4, 10.6, 0.6)
			P.on(b, "leaf_funnel", 0, 10, 0, 18, V(4.8, 2, 4.8))
			P.hang(b, "vine", -2.6, 6.8, 2.7, 0, V(1.2, 3.4, 0.5))
			P.hang(b, "vine", 2.7, 6.8, 1.4, 90, V(1.2, 2.8, 0.5))
		end },
		{ name = "Water Garden", info = "Overflow feeds pots and flowers", price = 80, need = { clay = 6, leaves = 4 }, build = function(b)
			P.on(b, "water_chute", 2.2, 3.1, 0.2, -90, V(1, 0.7, 3))
			P.on(b, "rain_barrel", 3.3, 0, 0.2, 0, V(1.6, 2.6, 1.6))
			P.on(b, "pot", -3.2, 0, -1, 0)
			P.on(b, "pot", -3.4, 0, 0.6, 0, V(1.1, 1.4, 1.1))
			P.scaled(b, "fern", -3.2, 1.5, -1, 0.45)
			P.garden(b, { { "flower", 3.3, -1.9 }, { "flower", -3.4, 1.9, 0.8 }, { "bush", 0, 3.4, 0.4 } })
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -2.7, 2.7, -2.7, 2.7, 0.3, nil, 0.4, 3)
		P.garden(b, { { "boulder", -3.2, 3.2, 0.45 }, { "boulder", 3.3, 3.1, 0.35 }, { "boulder", 3.2, -3.4, 0.3 } })

		b:stage(2)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				P.lean(b, "bamboo_pole", V(x * 2.9, 0, z * 2.9), V(x * 2, 7.4, z * 2), 0.8)
			end
			P.beam(b, "bamboo_beam", V(x * 2.05, 6.7, -2.9), V(x * 2.05, 6.7, 2.9), 0.55)
			P.beam(b, "bamboo_beam", V(-2.9, 6.9, x * 2.05), V(2.9, 6.9, x * 2.05), 0.55)
		end
		P.beam(b, "bamboo_beam", V(-3.1, 3.2, 2.5), V(3.1, 3.2, 2.5), 0.5)

		b:stage(3)
		P.on(b, "leaf_funnel", 0, 6.9, 0, 0, V(7.8, 2.6, 7.8))
		P.post(b, "bamboo_pole", 0, 0.4, 3.4, 7.4, 0.6)
		P.on(b, "rain_barrel", 0, 0.3, 0.4)
		P.garden(b, { { "fern", -3.3, -3, 0.6 }, { "flower", -2.2, -3.4, 0.8 } })
		P.use(b, "rain", 0, 0.3, -2.2, 180)
	end,
}
