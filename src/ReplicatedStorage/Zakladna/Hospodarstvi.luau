-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Všechna čísla kolem sbírání a používání staveb. Žádná jiná nejsou jinde schovaná, ladit se má tady.
local Hospodarstvi = {}

-- Síla stavby: vyšší úroveň i každé vylepšení přidá. Násobí skoro všechno níž.
function Hospodarstvi.strength(tier: number, level: number): number
	return 1 + 0.25 * (tier - 1) + 0.2 * level
end

-- SBÍRÁNÍ ---------------------------------------------------------------------------------
Hospodarstvi.REACH = 11 -- studů od hráče ke zdroji
Hospodarstvi.HIT_INTERVAL = 0.55 -- vteřin mezi údery při držení
Hospodarstvi.IRON_TIER = 3 -- od které úrovně základny se objevuje železo
Hospodarstvi.IRON_CHANCE = 0.1 -- kolik kamenů doroste jako vzácných
Hospodarstvi.RICH_BONUS = 2 -- bohatý zdroj z rozhledny dá tolikrát víc
-- tool = model z ReplicatedStorage.Nastroje (nil = ruce), hits = úderů na jednu sklizeň, harvests = sklizní, než spadne
Hospodarstvi.GATHER = {
	bamboo = { tool = "sekera", verb = "Chop bamboo", hits = 2, amount = { 2, 3 }, harvests = 2, regrow = { 40, 60 } },
	wood = { tool = "sekera", verb = "Chop the tree", hits = 3, amount = { 2, 4 }, harvests = 2, regrow = { 50, 70 } },
	leaves = { tool = nil, verb = "Pick leaves", hits = 2, amount = { 2, 4 }, harvests = 2, regrow = { 40, 55 } },
	stone = { tool = "krumpac", verb = "Break stone", hits = 3, amount = { 2, 4 }, harvests = 2, regrow = { 50, 70 } },
	clay = { tool = "lopata", verb = "Dig clay", hits = 3, amount = { 2, 4 }, harvests = 2, regrow = { 45, 65 } },
	iron = { tool = "krumpac", verb = "Mine iron", hits = 3, amount = { 2, 4 }, harvests = 3, regrow = { 50, 70 } },
}
Hospodarstvi.ROPE = { need = { leaves = 3 }, makes = 1, atOnce = 5 } -- lano se plete rukama, atOnce = nejvíc na jedno stisknutí

-- POSILY: konec je v atributu Boost_<id> (čas serveru), síla v BoostSila_<id> -----------------------
Hospodarstvi.BOOSTS = {
	rest = { name = "Rested", icon = "💤", color = Color3.fromRGB(120, 150, 240), info = "Faster feet, more resources" },
	meal = { name = "Well fed", icon = "🍲", color = Color3.fromRGB(240, 150, 70), info = "More resources" },
	happy = { name = "Happy", icon = "🏊", color = Color3.fromRGB(70, 200, 215), info = "Faster feet, more coins" },
	blessing = { name = "Blessed", icon = "✨", color = Color3.fromRGB(250, 205, 80), info = "Many more resources" },
	view = { name = "Lookout", icon = "🔭", color = Color3.fromRGB(150, 210, 120), info = "Rich spots are marked" },
}
Hospodarstvi.BOOST_ORDER = { "rest", "meal", "happy", "blessing", "view" }
Hospodarstvi.MAX_GATHER = 2.5 -- nejvyšší násobek sbírání
Hospodarstvi.MAX_SPEED = 9 -- nejvíc přidaných studů za vteřinu

-- Kolik která posila při síle 1 přidá.
Hospodarstvi.EFFECT = {
	rest = { gather = 0.2, speed = 2.5 },
	meal = { gather = 0.2 },
	happy = { speed = 2, coins = 0.15 },
	blessing = { gather = 0.4 },
	view = {},
}

-- STAVBY ----------------------------------------------------------------------------------------
Hospodarstvi.OFFLINE = 2 * 60 * 60 -- nejvíc vteřin, které se počítají, když je hráč pryč
Hospodarstvi.USE_REACH = 14
Hospodarstvi.bed = { time = 240 }
Hospodarstvi.bench = { sit = 10, time = 90, power = 0.5 } -- po sit vteřinách sezení dá slabý odpočinek
Hospodarstvi.fire = { need = { leaves = 2, wood = 1 }, time = 180, power = 1, meals = { "Grilled Banana", "Roasted Coconut", "Campfire Skewer" } }
Hospodarstvi.kitchen = { need = { leaves = 3, wood = 2 }, time = 300, power = 1.6, meals = { "Jungle Stew", "Coconut Curry", "Baked Sweet Potato" } }
Hospodarstvi.storage = { limit = 50, spots = 3, max = 1200 } -- + kusů od každé suroviny za truhlu, nejvíc spots truhel z jedné stavby
Hospodarstvi.rain = { every = 10, limit = 60, coins = 1, growth = 0.25 } -- 1 mince za every vteřin, growth = o kolik rychleji roste pole
Hospodarstvi.furnace = { need = { clay = 3, wood = 1 }, makes = 2, every = 9, queue = 8 }
Hospodarstvi.mill = { rope = 20, ropeLimit = 30, coin = 8, coinLimit = 60 } -- vteřin na lano a na minci
Hospodarstvi.guest = { every = 6, limit = 150 }
Hospodarstvi.lookout = { time = 90, rich = 3, cooldown = 90 }
Hospodarstvi.swim = { perSecond = 8, limit = 150, reach = 22 }
Hospodarstvi.shrine = { time = 900, coins = 100 }
Hospodarstvi.boat = { cooldown = 3 }

Hospodarstvi.farm = {
	need = { leaves = 2 }, plants = 6,
	order = { "carrot", "corn", "pumpkin" },
	crops = { -- time = vteřin do sklizně, coins = za celý záhon
		carrot = { name = "Carrots", icon = "🥕", piece = "crop_carrot", time = 60, coins = 18 },
		corn = { name = "Corn", icon = "🌽", piece = "crop_corn", time = 180, coins = 45 },
		pumpkin = { name = "Pumpkins", icon = "🎃", piece = "crop_pumpkin", time = 420, coins = 95 },
	},
}

-- Rybaření: po záběru jezdí ukazatel sem a tam, trefit se musí do zeleného pole.
Hospodarstvi.fish = {
	bite = { 1.5, 3.5 }, -- za jak dlouho zabere
	sweep = 1.5, -- vteřin tam a zpátky
	sweeps = 3,
	zone = 0.24, perfect = 0.08, -- šířka zeleného a zlatého pole
	late = 0.7, -- o kolik smí klik přijít na server později
	list = { -- luck = o kolik šanci zvedne síla stavby a přesný zásah
		{ name = "Old Boot", icon = "🥾", coins = 1, chance = 8, luck = 0 },
		{ name = "Jungle Minnow", icon = "🐟", coins = 6, chance = 40, luck = 0 },
		{ name = "River Perch", icon = "🐟", coins = 11, chance = 30, luck = 1 },
		{ name = "Mango Snapper", icon = "🐠", coins = 18, chance = 15, luck = 2 },
		{ name = "Giant Catfish", icon = "🐡", coins = 32, chance = 6, luck = 3 },
		{ name = "Golden Koi", icon = "✨", coins = 90, chance = 1, luck = 3 },
	},
}

-- Kde je ukazatel (0..1) v čase t po záběru. Stejně počítá server i klient.
function Hospodarstvi.fishMarker(t: number): number
	local phase = t / Hospodarstvi.fish.sweep % 1
	return if phase < 0.5 then phase * 2 else 2 - phase * 2
end

-- Součet posil hráče: { gather = násobek sbírání, speed = + studů/s, coins = násobek mincí ze staveb }
function Hospodarstvi.boosts(player: Instance, now: number): { gather: number, speed: number, coins: number }
	local sum = { gather = 1, speed = 0, coins = 1 }
	for id, effect in Hospodarstvi.EFFECT do
		if (player:GetAttribute("Boost_" .. id) or 0) > now then
			local power = player:GetAttribute("BoostSila_" .. id) or 1
			for key, value in effect do
				sum[key] += value * power
			end
		end
	end
	sum.gather = math.min(sum.gather, Hospodarstvi.MAX_GATHER)
	sum.speed = math.min(sum.speed, Hospodarstvi.MAX_SPEED)
	return sum
end

return Hospodarstvi
