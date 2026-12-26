-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Pravidla stavění na základně. Čisté funkce, stejné pro server (rozhoduje) i klienta (barví náhled).
--[[
	Atributy stavby (Stavby.<uid>), které navíc píše server: Rozmer (Vector3, plan.size), X, Z, Rot (místo na pozemku), Vykop (kope se u ní).
	Faze: rozestavěná fáze. Hotová stavba, na které se nepracuje, má Faze = počet fází + Uroven.
	Koupené vylepšení, na kterém se pracuje, má Faze = počet fází + Uroven + 1. Poznáš to přes Pravidla.active(model, plan).
	Dílky ve složce Dilky mají atributy Faze a Index, podle nich se najdou dílky z BaseFx "piece".
]]
local Katalog = require(script.Parent:WaitForChild("Katalog"))
local Stavitel = require(script.Parent:WaitForChild("Stavitel"))
local Suroviny = require(script.Parent:WaitForChild("Suroviny"))

local Pravidla = {}
Pravidla.GAP = 2 -- mezera mezi stavbami
Pravidla.DIG_GAP = 4 -- mezera, když se aspoň u jedné z nich kope (kraj jámy sahá kousek za půdorys)
Pravidla.MAX_BUILDINGS = 60
Pravidla.WORK_REACH = 18 -- jak daleko od půdorysu se dá pracovat
Pravidla.PLACE_REACH = 90
Pravidla.DEPTH = 12 -- nejhlubší podzemí
Pravidla.WORK_RATE = 6 -- kliknutí za sekundu
Pravidla.REFUND = 0.5

local EPS = 0.01

-- Místo ------------------------------------------------------------------------------
local function round(value: number): number
	local whole = math.round(value)
	return if math.abs(value - whole) < 0.002 then whole else value
end

-- Přesná otočení po 90°, ať se do pozic nedostanou drobné chyby z goniometrie.
local TURNS = {
	[0] = CFrame.identity,
	CFrame.fromMatrix(Vector3.zero, -Vector3.zAxis, Vector3.yAxis, Vector3.xAxis),
	CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, Vector3.yAxis, -Vector3.zAxis),
	CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis),
}

local function zemOf(plot: Model): BasePart
	return (plot.PrimaryPart or plot:FindFirstChild("Zem")) :: BasePart
end

-- Střed pozemku na zemi (horní strana kvádru Zem). Vodorovně se zarovná na kostky terénu (4 study, posun nejvýš 2),
-- takže souřadnice x, z ber vždycky od Pravidla.ground(plot), ne přímo od Zem.
function Pravidla.ground(plot: Model): CFrame
	local zem = zemOf(plot)
	local frame = zem.CFrame
	local function clean(v: Vector3): Vector3
		return Vector3.new(round(v.X), round(v.Y), round(v.Z))
	end
	local top = frame * Vector3.new(0, zem.Size.Y / 2, 0)
	local position = Vector3.new(math.round(top.X / 4) * 4, round(top.Y), math.round(top.Z / 4) * 4)
	return CFrame.fromMatrix(position, clean(frame.XVector), clean(frame.YVector), clean(frame.ZVector))
end

-- Počátek stavby: x, z ve studech od středu pozemku, rot 0-3 po 90°.
function Pravidla.frameOf(plot: Model, x: number, z: number, rot: number): CFrame
	return Pravidla.ground(plot) * CFrame.new(x, 0, z) * TURNS[rot % 4]
end

-- Šířka a délka půdorysu po otočení.
function Pravidla.footprint(size: Vector3, rot: number): (number, number)
	if rot % 2 == 1 then
		return size.Z, size.X
	end
	return size.X, size.Z
end

-- Jak daleko je bod od stavby (0 = uvnitř). Počítá se i podzemí.
function Pravidla.distance(frame: CFrame, size: Vector3, position: Vector3): number
	local at = frame:PointToObjectSpace(position)
	local dx = math.max(0, math.abs(at.X) - size.X / 2)
	local dy = math.max(0, at.Y - size.Y, -Pravidla.DEPTH - at.Y)
	local dz = math.max(0, math.abs(at.Z) - size.Z / 2)
	return Vector3.new(dx, dy, dz).Magnitude
end

-- Co je pod bodem: "land", "water", nebo nil (mimo ostrov, u klienta i nenačtený terén).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
rayParams.IgnoreWater = false

local function under(point: Vector3): string?
	local hit = workspace:Raycast(point + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), rayParams)
	if not hit then
		return nil
	end
	local drop = point.Y - hit.Position.Y
	if hit.Material == Enum.Material.Water then
		return "water"
	end
	return if drop <= 1.5 and drop >= -2 then "land" else nil
end

-- Jaká část bodů v jedné příčné řadě (z od středu stavby) je země nebo voda.
local function rowShare(frame: CFrame, size: Vector3, z: number, kind: string): number
	local count = math.max(3, math.ceil(size.X / 8) + 1)
	local good = 0
	for i = 0, count - 1 do
		local x = -size.X / 2 + 1 + (size.X - 2) * i / (count - 1)
		if under(frame * Vector3.new(x, 0, z)) == kind then
			good += 1
		end
	end
	return good / count
end

local function finite(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < 10000
end

-- Výkopy a voda plánu i se všemi vylepšeními, od počátku stavby. Počítá se jednou.
local spaces: { [any]: any } = {}
function Pravidla.spaces(plan: any): { digs: { any }, waters: { any } }
	local found = spaces[plan]
	if not found then
		found = { digs = {}, waters = {} }
		local ok, made = pcall(function()
			return Stavitel.make(plan, CFrame.identity, #plan.upgrades)
		end)
		for _, stage in if ok then made.stages else {} do -- vadný plán odmítne až server při pokládání
			table.move(stage.digs, 1, #stage.digs, #found.digs + 1, found.digs)
			table.move(stage.waters, 1, #stage.waters, #found.waters + 1, found.waters)
			for _, piece in stage.pieces do
				piece:Destroy()
			end
		end
		spaces[plan] = found
	end
	return found
end

-- Mělký příkop (mostek): dno je výš než jednu kostku terénu pod zemí a břeh je z holé hlíny. Všechno hlubší má stěny.
function Pravidla.isDitch(plan: any): boolean
	local digs = Pravidla.spaces(plan).digs
	for _, dig in digs do
		if dig.frame.Y - dig.size.Y / 2 <= -4 then
			return false
		end
	end
	return #digs > 0
end

-- Smí tam stavba stát? Druhá hodnota je důvod pro hráče.
function Pravidla.canPlace(plot: Model, plan: any, x: number, z: number, rot: number, ignoreUid: string?): (boolean, string?)
	if not finite(x) or not finite(z) or not finite(rot) or rot % 1 ~= 0 or rot < 0 or rot > 3 or x % Katalog.GRID ~= 0 or z % Katalog.GRID ~= 0 then
		return false, "You can't build here"
	end
	local zem = zemOf(plot)
	local width, length = Pravidla.footprint(plan.size, rot)
	if math.abs(x) + width / 2 > zem.Size.X / 2 + EPS or math.abs(z) + length / 2 > zem.Size.Z / 2 + EPS then
		return false, "Stay inside your plot"
	end
	local built = plot:FindFirstChild("Stavby")
	local digs = #Pravidla.spaces(plan).digs > 0
	local count = 0
	for _, other in if built then built:GetChildren() else {} do
		local size, ox, oz = other:GetAttribute("Rozmer"), other:GetAttribute("X"), other:GetAttribute("Z")
		if size and ox and oz and other.Name ~= ignoreUid then
			count += 1
			local otherWidth, otherLength = Pravidla.footprint(size, other:GetAttribute("Rot") or 0)
			local gap = (if digs or other:GetAttribute("Vykop") then Pravidla.DIG_GAP else Pravidla.GAP) - EPS
			if math.abs(x - ox) < (width + otherWidth) / 2 + gap and math.abs(z - oz) < (length + otherLength) / 2 + gap then
				return false, "Too close to another building"
			end
		end
	end
	if count >= Pravidla.MAX_BUILDINGS then
		return false, `Your plot is full ({Pravidla.MAX_BUILDINGS} buildings)`
	end
	local frame = Pravidla.frameOf(plot, x, z, rot)
	if plan.place == "shore" then
		-- záda na zemi, předek nad vodou
		if rowShare(frame, plan.size, plan.size.Z / 2 - 1, "land") < 0.6 or rowShare(frame, plan.size, -plan.size.Z / 2 + 1, "water") < 0.6 then
			return false, "Build it on the shore, with the front over water"
		end
	else
		local rows = math.max(3, math.ceil(plan.size.Z / 8) + 1)
		for i = 0, rows - 1 do
			if rowShare(frame, plan.size, -plan.size.Z / 2 + 1 + (plan.size.Z - 2) * i / (rows - 1), "land") < 1 then
				return false, "It needs flat ground"
			end
		end
	end
	return true, nil
end

-- Přesouvat jde jen to, co nesahá do terénu.
function Pravidla.canMove(plan: any): boolean
	local found = Pravidla.spaces(plan)
	return #found.digs == 0 and #found.waters == 0
end

-- Jak ošklivý je kraj jámy, když přesahuje o edge studů (0 až 4) do kostky terénu. Při 3 až 4 je další kostka tak blízko,
-- že z ní hlína v rozích vykukuje do místnosti. Jinde rozhoduje jen to, jak široká prohlubeň se zakrývá trávou.
local RIM_COST = { 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 5, 10 }
local DITCH_COST = { 2.7, 1.5, 1.4, 0.9, 2, 2.4, 6.5, 15, 2.7 } -- mělký příkop trávu kolem nezakrývá, tam jde o propadlý kraj
local function rimCost(list: { number }): (number) -> number
	return function(edge)
		local at = edge % 4 * 2
		local index = math.floor(at)
		return list[index + 1] + (list[index + 2] - list[index + 1]) * (at - index)
	end
end

-- Nejbližší místo na mřížce uvnitř pozemku. Stavby s výkopem nebo vodou nad zemí se přitom posunou nejvýš o 2 study tak,
-- aby jáma seděla na kostky terénu, jinak v ní může být vidět hlína. Klient má náhled posouvat přes tuhle funkci.
function Pravidla.snap(plot: Model, plan: any, x: number, z: number, rot: number): (number, number)
	local grid = Katalog.GRID
	local zem = zemOf(plot)
	local width, length = Pravidla.footprint(plan.size, rot)
	local maxX, maxZ = (zem.Size.X - width) / 2, (zem.Size.Z - length) / 2
	local function onGrid(value: number, limit: number): number
		local top = math.max(0, math.floor(limit / grid) * grid)
		return math.clamp(math.round(value / grid) * grid, -top, top)
	end
	x, z = onGrid(x, maxX), onGrid(z, maxZ)
	local found = Pravidla.spaces(plan)
	local price = rimCost(if Pravidla.isDitch(plan) then DITCH_COST else RIM_COST)
	local function cost(tryX: number, tryZ: number): number
		local frame, sum = Pravidla.frameOf(plot, tryX, tryZ, rot), 0
		local function edges(space: any, price: (number) -> number)
			local a, b = frame * space.frame * (space.size / 2), frame * space.frame * (space.size / -2)
			sum += price(math.max(a.X, b.X)) + price(-math.min(a.X, b.X)) + price(math.max(a.Z, b.Z)) + price(-math.min(a.Z, b.Z))
		end
		for _, dig in found.digs do
			if dig.frame.Y + dig.size.Y / 2 > -1 then
				edges(dig, price)
			end
		end
		for _, water in found.waters do
			if water.frame.Y + water.size.Y / 2 > 0.5 then
				edges(water, function(edge)
					return 4 * math.min(edge % 4, 4 - edge % 4)
				end)
			end
		end
		return sum
	end
	local bestX, bestZ, best = x, z, cost(x, z)
	if best > 0 then
		for _, dx in { 0, grid, -grid } do
			for _, dz in { 0, grid, -grid } do
				local tryX, tryZ = x + dx, z + dz
				if math.abs(tryX) <= maxX + EPS and math.abs(tryZ) <= maxZ + EPS then
					local now = cost(tryX, tryZ)
					if now < best - 0.01 then
						bestX, bestZ, best = tryX, tryZ, now
					end
				end
			end
		end
	end
	return bestX, bestZ
end

-- Práce ------------------------------------------------------------------------------
-- Fáze číslo index: základní fáze, za nimi vylepšení.
function Pravidla.stage(plan: any, index: number): any
	return plan.stages[index] or plan.upgrades[index - #plan.stages]
end

-- Na čem se teď pracuje: číslo fáze a její popis, nil = nic (hotovo).
function Pravidla.active(model: Instance, plan: any): (number?, any)
	local index = model:GetAttribute("Faze") or 1
	if model:GetAttribute("Dokonceno") and index <= #plan.stages + (model:GetAttribute("Uroven") or 0) then
		return nil, nil
	end
	return index, Pravidla.stage(plan, index)
end

-- Kolik čeho ještě chybí do konce fáze.
function Pravidla.missing(model: Instance, plan: any): { [string]: number }
	local left = {}
	local _, stage = Pravidla.active(model, plan)
	for id, count in if stage then stage.need else {} do
		local rest = count - (model:GetAttribute("H_" .. id) or 0)
		if rest > 0 then
			left[id] = rest
		end
	end
	return left
end

-- Kterou surovinu kliknutí spotřebuje: z těch, co hráč má, tu, které chybí nejvíc.
function Pravidla.pick(left: { [string]: number }, has: (id: string) -> number): string?
	local best: string? = nil
	for _, id in Suroviny.ORDER do
		if left[id] and left[id] > 0 and has(id) > 0 and (not best or left[id] > left[best]) then
			best = id
		end
	end
	return best
end

-- Peníze a body ------------------------------------------------------------------------
function Pravidla.reward(plan: any): number
	local units = 0
	for _, stage in plan.stages do
		units += Katalog.work(stage.need)
	end
	return math.floor(plan.price * 0.6 + units * 2)
end

-- Body za copies stejných staveb a za upgrades dokončených vylepšení na nich.
function Pravidla.points(plan: any, copies: number, upgrades: number): number
	if copies < 1 then
		return 0
	end
	return math.floor(plan.points * (1 + 0.25 * (copies - 1)) + plan.points / 4 * upgrades + 0.001)
end

return Pravidla
