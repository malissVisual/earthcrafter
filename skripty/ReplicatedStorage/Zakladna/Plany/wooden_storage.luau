-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local X = -1.6 -- střed srubu, vpravo zůstává místo na přístavek

return {
	id = "wooden_storage", name = "Wooden Storage", info = "A log barn for your loot. You can carry more of everything.",
	tier = 1, order = 4, price = 50, points = 12,
	size = V(12, 13, 10), place = "land",
	stages = {
		{ name = "Stone Feet", need = { stone = 6, wood = 4 } },
		{ name = "Log Walls", need = { wood = 14 } },
		{ name = "Thatch Roof", need = { leaves = 10, rope = 2 } },
		{ name = "Shelves", need = { wood = 4 } },
	},
	upgrades = {
		{ name = "Side Shed", info = "Room for barrels and crates", price = 90, need = { wood = 8, leaves = 4 }, build = function(b)
			P.post(b, "log_post", 5.5, -2.4, 0, 5.6, 0.8)
			P.post(b, "log_post", 5.5, 4, 0, 5.6, 0.8)
			P.beam(b, "log_beam", V(5.5, 5.5, -3.4), V(5.5, 5.5, 5), 0.7)
			P.slope(b, "thatch", V(6.8, 5.35, 0.8), V(2.7, 7.1, 0.8), 9, { rows = 1, color = P.OLD_THATCH })
			P.on(b, "barrel", 4.9, 0, -1.6)
			P.on(b, "barrel", 3.6, 0, -2.6, 0, V(1.6, 2.2, 1.6))
			P.on(b, "crate", 4.4, 2, 2, 12, V(1.6, 1.6, 1.6))
			P.hang(b, "lantern", 5.5, 5.2, -3)
		end },
		{ name = "Packed Shelves", info = "Stacked up to the roof", price = 150, need = { wood = 8, bamboo = 4, clay = 2 }, build = function(b)
			P.on(b, "shelf", -4, 0.8, -0.3, -90, V(3, 5, 1))
			P.on(b, "chest", 0.5, 0.8, -1, 90, V(2.6, 2, 1.6))
			P.on(b, "crate", 0.3, 3.4, 1.7, 14, V(1.6, 1.6, 1.6))
			P.on(b, "pot", -4.9, 0.8, -3.4, 0, V(1.2, 1.6, 1.2))
			P.on(b, "basket", 1.6, 0.8, -3.4, 0, V(1.3, 1.2, 1.3))
			P.on(b, "torch", -5.6, 0, -4.7)
			P.garden(b, { { "flower", 3.4, -4.6 }, { "flower", -4.6, -4.8, 0.8 }, { "bush", 5.2, -4.4, 0.45 } })
		end },
	},
	build = function(b)
		b:stage(1)
		for _, x in { -5, X, 1.8 } do
			for _, z in { -3.4, 4 } do
				P.on(b, "boulder", x, -0.3, z, x * 40, V(1.7, 1.1, 1.7))
			end
		end
		P.floor(b, "plank_floor", -5.8, 2.6, -4, 4.7, 0.8, nil, 0.3)
		P.on(b, "stone_block", X, 0, -4.6, 0, V(3.4, 0.4, 1))

		b:stage(2)
		for row = 0, 4 do
			local y = 0.8 + 1.4 * row
			P.on(b, "log_beam", X, y, 4.1, 0, V(8.8, 1.45, 1.3))
			P.on(b, "log_beam", X - 3.6, y, 1, 90, V(7.4, 1.45, 1.3))
			P.on(b, "log_beam", X + 3.6, y, 1, 90, V(7.4, 1.45, 1.3))
		end
		P.beam(b, "log_beam", V(X - 4.1, 7.6, -2.4), V(X + 4.1, 7.6, -2.4), 0.8)

		b:stage(3)
		P.gableFill(b, "bamboo_wall", "z", 4.1, X, 7.8, 4.3, 3.2, 6, nil, P.BARK)
		P.gableFill(b, "bamboo_lattice", "z", -2.4, X, 7.9, 4.2, 3.1, 4, 0.05)
		P.gable(b, { x = X, z = 0.5, axis = "z", len = 10.2, half = 4.95, eave = 7.5, ridge = 11.2, rows = 2, cols = 2, color = P.OLD_THATCH })
		-- kladka s bednou
		P.beam(b, "log_beam", V(X, 10.8, -5.8), V(X, 10.8, 0), 0.5)
		P.post(b, "bamboo_pole", X, -5.3, 8.6, 10.7, 0.14, P.CREAM)
		P.on(b, "crate", X, 7.2, -5.3, 20, V(1.4, 1.4, 1.4))

		b:stage(4)
		P.on(b, "shelf", X, 0.8, 2.8, 0, V(3, 5, 1.2))
		P.on(b, "crate", -3.9, 0.8, 2.3, 6, V(1.7, 1.7, 1.7))
		P.on(b, "barrel", 0.4, 0.8, 1.8)
		P.hang(b, "lantern", 1, 7.2, -2.4)
		P.logs(b, 4.4, 0, 2, 90, 3.6, 2, 1.1)
		P.garden(b, { { "bush", 4.8, -3.6, 0.6 }, { "fern", -5.2, -4.6, 0.6 }, { "boulder", 3.6, -4.2, 0.4 } })
		P.use(b, "storage", X, 0.8, -0.9, 180)
	end,
}
