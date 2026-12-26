-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local F = 16 -- vyhlídka
local S = 3.8 -- osa schodů a podest od středu

return {
	id = "watchtower", name = "Watchtower", info = "Climb up and spot rare resources all over the island.",
	tier = 2, order = 6, price = 450, points = 36,
	size = V(12, 28, 12), place = "land",
	stages = {
		{ name = "Log Frame", need = { stone = 6, wood = 14 } },
		{ name = "Spiral Stairs", need = { wood = 14 } },
		{ name = "Bracing", need = { bamboo = 16, rope = 8 } },
		{ name = "Lookout Deck", need = { wood = 14, bamboo = 14 } },
		{ name = "Cross Roof", need = { leaves = 24, rope = 4 } },
		{ name = "Lookout Gear", need = { wood = 6, bamboo = 2 } },
	},
	upgrades = {
		{ name = "Island Banners", info = "Long red banners show who lives here", price = 350, need = { rope = 8, bamboo = 6, leaves = 2 }, build = function(b)
			for _, turn in { 0, 90, 180, 270 } do
				local side = P.at(0, 0, 0, turn)
				b:box(V(2.2, 5.6, 0.14), side * CFrame.new(0, F - 2.7, -5.88), P.RED, Enum.Material.Fabric, false)
				b:box(V(1.1, 1.1, 0.16), side * CFrame.new(0, F - 2.7, -5.9) * CFrame.Angles(0, 0, math.pi / 4), P.CREAM, Enum.Material.Fabric, false)
			end
			P.post(b, "bamboo_pole", 0, 0, 26.6, 30.4, 0.3)
			b:box(V(2.4, 1.3, 0.12), CFrame.new(1.3, 29.6, 0), P.RED, Enum.Material.Fabric, false)
		end },
		{ name = "Ground Store", info = "A chest and barrels under the stairs", price = 400, need = { wood = 16, rope = 2 }, build = function(b)
			-- chodí se k ní zezadu, vpředu jsou schody nízko
			P.on(b, "chest", 2.8, 0, 2.7, 180, V(2.6, 2.2, 1.7))
			P.on(b, "crate", 0.6, 0, 0.9, 10, V(1.6, 1.6, 1.6))
			P.on(b, "crate", -1.2, 0, 1.6, 30, V(1.4, 1.4, 1.4))
			P.on(b, "barrel", -4.2, 0, 3.4)
			P.on(b, "barrel", -4.4, 0, 1.4, 0, V(1.6, 2.2, 1.6))
			P.on(b, "basket", -2.6, 0, 3.8)
			P.on(b, "torch", -5.4, 0, -5.4)
			P.on(b, "torch", 5.6, 0, -6)
			P.garden(b, { { "flower", 5.4, -1.4 } })
			P.use(b, "storage", 2.8, 0, 4.8, 0)
		end },
		{ name = "Signal Lights", info = "Lanterns and flowers on every corner", price = 500, need = { bamboo = 8, leaves = 8 }, build = function(b)
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					P.hang(b, "lantern", x * 6.2, 21.6, z * 5.4)
				end
			end
			P.on(b, "planter", 4.9, F, 0.6, 90, V(2.6, 1.8, 1))
			P.on(b, "planter", 0.6, F, -5, 0, V(2.6, 1.8, 1))
			P.hang(b, "vine", -5.6, F - 0.2, 0, 90, V(1.6, 6, 0.5))
			P.hang(b, "vine", 5.8, F - 0.2, -3.4, -90, V(1.6, 5, 0.5))
			P.garden(b, { { "bush", -5, 4.8, 0.5 } })
		end },
	},
	build = function(b)
		b:stage(1)
		for _, x in { -5.4, 5.4 } do
			for _, z in { -5.4, 5.4 } do
				P.post(b, "log_post", x, z, 0, F - 0.3, 0.9)
				P.on(b, "boulder", x, -0.4, z, x * z * 7, V(1.7, 1.4, 1.7))
			end
		end
		P.post(b, "log_post", 0, 0, 0, F - 0.3, 1.5, P.BARK)
		for _, y in { 7.6, F - 0.6 } do
			P.beam(b, "log_beam", V(-5.4, y, 5.4), V(5.4, y, 5.4), 0.6)
			P.beam(b, "log_beam", V(5.4, y, -5.4), V(5.4, y, 5.4), 0.6)
			P.beam(b, "log_beam", V(-5.4, y, -5.4), V(5.4, y, -5.4), 0.6)
			P.beam(b, "log_beam", V(-5.4, y, -5.4), V(-5.4, y, 5.4), 0.6)
		end

		b:stage(2)
		-- točí se dokola: vpředu, vpravo, vzadu, vlevo
		P.stairs(b, "plank_stairs", 0, -S, 0, 4, 90, 3.2)
		P.on(b, "plank_floor", S, 3.7, -S, 0, V(3.8, 0.3, 3.6))
		P.stairs(b, "plank_stairs", S, 0, 4, 8, 0, 3.2)
		P.on(b, "plank_floor", S, 7.7, S, 90, V(3.8, 0.3, 3.6))
		P.stairs(b, "plank_stairs", 0, S, 8, 12, -90, 3.2)
		P.on(b, "plank_floor", -S, 11.7, S, 0, V(3.8, 0.3, 3.6))
		P.stairs(b, "plank_stairs", -S, 0, 12, F, 180, 3.2)

		b:stage(3)
		-- podpěry podest od středového sloupu a šikmé zábradlí
		P.lean(b, "bamboo_pole", V(0, 1.6, 0), V(S, 3.7, -S), 0.5)
		P.lean(b, "bamboo_pole", V(0, 5.6, 0), V(S, 7.7, S), 0.5)
		P.lean(b, "bamboo_pole", V(0, 9.6, 0), V(-S, 11.7, S), 0.5)
		P.wall(b, "rope_railing", V(-2, 0, -5.4), V(2, 4, -5.4), 2.4, nil, 1)
		P.wall(b, "rope_railing", V(5.4, 4, -2), V(5.4, 8, 2), 2.4, nil, 1)
		P.wall(b, "rope_railing", V(2, 8, 5.4), V(-2, 12, 5.4), 2.4, nil, 1)
		P.wall(b, "rope_railing", V(-5.4, 12, 2), V(-5.4, F, -2), 2.4, nil, 1)
		P.wall(b, "bamboo_railing", V(2, 4, -5.4), V(5.4, 4, -5.4), 2.4, nil, 1)
		P.wall(b, "bamboo_railing", V(5.4, 8, 2), V(5.4, 8, 5.4), 2.4, nil, 1)
		P.wall(b, "bamboo_railing", V(-2, 12, 5.4), V(-5.4, 12, 5.4), 2.4, nil, 1)
		-- zavětrování jen tam, kde nevadí schodům
		P.beam(b, "bamboo_beam", V(-5.5, 0.6, -5.2), V(-5.5, 7.4, 5.2), 0.45)
		P.beam(b, "bamboo_beam", V(-5.5, 7.4, -5.2), V(-5.5, 0.6, 5.2), 0.45)
		P.beam(b, "bamboo_beam", V(5.2, 0.6, 5.5), V(-5.2, 7.4, 5.5), 0.45)
		P.beam(b, "bamboo_beam", V(5.2, 7.4, 5.5), V(-5.2, 0.6, 5.5), 0.45)
		P.beam(b, "bamboo_beam", V(5.2, 8, -5.5), V(-5.2, 15.2, -5.5), 0.45)
		P.beam(b, "bamboo_beam", V(5.2, 15.2, -5.5), V(-5.2, 8, -5.5), 0.45)

		b:stage(4)
		-- nad schody zůstává díra ve tvaru L
		P.floor(b, "plank_floor", -5.8, 5.8, -5.8, -2, F, nil, 0.3, 3.9)
		P.floor(b, "plank_floor", -1.8, 5.8, -2, 1.9, F, nil, 0.3, 3.9)
		P.on(b, "plank_floor", 3.45, F - 0.3, 3.85, 0, V(4.7, 0.3, 3.9))
		for _, x in { -5.4, 5.4 } do
			for _, z in { -5.4, 5.4 } do
				P.post(b, "bamboo_pole", x, z, F - 0.2, 23, 0.8)
			end
		end
		P.wall(b, "bamboo_railing", V(-5.4, F, -5.5), V(5.4, F, -5.5))
		P.wall(b, "bamboo_railing", V(5.5, F, -5.4), V(5.5, F, 5.4))
		P.wall(b, "bamboo_railing", V(5.4, F, 5.5), V(1.2, F, 5.5), nil, nil, 1)
		P.wall(b, "bamboo_railing", V(-5.5, F, -2), V(-5.5, F, -5.4), nil, nil, 1)
		P.wall(b, "bamboo_railing", V(-1.7, F, 1.8), V(-1.7, F, -1.9), nil, nil, 1)
		P.wall(b, "bamboo_railing", V(1.2, F, 1.8), V(-1.7, F, 1.8), nil, nil, 1)
		P.wall(b, "bamboo_railing", V(1.2, F, 5.4), V(1.2, F, 1.8), nil, nil, 1)

		b:stage(5)
		for _, side in { -5.4, 5.4 } do
			P.beam(b, "bamboo_beam", V(-6.2, 22.6, side), V(6.2, 22.6, side), 0.6)
			P.beam(b, "bamboo_beam", V(side, 22.9, -6.2), V(side, 22.9, 6.2), 0.6)
		end
		-- dvě sedlové střechy přes sebe, štít je na každou stranu
		P.gable(b, { axis = "x", len = 13.2, half = 6.6, eave = 22.2, ridge = 26.6, rows = 2, cols = 3, barge = 2, bargeWide = 0.55 })
		P.gable(b, { axis = "z", len = 13.2, half = 6.6, eave = 22.2, ridge = 26.6, rows = 2, cols = 3, barge = 2, bargeWide = 0.55 })

		b:stage(6)
		P.on(b, "barrel", 4.4, F, 4.4, 0, V(1.6, 2.2, 1.6))
		P.on(b, "crate", 2.5, F, 4.6, 10, V(1.4, 1.4, 1.4))
		P.on(b, "chair", 4.3, F, 2, 90)
		P.hang(b, "lantern", 0, 22.4, -5.4)
		P.garden(b, { { "bush", 5, -5, 0.5 }, { "fern", -4.8, 3.4, 0.7 }, { "flower", -5.4, 2 }, { "boulder", -3.4, 5.2, 0.4 } })
		P.use(b, "lookout", 3, F, -4, 0)
	end,
}
