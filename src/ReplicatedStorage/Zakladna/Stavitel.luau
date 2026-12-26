-- Z plánu stavby (ReplicatedStorage.Zakladna.Plany) vyrobí dílky rozdělené po fázích. Používá ho server i průhledný náhled.
-- Souřadnice v plánu: počátek = střed půdorysu na zemi, y nahoru, PŘEDEK je -Z.
local Dily = require(script.Parent.Dily)

local Stavitel = {}
Stavitel.__index = Stavitel

export type Space = { frame: CFrame, size: Vector3 }
export type Stage = { name: string, pieces: { Instance }, digs: { Space }, waters: { Space } }

-- Od téhle chvíle patří všechno do fáze n.
function Stavitel:stage(n: number)
	self.current = self.stages[n] or error("Plán nemá fázi " .. n)
end

-- Dílek ze stavebnice. frame = střed krabice dílku.
function Stavitel:add(id: string, frame: CFrame, size: Vector3?, color: Color3?): Model
	local model = Dily.make(id, self.origin * frame, size, color)
	table.insert(self.current.pieces, model)
	return model
end

-- Obyčejný kvádr, jen na výplně, které ve stavebnici nejsou.
function Stavitel:box(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	local part = Instance.new("Part")
	part.Name = "Vypln"
	part.Anchored = true
	part.Size, part.CFrame, part.Color = size, self.origin * frame, color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = solid ~= false
	part.CanTouch = false
	table.insert(self.current.pieces, part)
	return part
end

-- Vykopaný prostor v terénu a voda v terénu (střed, velikost; dělitelné 4 vypadá nejlíp).
function Stavitel:dig(center: Vector3, size: Vector3)
	table.insert(self.current.digs, { frame = self.origin * CFrame.new(center), size = size })
end
function Stavitel:water(center: Vector3, size: Vector3)
	table.insert(self.current.waters, { frame = self.origin * CFrame.new(center), size = size })
end

-- Místo, kde se dá stavba používat (postel, truhla, prut...). Čte ho ZakladnaFunkce.
function Stavitel:use(kind: string, frame: CFrame)
	table.insert(self.uses, { kind = kind, frame = self.origin * frame })
end

-- level 0 = základní stavba, 1.. = i s vylepšeními. Každé vylepšení je další fáze za základními.
function Stavitel.make(plan: any, origin: CFrame, level: number?): { stages: { Stage }, uses: { { kind: string, frame: CFrame } } }
	local self = setmetatable({ origin = origin, stages = {}, uses = {}, current = nil }, Stavitel)
	local function addStage(name: string)
		table.insert(self.stages, { name = name, pieces = {}, digs = {}, waters = {} })
	end
	for _, stage in plan.stages do
		addStage(stage.name)
	end
	self:stage(1)
	plan.build(self)
	for index = 1, math.min(level or 0, #plan.upgrades) do
		addStage(plan.upgrades[index].name)
		self:stage(#self.stages)
		plan.upgrades[index].build(self)
	end
	return { stages = self.stages, uses = self.uses }
end

return Stavitel
