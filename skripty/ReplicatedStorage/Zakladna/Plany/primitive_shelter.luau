-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "primitive_shelter", name = "Primitive Shelter", info = "A leafy roof over your head. Sleep here to run faster.",
	tier = 1, order = 1, price = 0, points = 8,
	size = V(12, 8, 10), place = "land",
	stages = {
		{ name = "Bamboo Poles", need = { bamboo = 8 } },
		{ name = "Palm Roof", need = { leaves = 10, rope = 2 } },
		{ name = "First Bed", need = { wood = 4, leaves = 2 } },
	},
	upgrades = {
		{ name = "Leaf Walls", info = "Woven walls keep the wind out", price = 40, need = { bamboo = 6, leaves = 4 }, build = function(b)
			P.wall(b, "bamboo_lattice", V(4.6, 0.2, 3.9), V(-4.6, 0.2, 3.9), 3.4)
			P.wall(b, "bamboo_lattice", V(-5, 0.2, 3.4), V(-5, 0.2, 0.2), 3.4)
			P.wall(b, "bamboo_lattice", V(5, 0.2, 0.2), V(5, 0.2, 3.4), 3.4)
			P.hang(b, "vine", -5.3, 4.4, 1.2, 90, V(1.4, 3.6, 0.5))
			P.hang(b, "vine", 5.3, 4.4, 2.4, -90, V(1.4, 3.6, 0.5))
			P.hang(b, "lantern", -3.4, 7.3, -3.6)
			P.garden(b, { { "fern", 5.2, 4.3, 0.8 } })
		end },
		{ name = "Cozy Camp", info = "Rug, torches and flowers", price = 80, need = { wood = 6, leaves = 6 }, build = function(b)
			P.on(b, "rug", -2.2, 0.2, 0.2, 90, V(7, 0.12, 4))
			P.on(b, "crate", 3.6, 0.2, 2.8, 8, V(1.6, 1.6, 1.6))
			P.scaled(b, "pot", 3.6, 1.8, 2.8, 0.6)
			P.on(b, "basket", 0.6, 0.2, 3, 20)
			P.on(b, "torch", -5.4, 0, -4.6)
			P.on(b, "torch", 5.4, 0, -4.6)
			P.garden(b, { { "flower", -5.4, -1.6 }, { "flower", 5.5, -2, 0.8 }, { "fern", 4.2, -4.4, 0.6 } })
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -5, 5, -3.8, 4.2, 0.2, P.EARTH, 0.3)
		for _, x in { -5, 5 } do
			P.post(b, "bamboo_pole", x, -3.6, 0, 7.4, 1.1)
			P.post(b, "bamboo_pole", x, 3.8, 0, 4.1, 1.1)
			P.beam(b, "bamboo_beam", V(x, 7.6, -4.4), V(x, 4, 4.6), 0.6)
		end
		P.beam(b, "bamboo_beam", V(-5.9, 7.4, -3.6), V(5.9, 7.4, -3.6), 0.8)
		P.beam(b, "bamboo_beam", V(-5.9, 4.1, 3.8), V(5.9, 4.1, 3.8), 0.8)

		b:stage(2)
		for _, x in { -2.6, 0, 2.6 } do
			P.beam(b, "bamboo_beam", V(x, 7.9, -4.4), V(x, 4.3, 4.6), 0.4)
		end
		P.leafRoof(b, V(0, 3.9, 5.9), V(0, 8.3, -5.4), 11.4, 3, 7, V(2.2, 0.6, 5))

		b:stage(3)
		P.on(b, "sleeping_mat", -2.2, 0.2, 0, 0)
		P.on(b, "bench", 3.6, 0.2, -0.4, 90)
		P.hang(b, "lantern", 1.6, 7.1, -3.6)
		P.garden(b, {
			{ "boulder", -5.2, -2, 0.5 }, { "boulder", 5.2, 1.6, 0.4 },
			{ "bush", -5, 4.2, 0.6 }, { "fern", -4.8, -4.4, 0.8 }, { "flower", -3.4, -4.5 },
		})
		P.use(b, "bed", 0.6, 0.2, -0.6, 90)
	end,
}
