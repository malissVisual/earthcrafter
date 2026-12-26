-- Pomůcky pro plány staveb (složka Plany). Všechno tu jen volá b:add / b:use ze Stavitele, aby plány byly krátké.
-- Osy: předek stavby je -Z, y nahoru. Otočení yaw ve stupních: 0 = předek dílku míří na -Z, 90 = na -X, 180 = na +Z, -90 = na +X.
local Dily = require(script.Parent.Dily)

local P = {}
local V = Vector3.new

-- barvy pro parametr color
P.EARTH = Color3.fromRGB(158, 92, 62) -- udusaná hlína
P.BRICK = Color3.fromRGB(196, 84, 58)
P.DARK = Color3.fromRGB(110, 76, 48) -- tmavé dřevo
P.BARK = Color3.fromRGB(122, 82, 52)
P.OLD_THATCH = Color3.fromRGB(172, 128, 70)
P.THATCH = Color3.fromRGB(198, 154, 82) -- došky jsou o něco tmavší než bambusové stěny
P.POLE = Color3.fromRGB(208, 154, 72) -- nosné bambusy, aby byly na stěně vidět
P.LEAF = Color3.fromRGB(86, 158, 62)
P.LEAF_DARK = Color3.fromRGB(64, 132, 56)
P.RED = Color3.fromRGB(206, 72, 56)
P.CREAM = Color3.fromRGB(250, 241, 220)
P.SOIL = Color3.fromRGB(104, 68, 46)

-- výchozí barva dílku, když ji plán neřekne
local TINT = { thatch = P.THATCH, thatch_ridge = P.THATCH, thatch_corner = P.THATCH, bamboo_pole = P.POLE, bamboo_beam = P.POLE }

function P.at(x: number, y: number, z: number, yaw: number?, pitch: number?, roll: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(math.rad(pitch or 0), math.rad(yaw or 0), math.rad(roll or 0))
end

local function sizeOf(id: string, size: Vector3?): Vector3
	return size or Dily.LIST[id].size
end

-- Dílek stojí spodkem ve výšce y.
function P.on(b, id: string, x: number, y: number, z: number, yaw: number?, size: Vector3?, color: Color3?)
	return b:add(id, P.at(x, y + sizeOf(id, size).Y / 2, z, yaw), size, color)
end

-- Dílek visí, horní hrana je ve výšce y.
function P.hang(b, id: string, x: number, y: number, z: number, yaw: number?, size: Vector3?, color: Color3?)
	return b:add(id, P.at(x, y - sizeOf(id, size).Y / 2, z, yaw), size, color)
end

-- Jako P.on, ale celý dílek zvětšený nebo zmenšený stejně do všech stran.
function P.scaled(b, id: string, x: number, y: number, z: number, scale: number, yaw: number?, color: Color3?)
	return P.on(b, id, x, y, z, yaw, Dily.LIST[id].size * scale, color)
end

-- Svislý sloup od y0 do y1, tlustý w.
function P.post(b, id: string, x: number, z: number, y0: number, y1: number, w: number?, color: Color3?)
	local wide = w or Dily.LIST[id].size.X
	return b:add(id, CFrame.new(x, (y0 + y1) / 2, z), V(wide, y1 - y0, wide), color or TINT[id])
end

-- Vodorovný dílek (délka v ose X: bamboo_beam, log_beam) natažený z bodu a do bodu c.
function P.beam(b, id: string, a: Vector3, c: Vector3, w: number?, color: Color3?)
	local along = (c - a).Unit
	local side = if math.abs(along.Y) > 0.99 then Vector3.zAxis else along:Cross(Vector3.yAxis).Unit
	local wide = w or Dily.LIST[id].size.Y
	return b:add(id, CFrame.fromMatrix((a + c) / 2, along, side:Cross(along), side), V((c - a).Magnitude, wide, wide), color or TINT[id])
end

-- Sloup (délka v ose Y: bamboo_pole, log_post) nakloněný z bodu a do bodu c.
function P.lean(b, id: string, a: Vector3, c: Vector3, w: number?, color: Color3?)
	local up = (c - a).Unit
	local right = if math.abs(up.X) > 0.99 then Vector3.zAxis else (Vector3.xAxis - up * up.X).Unit
	local wide = w or Dily.LIST[id].size.X
	return b:add(id, CFrame.fromMatrix((a + c) / 2, right, up), V(wide, (c - a).Magnitude, wide), color or TINT[id])
end

-- Řada stěn, zábradlí nebo plotů z bodu a do bodu c (body jsou na spodní hraně, může jít i šikmo do kopce).
-- Venkovní strana (předek dílku) je při pohledu shora vlevo od směru a -> c: předek domu tedy veď od -X k +X.
function P.wall(b, id: string, a: Vector3, c: Vector3, height: number?, color: Color3?, count: number?)
	local size = Dily.LIST[id].size
	local span = c - a
	local along = span.Unit
	local parts = count or math.max(1, math.round(span.Magnitude / size.X))
	local wide, high = span.Magnitude / parts, height or size.Y
	local side = along:Cross(Vector3.yAxis).Unit
	for index = 1, parts do
		local middle = a + along * (wide * (index - 0.5))
		local up = side:Cross(along)
		b:add(id, CFrame.fromMatrix(middle + up * (high / 2), along, up, side), V(wide, high, size.Z), color)
	end
end

-- Podlaha z dlaždic, horní plocha ve výšce top.
function P.floor(b, id: string, x0: number, x1: number, z0: number, z1: number, top: number, color: Color3?, thick: number?, tile: number?)
	local size = tile or 4.6
	local columns, rows = math.max(1, math.round((x1 - x0) / size)), math.max(1, math.round((z1 - z0) / size))
	local wide, deep, high = (x1 - x0) / columns, (z1 - z0) / rows, thick or Dily.LIST[id].size.Y
	for row = 1, rows do
		for column = 1, columns do
			b:add(id, CFrame.new(x0 + wide * (column - 0.5), top - high / 2, z0 + deep * (row - 0.5)), V(wide, high, deep), color)
		end
	end
end

-- Jedna střešní plocha. low a high = střed okapu a střed hřebene na SPODNÍ straně krytiny, len = délka podél hřebene.
-- opts: rows, cols, color, lap (o kolik se řady překrývají). Každá vyšší řada leží na spodní, takže je vidět vrstvení.
function P.slope(b, id: string, low: Vector3, high: Vector3, len: number, opts: any?)
	local o = opts or {}
	local up = (high - low).Unit
	local right = Vector3.yAxis:Cross(up).Unit
	local normal = up:Cross(right)
	local total = (high - low).Magnitude
	local thick = o.thick or Dily.LIST[id].size.Y
	local rows, columns = o.rows or math.max(1, math.round(total / 4.4)), o.cols or math.max(1, math.round(len / 4.6))
	local step, wide = total / rows, len / columns
	for row = 1, rows do
		local lap = if row > 1 then (o.lap or 0.7) else 0
		local long = step + lap
		local lift = if row > 1 then math.asin(math.clamp(thick * 0.85 / long, 0, 0.5)) else 0
		for column = 1, columns do
			local foot = high - up * (total - step * row) + right * (wide * (column - 0.5) - len / 2)
			-- foot = horní konec řady, od něj se taška naklání dolů
			local frame = CFrame.fromMatrix(foot, right, normal, up) * CFrame.Angles(lift, 0, 0)
			b:add(id, frame * CFrame.new(0, thick / 2, -long / 2), V(wide, thick, long), o.color or TINT[id])
		end
	end
end

-- Sedlová střecha. o: x, z (střed), axis ("x" nebo "z" = směr hřebene), len, half (od hřebene k okapu vodorovně),
-- eave a ridge (výška spodní strany krytiny), id, rows, cols, color, barge, cap (dílek hřebene, false = žádný), capCount
function P.gable(b, o)
	local id = o.id or "thatch"
	local out = if o.axis == "x" then Vector3.zAxis else Vector3.xAxis
	local top = V(o.x or 0, o.ridge, o.z or 0)
	for _, side in { -1, 1 } do
		P.slope(b, id, V(top.X, o.eave, top.Z) + out * (o.half * side), top, o.len, o)
	end
	if o.cap ~= false then
		local cap = o.cap or "thatch_ridge"
		local size = Dily.LIST[cap].size
		local count = o.capCount or math.max(1, math.round(o.len / 5))
		local thick = Dily.LIST[id].size.Y
		local slope = math.atan2(o.ridge - o.eave, o.half)
		local wide = (o.len + 0.6) / count
		for index = 1, count do
			local along = wide * (index - 0.5) - (o.len + 0.6) / 2
			local middle = top + V(0, thick / math.cos(slope) - size.Y * 0.15, 0)
			b:add(cap, if o.axis == "x"
				then CFrame.new(middle + V(along, 0, 0))
				else CFrame.new(middle + V(0, 0, along)) * CFrame.Angles(0, math.pi / 2, 0), V(wide, size.Y, size.Z), o.color or TINT[cap])
		end
	end
	-- štítové bambusy podél kraje střechy, nahoře se kříží. barge = 1 jen vepředu (vlevo), 2 = na obou koncích
	for index = 1, o.barge or 0 do
		local ending = (if index == 1 then -1 else 1) * (o.len / 2 - 0.1)
		local lift = V(0, Dily.LIST[id].size.Y * 0.6, 0)
		for _, side in { -1, 1 } do
			local shift = (if o.axis == "x" then Vector3.xAxis else Vector3.zAxis) * (ending + side * 0.12)
			local low, high = V(top.X, o.eave, top.Z) + out * (o.half * side), top
			local up = (high - low).Unit
			P.beam(b, "bamboo_beam", low - up * 0.3 + lift + shift, high + up * 1.3 + lift + shift, o.bargeWide or 0.7)
		end
	end
end

-- Štít: svislé pruhy pod šikmou střechou. axis = směr hřebene, at = kde štít stojí na ose hřebene, mid = střed domu na druhé ose.
-- y = spodek štítu, half a rise = rozměry trojúhelníku. gap > 0 udělá mezi pruhy mezery (mřížka).
function P.gableFill(b, id: string, axis: string, at: number, mid: number, y: number, half: number, rise: number, count: number, gap: number?, color: Color3?)
	local wide = half * 2 / count
	for index = 1, count do
		local off = wide * (index - 0.5) - half
		-- kousek navíc zmizí v tloušťce krytiny, aby u střechy nebyly díry
		local high = rise * (1 - math.abs(off) / half) + 0.35
		local size = V(wide * (1 - (gap or 0)), high, Dily.LIST[id].size.Z)
		b:add(id, if axis == "z" then P.at(mid + off, y + high / 2, at) else P.at(at, y + high / 2, mid + off, 90), size, color)
	end
end

-- Jehlanová střecha z osmi trojúhelníků, nároží kryje dílek hip. x, z střed; hx, hz půlka okapu; eave, top = spodní strana krytiny.
function P.pyramid(b, x: number, z: number, hx: number, hz: number, eave: number, top: number, opts: any?)
	local o = opts or {}
	local thick = o.thick or Dily.LIST.thatch_corner.size.Y
	local apex = V(x, top, z)
	for _, out in { V(0, 0, -1), V(1, 0, 0), V(0, 0, 1), V(-1, 0, 0) } do
		local foot = V(x, eave, z) + out * (if out.X ~= 0 then hx else hz)
		local half = if out.X ~= 0 then hz else hx
		local up = (apex - foot).Unit
		local long = (apex - foot).Magnitude
		local right = Vector3.yAxis:Cross(up).Unit
		local normal = up:Cross(right)
		local middle = foot + up * (long / 2) + normal * (thick / 2)
		b:add("thatch_corner", CFrame.fromMatrix(middle + right * (half / 2), right, normal, up), V(half, thick, long), o.color)
		b:add("thatch_corner", CFrame.fromMatrix(middle - right * (half / 2), up, normal, -right), V(long, thick, half), o.color)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local rise = V(0, thick * 1.15, 0)
			P.beam(b, o.hip or "bamboo_beam", V(x + sx * hx, eave, z + sz * hz) + rise, apex + rise, o.hipWide or 0.6, o.hipColor)
		end
	end
end

-- Listy na střeše: low a high jako u P.slope (povrch, na kterém leží). Špička listu míří k okapu a každý je trochu jinak.
function P.leafRoof(b, low: Vector3, high: Vector3, len: number, rows: number, cols: number, size: Vector3?, color: Color3?)
	local up = (high - low).Unit
	local right = Vector3.yAxis:Cross(up).Unit
	local normal = up:Cross(right)
	local total, box = (high - low).Magnitude, size or Dily.LIST.palm_leaf.size
	local step = if rows > 1 then (total - box.Z) / (rows - 1) else 0
	for row = 1, rows do
		for column = 1, cols do
			local odd = (column + row) % 2
			local place = low + up * (box.Z / 2 + step * (row - 1)) + right * ((column - 0.5) * len / cols - len / 2)
			local frame = CFrame.fromMatrix(place + normal * (box.Y / 2 + odd * 0.16), right, normal, up)
			b:add("palm_leaf", frame * CFrame.Angles(math.rad(4), math.rad((column * 37 + row * 53) % 17 - 8), 0), box, color)
		end
	end
end

-- Schody. x, z střed, stoupají z y0 na y1. yaw: 0 = stoupají k +Z (dozadu), 90 = k +X, 180 = k -Z, -90 = k -X.
function P.stairs(b, id: string, x: number, z: number, y0: number, y1: number, yaw: number, wide: number?, run: number?, color: Color3?)
	return b:add(id, P.at(x, (y0 + y1) / 2, z, yaw), V(wide or 4, math.abs(y1 - y0), run or 4), color)
end

-- Hromada dřeva: rows řad klád (3 + 2 + 1), délka klád míří ve směru yaw (0 = podél X).
function P.logs(b, x: number, y: number, z: number, yaw: number, long: number, rows: number, w: number?)
	local wide = w or 1
	local base = P.at(x, y, z, yaw)
	for row = 1, rows do
		for index = 1, rows - row + 1 do
			b:add("log_beam", base * CFrame.new(0, wide * (0.5 + (row - 1) * 0.87), (index - 0.5 - (rows - row + 1) / 2) * wide), V(long, wide, wide))
		end
	end
end

-- Rostliny a kameny okolo: { { id, x, z, zvětšení, yaw, y } , ... }
function P.garden(b, list)
	for _, item in list do
		P.scaled(b, item[1], item[2], item[6] or 0, item[3], item[4] or 1, item[5] or (item[2] * 41 + item[3] * 67) % 360)
	end
end

-- Místo k použití: x, y, z = kde stojí nohy hráče, yaw = kam kouká (0 = -Z, 180 = +Z, 90 = -X, -90 = +X).
function P.use(b, kind: string, x: number, y: number, z: number, yaw: number?)
	b:use(kind, P.at(x, y + 2.6, z, yaw))
end

return P
