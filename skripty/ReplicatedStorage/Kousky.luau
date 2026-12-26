-- Vzhled jednoho kousku materiálu (modely z Blenderu, složky pod tímhle modulem se jmenují jako materiál).
-- Každý kousek je pořád obyčejný kvádr velikosti Stavby.MATERIALS[id].size, jen je neviditelný a má na sobě model.
local Kousky = {}

-- Oblékne kvádr do modelu. Pivot a rozměry kvádru se nemění, model se zvětší s ním.
function Kousky.dress(part: BasePart, id: string)
	local folder = script:FindFirstChild(id)
	if not folder then
		return -- pro nový materiál bez modelu zůstane kvádr
	end
	local box = folder:GetAttribute("Krabice")
	local scale = part.Size.X / box.X
	for _, template in folder:GetChildren() do
		local mesh = template:Clone()
		mesh.Size = template.Size * scale
		mesh.CFrame = part.CFrame * CFrame.new(template.Position * scale) * template.CFrame.Rotation
		mesh.Anchored = part.Anchored
		mesh.CastShadow = part.CastShadow
		if not part.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = part, mesh
			weld.Parent = mesh
		end
		mesh.Parent = part
	end
	part.Transparency = 1
end

-- Srovná `count` kusů do hromádky, která se vejde do krabice box (šířka, výška, hloubka). Dlouhé kusy leží na šířku.
-- Vrátí měřítko kusu, místa kusů (dno hromádky je y = 0, plní se odspodu) a skutečný rozměr hromádky.
function Kousky.pile(size: Vector3, count: number, box: Vector3): (number, { CFrame }, Vector3)
	local scale, across, deep, layers = 0.2, 1, 1, count
	for step = 27, 5, -1 do
		local s = step * 0.04
		local nx, nz = math.floor(box.X / (size.Z * s)), math.floor(box.Z / (size.X * s))
		if nx >= 1 and nz >= 1 then
			local ny = math.ceil(count / (nx * nz))
			if ny * size.Y * s <= box.Y or step == 5 then
				scale, across, deep, layers = s, nx, nz, ny
				break
			end
		end
	end
	local w, h, d = size.Z * scale, size.Y * scale, size.X * scale
	across = math.min(across, count)
	deep = math.min(deep, math.ceil(count / across))
	local places = {}
	for i = 0, count - 1 do
		local x, z, y = i % across, i // across % deep, i // (across * deep)
		local turn = CFrame.Angles(0, math.rad(90 + (i * 37) % 9 - 4), 0)
		table.insert(places, CFrame.new((x - (across - 1) / 2) * w, (y + 0.5) * h, ((deep - 1) / 2 - z) * d) * turn)
	end
	return scale, places, Vector3.new(across * w, layers * h, deep * d)
end

function Kousky.setVisible(part: BasePart, visible: boolean)
	local dressed = false
	for _, mesh in part:GetChildren() do
		if mesh:IsA("BasePart") then
			dressed = true
			mesh.Transparency = if visible then 0 else 1
		end
	end
	if not dressed then
		part.Transparency = if visible then 0 else 1
	end
end

return Kousky
