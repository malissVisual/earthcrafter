-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Kolo hry: políčka v lobby (hostitel vybere stavbu a počet lidí) -> kolíky -> kopání -> stavba po kusech -> chvíle na užití -> lobby.
-- O tom, co se vykope a položí, rozhoduje server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local KopaniApi = require(game:GetService("ServerScriptService"):WaitForChild("KopaniApi"))

local WIDTH, LENGTH, DEPTH = Stavby.WIDTH, Stavby.LENGTH, Stavby.DEPTH

local ACTION_COOLDOWN = 0.2
local MAX_REACH = 16
local DONE_AT = 0.97 -- zbytek jámy se vyčistí sám
local ROOM_MAX, ROOM_DEFAULT = 8, 4 -- kolik lidí se vejde do jedné party
local START_CREW, START_ALONE = 3, 1.2 -- odpočet po START (u party se stihne scéna s plácnutím)
local CARRY_SHOWN = 12 -- kolik kusů v náruči vidí ostatní, přesný počet je na nápisu
local SHOW_TIME = 60
local END_VOTED_TIME = 2

local TOP_COLOR = Color3.fromRGB(150, 104, 66)
local DEEP_COLOR = Color3.fromRGB(226, 172, 108)
local WALL_COLOR = Color3.fromRGB(112, 111, 112) -- klidná tmavší šedá = tohle se kopat nedá
local WALL_TOP_COLOR = Color3.fromRGB(104, 101, 100)
local GHOST_COLOR = Color3.fromRGB(80, 190, 255)
local ROCK_COLOR = Color3.fromRGB(146, 146, 148) -- kámen na krumpáč, světlejší než stěny

local DIRT, ROCK = 1, 2 -- hlínu bere lopata, kámen jen krumpáč
local ROCK_HITS = 2

local site = workspace:WaitForChild("Site")
local lobbySpawn = workspace:WaitForChild("Lobby"):WaitForChild("LobbySpawn")
local cellsFolder = site:WaitForChild("Cells")
local depotSpot = site:WaitForChild("DepotMisto")
local digEvent = ReplicatedStorage:WaitForChild("DigEvent")
local roomEvent = ReplicatedStorage:WaitForChild("RoomEvent")
local placeEvent = ReplicatedStorage:WaitForChild("PlaceEvent")
local cartEvent = ReplicatedStorage:WaitForChild("CartEvent")
local endVoteEvent = ReplicatedStorage:WaitForChild("EndVoteEvent")
local workEvent = ReplicatedStorage:WaitForChild("WorkEvent")
local toolEvent = ReplicatedStorage:WaitForChild("ToolEvent")
local waterEvent = ReplicatedStorage:WaitForChild("WaterEvent")

-- Střed jámy v úrovni povrchu. Počítá se z dílu PitFloor, takže celé Site jde ve Studiu posunout.
local pitFloor = site:WaitForChild("Ground"):WaitForChild("PitFloor")
local pitFrame = pitFloor.CFrame * CFrame.new(0, pitFloor.Size.Y / 2 + DEPTH, 0)
site:SetAttribute("Jama", pitFrame) -- klient podle toho pozná, kam se lije voda

local function newFolder(name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = site
	return folder
end
local ladderFolder = newFolder("Zebriky") -- žebříky, které si hráči postavili
local shapeFolder = newFolder("Shape") -- pevná zem okolo jámy a schody
local markFolder = newFolder("Marks") -- kolíky a provázek
local buildingFolder = newFolder("Building")
local ghostFolder = newFolder("Ghosts") -- modré obrysy, kam se má co položit
local depotFolder = newFolder("Depot") -- hromady materiálu
local cartFolder = newFolder("Carts") -- kolečka hráčů

local depths: { [number]: number } = {}
local solid: { [number]: number } = {} -- DIRT nebo ROCK
local stairs: { [number]: boolean } = {} -- sloupce se schody
local rockDamage: { [number]: number } = {}
local Mineraly = require(ReplicatedStorage:WaitForChild("Mineraly"))
local Kousky = require(ReplicatedStorage:WaitForChild("Kousky"))
local ores: { [number]: string } = {} -- kameny, ve kterých je ruda
local digStage = "Pit" -- "Stairs" = tesají se schody, "Pit" = kope se zbytek
local parts: { [number]: { BasePart } } = {}
-- Kostka 1 x 1 x 1 se kope po osminách. Maska říká, které osminy ještě zbývají (nil = celá).
-- Bit = polovina x + 2 * polovina y (dolů) + 4 * polovina z.
local bits: { [number]: number } = {}
local shades: { [number]: number } = {}
local total, remaining = 0, 0
local rocksLeft = 0 -- kolik kamenů je ještě v jámě
local lastAction: { [Player]: number } = {}

type ActivePiece = { material: string, part: BasePart, ghostPart: BasePart, target: Folder, home: Model, waits: BasePart? } -- jeden dílek
local activePieces: { [number]: ActivePiece } = {}

local function setPhase(phase: string, duration: number?)
	site:SetAttribute("EndsAt", if duration then workspace:GetServerTimeNow() + duration else nil)
	site:SetAttribute("Phase", phase)
end

local function setStep(step: number, name: string)
	site:SetAttribute("Progress", 0)
	site:SetAttribute("Step", step)
	site:SetAttribute("StepName", name)
end

-- Kostky -------------------------------------------------------------------------
-- x: 0..WIDTH-1, y: 0 (povrch)..DEPTH-1, z: 0..LENGTH-1
local function keyOf(x: number, y: number, z: number): number
	return x + WIDTH * (z + LENGTH * y)
end

local function columnDepth(x: number, z: number): number
	if x < 0 or x >= WIDTH or z < 0 or z >= LENGTH then
		return 0
	end
	return depths[x + WIDTH * z]
end

local function box(name: string, x0, x1, y0, y1, z0, z1, color: Color3, material: Enum.Material, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
	part.CFrame = pitFrame * CFrame.new((x0 + x1) / 2 - WIDTH / 2, (y0 + y1) / 2, (z0 + z1) / 2 - LENGTH / 2)
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Vzhled hlíny po dvou kostkách hloubky: ornice, hnědá hlína, písčitá vrstva, jílovitý písek.
local DIRT_LAYERS = {
	{ color = Color3.fromRGB(190, 138, 94), material = Enum.Material.Ground },
	{ color = Color3.fromRGB(224, 170, 120), material = Enum.Material.Ground },
	{ color = Color3.fromRGB(206, 152, 94), material = Enum.Material.Sand },
	{ color = Color3.fromRGB(216, 158, 104), material = Enum.Material.Sandstone },
}

-- Povrch je louka: stejný materiál jako okolní Terrain a barva, se kterou ve hře vypadá stejně, aby staveniště splynulo s přírodou.
local SURFACE = { color = Color3.fromRGB(80, 128, 58), material = Enum.Material.LeafyGrass }

-- Pro každou masku nejmenší počet hranolků, které ji vyplní (v polovinách kostky: od, do).
local BOXES: { [number]: { { number } } } = {}
do
	local shapes = {}
	for _, size in { { 2, 2, 2 }, { 2, 1, 2 }, { 2, 2, 1 }, { 1, 2, 2 }, { 2, 1, 1 }, { 1, 1, 2 }, { 1, 2, 1 }, { 1, 1, 1 } } do
		for x = 0, 2 - size[1] do
			for y = 0, 2 - size[2] do
				for z = 0, 2 - size[3] do
					local mask = 0
					for i = x, x + size[1] - 1 do
						for j = y, y + size[2] - 1 do
							for k = z, z + size[3] - 1 do
								mask += 2 ^ (i + 2 * j + 4 * k)
							end
						end
					end
					table.insert(shapes, { mask, x, y, z, x + size[1], y + size[2], z + size[3] })
				end
			end
		end
	end
	for mask = 0, 255 do
		local rest, list = mask, {}
		for _, shape in shapes do
			if bit32.band(rest, shape[1]) == shape[1] then
				rest -= shape[1]
				table.insert(list, shape)
			end
		end
		BOXES[mask] = list
	end
end

local function hideCell(key: number)
	if parts[key] then
		for _, part in parts[key] do
			part:Destroy()
		end
		parts[key] = nil
	end
end

local function showCell(x: number, y: number, z: number)
	if y < 0 or y >= columnDepth(x, z) then
		return
	end
	local key = keyOf(x, y, z)
	if not solid[key] or parts[key] then
		return
	end
	-- Hranice vrstev se vlní, aby stěna výkopu neměla rovné pruhy.
	local wave = y + 1.8 * math.noise(x * 0.17 + 0.3, z * 0.17 + 0.6)
	-- Nevykopaný povrch vypadá stejně jako plac okolo, začátkem kopání se nic nepřebarví.
	local layer = if y == 0 then SURFACE else DIRT_LAYERS[math.clamp(math.floor(wave / 2) + 1, 1, #DIRT_LAYERS)]
	local isRock = solid[key] == ROCK
	local shade = shades[key] or if y == 0 then 1 else 0.93 + 0.14 * math.noise(x * 0.37, y * 0.61, z * 0.37) + math.random() * 0.08
	shades[key] = shade
	local base = if isRock then ROCK_COLOR else layer.color
	local color = Color3.new(math.min(1, base.R * shade), math.min(1, base.G * shade), math.min(1, base.B * shade))
	-- Materiál Rock měl moc silnou kresbu a rušil při kopání, Slate je klidnější.
	local material = if isRock then Enum.Material.Slate else layer.material
	if isRock and rockDamage[key] then
		color, material = color:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Cobblestone -- naťuknutý kámen
	end
	local name = if isRock then "Rock" elseif stairs[x + WIDTH * z] then "Stair" else "Cell" -- podle jména to pozná klient
	local list = {}
	for _, b in BOXES[bits[key] or 255] do
		local part = box(name, x + b[2] / 2, x + b[5] / 2, -y - b[6] / 2, -y - b[3] / 2, z + b[4] / 2, z + b[7] / 2, color, material, cellsFolder)
		part.CanTouch = false
		table.insert(list, part)
	end
	parts[key] = list
end

local function removeCell(key: number)
	if solid[key] == ROCK then
		rocksLeft -= 1
	end
	solid[key] = nil
	ores[key] = nil
	bits[key] = nil
	hideCell(key)
end

local NEIGHBORS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

-- Je na místě osminky zem? Vrátí i klíč kostky a bit, když jde o kostku (ne o stěnu nebo dno).
local function eighthAt(ex: number, ey: number, ez: number): (boolean, number?, number)
	if ey < 0 then
		return false, nil, 0
	end
	local x, y, z = ex // 2, ey // 2, ez // 2
	if y >= columnDepth(x, z) then
		return true, nil, 0
	end
	local key = keyOf(x, y, z)
	local bit = 2 ^ (ex % 2 + 2 * (ey % 2) + 4 * (ez % 2))
	return solid[key] ~= nil and bit32.btest(bits[key] or 255, bit), key, bit
end

-- Co je v kostce za minerál.
local function mineralOf(key: number): string
	return if solid[key] == ROCK then ores[key] or "kamen" else "hlina"
end

-- Vrátí, kolik kostek se vykopalo (i na osminy), jejich cenu, jestli se tlouklo krumpáčem a kolik čeho to bylo.
-- Krumpáč bere jen kámen, lopata jen hlínu. hits = kolik úderů má jedno klepnutí krumpáčem.
local function carve(worldCenter: Vector3, radius: number, hasPick: boolean, hits: number?): (number, number, boolean, { [string]: number })
	local center = pitFrame:PointToObjectSpace(worldCenter)
	local cx, cy, cz = center.X + WIDTH / 2, -center.Y, center.Z + LENGTH / 2
	local target = if hasPick then ROCK else DIRT
	local sum, value = 0, 0
	local found: { [string]: number } = {}
	local changed: { [number]: { number } } = {}
	local removed: { { number } } = {} -- odebrané osminky

	local function take(key: number, x: number, y: number, z: number, mask: number)
		local id = mineralOf(key)
		local amount = 0
		for bit = 0, 7 do
			if bit32.btest(mask, 2 ^ bit) then
				amount += 0.125
				table.insert(removed, { 2 * x + bit % 2, 2 * y + bit // 2 % 2, 2 * z + bit // 4 })
			end
		end
		sum += amount
		value += amount * Mineraly.LIST[id].value
		found[id] = (found[id] or 0) + amount
		local rest = bit32.band(bits[key] or 255, bit32.bnot(mask))
		if rest == 0 then
			removeCell(key)
		else
			bits[key] = rest
		end
		changed[key] = { x, y, z }
	end

	for x = math.floor(cx - radius), math.floor(cx + radius) do
		for y = math.floor(cy - radius), math.floor(cy + radius) do
			for z = math.floor(cz - radius), math.floor(cz + radius) do
				if y < 0 or y >= columnDepth(x, z) or (stairs[x + WIDTH * z] == true) ~= (digStage == "Stairs") then
					continue
				end
				local key = keyOf(x, y, z)
				if solid[key] ~= target or (hasPick and not parts[key]) then
					continue
				end
				local mask = 0
				for bit = 0, 7 do
					local dx, dy, dz = x + 0.25 + bit % 2 / 2 - cx, y + 0.25 + bit // 2 % 2 / 2 - cy, z + 0.25 + bit // 4 / 2 - cz
					if dx * dx + dy * dy + dz * dz <= radius * radius then
						mask += 2 ^ bit
					end
				end
				mask = bit32.band(mask, bits[key] or 255)
				if mask == 0 then
					continue
				end
				if hasPick then
					rockDamage[key] = (rockDamage[key] or 0) + (hits or 1)
					if rockDamage[key] < ROCK_HITS then
						changed[key] = { x, y, z } -- jen se naťukne a překreslí
						continue
					end
				end
				take(key, x, y, z, mask)
			end
		end
	end

	-- Co se skoro ničeho nedrží, to spadne: osamocená osminka i tenká špička hlíny. Díra je pak hladší.
	local index = 1
	while index <= #removed do
		local at = removed[index]
		index += 1
		for _, n in NEIGHBORS do
			local ex, ey, ez = at[1] + n[1], at[2] + n[2], at[3] + n[3]
			local filled, key, bit = eighthAt(ex, ey, ez)
			if filled and key then
				local x, z = ex // 2, ez // 2
				local isHere = (stairs[x + WIDTH * z] == true) == (digStage == "Stairs")
				local need = if solid[key] == DIRT and isHere then 2 else 1
				local holds = 0
				for _, m in NEIGHBORS do
					if eighthAt(ex + m[1], ey + m[2], ez + m[3]) then
						holds += 1
						if holds >= need then
							break
						end
					end
				end
				if holds < need then
					take(key, x, ey // 2, z, bit)
				end
			end
		end
	end

	for key, cell in changed do
		hideCell(key)
		showCell(cell[1], cell[2], cell[3])
	end
	for _, cell in changed do
		for _, n in NEIGHBORS do
			showCell(cell[1] + n[1], cell[2] + n[2], cell[3] + n[3])
		end
	end
	return sum, value, hasPick, found
end

-- Země -------------------------------------------------------------------------------
local function clearCells()
	cellsFolder:ClearAllChildren()
	table.clear(solid)
	table.clear(ores)
	table.clear(parts)
	table.clear(rockDamage)
	table.clear(bits)
	table.clear(shades)
	total, remaining = 0, 0
end

local function fillGround(x0: number, x1: number, z0: number, z1: number, depth: number, isStairs: boolean)
	if depth >= DEPTH then
		return
	elseif depth > 0 then
		-- Schody jsou ze stejné hlíny, ze které je hráči vytesají, dno jámy je skála.
		box("Step", x0, x1, -DEPTH, -depth, z0, z1, if isStairs then DEEP_COLOR else WALL_COLOR, if isStairs then Enum.Material.Sand else Enum.Material.Concrete, shapeFolder)
	else
		box("Sand", x0, x1, -DEPTH, -3, z0, z1, WALL_COLOR, Enum.Material.Concrete, shapeFolder)
		box("Dirt", x0, x1, -3, -1, z0, z1, WALL_TOP_COLOR, Enum.Material.Concrete, shapeFolder)
		box("Top", x0, x1, -1, 0.04, z0, z1, SURFACE.color, SURFACE.material, shapeFolder)
	end
end

-- Postaví pevnou zem podle tvaru jámy. Sloupce se stejnou hloubkou spojí do velkých dílů.
local function shapeGround(id: string?)
	shapeFolder:ClearAllChildren()
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			depths[x + WIDTH * z] = Stavby.depthAt(id, x, z)
			stairs[x + WIDTH * z] = Stavby.isStairs(id, x, z)
		end
	end
	local used = {}
	local function free(x: number, z: number, depth: number): boolean
		return x < WIDTH and z < LENGTH and not used[x + WIDTH * z] and depths[x + WIDTH * z] == depth
	end
	for z = 0, LENGTH - 1 do
		for x = 0, WIDTH - 1 do
			if not used[x + WIDTH * z] then
				local depth = depths[x + WIDTH * z]
				local x1, z1 = x + 1, z + 1
				while free(x1, z, depth) do
					x1 += 1
				end
				local grow = true
				while grow do
					for i = x, x1 - 1 do
						if not free(i, z1, depth) then
							grow = false
							break
						end
					end
					if grow then
						z1 += 1
					end
				end
				for i = x, x1 - 1 do
					for j = z, z1 - 1 do
						used[i + WIDTH * j] = true
					end
				end
				fillGround(x, x1, z, z1, depth, stairs[x + WIDTH * z])
			end
		end
	end
end

-- Stavby z plánků: po vykopání se stěny jámy dorovnají přesně podle stavby.
local function exactGround(id: string)
	shapeFolder:ClearAllChildren()
	for _, r in Stavby.groundRects(id) do
		fillGround(r[1] + WIDTH / 2, r[3] + WIDTH / 2, r[2] + LENGTH / 2, r[4] + LENGTH / 2, r[5], false)
	end
end

local function fillCells()
	local seed = math.random() * 500
	local luck = 0 -- uzly na rudu platí pro celou partu, počítá se nejlepší hráč
	for _, player in Players:GetPlayers() do
		luck = math.max(luck, Vylepseni.value(player, "ruda_sance") - 1)
	end
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			for y = 0, columnDepth(x, z) - 1 do
				-- Kameny jsou ve shlucích pod povrchem, ve schodech žádné nejsou.
				local isRock = y >= 1 and not stairs[x + WIDTH * z] and math.noise(x * 0.27 + seed, y * 0.4, z * 0.27) > 0.34
				solid[keyOf(x, y, z)] = if isRock then ROCK else DIRT
				local ore = if isRock then Mineraly.roll(y) else nil
				if isRock and not ore and math.random() < luck then
					ore = Mineraly.roll(y)
				end
				ores[keyOf(x, y, z)] = ore
			end
		end
	end
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			showCell(x, 0, z)
		end
	end
end

-- Kolik toho zbývá do konce kroku (kreslí HudClient). Posledních pár kostek se uklidí samo, ty se nepočítají.
local function publishDig()
	local need = math.max(0, math.ceil(remaining - total * (1 - DONE_AT)))
	local rocks = if digStage == "Pit" then math.clamp(rocksLeft, 0, need) else 0
	site:SetAttribute("RocksLeft", rocks)
	site:SetAttribute("DirtLeft", need - rocks)
end

-- Jedna část kopání: hráči kopou, dokud skoro nic nezbývá, a zbytek se uklidí sám.
local function digPart(stage: string, step: number, name: string)
	digStage = stage
	total = 0
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			if (stairs[x + WIDTH * z] == true) == (stage == "Stairs") then
				total += columnDepth(x, z)
			end
		end
	end
	remaining = total
	rocksLeft = 0
	for _, kind in solid do
		if kind == ROCK then
			rocksLeft += 1
		end
	end
	site:SetAttribute("DigStage", stage)
	setStep(step, name)
	while total > 0 and 1 - remaining / total < DONE_AT do
		publishDig()
		task.wait(0.1)
	end
end

-- Zbylé kostky schodů zmizí a pod nimi je vidět hotový tvar.
local function finishStairs()
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			if stairs[x + WIDTH * z] then
				for y = 0, columnDepth(x, z) - 1 do
					removeCell(keyOf(x, y, z))
				end
				for y = 0, DEPTH - 1 do
					for _, n in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						if y < columnDepth(x, z) then
							showCell(x + n[1], y, z + n[2])
						end
					end
				end
			end
		end
	end
end

-- Modrý tvar schodů, který je vidět i skrz hlínu, aby hráči věděli, co mají vytesat.
local function showStairShape()
	local steps: { [number]: { number } } = {}
	for x = 0, WIDTH - 1 do
		for z = 0, LENGTH - 1 do
			if stairs[x + WIDTH * z] then
				local s = steps[columnDepth(x, z)] or { x, x + 1, z, z + 1 }
				steps[columnDepth(x, z)] = { math.min(s[1], x), math.max(s[2], x + 1), math.min(s[3], z), math.max(s[4], z + 1) }
			end
		end
	end
	for depth, s in steps do
		local slab = box("TvarSchodu", s[1], s[2], -depth, -depth + 0.06, s[3], s[4], GHOST_COLOR, Enum.Material.SmoothPlastic, markFolder)
		slab.CanCollide, slab.CanQuery, slab.CanTouch, slab.CastShadow = false, false, false, false
		slab.Transparency = 0.5
		local outline = Instance.new("Highlight")
		outline.FillColor, outline.OutlineColor = GHOST_COLOR, GHOST_COLOR
		outline.FillTransparency = 0.75
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		outline.Parent = slab
	end
end

-- Bílé čáry na zemi přesně podle tvaru výkopu (i když je do L, s ostrovem nebo z víc částí). Kreslí je BatohClient.
local LINE = 0.26
local function drawLines(id: string)
	local r = Stavby.LIST[id].rect
	local cx, cz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local function isPit(x: number, z: number): boolean
		return x >= 0 and x < WIDTH and z >= 0 and z < LENGTH and Stavby.depthAt(id, x, z) > 0
	end
	local function line(x0: number, x1: number, z0: number, z1: number)
		local part = box("Cara", x0, x1, 0.03, 0.12, z0, z1, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil :: any)
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part:SetAttribute("Zpozdeni", (math.atan2((z0 + z1) / 2 - cz, (x0 + x1) / 2 - cx) / math.pi + 1) * 0.55) -- jde se dokola
		part.Parent = markFolder
	end
	-- Čára leží vždycky na pevné zemi těsně u hrany, takže při kopání nezůstane viset ve vzduchu.
	for z = 0, LENGTH do
		local from, side = 0, 0
		for x = 0, WIDTH do
			local here, before = isPit(x, z), isPit(x, z - 1)
			local now = if here == before then 0 elseif here then -1 else 1
			if now ~= side then
				if side ~= 0 then
					local outside = if side == -1 then z - 1 else z
					local z0 = if side == -1 then z - LINE else z
					line(from - (if isPit(from - 1, outside) then 0 else LINE), x + (if isPit(x, outside) then 0 else LINE), z0, z0 + LINE)
				end
				from, side = x, now
			end
		end
	end
	for x = 0, WIDTH do
		local from, side = 0, 0
		for z = 0, LENGTH do
			local here, before = isPit(x, z), isPit(x - 1, z)
			local now = if here == before then 0 elseif here then -1 else 1
			if now ~= side then
				if side ~= 0 then
					local x0 = if side == -1 then x - LINE else x
					line(x0, x0 + LINE, from, z)
				end
				from, side = z, now
			end
		end
	end
end

-- Kolíky splnily svoje, zajedou do země a zůstanou jen čáry.
local function sinkStakes()
	for _, stake in markFolder:GetChildren() do
		if stake.Name ~= "Cara" and stake:IsA("BasePart") then
			for _, part in { stake, table.unpack(stake:GetDescendants()) } do
				if part:IsA("BasePart") then
					game:GetService("TweenService"):Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = part.CFrame - Vector3.new(0, 4, 0) }):Play()
				end
			end
			task.delay(0.6, stake.Destroy, stake)
		end
	end
end

-- Hráči ------------------------------------------------------------------------------
-- Kdo je na svém ostrově (atribut NaZakladne), toho kolo stavby nepřesouvá, nečeká se na něj a nebere mu nástroje.
local function inRound(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("NaZakladne") then
			table.insert(list, player)
		end
	end
	return list
end

-- Kdo zrovna nestaví (čeká v lobby, odešel, teprve se připojil), toho kolo nechá být. Klient to pozná podle atributu VLobby.
local leftShow: { [Player]: boolean } = {}
local function setLeft(player: Player, left: boolean)
	leftShow[player] = if left then true else nil
	player:SetAttribute("VLobby", if left then true else nil)
end

local function atSite(): { Player }
	local list = {}
	for _, player in inRound() do
		if not leftShow[player] then
			table.insert(list, player)
		end
	end
	return list
end

local function teleport(player: Player, target: CFrame)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)
	local character = player.Character
	if character and character.Parent then
		character:PivotTo(target)
	end
end

local function lobbyPlace(): CFrame
	return lobbySpawn.CFrame * CFrame.new(math.random(-5, 5), 4, math.random(-5, 5))
end

local function sitePlace(): CFrame
	return pitFrame * CFrame.new(math.random(-10, 10), 4, LENGTH / 2 + 8)
end

local function moveEveryone(place: () -> CFrame)
	for _, player in atSite() do
		task.spawn(teleport, player, place())
	end
end

-- Vytáhne hráče z jámy, aby je hlína nebo stavba nezasypala.
local function liftPlayers()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local position = root and pitFrame:PointToObjectSpace(root.Position)
		if position and position.Y < 1.5 and math.abs(position.X) < WIDTH / 2 + 1 and math.abs(position.Z) < LENGTH / 2 + 1 then
			character:PivotTo(pitFrame * CFrame.new(position.X, 4, position.Z) * (pitFrame.Rotation:Inverse() * root.CFrame.Rotation))
		end
	end
end

-- Nošení materiálu -------------------------------------------------------------------
-- Kolik dílků materiálu uneseš v rukou / uveze kolečko.
local function capacity(owner: Player, upgrade: string, material: string): number
	return Vylepseni.value(owner, upgrade) * (Stavby.MATERIALS[material].bulk or 1)
end

local touchPiles: () -> () -- přepočítá hromady, když se materiál někam přesune

local function setCarry(player: Player, material: string?, count: number)
	touchPiles()
	if count <= 0 then
		material = nil
	end
	player:SetAttribute("Carry", material)
	player:SetAttribute("CarryCount", if material then count else 0)
	if material then
		player:SetAttribute("Tool", nil) -- kdo něco nese, má plné ruce
	end

	local character = player.Character
	-- Když se jen změní počet a hromádka v rukou vypadá stejně, stačí přepsat nápis.
	local held = character and character:FindFirstChild("Naklad")
	local shown = math.min(count, CARRY_SHOWN)
	if material and held and held:GetAttribute("Material") == material and held:GetAttribute("Kusu") >= shown then
		for _, part in held:GetChildren() do
			if (part:GetAttribute("Poradi") or 0) > shown then
				part:Destroy() -- co položil, to z hromádky ubude
			end
		end
		held:SetAttribute("Kusu", shown)
		local sign = held:FindFirstChild("CoNese", true)
		if sign then
			sign.Text.Text = `{Stavby.MATERIALS[material].name} {count}×`
		end
		return
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character then
		for _, old in character:GetDescendants() do
			if old.Name == "Naklad" or old.Name == "NakladRuka" then
				old:Destroy()
			end
		end
	end
	if not material or not root then
		return
	end
	local def = Stavby.MATERIALS[material]
	local scale, places, pile = Kousky.pile(def.size, shown, Vector3.new(3.4, 1.5, 1.7))
	local size = def.size * scale
	local load = Instance.new("Model")
	load.Name = "Naklad"
	load:SetAttribute("Material", material)
	load:SetAttribute("Kusu", shown)
	local bottom: BasePart? = nil
	for i = 1, shown do
		local part = Instance.new("Part")
		part.Size = size
		part.Color = def.color
		part.Material = def.material
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part:SetAttribute("Poradi", i)
		part.CFrame = root.CFrame * CFrame.new(0, -0.45, -1.2 - pile.Z / 2) * places[i]
		bottom = bottom or part
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		Kousky.dress(part, material)
		part.Parent = load
	end
	load.Parent = character

	-- Ostatní hráči vidí ruce, které náklad drží, a nápis, co hráč nese.
	local reach = math.min(pile.X / 2, 0.9)
	for side, name in { [-1] = "Left", [1] = "Right" } do
		local hand, arm = character:FindFirstChild(name .. "Hand"), character:FindFirstChild(name .. "UpperArm")
		if hand and arm and humanoid then
			local target = Instance.new("Attachment")
			target.Name = "NakladRuka"
			target.CFrame = CFrame.new(side * reach, -0.55, -1.2 - pile.Z / 2)
			target.Parent = root
			local control = Instance.new("IKControl")
			control.Name = "NakladRuka"
			control.Type = Enum.IKControlType.Position
			control.EndEffector = hand
			control.ChainRoot = arm
			control.Target = target
			control.Parent = humanoid
		end
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "CoNese"
	sign.Size = UDim2.fromScale(4, 0.9)
	sign.StudsOffsetWorldSpace = Vector3.new(0, pile.Y + 0.7, 0)
	sign.MaxDistance = 70
	sign.PlayerToHideFrom = player
	sign.Parent = bottom
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	text.Name = "Text"
	text.Text = `{def.name} {count}×`
	text.Parent = sign
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.6
	stroke.Parent = text
end

local function countActive(material: string): number
	local count = 0
	for _, piece in activePieces do
		if piece.material == material and not piece.waits then -- co na něco čeká, to ještě položit nejde
			count += 1
		end
	end
	return count
end

local pileOf: { [string]: Model } = {}
local leftOf: { [string]: number } = {}
local startOf: { [string]: number } = {}
local refreshCarts: () -> ()

-- Kolik materiálu mají hráči v rukou, v kolečkách a na stolech (doplní se níž, až budou stoly).
local inUse: (material: string) -> number

-- Na hromadě leží přesně to, co na stavbě ještě chybí a co si nikdo neodnesl.
-- Počítá se to vždycky znovu, takže co hráč odloží nebo s čím odejde, to se samo vrátí.
local function pileStock(material: string): number
	return math.max(0, (leftOf[material] or 0) - inUse(material))
end

local function showStock(material: string)
	local pile = pileOf[material]
	if not pile then
		return
	end
	local needed = if pileStock(material) > 0 then countActive(material) else 0
	local items = pile.Items:GetChildren()
	local shown = math.ceil(#items * pileStock(material) / startOf[material])
	for _, item in items do
		Kousky.setVisible(item, item:GetAttribute("Index") <= shown)
	end
	local label = pile.Paleta.Popis.Text
	label.Text = `{Stavby.MATERIALS[Stavby.rawOf(material)].name}\n{pileStock(material)} left`
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextTransparency = if needed > 0 then 0 else 0.5
	pile.Paleta.Popis.Enabled = leftOf[material] > 0
	pile.Paleta.Prompt.Enabled = needed > 0
	pile:SetAttribute("Needed", needed > 0)
end

local function updatePile(material: string)
	showStock(material)
	refreshCarts()
end

local touching = false
touchPiles = function()
	if not touching then
		touching = true
		task.delay(0.1, function()
			touching = false
			for material in pileOf do
				showStock(material)
			end
		end)
	end
end

-- Kolečko -----------------------------------------------------------------------------
-- Každý majitel má jedno. Tlačit ho a brát z něj může kdokoli.
type Cart = { owner: Player, model: Model, root: BasePart, load: Folder, take: ProximityPrompt, push: ProximityPrompt, material: string?, count: number, pusher: Player?, weld: Weld?, drop: Tween? }
local carts: { [Player]: Cart } = {}

local function pushedCart(player: Player): Cart?
	for _, cart in carts do
		if cart.pusher == player then
			return cart
		end
	end
	return nil
end

local function cartPart(cart: Cart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cart.root.CFrame * offset
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = cart.root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
	return part
end

local function refreshCart(cart: Cart)
	touchPiles()
	local material = cart.material
	if material then
		cart.count = math.min(cart.count, leftOf[Stavby.madeOf(material)] or 0)
	end
	if not material or cart.count <= 0 then
		cart.material, cart.count, material = nil, 0, nil
	end
	cart.model:SetAttribute("Veze", if material then Stavby.madeOf(material) else nil) -- KopaniClient podle toho ukáže obrysy
	cart.load:ClearAllChildren()
	if material then
		local def = Stavby.MATERIALS[material]
		local shown = math.min(cart.count, 24)
		local scale, places = Kousky.pile(def.size, if shown <= 4 then 4 elseif shown <= 12 then 12 else 24, Vector3.new(2.9, 1.3, 2.2))
		for i = 1, shown do
			local offset = CFrame.new(0, 0.12, 0) * CFrame.Angles(0, math.pi / 2, 0) * places[i]
			Kousky.dress(cartPart(cart, def.size * scale, offset, def.color, def.material, cart.load), material)
		end
	end
	local text = if material then `{Stavby.MATERIALS[material].name} {cart.count}×` else "Empty wheelbarrow"
	cart.take.ObjectText = text
	cart.push.ObjectText = text
	cart.push.Enabled = cart.pusher == nil
	cart.take.Enabled = cart.pusher == nil and material ~= nil and countActive(Stavby.madeOf(material)) > 0
end

refreshCarts = function()
	for _, cart in carts do
		refreshCart(cart)
	end
end

-- Ruce na rukojetích vidí i ostatní hráči. Úchopy (Uchop1, Uchop-1) jsou body na kolečku.
local function clearGrip(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		for _, old in humanoid:GetChildren() do
			if old.Name == "KoleckoRuka" then
				old:Destroy()
			end
		end
	end
end
local function addGrip(character: Model, humanoid: Humanoid, cart: Cart)
	for side, name in { [-1] = "Left", [1] = "Right" } do
		local hand, arm = character:FindFirstChild(name .. "Hand"), character:FindFirstChild(name .. "UpperArm")
		if hand and arm then
			local control = Instance.new("IKControl")
			control.Name = "KoleckoRuka"
			control.Type = Enum.IKControlType.Position
			control.EndEffector = hand
			control.ChainRoot = arm
			control.Target = cart.root:FindFirstChild("Uchop" .. side)
			control.SmoothTime = 0
			control.Priority = 5
			control.Parent = humanoid
		end
	end
end

local function putDown(cart: Cart?)
	if not cart or not cart.pusher then
		return
	end
	cart.pusher:SetAttribute("Pushing", nil)
	clearGrip(cart.pusher)
	cart.pusher = nil
	if cart.weld then
		cart.weld:Destroy()
		cart.weld = nil
	end
	if not cart.root.Parent then
		return
	end
	local pivot = cart.model:GetPivot()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { cartFolder, ghostFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignored
	local hit = workspace:Raycast(pivot.Position + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), params)
	local _, yaw = pivot:ToOrientation()
	local y = if hit then hit.Position.Y else pivot.Position.Y
	cart.root.Anchored = true
	local rest = CFrame.new(pivot.Position.X, y, pivot.Position.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 1.35, 0)
	cart.drop = game:GetService("TweenService"):Create(cart.root, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = rest })
	cart.drop:Play()
	refreshCart(cart)
end

-- Kolečko je pevná věc: naráží do zdí i do hráčů. Drží se kousek před tělem a opřené je o přední kolo.
local HOLD_DISTANCE = 4.8
local AXLE = CFrame.new(0, 0.75, -2.2)
local HOLD = CFrame.new(0, 0, -HOLD_DISTANCE) * AXLE * CFrame.Angles(math.rad(-6), 0, 0) * AXLE:Inverse() * CFrame.new(0, 1.35, 0)

local function hasRoom(cart: Cart, character: Model, at: CFrame): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { cart.model, character, ghostFolder }
	params.RespectCanCollide = true
	return #workspace:GetPartBoundsInBox(at * CFrame.new(0, 0.7, -0.05), Vector3.new(2.8, 0.9, 3.6), params) == 0
end

local function startPush(player: Player, cart: Cart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if cart.pusher or pushedCart(player) or not root or not humanoid or humanoid.Health <= 0 or site:GetAttribute("Phase") ~= "Build" then
		return
	end
	setCarry(player, nil, 0)
	player:SetAttribute("Tool", nil)
	local feet = humanoid.HipHeight + root.Size.Y / 2
	local hold = CFrame.new(0, -feet, 0) * HOLD
	-- Kam se kolečko před hráče nevejde, tam se hráč natočí ke kolečku, a když ani to nejde, stoupne si za něj.
	local body = root.CFrame
	if not hasRoom(cart, character, body * hold) then
		local toCart = (cart.root.Position - body.Position) * Vector3.new(1, 0, 1)
		if toCart.Magnitude > 0.5 then
			body = CFrame.lookAlong(body.Position, toCart.Unit)
		end
		if not hasRoom(cart, character, body * hold) then
			local ground = cart.root.CFrame * CFrame.new(0, -1.35, HOLD_DISTANCE)
			body = ground + Vector3.new(0, feet + 0.1, 0)
		end
		character:PivotTo(body * root.CFrame:ToObjectSpace(character:GetPivot()))
	end
	if cart.drop then
		cart.drop:Cancel()
		cart.drop = nil
	end
	local weld = Instance.new("Weld")
	weld.Name = "Drzeni"
	weld.C0 = hold
	weld:SetAttribute("Od", body:ToObjectSpace(cart.root.CFrame)) -- odkud kolečko do rukou plynule dojede (BatohClient)
	weld:SetAttribute("Nohy", feet)
	cart.root.Anchored = false
	weld.Part0, weld.Part1 = root, cart.root
	weld.Parent = cart.root
	cart.weld = weld
	cart.pusher = player
	addGrip(character, humanoid, cart)
	player:SetAttribute("Pushing", true)
	refreshCart(cart)
end

local function takeFrom(player: Player, cart: Cart)
	local material = cart.material
	if not material or cart.pusher or pushedCart(player) then
		return
	end
	local has = if player:GetAttribute("Carry") == material then player:GetAttribute("CarryCount") else 0
	local wanted = math.min(capacity(player, "ruce", material), countActive(Stavby.madeOf(material))) - has
	local amount = math.min(wanted, cart.count)
	if amount > 0 then
		cart.count -= amount
		setCarry(player, material, has + amount)
		refreshCart(cart)
	end
end

-- Pracovní stoly ------------------------------------------------------------------------
-- Surový materiál se položí na stůl, správným nástrojem se opracuje a pak se odnese hotový.
local BENCH_MAX = 96
local WORK_REACH = 12
type Bench = { model: Model, top: BasePart, load: Folder, label: TextLabel, material: string?, count: number, hits: number }
local benches: { Bench } = {}

inUse = function(material: string): number
	local sum = 0
	for _, player in Players:GetPlayers() do
		local carry = player:GetAttribute("Carry")
		if carry and Stavby.madeOf(carry) == material then
			sum += player:GetAttribute("CarryCount") or 0
		end
	end
	for _, cart in carts do
		if cart.material and Stavby.madeOf(cart.material) == material then
			sum += cart.count
		end
	end
	for _, bench in benches do
		if bench.material and Stavby.madeOf(bench.material) == material then
			sum += bench.count
		end
	end
	return sum
end

local function hitsNeeded(bench: Bench): number
	return 3 + math.ceil(bench.count / 4)
end

local function refreshBench(bench: Bench)
	touchPiles()
	if bench.count <= 0 then
		bench.material, bench.count, bench.hits = nil, 0, 0
	end
	local material = bench.material
	bench.model:SetAttribute("Material", material)
	bench.model:SetAttribute("Hits", math.floor(bench.hits))
	bench.model:SetAttribute("Need", hitsNeeded(bench))
	-- Hromádka se překládá, jen když se změní (ne při každém úderu).
	local shown = math.min(bench.count, 24)
	local look = if material then `{material} {shown}` else ""
	local changed = bench.model:GetAttribute("Hromadka") ~= look
	bench.model:SetAttribute("Hromadka", look)
	if changed then
		bench.load:ClearAllChildren()
	end
	if not material then
		bench.label.Text = "WORKBENCH"
		return
	end
	local def = Stavby.MATERIALS[material]
	bench.label.Text = if def.makes then `{def.name} {bench.count}×\n{math.floor(bench.hits)} / {hitsNeeded(bench)}` else `{def.name} {bench.count}×\nREADY`
	if not changed then
		return
	end
	local scale, places = Kousky.pile(def.size, if shown <= 4 then 4 elseif shown <= 12 then 12 else 24, Vector3.new(2.9, 1.7, 5.4))
	for i = 1, shown do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = def.size * scale
		part.Color = def.color
		part.Material = def.material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CFrame = bench.top.CFrame * CFrame.new(0, bench.top.Size.Y / 2, 0) * CFrame.Angles(0, math.pi / 2, 0) * places[i]
		Kousky.dress(part, material)
		part.Parent = bench.load
	end
end

-- Uklidí ze stolů to, co už žádný kus nepotřebuje.
local function clearBenches(keepNeeded: boolean)
	for _, bench in benches do
		if bench.material and not (keepNeeded and countActive(Stavby.madeOf(bench.material)) > 0) then
			bench.count = 0
			refreshBench(bench)
		end
	end
end

local function useBench(player: Player, bench: Bench)
	if site:GetAttribute("Phase") ~= "Build" then
		return
	end
	local cart = pushedCart(player)
	local carry: string? = if cart then cart.material else player:GetAttribute("Carry")
	local has = if cart then cart.count else player:GetAttribute("CarryCount") or 0
	local onBench = bench.material
	if carry and Stavby.MATERIALS[carry].makes then
		-- položit surový materiál
		local amount = math.min(has, BENCH_MAX - bench.count)
		if (onBench and onBench ~= carry) or amount <= 0 then
			return
		end
		bench.material = carry
		bench.count += amount
		if cart then
			cart.count -= amount
		else
			setCarry(player, carry, has - amount)
		end
	elseif onBench and not Stavby.MATERIALS[onBench].makes and (not carry or carry == onBench) then
		-- vzít hotový materiál
		local room = if cart then capacity(cart.owner, "kolecko", onBench) else math.min(capacity(player, "ruce", onBench), countActive(onBench))
		local amount = math.min(room - has, bench.count)
		if amount <= 0 then
			return
		end
		bench.count -= amount
		if cart then
			cart.material = onBench
			cart.count = has + amount
		else
			setCarry(player, onBench, has + amount)
		end
	else
		return
	end
	refreshBench(bench)
	if cart then
		refreshCart(cart)
	end
end

for index, model in workspace:WaitForChild("PracovniStoly"):GetChildren() do
	local top = model:WaitForChild("Deska")
	local bench: Bench = { model = model, top = top, load = model:WaitForChild("Naklad"), label = top:WaitForChild("Popis"):WaitForChild("Text"), count = 0, hits = 0 }
	model:SetAttribute("Index", index)
	benches[index] = bench
	refreshBench(bench)
	top:WaitForChild("Prompt").Triggered:Connect(function(player)
		useBench(player, bench)
	end)
end

-- Nástroje ------------------------------------------------------------------------------
-- Každý hráč má všechny nástroje hned od začátku (atributy Mam_<nástroj>). Žádný stojan už není.
-- Co má v ruce (atribut Tool, nil = volné ruce), vybírá sám KopaniClient podle toho, na co hráč míří.

toolEvent.OnServerEvent:Connect(function(player: Player, id: any)
	if id == nil then
		-- volné ruce: schovat nástroj, odložit materiál i kolečko
		player:SetAttribute("Tool", nil)
		putDown(pushedCart(player))
		if player:GetAttribute("Carry") then
			setCarry(player, nil, 0)
		end
	elseif id == "" then
		player:SetAttribute("Tool", nil) -- jen schovat nástroj, materiál ani kolečko se neodkládá
	elseif typeof(id) == "string" and (Stavby.TOOLS[id] or (id == "kbelik" and site:GetAttribute("Phase") == "Water")) then
		if not player:GetAttribute("Carry") and not player:GetAttribute("Pushing") then
			player:SetAttribute("Tool", id)
		end
	end
end)

local function returnTools()
	for _, player in inRound() do
		player:SetAttribute("Tool", nil)
	end
end

-- Voda v kbelíku je kolečko pod okrajem. Vidět je, jen když má hráč nabráno (atribut Voda).
local function makeTool(id: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Naradi"
	tool.CanBeDropped = false
	tool:SetAttribute("Typ", id)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.3
	handle.Transparency = 1
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	handle.Parent = tool
	for _, part in ReplicatedStorage.Nastroje[id]:GetChildren() do
		local copy = part:Clone()
		copy.CFrame = handle.CFrame * part.CFrame
		copy.Anchored = false
		copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.Massless = false, false, false, true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, copy
		weld.Parent = copy
		copy.Parent = tool
	end
	if id == "kbelik" then
		local surface = Instance.new("Part")
		surface.Name = "Hladina"
		surface.Shape = Enum.PartType.Cylinder
		surface.Size = Vector3.new(0.08, 1.2, 1.2)
		surface.CFrame = handle.CFrame * CFrame.new(0, -0.62, 0) * CFrame.Angles(0, 0, math.rad(90))
		surface.Color, surface.Material = Color3.fromRGB(70, 170, 235), Enum.Material.SmoothPlastic
		surface.Transparency = 1
		surface.CanCollide, surface.CanQuery, surface.CanTouch, surface.Massless = false, false, false, true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, surface
		weld.Parent = surface
		surface.Parent = tool
	end
	return tool
end

task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local backpack = player:FindFirstChild("Backpack")
			if not character or not character.Parent or not humanoid or humanoid.Health <= 0 or not backpack then
				continue
			end
			local phase = site:GetAttribute("Phase")
			local wanted: string? = player:GetAttribute("Tool")
			if leftShow[player] or player:GetAttribute("Carry") or player:GetAttribute("Pushing") or (phase ~= "Build" and phase ~= "Dig" and phase ~= "Water") then
				wanted = nil
			elseif phase == "Dig" and (wanted == "lopata" or wanted == "krumpac") then
				wanted = nil -- při kopání drží Tool Lopata, má v sobě lopatu i krumpáč
			end
			local stray = backpack:FindFirstChild("Naradi")
			if stray then
				stray:Destroy()
			end
			local held = character:FindFirstChild("Naradi")
			if held and held:GetAttribute("Typ") ~= wanted then
				held:Destroy()
				held = nil
			end
			if wanted and not held then
				held = makeTool(wanted)
				held.Parent = character
			end
			local surface = held and held:FindFirstChild("Hladina")
			if surface then
				surface.Transparency = if player:GetAttribute("Voda") then 0.1 else 1
			end
		end
		task.wait(0.15)
	end
end)

local function removeCart(owner: Player)
	local cart = carts[owner]
	if cart then
		if cart.pusher then
			clearGrip(cart.pusher)
			cart.pusher:SetAttribute("Pushing", nil)
		end
		carts[owner] = nil
		cart.model:Destroy()
		touchPiles()
	end
end

-- Postaví majiteli prázdné kolečko vedle hromad. Jen tomu, kdo si ho v lobby koupil (MaKolecko, prodává StromServer).
local function resetCart(owner: Player)
	removeCart(owner)
	if not owner:GetAttribute("MaKolecko") then
		return
	end
	local wood, metal = Color3.fromRGB(176, 116, 62), Color3.fromRGB(142, 152, 166)
	local slot = table.find(Players:GetPlayers(), owner) or 1
	local home = depotSpot.CFrame * CFrame.new(7, depotSpot.Size.Y / 2, -11 + (slot - 1) % 7 * 4) * CFrame.Angles(0, -math.pi / 2, 0)

	local model = Instance.new("Model")
	model.Name = "Kolecko"
	local root = Instance.new("Part")
	root.Name = "Korba"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.Size = Vector3.new(2.5, 0.24, 3.3)
	root.PivotOffset = CFrame.new(0, -1.35, 0)
	root.CFrame = home * CFrame.new(0, 1.35, 0)
	root.Color = wood
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root
	local load = Instance.new("Folder")
	load.Name = "Naklad"
	load.Parent = model

	local function prompt(name: string, text: string, key: Enum.KeyCode, pad: Enum.KeyCode, offset: number): ProximityPrompt
		local new = Instance.new("ProximityPrompt")
		new.Name = name
		new.ActionText = text
		new.KeyboardKeyCode = key
		new.GamepadKeyCode = pad
		new.HoldDuration = 0.15
		new.MaxActivationDistance = 8
		new.RequiresLineOfSight = false
		new.UIOffset = Vector2.new(0, offset)
		new.Parent = root
		return new
	end
	local cart: Cart = {
		owner = owner, model = model, root = root, load = load, count = 0,
		take = prompt("Vzit", "Take", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0),
		push = prompt("Tlacit", "Push", Enum.KeyCode.F, Enum.KeyCode.ButtonL1, 76),
	}
	-- Model z Blenderu, počátek má na zemi. Kola drží Weld, kterým je BatohClient točí.
	for _, template in game:GetService("ServerStorage").KoleckoSablona:GetChildren() do
		local part = template:Clone()
		local offset = CFrame.new(0, -1.35, 0) * template.CFrame
		part.CFrame = root.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Name = if part.Name:sub(1, 4) == "kolo" then "Toceni" else "Drzi"
		weld.Part0, weld.Part1, weld.C0 = root, part, offset
		weld.Parent = part
		part.Parent = model
	end
	-- Pevná těla: korba a přední kolo. Bez tření, aby se kolečko o nic nezaseklo.
	local slick = PhysicalProperties.new(0.01, 0, 0, 100, 1)
	for index, body in { { Vector3.new(3.2, 1.3, 4), CFrame.new(0, 0.6, -0.05) }, { Vector3.new(0.4, 1.1, 1.1), CFrame.new(0, -0.45, -2.3) } } do
		local solid = cartPart(cart, body[1], body[2], wood, Enum.Material.SmoothPlastic, model)
		solid.Name = "Telo"
		solid.Shape = if index == 2 then Enum.PartType.Cylinder else Enum.PartType.Block
		solid.Transparency, solid.CastShadow = 1, false
		solid.CustomPhysicalProperties = slick
		solid.CanCollide = true
	end
	for _, side in { -1, 1 } do
		local handle = Instance.new("Attachment")
		handle.Name = "Uchop" .. side
		handle.CFrame = CFrame.new(side * 1.1, 0.98, 3.35)
		handle.Parent = root
	end
	cart.take.Triggered:Connect(function(player)
		takeFrom(player, cart)
	end)
	cart.push.Triggered:Connect(function(player)
		startPush(player, cart)
	end)
	carts[owner] = cart
	refreshCart(cart)
	model.Parent = cartFolder
end

local function resetCarts()
	for _, player in Players:GetPlayers() do
		resetCart(player)
	end
end

local PILE_SHOWN = 30
local function makePile(material: string, offset: number, side: number)
	local raw = Stavby.rawOf(material)
	local def = Stavby.MATERIALS[raw]
	local base = depotSpot.CFrame * CFrame.new(side, depotSpot.Size.Y / 2, offset)
	local pile = Instance.new("Model")
	pile.Name = material
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = pile

	local function add(name: string, size: Vector3, cframe: CFrame, color: Color3, partMaterial: Enum.Material, parent: Instance): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = base * cframe
		part.Color = color
		part.Material = partMaterial
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = parent
		return part
	end

	local pallet = add("Paleta", Vector3.new(4, 0.4, 3.6), CFrame.new(0, 0.2, 0), Color3.fromRGB(120, 82, 50), Enum.Material.WoodPlanks, pile)
	Kousky.dress(pallet, "paleta")
	-- Leží tu skutečný počet kusů. Jen velké zásoby se kreslí v poměru.
	local shown = math.min(startOf[material], PILE_SHOWN)
	local scale, places = Kousky.pile(def.size, shown, Vector3.new(3.5, 2.4, 3.7))
	for i = 1, shown do
		local item = add("Kus", def.size * scale, CFrame.new(0, 0.4, 0) * CFrame.Angles(0, math.pi / 2, 0) * places[i], def.color, def.material, items)
		item.CanCollide = false
		Kousky.dress(item, raw)
		item:SetAttribute("Index", i)
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "Popis"
	gui.Size = UDim2.fromScale(4, 1.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	gui.MaxDistance = 90
	gui.Parent = pallet
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.6
	stroke.Parent = text

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Take"
	prompt.ObjectText = def.name
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = pallet
	prompt.Triggered:Connect(function(player)
		local cart = pushedCart(player)
		if cart then
			-- Co se naloží, to z hromady ubude. Hotové kusy se za surové nevymění.
			if raw ~= material and cart.material == material then
				return
			end
			local has = if cart.material == raw then cart.count else 0
			local amount = math.min(capacity(cart.owner, "kolecko", raw) - has, pileStock(material))
			if amount > 0 then
				cart.material, cart.count = raw, has + amount
				refreshCart(cart)
			end
			return
		end
		if raw ~= material and player:GetAttribute("Carry") == material then
			return
		end
		local has = if player:GetAttribute("Carry") == raw then player:GetAttribute("CarryCount") or 0 else 0
		local amount = math.min(math.min(capacity(player, "ruce", material), countActive(material)) - has, pileStock(material))
		if amount > 0 then
			setCarry(player, raw, has + amount)
		end
	end)

	pile.Parent = depotFolder
	pileOf[material] = pile
end

-- Přiveze na začátku všechen materiál, který je na tyhle kusy potřeba.
local function stockDepot(pieces: { Stavby.Piece })
	depotFolder:ClearAllChildren()
	table.clear(pileOf)
	table.clear(leftOf)
	table.clear(startOf)
	local order = {}
	for _, piece in pieces do
		if not leftOf[piece.material] then
			leftOf[piece.material] = 0
			table.insert(order, piece.material)
		end
		leftOf[piece.material] += #piece.parts
	end
	for index, material in order do
		startOf[material] = leftOf[material]
		if #order <= 7 then
			makePile(material, (index - (#order + 1) / 2) * 5, 0)
		else
			-- hodně druhů: dvě řady vedle sebe
			local rows = math.ceil(#order / 2)
			makePile(material, ((index - 1) // 2 + 1 - (rows + 1) / 2) * 5.4, if index % 2 == 1 then 1 else -4.6)
		end
		updatePile(material)
	end
	resetCarts()
end

-- Materiálu je přesně na stavbu. Kdo s posledními kusy minutu stojí, ten je vrátí, ať ostatní nečekají.
local IDLE_TIME = 60
local idleSince: { [Player]: { at: number, place: Vector3 } } = {}
local function releaseIdle()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local carry = player:GetAttribute("Carry")
		local cart = pushedCart(player)
		local blocks = cart ~= nil or (carry ~= nil and carry ~= "zebrik" and pileStock(Stavby.madeOf(carry)) == 0)
		local state = idleSince[player]
		if not root or not blocks then
			idleSince[player] = nil
		elseif not state or (state.place - root.Position).Magnitude > 1 then
			idleSince[player] = { at = os.clock(), place = root.Position }
		elseif os.clock() - state.at > IDLE_TIME then
			idleSince[player] = nil
			putDown(cart)
			setCarry(player, nil, 0)
		end
	end
end

-- Hráči nosí a pokládají dílky po jednom, dokud není každá část hotová.
local lastId = 0
local function runPieces(pieces: { Stavby.Piece }, stages: { string }, firstStep: number, target: Folder)
	for stage, stageName in stages do
		local count = 0
		for _, piece in pieces do
			if piece.stage == stage then
				local ghost = Instance.new("Model")
				ghost.Name = "Ghost"
				ghost:SetAttribute("Material", piece.material)
				for _, part in piece.parts do
					part.CFrame = pitFrame * part.CFrame
					for _, mesh in part:GetChildren() do
						if mesh:IsA("BasePart") then
							mesh.CFrame = pitFrame * mesh.CFrame -- model na dílku se posune s ním
						end
					end
					local copy = part:Clone()
					copy:ClearAllChildren()
					copy.CanCollide = false
					copy.CanTouch = false
					copy.CastShadow = false
					copy.Material = Enum.Material.SmoothPlastic
					copy.Color = GHOST_COLOR
					copy.Transparency = 1 -- obrys rozsvítí až KopaniClient tomu, kdo drží správný materiál
					count += 1
					lastId += 1
					copy:SetAttribute("Id", lastId)
					local waits = piece.waits and piece.waits[part]
					if not waits then
						copy.Parent = ghost
					end
					activePieces[lastId] = { material = piece.material, part = part, ghostPart = copy, target = target, home = ghost, waits = waits }
				end
				local outline = Instance.new("Highlight")
				outline.Name = "Obrys"
				outline.FillTransparency = 1
				outline.OutlineColor = GHOST_COLOR
				outline.DepthMode = Enum.HighlightDepthMode.Occluded
				outline.Enabled = false
				outline.Parent = ghost
				ghost.Parent = ghostFolder
			end
		end
		setStep(firstStep + stage - 1, stageName)
		for material in leftOf do
			updatePile(material)
		end
		for _, player in Players:GetPlayers() do
			local carry = player:GetAttribute("Carry")
			if carry and carry ~= "zebrik" and countActive(Stavby.madeOf(carry)) == 0 then
				setCarry(player, nil, 0)
			end
		end
		clearBenches(true)
		while next(activePieces) do
			task.wait(0.1)
			local left = 0
			for _ in activePieces do
				left += 1
			end
			site:SetAttribute("Progress", 1 - left / count)
			releaseIdle()
		end
		task.wait(0.4)
	end
	-- Co zbylo v ruce, když poslední kus položil někdo jiný.
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Carry") ~= "zebrik" then
			setCarry(player, nil, 0)
		end
	end
end

-- Žebříky ---------------------------------------------------------------------------
-- Do jámy žádný žebřík nespadne sám. Hráč si ho vezme ze stojanu, donese a postaví ke stěně jámy.
-- Postavený jde zase zvednout a přenést jinam. Místo počítá Stavby.ladderSpot (stejně server i klient).
local MAX_LADDERS = 6
local LADDER_REACH = 26
local STUCK_TIME = 10
local ladderPrompt = Instance.new("ProximityPrompt")
ladderPrompt.Name = "Prompt"
ladderPrompt.ActionText, ladderPrompt.ObjectText = "Take", "Ladder"
ladderPrompt.HoldDuration, ladderPrompt.MaxActivationDistance = 0.15, 10
ladderPrompt.RequiresLineOfSight = false
ladderPrompt.Enabled = false
ladderPrompt.Parent = workspace:WaitForChild("StojanZebriku"):WaitForChild("Podstavec")

local function needsLadders(): boolean
	local def = Stavby.LIST[site:GetAttribute("Building") or ""]
	local phase = site:GetAttribute("Phase")
	return def ~= nil and (phase == "Dig" or phase == "Build") and ladderPrompt.Enabled
end

local function openLadders(id: string)
	ladderPrompt.Enabled = Stavby.ladderSpot(id, 0, 0, 60) ~= nil
	site:SetAttribute("Zebriky", ladderPrompt.Enabled) -- čte HudClient
end

local function removeLadders()
	ladderPrompt.Enabled = false
	site:SetAttribute("Zebriky", nil)
	ladderFolder:ClearAllChildren()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Carry") == "zebrik" then
			setCarry(player, nil, 0)
		end
	end
end

ladderPrompt.Triggered:Connect(function(player)
	local count = #ladderFolder:GetChildren()
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Carry") == "zebrik" then
			count += 1
		end
	end
	if needsLadders() and count < MAX_LADDERS and not pushedCart(player) and not player:GetAttribute("Carry") then
		setCarry(player, "zebrik", 1)
	end
end)

local function placeLadder(player: Player, root: BasePart, point: Vector3)
	if player:GetAttribute("Carry") ~= "zebrik" or not needsLadders() or point ~= point then
		return
	end
	local at = pitFrame:PointToObjectSpace(point)
	local spot = Stavby.ladderSpot(site:GetAttribute("Building"), at.X, at.Z)
	if not spot then
		return
	end
	local away = (pitFrame:PointToObjectSpace(root.Position) - Vector3.new(spot.x, 0, spot.z)) * Vector3.new(1, 0, 1)
	if away.Magnitude > LADDER_REACH then
		return
	end
	for y = spot.top, spot.top + 2 do
		if solid[keyOf(spot.column.X, y, spot.column.Y)] then
			return -- tady ještě není vykopáno
		end
	end
	local model = Stavby.ladder(spot, pitFrame)
	local truss = model.PrimaryPart :: BasePart
	for _, other in ladderFolder:GetChildren() do
		if other.PrimaryPart and ((other.PrimaryPart.Position - truss.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5 then
			model:Destroy()
			return
		end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Zvednout"
	prompt.ActionText, prompt.ObjectText = "Pick up", "Ladder"
	prompt.HoldDuration, prompt.MaxActivationDistance = 0.5, 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = truss
	prompt.Triggered:Connect(function(who)
		if model.Parent == ladderFolder and not who:GetAttribute("Carry") and not pushedCart(who) then
			model:Destroy()
			setCarry(who, "zebrik", 1)
		end
	end)
	model.Parent = ladderFolder
	setCarry(player, nil, 0)
end

-- Dostane se hráč z jámy ven? Nízký schod vyskočí, na vysokou stěnu potřebuje žebřík.
local function canGetOut(x: number, z: number): boolean
	local climb = {}
	for _, ladder in ladderFolder:GetChildren() do
		local frame = pitFrame:ToObjectSpace(ladder:GetPivot())
		for _, shift in { -0.5, 0.5 } do -- žebřík stojí na rozhraní dvou sloupců
			local at = frame.Position + frame.LookVector * shift
			climb[math.floor(at.X + WIDTH / 2) + WIDTH * math.floor(at.Z + LENGTH / 2)] = true
		end
	end
	local queue, seen = { { x, z } }, { [x + WIDTH * z] = true }
	local index = 1
	while queue[index] do
		local cell = queue[index]
		index += 1
		local here = cell[1] + WIDTH * cell[2]
		if columnDepth(cell[1], cell[2]) == 0 then
			return true
		end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nx, nz = cell[1] + d[1], cell[2] + d[2]
			if nx < 0 or nz < 0 or nx >= WIDTH or nz >= LENGTH then
				return true
			end
			local key = nx + WIDTH * nz
			if not seen[key] and (climb[here] or columnDepth(cell[1], cell[2]) - columnDepth(nx, nz) < Stavby.LADDER_DROP) then
				seen[key] = true
				table.insert(queue, { nx, nz })
			end
		end
	end
	return false
end

-- Pojistka: kdo zůstane dole bez žebříku a nemá jak ven, toho hra po chvilce vytáhne.
task.spawn(function()
	local stuckSince: { [Player]: number } = {}
	while true do
		task.wait(1)
		local def = Stavby.LIST[site:GetAttribute("Building") or ""]
		local phase = site:GetAttribute("Phase")
		local isStuck: { [Player]: boolean } = {}
		if def and def.plan and needsLadders() then
			for _, player in inRound() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local at = root and pitFrame:PointToObjectSpace(root.Position)
				-- při kopání si hráč vykope cestu sám, jen s plným batohem ne
				local helpless = phase == "Build" or (player:GetAttribute("Dirt") or 0) >= Vylepseni.value(player, "batoh")
				if at and helpless and at.Y < -1.5 and not player:GetAttribute("Carry") then
					local x, z = math.floor(at.X + WIDTH / 2), math.floor(at.Z + LENGTH / 2)
					if x >= 0 and z >= 0 and x < WIDTH and z < LENGTH and not canGetOut(x, z) then
						isStuck[player] = true
						stuckSince[player] = stuckSince[player] or os.clock()
						if os.clock() - stuckSince[player] > STUCK_TIME then
							stuckSince[player] = nil
							task.spawn(teleport, player, sitePlace())
						end
					end
				end
			end
		end
		for player in stuckSince do
			if not isStuck[player] then
				stuckSince[player] = nil
			end
		end
	end
end)

local function clearSite()
	removeLadders()
	for _, folder in { markFolder, buildingFolder, ghostFolder, depotFolder } do
		folder:ClearAllChildren()
	end
	table.clear(activePieces)
	table.clear(pileOf)
	clearBenches(false)
	returnTools()
	clearCells()
	workspace.Terrain:FillBlock(pitFrame * CFrame.new(0, -DEPTH / 2, 0), Vector3.new(WIDTH + 12, DEPTH + 8, LENGTH + 12), Enum.Material.Air)
	for _, player in Players:GetPlayers() do
		setCarry(player, nil, 0)
	end
	resetCarts()
end

local function addStat(player: Player, name: string, amount: number)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats[name].Value += amount
	end
end

-- Vodu nosí hráči: u studny (Workspace.Studna) si vezmou kbelík, naberou a vylijí ho do bazénu.
local BUCKETS = { bazen = 8, tajny = 16 } -- pro jednoho hráče, za každého dalšího o polovinu víc
local BUCKET_REACH = 20
local poured = 0 -- kolik kbelíků už je v bazénu
local wellPrompt = workspace:WaitForChild("Studna"):WaitForChild("Kolize"):WaitForChild("Nabrat")

wellPrompt.Triggered:Connect(function(player)
	if site:GetAttribute("Phase") ~= "Water" then
		return
	elseif player:GetAttribute("Tool") ~= "kbelik" then
		player:SetAttribute("Voda", nil)
		player:SetAttribute("Tool", "kbelik")
	elseif not player:GetAttribute("Voda") then
		player:SetAttribute("Voda", true)
		waterEvent:FireAllClients(player, "fill", wellPrompt.Parent.Position)
	end
end)

-- Je bod nad bazénem? U velkého bazénu je uprostřed ostrov, na ten se nelije.
local function overPool(id: string, point: Vector3): boolean
	local offset = pitFrame:PointToObjectSpace(point)
	return Stavby.overPool(id, offset.X, offset.Z)
end

waterEvent.OnServerEvent:Connect(function(player: Player, point: any)
	if typeof(point) ~= "Vector3" or point ~= point or site:GetAttribute("Phase") ~= "Water" then
		return
	elseif player:GetAttribute("Tool") ~= "kbelik" or not player:GetAttribute("Voda") then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or (root.Position - point).Magnitude > BUCKET_REACH then
		return
	elseif not overPool(site:GetAttribute("Building"), point) then
		return
	end
	player:SetAttribute("Voda", nil)
	poured += Vylepseni.value(player, "kbelik") -- větší kbelík platí za víc
	addStat(player, "Money", Vylepseni.PIECE_MONEY)
	waterEvent:FireAllClients(player, "pour", point)
end)

local function fillWater(id: string)
	local def = Stavby.LIST[id]
	if not def.water then
		return
	end
	local r = def.rect
	local full = def.depth + def.water
	poured = 0
	local needed = math.ceil((def.buckets or BUCKETS[id] or 10) * (1 + 0.5 * math.max(0, #atSite() - 1)))
	local level = 0
	while level < 1 do
		task.wait(0.1)
		local goal = math.min(1, poured / needed)
		site:SetAttribute("Progress", goal)
		site:SetAttribute("BucketsLeft", math.max(0, math.ceil(needed - poured)))
		if level >= goal then
			continue
		end
		level = math.min(goal, level + 0.02) -- hladina stoupá plynule
		if def.plan then
			for _, water in def.waters do
				local rise = (water[6] - water[5]) * level
				local middle = CFrame.new((water[1] + water[3]) / 2, water[5] + rise / 2, (water[2] + water[4]) / 2)
				workspace.Terrain:FillBlock(pitFrame * middle, Vector3.new(water[3] - water[1], rise, water[4] - water[2]), Enum.Material.Water)
			end
			continue
		end
		local height = full * level
		local center = CFrame.new((r[1] + r[3]) / 2 - WIDTH / 2, -def.depth + height / 2, (r[2] + r[4]) / 2 - LENGTH / 2)
		workspace.Terrain:FillBlock(pitFrame * center, Vector3.new(r[3] - r[1] + 2, height, r[4] - r[2] + 2), Enum.Material.Water)
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Tool") == "kbelik" then
			player:SetAttribute("Tool", nil)
		end
	end
end

-- Políčka v lobby ------------------------------------------------------------------
-- Workspace.Mistnosti.Pole1..5. Kdo na políčko stoupne první, je hostitel: vybere stavbu a počet lidí (okno VyberClient)
-- a dá START hned, nebo počká na další. Stav je v atributech políčka, na staveniště se vejde jedna parta.
-- Další partu pošle hra na vlastní server, ve Studiu počká, až se staveniště uvolní.
type Room = {
	model: Model,
	floor: BasePart,
	status: TextLabel,
	state: string, -- Empty, Setup, Open, Starting, Queued, Sending, Playing
	members: { Player },
	build: string?,
	max: number,
	startAt: number?,
	queuedAt: number,
}
local ROOM_COLOR = {
	Empty = Color3.fromRGB(255, 206, 84),
	Setup = Color3.fromRGB(64, 150, 220),
	Open = Color3.fromRGB(92, 190, 72),
	Starting = Color3.fromRGB(140, 235, 110),
	Sending = Color3.fromRGB(140, 235, 110),
	Queued = Color3.fromRGB(240, 150, 60),
	Playing = Color3.fromRGB(214, 90, 70),
}
local OWN_SERVER = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 and not RunService:IsStudio() -- server jedné party
local rooms: { Room } = {}
local siteBusy = true
local nextCrew: { id: string, players: { Player } }? = nil

local function setRoom(room: Room, state: string)
	room.state = state
	room.model:SetAttribute("Stav", state)
	for _, name in { "Prstenec", "Prstenec2" } do
		(room.model:FindFirstChild(name) :: BasePart).Color = ROOM_COLOR[state]
	end
end
local function emptyRoom(room: Room)
	room.members, room.build, room.max, room.startAt = {}, nil, ROOM_DEFAULT, nil
	setRoom(room, "Empty")
end
for index = 1, 5 do
	local model = workspace:WaitForChild("Mistnosti"):WaitForChild("Pole" .. index)
	local room: Room = {
		model = model,
		floor = model:WaitForChild("Podlaha"),
		status = model:WaitForChild("Cedule"):WaitForChild("Gui"):WaitForChild("Stav"),
		state = "Empty", members = {}, max = ROOM_DEFAULT, queuedAt = 0,
	}
	rooms[index] = room
	emptyRoom(room)
end

local function crewList(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if not leftShow[player] then
			table.insert(list, player)
		end
	end
	return list
end

-- Než hráč odejde na jiný server, uloží se menu (level, XP), aby si ho tam načetl čerstvé.
local function saveBefore(players: { Player })
	local menu = game:GetService("ServerScriptService"):FindFirstChild("MenuServer")
	local saveNow = menu and menu:FindFirstChild("UlozHned")
	if saveNow then
		for _, player in players do
			pcall(saveNow.Invoke, saveNow, player)
		end
	end
end
local function sendPlayers(players: { Player }, options: TeleportOptions?): boolean
	saveBefore(players)
	for _ = 1, 3 do
		local here = {}
		for _, player in players do
			if player.Parent == Players then
				table.insert(here, player)
			end
		end
		if #here == 0 then
			return true
		end
		local ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, here, options)
		if ok then
			return true
		end
		warn("Přesun party:", problem)
		task.wait(1)
	end
	return false
end
-- Ze serveru jedné party se do lobby odchází zpátky mezi lidi.
local function goPublic(players: { Player })
	if OWN_SERVER and #players > 0 then
		task.spawn(sendPlayers, players)
	end
end
local function sendCrew(room: Room)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData({ crew = { id = room.build, max = room.max, count = #room.members } })
	if sendPlayers(table.clone(room.members), options) then
		task.wait(20)
	end
	-- Kdo tu ještě stojí, tomu se přesun nepovedl. Počká na staveniště tady.
	room.startAt, room.queuedAt = nil, os.clock()
	setRoom(room, "Queued")
end

local function startRoom(room: Room)
	room.startAt = workspace:GetServerTimeNow() + (if #room.members > 1 then START_CREW else START_ALONE)
	setRoom(room, "Starting")
end
local function launchRoom(room: Room)
	if not siteBusy then
		siteBusy = true
		setRoom(room, "Playing")
		for _, player in room.members do
			setLeft(player, false)
			player:SetAttribute("Parta", true) -- kdo odejde, může se vrátit
		end
		nextCrew = { id = room.build :: string, players = table.clone(room.members) }
	elseif RunService:IsStudio() then
		room.startAt, room.queuedAt = nil, os.clock()
		setRoom(room, "Queued")
	else
		setRoom(room, "Sending")
		task.spawn(sendCrew, room)
	end
end

local function roomText(room: Room): string
	local host = room.members[1]
	local name = if room.build then Stavby.LIST[room.build].name else ""
	if room.state == "Empty" then
		return "Step in to start"
	elseif room.state == "Setup" then
		return if host then `{host.DisplayName} is picking` else ""
	elseif room.state == "Starting" then
		return `Starting in {math.max(0, math.ceil((room.startAt or 0) - workspace:GetServerTimeNow()))}`
	elseif room.state == "Queued" then
		return `{name} - next in line`
	elseif room.state == "Sending" then
		return "Off to the site!"
	end
	return `{if room.state == "Playing" then "Building " else ""}{name}  {#room.members}/{room.max}`
end

local function updateRooms()
	for _, player in Players:GetPlayers() do
		local at: number? = nil
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and leftShow[player] and not player:GetAttribute("NaZakladne") then
			for index, room in rooms do
				local away = root.Position - room.floor.Position
				if Vector2.new(away.X, away.Z).Magnitude <= room.floor.Size.X / 2 + 0.3 and math.abs(away.Y) < 10 then
					at = index
				end
			end
		end
		player:SetAttribute("Pole", at)
		player:SetAttribute("InRoom", at ~= nil)
	end
	local now = workspace:GetServerTimeNow()
	local first: Room? = nil -- kdo čeká na staveniště nejdéle
	for index, room in rooms do
		if room.state == "Playing" then
			room.members = crewList()
		elseif room.state ~= "Sending" then
			local members = {}
			for _, player in room.members do
				if player.Parent == Players and player:GetAttribute("Pole") == index then
					table.insert(members, player)
				end
			end
			local limit = if room.state == "Empty" or room.state == "Setup" then ROOM_MAX else room.max
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("Pole") == index and #members < limit and not table.find(members, player) then
					table.insert(members, player)
				end
			end
			room.members = members
			if #members == 0 then
				if room.state ~= "Empty" then
					emptyRoom(room)
				end
			elseif room.state == "Empty" then
				setRoom(room, "Setup")
			elseif room.state == "Open" and #members >= room.max then
				startRoom(room)
			elseif room.state == "Starting" and now >= (room.startAt or 0) then
				launchRoom(room)
			elseif room.state == "Queued" and (not first or room.queuedAt < first.queuedAt) then
				first = room
			end
		end
	end
	if first and not siteBusy then
		startRoom(first)
	end
	for index, room in rooms do
		local names = {}
		for _, player in room.members do
			table.insert(names, player.DisplayName)
			if room.state ~= "Playing" then
				player:SetAttribute("StartAt", room.startAt)
			end
		end
		local host = room.members[1]
		local model = room.model
		model:SetAttribute("Host", if host then host.UserId else nil)
		model:SetAttribute("HostName", if host then host.DisplayName else nil)
		model:SetAttribute("Build", room.build)
		model:SetAttribute("Max", room.max)
		model:SetAttribute("Count", #names)
		model:SetAttribute("Names", table.concat(names, ", "))
		room.status.Text = roomText(room)
	end
	for _, player in Players:GetPlayers() do
		if leftShow[player] then
			local room = rooms[player:GetAttribute("Pole") or 0]
			local isMember = room ~= nil and room.state ~= "Playing" and table.find(room.members, player) ~= nil
			player:SetAttribute("VPoli", isMember)
			if not isMember then
				player:SetAttribute("StartAt", nil)
			end
		end
	end
end

roomEvent.OnServerEvent:Connect(function(player: Player, action: any, id: any, max: any)
	local room = rooms[player:GetAttribute("Pole") or 0]
	if not room or not leftShow[player] then
		return
	elseif action == "join" then
		-- Přidat se k běžící stavbě: když je místo, nebo když do party patřil a jen odešel.
		local phase = site:GetAttribute("Phase")
		local open = player:GetAttribute("Parta") or #crewList() < room.max
		if room.state == "Playing" and open and (phase == "Dig" or phase == "Build" or phase == "Water") then
			player:SetAttribute("Parta", true)
			setLeft(player, false)
			teleport(player, sitePlace())
		end
		return
	elseif room.members[1] ~= player then
		return -- nastavuje a spouští jen hostitel
	end
	local state = room.state
	if action == "create" and (state == "Setup" or state == "Open" or state == "Queued") then
		if typeof(id) == "string" and Stavby.LIST[id] and typeof(max) == "number" and max % 1 == 0 then
			room.build = id
			room.max = math.clamp(max, math.min(#room.members, ROOM_MAX), ROOM_MAX)
			setRoom(room, "Open")
		end
	elseif action == "edit" and (state == "Open" or state == "Queued") then
		setRoom(room, "Setup")
	elseif action == "start" and state == "Open" then
		startRoom(room)
	end
end)

-- Parta, kterou sem poslal jiný server, začne stavět hned, jak dorazí.
type Arrival = { id: string, max: number, count: number, untilTime: number }
local arrival: Arrival? = nil
local function onArrival(player: Player)
	local data = player:GetJoinData()
	local sent = data.TeleportData
	local crew = if OWN_SERVER and data.SourcePlaceId == game.PlaceId and typeof(sent) == "table" then sent.crew else nil
	if typeof(crew) ~= "table" or typeof(crew.id) ~= "string" or not Stavby.LIST[crew.id] or typeof(crew.max) ~= "number" or typeof(crew.count) ~= "number" then
		return
	end
	if not arrival then
		arrival = { id = crew.id, max = math.clamp(crew.max // 1, 1, ROOM_MAX), count = math.clamp(crew.count // 1, 1, ROOM_MAX), untilTime = os.clock() + 25 }
	end
	player:SetAttribute("Parta", true)
	setLeft(player, false)
end

local function waitForCrew(): string
	if OWN_SERVER then
		local giveUp = os.clock() + 15
		repeat
			task.wait(0.1)
		until arrival or os.clock() > giveUp
		local group = arrival
		if group and group.untilTime ~= 0 then
			repeat
				task.wait(0.1)
			until #crewList() >= group.count or os.clock() > group.untilTime
			group.untilTime = 0 -- jen jednou, další stavbu si vyberou na políčku
			if #crewList() > 0 then
				local room = rooms[1]
				room.build, room.max = group.id, group.max
				setRoom(room, "Playing")
				return group.id
			end
		end
	end
	siteBusy = false
	repeat
		task.wait(0.1)
	until nextCrew
	local crew = nextCrew :: any
	nextCrew = nil
	task.delay(2.5, function()
		for _, player in crew.players do
			if not leftShow[player] then
				player:SetAttribute("StartAt", nil)
			end
		end
	end)
	return crew.id
end

-- Po dostavění: do lobby odchází každý sám a hned, o další hře se hlasuje.
-- Když je pro další hru většina těch, co zůstali, jdou spolu na políčko vybrat novou stavbu.
local endVotes: { [Player]: boolean } = {}

local function roomPlace(): CFrame
	local floor = rooms[3].floor
	for _, room in rooms do
		if room.state == "Playing" then
			floor = room.floor -- jejich políčko se hned uvolní
		end
	end
	return floor.CFrame * CFrame.new(math.random(-3, 3), 4, math.random(-3, 3))
end

local function endShow()
	table.clear(endVotes)
	setPhase("Show", SHOW_TIME)
	local passed = false
	repeat
		local again, staying = 0, 0
		for _, player in inRound() do
			if not leftShow[player] then
				staying += 1
				if endVotes[player] then
					again += 1
				end
			end
		end
		local needed = staying // 2 + 1
		passed = again >= needed
		site:SetAttribute("EndVotes_again", again)
		site:SetAttribute("EndVotes_needed", needed)
		if (passed or staying == 0) and site:GetAttribute("EndsAt") - workspace:GetServerTimeNow() > END_VOTED_TIME then
			site:SetAttribute("EndsAt", workspace:GetServerTimeNow() + (if staying == 0 then 0 else END_VOTED_TIME))
		end
		task.wait(0.2)
	until workspace:GetServerTimeNow() >= site:GetAttribute("EndsAt")

	setPhase("Choose")
	local back = {}
	for _, player in atSite() do
		task.spawn(teleport, player, if passed then roomPlace() else lobbyPlace())
		table.insert(back, player)
	end
	if not passed then
		goPublic(back)
	end
end

-- Zprávy od hráčů --------------------------------------------------------------------
endVoteEvent.OnServerEvent:Connect(function(player: Player, choice: any)
	local phase = site:GetAttribute("Phase")
	if choice == "leave" and (phase == "Dig" or phase == "Build" or phase == "Water") and not leftShow[player] and not player:GetAttribute("NaZakladne") then
		-- Odchod uprostřed stavby. Co nesl, se vrátí na hromadu. Když odejdou všichni, stavbu zruší hlavní smyčka.
		setLeft(player, true)
		putDown(pushedCart(player))
		setCarry(player, nil, 0)
		player:SetAttribute("Tool", nil)
		teleport(player, lobbyPlace())
		goPublic({ player })
		return
	end
	if phase ~= "Show" or leftShow[player] then
		return
	elseif choice == "again" then
		endVotes[player] = true
	elseif choice == "lobby" then
		setLeft(player, true)
		endVotes[player] = nil
		teleport(player, lobbyPlace())
		goPublic({ player })
	end
end)


-- Batoh na hlínu a stroj, který za ni platí ------------------------------------------------
local machine = workspace:WaitForChild("Stroj")
local machinePad = machine:WaitForChild("Plosina")
local moneyRest: { [Player]: number } = {}
local bagValue: { [Player]: number } = {} -- cena toho, co hráč nese (kámen je dražší než hlína)

local function bagPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, torso: BasePart, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CFrame = torso.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = torso, part, offset
	weld.Parent = part
	part.Parent = parent
	return part
end

local function giveBag(character: Model)
	local torso = character:FindFirstChild("UpperTorso")
	if not torso or character:FindFirstChild("Batoh") then
		return
	end
	local bag = Instance.new("Model")
	bag.Name = "Batoh"
	local canvas, strap = Color3.fromRGB(126, 92, 58), Color3.fromRGB(222, 84, 44)
	bagPart("Vak", Vector3.new(1.5, 1.6, 0.8), CFrame.new(0, 0, 0.95), canvas, Enum.Material.Fabric, torso, bag)
	bagPart("Kapsa", Vector3.new(1, 0.7, 0.25), CFrame.new(0, -0.35, 1.45), strap, Enum.Material.Fabric, torso, bag)
	bagPart("Hlina", Vector3.new(1.3, 0.1, 0.65), CFrame.new(0, 0.8, 0.95), DEEP_COLOR, Enum.Material.Sand, torso, bag)
	bag.Parent = character
end

-- "Dirt" = kolik kostek je v batohu. Co přesně v něm je, se hráči neukazuje, rudy jsou jen dražší.
local function setDirt(player: Player, amount: number)
	player:SetAttribute("Dirt", amount)
	if amount <= 0 then
		bagValue[player] = 0
	end
	local bag = player.Character and player.Character:FindFirstChild("Batoh")
	local dirt = bag and bag:FindFirstChild("Hlina")
	if dirt then
		local height = 0.1 + 0.8 * math.clamp(amount / Vylepseni.value(player, "batoh"), 0, 1)
		dirt.Size = Vector3.new(1.3, height, 0.65)
		dirt.Weld.C0 = CFrame.new(0, 0.75 + height / 2, 0.95)
	end
end

local function sellDirt(player: Player, amount: number)
	local dirt = player:GetAttribute("Dirt") or 0
	amount = math.min(amount, dirt)
	if amount <= 0 then
		return
	end
	local value = bagValue[player] or dirt
	local paid = if amount == dirt then value else value * amount / dirt
	bagValue[player] = value - paid
	setDirt(player, dirt - amount)
	-- Zlomky mincí se neztratí, přičtou se k další výplatě.
	local money = paid * Vylepseni.CELL_MONEY * Vylepseni.value(player, "cena") + (moneyRest[player] or 0)
	moneyRest[player] = money % 1
	addStat(player, "Money", math.floor(money))
end

local digRest: { [Player]: number } = {}
-- Připíše hráči, co vykopal. found = kolik kterého minerálu (kvůli dražší rudě), value = jejich cena.
local function creditDig(player: Player, count: number, value: number, found: { [string]: number })
	if count <= 0 then
		return
	end
	remaining -= count
	-- Kope se po osminách, do batohu se počítají celé kostky a zbytek počká na příště.
	local exact = count + (digRest[player] or 0)
	count = math.floor(exact)
	digRest[player] = exact - count
	addStat(player, "Dug", count)
	for mineral, amount in found do
		local def = Mineraly.LIST[mineral]
		if def.chance then
			value += amount * def.value * (Vylepseni.value(player, "ruda_cena") - 1) -- ruda je dražší
		end
	end
	bagValue[player] = (bagValue[player] or 0) + value
	setDirt(player, math.min((player:GetAttribute("Dirt") or 0) + count, Vylepseni.value(player, "batoh")))
	site:SetAttribute("Progress", math.clamp(1 - remaining / math.max(total, 1), 0, 1))
end

-- Kdo stojí na plošině, tomu stroj postupně vyprázdní batoh.
task.spawn(function()
	while true do
		local selling = false
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local position = root and machinePad.CFrame:PointToObjectSpace(root.Position)
			if
				position
				and (player:GetAttribute("Dirt") or 0) > 0
				and math.abs(position.X) <= machinePad.Size.X / 2 + 1
				and math.abs(position.Z) <= machinePad.Size.Z / 2 + 1
				and math.abs(position.Y) < 8
			then
				selling = true
				sellDirt(player, math.ceil(Vylepseni.value(player, "batoh") / 14 * Vylepseni.value(player, "prodej")))
			end
		end
		if machine:GetAttribute("Selling") ~= selling then
			machine:SetAttribute("Selling", selling)
		end
		task.wait(0.1)
	end
end)

-- Druzí hráči vidí v ruce lopatu, nebo krumpáč, podle toho, čím se zrovna kope.
local showPickaxe
task.spawn(function()
	while true do
		task.wait(0.15)
		for _, player in Players:GetPlayers() do
			local tool = player.Character and player.Character:FindFirstChild("Lopata")
			if tool then
				showPickaxe(tool, player:GetAttribute("Tool") == "krumpac")
			end
		end
	end
end)
function showPickaxe(tool: Instance, picking: boolean)
	if (tool:GetAttribute("Krumpac") == true) == picking then
		return
	end
	tool:SetAttribute("Krumpac", picking)
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "Handle" then
			part.Transparency = if (part.Name:sub(1, 7) == "Krumpac") == picking then 0 else 1
		end
	end
end

-- Vrátí postavu, když je hráč naživu a neklikne moc rychle.
local function readyRoot(player: Player): BasePart?
	local now = os.clock()
	if now - (lastAction[player] or 0) < ACTION_COOLDOWN / Vylepseni.workSpeed(player) then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	lastAction[player] = now
	return root :: BasePart
end

digEvent.OnServerEvent:Connect(function(player: Player, position: any)
	if typeof(position) ~= "Vector3" or position ~= position or site:GetAttribute("Phase") ~= "Dig" then
		return
	end
	local dirt = player:GetAttribute("Dirt") or 0
	local held = player:GetAttribute("Tool")
	if held ~= "lopata" and held ~= "krumpac" then
		return -- lopatu nebo krumpáč musí mít v ruce
	elseif dirt >= Vylepseni.value(player, "batoh") then
		return -- plný batoh, nejdřív vysypat do stroje
	end
	local root = readyRoot(player)
	local tool = root and root.Parent:FindFirstChild("Lopata")
	if not root or not tool or (root.Position - position).Magnitude > MAX_REACH then
		return
	end
	local radius = Vylepseni.value(player, if held == "krumpac" then "skala" else "lopata")
	local count, value, _, found = carve(position, radius, held == "krumpac", Vylepseni.value(player, "uder"))
	creditDig(player, count, value, found)
end)

workEvent.OnServerEvent:Connect(function(player: Player, index: any)
	local bench = typeof(index) == "number" and benches[index]
	local def = bench and bench.material and Stavby.MATERIALS[bench.material]
	if not bench or not def or not def.makes or site:GetAttribute("Phase") ~= "Build" then
		return
	elseif player:GetAttribute("Carry") or player:GetAttribute("Pushing") or player:GetAttribute("Tool") ~= def.tool then
		return
	end
	local root = readyRoot(player)
	if not root or (root.Position - bench.top.Position).Magnitude > WORK_REACH then
		return
	end
	bench.hits += Vylepseni.value(player, "stul")
	if bench.hits >= hitsNeeded(bench) then
		bench.material, bench.hits = def.makes, 0
	end
	refreshBench(bench)
end)

-- Pokládání je rychlé, proto místo pevné pauzy hlídá server průměr: 14 dílků za vteřinu.
local PLACE_RATE, PLACE_BURST = 14, 12
local placeBudget: { [Player]: { left: number, at: number } } = {}
local placedParts: { [Player]: number } = {}
local function canPlaceNow(player: Player): boolean
	local now = os.clock()
	local budget = placeBudget[player] or { left = PLACE_BURST, at = now }
	placeBudget[player] = budget
	budget.left = math.min(PLACE_BURST, budget.left + (now - budget.at) * PLACE_RATE * Vylepseni.placeSpeed(player))
	budget.at = now
	if budget.left < 1 then
		return false
	end
	budget.left -= 1
	return true
end

-- Položí dílek z ruky hráče na jeho místo. Volá to klik hráče i jeho dron.
local function putPiece(player: Player, id: number, piece: ActivePiece)
	activePieces[id] = nil
	piece.ghostPart:Destroy()
	-- Na tenhle díl mohl čekat další (na rám postele matrace).
	local freed: { [string]: boolean } = {}
	local homeWaits = false
	for _, other in activePieces do
		if other.waits == piece.part then
			other.waits = nil
			other.ghostPart.Parent = other.home
			freed[other.material] = true
		elseif other.waits and other.home == piece.home then
			homeWaits = true
		end
	end
	if not homeWaits and not piece.home:FindFirstChildWhichIsA("BasePart") then
		piece.home:Destroy()
	end
	piece.part:SetAttribute("Druh", piece.material) -- podle toho BatohClient přehraje animaci
	piece.part.Parent = piece.target
	leftOf[piece.material] -= 1
	for material in freed do
		updatePile(material)
	end
	if leftOf[piece.material] % 5 == 0 or countActive(piece.material) == 0 then
		updatePile(piece.material)
	end
	placedParts[player] = (placedParts[player] or 0) + 1
	if placedParts[player] >= Vylepseni.PIECE_PARTS then
		placedParts[player] = 0
		addStat(player, "Built", 1)
		addStat(player, "Money", math.round(Vylepseni.PIECE_MONEY * Vylepseni.value(player, "dilek")))
	end
	local count = player:GetAttribute("CarryCount") - 1
	setCarry(player, piece.material, if countActive(piece.material) > 0 then count else 0)
end

placeEvent.OnServerEvent:Connect(function(player: Player, id: any)
	if typeof(id) == "Vector3" then
		local root = readyRoot(player)
		if root then
			placeLadder(player, root, id)
		end
		return
	end
	local piece = typeof(id) == "number" and activePieces[id]
	if not piece or piece.waits or player:GetAttribute("Carry") ~= piece.material then
		return
	end
	local placeTool = Stavby.MATERIALS[piece.material].placeTool
	if placeTool and not player:GetAttribute("Mam_" .. placeTool) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or not canPlaceNow(player) then
		return
	end
	local localPoint = piece.part.CFrame:PointToObjectSpace(root.Position)
	local half = piece.part.Size / 2
	local nearest = Vector3.new(math.clamp(localPoint.X, -half.X, half.X), math.clamp(localPoint.Y, -half.Y, half.Y), math.clamp(localPoint.Z, -half.Z, half.Z))
	local reach = Vylepseni.value(player, "dosah")
	local away = piece.part.CFrame:VectorToWorldSpace(localPoint - nearest)
	local def = Stavby.LIST[site:GetAttribute("Building")]
	if def and def.plan and site:GetAttribute("Step") > 1 then
		-- Vysoké stavby: na výšku se nehledí, jinak by nešla položit střecha (stejně to počítá KopaniClient).
		away, reach = away * Vector3.new(1, 0, 1), reach + 9
	end
	if away.Magnitude > reach + 1 then
		return
	end
	putPiece(player, id, piece)
end)

local function applySpeed(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Vylepseni.walkSpeed(player)
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = Vylepseni.value(player, "skok")
	end
end

-- Co smí používat strom vylepšení (StromServer, SilyServer). Popis funkcí je v KopaniApi.
KopaniApi.applySpeed = applySpeed
function KopaniApi.addMoney(player: Player, amount: number)
	addStat(player, "Money", amount)
end
function KopaniApi.giveCart(player: Player)
	if not carts[player] then
		resetCart(player)
	end
end
KopaniApi.ready = true

cartEvent.OnServerEvent:Connect(function(player: Player)
	putDown(pushedCart(player))
end)

local function onCharacterAdded(player: Player, character: Model)
	setCarry(player, nil, 0)
	character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		applySpeed(player)
		humanoid.Died:Connect(function()
			putDown(pushedCart(player))
		end)
	end
	task.wait(0.1)
	-- SpawnLocation leží v lobby. Kdo umře během stavby, jde rovnou na staveniště. Kdo se připojí, čeká v lobby.
	giveBag(character)
	setDirt(player, player:GetAttribute("Dirt") or 0)
	if player.Character == character and site:GetAttribute("Phase") ~= "Choose" and not leftShow[player] and not player:GetAttribute("NaZakladne") then
		teleport(player, sitePlace())
	end
end

local function onPlayerAdded(player: Player)
	setLeft(player, true)
	onArrival(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Money", "Dug", "Built" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	for id in Stavby.TOOLS do
		player:SetAttribute("Mam_" .. id, true)
	end
	player:GetAttributeChangedSignal("Tool"):Connect(function()
		if player:GetAttribute("Tool") ~= "kbelik" then
			player:SetAttribute("Voda", nil) -- kdo kbelík odloží, vodu vylije
		end
	end)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	player.CharacterRemoving:Connect(function()
		putDown(pushedCart(player))
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

Players.PlayerRemoving:Connect(function(player)
	putDown(pushedCart(player))
	removeCart(player)
	lastAction[player] = nil
	endVotes[player], leftShow[player] = nil, nil
	placeBudget[player], placedParts[player] = nil, nil
	bagValue[player], moneyRest[player], digRest[player] = nil, nil, nil
	idleSince[player] = nil
	touchPiles() -- co měl v rukou, se vrátí na hromadu
end)

setPhase("Choose")
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Hlavní smyčka ------------------------------------------------------------------------
local function playRound(id: string)
	local markers, markerStages = Stavby.markers(id)
	local pieces, stages, extras = Stavby.build(id)
	local def = Stavby.LIST[id]
	site:SetAttribute("Building", id)
	local digSteps = if def.plan then 1 else 2 -- stavby z plánků mají schody až ve stavbě, netesají se
	site:SetAttribute("Steps", 1 + digSteps + #stages + (if def.water then 1 else 0))

	-- 1. kolíky
	stockDepot(markers)
	setPhase("Build")
	moveEveryone(sitePlace)
	runPieces(markers, markerStages, 1, markFolder)
	-- Vyměření jámy: poslední kolík se dotluče a na zemi se nakreslí bílý obrys. Povrch se nemění.
	site:SetAttribute("StepName", "Marking Out the Pit")
	task.wait(0.6)
	drawLines(id)
	task.wait(1.6)
	sinkStakes()
	task.wait(0.5)

	-- 2. kopání
	resetCarts()
	liftPlayers()
	shapeGround(id)
	fillCells()
	openLadders(id)
	if def.plan then
		digStage = "Pit"
		site:SetAttribute("DigStage", "Pit")
		setPhase("Dig")
	else
		showStairShape()
		site:SetAttribute("DigStage", "Stairs")
		setPhase("Dig")
		digPart("Stairs", 2, "Carve the Stairs")
		finishStairs()
	end
	for _, mark in markFolder:GetChildren() do
		if mark.Name == "TvarSchodu" then
			mark:Destroy()
		end
	end
	digPart("Pit", 1 + digSteps, if def.plan and def.depth <= 2.5 then "Dig the Foundation" else "Dig the Pit")

	-- 3. stavba po kusech
	clearCells()
	markFolder:ClearAllChildren()
	if def.plan then
		exactGround(id)
	end
	stockDepot(pieces)
	setPhase("Build")
	runPieces(pieces, stages, 2 + digSteps, buildingFolder)
	removeLadders()

	if def.water then
		for _, player in Players:GetPlayers() do
			putDown(pushedCart(player))
		end
		setStep(2 + digSteps + #stages, "Fill the Pool")
		setPhase("Water")
		for _, player in atSite() do
			player:SetAttribute("Tool", "kbelik")
		end
		fillWater(id)
	end
	for _, part in extras or {} do
		part.CFrame = pitFrame * part.CFrame
		for _, child in part:GetChildren() do
			if child:IsA("BasePart") then
				child.CFrame = pitFrame * child.CFrame
			end
		end
		part.Parent = buildingFolder
	end
	endShow()
end

local function everyoneLeft(): boolean
	local phase = site:GetAttribute("Phase")
	return (phase == "Dig" or phase == "Build" or phase == "Water") and #crewList() == 0
end

task.spawn(function()
	while true do
		updateRooms()
		task.wait(0.15)
	end
end)

while true do
	for _, player in Players:GetPlayers() do
		sellDirt(player, math.huge) -- co zbylo v batohu z minulého kola
	end
	clearSite()
	shapeGround(nil)
	for _, player in Players:GetPlayers() do
		if not (arrival and arrival.untilTime ~= 0) then
			setLeft(player, true)
			player:SetAttribute("Parta", nil)
			player:SetAttribute("StartAt", nil)
		end
	end
	for _, room in rooms do
		if room.state == "Playing" then
			emptyRoom(room)
		end
	end
	local id = waitForCrew()

	local round = task.spawn(playRound, id)
	repeat
		task.wait(0.2)
		local empty = everyoneLeft()
	until empty or coroutine.status(round) == "dead"
	if coroutine.status(round) ~= "dead" then
		task.cancel(round) -- všichni odešli, stavba se ruší
		setPhase("Choose")
	end
	task.wait(1)
end
