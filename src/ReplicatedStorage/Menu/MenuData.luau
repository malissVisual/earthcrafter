-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Spiny, vybavení, denní odměny a nastavení. Ceny a výhry se mění tady.
-- Vylepšení (lopata, ruce, boty) jsou v ReplicatedStorage.Vylepseni.
local MenuData = {}

-- Spin se platí jen penězi vydělanými ve hře. Kdyby šly peníze nebo spiny kupovat za Robuxy,
-- musí se nejdřív hlídat PolicyService (ArePaidRandomItemsRestricted).
MenuData.SPIN_ON = false -- Lucky Spin je dočasně vypnutý (přání uživatele), true = zase zapnout
MenuData.SPIN_PRICE = 750
MenuData.SPIN_TIME = 3.6 -- jak dlouho se točí
-- chance jsou procenta a dohromady dávají 100
MenuData.PRIZES = {
	{ name = "100 coins", icon = "penize", money = 100, chance = 34.5 },
	{ name = "250 coins", icon = "penize", money = 250, chance = 34 },
	{ name = "500 coins", icon = "penize", money = 500, chance = 18 },
	{ name = "1000 coins", icon = "penize", money = 1000, chance = 8 },
	{ name = "2 spins", icon = "spin", spins = 2, chance = 5 },
	{ name = "Skill Point", icon = "crown", points = 1, chance = 0.5 }, -- bod do Upgrade Tree, hlavní výhra
}

-- Lopaty za levely. Nevybírají se, hráč má nasazenou tu s největším bonusem.
-- bonus = o kolik víc peněz za kopání a stavění, level = na kterém levelu se odemkne
MenuData.GEAR = {
	obycejna = { name = "Basic Shovel", bonus = 0, level = 1 },
	medena = { name = "Copper Shovel", bonus = 0.1, level = 3, color = Color3.fromRGB(214, 122, 74) },
	diamantova = { name = "Diamond Shovel", bonus = 0.25, level = 8, color = Color3.fromRGB(104, 220, 240) },
	ohniva = { name = "Fire Shovel", bonus = 0.5, level = 15, color = Color3.fromRGB(255, 92, 40) },
	zlata = { name = "Golden Shovel", bonus = 0.35, color = Color3.fromRGB(255, 206, 60) }, -- už se nedá získat, zůstává těm, kdo ji vyhráli ve spinu
}

-- XP a levely. Level nemá strop, stránka v menu ukazuje prvních LEVELS_SHOWN.
-- finish = za dostavění podle hvězd stavby (kdo v kole pracoval). XP za práci dostane celá parta, viz MenuServer.
MenuData.XP = { dig = 1, piece = 15, finish = { 300, 600, 1000, 1500, 2200 } } -- za kostku, za položený kus, za dostavění
MenuData.LEVELS_SHOWN = 50

-- Kolik XP je potřeba z levelu na další. První level přijde hned po tutoriálu, pak je to čím dál větší grind (přání majitele).
local FIRST_LEVELS = { 200, 400, 650, 950, 1250, 1500 }
function MenuData.xpNeeded(level: number): number
	return FIRST_LEVELS[level] or 300 + 250 * (level - 1)
end

-- Kolik XP má hráč celkem od začátku.
function MenuData.xpTotal(level: number, xp: number): number
	for done = 1, level - 1 do
		xp += MenuData.xpNeeded(done)
	end
	return xp
end

-- Co hráč dostane, když na level dojde.
function MenuData.levelReward(level: number): { money: number, spins: number, gear: string? }
	local unlocked = nil
	for id, gear in MenuData.GEAR do
		if gear.level == level and level > 1 then
			unlocked = id
		end
	end
	return { money = 50 + 25 * level, spins = if MenuData.SPIN_ON and level % 3 == 0 then 1 else 0, gear = unlocked }
end

-- Bez spinů, dokud je Lucky Spin vypnutý (přání majitele).
MenuData.DAILY = {
	{ money = 100 }, { money = 200 }, { money = 300 }, { money = 400 }, { money = 600 }, { money = 800 }, { money = 1500 },
}

MenuData.FOV = 85 -- úhel pohledu, stejný pro všechny (majitel ho v nastavení nechce)
-- Hudba (výběr majitele 2026-12-27): Happy Feet, Cool Vibes, Up by the Stream, Parks And Forests, Gentleness. Hrají v náhodném pořadí.
MenuData.MUSIC = { "1839863144", "1840684529", "1841536894", "1835845980", "1845441999" }
MenuData.MUSIC_GAIN = { 1.02, 0.98, 0.65, 0.77, 1.33 } -- vyrovnání hlasitosti skladeb, stejné pořadí jako MUSIC
MenuData.MUSIC_VOLUME = 0.5 -- hlasitost při 100 %

MenuData.SETTINGS_ORDER = { "hudba", "velikost", "stiny", "zvuky" }
MenuData.SETTINGS = {
	velikost = { name = "UI Size", info = "Icons and panels on screen", values = { 0.85, 1, 1.2 }, labels = { "Small", "Medium", "Large" }, default = 2 },
	-- min a max = posuvník v procentech, ukládá se přímo číslo
	hudba = { name = "Music", info = "Music volume", min = 0, max = 100, default = 50 },
	stiny = { name = "Shadows", info = "Turn off if the game lags", values = { true, false }, labels = { "On", "Off" }, default = 1 },
	zvuky = { name = "Menu sounds", info = "Clicks and pops in the menu", values = { true, false }, labels = { "On", "Off" }, default = 1 },
}

return MenuData
