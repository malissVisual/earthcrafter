-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Co se dá vykopat a co nosí batoh. Hlínu bere lopata, všechno ostatní krumpáč.
-- value = cena jedné kostky, depth = od jaké hloubky, chance = šance, že kámen bude tahle ruda.
local Mineraly = {}

Mineraly.ORDER = { "hlina", "kamen", "uhli", "zelezo", "zlato", "diamant" }
Mineraly.LIST = {
	hlina = { name = "Dirt", value = 1, color = Color3.fromRGB(186, 130, 82) },
	kamen = { name = "Stone", value = 4, color = Color3.fromRGB(150, 146, 140) },
	uhli = { name = "Coal", value = 9, color = Color3.fromRGB(44, 42, 48), depth = 1, chance = 0.14 },
	zelezo = { name = "Iron", value = 16, color = Color3.fromRGB(214, 146, 112), depth = 2, chance = 0.09 },
	zlato = { name = "Gold", value = 45, color = Color3.fromRGB(255, 204, 58), depth = 4, chance = 0.04, shiny = true },
	diamant = { name = "Diamond", value = 140, color = Color3.fromRGB(110, 232, 255), depth = 5, chance = 0.012, shiny = true },
}

-- Vylosuje rudu pro kámen v hloubce y, nebo nil pro obyčejný kámen.
function Mineraly.roll(y: number): string?
	local dice = math.random()
	for index = #Mineraly.ORDER, 3, -1 do
		local id = Mineraly.ORDER[index]
		local def = Mineraly.LIST[id]
		if y >= def.depth then
			if dice < def.chance then
				return id
			end
			dice -= def.chance
		end
	end
	return nil
end

return Mineraly
