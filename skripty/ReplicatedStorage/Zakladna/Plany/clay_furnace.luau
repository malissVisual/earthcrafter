-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

-- úhledná hromádka cihel: řady po dvou, každá druhá napříč
local function bricks(b, x: number, y: number, z: number, rows: number)
	for row = 0, rows - 1 do
		for side = -1, 1, 2 do
			b:add("stone_block", P.at(x, y + 0.3 + row * 0.6, z, row % 2 * 90) * CFrame.new(0, 0, side * 0.48), V(1.9, 0.58, 0.9), P.BRICK)
		end
	end
end

return {
	id = "clay_furnace", name = "Clay Furnace", info = "Burns clay into bricks. You need them for expert buildings.",
	tier = 2, order = 1, price = 200, points = 26,
	size = V(10, 11, 10), place = "land",
	stages = {
		{ name = "Stone Floor", need = { stone = 16 } },
		{ name = "Clay Kiln", need = { clay = 20 } },
		{ name = "Bamboo Awning", need = { bamboo = 16, rope = 4 } },
		{ name = "Brick Rack", need = { wood = 10, clay = 8 } },
	},
	upgrades = {
		{ name = "Brick Yard", info = "Paths and piles of fresh bricks", price = 250, need = { clay = 14, wood = 4 }, build = function(b)
			bricks(b, 3.9, 0.2, -0.6, 2)
			bricks(b, -4, 0.2, -4.2, 1)
			P.on(b, "stone_tile", -1.4, -0.05, -4.6, 0, V(3, 0.2, 1), P.BRICK)
			P.on(b, "pot", -4.3, 0.2, 0.4, 0, V(1.2, 1.6, 1.2))
			P.on(b, "basket", 1.9, 0.2, 0.9, 0, V(1.3, 1.2, 1.3))
			P.garden(b, { { "flower", 4.8, -4.8, 0.8 }, { "fern", -4.9, -2.6, 0.5 } })
		end },
		{ name = "Tall Chimney", info = "A brick chimney with a stronger draft", price = 350, need = { brick = 12, stone = 6 }, build = function(b)
			P.on(b, "stone_pillar", -1.4, 8.6, 2.2, 0, V(2.2, 3.4, 2.2), P.BRICK)
			P.on(b, "stone_block", -1.4, 12, 2.2, 0, V(2.6, 0.4, 2.6))
			bricks(b, 0.6, 0.2, -3.9, 1)
			P.wall(b, "stone_wall", V(4.7, 0, 4.7), V(1.4, 0, 4.7), 2.4, nil, 1)
			P.on(b, "stone_wall", 4.7, 0, 3.1, -90, V(3.2, 2.4, 0.8))
			P.on(b, "torch", 4.7, 2.3, 4.7)
			P.on(b, "torch", -4.7, 0, -4.8)
			P.hang(b, "lantern", 2.4, 6.6, -3.8)
		end },
	},
	build = function(b)
		b:stage(1)
		P.floor(b, "stone_tile", -4.6, 4.6, -4.2, 4.6, 0.2, P.EARTH, 0.3, 4.6)
		-- kamenný sokl pece
		for index = -1, 1 do
			P.on(b, "stone_block", -4, 0.1, 2.2 + index * 1.9, 90, V(1.9, 1, 0.9))
			P.on(b, "stone_block", 1.2, 0.1, 2.2 + index * 1.9, 90, V(1.9, 1, 0.9))
		end
		P.garden(b, { { "boulder", -4.6, -4, 0.45 }, { "boulder", 4.8, 4.8, 0.4 } })

		b:stage(2)
		P.on(b, "clay_edge", -1.4, 0.1, 2.2, 0, V(4.6, 0.5, 5))
		P.on(b, "furnace", -1.4, 0.5, 2, 0, V(4.9, 9, 4.6))
		P.on(b, "clay_edge", -1.4, 0.1, 4.6, 0, V(5, 1.4, 0.8))
		for _, x in { -3.6, 0.8 } do
			P.on(b, "clay_edge", x, 0.1, -0.5, 0, V(1.2, 1.5, 1.2))
			P.scaled(b, "pot", x, 1.6, -0.5, 0.6)
		end
		P.on(b, "pot", 1.9, 0.2, 4, 0)
		P.on(b, "pot", 0.4, 0.2, 5.1, 0, V(0.9, 1.1, 0.9))
		P.on(b, "clay_edge", 3.6, 0.1, 4, 0, V(1.8, 0.8, 1.2))

		b:stage(3)
		for _, x in { -4.5, 4.5 } do
			P.post(b, "bamboo_pole", x, -4, 0, 6.7, 0.8)
			P.post(b, "bamboo_pole", x, -0.2, 0, 8.2, 0.8)
			P.beam(b, "bamboo_beam", V(x, 6.6, -4.6), V(x, 8.35, 0.1), 0.5)
			P.lean(b, "bamboo_pole", V(x, 5, -4), V(x * 0.72, 6.7, -4), 0.4)
		end
		P.beam(b, "bamboo_beam", V(-5.2, 6.8, -4), V(5.2, 6.8, -4), 0.6)
		P.beam(b, "bamboo_beam", V(-5.2, 8.3, -0.2), V(5.2, 8.3, -0.2), 0.6)
		P.slope(b, "bamboo_roof", V(0, 6.65, -5.5), V(0, 8.8, 0.1), 11.4, { rows = 1, cols = 3 })
		for index = -2, 2 do
			P.lean(b, "palm_leaf", V(index * 2.3, 8.9, -0.2), V(index * 2.3 + 0.2, 7.2, -4.9), 1.6)
		end

		b:stage(4)
		P.on(b, "shelf", 4, 0.2, 2.2, 90, V(3.4, 4.6, 1.2))
		P.on(b, "table", -3.9, 0.2, -2.2, -90, V(3, 2.4, 1.6))
		P.on(b, "stone_block", -3.9, 2.6, -2.8, 80, V(1, 0.5, 0.6), P.BRICK)
		P.on(b, "stone_block", -3.9, 2.6, -1.6, 96, V(1, 0.5, 0.6), P.BRICK)
		bricks(b, 3.8, 0.2, -2.9, 3)
		P.on(b, "barrel", 2.4, 0.2, 2.4, 0, V(1.5, 2.2, 1.5))
		P.hang(b, "lantern", -2.6, 6.6, -3.8)
		P.garden(b, { { "bush", -4.8, 4.8, 0.5 }, { "fern", 4.8, -4.8, 0.6 } })
		P.use(b, "furnace", -1.2, 0.2, -2.2, 180)
	end,
}
