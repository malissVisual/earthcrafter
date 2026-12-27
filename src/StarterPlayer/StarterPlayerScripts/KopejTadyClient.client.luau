--!strict
-- Kde se má kopat (přání majitele: jen lehce vidět, nápis a trochu ohraničení kolem celého místa, žádné jednotlivé bloky).
-- Schody: tenký modrý rám na zemi. Zbytek jámy: tenký průhledný rámeček kolem nejbližšího místa, kde ještě zbývá hlína.
-- Střed toho místa je v atributu Site.KopejBod (jen u tohoto hráče), HudClient nad něj dá šipku "Dig here".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby")) :: any

local BLUE, CREAM = Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 240, 200)
local LINE = 0.14
local GRID = 2 -- hromádky hlíny blíž než tohle patří k sobě
local STAY = 4 -- o kolik musí být jiné místo blíž, aby na něj rámeček přeskočil
local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local cells = site:WaitForChild("Cells")
local folder = Instance.new("Folder")
folder.Name = "KopejTady"
folder.Parent = workspace

local function plain(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

-- Rám kolem schodů
local frame: { Part } = {}
local function clearFrame()
	for _, part in frame do
		part:Destroy()
	end
	table.clear(frame)
end
local function line(pit: CFrame, x0: number, x1: number, z0: number, z1: number)
	local part = plain("Ram")
	part.Material, part.Color, part.Transparency = Enum.Material.SmoothPlastic, BLUE, 0.3
	part.Size = Vector3.new(x1 - x0, 0.06, z1 - z0)
	part.CFrame = pit * CFrame.new((x0 + x1) / 2 - Stavby.WIDTH / 2, 0.16, (z0 + z1) / 2 - Stavby.LENGTH / 2)
	part.Parent = folder
	table.insert(frame, part)
end
local function drawFrame()
	clearFrame()
	local id: string?, pit: CFrame? = site:GetAttribute("Building"), site:GetAttribute("Jama")
	if not id or not pit then
		return
	end
	-- Schody jsou vždycky obdélník.
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for x = 0, Stavby.WIDTH - 1 do
		for z = 0, Stavby.LENGTH - 1 do
			if Stavby.isStairs(id, x, z) then
				x0, z0, x1, z1 = math.min(x0, x), math.min(z0, z), math.max(x1, x + 1), math.max(z1, z + 1)
			end
		end
	end
	if x0 < x1 then
		line(pit, x0 - LINE, x1 + LINE, z0 - LINE, z0)
		line(pit, x0 - LINE, x1 + LINE, z1, z1 + LINE)
		line(pit, x0 - LINE, x0, z0, z1)
		line(pit, x1, x1 + LINE, z0, z1)
	end
end

-- Rámeček kolem zbylé hlíny
local area = plain("Misto")
area.Transparency = 1
local box = Instance.new("SelectionBox")
box.LineThickness, box.Color3, box.Transparency, box.SurfaceTransparency = 0.025, CREAM, 0.55, 1
box.Adornee = area
box.Parent = area

type Area = { low: Vector3, high: Vector3, cells: { Vector3 } }
-- Rozdělí zbylou hlínu na oddělená místa (podle půdorysu, v souřadnicích jámy).
local function findAreas(pit: CFrame, stairs: boolean): { Area }
	local squares: { [Vector3]: { BasePart } } = {}
	for _, cell in cells:GetChildren() do
		if cell:IsA("BasePart") and (cell.Name == "Stair") == stairs then
			local at = pit:PointToObjectSpace(cell.Position)
			local key = Vector3.new(at.X // GRID, 0, at.Z // GRID)
			local list = squares[key]
			if list then
				table.insert(list, cell)
			else
				squares[key] = { cell }
			end
		end
	end
	local areas: { Area } = {}
	while true do
		local first = next(squares)
		if not first then
			return areas
		end
		local found: Area = { low = Vector3.one * math.huge, high = Vector3.one * -math.huge, cells = {} }
		local queue = { first }
		while #queue > 0 do
			local key = table.remove(queue) :: Vector3
			local list = squares[key]
			if list then
				squares[key] = nil
				for _, cell in list do
					local at, half = pit:PointToObjectSpace(cell.Position), cell.Size / 2
					found.low, found.high = found.low:Min(at - half), found.high:Max(at + half)
					table.insert(found.cells, at + Vector3.new(0, half.Y, 0))
				end
				for x = -1, 1 do
					for z = -1, 1 do
						table.insert(queue, key + Vector3.new(x, 0, z))
					end
				end
			end
		end
		table.insert(areas, found)
	end
end

local last: Vector3? = nil
local function hide()
	area.Parent = nil
	last = nil
	site:SetAttribute("KopejBod", nil)
end

local framed = false
while true do
	local stage = site:GetAttribute("DigStage")
	local digging = site:GetAttribute("Phase") == "Dig" and stage ~= "Grass"
	local stairs = digging and stage == "Stairs"
	if stairs ~= framed then
		framed = stairs
		if stairs then
			drawFrame()
		else
			clearFrame()
		end
	end
	local pit: CFrame? = site:GetAttribute("Jama")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not digging or not pit or not root or player:GetAttribute("VLobby") or player:GetAttribute("NaZakladne") then
		hide()
	else
		local me = pit:PointToObjectSpace(root.Position)
		local best: Area?, bestScore = nil, math.huge
		for _, one in findAreas(pit, stairs) do
			local score = (me - me:Max(one.low):Min(one.high)).Magnitude
			if last and last:Max(one.low):Min(one.high) == last then
				score -= STAY
			end
			if score < bestScore then
				best, bestScore = one, score
			end
		end
		if best then
			-- Nápis je nad hlínou nejblíž středu místa (uprostřed může být už díra).
			local middle = (best.low + best.high) / 2
			local at, far = middle, math.huge
			for _, top in best.cells do
				local away = ((top - middle) * Vector3.new(1, 0, 1)).Magnitude - top.Y * 0.5
				if away < far then
					at, far = top, away
				end
			end
			last = at
			site:SetAttribute("KopejBod", pit * at)
			area.Size = best.high - best.low + Vector3.one * 0.1
			area.CFrame = pit * CFrame.new(middle)
			area.Parent = if stairs then nil else folder
		else
			hide()
		end
	end
	task.wait(0.35)
end
