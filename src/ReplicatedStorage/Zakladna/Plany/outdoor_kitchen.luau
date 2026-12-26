-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "outdoor_kitchen", name = "Outdoor Kitchen", info = "Roast, bake and cook meals that make you stronger.",
	tier = 1, order = 5, price = 60, points = 12,
	size = V(16, 10, 12), place = "land",
	stages = {
		{ name = "Fire Pit", need = { stone = 8, wood = 2 } },
		{ name = "Bamboo Awning", need = { bamboo = 14, rope = 2 } },
		{ name = "Clay Oven", need = { clay = 8, wood = 6 } },
	},
	upgrades = {
		{ name = "Spice Shelf", info = "Herbs, pots and more light", price = 100, need = { wood = 6, clay = 4 }, build = function(b)
			P.on(b, "shelf", -2.3, 0.2, 4.3, 0, V(2, 5.4, 1))
			P.scaled(b, "pot", -3.4, 2.8, 3.4, 0.55)
			P.on(b, "pot", 2.9, 0.2, 1.6)
			P.on(b, "basket", -7, 0.2, 2.6)
			P.on(b, "planter", -7.2, 0, -1.6, 90, V(3.4, 1.8, 1.2))
			P.hang(b, "lantern", 3.6, 6.4, 0.8)
		end },
		{ name = "Dining Corner", info = "Eat together under a straw parasol", price = 160, need = { wood = 8, leaves = 6, bamboo = 4 }, build = function(b)
			P.on(b, "parasol", -4.4, 0.2, -3, 0, V(6.4, 7.6, 5.8))
			P.on(b, "table", -4.4, 0.2, -3, 0, V(3, 2.3, 2))
			P.on(b, "bench", -4.4, 0.2, -5, 180, V(3, 1.5, 1.1))
			P.on(b, "chair", -6.6, 0.2, -3, -90)
			P.on(b, "chair", -2.2, 0.2, -3, 90)
			P.scaled(b, "basket", -4.9, 2.5, -2.8, 0.55)
			P.scaled(b, "pot", -3.7, 2.5, -3.1, 0.45)
			P.on(b, "torch", 7.4, 0, -5.2)
			P.garden(b, { { "flower", 6.6, -5.3 }, { "flower", -7.4, -5.2 } })
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -7.1, 7.1, -5, 5.2, 0.2, P.EARTH, 0.3)
		P.on(b, "campfire", 3, 0.15, -2.9, 0, V(4.6, 1.7, 4.6))
		P.on(b, "spit", 3, 0.2, -2.9, 0, V(5.6, 3.8, 1))
		P.garden(b, { { "boulder", -7.2, -4.2, 0.6 }, { "boulder", 7.3, 2.4, 0.4 } })

		b:stage(2)
		for _, x in { -6.8, 6.8 } do
			P.post(b, "bamboo_pole", x, 5, 0, 8.2, 1)
			P.post(b, "bamboo_pole", x, 0.8, 0, 6.7, 1)
			P.beam(b, "bamboo_beam", V(x, 8.25, 5.6), V(x, 6.55, 0.2), 0.6)
			P.lean(b, "bamboo_pole", V(x, 4.9, 0.8), V(x * 0.8, 6.6, 0.8), 0.45)
		end
		P.beam(b, "bamboo_beam", V(-7.4, 8.3, 5), V(7.4, 8.3, 5), 0.7)
		P.beam(b, "bamboo_beam", V(-7.4, 6.8, 0.8), V(7.4, 6.8, 0.8), 0.7)
		P.wall(b, "bamboo_wall", V(6.4, 0.2, 5.1), V(-6.4, 0.2, 5.1), 7.9)
		P.slope(b, "bamboo_roof", V(0, 6.6, -0.7), V(0, 9, 6), 15.6, { rows = 1 })

		b:stage(3)
		P.on(b, "stone_tile", 0.6, 0.15, 2.8, 0, V(5, 0.3, 4.4))
		P.on(b, "furnace", 0.6, 0.4, 3, 0, V(4.4, 6.6, 3.9))
		P.on(b, "table", -4.7, 0.2, 3.2, 0, V(4, 2.6, 2.6))
		P.scaled(b, "pot", -5.6, 2.8, 3.2, 0.7)
		P.scaled(b, "palm_leaf", -4, 2.8, 3, 0.4, 70)
		P.logs(b, 5, 0.2, 3.2, 90, 3, 3, 0.9)
		P.hang(b, "lantern", -2.2, 6.5, 0.8)
		P.garden(b, {
			{ "bush", 7, -3.6, 0.7 }, { "bush", -7.2, 4.6, 0.7 }, { "fern", -6.6, -5.2, 0.9 }, { "flower", -4.9, -5.4 },
			{ "fern", 7.4, 4.6, 0.8 },
		})
		P.use(b, "kitchen", -4.7, 0.2, 0.7, 180)
		P.use(b, "fire", -0.7, 0.2, -2.9, -90)
	end,
}
