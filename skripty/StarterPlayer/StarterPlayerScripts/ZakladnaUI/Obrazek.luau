-- Plán stavby jako seznam dílků a jeho 3D obrázky do karet. Dílky se vyrábí po kouskách, ať se hra na mobilu nezasekne.
local RunService = game:GetService("RunService")
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)

local Obrazek = {}
local BUDGET = 0.003 -- kolik sekund snímku smí výroba zabrat
local TURF, CLAY, WATER = Color3.fromRGB(98, 170, 66), Color3.fromRGB(176, 92, 58), Color3.fromRGB(54, 196, 214)

export type Popis = { id: string, frame: CFrame, size: Vector3?, color: Color3? }
export type Prace = { stop: boolean, run: (Prace) -> () }

-- Fronta práce: vždy běží jen jedna, důležitá předběhne ostatní. Když je prázdná, nic neběží.
local queue: { Prace } = {}
local running, sliceStart = false, 0
function Obrazek.fronta(run: (Prace) -> (), first: boolean?): Prace
	local job = { stop = false, run = run }
	table.insert(queue, if first then 1 else #queue + 1, job)
	if not running then
		running = true
		task.spawn(function()
			while #queue > 0 do
				RunService.Heartbeat:Wait()
				sliceStart = os.clock()
				local current = table.remove(queue, 1) :: Prace
				if not current.stop then
					local ok, problem = pcall(current.run, current)
					if not ok then
						warn("[Zakladna] náhled: " .. tostring(problem))
					end
				end
			end
			running = false
		end)
	end
	return job
end
-- Volá se mezi dílky. Vrátí false, když už výsledek nikdo nechce.
function Obrazek.dal(job: Prace): boolean
	if os.clock() - sliceStart > BUDGET then
		RunService.Heartbeat:Wait()
		sliceStart = os.clock()
	end
	return not job.stop
end

-- Stejný stavitel jako na serveru, jen místo výroby dílku zapíše, co a kam patří (souřadnice plánu).
local records: { [string]: any } = {}
function Obrazek.zaznam(plan: any): any
	if records[plan.id] then
		return records[plan.id]
	end
	local Stavitel = Stav.modul("Stavitel")
	local Zapis = setmetatable({}, { __index = Stavitel })
	Zapis.__index = Zapis
	function Zapis:add(id: string, frame: CFrame, size: Vector3?, color: Color3?)
		table.insert(self.current.pieces, { id = id, frame = frame, size = size, color = color })
		return Instance.new("Model")
	end
	local self = setmetatable({ origin = CFrame.identity, stages = {}, uses = {}, current = nil }, Zapis) :: any
	for _, list in { plan.stages, plan.upgrades } do
		for _, stage in list do
			table.insert(self.stages, { name = stage.name, pieces = {}, digs = {}, waters = {} })
		end
	end
	self:stage(1)
	plan.build(self)
	for index, upgrade in plan.upgrades do
		self:stage(#plan.stages + index)
		upgrade.build(self)
	end
	records[plan.id] = self
	return self
end

-- Dílek podle zápisu, bez světel, ohně, neviditelných kvádrů a kolizí. Vrátí jeho viditelné části.
function Obrazek.casti(piece: any): { BasePart }
	local parts = {}
	local function take(part: BasePart)
		part.Anchored, part.CastShadow = true, false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		table.insert(parts, part)
	end
	if typeof(piece) == "Instance" then -- výplň z b:box
		take(piece:Clone())
		return parts
	end
	local ok, model = pcall(Stav.modul("Dily").make, piece.id, piece.frame, piece.size, piece.color)
	if ok then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				take(part)
			end
		end
		for _, part in parts do
			part.Parent = nil
		end
		model:Destroy()
	end
	return parts
end

-- Obrázek ---------------------------------------------------------------------------------
local function block(view: Instance, size: Vector3, position: Vector3, color: Color3, transparency: number?)
	Styl.make("Part", view, {
		Anchored = true, Size = size, CFrame = CFrame.new(position), Color = color,
		Transparency = transparency or 0, Material = Enum.Material.SmoothPlastic,
	})
end

local function digBox(record: any, stages: number): (Vector3?, Vector3?)
	local low, high = nil, nil
	for index = 1, stages do
		for _, space in record.stages[index].digs do
			local a, b = space.frame.Position - space.size / 2, space.frame.Position + space.size / 2
			low = if low then low:Min(a) else a
			high = if high then high:Max(b) else b
		end
	end
	return low, high
end
Obrazek.vykop = digBox

-- Země pod stavbou. U podzemních staveb je to řez: zadní a vzdálenější stěna z hlíny, předek otevřený.
local function ground(view: Instance, plan: any, low: Vector3?, high: Vector3?)
	local x, z = plan.size.X / 2 + 1.5, plan.size.Z / 2 + 1.5
	if low and high then
		local deep = -low.Y + 1
		low, high = Vector3.new(math.max(low.X, -x + 1), 0, math.max(low.Z, -z + 1)), Vector3.new(math.min(high.X, x - 1), 0, math.min(high.Z, z - 1))
		block(view, Vector3.new(x * 2, deep, z - high.Z), Vector3.new(0, -deep / 2, (z + high.Z) / 2), CLAY)
		block(view, Vector3.new(low.X + x, deep, high.Z + z), Vector3.new((low.X - x) / 2, -deep / 2, (high.Z - z) / 2), CLAY)
		block(view, Vector3.new(high.X - low.X, 1, high.Z + z), Vector3.new((low.X + high.X) / 2, 0.4 - deep, (high.Z - z) / 2), CLAY)
		block(view, Vector3.new(x * 2, 0.5, z - high.Z), Vector3.new(0, 0.05, (z + high.Z) / 2), TURF)
		block(view, Vector3.new(low.X + x, 0.5, high.Z + z), Vector3.new((low.X - x) / 2, 0.05, (high.Z - z) / 2), TURF)
		return
	end
	local shore = plan.place == "shore"
	local length = if shore then z else z * 2
	local middle = if shore then z / 2 else 0
	block(view, Vector3.new(x * 2, 0.6, length), Vector3.new(0, -0.31, middle), TURF)
	block(view, Vector3.new(x * 2 - 0.3, 1.6, length - 0.3), Vector3.new(0, -1.35, middle), CLAY)
	if shore then
		block(view, Vector3.new(x * 2, 0.6, z), Vector3.new(0, -1.9, -z / 2), WATER)
	end
end

-- Kamera zprava zepředu, tak daleko, aby se celá krabice vešla.
local function aim(camera: Camera, low: Vector3, high: Vector3, look: Vector3, aspect: number)
	local center = (low + high) / 2
	local frame = CFrame.lookAt(center + look, center)
	local tanV = math.tan(math.rad(camera.FieldOfView / 2))
	local distance = 0
	for corner = 0, 7 do
		local point = Vector3.new(if corner % 2 == 0 then low.X else high.X, if corner // 2 % 2 == 0 then low.Y else high.Y, if corner // 4 == 0 then low.Z else high.Z)
		local p = frame.Rotation:PointToObjectSpace(point - center)
		distance = math.max(distance, math.abs(p.X) / (tanV * aspect) + p.Z, math.abs(p.Y) / tanV + p.Z)
	end
	camera.CFrame = CFrame.lookAt(center + look.Unit * distance * 1.02, center)
end

-- Nakreslí stavbu do ViewportFrame. level = kolik vylepšení ukázat.
function Obrazek.kresli(view: ViewportFrame, plan: any, level: number?): Prace
	return Obrazek.fronta(function(job)
		local record = Obrazek.zaznam(plan)
		local stages = #plan.stages + (level or 0)
		local low, high = digBox(record, stages)
		view.Ambient, view.LightColor = Color3.fromRGB(168, 168, 176), Color3.fromRGB(255, 240, 212)
		view.LightDirection = Vector3.new(-0.55, -1, 0.7)
		local camera = view.CurrentCamera or Styl.make("Camera", view, { FieldOfView = 24 })
		view.CurrentCamera = camera
		local x, z = plan.size.X / 2, plan.size.Z / 2
		aim(camera, Vector3.new(-x - 1.5, if low then low.Y - 1 else -2.2, -z - 1.5), Vector3.new(x + 1.5, plan.size.Y, z + 1.5), if low then Vector3.new(0.62, 0.95, -1) else Vector3.new(0.62, 0.52, -1), view.AbsoluteSize.X / math.max(1, view.AbsoluteSize.Y))
		ground(view, plan, low, high)
		local lights = Stav.modul("Dily").LIGHTS
		for index = 1, stages do
			for _, space in record.stages[index].waters do
				block(view, space.size, space.frame.Position, WATER, 0.25)
			end
			for _, piece in record.stages[index].pieces do
				if not Obrazek.dal(job) then
					return
				end
				local frame: CFrame = if typeof(piece) == "Instance" then piece.CFrame else piece.frame
				-- přední stěny pod zemí by zakryly, co je uvnitř
				local hides = low ~= nil and high ~= nil and frame.Y < 0 and (piece.id == "clay_wall" or piece.id == "stone_wall") and (frame.Z < low.Z + 2 or frame.X > high.X - 2)
				if hides then
					continue
				end
				for _, part in Obrazek.casti(piece) do
					part.Parent = view
				end
				local light = typeof(piece) ~= "Instance" and lights[piece.id]
				if light and light.fire then
					-- plamen: oranžová kapka a před ní menší žlutá
					local size = 0.4 + light.fire * 0.5
					for index, color in { Color3.fromRGB(255, 122, 28), Color3.fromRGB(255, 214, 74) } do
						local small = if index == 1 then 1 else 0.6
						local at = (frame * CFrame.new(light.at)).Position + Vector3.new(0.3, -0.25 * size, -0.45) * (if index == 1 then 0 else size)
						local flame = Styl.make("Part", view, { Anchored = true, Size = Vector3.new(size, size * 1.9, size) * small, CFrame = CFrame.new(at + Vector3.new(0, size * 0.4, 0)), Color = color, Material = Enum.Material.SmoothPlastic })
						Styl.make("SpecialMesh", flame, { MeshType = Enum.MeshType.Sphere })
					end
				end
			end
		end
	end)
end

-- Zahodí obrázek, který není vidět (šetří paměť mobilů).
function Obrazek.smaz(view: ViewportFrame)
	view:ClearAllChildren()
	view.CurrentCamera = nil
end

return Obrazek
