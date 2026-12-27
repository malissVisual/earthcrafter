-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

local F = -4 -- podlaha

return {
	id = "underground_house", name = "Underground House", info = "Dig a cozy home under a grassy hill.",
	tier = 2, order = 2, price = 300, points = 32,
	size = V(16, 7, 12), place = "land",
	stages = {
		{ name = "Dig the Entrance", need = { wood = 6 } },
		{ name = "Dig the Room", need = { wood = 8 } },
		{ name = "Clay Walls", need = { clay = 20, stone = 10 } },
		{ name = "Timber Beams", need = { wood = 20 } },
		{ name = "Grass Hill", need = { leaves = 20 } },
		{ name = "Home", need = { wood = 8, rope = 4 } },
	},
	upgrades = {
		{ name = "Hilltop Garden", info = "A palm and flowers grow on your roof", price = 350, need = { leaves = 14, stone = 4 }, build = function(b)
			P.on(b, "palm", -4.4, 3.9, 2.2, 30, V(6, 8, 6))
			P.garden(b, {
				{ "flower", 1.6, -1.8, 1, 0, 4.7 }, { "flower", 3.4, 0.4, 0.9, 0, 5.2 }, { "flower", -1.4, 0.4, 1, 40, 5.2 },
				{ "bush", 4.6, 2.6, 0.8, 0, 4.8 }, { "fern", 0.6, 2.4, 0.9, 0, 5 }, { "boulder", -1.6, 3.4, 0.45, 0, 4.7 },
			})
			P.hang(b, "vine", -4.2, 3.9, -3.1, 0, V(1.4, 2.6, 0.5))
			P.hang(b, "vine", 4.4, 3.9, -3.1, 0, V(1.4, 3, 0.5))
		end },
		{ name = "Storage Nook", info = "Barrels, crates and a big shelf", price = 400, need = { wood = 14, rope = 4 }, build = function(b)
			P.on(b, "shelf", 4.8, F, 0.6, 90, V(3, 5, 1))
			P.on(b, "barrel", 4.3, F, -1, 0, V(1.6, 2.3, 1.6))
			P.on(b, "crate", -4.5, F, -0.9, 8, V(1.6, 1.6, 1.6))
			P.on(b, "crate", -4.5, F + 1.6, -0.9, 24, V(1.2, 1.2, 1.2))
			P.on(b, "basket", 2.2, F, 4.2, 0, V(1.1, 1.1, 1.1))
			P.scaled(b, "pot", 4.8, F + 5, 0.6, 0.6)
			P.garden(b, { { "boulder", -7, 4.4, 0.5 }, { "boulder", 7, 3.4, 0.4 } })
			P.hang(b, "lantern", -3.4, 3.2, 3.4)
			P.use(b, "storage", 2.9, F, 1.4, 180)
		end },
		{ name = "Stone Hearth", info = "A fireplace with a real chimney", price = 500, need = { stone = 12, clay = 6, wood = 4 }, build = function(b)
			P.on(b, "brazier", -4.3, F, 1, 0, V(1.6, 2.6, 1.6))
			P.post(b, "stone_pillar", -1.8, 3.6, 4, 7.4, 1.6)
			P.on(b, "stone_block", -1.8, 7.3, 3.6, 0, V(2.2, 0.5, 2.2))
			P.on(b, "chair", -2.4, F, 0.6, 60)
			P.wall(b, "stone_wall", V(-7.8, -0.2, -4.7), V(-3.2, -0.2, -4.7), 1.5)
			P.wall(b, "stone_wall", V(3.2, -0.2, -4.7), V(7.8, -0.2, -4.7), 1.5)
			P.on(b, "torch", -7.5, 1.2, -4.7)
			P.on(b, "torch", 7.5, 1.2, -4.7)
			P.garden(b, { { "flower", -5.6, -3.5 }, { "flower", 5.8, -3.4 }, { "flower", 7.4, -3.6, 0.8 } })
		end },
	},
	build = function(b)
		b:stage(1)
		b:dig(V(0, -1, -4), V(5, 2, 4))
		b:dig(V(0, -3.4, -3.4), V(5, 3.2, 3.2))
		P.stairs(b, "stone_stairs", 0, -4, F, 0, 180, 3.6, 4)
		P.wall(b, "clay_wall", V(-2.2, F, -2), V(-2.2, F, -6), 4.5)
		P.wall(b, "clay_wall", V(2.2, F, -6), V(2.2, F, -2), 4.5)

		b:stage(2)
		b:dig(V(0, -1.25, 1.8), V(12, 2.5, 7.6))
		b:dig(V(0, -3.75, 1.8), V(12, 2.5, 7.6))
		for _, x in { -5.2, 5.2 } do
			P.post(b, "log_post", x, 4.8, F, 2.4, 0.9)
			P.post(b, "log_post", x, -1.8, F, 3, 1)
		end

		b:stage(3)
		P.floor(b, "stone_tile", -5.6, 5.6, -2, 5.2, F, nil, 0.6, 3.7)
		P.wall(b, "clay_wall", V(5.8, F, 5.3), V(-5.8, F, 5.3), 7)
		P.wall(b, "clay_wall", V(-5.7, F, 5), V(-5.7, F, -2), 7)
		P.wall(b, "clay_wall", V(5.7, F, -2), V(5.7, F, 5), 7)
		P.wall(b, "clay_wall", V(-5.8, F, -2), V(-2, F, -2), 5)
		P.wall(b, "clay_wall", V(2, F, -2), V(5.8, F, -2), 5)

		b:stage(4)
		P.post(b, "log_post", -2.2, -2, F, 3, 0.9)
		P.post(b, "log_post", 2.2, -2, F, 3, 0.9)
		P.beam(b, "log_beam", V(-6.9, 3.4, -2), V(6.9, 3.4, -2), 1)
		P.beam(b, "log_beam", V(-5.8, 2.8, 4.7), V(5.8, 2.8, 4.7), 0.9)
		for _, x in { -5, -2.5, 0, 2.5, 5 } do
			P.beam(b, "log_beam", V(x, 3.6, -2.9), V(x, 3.6, 5.3), 0.8)
		end
		-- křídla vedle vchodu
		P.wall(b, "clay_wall", V(-7.2, -0.3, -2), V(-5.6, -0.3, -2), 3)
		P.wall(b, "clay_wall", V(5.6, -0.3, -2), V(7.2, -0.3, -2), 3)
		P.on(b, "clay_edge", -7.4, -0.2, -2.1, 0, V(1.4, 1.5, 1.5))
		P.on(b, "clay_edge", 7.4, -0.2, -2.1, 0, V(1.4, 1.5, 1.5))
		P.on(b, "log_post", -2.5, 0.4, -5.6, 0, V(0.7, 1.8, 0.7))
		P.on(b, "log_post", 2.5, 0.4, -5.6, 0, V(0.7, 1.8, 0.7))

		b:stage(5)
		P.slope(b, "turf_roof", V(0, 3.95, -3.2), V(0, 4.5, 1), 12.6, { rows = 1, cols = 3 })
		P.slope(b, "turf_roof", V(0, 3.75, 5.7), V(0, 4.5, 0.8), 12.6, { rows = 1, cols = 3 })
		P.slope(b, "turf_roof", V(0, -0.6, 6.9), V(0, 4.2, 5.3), 12, { rows = 1, cols = 3 })
		for _, side in { -1, 1 } do
			P.slope(b, "turf_roof", V(side * 8.1, -0.6, 1.3), V(side * 5.7, 4.2, 1.3), 7.4, { rows = 1, cols = 2 })
			-- roh kopce: tři kusy šikmo mezi bokem a zadkem, nahoře užší
			local low, high = V(side * 7.1, -0.6, 6), V(side * 5.8, 4.3, 5)
			local up = (high - low).Unit
			local right = Vector3.yAxis:Cross(up).Unit
			for index, wide in { 3, 2.3, 1.6 } do
				local middle = low:Lerp(high, (index - 0.5) / 3) + up:Cross(right) * 0.4
				b:add("turf_roof", CFrame.fromMatrix(middle, right, up:Cross(right), up), V(wide, 0.9, (high - low).Magnitude / 3 + 0.4))
			end
		end
		for index = -1, 1 do
			P.on(b, "grass_edge", index * 4.2, 3.75, -3.2, 0, V(4.3, 1.2, 1.4))
		end
		for _, side in { -1, 1 } do
			P.on(b, "grass_edge", side * 6.1, 3.9, 0.8, side * -90, V(7.4, 1.4, 1.5))
			P.scaled(b, "bush", side * 6.9, 0, 5, 0.7)
		end
		P.garden(b, { { "bush", -6.7, -3.4, 0.7 }, { "fern", 6.6, -3.4, 0.9 }, { "boulder", 4.4, -3.4, 0.6 }, { "flower", -4.2, -3.6 } })

		b:stage(6)
		P.on(b, "bed", -1.8, F, 3.1, 90, V(3.4, 2.2, 6.4))
		P.on(b, "chest", 3.6, F, 4, 0, V(2.4, 2.1, 1.7))
		P.on(b, "rug", 0.2, F, -0.2, 0, V(4.6, 0.12, 2.6))
		P.on(b, "torch", -2.5, 2, -5.6, 0, V(0.6, 2.4, 0.6))
		P.on(b, "torch", 2.5, 2, -5.6, 0, V(0.6, 2.4, 0.6))
		P.on(b, "torch", -3.6, -0.6, -1.3, 0, V(0.5, 2, 0.5))
		P.on(b, "torch", 3.6, -0.6, -1.3, 0, V(0.5, 2, 0.5))
		P.use(b, "bed", -0.8, F, 0.3, 180)
	end,
}
