-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

return {
	id = "fruit_stall", name = "Jungle Fruit Stall", info = "Travellers stop by and leave coins while you build.",
	tier = 2, order = 8, price = 350, points = 28,
	size = V(12, 11, 8), place = "land",
	stages = {
		{ name = "Stall Frame", need = { bamboo = 18, rope = 4 } },
		{ name = "Counter", need = { wood = 14 } },
		{ name = "Thatch Roof", need = { leaves = 14 } },
		{ name = "Striped Awning", need = { rope = 6, bamboo = 4 } },
		{ name = "Fresh Fruit", need = { leaves = 8, wood = 8 } },
	},
	upgrades = {
		{ name = "Juice Corner", info = "Cool drinks for thirsty guests", price = 300, need = { wood = 8, leaves = 6 }, build = function(b)
			P.on(b, "rain_barrel", 3.1, 0, -2.4, 0, V(1.7, 2.2, 1.7))
			P.on(b, "table", -4.3, 0, -2.6, 0, V(2.4, 2, 1.6))
			P.on(b, "chair", -5.4, 0, -2.6, -90, V(1.3, 2.7, 1.3))
			P.on(b, "chair", -3.2, 0, -2.6, 90, V(1.3, 2.7, 1.3))
			P.scaled(b, "pot", -4.7, 2, -2.6, 0.5)
			P.scaled(b, "pot", -3.8, 2, -2.4, 0.4)
			P.on(b, "rug", -0.2, 0.02, -2.9, 0, V(4.4, 0.12, 2))
		end },
		{ name = "Party Flags", info = "Colourful flags and lights bring more guests", price = 400, need = { rope = 8, bamboo = 6 }, build = function(b)
			P.post(b, "bamboo_pole", -5.6, -3.6, 0, 8, 0.4)
			P.post(b, "bamboo_pole", 5.6, -3.6, 0, 8, 0.4)
			local colors = { P.RED, Color3.fromRGB(250, 200, 70), Color3.fromRGB(70, 190, 200) }
			for index = 0, 5 do
				local function sag(at: number): Vector3
					return V(-5.6 + at * 11.2 / 6, 7.7 - math.sin(at / 6 * math.pi) * 0.9, -3.6)
				end
				local a, c = sag(index), sag(index + 1)
				P.beam(b, "bamboo_beam", a, c, 0.12, P.CREAM)
				local middle = (a + c) / 2
				b:box(V(0.8, 0.8, 0.08), CFrame.new(middle - V(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 4), colors[index % 3 + 1], Enum.Material.Fabric, false)
			end
			P.on(b, "lantern", -5.6, 8, -3.6)
			P.on(b, "lantern", 5.6, 8, -3.6)
		end },
	},
	build = function(b)
		b:stage(1)
		for _, x in { -5, 5 } do
			P.post(b, "bamboo_pole", x, -0.6, 0, 7.4, 0.8)
			P.post(b, "bamboo_pole", x, 3.2, 0, 7.4, 0.8)
			P.beam(b, "bamboo_beam", V(x, 7.4, -1.2), V(x, 7.4, 3.8), 0.6)
		end
		P.beam(b, "bamboo_beam", V(-5.7, 7.5, -0.6), V(5.7, 7.5, -0.6), 0.6)
		P.beam(b, "bamboo_beam", V(-5.7, 7.5, 3.2), V(5.7, 7.5, 3.2), 0.6)
		P.wall(b, "bamboo_lattice", V(4.8, 0.2, 3.3), V(-4.8, 0.2, 3.3), 4.4)
		P.floor(b, "stone_tile", -5, 5, -1, 3.4, 0.2, P.EARTH, 0.3, 5)

		b:stage(2)
		-- pult má vpravo mezeru, aby se dalo jít dovnitř
		for index = 0, 1 do
			P.on(b, "log_beam", -1.3, 0.2 + index * 1.05, -0.8, 0, V(6.8, 1.1, 1))
		end
		P.on(b, "plank_floor", -1.3, 2.3, -0.9, 0, V(7.4, 0.3, 1.7))
		P.on(b, "shelf", -3, 0.2, 2.6, 0, V(3.4, 5, 1.1))
		P.on(b, "crate", 0, 0.2, 2.5, 5, V(1.6, 1.6, 1.6))
		P.on(b, "crate", 1.7, 0.2, 2.6, -8, V(1.5, 1.5, 1.5))
		P.on(b, "crate", 0.8, 1.75, 2.6, 14, V(1.3, 1.3, 1.3))

		b:stage(3)
		P.gable(b, { z = 1.3, axis = "x", len = 12, half = 3.2, eave = 7.2, ridge = 9.8, rows = 1, cols = 3, barge = 2, bargeWide = 0.5 })
		P.gableFill(b, "bamboo_wall", "x", -5, 1.3, 7.6, 2.4, 1.8, 4)
		P.gableFill(b, "bamboo_wall", "x", 5, 1.3, 7.6, 2.4, 1.8, 4)

		b:stage(4)
		-- pruhovaná plachta nad pultem
		for index = 0, 5 do
			P.slope(b, "stone_tile", V(-5 + index * 2, 5.9, -3.6), V(-5 + index * 2, 7.4, -0.7), 2, { rows = 1, cols = 1, thick = 0.16, color = if index % 2 == 0 then P.RED else P.CREAM })
			b:box(V(1.96, 0.6, 0.14), CFrame.new(-5 + index * 2, 5.72, -3.6), if index % 2 == 0 then P.RED else P.CREAM, Enum.Material.Fabric, false)
		end
		P.lean(b, "bamboo_pole", V(-5, 4.4, -0.7), V(-5, 5.95, -3.4), 0.3)
		P.lean(b, "bamboo_pole", V(5, 4.4, -0.7), V(5, 5.95, -3.4), 0.3)

		b:stage(5)
		P.scaled(b, "crop_pumpkin", -4, 2.6, -0.9, 0.7)
		P.scaled(b, "crop_pumpkin", -2.7, 2.6, -1, 0.55)
		P.scaled(b, "basket", -1.2, 2.6, -0.9, 0.8)
		P.scaled(b, "crop_carrot", -1.2, 3.4, -0.9, 0.8)
		P.scaled(b, "basket", 0.3, 2.6, -0.9, 0.8)
		P.scaled(b, "crop_carrot", 0.3, 3.4, -0.9, 0.8, 120)
		P.scaled(b, "pot", 1.6, 2.6, -0.9, 0.6)
		P.hang(b, "lantern", -4, 7.2, -0.6)
		P.hang(b, "lantern", 3.4, 7.2, -0.6)
		P.on(b, "barrel", 4.9, 0, -2, 0, V(1.6, 2.2, 1.6))
		P.scaled(b, "crop_pumpkin", 4.9, 2.2, -2, 0.7)
		P.garden(b, { { "bush", -5.5, 2, 0.5 }, { "flower", 5.6, 0.4 }, { "fern", 5.5, 3, 0.6 }, { "boulder", -5.6, 3.6, 0.35 } })
		P.use(b, "guest", -0.4, 0, -3, 180)
	end,
}
