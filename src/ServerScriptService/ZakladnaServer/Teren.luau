-- Terén jednoho pozemku: výkopy, voda a uzdravení. Pamatuje si původní kostky (voxely 4x4x4) a ke každé kostce,
-- kdo z ní co ukrojil. Výsledek se vždycky počítá z původního stavu, takže odebrání stavby vrátí terén přesně
-- a sousední výkop zůstane, jak byl.
-- Povrch hladkého terénu leží (zaplnění - 0.5) * 4 studů za okrajem kostky, tedy 0.5 = přesně na okraji a 1 = o 2 study dál.
-- Proto se nepoužívá FillBlock (hlína by lezla 2 study do místnosti), ale zaplnění podle vzdálenosti od výkopu.
local Teren = {}
Teren.__index = Teren

local VOXEL = 4
local CHANNELS = { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" }
local AIR = 0
local DOWN, UP = 20, 40 -- kolik studů pod zem a nad zem se pamatuje
local CORNER, NEAR = 1.25, 0.5 -- o kolik hlína ustoupí v rohu a v kostce vedle rohu
local DEEPER = 1 -- o kolik se kope hlouběji než výkop, ať nános u stěny zůstane pod podlahou

export type Space = { frame: CFrame, size: Vector3 }
export type Box = { min: Vector3, max: Vector3, ditch: boolean? }
export type Cell = { x: number, y: number, z: number, key: number, around: { Cell }? }

local function keyOf(x: number, y: number, z: number): number
	return ((x + 512) * 1024 + (y + 512)) * 1024 + (z + 512)
end

-- Kvádr otočený o násobek 90° jako rozsah ve světě.
local function toBox(space: Space): Box
	local frame, size = space.frame, space.size
	local half = Vector3.zero
	for axis, length in { XVector = size.X, YVector = size.Y, ZVector = size.Z } do
		local v = (frame :: any)[axis]
		half += Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) * length / 2
	end
	local function clean(v: Vector3): Vector3
		return Vector3.new(math.round(v.X * 100) / 100, math.round(v.Y * 100) / 100, math.round(v.Z * 100) / 100)
	end
	return { min = clean(frame.Position - half), max = clean(frame.Position + half) }
end

local function toBoxes(spaces: { Space }): { Box }
	local boxes = {}
	for _, space in spaces do
		table.insert(boxes, toBox(space))
	end
	return boxes
end

-- ditch = mělký příkop s holým hliněným břehem (Pravidla.isDitch), ten se kope přirozeně, bez místa na stěny.
local function digBoxes(digs: { Space }, ditch: boolean?): { Box }
	local boxes = toBoxes(digs)
	for _, box in boxes do
		box.ditch = ditch
	end
	return boxes
end

-- Jaký díl kostky kvádr zabírá v každé ose (0 až 1).
local function overlap(box: Box, x: number, y: number, z: number): (number, number, number)
	local function part(low: number, high: number, index: number): number
		return math.max(0, math.min(high, (index + 1) * VOXEL) - math.max(low, index * VOXEL)) / VOXEL
	end
	return part(box.min.X, box.max.X, x), part(box.min.Y, box.max.Y, y), part(box.min.Z, box.max.Z, z)
end

-- Vzdálenost středu kostky od kvádru, 0 = střed je uvnitř.
local function distance(box: Box, x: number, y: number, z: number): number
	local low, high = box.min, box.max
	local cx, cy, cz = (x + 0.5) * VOXEL, (y + 0.5) * VOXEL, (z + 0.5) * VOXEL
	return math.max(0, low.X - cx, cx - high.X, low.Y - cy, cy - high.Y, low.Z - cz, cz - high.Z)
end

function Teren.new(terrain: Terrain, ground: CFrame, size: Vector3): any
	local area = toBox({ frame = ground, size = Vector3.new(size.X + 4 * VOXEL, 0, size.Z + 4 * VOXEL) })
	local low, high = area.min - Vector3.new(0, DOWN, 0), area.max + Vector3.new(0, UP, 0)
	local self = setmetatable({}, Teren) :: any
	self.terrain = terrain
	self.ground = ground.Y
	self.min = Vector3.new(low.X // VOXEL, low.Y // VOXEL, low.Z // VOXEL)
	self.max = Vector3.new(math.ceil(high.X / VOXEL), math.ceil(high.Y / VOXEL), math.ceil(high.Z / VOXEL)) - Vector3.one -- včetně
	self.original = nil
	self.cut = {} :: { [number]: { [string]: { Box } } }
	self.wet = {} :: { [number]: { [string]: { Box } } }
	self.touched = {} :: { [string]: { [number]: Cell } }
	return self
end

-- Původní stav se čte těsně před prvním zásahem, dokud je pozemek netknutý.
function Teren:remember()
	if not self.original then
		local region = Region3.new(self.min * VOXEL, (self.max + Vector3.one) * VOXEL)
		self.original = self.terrain:ReadVoxelChannels(region, VOXEL, CHANNELS)
	end
end

function Teren:_before(x: number, y: number, z: number): (number, number, number)
	local i, j, k = x - self.min.X + 1, y - self.min.Y + 1, z - self.min.Z + 1
	local data = self.original
	return data.SolidMaterialIndex[i][j][k], data.SolidOccupancy[i][j][k], data.LiquidOccupancy[i][j][k]
end

-- Kostka se středem do CLEAR studů od kraje jámy zmizí celá, i ta povrchová. Napůl vybraná by dělala dlouhý svah do místnosti
-- (hlavně v mělkých jámách) a povrchová bez hlíny pod sebou by se propadla. Prohlubeň, která tím u stěny vznikne, sahá
-- nejvýš 8 studů od kraje a zakrývá ji trávový lem (Okraje).
local CLEAR = 2.01

-- Mělký příkop lem ani stěnu nemá, tam se břeh vymodeluje podle vzdálenosti.
local DITCH_RIM = { { -0.8, 0 }, { -0.5, 0.1 }, { 0, 0.35 }, { 0.5, 0.55 }, { 1, 0.6 }, { 2, 0.65 } }
local function ditchRim(side: number): number?
	if side <= DITCH_RIM[1][1] then
		return 0
	end
	for index = 2, #DITCH_RIM do
		local from, to = DITCH_RIM[index - 1], DITCH_RIM[index]
		if side <= to[1] then
			return from[2] + (to[2] - from[2]) * (side - from[1]) / (to[1] - from[1])
		end
	end
	return nil
end

-- Zaplnění kostky po výkopech. top = nad kostkou je vzduch (povrch země).
-- Pod povrchem se vybere o kousek víc, než je výkop: hladký terén dělá v koutech šikmé nánosy, které by lezly skrz hliněné stěny.
local function carve(lists: { { Box } }, x: number, y: number, z: number, solid: number, top: boolean): number
	local cx, cy, cz = (x + 0.5) * VOXEL, (y + 0.5) * VOXEL, (z + 0.5) * VOXEL
	local surface = cy + solid * VOXEL
	local result: number? = nil
	for _, boxes in lists do
		for _, box in boxes do
			local low, high = box.min, box.max
			local sideX, sideZ = math.max(low.X - cx, cx - high.X), math.max(low.Z - cz, cz - high.Z)
			local side = math.max(sideX, sideZ)
			-- v rohu jámy se nánosy ze dvou stran sčítají, tam musí hlína ustoupit víc
			local along = math.min(sideX, sideZ)
			local corner = along > 0
			local back = if box.ditch or along < -3 then 0 elseif corner then CORNER else NEAR
			local value: number? = nil
			if top and high.Y < surface - 1 and cy > high.Y then
				value = nil -- nižší vrstva výkopu povrch neovlivní, o ten se stará ta horní
			elseif top and high.Y >= surface - 1 and cy > low.Y then
				if box.ditch then
					value = ditchRim(side)
					if value then
						value = math.max(0, (if corner then value * 0.4 else value) + solid - 0.5)
					end
				elseif side <= CLEAR then
					value = 0
				end
			else
				local height = math.max(0, low.Y - (if box.ditch then 0 else DEEPER) - cy, cy - high.Y)
				value = math.max(if side <= CLEAR then 0 else side - back, height) / VOXEL
				if value >= solid then
					value = nil
				end
			end
			if value then
				result = math.min(result or 1, value)
			end
		end
	end
	return result or solid
end

function Teren:_top(x: number, y: number, z: number): boolean
	if y >= self.max.Y then
		return true
	end
	local _, above = self:_before(x, y + 1, z)
	return above == 0
end

-- Jak má kostka vypadat teď: materiál, zaplnění, voda.
function Teren:_now(x: number, y: number, z: number): (number, number, number)
	local material, before, liquid = self:_before(x, y, z)
	local solid = before
	local key = keyOf(x, y, z)
	local cuts, wets = self.cut[key], self.wet[key]
	if cuts then
		local lists = {}
		for _, boxes in cuts do
			table.insert(lists, boxes)
		end
		solid = carve(lists, x, y, z, before, self:_top(x, y, z))
		if solid < 0.26 then
			liquid = 0 -- v jámě u břehu nezůstane moře
		end
		if solid < 0.02 then
			material, solid = AIR, 0
		end
	end
	if wets and solid < 0.99 then
		local sum, level = 0, 0
		for _, boxes in wets do
			for _, box in boxes do
				local fx, fy, fz = overlap(box, x, y, z)
				sum += fx * fy * fz
				local cx, cz = (x + 0.5) * VOXEL, (z + 0.5) * VOXEL
				if math.max(box.min.X - cx, cx - box.max.X, box.min.Z - cz, cz - box.max.Z) < 2.01 then
					level = math.max(level, fy)
				end
			end
		end
		-- v jámě voda pokračuje až za stěnu (přesah schová hlína), nad zemí nesmí přetéct přes okraj
		liquid = math.max(liquid, if before > 0 then level else math.min(1, sum))
	end
	return material, solid, liquid
end

function Teren:_write(low: Vector3, high: Vector3)
	low, high = low:Max(self.min), high:Min(self.max)
	local material, solid, liquid = {}, {}, {}
	for x = low.X, high.X do
		local mx, sx, lx = {}, {}, {}
		for y = low.Y, high.Y do
			local my, sy, ly = {}, {}, {}
			for z = low.Z, high.Z do
				local m, s, l = self:_now(x, y, z)
				table.insert(my, m)
				table.insert(sy, s)
				table.insert(ly, l)
			end
			table.insert(mx, my)
			table.insert(sx, sy)
			table.insert(lx, ly)
		end
		table.insert(material, mx)
		table.insert(solid, sx)
		table.insert(liquid, lx)
	end
	local region = Region3.new(low * VOXEL, (high + Vector3.one) * VOXEL)
	self.terrain:WriteVoxelChannels(region, VOXEL, { SolidMaterialIndex = material, SolidOccupancy = solid, LiquidOccupancy = liquid })
end

-- Přepíše vyjmenované kostky jako jeden kvádr.
function Teren:_refresh(cells: { Cell })
	if #cells == 0 then
		return
	end
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, cell in cells do
		local at = Vector3.new(cell.x, cell.y, cell.z)
		low, high = low:Min(at), high:Max(at)
	end
	self:_write(low, high)
end

-- Projde kostky kolem kvádrů (reach = i kolik studů za okrajem), každou jednou.
function Teren:_each(boxes: { Box }, reach: number, run: (x: number, y: number, z: number, key: number) -> ())
	local seen = {}
	local margin = Vector3.one * reach
	for _, box in boxes do
		local low, high = (box.min - margin) / VOXEL, (box.max + margin) / VOXEL
		for x = math.max(self.min.X, math.floor(low.X)), math.min(self.max.X, math.floor(high.X)) do
			for y = math.max(self.min.Y, math.floor(low.Y)), math.min(self.max.Y, math.floor(high.Y)) do
				for z = math.max(self.min.Z, math.floor(low.Z)), math.min(self.max.Z, math.floor(high.Z)) do
					local key = keyOf(x, y, z)
					if not seen[key] then
						seen[key] = true
						run(x, y, z, key)
					end
				end
			end
		end
	end
end

-- Kostky k vykopání, seřazené po vrstvách shora a od předku stavby. Okrajové kostky (stěny a dno) visí v around
-- u nejbližší kopané, takže se zarovnají zároveň s ní. Co už má stavba uid vykopané, se nepočítá.
function Teren:cells(uid: string, digs: { Space }, front: CFrame, ditch: boolean?): { Cell }
	if #digs == 0 then
		return {}
	end
	self:remember()
	local boxes = digBoxes(digs, ditch)
	local inside, edge = {}, {}
	self:_each(boxes, VOXEL, function(x, y, z, key)
		local _, solid = self:_before(x, y, z)
		if solid == 0 then
			return
		end
		local top = self:_top(x, y, z)
		local own = self.cut[key] and self.cut[key][uid]
		local now = if own then carve({ own }, x, y, z, solid, top) else solid
		local after = carve(if own then { own, boxes } else { boxes }, x, y, z, solid, top)
		if math.abs(after - now) > 0.001 then
			local cell = { x = x, y = y, z = z, key = key }
			if after <= 0.26 then
				table.insert(inside, cell)
			else
				edge[key] = cell
			end
		end
	end)
	if #inside == 0 then
		for _, cell in edge do
			table.insert(inside, cell)
		end
		edge = {}
	end
	local order = {}
	for _, cell in inside do
		local at = front:PointToObjectSpace(Vector3.new(cell.x + 0.5, cell.y, cell.z + 0.5) * VOXEL)
		order[cell] = -cell.y * 1e6 + math.round(at.Z) * 1e3 + at.X
	end
	table.sort(inside, function(a, b)
		return order[a] < order[b]
	end)
	for _, cell in inside do
		local around = {}
		for x = cell.x - 1, cell.x + 1 do
			for y = cell.y - 1, cell.y + 1 do
				for z = cell.z - 1, cell.z + 1 do
					local key = keyOf(x, y, z)
					if edge[key] then
						table.insert(around, edge[key])
						edge[key] = nil
					end
				end
			end
		end
		cell.around = around
	end
	if #inside > 0 then
		for _, cell in edge do
			table.insert(inside[#inside].around, cell)
		end
	end
	return inside
end

-- Je tam původně rovná zem ve výšce pozemku (ne pláž, moře nebo okraj)?
function Teren:flat(x: number, z: number): boolean
	local vx, vy, vz = x // VOXEL, (self.ground - 0.5) // VOXEL, z // VOXEL
	if vx < self.min.X or vx > self.max.X or vz < self.min.Z or vz > self.max.Z then
		return false
	end
	self:remember()
	local _, solid = self:_before(vx, vy, vz)
	local _, above = self:_before(vx, vy + 1, vz)
	return math.abs(vy * VOXEL + VOXEL + (solid - 0.5) * VOXEL - self.ground) < 0.3 and above == 0
end

function Teren.center(cell: Cell): Vector3
	return Vector3.new(cell.x + 0.5, cell.y + 0.5, cell.z + 0.5) * VOXEL
end

function Teren:_mark(target: any, uid: string, cells: { Cell }, boxes: { Box })
	self.touched[uid] = self.touched[uid] or {}
	for _, cell in cells do
		self.touched[uid][cell.key] = cell
		local owners = target[cell.key]
		if not owners then
			owners = {}
			target[cell.key] = owners
		end
		owners[uid] = owners[uid] or {}
		for _, box in boxes do
			if distance(box, cell.x, cell.y, cell.z) < VOXEL then
				table.insert(owners[uid], box)
			end
		end
	end
end

-- Vykope dané kostky (z cells) i s jejich okrajem.
function Teren:dig(uid: string, cells: { Cell }, digs: { Space }, ditch: boolean?)
	local all = {}
	for _, cell in cells do
		table.insert(all, cell)
		for _, near in cell.around or {} do
			table.insert(all, near)
		end
	end
	self:_mark(self.cut, uid, all, digBoxes(digs, ditch))
	self:_refresh(all)
end

-- Napustí vodu.
function Teren:fill(uid: string, waters: { Space })
	if #waters == 0 then
		return
	end
	self:remember()
	local boxes, cells = toBoxes(waters), {}
	self:_each(boxes, 2, function(x, y, z, key)
		table.insert(cells, { x = x, y = y, z = z, key = key })
	end)
	self:_mark(self.wet, uid, cells, boxes)
	self:_refresh(cells)
end

-- Uzdraví terén po stavbě. Výkopy ostatních staveb zůstanou.
function Teren:heal(uid: string)
	local touched = self.touched[uid]
	if not touched then
		return
	end
	self.touched[uid] = nil
	local cells = {}
	for key, cell in touched do
		table.insert(cells, cell)
		for _, target in { self.cut, self.wet } do
			local owners = target[key]
			if owners then
				owners[uid] = nil
				if next(owners) == nil then
					target[key] = nil
				end
			end
		end
	end
	self:_refresh(cells)
end

return Teren
