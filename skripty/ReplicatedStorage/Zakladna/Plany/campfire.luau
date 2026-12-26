-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "campfire", name = "Campfire", info = "Warm light and a hot snack. Everybody meets here.",
	tier = 1, order = 2, price = 0, points = 8,
	size = V(8, 6, 8), place = "land",
	stages = {
		{ name = "Fire Ring", need = { stone = 6 } },
		{ name = "Log Seats", need = { wood = 6, bamboo = 4 } },
	},
	upgrades = {
		{ name = "Cooking Tripod", info = "A pot over the flames", price = 40, need = { bamboo = 5, clay = 3 }, build = function(b)
			for _, angle in { 30, 150, 270 } do
				local foot = P.at(0, 0, 0, angle) * CFrame.new(0, 0, -2.5)
				P.lean(b, "bamboo_pole", foot.Position, V(0, 6, 0) - foot.LookVector * 0.35, 0.35)
			end
			P.post(b, "bamboo_pole", 0, 0, 3.9, 5.7, 0.14, P.DARK)
			P.on(b, "pot", 0, 2.4, 0, 0, V(1.7, 1.7, 1.7), P.DARK)
			P.on(b, "basket", -3.1, 0, -2.9, 0, V(1.2, 1.1, 1.2))
		end },
		{ name = "Story Circle", info = "A totem that listens to your tales", price = 80, need = { wood = 6, stone = 4 }, build = function(b)
			P.on(b, "totem", 0, 0, 3.3, 0, V(1.5, 6, 1.4))
			P.on(b, "torch", -3.5, 0, -3.5)
			P.on(b, "torch", 3.5, 0, -3.5)
			P.garden(b, { { "flower", -1.6, 3.7, 0.8 }, { "flower", 1.7, 3.6, 0.9 }, { "bush", -3.4, 3.4, 0.4 } })
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -2.9, 2.9, -2.9, 2.9, 0.12, P.EARTH, 0.24, 3)
		P.on(b, "campfire", 0, 0.1, 0, 0, V(4, 1.6, 4))

		b:stage(2)
		-- tři klády dokola, vepředu je volno pro hráče
		P.on(b, "log_beam", 0, 0, 2.7, 0, V(4.4, 1.1, 1.1))
		P.on(b, "log_beam", -2.9, 0, 0, 84, V(3.8, 1.1, 1.1))
		P.on(b, "log_beam", 2.9, 0, 0, -84, V(3.8, 1.1, 1.1))
		-- závětří z bambusu
		P.wall(b, "bamboo_lattice", V(1.5, 0, 3.7), V(-1.5, 0, 3.7), 3.4)
		P.wall(b, "bamboo_lattice", V(3.7, 0, 1.9), V(1.7, 0, 3.7), 2.8, nil, 1)
		P.wall(b, "bamboo_lattice", V(-1.7, 0, 3.7), V(-3.7, 0, 1.9), 2.8, nil, 1)
		P.garden(b, { { "fern", -3.5, -2, 0.5 }, { "boulder", 3.4, -2.6, 0.35 }, { "fern", 3.3, 3.3, 0.5 } })
		P.use(b, "fire", 0, 0, -3, 180)
	end,
}
