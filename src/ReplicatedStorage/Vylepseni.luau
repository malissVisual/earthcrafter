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

-- Stejný strom se počítá jen jednou, hodnoty se čtou i každý snímek. Klíč = "Strom" + "StromRanky" (stupně II a III) + "StromOdemceno" (odemčené, nekoupené).
type Tree = { owned: { [string]: boolean }, ranks: { [string]: number }, unlocked: { [string]: number }, values: { [string]: number } }
local cache: { [string]: Tree } = {}
local cached = 0
local function treeOf(player: Player): Tree
	local text = player:GetAttribute("Strom") or ""
	local rankText = player:GetAttribute("StromRanky") or ""
	local unlockText = player:GetAttribute("StromOdemceno") or ""
	local key = text .. "|" .. rankText .. "|" .. unlockText
	local tree = cache[key]
	if not tree then
		if cached > 200 then
			table.clear(cache)
			cached = 0
		end
		local owned = StromData.decode(text)
		local ranks = StromData.decodeRanks(rankText)
		tree = { owned = owned, ranks = ranks, unlocked = StromData.decodeUnlocked(unlockText), values = StromData.sum(owned, ranks) }
		cache[key] = tree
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

-- Stupně II a III. Tabulka je společná, nesmí se měnit.
function Vylepseni.ranks(player: Player): { [string]: number }
	return treeOf(player).ranks
end

-- Stupeň uzlu: 0 = nemá, 1..node.maxRank.
function Vylepseni.rank(player: Player, nodeId: string): number
	local tree = treeOf(player)
	return StromData.rankOf(tree.owned, tree.ranks, nodeId)
end

-- Kolik stupňů pro danou vlastnost už hráč má (tečky v menu, atributy Up_<id>).
function Vylepseni.level(player: Player, id: string): number
	local tree = treeOf(player)
	local count = 0
	for owned in tree.owned do
		local node = StromData.BY_ID[owned]
		if node then
			for rank = 1, StromData.rankOf(tree.owned, tree.ranks, owned) do
				if (node.rankEffects[rank] or node.effects)[id] then
					count += 1
				end
			end
		end
	end
	return count
end

-- Cena nejlevnějšího uzlu (nebo stupně), který jde pro tuhle vlastnost hned koupit, nebo nil.
function Vylepseni.nextPrice(player: Player, id: string): number?
	local tree = treeOf(player)
	local node = StromData.cheapest(tree.owned, id, tree.ranks)
	return if node then node.price else nil
end

-- Kolik z práce pro uzel má hráč hotovo. Práce už nákup neblokuje, jen se počítá.
function Vylepseni.workOn(player: Player, node: any): number
	return StromData.workOn(treeOf(player).owned, node, player:GetAttribute("Prace_" .. (node.branch or "")) or 0)
end

-- Který stupeň uzlu by hráč koupil teď (nil = už má všechny, nebo uzel není na řadě) a od kterého levelu.
function Vylepseni.nextRank(player: Player, node: any): (number?, number)
	local tree = treeOf(player)
	local rank = StromData.nextRank(tree.owned, tree.ranks, node)
	return rank, if rank then StromData.levelFor(node, rank) else 0
end

-- Nejvyšší odemčený stupeň uzlu (0 = nic). Když je vyšší než Vylepseni.rank, čeká na koupi za mince.
function Vylepseni.unlocked(player: Player, nodeId: string): number
	local tree = treeOf(player)
	return StromData.unlockedRank(tree.owned, tree.ranks, tree.unlocked, nodeId)
end

-- Cena další akce v mincích, když je další stupeň odemčený a nekoupený. Jinak nil (další akce je odemčení bodem, nebo nic).
function Vylepseni.coinPrice(player: Player, nodeId: string): number?
	local node = StromData.BY_ID[nodeId]
	local tree = treeOf(player)
	if not node then
		return nil
	end
	local bought = StromData.rankOf(tree.owned, tree.ranks, nodeId)
	local open = StromData.unlockedRank(tree.owned, tree.ranks, tree.unlocked, nodeId)
	return if open > bought then StromData.coinPrice(node, open) else nil
end

-- Peníze hráče (leaderstats Money, vidí je server i klient).
function Vylepseni.money(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local money = stats and stats:FindFirstChild("Money")
	return if money and money:IsA("ValueBase") then (money :: any).Value else 0
end

-- Jde s uzlem hned něco udělat? Druhá hodnota říká co, nebo proč ne:
-- "unlock" (odemknout bodem), "buy" (odemčený stupeň koupit za mince), "coins" (odemčeno, chybí mince),
-- "max" (má všechny stupně), "locked" (nejdřív soused), "level", "poor" (chybí body na odemčení).
function Vylepseni.canBuy(player: Player, node: any): (boolean, string)
	local price = Vylepseni.coinPrice(player, node.id)
	if price then
		if Vylepseni.money(player) < price then
			return false, "coins"
		end
		return true, "buy"
	end
	local rank, level = Vylepseni.nextRank(player, node)
	if not rank then
		return false, if treeOf(player).owned[node.id] then "max" else "locked"
	elseif level > (player:GetAttribute("Uroven") or 1) then
		return false, "level"
	elseif node.price > (player:GetAttribute("Pointy") or 0) then
		return false, "poor"
	end
	return true, "unlock"
end

-- Co udělá nákup dalšího stupně uzlu: { { stat, name, before, after, show, beforeText, afterText } }. Prázdné, když už není co koupit.
-- show = funkce vlastnosti (číslo -> text pro hráče). Pořadí je stabilní (podle jména vlastnosti).
function Vylepseni.preview(player: Player, nodeId: string): { { stat: string, name: string, before: number, after: number, show: (number) -> string, beforeText: string, afterText: string } }
	local node = StromData.BY_ID[nodeId]
	local tree = treeOf(player)
	local rank = node and StromData.nextRank(tree.owned, tree.ranks, node)
	local list = {}
	if not node or not rank then
		return list
	end
	local owned, ranks = table.clone(tree.owned), table.clone(tree.ranks)
	owned[nodeId] = true
	if rank >= 2 then
		ranks[nodeId] = rank
	end
	local after = StromData.sum(owned, ranks)
	for stat in node.rankEffects[rank] or node.effects do
		local def = StromData.STATS[stat]
		if def then
			local before = tree.values[stat]
			table.insert(list, { stat = stat, name = def.name, before = before, after = after[stat], show = def.show, beforeText = def.show(before), afterText = def.show(after[stat]) })
		end
	end
	table.sort(list, function(a, b)
		return a.stat < b.stat
	end)
	return list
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
