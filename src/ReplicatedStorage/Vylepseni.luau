-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Vylepšení hráče a výplaty. Uzly stromu jsou ve StromData, co hráč vlastní, je v jeho atributu "Strom".
-- Tady se jen počítá výsledek, takže server i klient dostanou stejná čísla.
local StromData = require(script.Parent:WaitForChild("StromData"))

local Vylepseni = {}

Vylepseni.CELL_MONEY = 1 -- za kostku hlíny dohromady
Vylepseni.DIG_SHARE = 0.8 -- tolik z toho hráč dostane hned při kopání, zbytek až u stroje (přání majitele)
Vylepseni.WORK_MONEY = 2 -- za úder na pracovním stole
Vylepseni.PIECE_MONEY = 30 -- za PIECE_PARTS položených dílků, vyplácí se po jednom. Tolik je i za kbelík vody
Vylepseni.PIECE_PARTS = 5
Vylepseni.ROCK_VALUE = 4 -- kámen má cenu tolika kostek hlíny

local MAX_WALK = 55 -- rychleji by hráč prolétával zdmi
local BIG_DIG, MAX_RADIUS = 1.3, 4.6 -- velké kopnutí (uzel Power Dig) má o tolik větší poloměr, objem je dvojnásobný

-- Hlavní vlastnosti pro ikonku obchodu v menu. prices = ceny všech uzlů, které vlastnost zlepšují.
Vylepseni.ORDER = { "lopata", "ruce", "boty" }
Vylepseni.LIST = {
	lopata = { name = "Better Shovel", info = "Dig more dirt at once", prices = {} },
	batoh = { name = "Bigger Bag", info = "Carry more dirt before you empty it", prices = {} },
	ruce = { name = "Stronger Arms", info = "Carry more pieces at once", prices = {} },
	boty = { name = "Fast Boots", info = "Run faster", prices = {} },
} :: { [string]: { name: string, info: string, prices: { number } } }
for id, def in Vylepseni.LIST do
	for _, node in StromData.NODES do
		if node.effects[id] then
			table.insert(def.prices, node.price)
		end
	end
	table.sort(def.prices)
end

-- Stejný strom se počítá jen jednou, hodnoty se čtou i každý snímek.
type Tree = { owned: { [string]: boolean }, values: { [string]: number } }
local cache: { [string]: Tree } = {}
local cached = 0
local function treeOf(player: Player): Tree
	local text = player:GetAttribute("Strom") or ""
	local tree = cache[text]
	if not tree then
		if cached > 200 then
			table.clear(cache)
			cached = 0
		end
		local owned = StromData.decode(text)
		tree = { owned = owned, values = StromData.sum(owned) }
		cache[text] = tree
		cached += 1
	end
	return tree
end

-- Vlastněné uzly. Tabulka je společná, nesmí se měnit.
function Vylepseni.owned(player: Player): { [string]: boolean }
	return treeOf(player).owned
end

function Vylepseni.value(player: Player, id: string): number
	return treeOf(player).values[id]
end

-- Kolik uzlů pro danou vlastnost už hráč má.
function Vylepseni.level(player: Player, id: string): number
	local count = 0
	for owned in treeOf(player).owned do
		local node = StromData.BY_ID[owned]
		if node and node.effects[id] then
			count += 1
		end
	end
	return count
end

-- Cena nejlevnějšího uzlu, který jde pro tuhle vlastnost hned koupit, nebo nil.
function Vylepseni.nextPrice(player: Player, id: string): number?
	local node = StromData.cheapest(treeOf(player).owned, id)
	return if node then node.price else nil
end

-- Kolik z práce pro uzel má hráč hotovo.
function Vylepseni.workOn(player: Player, node: any): number
	return StromData.workOn(treeOf(player).owned, node, player:GetAttribute("Prace_" .. (node.branch or "")) or 0)
end

-- Jde uzel hned koupit?
function Vylepseni.canBuy(player: Player, node: any): boolean
	return node.price <= (player:GetAttribute("Pointy") or 0)
		and node.level <= (player:GetAttribute("Uroven") or 1)
		and StromData.isOpen(treeOf(player).owned, node)
		and Vylepseni.workOn(player, node) >= node.work
end

function Vylepseni.workSpeed(player: Player): number
	return Vylepseni.value(player, "rychlost") * (player:GetAttribute("BuffPrace") or 1) -- série a parta, viz modul Buffy
end

-- Poloměr a síla příštího kopnutí. Klient podle toho kreslí označení, takže velké kopnutí je vidět dopředu.
function Vylepseni.digRadius(player: Player, isRock: boolean): number
	local radius = Vylepseni.value(player, if isRock then "skala" else "lopata")
	return math.min(if player:GetAttribute("BuffSilny") then radius * BIG_DIG else radius, MAX_RADIUS)
end

function Vylepseni.digPower(player: Player): number
	return Vylepseni.value(player, "uder") + (if player:GetAttribute("BuffSilny") then 1 else 0)
end

function Vylepseni.placeSpeed(player: Player): number
	return Vylepseni.value(player, "pokladani") * (player:GetAttribute("BuffKlad") or 1)
end

function Vylepseni.walkSpeed(player: Player): number
	local loaded = if player:GetAttribute("Carry") then 1 + Vylepseni.value(player, "nesu") else 1
	return math.min(Vylepseni.value(player, "boty") * loaded * (player:GetAttribute("BuffBeh") or 1), MAX_WALK)
end

return Vylepseni
