-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "hammock_grove", name = "Hammock Grove", info = "Two palms, one hammock, zero worries.",
	tier = 1, order = 6, price = 40, points = 8,
	size = V(16, 12, 8), place = "land",
	stages = {
		{ name = "Two Palms", need = { wood = 5, leaves = 7 } },
		{ name = "Hammock", need = { rope = 6, bamboo = 4 } },
	},
	upgrades = {
		{ name = "Lantern String", info = "Party lights between the palms", price = 60, need = { rope = 4, bamboo = 4 }, build = function(b)
			-- provaz prověšený mezi palmami
			local points = { V(-4.4, 7.4, -0.4), V(-2.2, 6.7, -0.4), V(0, 6.4, -0.4), V(2.2, 6.7, -0.4), V(4.4, 7.4, -0.4) }
			for index = 1, 4 do
				P.beam(b, "bamboo_beam", points[index], points[index + 1], 0.14, P.DARK)
			end
			for index = 2, 4 do
				P.hang(b, "lantern", points[index].X, points[index].Y, -0.4, 0, V(0.8, 1.2, 0.8))
			end
		end },
		{ name = "Hibiscus Garden", info = "Flowers, a lounger and a cool drink", price = 90, need = { wood = 5, leaves = 7 }, build = function(b)
			P.on(b, "lounger", 5.6, 0.1, -1.4, 14, V(2, 2, 4.8))
			P.on(b, "crate", 3.6, 0.1, -2.6, 10, V(1.3, 1.3, 1.3))
			P.scaled(b, "pot", 3.6, 1.4, -2.6, 0.5)
			P.on(b, "torch", -2.6, 0, -3.5)
			P.on(b, "torch", 2.6, 0, -3.5)
			P.garden(b, { { "flower", -7.2, 2.6 }, { "flower", 7.3, 2.4 }, { "flower", -3, 3, 0.8 }, { "flower", 2.7, 3.2 }, { "fern", 0, 3.4, 0.7 } })
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -3.6, 3.6, -3, 1.6, 0.1, P.EARTH, 0.24, 3.6)
		P.on(b, "palm", -4.7, -0.1, 1, 20, V(8.4, 11.6, 8.4))
		P.on(b, "palm", 4.7, -0.1, 1, 200, V(8.4, 12.8, 8.4))
		P.garden(b, { { "boulder", -6.4, 2.8, 0.6 }, { "boulder", 6.6, 2.9, 0.4 }, { "bush", -6.4, -1, 0.6 } })

		b:stage(2)
		P.on(b, "hammock", 0, 1.3, 0.8, 0, V(8.8, 3.4, 2.6))
		P.on(b, "log_beam", -4.6, 0, -2.6, 24, V(3, 1.1, 1.1))
		P.on(b, "rug", 0, 0.1, -1.2, 0, V(5, 0.12, 2.6))
		P.on(b, "basket", 2.8, 0.1, 0.9)
		P.garden(b, { { "fern", 6.6, -2.6, 0.7 }, { "flower", -7, -3, 0.9 } })
		P.use(b, "bench", 0, 0.1, -1.4, 180)
	end,
}
