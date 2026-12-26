-- Stavebnice základny. Každý dílek má krabici (size, střed v počátku) a model z Blenderu ve složce pod tímhle modulem.
-- Dokud model chybí, ukáže se místo něj barevný kvádr, takže plány jdou skládat hned.
-- solid: "box" = plný, "wedge" = schody (šikmá plocha, stoupá k +Z), nil = projde se skrz.
local Dily = {}

local BAMBOO, WOOD, THATCH = Color3.fromRGB(222, 178, 92), Color3.fromRGB(150, 98, 54), Color3.fromRGB(214, 176, 96)
local LEAF, STONE, CLAY = Color3.fromRGB(86, 158, 62), Color3.fromRGB(150, 146, 140), Color3.fromRGB(190, 104, 66)
local CREAM, POOL = Color3.fromRGB(232, 206, 164), Color3.fromRGB(96, 206, 208)

local function piece(x: number, y: number, z: number, color: Color3, solid: string?)
	return { size = Vector3.new(x, y, z), color = color, solid = solid }
end

Dily.LIST = {
	-- konstrukce
	bamboo_pole = piece(0.8, 8, 0.8, BAMBOO, "box"),
	bamboo_beam = piece(8, 0.6, 0.6, BAMBOO),
	bamboo_wall = piece(4, 6, 0.4, BAMBOO, "box"),
	bamboo_wall_window = piece(4, 6, 0.4, BAMBOO, "box"),
	bamboo_lattice = piece(4, 3, 0.3, BAMBOO, "box"),
	bamboo_railing = piece(4, 2.6, 0.5, BAMBOO, "box"),
	rope_railing = piece(4, 2.6, 0.5, BAMBOO, "box"),
	bamboo_roof = piece(4, 0.6, 4, BAMBOO, "box"),
	bamboo_ladder = piece(2, 8, 0.5, BAMBOO),
	bamboo_door = piece(3, 6.4, 0.3, WOOD),
	thatch = piece(4, 0.7, 4, THATCH, "box"),
	thatch_ridge = piece(4, 1, 1.6, THATCH),
	thatch_corner = piece(4, 0.7, 4, THATCH), -- trojúhelník pro valbovou střechu, pravý úhel v rohu -X -Z
	palm_leaf = piece(2, 0.6, 5, LEAF),
	log_post = piece(1.2, 8, 1.2, WOOD, "box"),
	log_beam = piece(8, 1.1, 1.1, WOOD, "box"),
	plank_floor = piece(4, 0.3, 4, WOOD, "box"),
	plank_stairs = piece(4, 4, 4, WOOD, "wedge"),
	stone_block = piece(2, 1.2, 1.2, STONE, "box"),
	stone_wall = piece(4, 4, 1, STONE, "box"),
	stone_tile = piece(4, 0.3, 4, CREAM, "box"),
	stone_stairs = piece(4, 4, 4, CREAM, "wedge"),
	stone_pillar = piece(1.8, 8, 1.8, STONE, "box"),
	stone_arch = piece(8, 8, 1.4, STONE),
	boulder = piece(3, 2.4, 3, STONE, "box"),
	clay_wall = piece(4, 4, 0.8, CLAY, "box"),
	clay_edge = piece(4, 1, 1.4, CLAY, "box"),
	pool_tile = piece(4, 0.3, 4, POOL, "box"),
	pool_edge = piece(4, 0.5, 1.4, CREAM, "box"),
	turf_roof = piece(4, 0.9, 4, LEAF, "box"),
	grass_edge = piece(4, 1.2, 1.6, LEAF),
	-- nábytek a výbava
	bed = piece(4, 2.2, 7, Color3.fromRGB(176, 58, 48), "box"),
	sleeping_mat = piece(3, 0.4, 6.4, THATCH),
	hammock = piece(8, 3.4, 2.4, CREAM),
	bench = piece(4, 1.6, 1.3, WOOD, "box"),
	chair = piece(1.6, 3, 1.6, WOOD, "box"),
	table = piece(5, 2.6, 3, WOOD, "box"),
	sofa = piece(6, 2.6, 2.8, BAMBOO, "box"),
	lounger = piece(2.4, 2.2, 6, BAMBOO, "box"),
	rug = piece(6, 0.12, 4, Color3.fromRGB(196, 84, 58)),
	chest = piece(3, 2.2, 2, WOOD, "box"),
	crate = piece(2, 2, 2, WOOD, "box"),
	barrel = piece(1.9, 2.6, 1.9, WOOD, "box"),
	basket = piece(1.6, 1.5, 1.6, THATCH),
	shelf = piece(4, 5, 1.2, WOOD, "box"),
	pot = piece(1.4, 1.8, 1.4, CLAY),
	planter = piece(4, 2.4, 1.4, WOOD, "box"),
	torch = piece(0.6, 3.2, 0.6, WOOD),
	lantern = piece(0.9, 1.5, 0.9, Color3.fromRGB(255, 206, 96)),
	brazier = piece(2.4, 3.4, 2.4, STONE, "box"),
	campfire = piece(5, 1.8, 5, STONE),
	spit = piece(5, 3.4, 1, WOOD),
	furnace = piece(5, 7.6, 5, CLAY, "box"),
	rain_barrel = piece(3, 3.4, 3, WOOD, "box"),
	leaf_funnel = piece(7, 2.4, 7, LEAF),
	water_wheel = piece(3, 12, 12, WOOD),
	water_chute = piece(2.4, 1.2, 8, BAMBOO),
	fishing_rod = piece(0.6, 6, 4, BAMBOO),
	boat = piece(4, 2.2, 10, WOOD, "box"),
	diving_board = piece(2.2, 2.6, 8, BAMBOO, "box"),
	canopy = piece(8, 1.2, 5, CREAM),
	parasol = piece(7, 7, 7, THATCH),
	totem = piece(2.6, 9, 2.6, WOOD, "box"),
	statue = piece(4, 9, 4, STONE, "box"),
	scarecrow = piece(4, 5.6, 1.4, THATCH),
	crop_corn = piece(1.4, 4, 1.4, LEAF),
	crop_pumpkin = piece(2, 1.4, 2, Color3.fromRGB(232, 128, 44)),
	crop_carrot = piece(1, 1.2, 1, LEAF),
	-- příroda
	palm = piece(12, 16, 12, LEAF),
	bush = piece(4, 3, 4, LEAF),
	fern = piece(3, 1.8, 3, LEAF),
	flower = piece(1.6, 1.6, 1.6, Color3.fromRGB(232, 78, 62)),
	vine = piece(1.4, 5, 0.5, LEAF),
}
-- Tyhle dílky svítí. Světlo je v bodě at (od středu krabice).
Dily.LIGHTS = {
	torch = { at = Vector3.new(0, 1.3, 0), range = 13, brightness = 1.1, fire = 0.5 },
	lantern = { at = Vector3.new(0, 0, 0), range = 12, brightness = 1 },
	brazier = { at = Vector3.new(0, 1.6, 0), range = 18, brightness = 1.4, fire = 1.2 },
	campfire = { at = Vector3.new(0, 0.2, 0), range = 18, brightness = 1.4, fire = 2 },
	furnace = { at = Vector3.new(0, -1.9, -2.2), range = 10, brightness = 1.2, fire = 0.8 },
}

local function setUp(part: BasePart, solid: boolean)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = solid, solid, false
end

-- Vyrobí dílek. frame = střed krabice, size = jiný rozměr než v LIST, color = přebarvení hlavní části.
function Dily.make(id: string, frame: CFrame, size: Vector3?, color: Color3?): Model
	local def = Dily.LIST[id] or error("Stavebnice nemá dílek " .. tostring(id))
	local box = size or def.size
	local ratio = box / def.size
	local model = Instance.new("Model")
	model.Name = id
	local folder = script:FindFirstChild(id)
	if folder then
		for _, template in folder:GetChildren() do
			local mesh = template:Clone()
			-- šablona může být otočená o násobek 90°, proto se měřítko převádí do jejích os
			local scale = template.CFrame.Rotation:Inverse() * ratio
			mesh.Size = template.Size * Vector3.new(math.abs(scale.X), math.abs(scale.Y), math.abs(scale.Z))
			mesh.CFrame = frame * CFrame.new(template.Position * ratio) * template.CFrame.Rotation
			if color and template:GetAttribute("Barva") then
				mesh.Color = color
			end
			setUp(mesh, false)
			mesh.Parent = model
		end
	end
	if not folder or def.solid then
		local part = Instance.new(if def.solid == "wedge" then "WedgePart" else "Part")
		part.Name = "Kolize"
		part.Size, part.CFrame = box, frame
		part.Color, part.Material = color or def.color, Enum.Material.SmoothPlastic
		part.Transparency = if folder then 1 else 0
		part.CastShadow = folder == nil
		setUp(part, def.solid ~= nil)
		part.Parent = model
		model.PrimaryPart = part
	end
	local light = Dily.LIGHTS[id]
	if light then
		local point = Instance.new("Part")
		point.Name = "Svetlo"
		point.Size, point.Transparency, point.CastShadow = Vector3.one * 0.2, 1, false
		point.CFrame = frame * CFrame.new(light.at * ratio)
		setUp(point, false)
		point.Parent = model
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Color3.fromRGB(255, 176, 88), light.range, light.brightness, false
		lamp.Parent = point
		if light.fire then
			local fire = Instance.new("Fire")
			fire.Size, fire.Heat = math.max(2, light.fire * 3), 4
			fire.Parent = point
		end
	end
	return model
end

return Dily
