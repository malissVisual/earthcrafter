-- Nebeská pagoda: pět pater ze dřeva a bambusu, každé se svou střechou, nahoře rozhledna nad celou džunglí.
local P = require(script.Parent.Parent.PomocnikVelky)
local v = Vector3.new

local HALF = { 8.6, 7.9, 7.2, 6.5, 5.8 } -- polovina každého patra
local BASE, STOREY = 1.6, 7
local RUN = 6.2 -- délka schodiště
local GOLD = Color3.fromRGB(246, 196, 72)
local RED = Color3.fromRGB(255, 78, 48)

local function level(i) return BASE + (i - 1) * STOREY end

-- schodiště z patra i nahoru: střídavě vpravo a vlevo, směr +1 = stoupá dozadu
local function stairAt(i)
	local side = if i % 2 == 1 then 1 else -1
	return side * (HALF[i + 1] - 1.7), side
end

local function floorOf(b, i)
	local h, y = HALF[i], level(i)
	if i == 1 then
		P.floor(b, "plank_floor", -h, -h, h, h, y, 5.6)
		return
	end
	local x, side = stairAt(i - 1)
	local z1, z2 = -RUN / 2 + 1.1, RUN / 2
	if side < 0 then
		z1, z2 = -RUN / 2, RUN / 2 - 1.1
	end
	P.deck(b, "plank_floor", { -h, -h, h, h }, { x - 1.4, z1, x + 1.4, z2 }, y, 5.4)
	-- zábradlí kolem otvoru: podél a u spodního konce schodů
	P.rail(b, v(x - 1.5 * side, y, z1 + 0.3), v(x - 1.5 * side, y, z2 - 0.3), nil, 2.2, 3)
end

local function walls(b, i)
	local h, y = HALF[i], level(i)
	P.poles(b, y - 0.5, y + 6.9, { { -h, -h }, { h, -h }, { -h, h }, { h, h } }, "log_post", 1)
	local window = { [2] = "bamboo_wall_window" }
	P.ring(b, "bamboo_wall", -h, -h, h, h, y, y + 6.2, {
		out = true, seg = h * 2 / 3 + 0.1, cuts = if i == 1 then { front = { { -2, 2 } } } else nil,
		alts = { front = if i == 1 then {} else window, back = window, left = window, right = window },
	})
end

-- plášť střechy mezi patry
local function skirt(b, i)
	local h, y = HALF[i] + 2.6, level(i)
	local inner = HALF[i + 1]
	P.hip(b, { -h, -h, h, h }, { -inner, -inner, inner, inner }, y + 5.2, y + 7.6, 1, { seg = 6 })
end

local function stairs(b, i)
	local x, side = stairAt(i)
	P.stairs(b, "plank_stairs", x, -RUN / 2 * side, level(i), level(i + 1), if side > 0 then 0 else 180, 2.6, RUN)
end

return {
	id = "sky_pagoda", name = "Sky Pagoda", info = "Five floors into the clouds. From the top you can see the whole jungle.",
	tier = 4, order = 6, price = 20000, points = 250,
	size = v(28, 50, 28), place = "land",
	stages = {
		{ name = "Stone Base", need = { stone = 60 } },
		{ name = "Ground Hall", need = { wood = 24, bamboo = 24 } },
		{ name = "First Roof", need = { leaves = 36, wood = 6 } },
		{ name = "Second Floor", need = { wood = 24, bamboo = 24, leaves = 36 } },
		{ name = "Third Floor", need = { wood = 24, bamboo = 24, leaves = 36 } },
		{ name = "Fourth Floor", need = { wood = 24, bamboo = 24, leaves = 36 } },
		{ name = "Sky Terrace", need = { wood = 16, bamboo = 10, iron = 6 } },
		{ name = "Crown Roof", need = { leaves = 34, rope = 14, iron = 6 } },
		{ name = "Treasures Inside", need = { wood = 22, stone = 10, leaves = 12, iron = 12 } },
	},
	upgrades = {
		{
			name = "Lantern Festival", info = "Red lanterns hang from every roof", price = 5600, need = { iron = 20, rope = 12, wood = 6 },
			build = function(b)
				for i = 1, 5 do
					local h, y = HALF[i] + 2.1, level(i) + 5.35
					for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
						local lamp = b:box(v(1.1, 1.5, 1.1), CFrame.new(h * c[1], y - 0.7, h * c[2]) * CFrame.Angles(0, math.pi / 4, 0), RED, Enum.Material.Neon, false)
						lamp.Name = "Lampion"
						local cap = b:box(v(1.4, 0.3, 1.4), CFrame.new(h * c[1], y, h * c[2]) * CFrame.Angles(0, math.pi / 4, 0), GOLD, Enum.Material.SmoothPlastic, false)
						cap.Name = "Lampion"
					end
				end
				for i = 1, 4 do
					b:add("lantern", CFrame.new(0, level(i) + 5.5, -HALF[i] - 1.2))
				end
				P.many(b, "torch", 0, { { 5.6, -13.2 }, { -5.6, -13.2 } }, v(0.7, 4.4, 0.7))
			end,
		},
		{
			name = "Koi Ponds", info = "Two calm ponds with lily pads around the pagoda", price = 6000, need = { stone = 36, leaves = 8 },
			build = function(b)
				for _, s in { -1, 1 } do
					local x1, x2 = math.min(10.9 * s, 13 * s), math.max(10.9 * s, 13 * s)
					-- nad zemí: tak úzký výkop by hladký terén na koncích zavřel
					P.ring(b, "stone_block", x1, -7, x2, 7, -0.1, 1.3, { thick = 0.8, back = 0, seg = 2.9, shades = P.STONE })
					local pond = b:box(v(2.1, 1, 14), CFrame.new(11.95 * s, 0.45, 0), P.WATER, nil, false)
					pond.Name, pond.Transparency, pond.CanQuery = "Voda", 0.2, false
					P.many(b, "palm_leaf", 0.9, { { 11.6 * s, -4, 0 }, { 12.3 * s, 1.4, 60 }, { 11.6 * s, 4.6, 130 } }, v(1.4, 0.2, 1.4))
				end
			end,
		},
		{
			name = "Golden Spire", info = "Pure gold on the very top and on every corner", price = 8000, need = { iron = 26, stone = 6 },
			build = function(b)
				local top = level(5) + 13.2
				for i, r in { { 1.9, 1.1 }, { 1.4, 1 }, { 1, 0.9 }, { 0.5, 2.8 } } do
					local ball = b:box(v(r[1], r[2], r[1]), CFrame.new(0, top + ({ 0, 1, 1.9, 3.4 })[i], 0) * CFrame.Angles(0, i * math.pi / 4, 0), GOLD, Enum.Material.Metal, false)
					ball.Name = "Zlato"
				end
				for i = 1, 5, 2 do
					local h, y = HALF[i] + 2.6, level(i) + 5.6
					for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
						local horn = b:box(v(0.7, 0.7, 2.2), CFrame.lookAt(v((h - 0.4) * c[1], y, (h - 0.4) * c[2]), v((h + 2) * c[1], y + 2.4, (h + 2) * c[2])), GOLD, Enum.Material.Metal, false)
						horn.Name = "Zlato"
					end
				end
			end,
		},
	},
	build = function(b)
		b:stage(1)
		P.ring(b, "stone_wall", -9.8, -9.8, 9.8, 9.8, -0.2, BASE - 0.3, { seg = 5, back = 0, ext = 0.6 })
		P.deck(b, "stone_tile", { -10.2, -10.2, 10.2, 10.2 }, { -8.6, -8.6, 8.6, 8.6 }, BASE - 0.05, 5.2)
		P.stairs(b, "stone_stairs", 0, -13, 0, BASE, 0, 5, 2.8)
		P.many(b, "stone_pillar", 0, { { -3.4, -12.4, 0 }, { 3.4, -12.4, 0 } }, v(1.4, 3.6, 1.4))
		b:stage(2)
		floorOf(b, 1)
		walls(b, 1)
		b:stage(3)
		skirt(b, 1)
		for i = 2, 4 do
			b:stage(i + 2)
			stairs(b, i - 1)
			floorOf(b, i)
			walls(b, i)
			skirt(b, i)
		end
		b:stage(7)
		stairs(b, 4)
		floorOf(b, 5)
		local h, y = HALF[5], level(5)
		P.poles(b, y - 0.5, y + 7.8, { { -h, -h }, { h, -h }, { -h, h }, { h, h } }, "log_post", 1)
		for _, s in { -1, 1 } do
			P.rail(b, v(-h, y, h * s), v(h, y, h * s), nil, nil, 5.4)
			P.rail(b, v(h * s, y, -h), v(h * s, y, h), nil, nil, 5.4)
		end
		P.beam(b, v(-h, y + 7.5, -h), v(h, y + 7.5, h), nil, 0.7)
		b:stage(8)
		P.hip(b, { -h - 2.6, -h - 2.6, h + 2.6, h + 2.6 }, { 0, 0, 0, 0 }, y + 5.6, y + 13, 2, { seg = 5 })
		P.pole(b, 0, 0, y + 11.4, y + 14.6, nil, 0.9)
		b:stage(9)
		-- přízemí svatyně, 2. čajovna, 3. sklad, 4. ložnice, 5. rozhledna
		P.put(b, "statue", 0, 6.4, BASE, 0, v(3.6, 5.2, 3))
		P.put(b, "rug", 0, 0, BASE, 0, v(5, 0.15, 7))
		P.many(b, "planter", BASE, { { 4.8, -7.4, 0 }, { -4.8, -7.4, 0 } }, v(3, 1.8, 1))
		P.put(b, "table", 0, 0.4, level(2), 0, v(4, 2.6, 2.6))
		P.many(b, "bench", level(2), { { 0, -1.8, 180 } })
		P.put(b, "sofa", 0, -5.6, level(2), 180)
		P.many(b, "chest", level(3), { { 1, 5.6, 0 }, { -2.4, 5.6, 0 } })
		P.put(b, "shelf", 4.6, 6, level(3), 0)
		P.put(b, "barrel", -5.4, 5.4, level(3))
		P.put(b, "bed", 0.4, -2.2, level(4), 180, v(3.8, 2.8, 5.4))
		P.put(b, "bench", 0, 3.8, level(5), 0)
		for i = 1, 5 do
			b:add("lantern", CFrame.new(0, level(i) + (if i == 5 then 6.7 else 6.1), 0))
		end
		P.many(b, "bush", 0, { { 11.6, -11.6, 0 }, { -11.6, -11.6, 40 }, { 11.6, 11.6, 80 }, { -11.6, 11.6, 10 } }, v(3, 2.8, 3))
		P.many(b, "flower", 0, { { 8.4, -12, 0 }, { -8.4, -12, 40 }, { 9, 12, 0 }, { -9, 12, 60 } })
		b:add("brazier", CFrame.new(-3.4, 4.4, -12.4), v(1.6, 1.6, 1.6))
		b:add("brazier", CFrame.new(3.4, 4.4, -12.4), v(1.6, 1.6, 1.6))
		P.use(b, "shrine", 0, 2.4, BASE, 180)
		P.use(b, "guest", 0, 3.2, level(2), 0)
		P.use(b, "storage", 1, 3.4, level(3), 180)
		P.use(b, "bed", 0.4, 2, level(4), 0)
		P.use(b, "lookout", 0, -3, level(5), 0)
	end,
}
