-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Vylepšení hráče a výplaty. Uzly stromu jsou ve StromData, co hráč vlastní, je v jeho atributu "Strom".
-- Tady se jen počítá výsledek, takže server i klient dostanou stejná čísla.
local StromData = require(script.Parent:WaitForChild("StromData"))

local Vylepseni = {}

Vylepseni.CELL_MONEY = 1 -- za kostku hlíny vysypanou do stroje
Vylepseni.PIECE_MONEY = 20 -- za každých PIECE_PARTS položených dílků
Vylepseni.PIECE_PARTS = 5
Vylepseni.ROCK_VALUE = 4 -- kámen má cenu tolika kostek hlíny
Vylepseni.CART_PRICE = 25000 -- kolečko v lobby (atribut hráče MaKolecko), schválně drahé

local MAX_WALK = 55 -- rychleji by hráč prolétával zdmi

-- Čtyři hlavní vlastnosti pro ikonku obchodu v menu. prices = ceny všech uzlů, které vlastnost zlepšují.
Vylepseni.ORDER = { "lopata", "ruce", "boty", "kolecko" }
Vylepseni.LIST = {
	lopata = { name = "Better Shovel", info = "Dig more dirt at once", prices = {} },
	batoh = { name = "Bigger Bag", info = "Carry more dirt before you empty it", prices = {} },
	ruce = { name = "Stronger Arms", info = "Carry more pieces at once", prices = {} },
	boty = { name = "Fast Boots", info = "Run faster", prices = {} },
	kolecko = { name = "Bigger Wheelbarrow", info = "Move more material at once", prices = {} },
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

function Vylepseni.workSpeed(player: Player): number
	return Vylepseni.value(player, "rychlost")
end

function Vylepseni.placeSpeed(player: Player): number
	return Vylepseni.value(player, "pokladani")
end

function Vylepseni.walkSpeed(player: Player): number
	return math.min(Vylepseni.value(player, "boty"), MAX_WALK)
end

return Vylepseni
