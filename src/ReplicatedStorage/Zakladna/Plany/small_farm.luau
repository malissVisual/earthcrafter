-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English.
local P = require(script.Parent.Parent.Pomocnik)
local V = Vector3.new

-- záhon: rám z klád, hlína a řádky plodin
local function bed(b, x: number, z: number, crop: string, yaw: number?)
	local W, D = 5.6, 3.8
	P.on(b, "stone_tile", x, 0, z, 0, V(W - 0.4, 0.45, D - 0.4), P.SOIL)
	P.on(b, "log_beam", x, 0, z - D / 2 + 0.25, 0, V(W, 0.6, 0.5))
	P.on(b, "log_beam", x, 0, z + D / 2 - 0.25, 0, V(W, 0.6, 0.5))
	P.on(b, "log_beam", x - W / 2 + 0.25, 0, z, 90, V(D - 0.8, 0.6, 0.5))
	P.on(b, "log_beam", x + W / 2 - 0.25, 0, z, 90, V(D - 0.8, 0.6, 0.5))
	for column = -1, 1 do
		for row = -1, 1, 2 do
			P.scaled(b, crop, x + column * 1.55, 0.4, z + row * 0.8, if crop == "crop_corn" then 0.9 + (column + row) % 2 * 0.12 else 0.85, (column * 70 + row * 40) % 360)
		end
	end
end

return {
	id = "small_farm", name = "Small Farm", info = "Plant, wait and harvest. Rainwater makes it grow for free.",
	tier = 2, order = 5, price = 250, points = 28,
	size = V(20, 9, 16), place = "land",
	stages = {
		{ name = "Bamboo Fence", need = { bamboo = 26, rope = 4 } },
		{ name = "Garden Beds", need = { wood = 16, clay = 8 } },
		{ name = "Planting", need = { leaves = 14 } },
		{ name = "Farm Gate", need = { bamboo = 6, leaves = 8, rope = 2 } },
		{ name = "Tool Corner", need = { wood = 12, leaves = 4 } },
	},
	upgrades = {
		{ name = "Pumpkin Patch", info = "One more garden bed", price = 250, need = { wood = 8, clay = 6, leaves = 6 }, build = function(b)
			bed(b, -6, 5.2, "crop_pumpkin")
			P.scaled(b, "crop_pumpkin", -2.4, 0, 6.6, 1.1)
			P.on(b, "basket", -2, 0, 5)
			P.use(b, "farm", -2, 0, 3.8, 90)
		end },
		{ name = "Bean Tunnel", info = "Leafy arches over the garden path", price = 350, need = { bamboo = 14, leaves = 10, rope = 4 }, build = function(b)
			-- tři oblouky přes cestu, mezi nimi listí
			for _, z in { -5, -1.6, 1.8 } do
				local bend = { V(-2.5, 0, z), V(-2.4, 5.4, z), V(-1.2, 7.2, z), V(1.2, 7.2, z), V(2.4, 5.4, z), V(2.5, 0, z) }
				for index = 1, 5 do
					P.beam(b, "bamboo_beam", bend[index], bend[index + 1], 0.4)
				end
			end
			for _, z in { -3.3, 0.1 } do
				b:add("palm_leaf", P.at(-1.8, 6.5, z, 90, 52), V(3.2, 0.5, 2.6))
				b:add("palm_leaf", P.at(1.8, 6.5, z, -90, 52), V(3.2, 0.5, 2.6))
				b:add("palm_leaf", P.at(0, 7.5, z), V(2.4, 0.5, 3.8))
			end
			P.hang(b, "vine", -2.6, 5.4, -1.6, 90, V(1.6, 3.6, 0.5))
			P.hang(b, "vine", 2.6, 5.4, 1.8, -90, V(1.6, 3.6, 0.5))
			P.hang(b, "lantern", 0, 7, -1.6)
		end },
		{ name = "Bee Garden", info = "Buzzing hives and flowers make bigger harvests", price = 400, need = { wood = 10, leaves = 12 }, build = function(b)
			for index, x in { 3.4, -0.2 } do
				P.on(b, "log_post", x, 0, 7, 0, V(0.7, 1.4, 0.7))
				P.on(b, "basket", x, 1.4, 7, 0, V(1.7, 1.3, 1.7), Color3.fromRGB(240, 190, 80))
				P.on(b, "basket", x, 2.5, 7, 40, V(1.3, 1, 1.3), Color3.fromRGB(240, 190, 80))
			end
			P.garden(b, {
				{ "flower", 1.6, 7 }, { "flower", 9, -7, 1.1 }, { "flower", -9, -7, 1.1 }, { "flower", 2.6, 5.7, 0.8 }, { "flower", -1.4, 6.9, 0.9 },
			})
		end },
	},
	build = function(b)
		b:stage(1)
		local X, Z = 9.6, 7.6
		P.wall(b, "bamboo_railing", V(-X, 0, -Z), V(-2.2, 0, -Z), 2.4)
		P.wall(b, "bamboo_railing", V(2.2, 0, -Z), V(X, 0, -Z), 2.4)
		P.wall(b, "bamboo_railing", V(X, 0, -Z), V(X, 0, Z), 2.4)
		P.wall(b, "bamboo_railing", V(X, 0, Z), V(-X, 0, Z), 2.4)
		P.wall(b, "bamboo_railing", V(-X, 0, Z), V(-X, 0, -Z), 2.4)
		for _, spot in { V(-X, 0, -Z), V(X, 0, -Z), V(X, 0, Z), V(-X, 0, Z) } do
			P.post(b, "bamboo_pole", spot.X, spot.Z, 0, 3, 0.7)
		end

		b:stage(2)
		for _, x in { -6, 6 } do
			for _, z in { -4.4, 0.4 } do
				P.on(b, "stone_tile", x, 0, z, 0, V(5.2, 0.45, 3.4), P.SOIL)
				P.on(b, "log_beam", x, 0, z - 1.65, 0, V(5.6, 0.6, 0.5))
				P.on(b, "log_beam", x, 0, z + 1.65, 0, V(5.6, 0.6, 0.5))
				P.on(b, "log_beam", x - 2.55, 0, z, 90, V(3, 0.6, 0.5))
				P.on(b, "log_beam", x + 2.55, 0, z, 90, V(3, 0.6, 0.5))
			end
		end

		b:stage(3)
		for index, spot in { V(-6, 0, -4.4), V(6, 0, -4.4), V(-6, 0, 0.4), V(6, 0, 0.4) } do
			local crop = ({ "crop_carrot", "crop_pumpkin", "crop_corn", "crop_carrot" })[index]
			for column = -1, 1 do
				for row = -1, 1, 2 do
					P.scaled(b, crop, spot.X + column * 1.55, 0.4, spot.Z + row * 0.75, 0.9 + (column + row) % 2 * 0.12, (column * 70 + row * 40 + index * 90) % 360)
				end
			end
		end

		b:stage(4)
		for _, x in { -2.2, 2.2 } do
			P.post(b, "bamboo_pole", x, -Z, 0, 7.2, 0.8)
			P.lean(b, "bamboo_pole", V(x, 5.4, -Z), V(x * 0.5, 7, -Z), 0.4)
		end
		P.beam(b, "bamboo_beam", V(-3.2, 7.1, -Z), V(3.2, 7.1, -Z), 0.7)
		P.gable(b, { x = 0, z = -7.3, axis = "x", len = 6.4, half = 1.6, eave = 7, ridge = 8.4, rows = 1, cols = 2, capCount = 1 })
		P.hang(b, "lantern", 0, 6.9, -Z)
		P.hang(b, "vine", -2.5, 6.8, -Z - 0.3, 0, V(1.2, 3.4, 0.5))
		P.floor(b, "stone_tile", -1.4, 1.4, -8, 2.6, 0.1, P.EARTH, 0.2, 2.8)

		b:stage(5)
		P.on(b, "scarecrow", 0, 0, 3.8, 0, V(4, 5.8, 1.4))
		-- přístřešek na nářadí
		P.post(b, "log_post", 4.6, 3.6, 0, 5, 0.6)
		P.post(b, "log_post", 9, 3.6, 0, 5, 0.6)
		P.post(b, "log_post", 4.6, 7, 0, 6.4, 0.6)
		P.post(b, "log_post", 9, 7, 0, 6.4, 0.6)
		P.slope(b, "thatch", V(6.8, 4.7, 2.7), V(6.8, 6.8, 7.9), 5.8, { rows = 2, cols = 1 })
		P.on(b, "rain_barrel", 8.2, 0, 6, 0, V(2, 2.6, 2))
		P.on(b, "crate", 5.6, 0, 6.2, 8, V(1.6, 1.6, 1.6))
		P.on(b, "basket", 5.6, 1.6, 6.2, 0, V(1.2, 1.1, 1.2))
		P.garden(b, { { "bush", -8.6, 6.6, 0.5 }, { "boulder", -3.2, 7, 0.4 } })
		for _, z in { -4.4, 0.4 } do
			P.use(b, "farm", -1.6, 0, z, 90)
			P.use(b, "farm", 1.6, 0, z, -90)
		end
	end,
}
