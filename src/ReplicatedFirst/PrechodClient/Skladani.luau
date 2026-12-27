-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Zrychlené stavění pro záběry z dronu: dílky padají shora na své místo, jeden za druhým. Jen u mě na obrazovce.
-- Používá ho Dron (uvítání) a KonecClient.Oblet (konec stavby).
local Skladani = {}

local LAND = 0.45 -- jak dlouho padá jeden dílek
local GONE = 0.3 -- jak dlouho odlétá

-- list = dílky v pořadí, v jakém přistanou. seconds = za jak dlouho stojí všechno, drop = z jaké výšky padají.
function Skladani.new(list: { Instance }, parent: Instance, seconds: number, drop: number, onLand: ((Vector3) -> ())?)
	local items = {}
	for index, root in list do
		local parts, goals = {}, {}
		local function add(part: Instance)
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				table.insert(parts, part)
				table.insert(goals, part.CFrame)
			end
		end
		add(root)
		for _, part in root:GetDescendants() do
			add(part)
		end
		if #parts > 0 then
			table.insert(items, { root = root, parts = parts, goals = goals, start = 0, state = -1 })
		end
	end
	for index, item in items do
		item.start = (index - 1) / #items * math.max(0, seconds - LAND)
	end

	local self = { count = #items }
	local function place(item: any, height: number)
		local frames = table.create(#item.goals)
		for i, goal in item.goals do
			frames[i] = goal + Vector3.new(0, height, 0)
		end
		workspace:BulkMoveTo(item.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- state: 0 = není vidět, 1 = stojí, mezi tím padá
	local function set(item: any, k: number, height: number)
		if item.state == k then
			return
		end
		local before = item.state
		item.state = k
		if k <= 0 then
			item.root.Parent = nil
			return
		end
		place(item, height)
		if item.root.Parent ~= parent then
			item.root.Parent = parent
		end
		if k >= 1 and before >= 0 and before < 1 and onLand then
			onLand(item.goals[1].Position)
		end
	end
	-- t = čas od začátku stavění. Vrací pořadí posledního dílku, který už letí.
	function self.build(t: number): number
		local last = 0
		for index, item in items do
			local k = math.clamp((t - item.start) / LAND, 0, 1)
			if k > 0 then
				last = index
			end
			-- dopad s malým odskokem
			local height = if k < 0.7 then drop * (1 - (k / 0.7) ^ 2) else math.sin((k - 0.7) / 0.3 * math.pi) * 0.35
			set(item, k, if k >= 1 then 0 else height)
		end
		return last
	end
	-- Rozebrání odshora: dílky vyletí nahoru a zmizí.
	function self.clear(t: number, time: number)
		for index, item in items do
			local k = math.clamp((t - (#items - index) / #items * math.max(0, time - GONE)) / GONE, 0, 1)
			set(item, 1 - k, drop * k * k)
		end
	end
	function self.destroy()
		for _, item in items do
			item.root:Destroy()
		end
		table.clear(items)
	end
	return self
end

return Skladani
