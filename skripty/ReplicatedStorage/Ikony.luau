-- Naše ikonky vyrenderované v Blenderu. Jsou po 16 na jednom obrázku (4 x 4, každá 256 px).
-- Použití: if Ikony.has(id) then Ikony.apply(imageLabel, id) end
local Ikony = {}

-- true = nové ikonky (2026-12-26), false = přesně ty původní. Stejný přepínač je v Menu.Obrazky.
local NOVE_IKONY = true

local CELL = 256
-- list_1.png až list_4.png z C:\Users\malis\STAVBA\ikony
Ikony.SHEETS = {
	"rbxassetid://122251969470682",
	"rbxassetid://94884452815932",
	"rbxassetid://89158367622980",
	"rbxassetid://93895137899627",
}
-- Pořadí ikonek na obrázcích, po řádcích, 16 na jednom.
local ORDER = [[
	start coins branch_dig branch_build branch_carry branch_money branch_wild shovel
	copper_shovel fire_shovel diamond_shovel work_glove strong_arm bag giant_backpack pickaxe
	rock_crusher ore_rock mole trowel contract tape_measure workbench hard_hat
	crane saw hammer workshop gift camera money_sack builder_drone
	fireworks bucket plank_stack sneakers boots super_strength wheelbarrow rocket_wheelbarrow
	monster_wheelbarrow spring double_jump supply_drop moon_boots price_tag funnel crown
	dirt_tycoon gem magnet golden_hammer piggy_bank mother_lode golden_handshake energy_drink
	hot_pepper helmet_lamp time_warp lucky_clover dynamite team_spirit earthquake rainbow
]]
Ikony.MAP = {} :: { [string]: { number } } -- id = { číslo obrázku od 1, sloupec od 0, řádek od 0 }
local index = 0
for id in ORDER:gmatch("%S+") do
	Ikony.MAP[id] = { index // 16 + 1, index % 4, index % 16 // 4 }
	index += 1
end

-- Nové ikonky Upgrade Tree (zdroj: TestLobby/blender/ui_icons.py). Přepíšou jen vyjmenovaná id, ostatní zůstávají původní.
if NOVE_IKONY then
	local first = #Ikony.SHEETS
	table.insert(Ikony.SHEETS, "rbxassetid://92953780933250")
	table.insert(Ikony.SHEETS, "rbxassetid://133633067214849")
	table.insert(Ikony.SHEETS, "rbxassetid://82235321572112")
	local NEW_ORDER = [[
		start branch_dig branch_carry branch_build branch_money bag shovel work_glove
		copper_shovel strong_arm diamond_shovel giant_backpack pickaxe rock_crusher plank_stack sneakers
		boots super_strength wheelbarrow monster_wheelbarrow trowel tape_measure crane saw
		workshop bucket price_tag funnel dirt_tycoon contract golden_hammer money_sack
	]]
	index = 0
	for id in NEW_ORDER:gmatch("%S+") do
		Ikony.MAP[id] = { first + index // 16 + 1, index % 4, index % 16 // 4 }
		index += 1
	end
	-- poslední obrázek má jen dvě ikonky vedle sebe
	Ikony.MAP.crown = { first + 3, 0, 0 }
	Ikony.MAP.coins = { first + 3, 1, 0 }
end

function Ikony.has(id: string): boolean
	local place = Ikony.MAP[id]
	return place ~= nil and Ikony.SHEETS[place[1]] ~= nil
end

function Ikony.apply(image: ImageLabel | ImageButton, id: string): boolean
	if not Ikony.has(id) then
		return false
	end
	local place = Ikony.MAP[id]
	image.Image = Ikony.SHEETS[place[1]]
	image.ImageRectSize = Vector2.new(CELL, CELL)
	image.ImageRectOffset = Vector2.new(place[2] * CELL, place[3] * CELL)
	image.ScaleType = Enum.ScaleType.Fit
	return true
end

return Ikony
