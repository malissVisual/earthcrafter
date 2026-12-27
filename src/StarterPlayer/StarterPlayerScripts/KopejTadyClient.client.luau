--!strict
-- Kde se kopou schody (přání majitele: hráč musí hned vidět, kde může kopat). Hlína schodů je celá modrá a jemně pulzuje,
-- kolem ní je na zemi modrý rám. Platí jen v kroku schodů (Site.DigStage == "Stairs"), potom se kope všechno uvnitř bílých čar.
-- Původní barva kostky je v atributu Barva (berou si ji KopaniClient a BatohClient, aby od lopaty nelétala modrá hlína).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby")) :: any

local BLUE = Color3.fromRGB(40, 165, 255)
local LINE = 0.35
local site = workspace:WaitForChild("Site")
local cells = site:WaitForChild("Cells")
local frame = Instance.new("Folder")
frame.Name = "KopejTady"
frame.Parent = workspace

local blue: { [BasePart]: Color3 } = {}

local function add(cell: Instance)
	if cell:IsA("BasePart") and cell.Name == "Stair" and not blue[cell] then
		blue[cell] = cell.Color
		cell:SetAttribute("Barva", cell.Color)
		cell.Color = cell.Color:Lerp(BLUE, 0.7)
	end
end

local function line(pit: CFrame, x0: number, x1: number, z0: number, z1: number)
	local part = Instance.new("Part")
	part.Name = "Ram"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material, part.Color = Enum.Material.Neon, BLUE
	part.Size = Vector3.new(x1 - x0, 0.14, z1 - z0)
	part.CFrame = pit * CFrame.new((x0 + x1) / 2 - Stavby.WIDTH / 2, 0.1, (z0 + z1) / 2 - Stavby.LENGTH / 2)
	part.Parent = frame
end

local function drawFrame()
	frame:ClearAllChildren()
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

local running = false
local function refresh()
	local on = site:GetAttribute("Phase") == "Dig" and site:GetAttribute("DigStage") == "Stairs"
	if on == running then
		return
	end
	running = on
	if not on then
		frame:ClearAllChildren()
		for cell, color in blue do
			cell.Color = color
			cell:SetAttribute("Barva", nil)
		end
		table.clear(blue)
		return
	end
	drawFrame()
	for _, cell in cells:GetChildren() do
		add(cell)
	end
	task.spawn(function()
		while running do
			local mix = 0.68 + 0.14 * math.sin(os.clock() * 3.5)
			for cell, color in blue do
				cell.Color = color:Lerp(BLUE, mix)
			end
			task.wait(0.07)
		end
	end)
end

cells.ChildAdded:Connect(function(cell)
	if running then
		add(cell)
	end
end)
-- Barvu z atributu ještě čte BatohClient, proto se tady jen přestane pulzovat.
cells.ChildRemoved:Connect(function(cell)
	blue[cell :: BasePart] = nil
end)
site:GetAttributeChangedSignal("DigStage"):Connect(refresh)
site:GetAttributeChangedSignal("Phase"):Connect(refresh)
refresh()
