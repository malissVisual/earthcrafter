-- Pomocné funkce pro velké stavby (úroveň 3 a 4). Jen skládají dílky přes stavitele b, samy nic nedrží.
-- Souřadnice jako v plánu: předek je -Z. left = strana -X, right = strana +X.
-- Střešní pláty mají okap na místní straně -Z a hřeben na +Z, stejně jako trojúhelník thatch_corner.
local Dily = require(script.Parent.Dily)

local P = {}
local v = Vector3.new

P.CLAY = { Color3.fromRGB(190, 104, 66), Color3.fromRGB(200, 114, 73), Color3.fromRGB(180, 95, 59) }
P.STONE = { Color3.fromRGB(150, 146, 140), Color3.fromRGB(164, 158, 150), Color3.fromRGB(136, 133, 130) }
P.THATCH = Color3.fromRGB(192, 148, 80) -- tmavší došky, ať se liší od bambusu
P.WALL = Color3.fromRGB(202, 152, 82) -- stěny o něco hnědší než sloupy
P.WATER = Color3.fromRGB(70, 206, 214)

function P.at(x: number, y: number, z: number, deg: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(deg or 0), 0)
end

local function shade(list: { Color3 }, index: number, y: number): Color3
	return list[(index * 7 + math.floor(math.abs(y) * 3)) % 5 % #list + 1]
end

-- Dílek stojící na podlaze ve výšce floor.
function P.put(b: any, id: string, x: number, z: number, floor: number, deg: number?, size: Vector3?, color: Color3?)
	local height = (size or Dily.LIST[id].size).Y
	return b:add(id, P.at(x, floor + height / 2, z, deg), size, color)
end

-- Víc stejných dílků na podlaze: { {x, z, deg}, ... }
function P.many(b: any, id: string, floor: number, list: { { number } }, size: Vector3?, color: Color3?)
	for _, spot in list do
		P.put(b, id, spot[1], spot[2], floor, spot[3], size, color)
	end
end

function P.pole(b: any, x: number, z: number, y0: number, y1: number, id: string?, width: number?)
	local kind = id or "bamboo_pole"
	local w = width or Dily.LIST[kind].size.X
	local n = math.max(1, math.ceil((y1 - y0) / 15.5))
	local h = (y1 - y0) / n
	for i = 1, n do
		b:add(kind, CFrame.new(x, y0 + h * (i - 0.5), z), v(w, h, w))
	end
end

function P.poles(b: any, y0: number, y1: number, list: { { number } }, id: string?, width: number?)
	for _, spot in list do
		P.pole(b, spot[1], spot[2], y0, y1, id, width)
	end
end

local function along(from: Vector3, to: Vector3): CFrame
	local x = (to - from).Unit
	local z = x:Cross(math.abs(x.Y) > 0.98 and Vector3.zAxis or Vector3.yAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, x, z:Cross(x), z)
end

-- Trám mezi dvěma body (osou).
function P.beam(b: any, from: Vector3, to: Vector3, id: string?, width: number?)
	local kind = id or "bamboo_beam"
	local w = width or Dily.LIST[kind].size.Y
	local n = math.max(1, math.ceil((to - from).Magnitude / 13))
	local len, rot = (to - from).Magnitude / n, along(from, to)
	for i = 1, n do
		b:add(kind, CFrame.new(from:Lerp(to, (i - 0.5) / n)) * rot, v(len, w, w))
	end
end

-- Zábradlí mezi dvěma body na podlaze (i šikmo podél schodů).
function P.rail(b: any, from: Vector3, to: Vector3, id: string?, height: number?, seg: number?)
	local kind = id or "bamboo_railing"
	local base = Dily.LIST[kind].size
	local h, len = height or base.Y, (to - from).Magnitude
	local n = math.max(1, math.round(len / (seg or 4.4)))
	local rot = along(from, to)
	for i = 1, n do
		b:add(kind, CFrame.new(from:Lerp(to, (i - 0.5) / n)) * rot * CFrame.new(0, h / 2, 0), v(len / n, h, base.Z))
	end
end

export type LineOptions = {
	seg: number?, thick: number?, back: number?, jag: number?, flat: boolean?,
	cut: { { number } }?, alt: { [number]: string }?, shades: { Color3 }?, color: Color3?, ext: number?,
}
-- Řada dílků od (x1, z1) do (x2, z2), rovnoběžně s osou. Přední strana dílků (-Z) kouká doleva od směru... viz P.ring.
-- cut = mezery v souřadnicích osy, alt = jiný dílek na pořadí, back = posun dozadu, jag = zubatý vršek, flat = dlaždice na stojato.
function P.line(b: any, id: string, x1: number, z1: number, x2: number, z2: number, y0: number, y1: number, options: LineOptions?)
	local o = options or {}
	local base = Dily.LIST[id].size
	local seg, thick = o.seg or base.X, o.thick or (if o.flat then base.Y else base.Z)
	local dir = v(x2 - x1, 0, z2 - z1).Unit
	local ext = o.ext or 0
	local from = v(x1, 0, z1) - dir * ext
	local total = v(x2 - x1, 0, z2 - z1).Magnitude + ext * 2
	local spans = { { 0, total } }
	for _, cut in o.cut or {} do
		local function where(c: number): number
			return if math.abs(dir.X) > 0.5 then (c - from.X) * dir.X else (c - from.Z) * dir.Z
		end
		local a, c = where(cut[1]), where(cut[2])
		if a > c then
			a, c = c, a
		end
		local left = {}
		for _, span in spans do
			if c <= span[1] or a >= span[2] then
				table.insert(left, span)
				continue
			end
			if a - span[1] > 0.25 then
				table.insert(left, { span[1], a })
			end
			if span[2] - c > 0.25 then
				table.insert(left, { c, span[2] })
			end
		end
		spans = left
	end
	local rot = CFrame.fromMatrix(Vector3.zero, dir, Vector3.yAxis)
	local plain = o.color or (if id == "bamboo_wall" then P.WALL else nil)
	local index = 0
	for _, span in spans do
		local n = math.max(1, math.round((span[2] - span[1]) / seg))
		local w = (span[2] - span[1]) / n
		for i = 1, n do
			index += 1
			local top = y1 + (o.jag or 0) * (index * 3 % 5) / 4
			local spot = from + dir * (span[1] + w * (i - 0.5)) + rot.ZVector * (o.back or 0)
			local frame = CFrame.new(spot.X, (y0 + top) / 2, spot.Z) * rot
			local color = plain or (o.shades and shade(o.shades, index, y0))
			local kind = o.alt and o.alt[index] or id
			if o.flat then
				b:add(kind, frame * CFrame.Angles(-math.pi / 2, 0, 0), v(w, thick, top - y0), color)
			else
				b:add(kind, frame, v(w, top - y0, thick), color)
			end
		end
	end
end

local SIDES = { "back", "left", "front", "right" }
-- Čtyři řady kolem obdélníku. out = přední strana dílků kouká ven (domy), jinak dovnitř (jámy) a back je posun ven.
-- cuts / alts = tabulka podle strany, skip = strany, které se vynechají.
function P.ring(b: any, id: string, x1: number, z1: number, x2: number, z2: number, y0: number, y1: number, options: any?)
	local o = options or {}
	local corners = { back = { x1, z2, x2, z2 }, front = { x2, z1, x1, z1 }, left = { x1, z1, x1, z2 }, right = { x2, z2, x2, z1 } }
	for _, side in SIDES do
		if not (o.skip and o.skip[side]) then
			local c = corners[side]
			local line = table.clone(o)
			line.cut, line.alt = o.cuts and o.cuts[side], o.alts and o.alts[side]
			line.ext = if side == "back" or side == "front" then o.ext else 0
			if o.out then
				P.line(b, id, c[3], c[4], c[1], c[2], y0, y1, line)
			else
				P.line(b, id, c[1], c[2], c[3], c[4], y0, y1, line)
			end
		end
	end
end

-- Hliněné stěny jámy, vnitřní líc je na obdélníku.
function P.pitWall(b: any, x1: number, z1: number, x2: number, z2: number, y0: number, y1: number, options: any?)
	local o = table.clone(options or {})
	o.shades, o.back, o.seg = o.shades or P.CLAY, 0.4, o.seg or 5
	P.ring(b, o.id or "clay_wall", x1, z1, x2, z2, y0, y1, o)
end

-- Hliněná obruba a tráva kolem jámy.
function P.rim(b: any, x1: number, z1: number, x2: number, z2: number, y: number, options: any?)
	local o = table.clone(options or {})
	o.seg = o.seg or 5
	o.shades, o.back, o.jag, o.ext = P.CLAY, 0.6, 0.9, 1.3
	P.ring(b, "clay_edge", x1, z1, x2, z2, y - 0.6, y + 0.4, o)
	o.shades, o.back, o.jag, o.ext, o.thick = nil, 1.25, nil, 1.9, 1.4
	P.ring(b, "grass_edge", x1, z1, x2, z2, y - 0.5, y + 0.7, o)
end

-- Vykope obdélník i s místem za stěnami. y0 = dno, y1 = horní okraj.
function P.dig(b: any, x1: number, z1: number, x2: number, z2: number, y0: number, y1: number, extra: number?)
	local e = extra or 1.4
	b:dig(v((x1 + x2) / 2, (y0 + y1) / 2, (z1 + z2) / 2), v(x2 - x1 + e * 2, y1 - y0, z2 - z1 + e * 2))
end

function P.floor(b: any, id: string, x1: number, z1: number, x2: number, z2: number, top: number, seg: number?, color: Color3?)
	local base = Dily.LIST[id].size
	local nx, nz = math.max(1, math.round((x2 - x1) / (seg or 5))), math.max(1, math.round((z2 - z1) / (seg or 5)))
	local size = v((x2 - x1) / nx, base.Y, (z2 - z1) / nz)
	for i = 1, nx do
		for k = 1, nz do
			b:add(id, CFrame.new(x1 + size.X * (i - 0.5), top - base.Y / 2, z1 + size.Z * (k - 0.5)), size, color)
		end
	end
end

-- Podlaha kolem díry: outer a hole = { x1, z1, x2, z2 }.
function P.deck(b: any, id: string, outer: { number }, hole: { number }, top: number, seg: number?, color: Color3?)
	local parts = {
		{ outer[1], outer[2], outer[3], hole[2] }, { outer[1], hole[4], outer[3], outer[4] },
		{ outer[1], hole[2], hole[1], hole[4] }, { hole[3], hole[2], outer[3], hole[4] },
	}
	for _, r in parts do
		if r[3] - r[1] > 0.3 and r[4] - r[2] > 0.3 then
			P.floor(b, id, r[1], r[2], r[3], r[4], top, seg, color)
		end
	end
end

-- Bazén: výkop, dlaždice a obruba (bez vody). top = okolní podlaha, bottom = dno. Obruba je široká 1.4.
function P.pool(b: any, x1: number, z1: number, x2: number, z2: number, top: number, bottom: number, options: any?)
	local o = options or {}
	-- hloubka aspoň -6.2, jinak hladký terén leze skrz dno; extra větší jen tam, kde je kolem dlažba (terén se tam propadne)
	P.dig(b, x1, z1, x2, z2, math.max(-12, math.min(bottom - 0.6, -6.2)), top, o.extra or 0.5)
	P.floor(b, "pool_tile", x1, z1, x2, z2, bottom, o.seg or 5)
	P.ring(b, "pool_tile", x1, z1, x2, z2, bottom, top, { flat = true, back = 0.15, seg = o.seg or 5 })
	P.ring(b, o.edge or "pool_edge", x1, z1, x2, z2, top - (o.skirt or 0.3), top + 0.2, { back = 0.7, thick = 1.4, seg = o.seg or 5, ext = 1.4, cuts = o.cuts, skip = o.skip })
end
function P.water(b: any, x1: number, z1: number, x2: number, z2: number, surface: number, bottom: number)
	b:water(v((x1 + x2) / 2, (surface + bottom) / 2, (z1 + z2) / 2), v(x2 - x1, surface - bottom, z2 - z1))
end

-- Schody. (x, z) = střed spodní hrany, deg = kam stoupají (0 = +Z, 90 = +X, 180 = -Z, -90 = -X).
function P.stairs(b: any, id: string, x: number, z: number, y0: number, y1: number, deg: number, width: number, run: number)
	local n = math.max(1, math.ceil((y1 - y0) / 4.4))
	local dy, dz = (y1 - y0) / n, run / n
	for i = 1, n do
		b:add(id, P.at(x, y0, z, deg) * CFrame.new(0, dy * (i - 0.5), dz * (i - 0.5)), v(width, dy, dz))
	end
end
-- Hlína pod horními schody, ať pod nimi není díra.
function P.stairFill(b: any, x: number, z: number, y0: number, y1: number, deg: number, width: number, run: number, id: string?)
	local n = math.max(1, math.ceil((y1 - y0) / 4.4))
	local dy, dz = (y1 - y0) / n, run / n
	for i = 2, n do
		b:add(id or "clay_wall", P.at(x, y0, z, deg) * CFrame.new(0, dy * (i - 1) / 2, dz * (i - 0.5)) * CFrame.Angles(0, math.pi / 2, 0), v(dz, dy * (i - 1), width))
	end
end
-- Zábradlí podél schodů, side = 1 nebo -1 (strana v místní ose X).
function P.stairRail(b: any, x: number, z: number, y0: number, y1: number, deg: number, width: number, run: number, side: number, id: string?, height: number?)
	local frame = P.at(x, y0, z, deg)
	P.rail(b, (frame * CFrame.new(side * width / 2, 0, 0)).Position, (frame * CFrame.new(side * width / 2, y1 - y0, run)).Position, id, height)
end

-- Jedna rovina střechy z došků ve vrstvách. e1-e2 = okap, r1-r2 = horní hrana (může být kratší i bod).
function P.slope(b: any, e1: Vector3, e2: Vector3, r1: Vector3, r2: Vector3, rows: number, options: any?)
	local o = options or {}
	local color = o.color or (if o.id then nil else P.THATCH)
	-- až bude ve stavebnici zrcadlový trojúhelník, použije se sám (otočený má řady došků svisle)
	local mirror = Dily.LIST.thatch_corner_l ~= nil
	local x = (e2 - e1).Unit
	local up = (r1 + r2) / 2 - (e1 + e2) / 2
	up -= x * up:Dot(x)
	if up:Cross(x).Y < 0 then
		e1, e2, r1, r2, x = e2, e1, r2, r1, -x
	end
	local z = up.Unit
	local width, height = (e2 - e1).Magnitude, up.Magnitude
	local ra, rb = (r1 - e1):Dot(x), (r2 - e1):Dot(x)
	local step, lift = height / rows, o.lift or 0.45
	local id, len = o.id or "thatch", step + 0.5
	local thick = Dily.LIST[id].size.Y
	local base = CFrame.fromMatrix(e1, x, z:Cross(x), z)
	for r = 1, rows do
		local t0, t1 = (r - 1) / rows, r / rows
		local a0, a1 = ra * t0, ra * t1
		local b0, b1 = width + (rb - width) * t0, width + (rb - width) * t1
		local row = base * CFrame.new(0, (lift + thick) / 2, step * (r - 0.5)) * CFrame.Angles(math.atan2(lift, step), 0, 0) * CFrame.new(0, 0, -0.25)
		local n = math.ceil((b1 - a1) / (o.seg or 5) - 0.05)
		for i = 1, n do
			b:add(id, row * CFrame.new(a1 + (b1 - a1) * (i - 0.5) / n, 0, 0), v((b1 - a1) / n, thick, len), color)
		end
		if a1 - a0 > 0.2 then
			local spot = row * CFrame.new((a0 + a1) / 2, 0, 0)
			if mirror then
				b:add("thatch_corner_l", spot, v(a1 - a0, thick, len), color)
			else
				b:add("thatch_corner", spot * CFrame.Angles(0, -math.pi / 2, 0), v(len, thick, a1 - a0), color)
			end
		end
		if b0 - b1 > 0.2 then
			b:add("thatch_corner", row * CFrame.new((b0 + b1) / 2, 0, 0), v(b0 - b1, thick, len), color)
		end
	end
end

function P.ridge(b: any, from: Vector3, to: Vector3, width: number?, id: string?)
	local len = (to - from).Magnitude
	local n = math.max(1, math.ceil(len / 9.5))
	local rot = along(from, to)
	for i = 1, n do
		b:add(id or "thatch_ridge", CFrame.new(from:Lerp(to, (i - 0.5) / n)) * rot, v(len / n + 0.2, 0.9, width or 1.5), if id then nil else P.THATCH)
	end
end

-- Valbová střecha: outer = okap, inner = horní okraj { x1, z1, x2, z2 } (čára = hřeben, větší obdélník = lem pod další patro).
function P.hip(b: any, outer: { number }, inner: { number }, y0: number, y1: number, rows: number, options: any?)
	local o = options or {}
	local function corners(r: { number }, y: number)
		return { v(r[1], y, r[2]), v(r[3], y, r[2]), v(r[3], y, r[4]), v(r[1], y, r[4]) }
	end
	local low, high = corners(outer, y0), corners(inner, y1)
	for i = 1, 4 do
		local k = i % 4 + 1
		if not (o.skip and o.skip[i]) then
			P.slope(b, low[i], low[k], high[i], high[k], rows, o)
		end
		if o.hips ~= false then
			P.ridge(b, low[i] + v(0, 0.75, 0), high[i] + v(0, 0.75, 0), 1.2)
		end
	end
	if inner[3] - inner[1] < 0.1 or inner[4] - inner[2] < 0.1 then
		if inner[3] - inner[1] + inner[4] - inner[2] > 0.5 then
			P.ridge(b, high[1] + v(0, 0.8, 0), high[3] + v(0, 0.8, 0), 1.7)
		end
	end
end

-- Sedlová střecha, axis = směr hřebene. inset = o kolik je štít zapuštěný pod přesah, slats = tyče ve štítu.
function P.gable(b: any, x1: number, z1: number, x2: number, z2: number, y0: number, y1: number, axis: string, rows: number, options: any?)
	local o = options or {}
	local s1, s2, t1, t2 = x1, x2, z1, z2
	if axis == "z" then
		s1, s2, t1, t2 = z1, z2, x1, x2
	end
	local function pt(s: number, y: number, t: number): Vector3
		return if axis == "x" then v(s, y, t) else v(t, y, s)
	end
	local mid, half = (t1 + t2) / 2, (t2 - t1) / 2
	P.slope(b, pt(s1, y0, t1), pt(s2, y0, t1), pt(s1, y1, mid), pt(s2, y1, mid), rows, o)
	P.slope(b, pt(s1, y0, t2), pt(s2, y0, t2), pt(s1, y1, mid), pt(s2, y1, mid), rows, o)
	P.ridge(b, pt(s1 - 0.2, y1 + 0.75, mid), pt(s2 + 0.2, y1 + 0.75, mid), 1.7)
	local inset, slats = o.inset or 1, o.slats or 3
	for side, s in { s1 + inset, s2 - inset } do
		if o.ends and not o.ends[side] then
			continue
		end
		local low = o.floor or y0
		P.beam(b, pt(s, y0 + 0.1, t1 + 0.6), pt(s, y0 + 0.1, t2 - 0.6), nil, 0.7)
		P.beam(b, pt(s, y0 - 0.1, t1 + 0.2), pt(s, y1 - 0.1, mid), nil, 0.6)
		P.beam(b, pt(s, y0 - 0.1, t2 - 0.2), pt(s, y1 - 0.1, mid), nil, 0.6)
		for i = 1, slats do
			local t = t1 + (t2 - t1) * i / (slats + 1)
			local top = y1 - (y1 - y0) * math.abs(t - mid) / half
			if top - low > 0.6 then
				b:add("bamboo_pole", CFrame.new(pt(s, (low + top) / 2, t)), v(0.5, top - low, 0.5))
			end
		end
	end
end

-- Padající voda jako průsvitný pás, nahoře i dole zalomený do směru toku.
function P.fall(b: any, from: Vector3, to: Vector3, width: number, thick: number?, clear: number?)
	local len = (to - from).Magnitude
	local part = b:box(v(len, thick or 0.5, width), CFrame.new((from + to) / 2) * along(from, to), P.WATER, Enum.Material.SmoothPlastic, false)
	part.Name, part.Transparency, part.CastShadow, part.CanQuery = "Voda", clear or 0.3, false, false
	return part
end
-- Vodní tříšť v místě dopadu.
function P.splash(b: any, at: Vector3, width: number, rate: number?)
	local part = b:box(v(width, 0.2, width * 0.6), CFrame.new(at), P.WATER, Enum.Material.SmoothPlastic, false)
	part.Name, part.Transparency, part.CastShadow, part.CanQuery = "Voda", 1, false, false
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(Color3.fromRGB(214, 248, 250))
	drops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.3) })
	drops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	drops.Lifetime, drops.Rate, drops.Speed = NumberRange.new(0.5, 0.9), rate or 10, NumberRange.new(2, 5)
	drops.SpreadAngle, drops.Acceleration, drops.EmissionDirection = Vector2.new(35, 35), v(0, -9, 0), Enum.NormalId.Top
	drops.Parent = part
end

-- Místo k použití: floor = podlaha, kde hráč stojí, deg = kam kouká (0 = -Z, 180 = +Z, 90 = -X, -90 = +X).
function P.use(b: any, kind: string, x: number, z: number, floor: number, deg: number?)
	b:use(kind, P.at(x, floor + 2.6, z, deg))
end

return P
