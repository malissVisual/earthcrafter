-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local HALF, PARTS = 11.7, 8 -- polovina délky oblouku a počet dílů

-- výška mostovky v místě z
local function deck(z: number): number
	return 4.4 * (1 - (z / HALF) ^ 2)
end

return {
	id = "bamboo_bridge", name = "Bamboo Bridge", info = "An arched bridge over a koi pond. Fish from the top!",
	tier = 2, order = 4, price = 300, points = 28,
	size = V(6, 13, 24), place = "land",
	stages = {
		{ name = "Dig the Pond", need = { stone = 16 } },
		{ name = "Bamboo Arch", need = { bamboo = 24, rope = 4 } },
		{ name = "Plank Deck", need = { wood = 14 } },
		{ name = "Railing", need = { bamboo = 14, rope = 4 } },
		{ name = "Bridge Roof", need = { bamboo = 8, leaves = 10 } },
	},
	upgrades = {
		{ name = "Totem Gate", info = "Two guardians and torches at the entrance", price = 300, need = { wood = 10, stone = 4 }, build = function(b)
			P.on(b, "totem", -2.4, 0, -11.4, 0, V(1.2, 6.4, 1.1))
			P.on(b, "totem", 2.4, 0, -11.4, 0, V(1.2, 6.4, 1.1))
			P.on(b, "torch", -2.8, 0, -9.6)
			P.on(b, "torch", 2.8, 0, -9.6)
			P.on(b, "torch", -2.8, 0, 11.2)
			P.on(b, "torch", 2.8, 0, 11.2)
			P.on(b, "log_post", -2.4, 0, 9.6, 0, V(0.6, 1.2, 0.6))
		end },
		{ name = "Koi Garden", info = "Lily pads, flowers and a bench to watch the fish", price = 350, need = { leaves = 14, wood = 6 }, build = function(b)
			P.on(b, "bench", -1.4, 4.2, 0, -90, V(3, 1.5, 1))
			for _, spot in { V(-2.1, -0.75, -3.6), V(2, -0.75, 1.8), V(2.1, -0.75, -1.4), V(-2, -0.75, 3) } do
				b:add("leaf_funnel", CFrame.new(spot) * CFrame.Angles(0, spot.Z, 0), V(1.5, 0.3, 1.5))
			end
			-- zlaté rybky těsně pod hladinou
			for _, spot in { V(-2.3, -1, 0.6), V(2.3, -1, 3.4), V(2.3, -1, -3.2) } do
				b:box(V(0.3, 0.25, 1), CFrame.new(spot) * CFrame.Angles(0, spot.Z * 0.6, 0), Color3.fromRGB(250, 130, 50), nil, false)
			end
			P.garden(b, { { "flower", -2.8, 6.4, 0.9 }, { "flower", 2.8, -6.4, 0.9 }, { "flower", 2.7, 7.4, 0.8 }, { "fern", -2.7, -7.6, 0.6 } })
			P.use(b, "bench", 0.6, 4.4, 0, 90)
		end },
		{ name = "Lantern Arch", info = "The whole bridge glows at night", price = 400, need = { bamboo = 8, rope = 8 }, build = function(b)
			for _, z in { -7.8, 7.8 } do
				for _, x in { -2.45, 2.45 } do
					P.post(b, "bamboo_pole", x, z, deck(z), deck(z) + 3.4, 0.4)
					P.on(b, "lantern", x, deck(z) + 3.3, z)
				end
			end
		end },
	},
	build = function(b)
		b:stage(1)
		b:dig(V(0, -0.75, 0), V(5.4, 1.5, 11))
		b:dig(V(0, -2.25, 0), V(5.4, 1.5, 11))
		b:water(V(0, -1.85, 0), V(5.4, 2.3, 11))
		for index = -2, 2 do
			P.on(b, "stone_block", -2.75, -0.8, index * 2.15, 90 + index * 5, V(2.1, 1.15, 0.9))
			P.on(b, "stone_block", 2.75, -0.8, index * 2.15, 90 - index * 5, V(2.1, 1.15, 0.9))
		end
		for _, z in { -5.6, 5.6 } do
			P.on(b, "stone_block", 0, -0.8, z, z, V(3.4, 1.1, 0.9))
		end
		P.garden(b, { { "boulder", -2.4, -5.6, 0.5 }, { "boulder", 2.3, 5.7, 0.55 }, { "fern", 2.4, -5.9, 0.7 }, { "fern", -2.4, 5.8, 0.7 } })

		b:stage(2)
		local step = HALF * 2 / PARTS
		for index = 1, PARTS do
			local from, to = -HALF + step * (index - 1), -HALF + step * index
			for _, x in { -1.8, 1.8 } do
				P.beam(b, "bamboo_beam", V(x, deck(from) - 0.55, from), V(x, deck(to) - 0.55, to), 0.7)
			end
		end
		for _, z in { -3.6, 3.6 } do
			for _, x in { -1.8, 1.8 } do
				P.lean(b, "bamboo_pole", V(x * 1.3, -3, z * 1.15), V(x, deck(z) - 0.6, z), 0.7)
			end
		end

		b:stage(3)
		for index = 1, PARTS do
			local from, to = -HALF + step * (index - 1), -HALF + step * index
			local a, c = V(0, deck(from), from), V(0, deck(to), to)
			b:add("plank_floor", CFrame.lookAt((a + c) / 2, c) * CFrame.new(0, -0.15, 0), V(4.6, 0.3, (c - a).Magnitude + 0.12))
		end

		b:stage(4)
		for index = 1, PARTS do
			local from, to = -HALF + step * (index - 1), -HALF + step * index
			P.wall(b, "bamboo_railing", V(-2.1, deck(to), to), V(-2.1, deck(from), from), 2.3, nil, 1)
			P.wall(b, "bamboo_railing", V(2.1, deck(from), from), V(2.1, deck(to), to), 2.3, nil, 1)
		end

		b:stage(5)
		for _, z in { -2.6, 2.6 } do
			for _, x in { -2.2, 2.2 } do
				P.post(b, "bamboo_pole", x, z, deck(z) - 0.4, 10.6, 0.6)
			end
			P.beam(b, "bamboo_beam", V(-2.8, 10.5, z), V(2.8, 10.5, z), 0.5)
		end
		P.gable(b, { axis = "z", len = 7.4, half = 3.4, eave = 9.8, ridge = 12.4, rows = 1, cols = 2, barge = 2, bargeWide = 0.45 })
		P.hang(b, "lantern", 0, 10.3, -2.6)
		P.hang(b, "lantern", 0, 10.3, 2.6)
		b:add("fishing_rod", P.at(2.3, 7.3, 1.5, -90), V(0.6, 5.4, 2.8))
		P.on(b, "basket", 1.3, 4.1, 2.2, 0, V(1.1, 1, 1.1))
		P.use(b, "fish", 0.8, 4.4, 0.4, -90)
	end,
}
