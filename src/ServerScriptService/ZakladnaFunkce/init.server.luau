-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Sbírání surovin a používání staveb na základně. Pravidla jsou v modulech pod tímhle skriptem (Sber, Pouziti),
-- čísla v ReplicatedStorage.Zakladna.Hospodarstvi, sklad a ukládání dělá ZakladnaServer (přes modul Most).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Zakladna = ReplicatedStorage:WaitForChild("Zakladna")
local Hospodarstvi = require(Zakladna:WaitForChild("Hospodarstvi"))
local Katalog = require(Zakladna:WaitForChild("Katalog"))
local Suroviny = require(Zakladna:WaitForChild("Suroviny"))
local Most = require(script:WaitForChild("Most"))
local Sber = require(script:WaitForChild("Sber"))
local Pouziti = require(script:WaitForChild("Pouziti"))
local baseEvent = Zakladna:WaitForChild("BaseEvent")
local baseFx = Zakladna:WaitForChild("BaseFx")

local island = workspace:WaitForChild("Ostrov", math.huge)
local random = Random.new()

-- Okolí pro moduly ------------------------------------------------------------------------
local env = { most = Most, rules = Hospodarstvi, resources = Suroviny } :: any

function env.now(): number
	return workspace:GetServerTimeNow()
end
function env.random(low: number, high: number): number
	return random:NextInteger(low, high)
end
function env.chance(): number
	return random:NextNumber()
end
function env.sessionId(): string
	return HttpService:GenerateGUID(false)
end
function env.send(player: Player, kind: string, ...: any)
	baseFx:FireClient(player, kind, ...)
end
local function atBase(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("NaZakladne") then
			table.insert(list, player)
		end
	end
	return list
end
function env.all(kind: string, ...: any)
	for _, player in atBase() do
		baseFx:FireClient(player, kind, ...)
	end
end
-- Úder vidí i ostatní, sám sobě ho hráč ukáže hned.
function env.seen(player: Player, node: Instance)
	for _, other in atBase() do
		if other ~= player then
			baseFx:FireClient(other, "use", "hit", { player = player, node = node })
		end
	end
end

function env.humanoid(player: Player): Humanoid?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end
function env.position(player: Player): Vector3?
	local root = env.humanoid(player) and player.Character:FindFirstChild("HumanoidRootPart")
	return if root then root.Position else nil
end

function env.inWater(player: Player): boolean
	local position = env.position(player)
	if not position then
		return false
	end
	local region = Region3.new(position - Vector3.new(1, 3, 1), position + Vector3.new(1, 1, 1)):ExpandToGrid(4)
	local materials = workspace.Terrain:ReadVoxels(region, 4)
	for _, plane in ipairs(materials) do
		for _, row in ipairs(plane) do
			for _, material in ipairs(row) do
				if material == Enum.Material.Water then
					return true
				end
			end
		end
	end
	return false
end

-- Stavby na všech pozemcích.
local function folders(): { Instance }
	local list = {}
	for index = 1, 4 do
		local plot = island:FindFirstChild("Pozemek" .. index)
		local folder = plot and plot:FindFirstChild("Stavby")
		if folder then
			table.insert(list, folder)
		end
	end
	return list
end
function env.buildings(): { Instance }
	local list = {}
	for _, folder in folders() do
		for _, model in folder:GetChildren() do
			if model:GetAttribute("Dokonceno") then
				table.insert(list, model)
			end
		end
	end
	return list
end
function env.find(uid: string): Instance?
	for _, folder in folders() do
		local model = folder:FindFirstChild(uid)
		if model then
			return model
		end
	end
	return nil
end
function env.tier(model: Instance): number
	local plan = Katalog.LIST[model:GetAttribute("Plan") or ""]
	return if plan then plan.tier else 1
end

function env.ironOpen(): boolean
	for _, player in atBase() do
		if (player:GetAttribute("Uroven_zakladny") or 1) >= Hospodarstvi.IRON_TIER then
			return true
		end
	end
	return false
end

-- Lavička: neviditelné sedátko, které zmizí, jakmile hráč vstane.
function env.sit(player: Player, spot: BasePart): boolean
	local humanoid = env.humanoid(player)
	if not humanoid or humanoid.Sit then
		return false
	end
	local seat = Instance.new("Seat")
	seat.Name = "Sedatko"
	seat.Size = Vector3.new(1.6, 0.2, 1.6)
	seat.CFrame = spot.CFrame
	seat.Anchored, seat.CanCollide, seat.CanTouch, seat.CanQuery = true, false, false, false
	seat.Transparency = 1
	seat.Parent = spot
	seat:Sit(humanoid)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not seat.Occupant then
			task.defer(seat.Destroy, seat)
		end
	end)
	task.delay(1, function()
		if seat.Parent and not seat.Occupant then
			seat:Destroy()
		end
	end)
	return true
end
function env.sits(player: Player): boolean
	local humanoid = env.humanoid(player)
	return humanoid ~= nil and humanoid.SeatPart ~= nil and humanoid.SeatPart.Name == "Sedatko"
end

-- Loďka -------------------------------------------------------------------------------------
local lastTrip: { [Player]: number } = {}
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.FilterDescendantsInstances = { workspace.Terrain }
local function landing(target: string): Vector3?
	local arrival = island:FindFirstChild("Prichod")
	if target == "prichod" then
		return arrival and arrival.Position + Vector3.new(0, 4, 0)
	end
	local uid = target:match("^boat:(.+)$")
	if uid then
		local model = env.find(uid)
		local spots = model and model:GetAttribute("Dokonceno") and model:FindFirstChild("Mista")
		for _, spot in if spots then spots:GetChildren() else {} do
			if spot:GetAttribute("Druh") == "boat" then
				return spot.Position + Vector3.new(0, 3, 0)
			end
		end
		return nil
	end
	-- na kraj pozemku, co nejblíž příchodu
	local index = target:match("^pozemek:([1-4])$")
	local plot = index and island:FindFirstChild("Pozemek" .. index)
	local ground = plot and plot.PrimaryPart
	if not ground then
		return nil
	end
	local half = ground.Size / 2
	local best, bestDistance = nil, math.huge
	for _, offset in { Vector3.new(half.X + 4, 0, 0), Vector3.new(-half.X - 4, 0, 0), Vector3.new(0, 0, half.Z + 4), Vector3.new(0, 0, -half.Z - 4) } do
		local point = ground.CFrame:PointToWorldSpace(offset)
		local hit = workspace:Raycast(point + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0), groundRay)
		local distance = if arrival then (point - arrival.Position).Magnitude else 0
		if hit and hit.Material ~= Enum.Material.Water and distance < bestDistance then
			best, bestDistance = hit.Position + Vector3.new(0, 4, 0), distance
		end
	end
	return best
end
function env.travel(player: Player, target: string): boolean
	local now = os.clock()
	local goal = landing(target)
	if not goal or now - (lastTrip[player] or -10) < Hospodarstvi.boat.cooldown then
		return false
	end
	lastTrip[player] = now
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, goal, 3)
		if env.humanoid(player) and player:GetAttribute("NaZakladne") then
			player.Character:PivotTo(CFrame.new(goal))
		end
	end)
	return true
end

local gathering = Sber.new(env)
function env.discover(count: number, seconds: number): { Instance }
	return gathering:discover(count, seconds)
end
local using = Pouziti.new(env)
Most.start(function(player: Player): number
	return using:storageLimit(player.UserId)
end, function(player: Player)
	using:saving(player)
end)

-- Zdroje ---------------------------------------------------------------------------------------
local nodes = island:WaitForChild("Zdroje", math.huge)
for _, node in nodes:GetChildren() do
	gathering:addNode(node)
end
nodes.ChildAdded:Connect(function(node)
	task.defer(gathering.addNode, gathering, node)
end)
nodes.ChildRemoved:Connect(function(node)
	gathering:removeNode(node)
end)

baseEvent.OnServerEvent:Connect(function(player: Player, action: any, first: any, second: any, third: any)
	if action == "gather" then
		gathering:hit(player, first)
	elseif action == "use" and second == "rope" then
		if player:GetAttribute("NaZakladne") and gathering:mayHit(player) then
			gathering:craftRope(player)
		end
	elseif action == "use" then
		using:use(player, first, second, third)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	gathering:forget(player)
	using:forget(player)
	lastTrip[player] = nil
end)

-- Rychlost se musí vrátit hned při odchodu ze základny, ne až za vteřinu.
local function watch(player: Player)
	player:GetAttributeChangedSignal("NaZakladne"):Connect(function()
		using:applySpeed(player)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end

local beat = 0
while true do
	task.wait(1)
	beat += 1
	local ok, problem = pcall(function()
		gathering:tick()
		using:tickPlayers(Players:GetPlayers())
		if beat % 5 == 0 then
			using:tickBuildings(Players:GetPlayers())
			Most.refreshLimits(Players:GetPlayers())
		end
	end)
	if not ok then
		warn("[ZakladnaFunkce] " .. tostring(problem))
	end
end
