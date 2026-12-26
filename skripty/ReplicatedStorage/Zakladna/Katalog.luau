-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Všechny stavby základny. Novou přidáš jako ModuleScript do složky Plany, nic dalšího není potřeba (vzor je v STAVBA/ZADANI_ZAKLADNA.md).
local Suroviny = require(script.Parent.Suroviny)

local Katalog = {}
Katalog.GRID = 2 -- stavby se pokládají po 2 studech
-- points = kolik bodů základny je potřeba, aby se úroveň otevřela. Body dávají hotové stavby (plan.points).
Katalog.TIERS = {
	{ name = "BEGINNER", points = 0, color = Color3.fromRGB(120, 200, 95) },
	{ name = "ADVANCED", points = 60, color = Color3.fromRGB(84, 190, 235) },
	{ name = "EXPERT", points = 220, color = Color3.fromRGB(190, 120, 240) },
	{ name = "ENDGAME", points = 620, color = Color3.fromRGB(255, 176, 66) },
}

Katalog.LIST = {} :: { [string]: any }
Katalog.ORDER = {} :: { string }
Katalog.ERRORS = {} :: { string }

local function check(plan: any): string?
	for key, kind in { id = "string", name = "string", info = "string", tier = "number", order = "number", price = "number", points = "number", place = "string", stages = "table", upgrades = "table", build = "function" } do
		if typeof(plan[key]) ~= kind then
			return key .. " má být " .. kind
		end
	end
	if typeof(plan.size) ~= "Vector3" or not Katalog.TIERS[plan.tier] or (plan.place ~= "land" and plan.place ~= "shore") then
		return "size, tier nebo place je špatně"
	end
	for _, list in { plan.stages, plan.upgrades } do
		for _, stage in list do
			for id, count in stage.need do
				if not Suroviny.LIST[id] or count < 1 or count % 1 ~= 0 then
					return "neznámá surovina " .. id
				end
			end
		end
	end
	return nil
end

-- Chybný plán hru neshodí, jen se nezařadí a napíše se do ERRORS.
for _, module in script.Parent:WaitForChild("Plany"):GetChildren() do
	if module:IsA("ModuleScript") then
		local ok, plan = pcall(require, module)
		local problem = if ok then check(plan) else tostring(plan)
		if problem then
			table.insert(Katalog.ERRORS, module.Name .. ": " .. problem)
			warn("[Zakladna] plán " .. module.Name .. ": " .. problem)
		else
			Katalog.LIST[plan.id] = plan
			table.insert(Katalog.ORDER, plan.id)
		end
	end
end
table.sort(Katalog.ORDER, function(a, b)
	local first, second = Katalog.LIST[a], Katalog.LIST[b]
	if first.tier ~= second.tier then
		return first.tier < second.tier
	end
	return first.order < second.order
end)

function Katalog.tierFor(points: number): number
	local best = 1
	for tier, def in Katalog.TIERS do
		if points >= def.points then
			best = tier
		end
	end
	return best
end

function Katalog.work(need: { [string]: number }): number
	local sum = 0
	for _, count in need do
		sum += count
	end
	return sum
end

return Katalog
