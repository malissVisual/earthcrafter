--!strict
-- Louka na staveništi (přání majitele: hezčí a realističtější zem). Nízké trsy trávy a pár kytek jen pro oko, vidí je každý u sebe.
-- Trs stojí jen na nedotčené trávě: kde se kope, leží materiál nebo stojí stavba, tam zmizí. Nic neblokuje a míření o něm neví.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local site = workspace:WaitForChild("Site")
local ground, cells = site:WaitForChild("Ground"), site:WaitForChild("Cells")
local templates = ReplicatedStorage:WaitForChild("TravaTrsy")
local TUFTS, FLOWERS = 330, 16
local TOP = 0.04 -- výška louky
local NAMES = { Plac = true, Top = true, Cell = true } -- díly s neporušenou trávou (Site.Ground, Site.Shape, Site.Cells)
local NEAR = 140 -- dál od staveniště se trsy nekreslí
local random = Random.new(27)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

type Tuft = { model: Model, x: number, z: number, shown: boolean, mown: boolean? }
local tufts: { Tuft } = {}
local grid: { [string]: { Tuft } } = {}
local folder = Instance.new("Folder")
folder.Name = "TrsyTravy"
folder.Parent = workspace

local function keyOf(x: number, z: number): string
	return `{math.floor(x / 2)} {math.floor(z / 2)}`
end

local function show(tuft: Tuft, shown: boolean)
	if tuft.shown ~= shown then
		tuft.shown = shown
		tuft.model.Parent = if shown then folder else nil
	end
end

local function check(tuft: Tuft)
	if tuft.mown then
		show(tuft, false) -- tady už se posekalo (PorostClient)
		return
	end
	local hit = workspace:Raycast(Vector3.new(tuft.x, TOP + 14, tuft.z), Vector3.new(0, -18, 0), params)
	show(tuft, hit ~= nil and NAMES[hit.Instance.Name] == true and hit.Instance:IsDescendantOf(site) and math.abs(hit.Position.Y - TOP) < 0.12)
end

-- Rozmístí trsy po louce, ne v řadách: víc jich je v chomáčích, mezi nimi zůstává nízká tráva.
local rects = {}
for _, part in ground:GetChildren() do
	if part.Name == "Plac" and part:IsA("BasePart") then
		table.insert(rects, part)
	end
end
local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
for _, part in rects do
	x0, z0 = math.min(x0, part.Position.X - part.Size.X / 2), math.min(z0, part.Position.Z - part.Size.Z / 2)
	x1, z1 = math.max(x1, part.Position.X + part.Size.X / 2), math.max(z1, part.Position.Z + part.Size.Z / 2)
end
local function plant(template: Model, scale: number)
	for _ = 1, 12 do
		local x, z = random:NextNumber(x0, x1), random:NextNumber(z0, z1)
		if math.noise(x * 0.13, z * 0.13, 4) > random:NextNumber(-0.45, 0.35) then
			local model = template:Clone()
			model:ScaleTo(model:GetScale() * scale)
			model:PivotTo(CFrame.new(x, TOP - 0.03, z) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
			local tuft = { model = model, x = x, z = z, shown = false }
			table.insert(tufts, tuft)
			local key = keyOf(x, z)
			grid[key] = grid[key] or {}
			table.insert(grid[key], tuft)
			return
		end
	end
end
if #rects > 0 then
	local grass = { templates:WaitForChild("trs_a"), templates:WaitForChild("trs_b") }
	for i = 1, TUFTS do
		plant(grass[i % 2 + 1] :: Model, random:NextNumber(0.7, 1.25))
	end
	for _ = 1, FLOWERS do
		plant(templates:WaitForChild("kytka") :: Model, random:NextNumber(0.8, 1.15))
	end
end

-- Kde hráči posekali vysokou trávu (Site.Trava), tam do konce kola nezůstane ani nízký trs. S novou trávou se začíná znovu.
local tall = site:WaitForChild("Trava")
tall.ChildAdded:Connect(function()
	for _, tuft in tufts do
		tuft.mown = nil
	end
end)
tall.ChildRemoved:Connect(function(patch)
	if patch:IsA("BasePart") and site:GetAttribute("DigStage") == "Grass" then
		local half = patch.Size.X / 2 + 0.6
		for _, tuft in tufts do
			if math.abs(tuft.x - patch.Position.X) <= half and math.abs(tuft.z - patch.Position.Z) <= half then
				tuft.mown = true
				show(tuft, false)
			end
		end
	end
end)

-- Kopnutí: trs nad vykopanou kostkou zmizí hned, ne až při pravidelné kontrole.
cells.ChildRemoved:Connect(function(part)
	if part:IsA("BasePart") and part.Position.Y > -1.2 then
		local list = grid[keyOf(part.Position.X, part.Position.Z)]
		if list then
			task.defer(function()
				for _, tuft in list do
					check(tuft)
				end
			end)
		end
	end
end)

-- Postupná kontrola, celá louka se projde asi za vteřinu.
local index = 0
while #tufts > 0 do
	task.wait(0.1)
	local middle = Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	if (workspace.CurrentCamera.CFrame.Position - middle).Magnitude > NEAR then
		if #folder:GetChildren() > 0 then
			for _, tuft in tufts do
				show(tuft, false)
			end
		end
		continue
	end
	local people: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(people, player.Character)
		end
	end
	params.FilterDescendantsInstances = people
	for _ = 1, math.min(36, #tufts) do
		index = index % #tufts + 1
		check(tufts[index])
	end
end
