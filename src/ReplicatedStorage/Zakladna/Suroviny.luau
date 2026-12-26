-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Suroviny na základnu. Kolik jich hráč má, je v atributu Sur_<id>. Mění je jen server.
local Suroviny = {}

Suroviny.ORDER = { "bamboo", "wood", "leaves", "stone", "clay", "rope", "brick", "iron" }
Suroviny.LIST = {
	bamboo = { name = "Bamboo", icon = "🎋", color = Color3.fromRGB(222, 178, 92) },
	wood = { name = "Wood", icon = "🪵", color = Color3.fromRGB(150, 98, 54) },
	leaves = { name = "Leaves", icon = "🌿", color = Color3.fromRGB(86, 158, 62) },
	stone = { name = "Stone", icon = "🪨", color = Color3.fromRGB(150, 146, 140) },
	clay = { name = "Clay", icon = "🟤", color = Color3.fromRGB(190, 104, 66) },
	rope = { name = "Rope", icon = "🪢", color = Color3.fromRGB(206, 178, 124) },
	brick = { name = "Bricks", icon = "🧱", color = Color3.fromRGB(196, 84, 58) },
	iron = { name = "Iron", icon = "⛓️", color = Color3.fromRGB(150, 160, 176) },
}
Suroviny.START_LIMIT = 150 -- kolik se vejde bez skladu, od každé suroviny

function Suroviny.get(player: Player, id: string): number
	return player:GetAttribute("Sur_" .. id) or 0
end

return Suroviny
